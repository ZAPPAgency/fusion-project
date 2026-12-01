@tool
class_name ForgeProp
extends StaticBody2D
## Objet de l'atelier du forgeron (assets/props/atelier/atelier.aseprite) : enclume ou tas de
## bois. L'origine est le pied (repère vert) ; l'emprise (repère cyan) bloque le passage.
##
## Enclume : `strike()` fait jaillir des étincelles (assets/props/etincelles) et un éclair de
## lumière à l'endroit où le marteau tombe (repère jaune, dessus de l'enclume).

const FOLDER := "atelier"
const SPARKS := "etincelles"

## Tag de atelier.aseprite : anvil, anvil_hammer (marteau posé dessus) ou woodpile.
@export var tag := "anvil":
	set(value):
		tag = value
		_load()

@export_group("Coups de marteau")
@export var flash_color := Color(1.0, 0.75, 0.45)
@export_range(0.0, 4.0) var flash_energy := 1.4  ## Éclair à chaque coup
@export_range(0.02, 1.0) var flash_time := 0.16
@export_range(1, 40) var sparks_per_hit := 12
@export var sparks_color := Color(3.0, 2.3, 1.4)  ## > 1 : elles brillent

var _texture: Texture2D
var _foot := Vector2.ZERO
var _markers := {}
var _sparks: CPUParticles2D
var _flash: PointLight2D


func _ready() -> void:
	_load()
	if Engine.is_editor_hint():
		return
	var base := marker("base")
	var shape := RectangleShape2D.new()
	shape.size = base.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = base.get_center()
	add_child(collision)


## Dessus de l'enclume (où l'épée est posée et où tombe le marteau), en coordonnées de l'objet.
func anvil_top() -> Vector2:
	return marker("door").get_center()


## Coup de marteau : étincelles et éclair de lumière.
func strike() -> void:
	if _sparks == null:
		_make_effects()
	_sparks.amount = Settings.particles(sparks_per_hit)
	_sparks.restart()
	_flash.enabled = true
	_flash.energy = flash_energy
	var tween := create_tween()
	tween.tween_property(_flash, "energy", 0.0, flash_time).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _flash.enabled = false)


func _make_effects() -> void:
	_sparks = CPUParticles2D.new()
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material.particles_animation = true
	material.particles_anim_h_frames = AsepriteSheet.durations(SPARKS, "spark").size()
	material.particles_anim_loop = false
	_sparks.material = material
	_sparks.texture = AsepriteSheet.strip(SPARKS, "spark")
	_sparks.anim_offset_curve = ForgeFurnace._ramp()
	_sparks.position = anvil_top()
	_sparks.z_index = 3
	_sparks.one_shot = true
	_sparks.emitting = false
	_sparks.explosiveness = 1.0
	_sparks.lifetime = 0.45
	_sparks.direction = Vector2.UP
	_sparks.spread = 70.0
	_sparks.gravity = Vector2(0, 240)
	_sparks.initial_velocity_min = 35.0
	_sparks.initial_velocity_max = 85.0
	_sparks.color = sparks_color
	add_child(_sparks)
	_flash = PointLight2D.new()
	_flash.texture = FxLibrary.light_texture()
	_flash.color = flash_color
	_flash.texture_scale = 0.9
	_flash.height = 20.0
	_flash.position = anvil_top()
	_flash.enabled = false
	add_child(_flash)


func _load() -> void:
	_texture = AsepriteSheet.strip(FOLDER, tag)
	_markers = AsepriteSheet.markers(FOLDER, tag)
	var feet: Array = _markers.get("foot", [])
	_foot = feet[0].position if not feet.is_empty() else Vector2.ZERO
	queue_redraw()


func marker(kind: String) -> Rect2:
	var list: Array = _markers.get(kind, [])
	return Rect2(list[0].position - _foot, list[0].size) if not list.is_empty() else Rect2()


func _draw() -> void:
	draw_body(self)


## Dessin de l'objet sur `canvas` (lui-même, ou son reflet : voir Reflection).
func draw_body(canvas: CanvasItem) -> void:
	if _texture:
		canvas.draw_texture(_texture, -_foot)
