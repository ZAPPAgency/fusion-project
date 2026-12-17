shader_type canvas_item;
render_mode unshaded;
// Ombre d'un poisson sous la surface (world/fish.gd, silhouettes de assets/props/poisson) :
// - visible seulement là où l'eau est dessinée (masque de surface au pixel près) : la
//   silhouette passe sous les rives et n'apparaît jamais dans une flaque ;
// - elle ondule avec les vagues et les ronds de pluie, comme les reflets ;
// - plus discrète la nuit et sous la pluie ;
// - poissons rares : quelques paillettes dorées sur le dos.
// La couleur du sommet (modulate du sprite) porte deux réglages par poisson :
// alpha = fondu d'apparition / de départ, 1 - rouge = paillettes (0 = aucune, 1 = beaucoup).

#include "res://fx/shaders/surface.gdshaderinc"

uniform vec4 shadow_color : source_color = vec4(0.03, 0.07, 0.13, 1.0);
uniform float strength = 0.8;  // opacité de l'ombre en plein jour (la brume du sol l'adoucit encore)
uniform float night_visibility = 0.9;  // part de l'opacité gardée la nuit
uniform vec3 glint_color : source_color = vec3(1.0, 0.86, 0.42);

varying vec2 world;
varying vec4 tint;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	tint = COLOR;
}

void fragment() {
	vec2 p = floor(world);
	float water = water_at(p);
	if (water <= 0.01) {
		discard;
	}
	vec3 ripples = rain_ripples(p, TIME);
	vec2 wobble = vec2(sin(p.y * 0.5 + TIME * 2.0) * 0.6 + ripples.x * 1.2, ripples.y);
	vec4 texel = texture(TEXTURE, UV + wobble * TEXTURE_PIXEL_SIZE);
	float density = texel.r * texel.a;
	// La nuit l'eau est déjà sombre : l'ombre garde presque toute sa force pour rester lisible.
	float visibility = mix(night_visibility, 1.0, daylight) * (1.0 - weather_rain * 0.3);
	float alpha = density * strength * visibility * water * tint.a;
	vec3 color = shadow_color.rgb;
	float glint = (1.0 - tint.r) * step(0.5, density);
	float sparkle = glint * step(0.9, s_hash(p + floor(TIME * 5.0) * 0.71));
	color = mix(color, glint_color, sparkle);
	alpha = max(alpha, sparkle * 0.85 * tint.a * water);
	COLOR = vec4(color, alpha);
}
