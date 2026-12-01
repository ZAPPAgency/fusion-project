shader_type canvas_item;
render_mode unshaded;
// Sol organique, dessiné une seule fois au chargement de la carte (world/ground_painter.gd) :
// la TileMap reste la donnée (collisions, terrains, flaques), ce shader en refait l'image sans
// la grille de 32 px :
// - contours arrondis : chaque terrain a un « champ » (somme lissée des cases voisines où il
//   est posé), le plus fort l'emporte ; le point de lecture est déformé par un bruit, d'où des
//   bords qui ondulent et des chemins de largeur variable ;
// - herbe dentelée (brins verticaux) qui mord sur la terre et les chemins, ombre d'1 à 2 px
//   sous l'herbe, liseré de terre tassée au bord des chemins, berge humide ;
// - textures sans motif carré : chaque tache irrégulière (Voronoi déformé) prend sa colonne,
//   sa variante et son décalage dans l'atlas ;
// - grandes taches de teinte (herbe sèche, mousse...) tramées en Bayer 4×4 ;
// - « trous » : eau et murs / pont, laissés transparents : les tiles animées en dessous
//   restent visibles. La rive est arrondie (champ de l'eau plus lisse, décidé contre toutes les
//   terres à la fois) mais ne s'écarte jamais de plus de bank_reach pixels du bord des cases,
//   d'un côté comme de l'autre : les collisions (case par case) restent justes. Ombre de berge
//   translucide sur l'eau. Les murs et le pont ne sont jamais recouverts.
// `mode` 0 = couleurs, 1 = normal map (mêmes formes) pour que les lumières accrochent le relief,
// 2 = masque des surfaces au pixel près (r = eau, g = sol à flaques), lu par les shaders d'eau,
// de reflets et de flaques (surface_paint dans surface.gdshaderinc).

// Pas surface.gdshaderinc : ses globales incluent surface_paint, que ce shader dessine.
#include "res://fx/shaders/noise.gdshaderinc"

const int MAX_T = 12;
const float TILE = 32.0;
// Sortes de terrain (GroundPainter.KINDS).
const int HOLE = 0;
const int ORGANIC = 1;
const int GRID = 2;
const int GRASS = 3;
const int PATH = 4;
const int WATER = 5;
const int BRIDGE = 6;  // comme un trou, mais compte comme de l'eau pour dessiner les rives

uniform int mode = 0;
uniform vec2 origin;  // coin haut-gauche de la carte, en pixels du monde
uniform sampler2D terrain_map : filter_nearest;  // 1 px par case : r = terrain, g = colonne, b = ligne
uniform ivec2 cells;
uniform sampler2D atlas : filter_nearest;
uniform sampler2D atlas_normal : filter_nearest;
uniform vec2 atlas_size;  // en pixels
uniform float variant_rows = 3.0;

uniform float t_priority[12];
uniform float t_wobble[12];
uniform float t_kind[12];
uniform vec4 t_columns[12];  // jusqu'à 3 colonnes de l'atlas, w = combien
uniform vec4 t_tint_low[12];  // teinte des taches « basses » (rgb multiplicateur)
uniform vec4 t_tint_high[12];
uniform float t_puddles[12];  // 1 = des flaques se forment sur ce terrain (dehors)
uniform float t_patch[12];  // taille des taches de texture du terrain (0 = patch_size)

uniform float sigma = 0.55;  // en cases : plus grand = coins plus ronds
uniform float water_sigma = 0.75;  // l'eau, plus lisse (rives sans marches)
uniform float warp_amount = 12.0;  // en pixels : ondulation des bords
uniform float tuft_amount = 0.16;  // brins d'herbe qui dépassent
uniform float patch_size = 42.0;  // taches de texture (par défaut)
uniform float soft_dither = 0.12;  // transition tramée entre deux terres (terre / chemin)
uniform float water_spill = 0.008;  // par pixel d'écart au bord des cases : ramène la rive vers ce bord
uniform float water_priority = -0.05;  // < 0 : la rive mord un peu sur l'eau
uniform float bank_reach = 13.0;  // en pixels : la rive ne s'écarte jamais plus du bord des cases
uniform float tint_scale = 190.0;  // taches de teinte

varying vec2 world;

void vertex() {
	world = VERTEX + origin;
}

int kind_of(int t) {
	return t < 0 ? HOLE : int(t_kind[t] + 0.5);
}

bool wet_kind(int k) {
	return k == WATER || k == BRIDGE;
}

vec4 cell_data(ivec2 c) {
	return texelFetch(terrain_map, clamp(c, ivec2(0), cells - 1), 0);
}

int terrain_of(ivec2 c) {
	int t = int(cell_data(c).r * 255.0 + 0.5);
	return t >= MAX_T ? -1 : t;
}

ivec2 cell_at(vec2 p) {
	return ivec2(floor((p - origin) / TILE));
}

float fbm(vec2 p) {
	return s_noise(p) * 0.6 + s_noise(p * 2.03 + 5.2) * 0.3 + s_noise(p * 4.1 + 1.7) * 0.1;
}

// Ondulation locale : interpolée entre les cases (les dalles ondulent peu, l'herbe beaucoup).
float wobble_at(vec2 p) {
	vec2 c = (p - origin) / TILE - 0.5;
	ivec2 b = ivec2(floor(c));
	vec2 f = fract(c);
	float w00 = t_wobble[max(terrain_of(b), 0)];
	float w10 = t_wobble[max(terrain_of(b + ivec2(1, 0)), 0)];
	float w01 = t_wobble[max(terrain_of(b + ivec2(0, 1)), 0)];
	float w11 = t_wobble[max(terrain_of(b + ivec2(1, 1)), 0)];
	return mix(mix(w00, w10, f.x), mix(w01, w11, f.x), f.y);
}

vec2 warped(vec2 p) {
	// Deux échelles : de grandes courbes (largeur des chemins) et de petites ondulations.
	vec2 w = (vec2(s_noise(p / 130.0 + 2.2), s_noise(p / 130.0 + vec2(9.4, 4.6))) - 0.5) * 0.9
		+ (vec2(fbm(p / 40.0), fbm(p / 40.0 + vec2(7.7, 3.1))) - 0.5) * 0.8;
	return p + w * 2.0 * warp_amount * wobble_at(p);
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int index = i.x + i.y * 4;
	// Matrice de Bayer 4×4, valeurs 0..15.
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[index]) + 0.5) / 16.0;
}

// Brins d'herbe : bruit fin en x, étiré en y.
float tuft(vec2 p) {
	return (s_noise(vec2(p.x / 1.6, p.y / 5.0)) - 0.5) * 0.6 + (s_hash(floor(p / vec2(1.0, 3.0))) - 0.5) * 0.4;
}

// Distance (en pixels) entre p et la plus proche case voisine de l'autre côté de la rive
// (eau si p est sur la terre ferme, terre si p est sur l'eau) ; 99 s'il n'y en a pas.
float distance_across_bank(vec2 p, ivec2 own_cell, bool own_wet) {
	float best = 99.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 c = own_cell + ivec2(x, y);
			if ((x != 0 || y != 0) && wet_kind(kind_of(terrain_of(c))) != own_wet) {
				vec2 lo = origin + vec2(c) * TILE;
				vec2 nearest = clamp(p + 0.5, lo, lo + TILE);
				best = min(best, length(p + 0.5 - nearest));
			}
		}
	}
	return best;
}

// Terrain affiché au pixel p : x = indice du terrain (-1 = rien), y = écart avec le 2e
// (petit = près d'un bord).
vec2 classify(vec2 p) {
	ivec2 own_cell = cell_at(p);
	int own = terrain_of(own_cell);
	int own_kind = kind_of(own);
	if (own_kind == HOLE || own_kind == BRIDGE) {
		return vec2(float(own), 9.0);  // murs, pont : jamais recouverts
	}
	vec2 q = warped(p);
	vec2 c = (q - origin) / TILE - 0.5;
	ivec2 b = ivec2(floor(c));
	float acc[12];
	for (int i = 0; i < MAX_T; i++) {
		acc[i] = 0.0;
	}
	float total = 0.0;
	float water_acc = 0.0;
	float water_total = 0.0;
	float inv = 1.0 / (2.0 * sigma * sigma);
	float water_inv = 1.0 / (2.0 * water_sigma * water_sigma);
	for (int y = -2; y <= 3; y++) {
		for (int x = -2; x <= 3; x++) {
			ivec2 cc = b + ivec2(x, y);
			vec2 d = c - vec2(cc);
			float dd = dot(d, d);
			int t = terrain_of(cc);
			float ww = exp(-dd * water_inv);
			water_total += ww;
			if (wet_kind(kind_of(t))) {
				water_acc += ww;
			}
			if (x < -1 || y < -1 || x > 2 || y > 2) {
				continue;
			}
			float w = exp(-dd * inv);
			if (t >= 0) {
				acc[t] += w;
			}
			total += w;
		}
	}
	float tf = tuft(p) * tuft_amount;
	// La rive ne s'écarte que de quelques pixels du bord des cases, d'un côté comme de l'autre :
	// on ne marche jamais sur de l'eau dessinée, l'eau d'une case n'est jamais cachée.
	bool own_wet = own_kind == WATER;
	float depth = min(distance_across_bank(p, own_cell, own_wet), 16.0);
	float spill = depth * water_spill * (own_wet ? -1.0 : 1.0);
	// D'abord l'eau contre la terre ferme (tous terrains confondus : une rive partagée entre
	// herbe et chemin ne doit pas perdre contre l'eau), puis le terrain parmi les terres.
	float water_score = water_acc / water_total + water_priority - spill - tf * 0.5;  // brins sur la rive
	int best = -1;
	float best_score = -9.0;
	float second = -9.0;
	int water = -1;
	for (int i = 0; i < MAX_T; i++) {
		int k = kind_of(i);
		if (k == WATER && water < 0) {
			water = i;
		}
		if (acc[i] <= 0.0 || k == WATER) {
			continue;
		}
		float s = acc[i] / total + t_priority[i] + (k == GRASS ? tf : 0.0);
		if (k == ORGANIC || k == PATH) {
			// Entre deux terres, un tramage plutôt qu'un bord net (phase propre à chaque terrain).
			s += (bayer4(p + vec2(float(i) * 2.0, float(i))) - 0.5) * soft_dither;
		}
		if (k == HOLE || k == BRIDGE) {
			s -= 1.0;  // un mur voisin ne s'étale pas
		}
		if (s > best_score) {
			second = best_score;
			best_score = s;
			best = i;
		} else if (s > second) {
			second = s;
		}
	}
	float water_margin = abs(water_score - 0.5);
	// Garde-fou : jamais d'eau loin dans une case de terre ferme.
	bool water_wins = water_score > 0.5;
	if (depth > bank_reach) {
		water_wins = own_wet;  // trop loin du bord des cases : la case décide
	}
	if (water >= 0 && water_wins) {
		return vec2(float(water), water_margin);
	}
	if (best < 0 || own_wet && best_score < -1.0) {
		best = water;  // rien d'autre que de l'eau (et des murs) autour
	}
	if (kind_of(best) == HOLE || kind_of(best) == BRIDGE) {
		best = own;
	}
	return vec2(float(best), min(best_score - second, water_margin));
}

bool is_land(int t) {
	int k = kind_of(t);
	return t >= 0 && k != HOLE && k != WATER;
}

bool is_grass(int t) {
	return t >= 0 && kind_of(t) == GRASS;
}

// Coordonnées (en pixels de l'atlas) du texel du terrain t au pixel p, et z = 1 si la tile
// est retournée (la normale aussi).
vec3 atlas_texel(int t, vec2 p, vec2 q) {
	int k = kind_of(t);
	if (k == GRID) {
		ivec2 own_cell = cell_at(p);
		vec4 data = cell_data(own_cell);
		vec2 tile = terrain_of(own_cell) == t ? floor(data.gb * 255.0 + 0.5) : vec2(t_columns[t].x, 0.0);
		return vec3(tile * TILE + mod(p - origin, TILE), 0.0);
	}
	// Taches irrégulières : la plus proche d'un point jeté au hasard dans chaque case de patch_size.
	vec2 g = q / (t_patch[t] > 0.0 ? t_patch[t] : patch_size);
	vec2 gi = floor(g);
	float best_d = 9.0;
	vec2 id = gi;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = gi + vec2(float(x), float(y));
			vec2 pt = cell + 0.1 + 0.8 * s_hash2(cell);
			float d = length(g - pt);
			if (d < best_d) {
				best_d = d;
				id = cell;
			}
		}
	}
	float h = s_hash(id + float(t) * 13.17);
	int count = max(int(t_columns[t].w + 0.5), 1);
	int ci = min(int(h * float(count)), count - 1);
	float column = ci == 0 ? t_columns[t].x : (ci == 1 ? t_columns[t].y : t_columns[t].z);
	float row = floor(s_hash(id + 5.31) * (variant_rows + 1.0));
	row = min(row, variant_rows);
	vec2 offset = floor(s_hash2(id + 9.13) * TILE);
	vec2 inside = mod(p + offset, TILE);
	float flipped = step(s_hash(id + 2.71), 0.5);
	if (flipped > 0.5) {
		inside.x = TILE - 1.0 - inside.x;  // retournée : une tile reste raccordée à elle-même
	}
	return vec3(vec2(column, row) * TILE + inside, flipped);
}

vec4 atlas_at(sampler2D tex, vec2 texel) {
	return texture(tex, (floor(texel) + 0.5) / atlas_size);
}

// Teinte tramée : -1, 0 ou 1 selon un grand bruit, avec un tramage de Bayer aux transitions.
float tint_level(vec2 p, vec2 q) {
	float v = fbm(q / tint_scale + 3.3) - 0.5;
	float level = v * 4.2 + (bayer4(p) - 0.5) * 0.9;
	return clamp(floor(level + 0.5), -1.0, 1.0);
}

// Ombre de berge sur l'eau : 0 (rien) à ~0.45 (pied de la rive).
float bank_shadow(vec2 p) {
	float shade = 0.0;
	vec2 dirs[8] = vec2[8](vec2(0.0, -1.0), vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(-1.0, 0.0),
		vec2(0.7, -0.7), vec2(0.7, 0.7), vec2(-0.7, 0.7), vec2(-0.7, -0.7));
	float radii[3] = float[3](2.0, 4.0, 7.0);
	float strength[3] = float[3](0.45, 0.28, 0.14);
	for (int r = 0; r < 3; r++) {
		for (int i = 0; i < 8; i++) {
			// La rive du haut porte plus d'ombre (lumière venue d'en haut à gauche).
			float bias = dirs[i].y < 0.0 ? 1.0 : 0.65;
			if (is_land(int(classify(p + floor(dirs[i] * radii[r] + 0.5)).x))) {
				shade = max(shade, strength[r] * bias);
			}
		}
		if (shade > 0.0) {
			break;
		}
	}
	if (shade > 0.0 && shade < 0.2 && bayer4(p) > 0.5) {
		shade = 0.0;  // bord de l'ombre tramé
	}
	return shade;
}

void fragment() {
	vec2 p = floor(world);
	vec2 r = classify(p);
	int t = int(r.x);
	float margin = r.y;
	int k = kind_of(t);
	if (mode == 2) {
		COLOR = vec4(k == WATER ? 1.0 : 0.0, t >= 0 ? t_puddles[t] : 0.0, 0.0, 1.0);
	} else if (t < 0 || k == HOLE || k == BRIDGE) {
		COLOR = vec4(0.0);
	} else if (k == WATER) {
		float shade = margin < 0.6 ? bank_shadow(p) : 0.0;
		COLOR = mode == 0 ? vec4(0.0, 0.0, 0.0, shade) : vec4(0.5, 0.5, 1.0, shade > 0.0 ? 1.0 : 0.0);
	} else {
		vec2 q = warped(p);
		vec3 texel = atlas_texel(t, p, q);
		if (mode == 1) {
			vec3 n = atlas_at(atlas_normal, texel.xy).rgb;
			if (texel.z > 0.5) {
				n.x = 1.0 - n.x;
			}
			COLOR = vec4(n, 1.0);
		} else {
			vec3 color = atlas_at(atlas, texel.xy).rgb;
			float level = tint_level(p, q);
			if (level < 0.0) {
				color *= t_tint_low[t].rgb;
			} else if (level > 0.0) {
				color *= t_tint_high[t].rgb;
			}
			if (margin < 0.45) {
				int above = int(classify(p - vec2(0.0, 1.0)).x);
				if (k == GRASS) {
					// Pointe des brins : un pixel plus clair au bord du haut.
					if (is_land(above) && !is_grass(above)) {
						color *= 1.18;
					}
				} else {
					// Ombre de l'herbe qui dépasse, sur 1 à 2 pixels.
					if (is_grass(above)) {
						color *= 0.68;
					} else if (is_grass(int(classify(p - vec2(0.0, 2.0)).x))) {
						color *= 0.84;
					} else if (k == PATH || k == ORGANIC) {
						// Liseré de terre tassée au bord des chemins.
						bool edge = false;
						vec2 offs[4] = vec2[4](vec2(2.0, 0.0), vec2(-2.0, 0.0), vec2(0.0, 2.0), vec2(0.0, -2.0));
						for (int i = 0; i < 4; i++) {
							int n = int(classify(p + offs[i]).x);
							if (n != t && is_land(n)) {
								edge = true;
							}
						}
						if (edge && k == PATH) {
							color *= 0.86;
						}
					}
				}
				// Berge humide : la terre ferme qui touche l'eau fonce.
				vec2 near[4] = vec2[4](vec2(0.0, 2.0), vec2(2.0, 0.0), vec2(-2.0, 0.0), vec2(0.0, -2.0));
				for (int i = 0; i < 4; i++) {
					if (kind_of(int(classify(p + near[i]).x)) == WATER) {
						color *= 0.82;
						break;
					}
				}
			}
			COLOR = vec4(color, 1.0);
		}
	}
}
