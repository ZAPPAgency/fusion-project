class_name Foliage
extends RefCounted
## Outils partagés par les arbres (sapins, feuillus) : balancement au vent
## (fx/shaders/tree_sway.gdshader) et cime qui s'efface quand le héros passe derrière.

const FADED_ALPHA := 0.4  ## Opacité de l'arbre quand le héros est derrière
const FADE_SPEED := 6.0

static var _materials := {}


## Matériau de balancement partagé par tous les arbres d'une même hauteur (un seul par hauteur).
static func sway_material(height: float) -> ShaderMaterial:
	var key := snappedf(height, 8.0)
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = preload("res://fx/shaders/tree_sway.gdshader")
		material.set_shader_parameter("sway_height", key)
		_materials[key] = material
	return _materials[key]


## Fait pâlir `tree` (pied en son origine, cime de `half_width` × `height`) quand le héros est
## derrière lui : dans la cime et plus haut que le pied (donc caché par l'arbre).
static func update_fade(tree: Node2D, half_width: float, height: float, delta: float) -> void:
	var player := tree.get_tree().get_first_node_in_group("player") as Node2D
	var target := 1.0
	if player:
		var offset := player.global_position - tree.global_position
		if offset.y < -2.0 and offset.y > -height and absf(offset.x) < half_width:
			target = FADED_ALPHA
	tree.modulate.a = move_toward(tree.modulate.a, target, delta * FADE_SPEED)
