extends GutTest
## Oiseaux au bord de l'eau (BirdFlock, Bird, CritterSpawner) : posés sur la rive et jamais
## dans l'eau, envol de tout le groupe quand le héros approche, absents la nuit.

const TILESET := preload("res://assets/tilesets/valbrune_tiles.tres")
const HERBE := Vector2i(0, 0)
const EAU := Vector2i(8, 0)

var _parent: Node2D
var _ground: TileMapLayer
var _config: Dictionary
var _saved_hour: float
var _saved_day: int
var _saved_rain: float


func before_each() -> void:
	_saved_hour = DayCycle.hour
	_saved_day = DayCycle.day
	_saved_rain = Weather.rain
	DayCycle.set_process(false)
	Weather.set_process(false)
	_parent = Node2D.new()
	add_child_autofree(_parent)
	_ground = TileMapLayer.new()
	_ground.tile_set = TILESET
	_parent.add_child(_ground)
	_config = GroundDressing.config_for(TILESET)


func after_each() -> void:
	DayCycle.set_hour(_saved_hour)
	DayCycle.day = _saved_day
	DayCycle.set_process(true)
	Weather.rain = _saved_rain
	Weather.set_process(true)


## Pré de 12×10 ; avec `pond`, une mare de 3×3 à droite (cases 7 à 9, lignes 3 à 5).
func _paint(pond := true) -> void:
	for y in 10:
		for x in 12:
			_ground.set_cell(Vector2i(x, y), 0, HERBE)
	if pond:
		for y in range(3, 6):
			for x in range(7, 10):
				_ground.set_cell(Vector2i(x, y), 0, EAU)


func _terrain_at(position: Vector2) -> String:
	return GroundDressing.terrain_at(_ground, _ground.local_to_map(position), _config)


func _flock() -> BirdFlock:
	_paint()
	var spots := BirdFlock.shore_spots(_ground)
	var spot: Dictionary = spots.filter(func(s: Dictionary) -> bool: return s.water == Vector2.LEFT)[0]
	var flock := BirdFlock.create(_ground, spot, 6)
	assert_not_null(flock, "il y a la place pour un groupe sur la rive")
	_parent.add_child(flock)
	return flock


func _player_at(position: Vector2) -> Node2D:
	var player := Node2D.new()
	player.add_to_group("player")
	player.position = position
	_parent.add_child(player)
	return player


func test_shore_spots_are_on_land_next_to_water() -> void:
	_paint()
	var spots := BirdFlock.shore_spots(_ground)
	assert_eq(spots.size(), 12, "3 cases de rive de chaque côté de la mare")
	for spot in spots:
		assert_eq(_terrain_at(spot.position), "herbe")
		assert_eq(_terrain_at(spot.position + spot.water * 32.0), "eau", "l'eau est du côté indiqué")


func test_no_shore_without_water() -> void:
	_paint(false)
	assert_eq(BirdFlock.shore_spots(_ground).size(), 0)


func test_shore_spots_skip_avoided_zones() -> void:
	_paint()
	var all := BirdFlock.shore_spots(_ground)
	var avoid: Array[Rect2] = [Rect2(all[0].position - Vector2(4, 4), Vector2(8, 8))]
	assert_eq(BirdFlock.shore_spots(_ground, avoid).size(), all.size() - 1)


func test_birds_stand_on_the_bank_never_in_the_water() -> void:
	for i in 5:
		var flock := _flock()
		assert_gt(flock.birds().size(), 1)
		for bird in flock.birds():
			var point := flock.position + bird.position
			assert_eq(_terrain_at(point), "herbe")
			var distance := BirdFlock.distance_to_water(_ground, _config, point)
			assert_between(distance, BirdFlock.SHORE_MARGIN, BirdFlock.SHORE_REACH)
		flock.free()


func test_flock_scatters_when_the_hero_comes_close() -> void:
	var flock := _flock()
	var player := _player_at(flock.position + Vector2(-300, 0))
	simulate(flock, 10, 0.05)
	assert_false(flock.is_scattered(), "le héros est loin : ils restent")
	for bird in flock.birds():
		assert_false(bird.is_flying())
	player.position = flock.position + Vector2(-60, 0)
	var before := {}
	for bird in flock.birds():
		before[bird] = bird.position.distance_to(flock.to_local(player.position))
	simulate(flock, 30, 0.05)
	assert_true(flock.is_scattered())
	for bird in flock.birds():
		assert_true(bird.is_flying(), "tout le groupe part, pas seulement le plus proche")
		assert_gt(bird.position.distance_to(flock.to_local(player.position)), before[bird], "il s'éloigne du héros")
		assert_gt(bird.altitude, 10.0, "il a décollé")


func test_flock_disappears_once_far_away() -> void:
	var flock := _flock()
	_player_at(flock.position + Vector2(-50, 0))
	simulate(flock, 160, 0.05)  # 8 s : à plus de 125 px/s, ils sont loin
	assert_true(flock.is_queued_for_deletion() or flock.birds().is_empty())


func test_landing_birds_end_on_the_ground() -> void:
	var flock := _flock()
	flock.arrive(Vector2.RIGHT, 200.0)
	simulate(flock, 100, 0.05)  # 5 s
	for bird in flock.birds():
		assert_false(bird.is_flying())
		assert_eq(bird.altitude, 0.0, "posé")
		assert_true(flock.can_stand(bird.position), "sur la rive, pas dans l'eau")


func test_no_birds_at_night_fewer_in_heavy_rain() -> void:
	var spawner := CritterSpawner.new()
	spawner.bird_flocks = 2
	Weather.rain = 0.0
	DayCycle.set_hour(12.0)
	assert_eq(spawner.wanted_flocks(), 2)
	Weather.rain = 1.0
	assert_eq(spawner.wanted_flocks(), 1, "ils s'abritent sous l'averse")
	Weather.rain = 0.0
	DayCycle.set_hour(0.0)
	assert_eq(spawner.wanted_flocks(), 0, "la nuit, ils dorment")
	spawner.free()
