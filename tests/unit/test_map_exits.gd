extends GutTest
## Passer d'une carte à l'autre : la carte est fermée (on ne disparaît jamais hors de l'écran),
## chaque sortie couvre toute la largeur du chemin qui quitte la carte, et le point d'arrivée
## n'est pas dans une sortie (sinon on repartirait aussitôt).

const MAPS: Array[String] = ["res://world/maps/village.tscn", "res://world/maps/forest.tscn", "res://world/maps/chapel.tscn"]
const PATHS: Array[String] = ["chemin", "terre", "dalles", "pont"]


func before_each() -> void:
	GameState.new_game()
	GameState.player_position = null
	GameState.spawn_name = "start"
	GameState.seen_tips[&"map"] = true


func _load(path: String) -> GameMap:
	var map: GameMap = load(path).instantiate()
	add_child_autofree(map)
	return map


func _exit_rect(exit: MapExit) -> Rect2:
	return Rect2(exit.position - exit.size / 2.0, exit.size)


func test_walking_off_the_map_is_blocked() -> void:
	for path in MAPS:
		var map := _load(path)
		await wait_physics_frames(2)
		var ground: TileMapLayer = map.get_node("Ground")
		var bounds := Rect2(Vector2(ground.get_used_rect().position * ground.tile_set.tile_size),
			Vector2(ground.get_used_rect().size * ground.tile_set.tile_size))
		var space := map.get_world_2d().direct_space_state
		var query := PhysicsPointQueryParameters2D.new()
		for outside in [Vector2(bounds.get_center().x, bounds.position.y - 8), Vector2(bounds.get_center().x, bounds.end.y + 8),
				Vector2(bounds.position.x - 8, bounds.get_center().y), Vector2(bounds.end.x + 8, bounds.get_center().y)]:
			query.position = outside
			assert_false(space.intersect_point(query).is_empty(), "%s : mur hors de la carte en %s" % [path.get_file(), outside])


func test_exits_cover_the_whole_path_at_the_edge() -> void:
	for path in MAPS:
		var map := _load(path)
		var ground: TileMapLayer = map.get_node("Ground")
		var config := GroundDressing.config_for(ground.tile_set)
		var used := ground.get_used_rect()
		for exit: MapExit in map.get_node("Exits").get_children():
			var rect := _exit_rect(exit)
			var cell := ground.local_to_map(exit.position)
			assert_true(cell.y == used.position.y or cell.y == used.end.y - 1, "%s au bord de la carte" % exit.name)
			# Cases de chemin du bord, de part et d'autre de la sortie (jusqu'à ce que le chemin s'arrête).
			for direction in [-1, 1]:
				var x := cell.x
				while GroundDressing.terrain_at(ground, Vector2i(x, cell.y), config) in PATHS:
					var center := ground.map_to_local(Vector2i(x, cell.y))
					assert_true(rect.has_point(Vector2(center.x, rect.get_center().y)),
						"%s (%s) : le chemin en x = %d n'est pas couvert" % [exit.name, path.get_file(), center.x])
					x += direction


func test_arrival_points_are_outside_the_exits() -> void:
	for path in MAPS:
		var map := _load(path)
		for exit: MapExit in map.get_node("Exits").get_children():
			var rect := _exit_rect(exit).grow(Player.RADIUS)
			for spawn: Marker2D in map.get_node("Spawns").get_children():
				if spawn.name.begins_with("auto_") or spawn.name.begins_with("bench_"):
					continue
				assert_false(rect.has_point(spawn.position + Player.SHAPE_OFFSET),
					"%s : l'arrivée %s est dans la sortie %s" % [path.get_file(), spawn.name, exit.name])
