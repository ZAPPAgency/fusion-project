extends GutTest
## Village : nettement plus de maisons, variées, qui ne se chevauchent pas, et un village où
## l'on circule (chemins jusqu'à la sortie, la forge, les PNJ et la porte de chaque maison).

const VILLAGE := preload("res://world/maps/village.tscn")

var _map: GameMap


func before_all() -> void:
	GameState.new_game()
	GameState.player_position = null
	GameState.spawn_name = "start"
	GameState.seen_tips[&"map"] = true
	_map = VILLAGE.instantiate()
	add_child(_map)
	await wait_physics_frames(3)


func after_all() -> void:
	_map.free()


func _houses() -> Array[House]:
	var result: Array[House] = []
	for child in _map.get_node("Objects").get_children():
		if child is House:
			result.append(child)
	return result


func test_many_varied_houses() -> void:
	var houses := _houses()
	assert_gte(houses.size(), 16, "nettement plus que les 4 maisons d'avant")
	var models := {}
	var tags := {}
	var mirrored := 0
	for house in houses:
		models[house.model] = true
		tags[house.model_tag()] = true
		if house.mirrored:
			mirrored += 1
	assert_gte(models.size(), 5, "tailles et formes variées")
	assert_gte(tags.size(), 10, "modèles et toits variés")
	assert_gt(mirrored, 3, "des maisons retournées")


func test_houses_do_not_overlap() -> void:
	var houses := _houses()
	for i in houses.size():
		for j in range(i + 1, houses.size()):
			var a: Rect2 = houses[i]._marker(&"base")
			var b: Rect2 = houses[j]._marker(&"base")
			a.position += houses[i].position
			b.position += houses[j].position
			assert_false(a.grow(6).intersects(b), "%s et %s trop serrées" % [houses[i].name, houses[j].name])


func test_showcase_houses_have_inhabitants() -> void:
	var eat := 0
	var candle := 0
	for house in _houses():
		if house.inhabitant == House.Inhabitant.EAT:
			eat += 1
		elif house.inhabitant == House.Inhabitant.CANDLE:
			candle += 1
	assert_gte(eat, 1)
	assert_gte(candle, 1)


func test_everything_is_reachable_on_foot() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	var ground: TileMapLayer = _map.get_node("Ground")
	var size := Vector2(ground.get_used_rect().size * ground.tile_set.tile_size)
	var navigator := ClickNavigator.new(Rect2(Vector2.ZERO, size), player, Player.RADIUS, Player.SHAPE_OFFSET)
	var start: Vector2 = _map.get_node("Spawns/start").position
	var targets := {
		"sortie vers la forêt": _map.get_node("Spawns/from_forest").position,
		"forge": _map.get_node("Spawns/forge").position,
	}
	for npc in ["Elder", "Merchant", "Innkeeper", "Guard", "Chest"]:
		targets[npc] = _map.get_node("Objects/" + npc).position + Vector2(0, 14)
	for house in _houses():
		targets["porte de " + house.name] = house.position + Vector2(house._marker(&"door").get_center().x, 14)
	for name: String in targets:
		assert_false(navigator.path(start, targets[name]).is_empty(), "on peut aller jusqu'à : " + name)
