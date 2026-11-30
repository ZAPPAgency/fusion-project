shader_type canvas_item;
// Effets d'écran « 2D-HD » des cartes d'exploration (sur l'image du monde, pas sur l'interface) :
// - tilt-shift : une bande nette autour du milieu de l'écran (là où est le héros), un flou qui
//   monte vers le haut (le lointain) et, plus léger, vers le bas (le tout proche) ;
// - voile de distance : le haut de l'écran se fond dans la couleur de la nuit et se désature.
// Le flou prend `samples` points sur un disque (angle d'or) ; rien n'est calculé dans la bande nette.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
global uniform float weather_rain;  // sous la pluie : voile plus dense, couleurs plus ternes
global uniform float daylight;  // le jour, le voile de distance est bleu clair

uniform float blur_top = 2.0;  // rayon du flou tout en haut, en pixels du jeu
uniform float blur_bottom = 1.2;  // rayon du flou tout en bas
uniform float focus_center = 0.52;  // milieu de la bande nette (0 = haut de l'écran, 1 = bas)
uniform float focus_half = 0.2;  // demi-hauteur de la bande nette
uniform float falloff = 0.3;  // distance sur laquelle le flou monte jusqu'à son maximum
uniform int samples = 8;

uniform vec4 haze_color : source_color = vec4(0.3, 0.34, 0.48, 1.0);
uniform float haze = 0.0;  // force du voile tout en haut (0 = aucun)
uniform float haze_height = 0.45;  // part de l'écran couverte par le voile, depuis le haut
uniform float desaturate = 0.3;

const vec2 GAME_SIZE = vec2(640.0, 360.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 color = texture(screen_texture, uv).rgb;

	bool above = uv.y < focus_center;
	float distance_out = above ? (focus_center - focus_half) - uv.y : uv.y - (focus_center + focus_half);
	float radius = smoothstep(0.0, falloff, distance_out) * (above ? blur_top : blur_bottom);
	if (radius > 0.05) {
		vec2 step_uv = radius / GAME_SIZE;
		vec3 sum = color;
		float count = 1.0;
		for (int i = 0; i < 16; i++) {
			if (i >= samples) break;
			float k = float(i) + 0.5;
			float angle = k * 2.39996;  // angle d'or : points bien répartis
			vec2 offset = vec2(cos(angle), sin(angle)) * sqrt(k / float(samples));
			sum += texture(screen_texture, uv + offset * step_uv).rgb;
			count += 1.0;
		}
		color = sum / count;
	}

	float rain_veil = weather_rain * 0.14;
	if (haze > 0.0 || rain_veil > 0.0) {
		float amount = smoothstep(haze_height, 0.0, uv.y) * haze * (1.0 - daylight * 0.5) + rain_veil;
		float gray = dot(color, vec3(0.299, 0.587, 0.114));
		color = mix(color, vec3(gray), amount * desaturate);
		color = mix(color, mix(haze_color.rgb, vec3(0.7, 0.78, 0.88), daylight), amount);
	}
	COLOR = vec4(color, 1.0);
}
