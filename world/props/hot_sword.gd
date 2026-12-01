@tool
class_name HotSword
extends Node2D
## Lame d'épée chauffée au rouge posée sur l'enclume (assets/props/epee_chaude). Le forgeron
## règle `heat` : elle rougeoie fort au sortir du feu et refroidit quand on la laisse.
## L'origine est le dessus de l'enclume ; la lame est posée dessus.

const FOLDER := "epee_chaude"
const TAG := "hot"

@export_range(0.0, 5.0) var glow := 2.4  ## Éclat du métal chaud (> 1 : il rayonne)
@export_range(1.0, 120.0) var cool_time := 25.0  ## Secondes pour refroidir complètement

## 1 = au sortir du feu, 0 = froide.
var heat := 1.0:
	set(value):
		heat = clampf(value, 0.0, 1.0)
		queue_redraw()

var _time := 0.0
var _frame := 0
var _texture: Texture2D
var _glow: Texture2D
var _size := Vector2.ZERO


func _ready() -> void:
	z_index = 1  # par-dessus l'enclume
	_texture = AsepriteSheet.strip(FOLDER, TAG)
	_glow = AsepriteSheet.strip(FOLDER, TAG, true)
	_size = AsepriteSheet.frame_size(FOLDER, TAG)


## Refroidit (quand le forgeron ne la travaille pas).
func cool(delta: float) -> void:
	heat -= delta / cool_time


func _process(delta: float) -> void:
	_time += delta
	var frame := AsepriteSheet.frame_at(FOLDER, TAG, _time)
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	if _texture == null:
		return
	var rect := Rect2(Vector2(-_size.x / 2.0, -_size.y / 2.0 - 1.0), _size)
	var source := Rect2(Vector2(_frame * _size.x, 0), _size)
	draw_texture_rect_region(_texture, rect, source)
	if _glow and heat > 0.0:
		var shine := glow * heat
		draw_texture_rect_region(_glow, rect, source, Color(shine, shine * (0.6 + 0.4 * heat), shine * heat, minf(1.0, heat * 2.0)))
