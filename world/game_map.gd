class_name GameMap
extends Node2D
## Une carte d'exploration. Place le joueur (au point d'arrivée ou à sa position
## d'avant le combat), crée l'ambiance et affiche le nom du lieu.
##
## Structure attendue de la scène :
##   Ground (TileMapLayer) : le sol et les obstacles (eau, murs) ; habillé au chargement
##     (variantes, bords, ombres, sol organique, détails semés : voir GroundDressing,
##     GroundPainter et GroundDecor)
##   Objects (Node2D, tri en Y) : arbres, maisons, PNJ, coffres, ennemis ; le joueur y est ajouté
##   Spawns (Node2D) : points d'arrivée (Marker2D) ; "start" = arrivée par défaut
## Les points d'eau reçoivent des poissons (FishPond) et un coin de pêche (FishingSpot) ; en forêt,
## des feuilles tombent des feuillus et suivent le courant de la rivière (LeafFall, RiverFlow).

@export var map_name := ""  ## Clé de traduction affichée en arrivant, ex. "MAP_FOREST"
@export var ambience := Color(0.6, 0.64, 0.82)  ## Teinte de nuit (le jour, voir DayCycle)
@export var fireflies := false  ## Lucioles (forêt)
@export var atmosphere := Atmosphere.Preset.VILLAGE  ## Brume, nuages, particules du lieu (voir Atmosphere)
## Sens du courant de la rivière : l'eau sort de la carte par ce bord (zéro = eau dormante).
## Les feuilles tombées dans l'eau le suivent (RiverFlow, LeafFall).
@export var river_downstream := Vector2.ZERO

@onready var _ground: TileMapLayer = $Ground
@onready var _objects: Node2D = $Objects
@onready var _spawns: Node2D = $Spawns


func _ready() -> void:
	GameState.current_map = scene_file_path
	var outdoor: bool = Atmosphere.PRESETS[atmosphere].outdoor
	FxLibrary.add_night_ambience(self, ambience, not outdoor)
	_ground.z_index = GroundDressing.GROUND_Z
	var edges := GroundDressing.dress(_ground, GroundPainter.supported())
	var ground_top: Node = edges.back() if not edges.is_empty() else get_node_or_null(^"SolOrganique")
	if ground_top == null:
		ground_top = _ground
	var details := GroundDecor.create(_ground, _objects, ground_top)
	if details:
		ground_top = details
	Weather.outdoor = outdoor
	GroundDressing.publish_surface_mask(_ground, outdoor)
	var painter := get_node_or_null(^"SolOrganique") as GroundPainter
	if painter:
		painter.publish_surface(outdoor)
	var look := _add_atmosphere(ground_top)

	var player := Player.new()
	player.position = _start_position()
	_objects.add_child(player)
	look.focus_node = player
	_add_reflections(outdoor)
	_add_critters(look.area)
	_add_leaf_fall(look.area)
	_add_fishing()
	var tile_size := Vector2(_ground.tile_set.tile_size)
	var used := _ground.get_used_rect()
	var bounds := Rect2(Vector2(used.position) * tile_size, Vector2(used.size) * tile_size)
	_add_map_walls(bounds)
	player.set_camera_limits(bounds)
	_play_autoplay(player)

	if GameState.player_position == null:
		_show_map_name()
	_add_hud_buttons(player)
	_show_first_tip()


## Boutons cliquables en haut à droite : menu et changement de héros (pour jouer à la souris).
## Ils ne prennent jamais le focus : Espace sert toujours à parler aux PNJ.
func _add_hud_buttons(player: Player) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var bar := HBoxContainer.new()
	bar.theme = UiTheme.get_theme()
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.position = Vector2(0, 4)
	bar.size = Vector2(634, 18)
	layer.add_child(bar)
	for entry in [["HUD_SWITCH", player.switch_leader], ["HUD_MENU", _open_menu]]:
		var button := UiTheme.button(tr(entry[0]), entry[1])
		button.focus_mode = Control.FOCUS_NONE
		var background := StyleBoxFlat.new()
		background.bg_color = Color(0.05, 0.05, 0.09, 0.7)
		background.set_content_margin_all(3)
		background.content_margin_left = 6
		background.content_margin_right = 6
		button.add_theme_stylebox_override("normal", background)
		bar.add_child(button)


func _open_menu() -> void:
	if not Dialogue.is_open() and not SceneRouter.is_busy() and not get_tree().paused:
		add_child(PauseMenu.new())


## Tab / Start : menu de pause.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") and not Dialogue.is_open() and not SceneRouter.is_busy() and not get_tree().paused:
		get_viewport().set_input_as_handled()
		_open_menu()


func _start_position() -> Vector2:
	if GameState.player_position != null:
		return GameState.player_position
	var marker := _spawns.get_node_or_null(GameState.spawn_name) as Marker2D
	if marker == null:
		marker = _spawns.get_node("start")
	return marker.position


func _show_map_name() -> void:
	if map_name == "":
		return
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var label := Label.new()
	label.text = tr(map_name)
	label.size = Vector2(640, 30)
	label.position = Vector2(0, 60)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.7))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.modulate.a = 0.0
	layer.add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.6).set_delay(0.4)
	tween.tween_interval(1.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.8)
	tween.tween_callback(layer.queue_free)


## Murs invisibles tout autour de la carte : on ne sort que par les sorties (Exits), jamais
## hors de l'écran (la caméra s'arrête au bord de la carte, le héros disparaîtrait).
func _add_map_walls(bounds: Rect2) -> void:
	var walls := StaticBody2D.new()
	walls.name = "BordsCarte"
	const THICKNESS := 64.0
	for rect in [
			Rect2(bounds.position.x - THICKNESS, bounds.position.y - THICKNESS, bounds.size.x + THICKNESS * 2, THICKNESS),
			Rect2(bounds.position.x - THICKNESS, bounds.end.y, bounds.size.x + THICKNESS * 2, THICKNESS),
			Rect2(bounds.position.x - THICKNESS, bounds.position.y, THICKNESS, bounds.size.y),
			Rect2(bounds.end.x, bounds.position.y, THICKNESS, bounds.size.y)]:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = rect.get_center()
		walls.add_child(collision)
	add_child(walls)


## Démo (`-- --autoplay`) : le joueur suit le chemin défini par les marqueurs "auto_1", "auto_2"...
func _play_autoplay(player: Player) -> void:
	if not "--autoplay" in OS.get_cmdline_user_args():
		return
	var index := GameState.autoplay_step + 1  # reprend là où la démo s'était arrêtée (après un combat)
	while _spawns.has_node("auto_%d" % index):
		player.auto_path.append(_spawns.get_node("auto_%d" % index).position)
		index += 1


## Première carte : comment se déplacer, parler, ouvrir le menu (une fois le nom du lieu affiché).
func _show_first_tip() -> void:
	if GameState.seen_tips.has(&"map"):
		return
	await get_tree().create_timer(1.6).timeout
	if is_inside_tree() and not Dialogue.is_open() and not get_tree().paused:
		Tutorial.show_tip(&"map")


## Reflets dans l'eau et les flaques : le joueur et les ennemis (ils bougent), et les objets
## qui ont de l'eau ou un sol à flaques juste sous eux (les autres n'en auraient jamais).
func _add_reflections(outdoor: bool) -> void:
	for child in _objects.get_children():
		if child is Player or child is MapEnemy \
				or GroundDressing.has_surface_below(_ground, child.global_position, Reflection.REFLECT_DEPTH, outdoor):
			Reflection.attach(child)


## Petits animaux du lieu (écureuils, lapins, daims), qui vont et viennent autour du héros,
## et groupes d'oiseaux au bord de l'eau.
func _add_critters(map_area: Rect2) -> void:
	var preset: Dictionary = Atmosphere.PRESETS[atmosphere]
	var counts: Dictionary = preset.critters
	var flocks: int = preset.get("bird_flocks", 0)
	if counts.is_empty() and flocks <= 0:
		return
	var spawner := CritterSpawner.new()
	spawner.objects = _objects
	spawner.ground = _ground
	spawner.area = map_area
	spawner.counts = counts
	spawner.bird_flocks = flocks
	add_child(spawner)


## Feuilles que le vent détache des feuillus, au sol ou sur l'eau (avec le courant).
func _add_leaf_fall(map_area: Rect2) -> void:
	var rate: float = Atmosphere.PRESETS[atmosphere].get("fallen_leaves", 0)
	if rate <= 0.0:
		return
	var leaf_fall := LeafFall.new()
	leaf_fall.name = "ChuteDeFeuilles"
	leaf_fall.objects = _objects
	leaf_fall.ground = _ground
	leaf_fall.area = map_area
	leaf_fall.rate = rate
	leaf_fall.flow = RiverFlow.build(_ground, river_downstream)
	add_child(leaf_fall)


## Poissons dans les points d'eau (pas dans les flaques) et coin de pêche qui suit le héros
## le long des rives (actif une fois la canne obtenue).
func _add_fishing() -> void:
	var ponds := FishPond.create_all(_ground, scene_file_path.get_file().get_basename())
	if ponds.is_empty():
		return
	for pond in ponds:
		add_child(pond)
	var spot := FishingSpot.new()
	spot.name = "CoinDePeche"
	spot.ground = _ground
	spot.ponds = ponds
	add_child(spot)


## Ambiance du lieu, placée juste après le sol et ses bords : la brume passe sous les personnages.
func _add_atmosphere(below: Node) -> Atmosphere:
	var tile_size := Vector2(_ground.tile_set.tile_size)
	var used := _ground.get_used_rect()
	var look := Atmosphere.new()
	look.setup(atmosphere, Rect2(Vector2(used.position) * tile_size, Vector2(used.size) * tile_size), _ground, fireflies)
	add_child(look)
	move_child(look, below.get_index() + 1)
	return look
