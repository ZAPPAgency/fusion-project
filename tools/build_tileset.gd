extends SceneTree
## Construit les TileSet Godot à partir des tilesets exportés d'Aseprite.
##
## Pour chaque assets/tilesets/<nom>.json qui a son <nom>.png (voir tools/aseprite/export_tileset.lua) :
##   - texture = CanvasTexture : couleurs <nom>.png + relief <nom>_n.png (les lumières accrochent le relief) ;
##   - tiles des cartes (ligne 0) et leurs variantes (lignes 1 à variant_rows), collision pleine
##     pour les colonnes `solid` (eau, murs), shader d'eau (fx/shaders/water.gdshader) pour les
##     terrains `water` ;
##   - tiles de bord composées (46 par jeu de edge_sets, voir GroundDressing) ;
##   - écrit assets/tilesets/<nom>.tres.
##
## Lancer (après avoir importé les images dans Godot) :
##   Godot --headless --path . -s tools/build_tileset.gd
## (tools/export_aseprite.sh le fait après chaque export.)

const DIR := "res://assets/tilesets"


func _initialize() -> void:
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".json") and FileAccess.file_exists(DIR.path_join(file.get_basename() + ".png")):
			_build(DIR.path_join(file.get_basename()))
	quit()


func _build(base: String) -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	var size := int(config.tile_size)
	var columns := int(config.columns)

	var texture := CanvasTexture.new()
	texture.diffuse_texture = load(base + ".png")
	texture.normal_texture = load(base + "_n.png")
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(size, size)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(size, size)
	tile_set.add_source(source, 0)

	var water_columns := []
	for terrain: String in config.get("water", []):
		water_columns.append_array(config.terrains[terrain])
	var water_material := ShaderMaterial.new()
	water_material.shader = load("res://fx/shaders/water.gdshader")

	var half := size / 2.0
	var square := PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	for row in int(config.variant_rows) + 1:
		for column in columns:
			var coords := Vector2i(column, row)
			source.create_tile(coords)
			var data := source.get_tile_data(coords, 0)
			if (config.solid as Array).has(float(column)):
				data.add_collision_polygon(0)
				data.set_collision_polygon_points(0, 0, square)
			if water_columns.has(float(column)):
				data.material = water_material

	var edge_count := GroundDressing.edge_masks().size()
	for set_index in config.edge_sets.size():
		var first_row: int = int(config.first_edge_row) + set_index * GroundDressing.ROWS_PER_EDGE_SET
		for i in edge_count:
			source.create_tile(Vector2i(i % columns, first_row + i / columns))

	var error := ResourceSaver.save(tile_set, base + ".tres")
	print("%s.tres : tileset, %d tiles → %s" % [base, source.get_tiles_count(), "OK" if error == OK else "ERREUR %d" % error])
