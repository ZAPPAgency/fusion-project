@tool
class_name House
extends StaticBody2D
## Maison (assets/props/maison/maison.aseprite) : colombages, toit, cheminée qui fume,
## fenêtres éclairées qui brillent. L'origine est au milieu du bas de la façade ;
## toute la base bloque le passage.

enum Style { MAISON, MAISON_VERTE, AUBERGE }

## Un tag de maison.aseprite par modèle, et la largeur de sa façade.
const STYLES := {
	Style.MAISON: {"tag": "Maison", "width": 80.0},
	Style.MAISON_VERTE: {"tag": "Maison_verte", "width": 80.0},
	Style.AUBERGE: {"tag": "Auberge", "width": 96.0},
}
const FRAME := Vector2(128, 100)
const ORIGIN := Vector2(64, 95)  ## Milieu du bas de la façade dans l'image
const GLOW_COLOR := Color(2.3, 2.3, 2.3)  ## > 1 : les fenêtres rayonnent avec le glow
const WALL_HEIGHT := 44.0
const ROOF_HEIGHT := 34.0

@export var style := Style.MAISON:
	set(value):
		style = value
		_load_textures()
		queue_redraw()

var width: float:
	get:
		return STYLES[style].width

var _texture: Texture2D
var _glow: Texture2D
var _light: PointLight2D

var _smoke: CPUParticles2D


func _ready() -> void:
	_load_textures()
	if Engine.is_editor_hint():
		return
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 40)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = Vector2(0, -20)
	add_child(collision)
	# Lumière chaude qui sort des fenêtres.
	var light := PointLight2D.new()
	_light = light
	light.texture = FxLibrary.light_texture()
	light.color = Color(1.0, 0.7, 0.4)
	light.energy = 0.5
	light.texture_scale = 1.2
	light.height = 60.0  # hauteur au-dessus du sol : la lumière rase le relief des tiles (normal maps)
	light.position = Vector2(0, -10)
	add_child(light)
	_make_smoke()
	Settings.quality_changed.connect(_make_smoke)


func _chimney_position() -> Vector2:
	return Vector2(roundf(width * 0.22), -WALL_HEIGHT - ROOF_HEIGHT + 4)


## Fumée qui monte de la cheminée et part avec le vent (peu de particules, qui grossissent).
func _make_smoke() -> void:
	if _smoke:
		_smoke.queue_free()
	_smoke = CPUParticles2D.new()
	_smoke.position = _chimney_position() + Vector2(0, -12)
	_smoke.amount = Settings.particles(9)
	_smoke.lifetime = 4.0
	_smoke.preprocess = 4.0
	_smoke.direction = Vector2.UP
	_smoke.spread = 8.0
	_smoke.initial_velocity_min = 7.0
	_smoke.initial_velocity_max = 11.0
	_smoke.gravity = Vector2(4.0, -1.0)  # le vent la couche vers la droite
	_smoke.damping_min = 1.0
	_smoke.damping_max = 2.0
	_smoke.scale_amount_min = 2.0
	_smoke.scale_amount_max = 3.0
	var growth := Curve.new()
	growth.add_point(Vector2(0.0, 0.6))
	growth.add_point(Vector2(1.0, 2.2))
	_smoke.scale_amount_curve = growth
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	ramp.colors = PackedColorArray([Color(0.6, 0.6, 0.65, 0.0), Color(0.6, 0.6, 0.65, 0.4), Color(0.5, 0.5, 0.55, 0.0)])
	_smoke.color_ramp = ramp
	_smoke.z_index = 1
	add_child(_smoke)


func _process(_delta: float) -> void:
	if _light:
		_light.energy = 0.5 * DayCycle.lamp_factor()


func _load_textures() -> void:
	var tag: String = STYLES[style].tag
	_texture = load("res://assets/props/maison/%s.png" % tag)
	_glow = load("res://assets/props/maison/%s_lumiere.png" % tag)


func _draw() -> void:
	draw_body(self)


## Dessin de l'objet sur `canvas` (lui-même, ou son reflet : voir Reflection).
func draw_body(canvas: CanvasItem) -> void:
	if _texture == null:
		return
	canvas.draw_texture(_texture, -ORIGIN)
	canvas.draw_texture(_glow, -ORIGIN, GLOW_COLOR)
