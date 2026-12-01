extends SceneTree
## Aperçu du sol organique (GroundPainter) d'une carte, en PNG, pour vérifier un réglage sans
## lancer le jeu :
##   - <out>/<carte>_sol.png : toute la carte, sol organique posé sur les tiles (comme en jeu,
##     sans les objets ni l'éclairage) ;
##   - <out>/<carte>_peint.png : le sol organique seul (transparent sur l'eau, les murs, le pont) ;
##   - <out>/<carte>_vue.png : l'écran du jeu, de jour, le héros au point `--at` (ou à l'arrivée).
##
## Lancer (fenêtre visible, pas en --headless : il faut un vrai rendu) :
##   Godot --path . -s tools/preview_ground.gd -- --map=res://world/maps/village.tscn --out=/tmp/apercu
## Options après `--` : `--at=x,y` (position du héros, en pixels), `--hour=12`,
## `--wet=1` (sol détrempé, flaques ; 0 par défaut).

var _map := "res://world/maps/village.tscn"
var _out := "user://apercu_sol"
var _at = null
var _hour := 12.0
var _wet := 0.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("--map="):
			_map = value
		elif arg.begins_with("--out="):
			_out = value
		elif arg.begins_with("--at="):
			_at = Vector2(float(value.get_slice(",", 0)), float(value.get_slice(",", 1)))
		elif arg.begins_with("--hour="):
			_hour = float(value)
		elif arg.begins_with("--wet="):
			_wet = float(value)
	_run.call_deferred()


func _run() -> void:
	var game_state := root.get_node("GameState")
	var day_cycle := root.get_node("DayCycle")
	var weather := root.get_node("Weather")
	game_state.new_game()
	game_state.seen_tips[&"map"] = true
	weather.set_process(false)
	weather.set_raining(false)
	weather.rain = 0.0
	weather.wetness = _wet
	day_cycle.set_process(false)
	day_cycle.set_hour(_hour)
	if _at != null:
		game_state.player_position = _at
	change_scene_to_file(_map)
	await _wait(1.5)

	DirAccess.make_dir_recursive_absolute(_out)
	var name := _map.get_file().get_basename()
	var map := current_scene
	var painter = map.get_node_or_null(^"SolOrganique")  # pas de type : chargé avant les autoloads
	if painter == null:
		push_error("pas de sol organique sur %s" % _map)
	else:
		var ground := _tiles_image(map.get_node(^"Ground"))
		var paint: Image = painter.color_image()
		paint.convert(Image.FORMAT_RGBA8)
		paint.save_png(_out.path_join(name + "_peint.png"))
		ground.blend_rect(paint, Rect2i(Vector2i.ZERO, paint.get_size()), Vector2i.ZERO)
		ground.save_png(_out.path_join(name + "_sol.png"))
	var view := root.get_texture().get_image()
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		view.convert(Image.FORMAT_RGBAH)
		view.linear_to_srgb()
	view.convert(Image.FORMAT_RGBA8)
	view.save_png(_out.path_join(name + "_vue.png"))
	print("aperçu : ", ProjectSettings.globalize_path(_out))
	quit()


## Les tiles de la carte, recopiées depuis l'atlas (fond de l'aperçu, eau comprise).
func _tiles_image(ground: TileMapLayer) -> Image:
	var source := ground.tile_set.get_source(0) as TileSetAtlasSource
	var atlas := (source.texture as CanvasTexture).diffuse_texture.get_image()
	atlas.decompress()
	atlas.convert(Image.FORMAT_RGBA8)
	var size := ground.tile_set.tile_size
	var used := ground.get_used_rect()
	var image := Image.create(used.size.x * size.x, used.size.y * size.y, false, Image.FORMAT_RGBA8)
	for cell in ground.get_used_cells():
		var coords := ground.get_cell_atlas_coords(cell)
		image.blit_rect(atlas, Rect2i(coords * size, size), (cell - used.position) * size)
	return image


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
