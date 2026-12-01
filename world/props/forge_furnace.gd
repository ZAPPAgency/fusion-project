@tool
class_name ForgeFurnace
extends StaticBody2D
## Fourneau de la forge (assets/props/forge/forge.aseprite) : feu dans la bouche de pierre,
## lumière orange qui vacille et éclaire les alentours (surtout le soir), braises qui
## s'envolent du conduit.
##
## Le forgeron l'attise (`boost()`) : flammes plus hautes et lumière plus forte pendant un
## moment, puis le feu redescend doucement. Quand la forge ne travaille pas (`working` faux,
## la nuit), il ne reste que des braises qui palpitent.

signal fire_boosted  ## Du bois vient d'être jeté dans le feu (point d'accroche pour le son)

const FOLDER := "forge"
const BRAISES := "braises"

@export_group("Feu")
@export var light_color := Color(1.0, 0.55, 0.2)
@export_range(0.0, 4.0) var light_energy := 1.1  ## Lumière du feu normal
@export_range(0.2, 6.0) var light_range := 2.0  ## Portée de la lumière du feu normal
@export_range(0.0, 2.0) var boost_strength := 0.8  ## Le bois ajoute ça au feu (1 = feu normal)
@export_range(0.5, 30.0) var boost_duration := 7.0  ## Secondes pour redescendre au feu normal
@export_range(0.0, 1.0) var embers_level := 0.25  ## Feu de la nuit (braises seules)
@export_range(0.0, 1.0) var flicker := 0.5  ## Vacillement de la lumière
@export_range(0.0, 5.0) var glow := 2.6  ## Éclat des flammes (> 1 : elles rayonnent)

## La forge travaille : feu entretenu. Sinon il retombe en braises.
var working := true
## Force du feu : 1 = normal, plus quand on vient de l'attiser, embers_level la nuit.
var heat := 1.0

var _boost := 0.0
var _time := 0.0
var _tag := "fire"
var _frame := 0
var _texture: Texture2D
var _glow: Texture2D
var _foot := Vector2.ZERO
var _markers := {}
var _light: PointLight2D
var _embers: CPUParticles2D


func _ready() -> void:
	_load(_tag)
	if Engine.is_editor_hint():
		return
	var base := _marker("base")
	var shape := RectangleShape2D.new()
	shape.size = base.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = base.get_center()
	add_child(collision)
	_light = PointLight2D.new()
	_light.texture = FxLibrary.light_texture()
	_light.color = light_color
	_light.height = 30.0  # hauteur au-dessus du sol : la lumière rase le relief des tiles (normal maps)
	_light.position = _marker("door").get_center() + Vector2(0, 6)
	add_child(_light)
	_make_embers()
	Settings.quality_changed.connect(_make_embers)


## Du bois dans le feu : il s'intensifie, puis redescend en boost_duration secondes.
func boost() -> void:
	_boost = boost_strength
	fire_boosted.emit()


## Où tombent les bûches (bouche du foyer), en coordonnées du fourneau.
func mouth() -> Vector2:
	return _marker("door").get_center()


func _process(delta: float) -> void:
	step(delta)


## Avance le feu de `delta` secondes (les tests l'appellent directement).
func step(delta: float) -> void:
	_time += delta
	_boost = move_toward(_boost, 0.0, delta * boost_strength / boost_duration)
	var target := 1.0 + _boost if working else embers_level
	heat = move_toward(heat, target, delta * (0.6 if target < heat else 2.0))
	var tag := "fire_strong" if heat > 1.3 else ("fire" if heat > 0.55 else "embers")
	if tag != _tag:
		_load(tag)
	var frame := AsepriteSheet.frame_at(FOLDER, _tag, _time)
	if frame != _frame:
		_frame = frame
		queue_redraw()
	if _light:
		var wave := sin(_time * 9.0) * 0.6 + sin(_time * 17.0) * 0.4 + sin(_time * 4.3) * 0.3
		var daytime := 0.5 + 0.5 * DayCycle.lamp_factor()  # un feu se voit aussi de jour, en plus faible
		_light.energy = light_energy * minf(heat, 1.5) * (1.0 + wave * 0.1 * flicker) * daytime
		_light.texture_scale = light_range * (0.75 + 0.25 * heat)
	if _embers:
		_embers.speed_scale = clampf(heat, 0.4, 1.8)
		_embers.modulate.a = clampf(heat, 0.2, 1.0)


func _load(tag: String) -> void:
	_tag = tag
	_texture = AsepriteSheet.strip(FOLDER, tag)
	_glow = AsepriteSheet.strip(FOLDER, tag, true)
	_markers = AsepriteSheet.markers(FOLDER, tag)
	var feet: Array = _markers.get("foot", [])
	_foot = feet[0].position if not feet.is_empty() else Vector2.ZERO
	_frame = 0
	queue_redraw()


func _marker(kind: String) -> Rect2:
	var list: Array = _markers.get(kind, [])
	return Rect2(list[0].position - _foot, list[0].size) if not list.is_empty() else Rect2()


## Braises qui s'envolent du conduit (assets/props/braises).
func _make_embers() -> void:
	if _embers:
		_embers.queue_free()
	_embers = CPUParticles2D.new()
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material.particles_animation = true
	material.particles_anim_h_frames = AsepriteSheet.durations(BRAISES, "ember").size()
	material.particles_anim_loop = false
	_embers.material = material
	_embers.texture = AsepriteSheet.strip(BRAISES, "ember")
	_embers.anim_offset_curve = _ramp()
	_embers.position = _marker("chimney").position
	_embers.z_index = 2
	_embers.amount = Settings.particles(7)
	_embers.lifetime = 1.8
	_embers.direction = Vector2.UP
	_embers.spread = 22.0
	_embers.gravity = Vector2(4, -16)
	_embers.initial_velocity_min = 10.0
	_embers.initial_velocity_max = 22.0
	_embers.color = Color(2.6, 1.6, 0.9)
	add_child(_embers)


## Courbe 0 → 1 sur la vie d'une particule : elle passe par toutes les images de sa bande.
static func _ramp() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(1.0, 0.99))
	return curve


func _draw() -> void:
	draw_body(self)


## Dessin de l'objet sur `canvas` (lui-même, ou son reflet : voir Reflection).
func draw_body(canvas: CanvasItem) -> void:
	if _texture == null:
		return
	var size := AsepriteSheet.frame_size(FOLDER, _tag)
	var source := Rect2(Vector2(_frame * size.x, 0), size)
	canvas.draw_texture_rect_region(_texture, Rect2(-_foot, size), source)
	if _glow:
		var shine := glow * clampf(0.75 + 0.15 * heat, 0.6, 1.05)  # les grandes flammes suffisent à montrer le feu attisé
		canvas.draw_texture_rect_region(_glow, Rect2(-_foot, size), source, Color(shine, shine, shine))
