extends SceneTree
## Captures d'écran (ou clips) du jeu à des endroits, heures et météos donnés, pour comparer
## deux versions avant / après. Marche aussi sur une ancienne version sans DayCycle, Weather
## ni Settings.quality : tout ce qui manque est ignoré.
##
## Lancer (fenêtre visible, pas en --headless : il faut un vrai rendu) :
##   Godot --path . -s tools/capture_avant_apres.gd -- --shots=/chemin/shots.json --out=/tmp/captures
## Options après `--` : `--only=village` (seulement les prises dont le nom commence ainsi).
##
## Ancienne version : l'extraire dans un worktree, l'importer, puis passer ce script par son
## chemin absolu (il n'existe pas dans l'ancien commit) :
##   git worktree add --detach /tmp/avant 2428ef2
##   Godot --headless --path /tmp/avant --import
##   Godot --path /tmp/avant -s "$PWD/tools/capture_avant_apres.gd" -- --shots=... --out=...
##
## Clip vidéo : ajouter `--write-movie /tmp/clip.avi --fixed-fps 30` avant `-s` ; une prise
## par lancement (choisie avec `--only=`), filmée pendant `seconds`. Couper les ~1,9 s du début
## (chargement), ex. `ffmpeg -ss 1.9 -i clip.avi -an -c:v libx264 -crf 22 clip.mp4`.
##
## Prises du comparatif 2428ef2 → 8b5f00c (tools/captures/) :
##   avant.json / apres.json             12 points de vue ; après : jour, crépuscule, nuit, pluie
##                                       (nom__ambiance). Le village a changé de taille : mêmes
##                                       lieux mais coordonnées différentes entre les deux fichiers.
##   clips_avant.json / clips_apres.json  clips vidéo, un par lancement avec `--only=<nom>`
##
## shots.json : un tableau de prises, chacune avec :
##   name      nom du fichier PNG (obligatoire)
##   scene     carte, ex. "res://world/maps/village.tscn" (obligatoire)
##   at        [x, y] position du héros en pixels (sinon le point d'arrivée de la carte)
##   fit       true : dézoome pour montrer toute la carte, image recadrée sur la carte
##   zoom      zoom de la caméra (ex. 0.5)
##   hour      heure de jeu (12 par défaut)
##   time_scale  fait avancer le temps à cette vitesse (timelapse en clip) ; figé sinon
##   rain, wet force de la pluie et sol mouillé, de 0 à 1 (0 par défaut)
##   enemies   ["gobelin_lancier", ...] : capture un combat contre ces ennemis (data/enemies)
##   wait      secondes avant la capture (2,5 par défaut)
##   seconds   durée filmée en mode clip (8 par défaut)

var _shots: Array = []
var _out := ""
var _only := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("--shots="):
			_shots = JSON.parse_string(FileAccess.get_file_as_string(value))
		elif arg.begins_with("--out="):
			_out = value
		elif arg.begins_with("--only="):
			_only = value
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var settings := root.get_node_or_null("Settings")
	if settings != null and "quality" in settings:
		settings.quality = 2  # Quality.HIGH
		if settings.has_signal("quality_changed"):
			settings.quality_changed.emit()
	for shot in _shots:
		if _only != "" and not shot.name.begins_with(_only):
			continue
		await _take(shot)
	quit()


func _take(shot: Dictionary) -> void:
	var game_state := root.get_node("GameState")
	var day_cycle := root.get_node_or_null("DayCycle")
	var weather := root.get_node_or_null("Weather")
	var tutorial := root.get_node_or_null("Tutorial")
	game_state.new_game()
	if "test_mode" in game_state:
		game_state.test_mode = true  # pas de fiche de tutoriel
	if "seen_tips" in game_state:
		game_state.seen_tips[&"map"] = true
	if tutorial != null:
		tutorial.set_process_input(false)
	if weather != null:
		weather.set_process(false)
		weather.set_raining(shot.get("rain", 0.0) > 0.0)
		weather.rain = shot.get("rain", 0.0)
		weather.wetness = shot.get("wet", 0.0)
	if day_cycle != null:
		day_cycle.set_hour(shot.get("hour", 12.0))
		day_cycle.set_process(shot.has("time_scale"))
		if "time_scale" in day_cycle:
			day_cycle.time_scale = shot.get("time_scale", 1.0)
	if shot.has("at"):
		game_state.player_position = Vector2(shot.at[0], shot.at[1])
	elif shot.get("fit", false):
		game_state.player_position = Vector2(64, 64)  # pas de titre d'arrivée
	var scene: String = shot.scene
	if shot.has("enemies"):
		var enemies: Array[CombatantData] = []
		for id in shot.enemies:
			enemies.append(load("res://data/enemies/%s.tres" % id))
		game_state.next_encounter = enemies
		scene = "res://combat/battle_scene.tscn"
	change_scene_to_file(scene)
	await _wait(0.4)
	if shot.get("fit", false):
		var ground := current_scene.get_node_or_null(^"Ground") as TileMapLayer
		var player := get_first_node_in_group("player") as Node2D
		if ground != null and player != null:
			var rect := Rect2(ground.get_used_rect().position * ground.tile_set.tile_size,
					ground.get_used_rect().size * ground.tile_set.tile_size)
			rect = ground.get_global_transform() * rect
			player.global_position = rect.get_center()
			player.set_physics_process(false)
			shot.zoom = minf(640.0 / rect.size.x, 360.0 / rect.size.y)
			shot.crop = rect.size * shot.zoom / Vector2(640, 360)
			print("carte ", rect, " zoom ", shot.zoom)
	if shot.has("zoom"):
		var camera := root.get_camera_2d()
		if camera != null:
			camera.zoom = Vector2.ONE * float(shot.zoom)
			camera.position_smoothing_enabled = false
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				camera.set_limit(side, 10000000 if side >= SIDE_RIGHT else -10000000)
	if Engine.get_write_movie_path() != "":
		for i in int(float(shot.get("seconds", 8.0)) * Engine.get_physics_ticks_per_second()):
			await physics_frame
		return
	await _wait(float(shot.get("wait", 2.5)))
	var image := root.get_texture().get_image()
	# Avec hdr_2d l'image est linéaire (sauf en Compatibility).
	if ProjectSettings.get_setting("rendering/viewport/hdr_2d", false) \
			and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		image.convert(Image.FORMAT_RGBAH)
		image.linear_to_srgb()
	image.convert(Image.FORMAT_RGB8)
	if shot.has("crop"):
		var size := Vector2i(Vector2(image.get_size()) * (shot.crop as Vector2))
		image = image.get_region(Rect2i((image.get_size() - size) / 2, size))
	image.save_png(_out.path_join(shot.name + ".png"))
	print("capture : ", shot.name)


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
