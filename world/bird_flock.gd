class_name BirdFlock
extends Node2D
## Petit groupe d'oiseaux (Bird : moineaux et quelques mésanges) posé sur une rive.
## Ils picorent et boivent ; si le héros approche, le plus proche s'envole et les autres suivent
## en cascade, chacun dans une direction un peu différente, avec un froissement d'ailes. Le
## groupe disparaît une fois tous ses oiseaux partis loin. CritterSpawner en fait revenir un
## autre plus tard, en vol, ailleurs sur la rive (voir `arrive`).
##
## Les oiseaux ne se posent que sur la terre ferme, à une distance de l'eau où la rive peinte
## (fx/shaders/ground_paint.gdshader, qui s'écarte jusqu'à 13 px du bord des cases) ne les
## recouvre jamais. Le nœud est trié en Y avec ses oiseaux, parmi les autres objets de la carte.

signal scattered

const ALARM_DISTANCE := 85.0  ## Le héros plus près d'un oiseau : tout le groupe s'envole
const SIZE := Vector2i(4, 7)  ## Nombre d'oiseaux (min, max)
const LOW_SIZE := Vector2i(3, 4)  ## En qualité basse
const TIT_SHARE := 0.3  ## Part de mésanges (le reste : moineaux)
const SPREAD := Vector2(24.0, 12.0)  ## Demi-taille du groupe autour de son point de rive
const SPACING := 7.0  ## Écart minimal entre deux oiseaux posés (pixels, la hauteur compte double)
const CASCADE := Vector2(0.05, 0.3)  ## Retard de départ des oiseaux après le premier (secondes)
const LEAVE_DISTANCE := 420.0  ## Un oiseau parti à cette distance de la rive disparaît
const SHORE_MARGIN := 14.0  ## Distance minimale aux cases d'eau (la rive peinte bouge de 13 px)
const SHORE_REACH := 34.0  ## Distance maximale : ils restent au bord de l'eau
const WINGS_HEARD := 300.0  ## Au-delà, on n'entend pas l'envol
## Terrains où ils se posent (pas l'eau, ni les murs, ni les ponts).
const STAND_TERRAINS: Array[String] = ["herbe", "sous_bois", "terre", "chemin", "dalles"]

var ground: TileMapLayer
var avoid: Array[Rect2] = []  ## Zones à laisser libres (pied des objets), repère du parent
var water_dir := Vector2.ZERO  ## Direction de l'eau depuis le point de rive

var _config: Dictionary
var _scattered := false
var _rng := RandomNumberGenerator.new()


## Points de rive de la carte : centre de chaque case de terre ferme voisine (4-voisinage)
## d'une case d'eau, hors des zones `avoid`. [{"position": Vector2, "water": Vector2}], dans le
## repère du parent du sol (celui des objets).
static func shore_spots(map_ground: TileMapLayer, avoid_rects: Array[Rect2] = []) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	var config := GroundDressing.config_for(map_ground.tile_set)
	if config.is_empty():
		return spots
	var water: Array = config.get("water", [])
	for cell in map_ground.get_used_cells():
		if not STAND_TERRAINS.has(GroundDressing.terrain_at(map_ground, cell, config)):
			continue
		var toward := Vector2.ZERO
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if water.has(GroundDressing.terrain_at(map_ground, cell + side, config)):
				toward += Vector2(side)
		if toward == Vector2.ZERO:
			continue
		var spot := map_ground.position + map_ground.map_to_local(cell)
		if avoid_rects.any(func(rect: Rect2) -> bool: return rect.has_point(spot)):
			continue
		spots.append({"position": spot, "water": toward.normalized()})
	return spots


## Distance (pixels) entre `point` (repère du parent du sol) et la case d'eau la plus proche,
## cherchée sur deux cases autour ; INF s'il n'y en a pas.
static func distance_to_water(map_ground: TileMapLayer, config: Dictionary, point: Vector2) -> float:
	var water: Array = config.get("water", [])
	var tile := Vector2(map_ground.tile_set.tile_size)
	var local := point - map_ground.position
	var cell := map_ground.local_to_map(local)
	var best := INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var other := cell + Vector2i(dx, dy)
			if not water.has(GroundDressing.terrain_at(map_ground, other, config)):
				continue
			var rect := Rect2(Vector2(other) * tile, tile)
			best = minf(best, local.distance_to(local.clamp(rect.position, rect.end)))
	return best


## Groupe de `count` oiseaux autour du point de rive `spot` (voir `shore_spots`), pas encore
## ajouté à la scène ; null s'il n'y a pas la place pour au moins deux oiseaux.
static func create(map_ground: TileMapLayer, spot: Dictionary, count: int, avoid_rects: Array[Rect2] = []) -> BirdFlock:
	var flock := BirdFlock.new()
	flock.ground = map_ground
	flock.avoid = avoid_rects
	flock.position = spot.position
	flock.water_dir = spot.water
	flock._config = GroundDressing.config_for(map_ground.tile_set)
	flock._rng.randomize()
	for i in count:
		for attempt in 12:
			var offset := Vector2(flock._rng.randf_range(-1.0, 1.0), flock._rng.randf_range(-1.0, 1.0)) * SPREAD
			offset = offset.round()
			if not flock.can_stand(offset) or not flock._has_room(offset):
				continue
			var bird := Bird.new()
			bird.species = Bird.Species.TIT if flock._rng.randf() < TIT_SHARE else Bird.Species.SPARROW
			bird.position = offset
			bird.water_dir = flock.water_dir
			bird.can_stand = flock.can_stand
			flock.add_child(bird)
			break
	if flock.get_child_count() < 2:
		flock.free()
		return null
	return flock


## Nombre d'oiseaux d'un nouveau groupe, selon la qualité des effets.
static func pick_size(rng: RandomNumberGenerator) -> int:
	var size := LOW_SIZE if Settings.quality == Settings.Quality.LOW else SIZE
	return rng.randi_range(size.x, size.y)


func _ready() -> void:
	y_sort_enabled = true


## Vrai si un oiseau peut se tenir en `offset` (repère du groupe) : terre ferme au bord de
## l'eau, pas dans une zone à laisser libre.
func can_stand(offset: Vector2) -> bool:
	var point := position + offset
	var cell := ground.local_to_map(point - ground.position)
	if not STAND_TERRAINS.has(GroundDressing.terrain_at(ground, cell, _config)):
		return false
	var distance := distance_to_water(ground, _config, point)
	if distance < SHORE_MARGIN or distance > SHORE_REACH:
		return false
	return not avoid.any(func(rect: Rect2) -> bool: return rect.has_point(point))


## Vrai si aucun oiseau du groupe n'est déjà posé trop près de `offset`.
func _has_room(offset: Vector2) -> bool:
	for bird in birds():
		if ((bird.position - offset) * Vector2(1.0, 2.0)).length() < SPACING:
			return false
	return true


## Les oiseaux arrivent en vol de la direction `from_dir`, à `distance` pixels, un par un.
func arrive(from_dir: Vector2, distance: float) -> void:
	var delay := 0.0
	for bird in birds():
		var from := bird.position + from_dir.rotated(_rng.randf_range(-0.25, 0.25)) * distance * _rng.randf_range(0.9, 1.1)
		bird.fly_in(from, delay)
		delay += _rng.randf_range(0.05, 0.35)


func birds() -> Array[Bird]:
	var result: Array[Bird] = []
	for child in get_children():
		if child is Bird:
			result.append(child)
	return result


func is_scattered() -> bool:
	return _scattered


## Tout le groupe s'envole, à l'opposé de `threat` (repère du groupe) : le plus proche d'abord.
## `heard_from` : distance de l'oreille (le héros) pour le volume ; par défaut, celle de `threat`.
func scatter(threat: Vector2, heard_from := -1.0) -> void:
	if _scattered:
		return
	_scattered = true
	var flock := birds()
	flock.sort_custom(func(a: Bird, b: Bird) -> bool:
		return a.position.distance_squared_to(threat) < b.position.distance_squared_to(threat))
	var delay := 0.0
	for bird in flock:
		bird.take_off(threat, delay)
		delay += _rng.randf_range(CASCADE.x, CASCADE.y) / maxf(1.0, flock.size() * 0.35)
	var heard := threat.length() if heard_from < 0.0 else heard_from
	if heard < WINGS_HEARD:
		AudioManager.play_wings(lerpf(-11.0, -26.0, heard / WINGS_HEARD))
	scattered.emit()


## Le groupe s'en va de lui-même (le soir, sous l'averse) : vers une direction au hasard.
func leave() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var threat := Vector2.from_angle(_rng.randf() * TAU) * 60.0
	scatter(threat, to_local(player.global_position).length() if player else INF)


func _process(_delta: float) -> void:
	if _scattered:
		for bird in birds():
			if bird.position.length() > LEAVE_DISTANCE:
				bird.queue_free()
		if get_child_count() == 0 or birds().all(func(bird: Bird) -> bool: return bird.is_queued_for_deletion()):
			queue_free()
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var threat := to_local(player.global_position)
	for bird in birds():
		if bird.position.distance_to(threat) < ALARM_DISTANCE:
			scatter(threat)
			return
