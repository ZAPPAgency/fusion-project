extends GutTest
## Forêt retracée en courbes : on va toujours à pied du village à la chapelle et jusqu'à
## chaque ennemi, et aucun arbre ne pousse sur le sentier ni dans la rivière.

const FOREST := preload("res://world/maps/forest.tscn")

var _map: GameMap


func before_all() -> void:
	GameState.new_game()
	GameState.player_position = null
	GameState.spawn_name = "start"
	GameState.seen_tips[&"map"] = true
	_map = FOREST.instantiate()
	add_child(_map)
	await wait_physics_frames(3)


func after_all() -> void:
	_map.free()


func test_everything_is_reachable_on_foot() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	var ground: TileMapLayer = _map.get_node("Ground")
	var size := Vector2(ground.get_used_rect().size * ground.tile_set.tile_size)
	var navigator := ClickNavigator.new(Rect2(Vector2.ZERO, size), player, Player.RADIUS, Player.SHAPE_OFFSET)
	var start: Vector2 = _map.get_node("Spawns/start").position
	assert_false(navigator.path(start, _map.get_node("Spawns/from_chapel").position).is_empty(), "jusqu'à la chapelle")
	for child in _map.get_node("Objects").get_children():
		if child is MapEnemy:
			assert_false(navigator.path(start, child.position + Vector2(0, 20)).is_empty(), "jusqu'à l'ennemi en %s" % child.position)


func test_no_tree_on_the_path_or_in_the_river() -> void:
	var ground: TileMapLayer = _map.get_node("Ground")
	var config := GroundDressing.config_for(ground.tile_set)
	for child in _map.get_node("Objects").get_children():
		if child is PineTree or child is LeafyTree:
			var terrain := GroundDressing.terrain_at(ground, ground.local_to_map(child.position), config)
			assert_false(terrain in ["chemin", "terre", "eau", "pont"], "arbre en %s sur %s" % [child.position, terrain])
