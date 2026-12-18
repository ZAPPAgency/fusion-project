class_name Atmosphere
extends Node2D
## Ambiance « 2D-HD » d'une carte d'exploration, selon le lieu et la qualité des effets :
## - brume qui dérive au ras du sol (sous les personnages, éclairée par les lanternes),
##   et lambeaux plus fins devant eux : on marche dans la brume ;
## - ombres de nuages qui passent et rayons de soleil ou de lune en biais (au-dessus de tout),
##   selon l'heure et la météo (DayCycle) ; en forêt, taches de lumière filtrées par les feuilles ;
## - particules : feuilles portées par le vent, lucioles, poussière, reflets de lune sur l'eau ;
##   en forêt, des feuilles se détachent aussi des feuillus et se posent au sol ou sur l'eau
##   ("fallen_leaves", feuilles par minute : voir LeafFall, créé par GameMap) ;
## - effets d'écran : flou « tilt-shift » en haut et en bas, voile de distance en haut
##   (fx/shaders/hd2d_screen.gdshader), sur l'image du monde seulement (pas l'interface) ;
## - dehors : pluie (fx/rain.gd) et flaques / sol mouillé (fx/shaders/puddles.gdshader),
##   selon la météo (autoload Weather).
##
## Pour rester léger (navigateur, petites machines) :
## - brume, ombres et rayons = un seul shader par calque, sans texture, calculé seulement
##   sur les pixels visibles ; rien n'est redessiné en GDScript à chaque image ;
## - particules CPU en petit nombre, proportionnel à la taille de la carte et plafonné ;
## - qualité basse : pas de shader du tout et un tiers des particules (Settings, touche F3).
## Tout est reconstruit quand la qualité change.

enum Preset { VILLAGE, FOREST, CHAPEL }

const SCREEN_AREA := 640.0 * 360.0
const MAX_PARTICLES := 70  ## Plafond par effet, même sur une grande carte

## Réglages de chaque lieu. Densités par écran (les particules suivent la taille de la carte) ;
## "fallen_leaves" : feuilles qui tombent des feuillus, par minute (LeafFall).
const PRESETS := {
	Preset.VILLAGE: {"outdoor": true, "canopy": false, "mist": 0.16, "front_mist": 0.09, "mist_color": Color(0.85, 0.9, 1.0), "shadows": 0.2, "shafts": 0.05,
		"leaves": 8, "leaf_colors": [Color("7a5a2a"), Color("4f6a33")], "dust": 0, "sparkles": true,
		"blur": Vector2(1.6, 1.0), "haze": 0.2, "haze_color": Color(0.32, 0.36, 0.48),
		"critters": {Critter.Kind.LAPIN: 2}, "bird_flocks": 1, "fallen_leaves": 0},
	Preset.FOREST: {"outdoor": true, "canopy": true, "mist": 0.2, "front_mist": 0.08, "mist_color": Color(0.72, 0.82, 1.0), "shadows": 0.26, "shafts": 0.14,
		"leaves": 14, "leaf_colors": [Color("2f4a2a"), Color("5a4424")], "dust": 0, "sparkles": true,
		"blur": Vector2(1.7, 1.1), "haze": 0.18, "haze_color": Color(0.22, 0.28, 0.42),
		"critters": {Critter.Kind.ECUREUIL: 3, Critter.Kind.LAPIN: 2, Critter.Kind.DAIM: 1}, "bird_flocks": 2, "fallen_leaves": 10},
	Preset.CHAPEL: {"outdoor": false, "canopy": false, "mist": 0.14, "front_mist": 0.07, "mist_color": Color(0.78, 0.66, 1.0), "shadows": 0.0, "shafts": 0.12,
		"leaves": 0, "leaf_colors": [], "dust": 18, "sparkles": false,
		"blur": Vector2(1.2, 0.8), "haze": 0.14, "haze_color": Color(0.3, 0.24, 0.42),
		"critters": {}, "bird_flocks": 0, "fallen_leaves": 0},
}

var preset := Preset.VILLAGE
var area: Rect2  ## Rectangle de la carte, en pixels
var ground: TileMapLayer
var fireflies := false
## Le héros : la bande nette du tilt-shift le suit (la caméra ne le centre plus au bord de la carte).
var focus_node: Node2D

var _screen_material: ShaderMaterial
var _fireflies: CPUParticles2D
var _focus_y := 0.52


## À appeler une fois, avant l'ajout à la scène.
func setup(map_preset: Preset, map_area: Rect2, map_ground: TileMapLayer, with_fireflies: bool) -> void:
	preset = map_preset
	area = map_area
	ground = map_ground
	fireflies = with_fireflies


func _ready() -> void:
	Settings.quality_changed.connect(_build)
	_build()


func _build() -> void:
	for child in get_children():
		child.queue_free()
	_screen_material = null
	_fireflies = null
	var config: Dictionary = PRESETS[preset]
	var screens := area.get_area() / SCREEN_AREA
	if config.outdoor:
		var rain := Rain.new()
		add_child(rain)
		if Settings.quality >= Settings.Quality.MEDIUM:
			_add_puddles()
	if config.canopy:
		_add_canopy_light()
	if Settings.quality >= Settings.Quality.MEDIUM:
		_add_ground_mist(config)
		_add_front_mist(config)
		_add_screen_layer(config)
		_add_sky_layer(config)
	if config.sparkles:
		_add_water_sparkles()
	if config.leaves > 0:
		_add_leaves(config, int(config.leaves * screens))
	if config.dust > 0:
		_add_dust(int(config.dust * screens))
	if fireflies:
		_add_fireflies(int(area.get_area() / 6000.0))


## Bande nette centrée sur le haut du corps du héros, à l'écran (glisse en douceur).
func _process(delta: float) -> void:
	if _fireflies:
		_fireflies.modulate.a = 1.0 - DayCycle.daylight()  # les lucioles sortent la nuit
	if _screen_material == null or not is_instance_valid(focus_node):
		return
	var screen_y := (focus_node.get_global_transform_with_canvas().origin.y - 20.0) / Settings.BASE_SIZE.y
	_focus_y = lerpf(_focus_y, clampf(screen_y, 0.25, 0.75), minf(1.0, delta * 4.0))
	_screen_material.set_shader_parameter("focus_center", _focus_y)


func _count(amount: int) -> int:
	return Settings.particles(mini(amount, MAX_PARTICLES))


# --- Calques en shader ---------------------------------------------------------------

## Rectangle de toute la carte avec le shader de brume (voir fx/shaders/mist.gdshader).
func _mist_layer(params: Dictionary) -> ShaderRect:
	var layer := ShaderRect.new(area)
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://fx/shaders/mist.gdshader")
	for key in params:
		shader_material.set_shader_parameter(key, params[key])
	layer.material = shader_material
	add_child(layer)
	return layer


## Finesse de la brume selon la qualité : octaves de bruit et volutes (déformation du domaine).
## `thin` : couche fine de premier plan, moins coûteuse.
static func mist_detail(thin := false) -> Dictionary:
	var high := Settings.quality == Settings.Quality.HIGH
	if thin:
		return {"octaves": 4 if high else 2, "warp": 0.6 if high else 0.0}
	return {"octaves": 5 if high else 3, "warp": 0.9 if high else 0.0}


## Brume au sol : dessinée juste après le sol, donc sous les personnages et le décor.
func _add_ground_mist(config: Dictionary) -> void:
	if config.mist > 0.0:
		var params := mist_detail()
		params.merge({"mist_density": config.mist, "mist_color": config.mist_color, "mist_scale": Vector2(240, 100)})
		_mist_layer(params)


## Flaques juste au-dessus du sol (sous les reflets et les bords), et sol mouillé par-dessus
## les bords (l'herbe qui déborde sur les chemins se mouille aussi).
func _add_puddles() -> void:
	for mode_and_z in [[1, -3], [2, -1]]:
		var layer := ShaderRect.new(area)
		var shader_material := ShaderMaterial.new()
		shader_material.shader = preload("res://fx/shaders/puddles.gdshader")
		shader_material.set_shader_parameter("layer_mode", mode_and_z[0])
		layer.material = shader_material
		layer.z_index = mode_and_z[1]
		add_child(layer)


## Taches de lumière à travers les feuilles (forêt) : sur le sol et les bords, sous les personnages.
func _add_canopy_light() -> void:
	var layer := ShaderRect.new(area)
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://fx/shaders/canopy_light.gdshader")
	layer.material = shader_material
	layer.z_index = -1
	add_child(layer)


## Lambeaux de brume devant les personnages (sous le ciel) : fins, étirés, plus rapides.
func _add_front_mist(config: Dictionary) -> void:
	if config.front_mist <= 0.0:
		return
	var params := mist_detail(true)
	params.merge({"mist_density": config.front_mist, "mist_color": config.mist_color,
		"mist_scale": Vector2(90, 30), "wind": Vector2(13, 1.5), "coverage": 0.52, "softness": 0.3})
	var layer := _mist_layer(params)
	layer.z_index = 30


## Au-dessus de tout : ombres des nuages et, en qualité haute, rayons de lune.
func _add_sky_layer(config: Dictionary) -> void:
	var shafts: float = config.shafts if Settings.quality == Settings.Quality.HIGH else 0.0
	if config.shadows <= 0.0 and shafts <= 0.0:
		return
	var layer := _mist_layer({"cloud_shadow": config.shadows, "shafts": shafts, "wind": Vector2(5, 2)})
	layer.z_index = 40
	layer.light_mask = 0  # pas éclairé par les lanternes : ce sont des ombres et de la lune


## Calque d'effets d'écran : au-dessus du monde (calque 0), sous les boutons (5), le nom du lieu (10),
## les menus et les dialogues. Plus de points de flou en qualité haute.
func _add_screen_layer(config: Dictionary) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://fx/shaders/hd2d_screen.gdshader")
	shader_material.set_shader_parameter("samples", 12 if Settings.quality == Settings.Quality.HIGH else 6)
	shader_material.set_shader_parameter("blur_top", config.blur.x)
	shader_material.set_shader_parameter("blur_bottom", config.blur.y)
	shader_material.set_shader_parameter("haze", config.haze)
	shader_material.set_shader_parameter("haze_color", config.haze_color)
	shader_material.set_shader_parameter("focus_center", _focus_y)
	_screen_material = shader_material
	var rect := ColorRect.new()
	rect.size = Vector2(Settings.BASE_SIZE)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = shader_material
	layer.add_child(rect)


# --- Particules ---------------------------------------------------------------------

## Émetteur qui couvre toute la carte.
func _area_particles(amount: int, lifetime: float) -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	particles.position = area.get_center()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = area.size / 2
	particles.gravity = Vector2.ZERO
	add_child(particles)
	return particles


static func _fade_ramp(color: Color, peak := 1.0) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(color, 0.0), Color(color, peak), Color(color, peak), Color(color, 0.0)])
	return ramp


## Feuilles et aiguilles emportées par le vent, qui tournoient en traversant la carte.
func _add_leaves(config: Dictionary, amount: int) -> void:
	var leaves := _area_particles(_count(amount), 8.0)
	leaves.z_index = 45
	leaves.direction = Vector2(1, 0.35)
	leaves.spread = 20.0
	leaves.initial_velocity_min = 10.0
	leaves.initial_velocity_max = 22.0
	leaves.tangential_accel_min = -6.0  # trajectoires qui ondulent
	leaves.tangential_accel_max = 6.0
	leaves.angle_min = 0.0
	leaves.angle_max = 360.0
	leaves.angular_velocity_min = -120.0
	leaves.angular_velocity_max = 120.0
	leaves.scale_amount_min = 2.0
	leaves.scale_amount_max = 3.0
	var colors := Gradient.new()
	colors.set_color(0, config.leaf_colors[0])
	colors.set_color(1, config.leaf_colors[1])
	leaves.color_initial_ramp = colors  # chaque feuille a sa couleur entre les deux
	leaves.color_ramp = _fade_ramp(Color.WHITE)


## Lucioles : petites lumières qui flottent et brillent (glow).
func _add_fireflies(amount: int) -> void:
	var flies := _area_particles(_count(amount), 6.0)
	_fireflies = flies
	flies.material = FxLibrary.unshaded_material()
	flies.z_index = 50
	flies.direction = Vector2.UP
	flies.spread = 180.0
	flies.initial_velocity_min = 3.0
	flies.initial_velocity_max = 10.0
	flies.color_ramp = _fade_ramp(Color(2.0, 2.6, 0.8))


## Poussière qui flotte lentement dans l'air (chapelle) et accroche la lumière.
func _add_dust(amount: int) -> void:
	var dust := _area_particles(_count(amount), 9.0)
	dust.material = FxLibrary.unshaded_material()
	dust.z_index = 45
	dust.direction = Vector2(0.4, -1)
	dust.spread = 180.0
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 5.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.45, 0.6, 1.0])
	var pale := Color(1.1, 1.0, 1.3)
	ramp.colors = PackedColorArray([Color(pale, 0.0), Color(pale, 0.35), Color(1.6, 1.5, 1.8, 0.9), Color(pale, 0.35), Color(pale, 0.0)])
	dust.color_ramp = ramp  # chaque grain scintille une fois au milieu de sa vie


## Reflets de lune qui scintillent sur l'eau, à des points pris au hasard dans les cases d'eau.
func _add_water_sparkles() -> void:
	var cells := GroundDressing.cells_of(ground, "eau")
	if cells.is_empty():
		return
	var tile_size := Vector2(ground.tile_set.tile_size)
	var rng := RandomNumberGenerator.new()
	rng.seed = cells.size()
	var points := PackedVector2Array()
	for i in mini(cells.size() * 2, 120):
		var cell: Vector2i = cells[rng.randi() % cells.size()]
		points.append((Vector2(cell) + Vector2(rng.randf(), rng.randf())) * tile_size)
	var sparkles := CPUParticles2D.new()
	sparkles.material = FxLibrary.unshaded_material()
	sparkles.amount = _count(clampi(cells.size() / 2, 4, 40))
	sparkles.lifetime = 1.4
	sparkles.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
	sparkles.emission_points = points
	sparkles.gravity = Vector2.ZERO
	sparkles.initial_velocity_min = 0.0
	sparkles.initial_velocity_max = 2.0
	sparkles.scale_amount_min = 1.0
	sparkles.scale_amount_max = 2.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([Color(1.6, 1.7, 2.0, 0.0), Color(1.6, 1.7, 2.0, 0.9), Color(1.6, 1.7, 2.0, 0.0)])
	sparkles.color_ramp = ramp
	add_child(sparkles)


## Rectangle dessiné une seule fois ; tout le mouvement est dans son shader.
class ShaderRect:
	extends Node2D

	var rect: Rect2

	func _init(area_rect: Rect2) -> void:
		rect = area_rect

	func _draw() -> void:
		draw_rect(rect, Color.WHITE)
