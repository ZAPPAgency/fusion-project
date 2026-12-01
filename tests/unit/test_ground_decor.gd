extends GutTest
## Détails semés sur le sol (GroundDecor) : toujours les mêmes, au bon endroit, jamais sur
## l'eau ni sous les maisons.

const TILESET := preload("res://assets/tilesets/valbrune_tiles.tres")
const HERBE := Vector2i(0, 0)
const CHEMIN := Vector2i(11, 0)
const EAU := Vector2i(8, 0)

var _parent: Node2D
var _ground: TileMapLayer
var _config: Dictionary


func before_each() -> void:
	_parent = Node2D.new()
	add_child_autofree(_parent)
	_ground = TileMapLayer.new()
	_ground.tile_set = TILESET
	_parent.add_child(_ground)
	_config = GroundDressing.config_for(TILESET)


## Pré de 12×10, un chemin vertical en colonne 3, une mare de 3×3 à droite.
func _paint() -> void:
	for y in 10:
		for x in 12:
			_ground.set_cell(Vector2i(x, y), 0, HERBE)
		_ground.set_cell(Vector2i(3, y), 0, CHEMIN)
	for y in range(3, 6):
		for x in range(7, 10):
			_ground.set_cell(Vector2i(x, y), 0, EAU)


func _terrain_at(position: Vector2) -> String:
	return GroundDressing.terrain_at(_ground, _ground.local_to_map(position), _config)


func test_scatter_is_deterministic() -> void:
	_paint()
	var avoid: Array[Rect2] = []
	var first := GroundDecor.scatter(_ground, _config, avoid)
	var second := GroundDecor.scatter(_ground, _config, avoid)
	assert_gt(first.size(), 0)
	assert_eq(first, second, "même carte, mêmes détails")


func test_details_follow_their_terrain_and_avoid_water() -> void:
	_paint()
	var avoid: Array[Rect2] = []
	var decor: Dictionary = _config.decor
	for item in GroundDecor.scatter(_ground, _config, avoid):
		var terrain := _terrain_at(item.position)
		assert_ne(terrain, "eau", "pas de détail sur l'eau")
		assert_true((decor.get(terrain, {}) as Dictionary).has(item.tag), "%s sur %s" % [item.tag, terrain])
		var size := AsepriteSheet.durations(GroundDecor.FOLDER, item.tag).size()
		assert_between(item.frame, 0, size - 1)


func test_details_stay_away_from_terrain_edges() -> void:
	_paint()
	var avoid: Array[Rect2] = []
	var pond := Rect2(Vector2(7, 3) * 32, Vector2(3, 3) * 32)
	for item in GroundDecor.scatter(_ground, _config, avoid):
		assert_false(pond.grow(GroundDecor.DEFAULT_MARGIN - 0.5).has_point(item.position), "trop près de la rive : %s" % item.position)


func test_avoided_areas_stay_clear() -> void:
	_paint()
	var avoid: Array[Rect2] = [Rect2(0, 0, 96, 320)]
	for item in GroundDecor.scatter(_ground, _config, avoid):
		assert_false(avoid[0].has_point(item.position))


func test_density_is_reasonable() -> void:
	for y in 20:
		for x in 20:
			_ground.set_cell(Vector2i(x, y), 0, HERBE)
	var avoid: Array[Rect2] = []
	var count := GroundDecor.scatter(_ground, _config, avoid).size()
	var chances := 0.0
	for tag: String in _config.decor.herbe:
		chances += float(_config.decor.herbe[tag])
	var expected := 20 * 20 * 4 * chances
	assert_between(float(count), expected * 0.7, expected * 1.3, "environ %d détails" % expected)


func test_houses_keep_their_footprint_clear() -> void:
	var house: House = preload("res://world/props/house.tscn").instantiate()
	house.position = Vector2(200, 200)
	_parent.add_child(house)
	var rects := GroundDecor.avoid_rects(_parent)
	var base: Rect2 = house._marker(&"base")
	base.position += house.position
	assert_true(rects.any(func(r: Rect2) -> bool: return r.encloses(base)), "emprise de la maison évitée")
