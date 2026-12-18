class_name Shore
extends RefCounted
## Rives et points d'eau d'une carte, d'après les cases du sol (terrain "eau" de la config du
## tileset). Partagé par les oiseaux (BirdFlock), les poissons (FishPond) et la pêche
## (FishingSpot). Les positions sont dans le repère du parent du sol (celui des objets).
##
## La rive peinte (fx/shaders/ground_paint.gdshader) s'écarte jusqu'à 13 px du bord des cases,
## d'un côté comme de l'autre : ce qui doit rester sur la terre ferme se tient à au moins
## 14 px des cases d'eau.

## Terrains de terre ferme où l'on se tient au bord de l'eau (pas les murs ni les ponts).
const STAND_TERRAINS: Array[String] = ["herbe", "sous_bois", "terre", "chemin", "dalles"]
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


## Points de rive : centre de chaque case de terre ferme voisine (4-voisinage) d'une case
## d'eau, hors des zones `avoid`. [{"position": Vector2, "water": Vector2 (direction de l'eau)}].
static func spots(ground: TileMapLayer, avoid: Array[Rect2] = []) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var config := GroundDressing.config_for(ground.tile_set)
	if config.is_empty():
		return result
	var water: Array = config.get("water", [])
	for cell in ground.get_used_cells():
		if not STAND_TERRAINS.has(GroundDressing.terrain_at(ground, cell, config)):
			continue
		var toward := Vector2.ZERO
		for side in SIDES:
			if water.has(GroundDressing.terrain_at(ground, cell + side, config)):
				toward += Vector2(side)
		if toward == Vector2.ZERO:
			continue
		var spot := ground.position + ground.map_to_local(cell)
		if avoid.any(func(rect: Rect2) -> bool: return rect.has_point(spot)):
			continue
		result.append({"position": spot, "water": toward.normalized()})
	return result


## Distance (pixels) entre `point` et la case d'eau la plus proche, cherchée sur deux cases
## autour ; INF s'il n'y en a pas.
static func distance_to_water(ground: TileMapLayer, config: Dictionary, point: Vector2) -> float:
	var water: Array = config.get("water", [])
	var tile := Vector2(ground.tile_set.tile_size)
	var local := point - ground.position
	var cell := ground.local_to_map(local)
	var best := INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var other := cell + Vector2i(dx, dy)
			if not water.has(GroundDressing.terrain_at(ground, other, config)):
				continue
			var rect := Rect2(Vector2(other) * tile, tile)
			best = minf(best, local.distance_to(local.clamp(rect.position, rect.end)))
	return best


## Vrai si `local` (repère du sol) est sur une des cases `cells` (Vector2i → true), à au moins
## `margin` pixels du bord de toute case qui n'en fait pas partie (la rive).
static func clear_of_banks(cells: Dictionary, tile: Vector2, local: Vector2, margin: float) -> bool:
	var cell := Vector2i((local / tile).floor())
	if not cells.has(cell):
		return false
	var inside := local - Vector2(cell) * tile
	if inside.x < margin and not cells.has(cell + Vector2i.LEFT):
		return false
	if inside.x > tile.x - margin and not cells.has(cell + Vector2i.RIGHT):
		return false
	if inside.y < margin and not cells.has(cell + Vector2i.UP):
		return false
	if inside.y > tile.y - margin and not cells.has(cell + Vector2i.DOWN):
		return false
	return true


## Vrai si `point` est sur une case d'eau.
static func is_water(ground: TileMapLayer, config: Dictionary, point: Vector2) -> bool:
	var cell := ground.local_to_map(point - ground.position)
	return (config.get("water", []) as Array).has(GroundDressing.terrain_at(ground, cell, config))


## Points d'eau : les cases d'eau reliées entre elles (4-voisinage ; un pont coupe une
## rivière en deux). Un tableau de cases par point d'eau, le plus grand d'abord.
static func water_bodies(ground: TileMapLayer) -> Array[Array]:
	var bodies: Array[Array] = []
	var config := GroundDressing.config_for(ground.tile_set)
	if config.is_empty():
		return bodies
	var water: Array = config.get("water", [])
	var left := {}
	for cell in ground.get_used_cells():
		if water.has(GroundDressing.terrain_at(ground, cell, config)):
			left[cell] = true
	while not left.is_empty():
		var start: Vector2i = left.keys()[0]
		left.erase(start)
		var body: Array[Vector2i] = [start]
		var i := 0
		while i < body.size():
			for side in SIDES:
				var next := body[i] + side
				if left.has(next):
					left.erase(next)
					body.append(next)
			i += 1
		bodies.append(body)
	bodies.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	return bodies
