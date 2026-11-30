shader_type canvas_item;
// Sol mouillé et flaques (calque juste au-dessus du sol, sous les reflets et les bords) :
// - quand weather_wetness monte, tout le sol (sauf l'eau) fonce un peu : il est mouillé ;
// - des flaques se forment dans les creux de la terre, des chemins et des dalles, grandissent
//   sous la pluie et rétrécissent en séchant (surface.gdshaderinc, puddle_shape) ;
// - une flaque reflète le ciel de nuit (reflet clair en biais), a un bord plus sombre,
//   se couvre de ronds quand il pleut (sa normale suit les ronds, sous les lanternes aussi).
// Les objets s'y reflètent par-dessus (fx/shaders/reflection.gdshader).

#include "res://fx/shaders/surface.gdshaderinc"

uniform bool use_mask = true;  // faux en combat : des flaques partout sur le sol
// 0 = flaques et sol mouillé ; 1 = flaques seules ; 2 = sol mouillé seul. Sur les cartes, le sol
// mouillé est un calque à part, au-dessus des bords du sol (sinon l'herbe des bords resterait sèche).
uniform int layer_mode = 0;
uniform vec4 sky_color : source_color = vec4(0.045, 0.06, 0.1, 1.0);
uniform vec4 sheen_color : source_color = vec4(0.36, 0.42, 0.6, 1.0);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world);
	float t = TIME;
	float water = use_mask ? water_at(p) : 0.0;
	float puddle = puddle_shape(p, use_mask ? puddle_ground(p) : 0.85) * (1.0 - water);
	float wet = weather_wetness * 0.2 * (1.0 - water);
	if (layer_mode == 1) {
		wet = 0.0;
	} else if (layer_mode == 2) {
		// Sol mouillé seul (la flaque est dessinée par l'autre calque) ; l'eau fonce aussi un peu,
		// sinon l'herbe des berges, qui déborde sur les cases d'eau, resterait claire.
		wet = weather_wetness * 0.2 * (1.0 - puddle);
		puddle = 0.0;
	}
	if (puddle <= 0.001 && wet <= 0.001) {
		discard;
	}
	vec3 ripples = rain_ripples(p, t);
	// Reflet du ciel : sombre, traversé d'une bande claire en biais qui ondule à peine.
	float band = s_noise(vec2((p.x + p.y * 0.6) / 40.0, t * 0.05));
	vec3 sky = mix(sky_color.rgb, vec3(0.36, 0.46, 0.6), daylight);
	vec3 sheen = mix(sheen_color.rgb, vec3(0.75, 0.82, 0.92), daylight);
	vec3 surface = mix(sky, sheen, smoothstep(0.6, 0.9, band) * 0.45);
	surface += sheen * ripples.z * 0.22;
	// Bord de la flaque plus sombre (terre détrempée).
	float rim = smoothstep(0.0, 0.5, puddle) * (1.0 - smoothstep(0.5, 1.0, puddle));
	vec3 color = mix(surface, vec3(0.02, 0.02, 0.03), rim * 0.7);
	float alpha = max(wet, puddle * 0.92);
	// Hors flaque : simple assombrissement (noir transparent).
	color = mix(vec3(0.0), color, puddle);
	COLOR = vec4(color, alpha);
	NORMAL = normalize(vec3(-ripples.xy * 0.8, 1.0));
}
