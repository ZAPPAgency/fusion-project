@tool
class_name PineTree
extends StaticBody2D
## Sapin (assets/props/sapin/sapin.aseprite : 6 tailles, teinte claire ou sombre).
## L'origine est au pied du tronc ; seul le tronc bloque. Il se balance au vent et s'efface
## quand le héros passe derrière (voir Foliage).

const SHEET := preload("res://assets/props/sapin/Clair.png")
const SHEET_DARK := preload("res://assets/props/sapin/Sombre.png")
const FRAME := Vector2(64, 104)
const ORIGIN := Vector2(32, 100)  ## Pied du tronc dans une image
const HEIGHTS: Array[float] = [58, 64, 70, 78, 86, 96]  ## Hauteur dessinée de chaque image

@export var height := 64.0:  ## Choisit l'image de taille la plus proche
	set(value):
		height = value
		queue_redraw()
@export var dark := false:  ## Forêt profonde : feuillage plus sombre
	set(value):
		dark = value
		queue_redraw()


func _ready() -> void:
	material = Foliage.sway_material(HEIGHTS[frame_for(height)])
	if Engine.is_editor_hint():
		set_process(false)
		return
	var shape := RectangleShape2D.new()
	shape.size = Vector2(10, 8)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = Vector2(0, -4)
	add_child(collision)


func _process(delta: float) -> void:
	Foliage.update_fade(self, height * 0.28, height, delta)


func _draw() -> void:
	draw_body(self)


## Dessin de l'objet sur `canvas` (lui-même, ou son reflet : voir Reflection).
func draw_body(canvas: CanvasItem) -> void:
	var sheet: Texture2D = SHEET_DARK if dark else SHEET
	canvas.draw_texture_rect_region(sheet, Rect2(-ORIGIN, FRAME), Rect2(Vector2(frame_for(height) * FRAME.x, 0), FRAME))


## Image de sapin.aseprite dont la hauteur est la plus proche de `tree_height`.
static func frame_for(tree_height: float) -> int:
	var best := 0
	for i in HEIGHTS.size():
		if absf(HEIGHTS[i] - tree_height) < absf(HEIGHTS[best] - tree_height):
			best = i
	return best
