@tool
class_name LeafyTree
extends StaticBody2D
## Feuillu (assets/props/arbre/arbre.aseprite : chêne ou hêtre, 4 formes chacun).
## L'origine est au pied du tronc ; seul le tronc bloque. Il se balance au vent et sa cime
## s'efface quand le héros passe derrière (voir Foliage).

enum Species { CHENE, HETRE }

const SHEETS := {
	Species.CHENE: preload("res://assets/props/arbre/Chene.png"),
	Species.HETRE: preload("res://assets/props/arbre/Hetre.png"),
}
const FRAME := Vector2(120, 144)
const ORIGIN := Vector2(60, 138)  ## Pied du tronc dans une image
const SHAPES := 4
const CROWN := Vector2(46, 126)  ## Demi-largeur et hauteur de la cime (pour s'effacer)

@export var species := Species.CHENE:
	set(value):
		species = value
		queue_redraw()
@export_range(0, 3) var shape := 0:
	set(value):
		shape = clampi(value, 0, SHAPES - 1)
		queue_redraw()


func _ready() -> void:
	material = Foliage.sway_material(CROWN.y)
	if Engine.is_editor_hint():
		set_process(false)
		return
	var trunk := RectangleShape2D.new()
	trunk.size = Vector2(12, 8)
	var collision := CollisionShape2D.new()
	collision.shape = trunk
	collision.position = Vector2(0, -4)
	add_child(collision)


func _process(delta: float) -> void:
	Foliage.update_fade(self, CROWN.x, CROWN.y, delta)


func _draw() -> void:
	draw_body(self)


## Dessiné sur `canvas` : l'arbre lui-même, ou son reflet (voir Reflection).
func draw_body(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect_region(SHEETS[species], Rect2(-ORIGIN, FRAME), Rect2(Vector2(shape * FRAME.x, 0), FRAME))
