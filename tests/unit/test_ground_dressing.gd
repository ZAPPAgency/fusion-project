extends GutTest
## Habillage du sol (GroundDressing) : combinaisons de bords, variantes, collisions inchangées,
## sol organique (GroundPainter) : ses données et les bords qu'il remplace.

const TILESET := preload("res://assets/tilesets/valbrune_tiles.tres")
const N := 1
const E := 2
const S := 4
const W := 8
const NE := 16
const SW := 64

var _parent: Node2D
var _ground: TileMapLayer


func before_each() -> void:
	_parent = Node2D.new()
	add_child_autofree(_parent)
	_ground = TileMapLayer.new()
	_ground.tile_set = TILESET
	_parent.add_child(_ground)


## Mare 2×2 au milieu d'un pré de 6×6, et un chemin de terre sur la ligne du haut.
func _paint_pond() -> void:
	for y in 6:
		for x in 6:
			_ground.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
	for x in 6:
		_ground.set_cell(Vector2i(x, 0), 0, Vector2i(5, 0))
	for cell in [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]:
		_ground.set_cell(cell, 0, Vector2i(8, 0))


func _solid_cells(layer: TileMapLayer) -> Array[Vector2i]:
	var solid: Array[Vector2i] = []
	for cell in layer.get_used_cells():
		if layer.get_cell_tile_data(cell).get_collision_polygons_count(0) > 0:
			solid.append(cell)
	solid.sort()
	return solid


func test_there_are_46_edge_combinations() -> void:
	assert_eq(GroundDressing.edge_masks().size(), 46)


func test_a_corner_only_counts_without_its_two_sides() -> void:
	var masks := GroundDressing.edge_masks()
	assert_has(masks, NE)
	assert_has(masks, NE | SW)
	assert_does_not_have(masks, N | NE, "le côté N recouvre déjà le coin NE")
	assert_eq(GroundDressing.clean_mask(N | NE | SW), N | SW)


func test_variant_depends_only_on_the_cell() -> void:
	for cell in [Vector2i(0, 0), Vector2i(-7, 12), Vector2i(31, -4)]:
		var variant := GroundDressing.variant_for(cell, 3)
		assert_between(variant, 0, 3)
		assert_eq(GroundDressing.variant_for(cell, 3), variant)


func test_variants_are_spread() -> void:
	var seen := {}
	for y in 10:
		for x in 10:
			seen[GroundDressing.variant_for(Vector2i(x, y), 3)] = true
	assert_eq(seen.size(), 4, "les 4 lignes (tile d'origine + 3 variantes) apparaissent")


func test_dressing_keeps_terrains_and_collisions() -> void:
	_paint_pond()
	var solid_before := _solid_cells(_ground)
	var config := GroundDressing.config_for(TILESET)
	var terrains_before := {}
	for cell in _ground.get_used_cells():
		terrains_before[cell] = GroundDressing.terrain_at(_ground, cell, config)

	GroundDressing.dress(_ground)

	assert_eq(_solid_cells(_ground), solid_before, "l'eau bloque toujours, et seulement elle")
	for cell: Vector2i in terrains_before:
		assert_eq(GroundDressing.terrain_at(_ground, cell, config), terrains_before[cell])
	assert_eq(GroundDressing.cells_of(_ground, "eau").size(), 4)


func test_edge_layers_sit_above_the_ground_without_physics() -> void:
	_paint_pond()
	var layers := GroundDressing.dress(_ground)
	assert_eq(layers.size(), 2, "ombre des berges + frange d'herbe (pas de sous-bois ici)")
	for i in layers.size():
		assert_eq(layers[i].get_index(), _ground.get_index() + 1 + i)
		assert_false(layers[i].collision_enabled)
		assert_eq(_solid_cells(layers[i]).size(), 0)


func test_grass_fringes_the_pond_and_the_path() -> void:
	_paint_pond()
	var fringe := GroundDressing.dress(_ground)[1]
	assert_eq(fringe.name, &"Bords_herbe")
	# Case d'eau en haut à gauche de la mare : herbe au nord et à l'ouest.
	assert_ne(fringe.get_cell_source_id(Vector2i(2, 2)), -1)
	# Chemin du haut : l'herbe borde son côté sud.
	assert_ne(fringe.get_cell_source_id(Vector2i(0, 0)), -1)
	# Le pré lui-même n'a pas de bord.
	assert_eq(fringe.get_cell_source_id(Vector2i(0, 4)), -1)


func test_surface_mask_marks_water_and_puddle_ground() -> void:
	_paint_pond()
	var mask := GroundDressing.surface_mask(_ground, true)
	assert_eq(mask.get_size(), Vector2i(6, 6))
	assert_eq(mask.get_pixel(2, 2).r, 1.0, "eau")
	assert_eq(mask.get_pixel(0, 0).g, 1.0, "chemin de terre : flaques possibles")
	assert_eq(mask.get_pixel(0, 4).g, 0.0, "pas de flaques dans l'herbe")
	assert_eq(GroundDressing.surface_mask(_ground, false).get_pixel(0, 0).g, 0.0, "pas de flaques à l'intérieur")


func test_only_objects_above_a_surface_get_a_reflection_check() -> void:
	_paint_pond()
	var above_pond := _ground.to_global(_ground.map_to_local(Vector2i(2, 1)))
	var far_from_all := _ground.to_global(_ground.map_to_local(Vector2i(5, 4))) + Vector2(0, 40)
	assert_true(GroundDressing.has_surface_below(_ground, above_pond, Reflection.REFLECT_DEPTH, false))
	assert_false(GroundDressing.has_surface_below(_ground, far_from_all, 20.0, true))


func test_painted_ground_replaces_grass_and_bank_edges() -> void:
	_paint_pond()
	var layers := GroundDressing.dress(_ground, true)
	assert_eq(layers.size(), 0, "frange d'herbe et ombre des berges : dessinées par le sol organique")
	var painter := _parent.get_child(_ground.get_index() + 1)
	assert_true(painter is GroundPainter, "sol organique juste au-dessus du sol")
	assert_eq(painter.z_index, _ground.z_index)
	assert_eq(_solid_cells(_ground).size(), 4, "les collisions restent celles des cases")


func test_wall_shadows_stay_with_a_painted_ground() -> void:
	for y in 4:
		for x in 4:
			_ground.set_cell(Vector2i(x, y), 0, Vector2i(6, 0))
	_ground.set_cell(Vector2i(0, 0), 0, Vector2i(9, 0))
	var layers := GroundDressing.dress(_ground, true)
	assert_eq(layers.size(), 1)
	assert_eq(layers[0].name, &"Bords_ombre", "ombre des murs sur les dalles (chapelle)")


func test_terrain_image_has_one_pixel_per_cell() -> void:
	_paint_pond()
	var config := GroundDressing.config_for(TILESET)
	var indices := GroundPainter.terrain_indices(config)
	var image := GroundPainter.terrain_image(_ground, config)
	assert_eq(image.get_size(), Vector2i(6, 6))
	assert_eq(image.get_pixel(2, 2).r8, indices.eau)
	assert_eq(image.get_pixel(0, 0).r8, indices.terre)
	assert_eq(image.get_pixel(0, 4).r8, indices.herbe)
	assert_eq(image.get_pixel(0, 4).g8, 0, "colonne de la tile posée")


func test_paint_parameters_follow_the_config() -> void:
	var config := GroundDressing.config_for(TILESET)
	var indices := GroundPainter.terrain_indices(config)
	var params := GroundPainter.shader_parameters(config)
	assert_eq(params.t_kind[indices.eau], float(GroundPainter.KINDS.water))
	assert_eq(params.t_kind[indices.mur], float(GroundPainter.KINDS.hole))
	assert_eq(params.t_kind[indices.pont], float(GroundPainter.KINDS.bridge))
	assert_eq(params.t_kind[indices.herbe], float(GroundPainter.KINDS.grass))
	assert_eq(params.t_columns[indices.herbe], Vector4(0, 1, 2, 3), "les 3 herbes de l'atlas")
	assert_eq(params.t_puddles[indices.chemin], 1.0)
	assert_eq(params.t_puddles[indices.herbe], 0.0)
