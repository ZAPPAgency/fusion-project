class_name CritterSpawner
extends Node
## Fait vivre la forêt : garde quelques animaux (Critter) autour du héros. Ils apparaissent hors
## de l'écran, sur le sous-bois ou un chemin, et disparaissent une fois loin. Les écureuils ne
## sortent que le jour ; moins d'animaux la nuit et en qualité basse.
## Garde aussi des groupes d'oiseaux (BirdFlock) au bord de l'eau : posés au chargement, loin du
## héros ; après un envol, un autre groupe revient en vol un peu plus tard, ailleurs sur la rive.
## Le soir ils s'en vont dormir, et sous une forte averse il en reste moins.

const CHECK_EVERY := 2.0
const SPAWN_DISTANCE := Vector2(340, 420)  ## Juste hors de l'écran (640 × 360)
const RETURN_DELAY := Vector2(30.0, 60.0)  ## Après un envol, attente avant qu'un groupe revienne
const NEXT_ARRIVAL := 12.0  ## Attente minimale entre deux arrivées
const FIRST_FLOCK_DISTANCE := 220.0  ## Au chargement, groupes posés au moins à cette distance du héros
const RETURN_DISTANCE := 200.0  ## Un groupe qui revient se pose au moins à cette distance
const ARRIVAL_DISTANCE := 280.0  ## D'où il arrive en vol (hors de l'écran)
const FLOCK_GAP := 96.0  ## Distance minimale entre deux groupes
const HEAVY_RAIN := 0.6  ## Pluie (Weather.rain) qui fait partir la moitié des groupes

var objects: Node2D  ## Le nœud trié en Y où ranger les animaux
var ground: TileMapLayer
var area: Rect2
var counts := {}  ## Critter.Kind → nombre voulu autour du héros, le jour
var terrains: Array = ["sous_bois", "chemin", "herbe", "terre"]
var bird_flocks := 0  ## Groupes d'oiseaux voulus au bord de l'eau, le jour

var _timer := 0.5
var _rng := RandomNumberGenerator.new()
var _shore: Array[Dictionary] = []
var _avoid: Array[Rect2] = []
var _shore_ready := false
var _flocks_started := false
var _flock_timer := 0.0
var _last_spot := Vector2.INF
var _tile_config := {}


func _ready() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_EVERY
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	_update_flocks(player.global_position)
	var present := {}
	for child in objects.get_children():
		if child is Critter:
			present[child.kind] = present.get(child.kind, 0) + 1
	for animal: Critter.Kind in counts:
		if present.get(animal, 0) < wanted(animal):
			_spawn(animal, player.global_position)
			return  # un seul à la fois : ils arrivent petit à petit


## Combien d'animaux de cette espèce à cette heure et à cette qualité.
func wanted(animal: Critter.Kind) -> int:
	var day := DayCycle.daylight()
	var amount: float = counts[animal]
	if animal == Critter.Kind.ECUREUIL:
		amount *= smoothstep(0.3, 0.7, day)  # les écureuils dorment la nuit
	else:
		amount *= lerpf(0.5, 1.0, day)
	if Settings.quality == Settings.Quality.LOW:
		amount *= 0.5
	return roundi(amount)


## Combien de groupes d'oiseaux à cette heure et par ce temps (aucun la nuit).
func wanted_flocks() -> int:
	var amount := roundi(bird_flocks * smoothstep(0.3, 0.7, DayCycle.daylight()))
	if Weather.rain > HEAVY_RAIN:
		amount = floori(amount * 0.5)  # ils s'abritent
	return amount


## Fait partir les groupes en trop, ou en fait venir un quand il en manque.
func _update_flocks(around: Vector2) -> void:
	if bird_flocks <= 0:
		return
	if not _shore_ready:
		_shore_ready = true
		_avoid = GroundDecor.avoid_rects(objects)
		_shore = Shore.spots(ground, _avoid)
	if _shore.is_empty():
		return
	var settled: Array[BirdFlock] = []
	for child in objects.get_children():
		if child is BirdFlock and not child.is_scattered():
			settled.append(child)
	var wanted := wanted_flocks()
	if settled.size() > wanted:
		settled[0].leave()
		return
	if not _flocks_started:  # au chargement : tous les groupes déjà posés, loin du héros
		_flocks_started = true
		for i in wanted - settled.size():
			var flock := _spawn_flock(around, FIRST_FLOCK_DISTANCE, settled)
			if flock:
				settled.append(flock)
		return
	_flock_timer -= CHECK_EVERY
	if settled.size() >= wanted or _flock_timer > 0.0:
		return
	var flock := _spawn_flock(around, RETURN_DISTANCE, settled)
	if flock:
		var from := (flock.position - objects.to_local(around)).normalized().rotated(_rng.randf_range(-0.8, 0.8))
		flock.arrive(from, ARRIVAL_DISTANCE)
		_flock_timer = NEXT_ARRIVAL


## Pose un groupe sur un point de rive à plus de `min_distance` du héros, loin des autres
## groupes et si possible ailleurs que le précédent. Null si aucun point ne convient.
func _spawn_flock(around: Vector2, min_distance: float, others: Array[BirdFlock]) -> BirdFlock:
	var hero := objects.to_local(around)
	var candidates := _shore.filter(func(spot: Dictionary) -> bool:
		if spot.position.distance_to(hero) < min_distance:
			return false
		return others.all(func(other: BirdFlock) -> bool: return other.position.distance_to(spot.position) > FLOCK_GAP))
	var fresh := candidates.filter(func(spot: Dictionary) -> bool: return spot.position.distance_to(_last_spot) > FLOCK_GAP)
	if not fresh.is_empty():
		candidates = fresh
	for attempt in mini(6, candidates.size()):
		var spot: Dictionary = candidates[_rng.randi() % candidates.size()]
		var flock := BirdFlock.create(ground, spot, BirdFlock.pick_size(_rng), _avoid)
		if flock == null:
			continue
		_last_spot = spot.position
		objects.add_child(flock)
		flock.scattered.connect(_on_flock_scattered)
		for bird in flock.birds():
			Reflection.attach(bird)
		return flock
	return null


func _on_flock_scattered() -> void:
	_flock_timer = maxf(_flock_timer, _rng.randf_range(RETURN_DELAY.x, RETURN_DELAY.y))


func _spawn(animal: Critter.Kind, around: Vector2) -> void:
	if _tile_config.is_empty():
		_tile_config = GroundDressing.config_for(ground.tile_set)
	for attempt in 12:
		var angle := _rng.randf() * TAU
		var spot := around + Vector2.from_angle(angle) * _rng.randf_range(SPAWN_DISTANCE.x, SPAWN_DISTANCE.y) * Vector2(1.0, 0.7)
		if not area.has_point(spot) or not Critter.can_stand(animal, ground, _tile_config, terrains, spot):
			continue
		var critter := Critter.new()
		critter.kind = animal
		critter.area = area
		critter.ground = ground
		critter.terrains = terrains
		critter.tile_config = _tile_config
		critter.position = objects.to_local(spot)
		objects.add_child(critter)
		Reflection.attach(critter)
		return
