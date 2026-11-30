// Surfaces mouillées, partagées par l'eau, les flaques et les reflets (fx/shaders/*.gdshader).
//
// surface_mask : un pixel par case de la carte (GroundDressing.publish_surface_mask) ;
//   rouge = eau, vert = sol où des flaques peuvent se former (terre, chemins, dalles dehors).
// surface_mask_rect : coin haut-gauche et taille de la carte, en pixels du monde.
// weather_rain, weather_wetness : météo (autoload Weather), de 0 à 1.

global uniform float weather_rain;
global uniform float weather_wetness;
global uniform sampler2D surface_mask : filter_linear;
global uniform vec4 surface_mask_rect;
global uniform float daylight;  // DayCycle : 0 la nuit, 1 en plein jour
global uniform vec3 light_color;  // soleil ou lune

const float SURFACE_TILE = 32.0;

float s_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 s_hash2(vec2 p) {
	return vec2(s_hash(p), s_hash(p + 19.19));
}

float s_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(s_hash(i), s_hash(i + vec2(1.0, 0.0)), f.x),
		mix(s_hash(i + vec2(0.0, 1.0)), s_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 1 sur une case d'eau, 0 ailleurs (case par case, sans flou).
float water_at(vec2 world) {
	vec2 cell = floor((world - surface_mask_rect.xy) / SURFACE_TILE);
	vec2 cells = surface_mask_rect.zw / SURFACE_TILE;
	if (cell.x < 0.0 || cell.y < 0.0 || cell.x >= cells.x || cell.y >= cells.y) {
		return 0.0;
	}
	return texelFetch(surface_mask, ivec2(cell), 0).r;
}

// Sol propice aux flaques, adouci entre les cases (les flaques ne s'arrêtent pas net au bord).
float puddle_ground(vec2 world) {
	return texture(surface_mask, (world - surface_mask_rect.xy) / surface_mask_rect.zw).g;
}

// Flaque (0 à 1) : des creux pris dans un bruit, qui se remplissent avec weather_wetness.
// `ground` : sol propice (puddle_ground sur une carte, 1 partout en combat).
float puddle_shape(vec2 world, float ground) {
	if (weather_wetness <= 0.001 || ground <= 0.001) {
		return 0.0;
	}
	float n = s_noise(world / vec2(52.0, 30.0)) * 0.65 + s_noise(world / 15.0 + 9.1) * 0.35;
	float level = ground * (0.3 + n * 0.8);
	float threshold = 1.04 - weather_wetness * 0.4;  // trempé : environ un tiers du sol propice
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
