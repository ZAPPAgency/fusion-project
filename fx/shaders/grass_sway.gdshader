shader_type canvas_item;
// Touffes d'herbe et fleurs semées sur le sol (world/ground_decor.gd) au vent, comme les arbres
// (fx/shaders/tree_sway.gdshader) :
// - le haut des brins se couche d'un ou deux pixels, le pied ne bouge pas ;
// - une onde traverse le pré (la phase suit la position), plus ample et plus rapide quand le
//   vent forcit (wind_strength : pluie, voir DayCycle), avec des rafales ;
// - décalage en pixels entiers : reste du pixel art net.
// Pied des brins à base_y dans l'image (tools/aseprite/gen/sol.lua).

global uniform float wind_strength;

uniform float base_y = 19.0;  // ligne du pied des brins dans l'image
uniform float blade_height = 11.0;  // hauteur (pixels) où le balancement atteint son maximum
uniform float sway_amount = 1.3;  // couché maximal par vent léger (pixels)

varying vec2 world;
varying vec4 tint;  // couleur du sommet (modulate) : COLOR, dans fragment(), contient déjà la texture

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	tint = COLOR;
}

void fragment() {
	float pixel_y = floor(UV.y / TEXTURE_PIXEL_SIZE.y);
	float h = clamp((base_y - pixel_y) / blade_height, 0.0, 1.0);
	// Onde lente qui traverse le pré, rafale qui passe par-dessus.
	// Phase prise sur le pixel du monde (constante dans un pixel de l'image) et qui varie
	// lentement : une touffe se couche d'un bloc, l'onde passe d'une touffe à l'autre.
	vec2 p = floor(world);
	float phase = p.x * 0.014 + p.y * 0.009;
	float t = TIME * (1.4 + wind_strength * 1.6);
	float wave = sin(t - phase) * 0.65 + sin(t * 2.3 - phase * 1.7) * 0.35;
	float gust = smoothstep(0.55, 1.0, sin(TIME * 0.37 - p.x * 0.006));
	float lean = wave * sway_amount * (1.0 + wind_strength * 2.0 + gust * 0.8);
	float shift = floor(lean * h * h + 0.5);
	// Détail retourné (draw_set_transform en x -1) : l'image avance à l'envers à l'écran.
	float dir = dFdx(UV.x) < 0.0 ? -1.0 : 1.0;
	COLOR = texture(TEXTURE, UV - vec2(shift * dir, 0.0) * TEXTURE_PIXEL_SIZE) * tint;
}
