class_name WindowLight
extends Node2D
## Tache de lumière qu'une fenêtre éclairée dessine au sol devant la maison
## (assets/props/fenetre_sol/fenetre_sol.aseprite). Placée au pied du mur, sous la fenêtre.
##
## Une « fausse » lumière : l'image est ajoutée au sol (mélange additif, couleurs > 1 pour le
## glow), sans PointLight2D ni ombre calculée. Le noir de l'image (croisillons, silhouette
## d'un habitant) n'ajoute rien : il se lit comme une ombre dans la tache.
## La maison règle `intensity` (allumage, vacillement, extinction) et `animation`.

const FOLDER := "fenetre_sol"
const Z := -1  ## Au-dessus du sol et de ses bords, sous les personnages et le décor

static var _material: CanvasItemMaterial

## 0 = éteinte, 1 = pleine lumière.
var intensity := 0.0:
	set(value):
		if not is_equal_approx(value, intensity):
			intensity = value
			visible = intensity > 0.004
			queue_redraw()
var color := Color(1.0, 0.78, 0.5)  ## Teinte de la lumière (multipliée par strength)
var strength := 1.4  ## > 1 : la tache rayonne un peu avec le glow
## Tag de fenetre_sol.aseprite joué (« lit » : personne devant la fenêtre).
var animation := &"lit":
	set(value):
		if value != animation:
			animation = value
			_time = 0.0
			_load()
var looping := true

var _texture: Texture2D
var _frame_size := Vector2.ZERO
var _frame := 0
var _frames := 1
var _time := 0.0


func _ready() -> void:
	z_index = Z
	z_as_relative = false
	if _material == null:
		_material = CanvasItemMaterial.new()
		_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = _material
	visible = false
	_load()


func _load() -> void:
	_texture = AsepriteSheet.strip(FOLDER, animation)
	_frame_size = AsepriteSheet.frame_size(FOLDER, animation)
	_frames = AsepriteSheet.durations(FOLDER, animation).size()
	_frame = 0
	queue_redraw()


## Avance l'animation (appelé par la maison, seulement quand la tache se voit).
func advance(delta: float) -> void:
	if _frames <= 1:
		return
	_time += delta
	var frame := AsepriteSheet.frame_at(FOLDER, animation, _time, looping)
	if frame != _frame:
		_frame = frame
		queue_redraw()


## Image affichée de l'animation en cours.
func current_frame() -> int:
	return _frame


## Fin d'une animation jouée une fois (looping = false) ?
func finished() -> bool:
	return not looping and _time >= AsepriteSheet.length(FOLDER, animation)


func _draw() -> void:
	if _texture == null:
		return
	var tint := Color(color.r * strength * intensity, color.g * strength * intensity, color.b * strength * intensity)
	var source := Rect2(Vector2(_frame * _frame_size.x, 0), _frame_size)
	draw_texture_rect_region(_texture, Rect2(Vector2(-_frame_size.x / 2.0, 0), _frame_size), source, tint)
