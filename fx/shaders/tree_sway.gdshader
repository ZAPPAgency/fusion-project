shader_type canvas_item;
// Arbres au vent (sapins et feuillus) :
// - le haut de l'arbre se balance (le pied ne bouge pas), chaque arbre à son rythme (phase prise
//   sur sa position), plus fort quand le vent forcit (wind_strength : pluie, voir DayCycle) ;
// - dans la cime, quelques pixels frémissent d'un pixel à gauche ou à droite : les feuilles bougent.

global uniform float wind_strength;

uniform float sway_height = 120.0;  // hauteur (pixels) où le balancement atteint son maximum
uniform float sway_amount = 1.6;  // balancement maximal par vent léger (pixels)

varying float height;
varying vec4 tint;  // couleur du sommet (modulate) : COLOR, dans fragment(), contient déjà la texture

void vertex() {
	height = clamp(-VERTEX.y / sway_height, 0.0, 1.0);
	tint = COLOR;
	vec2 origin = MODEL_MATRIX[3].xy;
	float phase = origin.x * 0.031 + origin.y * 0.017;
	float sway = sin(TIME * 1.2 + phase) * 0.7 + sin(TIME * 2.7 + phase * 1.7) * 0.3;
	VERTEX.x += sway * sway_amount * (1.0 + wind_strength * 2.5) * height * height;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 pixel = floor(UV / TEXTURE_PIXEL_SIZE);
	float rate = 2.0 + wind_strength * 7.0;  // les feuilles frémissent plus vite dans le vent
	float r = hash(pixel + floor(TIME * rate) * 0.731);
	float shift = height > 0.45 ? (r > 0.9 ? 1.0 : (r < 0.1 ? -1.0 : 0.0)) : 0.0;
	COLOR = texture(TEXTURE, UV + vec2(shift, 0.0) * TEXTURE_PIXEL_SIZE) * tint;
}
