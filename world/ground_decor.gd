class_name GroundDecor
extends Node2D
## Détails semés sur le sol d'une carte au chargement : cailloux, touffes, fleurs, feuilles
## mortes, champignons... (assets/props/sol, une image = une variante). Rien n'est posé à la main :
## chaque case de 16 px tire au hasard (toujours le même tirage pour la même case) un détail
## parmi ceux de son terrain, selon les densités du bloc "decor" du .json du tileset.
## - loin des bords de terrain (le sol organique les fait onduler) et des trous (eau, murs) ;
## - pas sous les maisons, ni au pied des arbres, PNJ, coffres et sorties ;
## - dessiné à plat sous les personnages, par morceaux de carte (seuls ceux à l'écran sont dessinés) ;
## - touffes d'herbe et fleurs au vent, comme les arbres (fx/shaders/grass_sway.gdshader).

const FOLDER := "sol"
const CELL := 16  ## Une chance de détail par case de CELL pixels
const CHUNK := 256  ## Taille des morceaux dessinés
const OBJECT_CLEARANCE := Vector2(26, 18)  ## Zone laissée libre autour du pied d'un objet
## Distance minimale au bord d'un autre terrain (gros détails : plus loin).
const EDGE_MARGIN := {"stone_flat": 12.0, "dirt_patch": 13.0, "tuft": 9.0}
const DEFAULT_MARGIN := 7.0
## Détails qui se balancent au vent (dessinés dans des morceaux à part, avec le shader).
const SWAYING: Array[String] = ["tuft", "flowers"]
const SWAY_SHADER := preload("res://fx/shaders/grass_sway.gdshader")


## Détails de la carte : [{tag, frame, position (centre, dans le repère de la carte), flip, tint}],
## triés de haut en bas. `avoid` : zones laissées libres, dans le même repère.
static func scatter(ground: TileMapLayer, config: Dictionary, avoid: Array[Rect2]) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var decor: Dictionary = config.get("decor", {})
	if decor.is_empty():
		return items
	var tile := Vector2(ground.tile_set.tile_size)
	var per_tile := int(tile.x) / CELL
	var tints: Dictionary = config.get("decor_tint", {})
	var frames := {}
	for terrain: String in decor:
		for tag: String in decor[terrain]:
			frames[tag] = AsepriteSheet.durations(FOLDER, tag).size()
	for cell in ground.get_used_cells():
		var terrain := GroundDressing.terrain_at(ground, cell, config)
		var densities: Dictionary = decor.get(terrain, {})
		if densities.is_empty():
			continue
		var tint := Color.WHITE
		if tints.has(terrain):
			tint = Color(tints[terrain][0], tints[terrain][1], tints[terrain][2])
		for sy in per_tile:
			for sx in per_tile:
				var sub := cell * per_tile + Vector2i(sx, sy)
				var roll := _hash01(sub, 1)
				var tag := ""
				for candidate: String in densities:
					roll -= float(densities[candidate])
					if roll < 0.0:
						tag = candidate
						break
				if tag == "":
					continue
				var local := Vector2(sub * CELL) + Vector2(_hash01(sub, 2), _hash01(sub, 3)) * CELL
				var position := ground.position + local
				if _edge_clearance(ground, cell, terrain, local, config) < EDGE_MARGIN.get(tag, DEFAULT_MARGIN):
					continue
				if avoid.any(func(rect: Rect2) -> bool: return rect.has_point(position)):
					continue
				items.append({"tag": tag, "frame": int(_hash01(sub, 4) * frames[tag]) % maxi(frames[tag], 1),
					"position": position.floor(), "flip": _hash01(sub, 5) < 0.5, "tint": tint})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.position.y < b.position.y)
	return items


## Zones à laisser libres : emprise des maisons, pied des autres objets (objets posés à
## l'origine de la carte, comme le nœud Objects).
static func avoid_rects(objects: Node) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for child in objects.get_children():
		if not child is Node2D:
			continue
		if child is House:
			var base: Rect2 = child._marker(&"base")
			base.position += child.position
			rects.append(base.grow(6))
		else:
			rects.append(Rect2(child.position - OBJECT_CLEARANCE * Vector2(0.5, 0.7), OBJECT_CLEARANCE))
	return rects


## Pose les détails de la carte, juste au-dessus de `below` (le haut du sol). Null si rien à semer.
static func create(ground: TileMapLayer, objects: Node, below: Node) -> GroundDecor:
	var items := scatter(ground, GroundDressing.config_for(ground.tile_set), avoid_rects(objects))
	if items.is_empty():
		return null
	var decor := GroundDecor.new()
	decor.name = "DetailsSol"
	decor.z_index = GroundDressing.EDGES_Z
	var sway := ShaderMaterial.new()
	sway.shader = SWAY_SHADER
	var chunks := {}
	for item in items:
		var swaying := SWAYING.has(item.tag)
		var key := [Vector2i((item.position / CHUNK).floor()), swaying]
		if not chunks.has(key):
			var chunk := _Chunk.new()
			if swaying:
				chunk.material = sway
			chunks[key] = chunk
			decor.add_child(chunk)
		chunks[key].items.append(item)
	below.add_sibling(decor)
	return decor


## Hachage de la case et d'un numéro de tirage, entre 0 et 1.
static func _hash01(cell: Vector2i, salt: int) -> float:
	var h := (cell.x * 73856093) ^ (cell.y * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(posmod(h, 1 << 20)) / float(1 << 20)


## Distance (en pixels) entre `local` et la plus proche case voisine d'un autre terrain.
static func _edge_clearance(ground: TileMapLayer, cell: Vector2i, terrain: String, local: Vector2, config: Dictionary) -> float:
	var tile := Vector2(ground.tile_set.tile_size)
	var best := INF
	for offset in GroundDressing.NEIGHBORS:
		var other := cell + offset
		if ground.get_cell_source_id(other) == -1:
			continue  # hors de la carte : pas un bord
		if GroundDressing.terrain_at(ground, other, config) == terrain:
			continue
		var rect := Rect2(Vector2(other) * tile, tile)
		var nearest := local.clamp(rect.position, rect.end)
		best = minf(best, local.distance_to(nearest))
	return best


## Un morceau de carte : ses détails, dessinés une fois.
class _Chunk:
	extends Node2D

	var items: Array[Dictionary] = []
	## Les bandes restent référencées : le dessin ne garde que leur RID, une texture libérée
	## après _draw() s'afficherait en carré blanc.
	var _textures := {}

	func _draw() -> void:
		for item in items:
			if not _textures.has(item.tag):
				_textures[item.tag] = AsepriteSheet.strip(FOLDER, item.tag)
			var texture: Texture2D = _textures[item.tag]
			if texture == null:
				continue
			var size := AsepriteSheet.frame_size(FOLDER, item.tag)
			var source := Rect2(Vector2(item.frame * size.x, 0), size)
			draw_set_transform(item.position, 0.0, Vector2(-1.0 if item.flip else 1.0, 1.0))
			draw_texture_rect_region(texture, Rect2(-size / 2.0, size), source, item.tint)
		draw_set_transform(Vector2.ZERO)
