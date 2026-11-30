shader_type canvas_item;
// Reflet d'un objet (fx/reflection.gd dessine l'objet retourné sous ses pieds) :
// visible seulement sur l'eau et dans les flaques, il ondule avec les vagues et les ronds de
// pluie, prend la teinte de l'eau et s'efface en s'éloignant des pieds.

#include "res://fx/shaders/surface.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.82, 0.88, 1.0, 1.0);
uniform float strength = 0.85;  // opacité du reflet
uniform float fade_height = 140.0;  // hauteur (pixels de l'objet) où le reflet a disparu

varying vec2 world;
varying float height;
varying vec4 vertex_color;  // couleur du sommet (modulate) : COLOR, dans fragment(), contient déjà la texture

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	height = -VERTEX.y;
	vertex_color = COLOR;  // l'objet est dessiné normalement (pieds en 0), le nœud le retourne
}

void fragment() {
	vec2 p = floor(world);
	float water = water_at(p);
	float puddle = puddle_at(p) * (1.0 - water);
	float mask = max(water, puddle);
	if (mask <= 0.01) {
		discard;
	}
	vec3 ripples = rain_ripples(p, TIME);
	float wobble = sin(p.y * 0.45 + TIME * 2.2) * 0.9 * water + ripples.x * 1.5;
	vec4 color = texture(TEXTURE, UV + vec2(wobble, ripples.y) * TEXTURE_PIXEL_SIZE) * vertex_color;
	float fade = clamp(1.0 - height / fade_height, 0.15, 1.0);
	color.rgb *= tint.rgb;
	color.a *= mask * fade * strength;
	COLOR = color;
}
