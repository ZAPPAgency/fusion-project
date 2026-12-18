// Surfaces mouillées, partagées par l'eau, les flaques et les reflets (fx/shaders/*.gdshader).
//
// surface_mask : un pixel par case de la carte (GroundDressing.publish_surface_mask) ;
//   rouge = eau, vert = sol où des flaques peuvent se former (terre, chemins, dalles dehors).
// surface_mask_rect : coin haut-gauche et taille de la carte, en pixels du monde.
// surface_paint : le même masque au pixel près, d'après le sol organique (GroundPainter) :
//   les rives arrondies y sont, l'eau s'arrête où s'arrête l'eau dessinée ;
//   surface_paint_on = 1 quand il existe (sinon on lit surface_mask, case par case).
// weather_rain, weather_wetness : météo (autoload Weather), de 0 à 1.

global uniform float weather_rain;
global uniform float weather_wetness;
global uniform sampler2D surface_mask : filter_linear;
global uniform vec4 surface_mask_rect;
global uniform sampler2D surface_paint : filter_nearest;
global uniform float surface_paint_on;
global uniform float daylight;  // DayCycle : 0 la nuit, 1 en plein jour
global uniform vec3 light_color;  // soleil ou lune

const float SURFACE_TILE = 32.0;

#include "res://fx/shaders/noise.gdshaderinc"

vec2 surface_uv(vec2 world) {
	return (world - surface_mask_rect.xy + 0.5) / surface_mask_rect.zw;
}

// 1 sur l'eau, 0 ailleurs (au pixel près avec le sol organique, sinon case par case).
float water_at(vec2 world) {
	if (surface_paint_on > 0.5) {
		vec2 uv = surface_uv(world);
		return uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0 ? 0.0 : step(0.5, texture(surface_paint, uv).r);
	}
	vec2 cell = floor((world - surface_mask_rect.xy) / SURFACE_TILE);
	vec2 cells = surface_mask_rect.zw / SURFACE_TILE;
	if (cell.x < 0.0 || cell.y < 0.0 || cell.x >= cells.x || cell.y >= cells.y) {
		return 0.0;
	}
	return texelFetch(surface_mask, ivec2(cell), 0).r;
}

// Sol propice aux flaques, adouci entre les cases (les flaques ne s'arrêtent pas net au bord).
float puddle_ground(vec2 world) {
	if (surface_paint_on > 0.5) {
		// Adouci sur quelques pixels : les flaques s'arrêtent au bord de l'herbe, sans couper net.
		vec2 px = 1.0 / surface_mask_rect.zw;
		vec2 uv = surface_uv(world);
		return (texture(surface_paint, uv).g * 2.0 + texture(surface_paint, uv + vec2(3.0, 0.0) * px).g
			+ texture(surface_paint, uv - vec2(3.0, 0.0) * px).g + texture(surface_paint, uv + vec2(0.0, 3.0) * px).g
			+ texture(surface_paint, uv - vec2(0.0, 3.0) * px).g) / 6.0;
	}
	return texture(surface_mask, (world - surface_mask_rect.xy) / surface_mask_rect.zw).g;
}

// Humidité du sol à partir de laquelle les flaques apparaissent : en dessous, le sol est
// seulement assombri (une courte averse ne laisse pas de flaque).
const float PUDDLE_START = 0.3;

// Flaque (0 à 1) : des creux pris dans un bruit, qui se remplissent avec weather_wetness.
// `ground` : sol propice (puddle_ground sur une carte, 1 partout en combat).
float puddle_shape(vec2 world, float ground) {
	float fill = (weather_wetness - PUDDLE_START) / (1.0 - PUDDLE_START);
	if (fill <= 0.0 || ground <= 0.001) {
		return 0.0;
	}
	float n = s_noise(world / vec2(26.0, 15.0)) * 0.65 + s_noise(world / 8.0 + 9.1) * 0.35;
	float level = ground * (0.3 + n * 0.8);
	// Dès fill > 0, les creux les plus profonds se remplissent (petits points d'eau), puis s'étendent.
	float threshold = 1.02 - fill * 0.12;  // trempé : environ un dixième du sol propice, en petites flaques
	return smoothstep(threshold, threshold + 0.035, level);
}

float puddle_at(vec2 world) {
	return puddle_shape(world, puddle_ground(world));
}

// Ronds de pluie sur une surface d'eau : xy = pente de la surface (pour la lumière et les
// reflets), z = éclat de l'onde. Une goutte par case de 14 px, à un moment tiré au hasard.
vec3 rain_ripples(vec2 world, float t) {
	if (weather_rain <= 0.01) {
		return vec3(0.0);
	}
	vec2 cell_size = vec2(14.0);
	vec2 base = floor(world / cell_size);
	vec3 result = vec3(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = base + vec2(float(x), float(y));
			vec2 r = s_hash2(cell);
			if (r.x > weather_rain * 0.9) {
				continue;  // moins de gouttes quand il pleut peu
			}
			float phase = fract(t * (0.7 + r.y * 0.5) + r.x * 7.0);
			vec2 center = (cell + 0.2 + 0.6 * s_hash2(cell + 3.7)) * cell_size;
			vec2 delta = world - center;
			float dist = length(delta);
			float radius = phase * 8.0;
			float ring = (1.0 - smoothstep(0.0, 1.0, abs(dist - radius))) * (1.0 - phase) * (1.0 - phase);
			result.xy += (dist > 0.01 ? delta / dist : vec2(0.0)) * ring;
			result.z += ring;
		}
	}
	return result;
}
