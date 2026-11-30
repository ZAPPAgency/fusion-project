class_name CritterSpawner
extends Node
## Fait vivre la forêt : garde quelques animaux (Critter) autour du héros. Ils apparaissent hors
## de l'écran, sur le sous-bois ou un chemin, et disparaissent une fois loin. Les écureuils ne
## sortent que le jour ; moins d'animaux la nuit et en qualité basse.

const CHECK_EVERY := 2.0
const SPAWN_DISTANCE := Vector2(340, 420)  ## Juste hors de l'écran (640 × 360)

var objects: Node2D  ## Le nœud trié en Y où ranger les animaux
var ground: TileMapLayer
var area: Rect2
var counts := {}  ## Critter.Kind → nombre voulu autour du héros, le jour
var terrains: Array = ["sous_bois", "chemin", "herbe", "terre"]

var _timer := 0.5
var _rng := RandomNumberGenerator.new()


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


func _spawn(animal: Critter.Kind, around: Vector2) -> void:
	var config := GroundDressing.config_for(ground.tile_set)
	for attempt in 12:
		var angle := _rng.randf() * TAU
		var spot := around + Vector2.from_angle(angle) * _rng.randf_range(SPAWN_DISTANCE.x, SPAWN_DISTANCE.y) * Vector2(1.0, 0.7)
		if not area.has_point(spot):
			continue
		var terrain := GroundDressing.terrain_at(ground, ground.local_to_map(ground.to_local(spot)), config)
		if not terrains.has(terrain):
			continue
		var critter := Critter.new()
		critter.kind = animal
		critter.area = area
		critter.position = objects.to_local(spot)
		objects.add_child(critter)
		Reflection.attach(critter)
		return
