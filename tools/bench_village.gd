extends SceneTree
## Mesure du temps par image sur le village, à plusieurs heures et plusieurs endroits.
## Sert à comparer avant / après une modification (lumières, particules, maisons).
##
## Lancer (fenêtre visible, pas en --headless : il faut un vrai rendu) :
##   Godot --path . -s tools/bench_village.gd
##   Godot --path . --rendering-method gl_compatibility -s tools/bench_village.gd   (comme le web)
## Options après `--` : `--seconds=5` (mesure par point), `--map=res://world/maps/village.tscn`.
##
## Points de mesure : les Marker2D "bench_1", "bench_2"... de Spawns s'ils existent, sinon
## le point "start" et deux points fixes. Qualité des effets forcée à HAUTE, vsync coupée,
## temps figé (DayCycle) et pluie coupée pour que les mesures soient comparables.

const HOURS: Array[float] = [12.0, 20.0, 2.0]
const WARMUP := 1.0
const FALLBACK_POINTS: Array[Vector2] = [Vector2(496, 316), Vector2(300, 450)]

var _seconds := 5.0
var _map := "res://world/maps/village.tscn"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			_seconds = float(arg.get_slice("=", 1))
		elif arg.begins_with("--map="):
			_map = arg.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node("Settings")
	var game_state := root.get_node("GameState")
	var day_cycle := root.get_node("DayCycle")
	var weather := root.get_node("Weather")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	settings.quality = settings.Quality.HIGH
	settings.quality_changed.emit()
	game_state.new_game()
	game_state.seen_tips[&"map"] = true
	weather.set_process(false)
	weather.set_raining(false)
	weather.rain = 0.0
	weather.wetness = 0.0
	day_cycle.set_process(false)
	change_scene_to_file(_map)
	await _wait(2.0)

	var map := current_scene
	var player: Node2D = map.get_tree().get_first_node_in_group("player")
	var points := _points(map)
	var method := RenderingServer.get_current_rendering_method()
	print("BENCH %s | %s | %s | %d points x %d heures x %.0f s" % [_map.get_file(), method, RenderingServer.get_video_adapter_name(), points.size(), HOURS.size(), _seconds])
	var totals := {}
	for hour in HOURS:
		day_cycle.set_hour(hour)
		var all: Array[float] = []
		for i in points.size():
			player.position = points[i]
			for child in player.get_children():
				if child is Camera2D:
					child.reset_smoothing()
			await _wait(WARMUP)
			var frames := await _sample(_seconds)
			all.append_array(frames)
			print("  %5.1f h  point %d %s : %s | lumières visibles %d" % [hour, i + 1, points[i], _summary(frames), _visible_lights(map)])
		totals[hour] = all
	for hour in HOURS:
		print("TOTAL %5.1f h : %s" % [hour, _summary(totals[hour])])
	quit()


func _points(map: Node) -> Array[Vector2]:
	var spawns := map.get_node("Spawns")
	var points: Array[Vector2] = []
	var index := 1
	while spawns.has_node("bench_%d" % index):
		points.append(spawns.get_node("bench_%d" % index).position)
		index += 1
	if points.is_empty():
		points.append(spawns.get_node("start").position)
		points.append_array(FALLBACK_POINTS)
	return points


## Durées des images (ms) pendant `seconds` secondes.
func _sample(seconds: float) -> Array[float]:
	var frames: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < seconds * 1_000_000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
	return frames


func _summary(frames: Array[float]) -> String:
	if frames.is_empty():
		return "aucune image"
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	for ms in frames:
		total += ms
	var mean := total / frames.size()
	var p99: float = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))]
	return "%6.2f ms moy. (%5.0f FPS), 99e centile %6.2f ms, %d images" % [mean, 1000.0 / mean, p99, frames.size()]


## PointLight2D allumées et à l'écran (ordre de grandeur du coût des lumières).
func _visible_lights(map: Node) -> int:
	var view := map.get_viewport()
	var rect := view.get_canvas_transform().affine_inverse() * view.get_visible_rect()
	var count := 0
	for light in map.find_children("*", "PointLight2D", true, false):
		var point := light as PointLight2D
		if point.enabled and point.is_visible_in_tree() and point.energy > 0.0:
			var radius := point.texture.get_width() * point.texture_scale / 2.0 if point.texture else 0.0
			if rect.grow(radius).has_point(point.global_position):
				count += 1
	return count


func _wait(seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await process_frame
