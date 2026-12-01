class_name GroundDressing
extends RefCounted
## Habille le sol d'une carte au chargement, sans toucher à son tracé ni à ses collisions :
## - variantes : chaque case prend une des variantes de sa tile (lignes 1 à variant_rows de l'atlas),
##   choisie d'après sa position (toujours la même) ; les variantes ont les mêmes collisions ;
## - bords : l'herbe déborde sur la terre et l'eau, le sous-bois sur le chemin et l'eau ;
## - ombres de contact : au pied des murs, le long des berges ;
## - sol organique (GroundPainter) quand on peut rendre : il remplace les bords de l'herbe et
##   des berges par des contours arrondis ;
## - masque des surfaces (eau, sol à flaques) pour les shaders d'eau, de flaques et de reflets.
## Tout est décrit dans le fichier .json du tileset (voir assets/tilesets/valbrune_tiles.json) ;
## les tiles de bord sont composées par tools/aseprite/export_tileset.lua.

## Coins (bits 4 à 7 : NE, SE, SO, NO) et les deux côtés (bits 0 à 3 : N, E, S, O) qui les bordent.
const CORNER_SIDES := {4: [0, 1], 5: [2, 1], 6: [2, 3], 7: [0, 3]}
## Voisins dans l'ordre des bits : N, E, S, O, NE, SE, SO, NO.
const NEIGHBORS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
## Lignes de l'atlas réservées à chaque jeu de bords (46 tiles, 12 par ligne).
const ROWS_PER_EDGE_SET := 4
## Ordre d'affichage : sol, flaques (Atmosphere), reflets (Reflection), bords, puis le reste à 0.
const GROUND_Z := -4
const EDGES_Z := -1


## Les combinaisons de bords qui ont une tile, dans l'ordre de l'atlas : un coin ne compte que
## si ses deux côtés sont absents (sinon le côté le recouvre déjà).
static func edge_masks() -> Array[int]:
	var masks: Array[int] = []
	for mask in range(1, 256):
		var valid := true
		for bit: int in CORNER_SIDES:
			var sides: Array = CORNER_SIDES[bit]
			if mask & (1 << bit) and (mask & (1 << sides[0]) or mask & (1 << sides[1])):
				valid = false
		if valid:
			masks.append(mask)
	return masks


## Enlève les coins recouverts par un côté (après avoir combiné plusieurs règles).
static func clean_mask(mask: int) -> int:
	for bit: int in CORNER_SIDES:
		var sides: Array = CORNER_SIDES[bit]
		if mask & (1 << sides[0]) or mask & (1 << sides[1]):
			mask &= ~(1 << bit)
	return mask


## Config du tileset (<tileset>.json à côté du .tres), vide s'il n'y en a pas.
static func config_for(tile_set: TileSet) -> Dictionary:
	if tile_set == null:
		return {}
	var path := tile_set.resource_path.get_basename() + ".json"
	if not FileAccess.file_exists(path):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Ligne de variante (0 = la tile d'origine) d'une case : un hachage de sa position.
static func variant_for(cell: Vector2i, variant_rows: int) -> int:
	var h := (cell.x * 73856093) ^ (cell.y * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return posmod(h >> 7, variant_rows + 1)


## Nom du terrain d'une case ("" si vide ou si ce n'est pas une tile de terrain).
static func terrain_at(ground: TileMapLayer, cell: Vector2i, config: Dictionary) -> String:
	var coords := ground.get_cell_atlas_coords(cell)
	if coords.x < 0 or coords.y > int(config.variant_rows):
		return ""
	for terrain: String in config.terrains:
		if (config.terrains[terrain] as Array).has(float(coords.x)):
			return terrain
	return ""


## Cases d'un terrain (variantes comprises).
static func cells_of(ground: TileMapLayer, terrain: String) -> Array[Vector2i]:
	var config := config_for(ground.tile_set)
	var cells: Array[Vector2i] = []
	if config.is_empty():
		return cells
	for cell in ground.get_used_cells():
		if terrain_at(ground, cell, config) == terrain:
			cells.append(cell)
	return cells


## Pose les variantes dans `ground` et ajoute les calques de bords juste au-dessus de lui.
## `painted` : le sol est aussi redessiné en organique (GroundPainter, juste au-dessus du sol) ;
## les bords qu'il dessine lui-même (règles "painted") ne sont alors pas posés.
## Renvoie les calques de bords (le dernier est le plus haut), vide si le tileset n'a pas de config.
static func dress(ground: TileMapLayer, painted := false) -> Array[TileMapLayer]:
	var layers: Array[TileMapLayer] = []
	var config := config_for(ground.tile_set)
	if config.is_empty():
		return layers

	# Terrains lus avant de changer les variantes (même résultat, mais une seule lecture).
	var terrains := {}
	for cell in ground.get_used_cells():
		terrains[cell] = terrain_at(ground, cell, config)

	var variant_rows := int(config.variant_rows)
	for cell: Vector2i in terrains:
		var coords := ground.get_cell_atlas_coords(cell)
		if coords.y == 0 and terrains[cell] != "":
			var row := variant_for(cell, variant_rows)
			if row > 0:
				ground.set_cell(cell, ground.get_cell_source_id(cell), Vector2i(coords.x, row))

	var index := ground.get_index()
	var rules: Array = config.edge_rules
	if painted and GroundPainter.paint(ground, config) != null:
		index += 1
		rules = rules.filter(func(rule: Dictionary) -> bool: return not rule.get("painted", false))

	var masks := edge_masks()
	var columns := int(config.columns)
	for set_index in config.edge_sets.size():
		var edge_set: Dictionary = config.edge_sets[set_index]
		var cell_masks := _edge_cell_masks(terrains, rules, edge_set.name)
		if cell_masks.is_empty():
			continue
		var layer := TileMapLayer.new()
		layer.name = "Bords_%s" % edge_set.name
		layer.tile_set = ground.tile_set
		layer.collision_enabled = false
		layer.z_index = EDGES_Z
		layer.navigation_enabled = false
		var first_row: int = int(config.first_edge_row) + set_index * ROWS_PER_EDGE_SET
		for cell: Vector2i in cell_masks:
			var tile := masks.find(cell_masks[cell])
			layer.set_cell(cell, 0, Vector2i(tile % columns, first_row + tile / columns))
		ground.add_sibling(layer)
		index += 1
		ground.get_parent().move_child(layer, index)
		layers.append(layer)
	return layers


## Publie le masque des surfaces pour les shaders (paramètres globaux surface_mask et
## surface_mask_rect, voir fx/shaders/surface.gdshaderinc) : un pixel par case, rouge = eau,
## vert = sol où des flaques se forment (seulement dehors).
static func publish_surface_mask(ground: TileMapLayer, outdoor: bool) -> void:
	var image := surface_mask(ground, outdoor)
	var tile_size := Vector2(ground.tile_set.tile_size)
	var used := ground.get_used_rect()
	RenderingServer.global_shader_parameter_set(&"surface_mask", ImageTexture.create_from_image(image))
	RenderingServer.global_shader_parameter_set(&"surface_paint_on", 0.0)  # GroundPainter.publish_surface
	RenderingServer.global_shader_parameter_set(&"surface_mask_rect",
		Vector4(used.position.x * tile_size.x, used.position.y * tile_size.y, used.size.x * tile_size.x, used.size.y * tile_size.y))


static func surface_mask(ground: TileMapLayer, outdoor: bool) -> Image:
	var config := config_for(ground.tile_set)
	var used := ground.get_used_rect()
	var image := Image.create(maxi(used.size.x, 1), maxi(used.size.y, 1), false, Image.FORMAT_RGBA8)
	if config.is_empty():
		return image
	var water: Array = config.get("water", [])
	var puddles: Array = config.get("puddles", []) if outdoor else []
	for cell in ground.get_used_cells():
		var terrain := terrain_at(ground, cell, config)
		var r := 1.0 if water.has(terrain) else 0.0
		var g := 1.0 if puddles.has(terrain) else 0.0
		image.set_pixelv(cell - used.position, Color(r, g, 0.0, 1.0))
	return image


## Vrai s'il y a de l'eau (ou, dehors, un sol à flaques) juste sous `foot` : là où le reflet
## d'un objet posé en `foot` pourrait tomber (sur `depth` pixels vers le bas).
static func has_surface_below(ground: TileMapLayer, foot: Vector2, depth: float, outdoor: bool) -> bool:
	var config := config_for(ground.tile_set)
	if config.is_empty():
		return false
	var surfaces: Array = config.get("water", []).duplicate()
	if outdoor:
		surfaces.append_array(config.get("puddles", []))
	var from := ground.local_to_map(ground.to_local(foot + Vector2(-24, 0)))
	var to := ground.local_to_map(ground.to_local(foot + Vector2(24, depth)))
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			if surfaces.has(terrain_at(ground, Vector2i(x, y), config)):
				return true
	return false


## Masque de bords de chaque case concernée par les règles du jeu `set_name`.
static func _edge_cell_masks(terrains: Dictionary, rules: Array, set_name: String) -> Dictionary:
	var result := {}
	for rule: Dictionary in rules:
		if rule.set != set_name:
			continue
		for cell: Vector2i in terrains:
			if not (rule.on as Array).has(terrains[cell]):
				continue
			var mask := 0
			for bit in NEIGHBORS.size():
				if (rule.from as Array).has(terrains.get(cell + NEIGHBORS[bit], "")):
					mask |= 1 << bit
			if mask:
				result[cell] = result.get(cell, 0) | mask
	for cell: Vector2i in result.keys():
		result[cell] = clean_mask(result[cell])
	return result
