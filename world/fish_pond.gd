class_name FishPond
extends Node2D
## Un point d'eau d'une carte (cases d'eau reliées : voir Shore.water_bodies) et ses poissons.
## Il en garde quelques-uns, tirés parmi les espèces du lieu, de l'heure et du temps
## (FishTable). Un poisson pris ou enfui est remplacé un peu plus tard, loin du héros ; de
## temps en temps, un poisson qui n'a plus rien à faire là (la nuit tombe, la pluie cesse)
## s'en va. Un seul poisson légendaire à la fois sur toute la carte.
## Les flaques de pluie n'ont pas de poissons : ce ne sont pas des cases d'eau.
## Dessiné au-dessus de l'eau, sous les reflets et les bords du sol (z_index Z).

const Z := -3
const FISH_PER_CELLS := 5  ## Un poisson pour ce nombre de cases d'eau
const COUNT := Vector2i(3, 6)  ## Nombre de poissons (min, max) d'un point d'eau assez grand
const MIN_CELLS := 4  ## Plus petit point d'eau qui a des poissons
const RESPAWN_DELAY := Vector2(20.0, 40.0)  ## Après une prise ou une fuite
const SPAWN_AWAY := 120.0  ## Un nouveau poisson apparaît au moins à cette distance du héros
const CHECK_EVERY := 30.0  ## Les poissons qui ne correspondent plus à l'heure ou au temps s'en vont
const EDGE_MARGIN := 6.0  ## Distance au bord des cases de terre (la rive peinte cache le reste)
const SWIM_REACH := 90.0  ## Distance maximale d'un trajet de nage
const GROUP := &"fish_pond"

var ground: TileMapLayer
var place := ""  ## Nom de la carte (FishData.places)
var cells: Array[Vector2i] = []

var _cell_set := {}
var _tile := Vector2(32, 32)
var _rng := RandomNumberGenerator.new()
var _respawns: Array[float] = []  ## Secondes avant chaque poisson à faire revenir
var _check := CHECK_EVERY


## Un point d'eau par groupe de cases d'eau assez grand.
static func create_all(map_ground: TileMapLayer, map_place: String) -> Array[FishPond]:
	var ponds: Array[FishPond] = []
	for body in Shore.water_bodies(map_ground):
		if body.size() < MIN_CELLS:
			continue
		var pond := FishPond.new()
		pond.ground = map_ground
		pond.place = map_place
		pond.cells.assign(body)
		ponds.append(pond)
	return ponds


func _ready() -> void:
	_rng.randomize()
	add_to_group(GROUP)
	z_index = Z
	position = Vector2.ZERO
	_tile = Vector2(ground.tile_set.tile_size)
	for cell in cells:
		_cell_set[cell] = true
	for i in wanted_count():
		_spawn(true)


## Nombre de poissons voulus (moitié en qualité basse).
func wanted_count() -> int:
	var amount := clampi(cells.size() / FISH_PER_CELLS, COUNT.x, COUNT.y)
	if Settings.quality == Settings.Quality.LOW:
		amount = maxi(1, amount / 2)
	return amount


func fishes() -> Array[Fish]:
	var result: Array[Fish] = []
	for child in get_children():
		if child is Fish and not child.is_queued_for_deletion():
			result.append(child)
	return result


## Vrai si un poisson peut nager en `point` (repère du point d'eau = celui des objets) :
## sur une de ses cases, pas trop près d'une case de terre.
func can_swim(point: Vector2) -> bool:
	var local := point - ground.position
	var cell := Vector2i((local / _tile).floor())
	if not _cell_set.has(cell):
		return false
	var inside := local - Vector2(cell) * _tile
	if inside.x < EDGE_MARGIN and not _cell_set.has(cell + Vector2i.LEFT):
		return false
	if inside.x > _tile.x - EDGE_MARGIN and not _cell_set.has(cell + Vector2i.RIGHT):
		return false
	if inside.y < EDGE_MARGIN and not _cell_set.has(cell + Vector2i.UP):
		return false
	if inside.y > _tile.y - EDGE_MARGIN and not _cell_set.has(cell + Vector2i.DOWN):
		return false
	return true


## Trajet en ligne droite tout entier dans l'eau.
func path_clear(from: Vector2, to: Vector2) -> bool:
	var steps := ceili(from.distance_to(to) / 6.0)
	for i in range(1, steps + 1):
		if not can_swim(from.lerp(to, float(i) / steps)):
			return false
	return true


## Un point au hasard du point d'eau (null si aucun trouvé).
func random_point(rng: RandomNumberGenerator) -> Variant:
	for attempt in 16:
		var cell: Vector2i = cells[rng.randi() % cells.size()]
		var point := ground.position + (Vector2(cell) + Vector2(rng.randf(), rng.randf())) * _tile
		if can_swim(point):
			return point
	return null


## Prochain point de nage depuis `from`, atteignable en ligne droite ; `from` si aucun.
func swim_target(from: Vector2, rng: RandomNumberGenerator) -> Vector2:
	for attempt in 8:
		var point := from + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(16.0, SWIM_REACH)
		if can_swim(point) and path_clear(from, point):
			return point
	return from


## Point loin de `danger`, en partant de `from` (fuite).
func far_point(from: Vector2, danger: Vector2, rng: RandomNumberGenerator) -> Vector2:
	var best := from
	var best_distance := from.distance_to(danger)
	for attempt in 12:
		var point := from + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, SWIM_REACH)
		if not can_swim(point) or not path_clear(from, point):
			continue
		var distance := point.distance_to(danger)
		if distance > best_distance:
			best = point
			best_distance = distance
	return best


## Poisson disponible le plus proche de `point` à moins de `radius` (null s'il n'y en a pas).
func nearest_fish(point: Vector2, radius: float) -> Fish:
	var nearest: Fish = null
	var best := radius
	for fish in fishes():
		var distance := fish.position.distance_to(point)
		if fish.is_available() and distance < best:
			best = distance
			nearest = fish
	return nearest


func _process(delta: float) -> void:
	for i in range(_respawns.size() - 1, -1, -1):
		_respawns[i] -= delta
		if _respawns[i] <= 0.0:
			_respawns.remove_at(i)
			_spawn(false)
	_check -= delta
	if _check <= 0.0:
		_check = CHECK_EVERY
		_send_away_one_out_of_place()


## Un poisson dont l'espèce n'a plus rien à faire là s'en va (il sera remplacé).
func _send_away_one_out_of_place() -> void:
	for fish in fishes():
		if fish.state != Fish.State.LEAVING and fish.data.chance(place, DayCycle.hour, Weather.rain) <= 0.0:
			fish.leave()
			return


func _spawn(instant: bool) -> void:
	if fishes().size() >= wanted_count():
		return
	var data := FishTable.pick(place, DayCycle.hour, Weather.rain, _rng, _legendary_swimming())
	if data == null:
		_respawns.append(_rng.randf_range(RESPAWN_DELAY.x, RESPAWN_DELAY.y))  # rien ne nage : on réessaie plus tard
		return
	var hero := get_tree().get_first_node_in_group("player") as Node2D
	var point: Variant = null
	for attempt in 6:
		point = random_point(_rng)
		if point == null or instant or hero == null or to_local(hero.global_position).distance_to(point) >= SPAWN_AWAY:
			break
	if point == null:
		return
	var fish := Fish.new()
	fish.data = data
	fish.pond = self
	fish.position = point
	fish.gone.connect(_on_fish_gone)
	add_child(fish)
	fish.appear(instant)


func _legendary_swimming() -> bool:
	for pond in get_tree().get_nodes_in_group(GROUP):
		for fish: Fish in pond.fishes():
			if fish.data.is_legendary():
				return true
	return false


func _on_fish_gone(_fish: Fish) -> void:
	_respawns.append(_rng.randf_range(RESPAWN_DELAY.x, RESPAWN_DELAY.y))
