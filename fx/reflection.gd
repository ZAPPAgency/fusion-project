class_name Reflection
extends Node2D
## Reflet d'un objet dans l'eau et les flaques : le même dessin, retourné sous ses pieds.
## Le shader (fx/shaders/reflection.gdshader) ne le montre que sur l'eau et dans les flaques,
## le fait onduler et l'estompe.
##
## L'objet doit soit avoir `draw_body(canvas)` (décors, PNJ, coffre : ils s'y dessinent),
## soit un AnimatedSprite2D (joueur, ennemis : le reflet recopie son image à chaque instant).

const REFLECT_DEPTH := 110.0  ## Jusqu'où, sous les pieds, un reflet peut tomber (pixels)

static var _material: ShaderMaterial

var source: Node2D
var _sprite: AnimatedSprite2D
var _mirror: Sprite2D


## Ajoute un reflet à `target` (rien si l'objet ne sait pas se dessiner pour un reflet).
static func attach(target: Node2D) -> Reflection:
	var sprite := _find_sprite(target)
	if not target.has_method("draw_body") and sprite == null:
		return null
	var reflection := Reflection.new()
	reflection.source = target
	reflection._sprite = sprite
	target.add_child(reflection)
	return reflection


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://fx/shaders/reflection.gdshader")
	return _material


static func _find_sprite(target: Node) -> AnimatedSprite2D:
	for child in target.get_children():
		if child is AnimatedSprite2D:
			return child
	return null


func _ready() -> void:
	scale = Vector2(1, -1)  # retourné autour des pieds de l'objet
	z_index = -2  # sous l'objet et les bords du sol, au-dessus de l'eau et des flaques
	material = shared_material()
	if _sprite:
		_mirror = Sprite2D.new()
		_mirror.centered = false
		_mirror.material = shared_material()
		add_child(_mirror)
	else:
		source.draw.connect(queue_redraw)  # l'objet se redessine (flamme, coffre ouvert...)


func _draw() -> void:
	if _sprite == null:
		source.draw_body(self)


func _process(_delta: float) -> void:
	if _mirror == null:
		return
	_mirror.visible = _sprite.visible and _sprite.sprite_frames != null
	if _mirror.visible:
		_mirror.texture = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
		_mirror.offset = _sprite.offset
		_mirror.position = _sprite.position
		_mirror.scale = _sprite.scale
