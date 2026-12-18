extends GutTest
## Feuilles qui tombent : courant de la rivière (RiverFlow), feuille qui se pose au sol puis
## s'efface, ou suit le courant sur l'eau, passe sous le pont et quitte la carte (FallingLeaf),
## et générateur qui en fait tomber sous les feuillus ou dans l'eau, sans dépasser son plafond
## (LeafFall).

const TILESET := preload("res://assets/tilesets/valbrune_tiles.tres")
const HERBE := Vector2i(0, 0)
const EAU := Vector2i(8, 0)
const PONT := Vector2i(10, 0)
const TILE := 32.0
const MAP := Rect2(0, 0, 16 * 32, 10 * 32)

var _parent: Node2D
var _ground: TileMapLayer
var _saved_hour: float
var _saved_day: int
var _saved_rain: float
var _saved_quality: Settings.Quality


func before_each() -> void:
	_saved_hour = DayCycle.hour
	_saved_day = DayCycle.day
	_saved_rain = Weather.rain
	_saved_quality = Settings.quality
	DayCycle.set_process(false)
	Weather.set_process(false)
	DayCycle.set_hour(12.0)
	Weather.rain = 0.0
	Settings.quality = Settings.Quality.HIGH
	_parent = Node2D.new()
	add_child_autofree(_parent)
	_ground = TileMapLayer.new()
	_ground.tile_set = TILESET
	_parent.add_child(_ground)
	_paint()


func after_each() -> void:
	DayCycle.set_hour(_saved_hour)
	DayCycle.day = _saved_day
	DayCycle.set_process(true)
	Weather.rain = _saved_rain
	Weather.set_process(true)
	Settings.quality = _saved_quality


## Pré de 16×10 ; une rivière de deux cases de large (lignes 4 et 5) d'un bord à l'autre, avec un
## pont en colonne 5 ; une mare fermée de 2×2 (colonnes 1-2, lignes 7-8).
func _paint() -> void:
	_fill(Rect2i(0, 0, 16, 10), HERBE)
	_fill(Rect2i(0, 4, 16, 2), EAU)
	_fill(Rect2i(5, 4, 1, 2), PONT)
	_fill(Rect2i(1, 7, 2, 2), EAU)


func _fill(rect: Rect2i, tile: Vector2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_ground.set_cell(Vector2i(x, y), 0, tile)


func _center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * TILE


func _flow() -> RiverFlow:
	return RiverFlow.build(_ground, Vector2.RIGHT)


func _leaf(land: Vector2, flow: RiverFlow) -> FallingLeaf:
	var leaf := FallingLeaf.create("oak", land, FallingLeaf.FALL_SPEED, Vector2.ZERO)  # 1 s de chute
	leaf.flow = flow
	leaf.bounds = MAP
	_parent.add_child(leaf)
	return leaf


func _run(leaf: FallingLeaf, seconds: float, step := 0.1) -> void:
	for i in ceili(seconds / step):
		if leaf.is_queued_for_deletion():
			return
		leaf._process(step)


# --- Courant ---------------------------------------------------------------------------

func test_river_flows_downstream_on_both_sides_of_the_bridge() -> void:
	var flow := _flow()
	for cell in [Vector2i(2, 4), Vector2i(9, 5), Vector2i(15, 4)]:
		var velocity := flow.velocity_at(_center(cell))
		assert_gt(velocity.x, 0.5, "le courant va vers l'est en %s" % cell)
		assert_almost_eq(velocity.y, 0.0, 0.05)


func test_closed_pond_has_no_current() -> void:
	assert_eq(_flow().velocity_at(_center(Vector2i(1, 7))), Vector2.ZERO)


func test_still_water_without_downstream() -> void:
	assert_eq(RiverFlow.build(_ground, Vector2.ZERO).velocity_at(_center(Vector2i(8, 4))), Vector2.ZERO)


func test_can_float_away_from_the_banks_and_bridge_detected() -> void:
	var flow := _flow()
	assert_true(flow.can_float(Vector2(8.5 * TILE, 5.0 * TILE)), "milieu de la rivière")
	assert_false(flow.can_float(Vector2(8.5 * TILE, 4.0 * TILE + 2.0)), "contre la rive")
	assert_false(flow.can_float(_center(Vector2i(8, 2))), "dans l'herbe")
	assert_true(flow.is_under_bridge(Vector2(5.5 * TILE, 5.0 * TILE)))
	assert_false(flow.is_under_bridge(Vector2(8.5 * TILE, 5.0 * TILE)))


# --- Une feuille -----------------------------------------------------------------------

func test_leaf_on_grass_rests_then_fades_away() -> void:
	var leaf := _leaf(_center(Vector2i(8, 1)), _flow())
	_run(leaf, 1.2)
	assert_eq(leaf.state, FallingLeaf.State.ON_GROUND)
	assert_eq(leaf.position, _center(Vector2i(8, 1)), "elle reste où elle s'est posée")
	_run(leaf, FallingLeaf.GROUND_LIFETIME.x - 1.0)
	assert_false(leaf.is_queued_for_deletion(), "encore là un moment")
	_run(leaf, FallingLeaf.GROUND_LIFETIME.y - FallingLeaf.GROUND_LIFETIME.x + FallingLeaf.FADE + 2.0)
	assert_true(leaf.is_queued_for_deletion(), "effacée après sa durée de vie")


func test_leaf_on_river_follows_current_under_bridge_and_leaves_map() -> void:
	var flow := _flow()
	var leaf := _leaf(Vector2(1.5 * TILE, 5.0 * TILE), flow)
	_run(leaf, 1.2)
	assert_eq(leaf.state, FallingLeaf.State.ON_WATER)
	var hidden := false
	var last_x := leaf.position.x
	for i in 1200:
		if leaf.is_queued_for_deletion():
			break
		leaf._process(0.1)
		if leaf.is_queued_for_deletion():
			break
		assert_true(flow.can_float(leaf.position), "toujours sur l'eau en %s" % leaf.position)
		assert_gt(leaf.position.x, last_x - 0.5, "elle ne remonte pas le courant")
		last_x = leaf.position.x
		if not leaf.visible:
			hidden = true
			assert_true(flow.is_under_bridge(leaf.position))
	assert_true(hidden, "cachée sous le pont")
	assert_true(leaf.is_queued_for_deletion(), "partie par le bord de la carte")


func test_leaf_on_closed_pond_stays_in_it() -> void:
	var flow := _flow()
	var leaf := _leaf(Vector2(2.0 * TILE, 8.0 * TILE), flow)
	_run(leaf, 30.0)
	assert_eq(leaf.state, FallingLeaf.State.ON_WATER)
	assert_true(flow.can_float(leaf.position))


# --- Générateur ------------------------------------------------------------------------

func _leaf_fall(rate: float) -> LeafFall:
	var objects := Node2D.new()
	_parent.add_child(objects)
	var tree := LeafyTree.new()
	tree.position = _center(Vector2i(8, 1))
	objects.add_child(tree)
	var leaf_fall := LeafFall.new()
	leaf_fall.objects = objects
	leaf_fall.ground = _ground
	leaf_fall.area = MAP
	leaf_fall.flow = _flow()
	leaf_fall.rate = rate
	_parent.add_child(leaf_fall)
	return leaf_fall


func test_leaves_land_under_trees_or_on_the_water() -> void:
	var leaf_fall := _leaf_fall(10.0)
	var on_water := 0
	var on_ground := 0
	for i in 60:
		var leaf := leaf_fall.spawn_near(MAP.get_center())
		assert_not_null(leaf)
		if leaf == null:
			continue
		if leaf_fall.flow.can_float(leaf.landing):
			on_water += 1
		else:
			on_ground += 1
			assert_true(leaf_fall.can_land(leaf.landing), "posée sur un sol permis : %s" % leaf.landing)
			assert_lt(leaf.landing.distance_to(_center(Vector2i(8, 1))), 80.0, "sous le feuillu")
		leaf_fall.remove_child(leaf)
		leaf.free()
	assert_gt(on_water, 0, "certaines tombent dans l'eau")
	assert_gt(on_ground, 0, "d'autres au sol")


func test_cannot_land_on_water_or_its_bank() -> void:
	var leaf_fall := _leaf_fall(10.0)
	assert_true(leaf_fall.can_land(_center(Vector2i(8, 1))))
	assert_false(leaf_fall.can_land(_center(Vector2i(8, 4))), "dans l'eau")
	assert_false(leaf_fall.can_land(Vector2(8.5 * TILE, 4.0 * TILE - 6.0)), "sur la rive peinte")
	assert_false(leaf_fall.can_land(Vector2(-10.0, 10.0)), "hors de la carte")


func test_leaf_fall_respects_its_cap() -> void:
	var leaf_fall := _leaf_fall(100000.0)
	var hero := Node2D.new()
	hero.position = MAP.get_center()
	hero.add_to_group("player")
	_parent.add_child(hero)
	for i in 100:
		leaf_fall._timer = 0.0
		leaf_fall._process(0.01)
	assert_eq(leaf_fall.leaves().size(), LeafFall.MAX_LEAVES)
	Settings.quality = Settings.Quality.LOW
	assert_eq(leaf_fall.max_leaves(), LeafFall.MAX_LEAVES_LOW)


func test_no_leaves_without_rate() -> void:
	var leaf_fall := _leaf_fall(0.0)
	var hero := Node2D.new()
	hero.position = MAP.get_center()
	hero.add_to_group("player")
	_parent.add_child(hero)
	for i in 20:
		leaf_fall._timer = 0.0
		leaf_fall._process(0.01)
	assert_eq(leaf_fall.leaves().size(), 0)


func test_more_wind_more_leaves() -> void:
	var leaf_fall := _leaf_fall(10.0)
	var calm := leaf_fall.interval()
	Weather.rain = 1.0
	assert_lt(leaf_fall.interval(), calm, "le vent de la pluie en détache plus")
