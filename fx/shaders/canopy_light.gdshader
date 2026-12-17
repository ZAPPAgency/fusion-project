shader_type canvas_item;
render_mode blend_add;
// Lumière qui filtre à travers les feuilles (forêt) : des taches de soleil (ou de lune) sur le sol,
// découpées par les trouées du feuillage, qui bougent quand le vent agite les branches.
// Couleur et force suivent l'heure et la météo (DayCycle : light_color, light_strength), le vent
// la force du vent (wind_strength). Ajoutée à la scène (render_mode blend_add), sous les personnages.

global uniform vec3 light_color;
global uniform float light_strength;
global uniform float wind_strength;
global uniform float daylight;

uniform float intensity = 0.13;
uniform float spot_scale = 18.0;  // taille des taches (pixels du jeu) : grandes et rares, le sol reste uni

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = floor(world);
	float t = TIME;
	// Les trouées se déplacent un peu avec le balancement des branches (plus avec le vent).
	vec2 sway = vec2(sin(t * 0.9 + p.y * 0.012), cos(t * 0.7 + p.x * 0.01)) * (0.6 + wind_strength * 2.2);
	vec2 q = (p + sway) / spot_scale;
	float gaps = noise(q) * 0.6 + noise(q * 2.3 + 5.1) * 0.3 + noise(q * 5.0 + 1.7) * 0.1;
	float spot = smoothstep(0.74, 0.79, gaps);
	float glow = smoothstep(0.66, 0.79, gaps) * 0.15;  // halo doux autour des taches
	float level = floor((spot + glow) * 4.0) / 4.0;  // quelques crans : reste en pixel art
	float strength = intensity * light_strength * mix(0.45, 1.0, daylight);
	COLOR = vec4(light_color * level * strength, 1.0);
}
