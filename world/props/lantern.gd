@tool
class_name Lantern
extends StaticBody2D
## Lanterne sur poteau (assets/props/lanterne/lanterne.aseprite) : éclaire les alentours d'une
## lumière chaude qui vacille, la flamme bouge ; quelques papillons de nuit tournent autour
## (pas en qualité basse).

const SHEET := preload("res://assets/props/lanterne/Lanterne.png")
const GLOW := preload("res://assets/props/lanterne/Lanterne_lumiere.png")  ## Verre et flamme
const FRAME := Vector2(16, 56)
const ORIGIN := Vector2(8, 53)  ## Pied du poteau dans une image
const FRAMES := 4
const FRAME_TIME := 0.12
const GLOW_COLOR := Color(2.6, 2.6, 2.6)  ## > 1 : la flamme rayonne avec le glow

var _light: PointLight2D
var _time := 0.0
var _moths: CPUParticles2D
var _frame := 0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var shape := RectangleShape2D.new()
	shape.size = Vector2(6, 6)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = Vector2(0, -3)
	add_child(collision)
	_light = PointLight2D.new()
	_light.texture = FxLibrary.light_texture()
	_light.color = Color(1.0, 0.72, 0.4)
	_light.energy = 0.9
	_light.texture_scale = 2.2
	_light.height = 70.0  # hauteur au-dessus du sol : la lumière rase le relief des tiles (normal maps)
	_light.position = Vector2(0, -38)
	add_child(_light)
	_make_moths()
	Settings.quality_changed.connect(_make_moths)


func _make_moths() -> void:
	if _moths:
		_moths.queue_free()
		_moths = null
	if Settings.quality == Settings.Quality.LOW:
		return
	_moths = CPUParticles2D.new()
	_moths.material = FxLibrary.unshaded_material()
	_moths.position = Vector2(0, -40)
	_moths.z_index = 2
	_moths.amount = Settings.particles(4)
	_moths.lifetime = 3.0
	_moths.preprocess = 3.0
	_moths.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_moths.emission_sphere_radius = 9.0
	_moths.gravity = Vector2.ZERO
	_moths.spread = 180.0
	_moths.initial_velocity_min = 2.0
	_moths.initial_velocity_max = 6.0
	_moths.orbit_velocity_min = 0.25  # tournent autour de la flamme
	_moths.orbit_velocity_max = 0.6
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	var wing := Color(1.5, 1.3, 1.0)
	ramp.colors = PackedColorArray([Color(wing, 0.0), Color(wing, 0.9), Color(wing, 0.9), Color(wing, 0.0)])
	_moths.color_ramp = ramp
	add_child(_moths)


func _process(delta: float) -> void:
	if _light:
		_time += delta
		_light.energy = (0.85 + sin(_time * 7.0) * 0.05 + sin(_time * 13.0) * 0.04) * DayCycle.lamp_factor()
		var frame := int(_time / FRAME_TIME) % FRAMES
		if frame != _frame:
			_frame = frame
			queue_redraw()


func _draw() -> void:
	draw_body(self)


## Dessin de l'objet sur `canvas` (lui-même, ou son reflet : voir Reflection).
func draw_body(canvas: CanvasItem) -> void:
	var source := Rect2(Vector2(_frame * FRAME.x, 0), FRAME)
	canvas.draw_texture_rect_region(SHEET, Rect2(-ORIGIN, FRAME), source)
	canvas.draw_texture_rect_region(GLOW, Rect2(-ORIGIN, FRAME), source, GLOW_COLOR * _glow_factor())


## La flamme rayonne moins le jour (elle reste allumée, mais ne domine plus la scène).
func _glow_factor() -> float:
	if Engine.is_editor_hint():
		return 1.0
	return lerpf(0.45, 1.0, DayCycle.lamp_factor())
