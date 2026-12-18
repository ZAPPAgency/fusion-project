class_name RiverFlow
extends RefCounted
## Courant de l'eau d'une carte, d'après les cases du sol : l'eau coule vers l'embouchure, les
## cases d'eau du bord de la carte côté `downstream` (GameMap.river_downstream). Chaque case
## d'eau reliée à une embouchure (4-voisinage, le courant passe sous les ponts) suit le plus
## court chemin vers elle, donc la rivière tourne avec ses méandres. L'eau qui n'en a pas (une
## mare) est dormante : courant nul. Le courant ralentit près des rives.
## Sert aux feuilles tombées dans l'eau (FallingLeaf). Les positions sont dans le repère du
## parent du sol (celui des objets), comme pour Shore.

const EDGE_MARGIN := 6.0  ## Distance au bord des cases de terre où un objet flotte encore (comme les poissons)
const BANK_SLOW := 0.35  ## Vitesse du courant contre la rive (1 = au milieu de la rivière)

var ground: TileMapLayer
var downstream := Vector2.ZERO

var _tile := Vector2(32, 32)
var _cells := {}  ## Cases où l'eau passe (eau et ponts) → true
var _bridge := {}  ## Cases de pont → true
var _water: Array[Vector2i] = []  ## Cases d'eau (sans les ponts)
var _flow := {}  ## Case → vitesse du courant (longueur 0 à 1)


## Courant de `map_ground`, vers `toward` (zéro : toute l'eau est dormante).
static func build(map_ground: TileMapLayer, toward: Vector2) -> RiverFlow:
	var flow := RiverFlow.new()
	flow.ground = map_ground
	flow.downstream = toward
	flow._tile = Vector2(map_ground.tile_set.tile_size)
	var config := GroundDressing.config_for(map_ground.tile_set)
	if config.is_empty():
		return flow
	var water: Array = config.get("water", [])
	for cell in map_ground.get_used_cells():
		var terrain := GroundDressing.terrain_at(map_ground, cell, config)
		if water.has(terrain):
			flow._cells[cell] = true
			flow._water.append(cell)
		elif terrain == "pont":
			flow._cells[cell] = true
			flow._bridge[cell] = true
	flow._compute(map_ground.get_used_rect())
	return flow


## Distance de chaque case à l'embouchure (parcours en largeur), puis direction du courant :
## vers les voisines plus proches de l'embouchure.
func _compute(used: Rect2i) -> void:
	if downstream == Vector2.ZERO:
		return
	var out := Vector2i(roundi(signf(downstream.x)), 0) if absf(downstream.x) >= absf(downstream.y) \
		else Vector2i(0, roundi(signf(downstream.y)))
	var distance := {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in _cells:
		if not used.has_point(cell + out):
			distance[cell] = 0
			queue.append(cell)
	var i := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		for side in Shore.SIDES:
			var next := cell + side
			if _cells.has(next) and not distance.has(next):
				distance[next] = distance[cell] + 1
				queue.append(next)
	for cell: Vector2i in distance:
		var direction := Vector2(out) if distance[cell] == 0 else Vector2.ZERO
		for side in Shore.SIDES:
			if distance.get(cell + side, INF) < distance[cell]:
				direction += Vector2(side)
		_flow[cell] = direction.normalized() * lerpf(BANK_SLOW, 1.0, _openness(cell))
	# Juste au-delà de l'embouchure : de l'eau hors de la carte, pour que ce qui flotte la quitte.
	for cell: Vector2i in distance:
		if distance[cell] == 0 and not _bridge.has(cell):
			_cells[cell + out] = true
			_flow[cell + out] = _flow[cell]


## Part des 8 cases voisines où l'eau passe : 1 au milieu de la rivière, moins contre la rive.
func _openness(cell: Vector2i) -> float:
	var open := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dy != 0) and _cells.has(cell + Vector2i(dx, dy)):
				open += 1
	return open / 8.0


## Courant en `point` (longueur 0 à 1), interpolé entre les centres des cases pour des virages
## doux ; zéro hors de l'eau et sur l'eau dormante.
func velocity_at(point: Vector2) -> Vector2:
	var grid := (point - ground.position) / _tile - Vector2(0.5, 0.5)
	var base := Vector2i(grid.floor())
	var t := grid - Vector2(base)
	var total := Vector2.ZERO
	var weight := 0.0
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var cell := base + corner
		if not _cells.has(cell):
			continue
		var w := (t.x if corner.x == 1 else 1.0 - t.x) * (t.y if corner.y == 1 else 1.0 - t.y)
		total += (_flow.get(cell, Vector2.ZERO) as Vector2) * w
		weight += w
	return total / weight if weight > 0.0 else Vector2.ZERO


## Vrai si un objet peut flotter en `point` : sur l'eau (ou sous un pont), assez loin de la rive.
func can_float(point: Vector2) -> bool:
	return Shore.clear_of_banks(_cells, _tile, point - ground.position, EDGE_MARGIN)


## Vrai si `point` est sous un pont.
func is_under_bridge(point: Vector2) -> bool:
	return _bridge.has(Vector2i(((point - ground.position) / _tile).floor()))


## Vrai si la carte a de l'eau.
func has_water() -> bool:
	return not _water.is_empty()


## Point flottant au hasard dans `view` (hors des ponts), ou null si aucun trouvé.
func random_point(view: Rect2, rng: RandomNumberGenerator) -> Variant:
	var visible: Array[Vector2i] = []
	for cell in _water:
		if view.has_point(ground.position + (Vector2(cell) + Vector2(0.5, 0.5)) * _tile):
			visible.append(cell)
	if visible.is_empty():
		return null
	for attempt in 12:
		var cell := visible[rng.randi() % visible.size()]
		var point := ground.position + (Vector2(cell) + Vector2(rng.randf(), rng.randf())) * _tile
		if view.has_point(point) and can_float(point) and not is_under_bridge(point):
			return point
	return null
