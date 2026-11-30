shader_type canvas_item;
// Eau (matériau des tiles d'eau, posé par tools/build_tileset.gd) :
// - vagues : une surface qui bouge (plusieurs trains d'ondes + bruit), calculée par pixel du jeu ;
// - la pente des vagues éclaire l'eau (côté lune plus clair), fait scintiller la lune et donne
//   à l'eau sa normale : la lumière des lanternes ondule avec elle ;
// - reflet du ciel nocturne là où l'eau penche, ronds de pluie quand il pleut.
// Les objets se reflètent par-dessus (fx/shaders/reflection.gdshader).

#include "res://fx/shaders/surface.gdshaderinc"

uniform vec4 sky_color : source_color = vec4(0.16, 0.22, 0.38, 1.0);
uniform float wave_strength = 1.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Hauteur de la surface : trois trains d'ondes qui se croisent, un bruit qui dérive.
float surface_height(vec2 p, float t) {
	float h = sin(dot(p, vec2(0.18, 0.07)) + t * 1.3) * 0.5;
	h += sin(dot(p, vec2(-0.11, 0.21)) + t * 1.7) * 0.35;
	h += sin(dot(p, vec2(0.31, -0.13)) + t * 2.3) * 0.2;
	h += (s_noise(p / 9.0 + vec2(t * 0.35, t * 0.12)) - 0.5) * 0.9;
	return h * wave_strength;
}

void fragment() {
	vec2 p = floor(world);
	float t = TIME;
	vec2 slope = vec2(surface_height(p + vec2(1.0, 0.0), t) - surface_height(p - vec2(1.0, 0.0), t),
		surface_height(p + vec2(0.0, 1.0), t) - surface_height(p - vec2(0.0, 1.0), t));
	vec3 ripples = rain_ripples(p, t);
	slope += ripples.xy * 0.9;
	vec3 normal = normalize(vec3(-slope * 0.9, 1.0));

	// Lune en haut à gauche (comme le liseré des sapins).
	vec3 moon = normalize(vec3(-0.45, -0.55, 0.7));  // soleil ou lune : même côté
	vec3 sky = mix(sky_color.rgb, vec3(0.48, 0.64, 0.84), daylight);
	float facing = dot(normal, moon);
	vec4 base = texture(TEXTURE, UV);
	vec3 color = base.rgb * (0.78 + facing * 0.32);
	// Le ciel se reflète là où la surface penche.
	float tilt = clamp(length(slope) * 0.6, 0.0, 1.0);
	color = mix(color, sky, tilt * 0.35);
	// Scintillement de la lune : là où la pente renvoie la lumière, quelques pixels isolés
	// s'allument et s'éteignent (des paillettes, pas des taches).
	vec3 half_vector = normalize(moon + vec3(0.0, 0.0, 1.0));
	float glint_zone = smoothstep(0.95, 0.99, dot(normal, half_vector));
	float twinkle = step(0.8, s_hash(p + floor(t * 7.0) * 0.37));
	color += light_color * glint_zone * twinkle * 0.8;
	color += sky * glint_zone * 0.1;
	color += light_color * ripples.z * 0.12;

	COLOR = vec4(color, base.a);
	NORMAL = normal;  // la lumière des lanternes suit les vagues
}
