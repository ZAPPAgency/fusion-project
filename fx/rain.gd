class_name Rain
extends Node2D
## Pluie : des stries fines qui tombent en biais avec le vent, et de petites éclaboussures au sol.
## Sa force suit Weather.rain (elle apparaît et s'efface en douceur). Sur une carte, elle suit
## la caméra ; en combat (follow_camera = false), elle couvre l'écran fixe.
## Les ronds dans l'eau et les flaques sont dans les shaders (surface.gdshaderinc).

const VIEW := Vector2(640, 360)
const WIND := Vector2(0.22, 1.0)  ## Direction de chute (le vent pousse vers la droite)
const DROPS := [90, 190, 320]  ## Nombre de gouttes selon la qualité (basse, moyenne, haute)
const SPLASHES := [20, 50, 90]

var follow_camera := true

var _drops: CPUParticles2D
var _splashes: CPUParticles2D


func _ready() -> void:
	z_index = 60  # devant tout le décor (l'interface est sur d'autres calques)
	_build()
	Settings.quality_changed.connect(_build)


func _build() -> void:
	for child in get_children():
		child.queue_free()
	var quality := int(Settings.quality)
	_drops = _make_drops(DROPS[quality])
	_splashes = _make_splashes(SPLASHES[quality])
	_update(0.0)


func _process(_delta: float) -> void:
	if follow_camera:
		var camera := get_viewport().get_camera_2d()
		if camera:
			global_position = camera.get_screen_center_position()
	_update(Weather.rain if Weather.outdoor else 0.0)


func _update(strength: float) -> void:
	visible = strength > 0.01
	modulate.a = strength
	if _drops:
		_drops.emitting = strength > 0.05
		_splashes.emitting = strength > 0.3


## Strie de pluie : 1 × 8 pixels, plus opaque en bas.
static func _streak_texture() -> ImageTexture:
	var image := Image.create(1, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		image.set_pixel(0, y, Color(1, 1, 1, 0.15 + 0.85 * y / 7.0))
	return ImageTexture.create_from_image(image)


func _make_drops(amount: int) -> CPUParticles2D:
	var drops := CPUParticles2D.new()
	drops.texture = _streak_texture()
	drops.amount = amount
	drops.lifetime = 0.9
	drops.preprocess = 0.9
	drops.local_coords = true  # les gouttes restent dans le champ quand la caméra bouge
	drops.position = Vector2(-60, -VIEW.y / 2 - 30)  # tombent en biais : on part un peu à gauche
	drops.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	drops.emission_rect_extents = Vector2(VIEW.x / 2 + 80, 10)
	drops.direction = WIND.normalized()
	drops.spread = 3.0
	drops.gravity = Vector2.ZERO
	drops.initial_velocity_min = 430.0
	drops.initial_velocity_max = 520.0
	drops.particle_flag_align_y = true
	drops.scale_amount_min = 0.8
	drops.scale_amount_max = 1.3
	drops.color = Color(0.72, 0.8, 1.0, 0.45)
	add_child(drops)
	return drops


func _make_splashes(amount: int) -> CPUParticles2D:
	var splashes := CPUParticles2D.new()
	splashes.amount = amount
	splashes.lifetime = 0.28
	splashes.local_coords = true
	splashes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	splashes.emission_rect_extents = VIEW / 2
	splashes.direction = Vector2.UP
	splashes.spread = 70.0
	splashes.initial_velocity_min = 12.0
	splashes.initial_velocity_max = 28.0
	splashes.gravity = Vector2(0, 160)
	splashes.scale_amount_min = 1.0
	splashes.scale_amount_max = 1.5
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	ramp.colors = PackedColorArray([Color(0.8, 0.86, 1.0, 0.0), Color(0.8, 0.86, 1.0, 0.55), Color(0.8, 0.86, 1.0, 0.0)])
	splashes.color_ramp = ramp
	add_child(splashes)
	return splashes
