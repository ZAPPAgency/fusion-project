class_name Blacksmith
extends Npc
## Gorm le forgeron (assets/props/forgeron/forgeron.aseprite) : on peut lui parler (forge des
## cartes et des héros, comme tout PNJ), et entre deux clients il suit sa routine :
##   FORGE      frappe l'épée rougeoyante sur l'enclume (étincelles et éclair à chaque coup)
##   TO_WOOD    va au tas de bois
##   PICK       ramasse des bûches
##   TO_HEARTH  les porte jusqu'au fourneau
##   ADD_WOOD   les jette dans le feu, qui s'intensifie puis redescend
##   TO_ANVIL   retourne à l'enclume, et on recommence
## Nombre de coups, pauses et allures varient un peu à chaque tour pour ne pas faire mécanique.
## En dehors de ses heures de travail il est rentré chez lui (absent) ; la forge reste en braises.
##
## Il fait partie de la scène world/props/forge.tscn, qui place le fourneau, l'enclume, le tas
## de bois et les points où il se tient.

signal hammer_hit(at: Vector2)  ## Le marteau touche l'enclume (position globale) : son du coup
signal wood_added  ## Les bûches tombent dans le feu

enum State { FORGE, TO_WOOD, PICK, TO_HEARTH, ADD_WOOD, TO_ANVIL, AWAY }

const FOLDER := "forgeron"
const TAGS: Array[String] = ["idle", "hammer", "walk", "pick_wood", "walk_wood", "add_wood"]
const LOOPING: Array[String] = ["idle", "walk", "walk_wood"]
const HAMMER_IMPACT := 5  ## Image de « hammer » où le marteau touche l'enclume
const WOOD_RELEASE := 5  ## Image de « add_wood » où les bûches tombent dans le feu
const FEET := Vector2(19, 44)  ## Pieds dans une image de forgeron.aseprite
## État suivant de la routine.
const NEXT := {
	State.FORGE: State.TO_WOOD, State.TO_WOOD: State.PICK, State.PICK: State.TO_HEARTH,
	State.TO_HEARTH: State.ADD_WOOD, State.ADD_WOOD: State.TO_ANVIL, State.TO_ANVIL: State.FORGE,
}

@export var furnace: ForgeFurnace
@export var anvil: ForgeProp
@export var woodpile: ForgeProp
@export var sword: HotSword
@export var anvil_spot: Marker2D  ## Où il se tient pour frapper (tourné vers l'enclume, à droite)
@export var wood_spot: Marker2D  ## Devant le tas de bois (tourné vers la gauche)
@export var hearth_spot: Marker2D  ## Devant le fourneau (tourné vers la gauche)

@export_group("Routine")
@export var work_hours := Vector2(7.0, 21.0)  ## Il travaille entre ces heures
@export var hits := Vector2i(4, 7)  ## Coups par séance de forge (au hasard entre les deux)
@export var hit_pause := Vector2(0.1, 0.5)  ## Pause entre deux coups (secondes)
@export var rounds_before_wood := Vector2i(1, 3)  ## Séances de forge avant d'aller au bois
@export var look_pause := Vector2(0.8, 2.0)  ## Il regarde son travail avant de repartir
@export var walk_speed := Vector2(24.0, 30.0)  ## Pixels par seconde

var state := State.FORGE

var _sprite: AnimatedSprite2D
var _rng := RandomNumberGenerator.new()
var _hits_left := 0
var _rounds_left := 0
var _wait := 0.0
var _speed := 26.0
var _target: Marker2D
var _talking := false
var _facing_left := false


func _ready() -> void:
	super()
	_rng.randomize()
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = AsepriteSheet.sprite_frames(FOLDER, TAGS, LOOPING)
	_sprite.centered = false
	_sprite.frame_changed.connect(_on_frame)
	_sprite.animation_finished.connect(_on_animation_finished)
	add_child(_sprite)
	_face(false)
	_rounds_left = _rng.randi_range(rounds_before_wood.x, rounds_before_wood.y)
	if is_working_hour(DayCycle.hour):
		_enter(State.FORGE)
	else:
		_enter(State.AWAY)


## Heures de travail (peut passer minuit si work_hours.y < work_hours.x).
func is_working_hour(hour: float) -> bool:
	if work_hours.x <= work_hours.y:
		return hour >= work_hours.x and hour < work_hours.y
	return hour >= work_hours.x or hour < work_hours.y


func _process(delta: float) -> void:
	super(delta)
	var working := is_working_hour(DayCycle.hour)
	if not working and state != State.AWAY and not _talking:
		_enter(State.AWAY)
	elif working and state == State.AWAY:
		position = anvil_spot.position
		_enter(State.FORGE)
	if furnace:
		furnace.working = state != State.AWAY
	if sword and state not in [State.FORGE, State.AWAY]:
		sword.cool(delta)
	if _talking:
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_resume()
		return
	if _target:
		_walk(delta)


func interact(player: Node2D) -> void:
	_talking = true
	_wait = 0.0
	_face(player.global_position.x < global_position.x)
	_play("walk_wood" if state in [State.TO_HEARTH] else "idle")
	_sprite.pause()
	await super(player)
	_talking = false
	_sprite.play()
	_enter(state)


func _enter(next: State) -> void:
	state = next
	_target = null
	_wait = 0.0
	match state:
		State.FORGE:
			position = anvil_spot.position
			_face(false)
			if anvil:
				anvil.tag = "anvil"
			if sword:
				sword.heat = 1.0  # il l'a remise dans le feu en passant
			_hits_left = _rng.randi_range(hits.x, hits.y)
			_play("hammer", true)
		State.TO_WOOD:
			if anvil:
				anvil.tag = "anvil_hammer"
			_go(wood_spot, "walk")
		State.PICK:
			_face(true)
			_play("pick_wood", true)
		State.TO_HEARTH:
			_go(hearth_spot, "walk_wood")
		State.ADD_WOOD:
			_face(true)
			_play("add_wood", true)
		State.TO_ANVIL:
			_go(anvil_spot, "walk")
		State.AWAY:
			if anvil:
				anvil.tag = "anvil"
	_set_present(state != State.AWAY)


func _set_present(present: bool) -> void:
	visible = present
	if present and not is_in_group("interactable"):
		add_to_group("interactable")
	elif not present and is_in_group("interactable"):
		remove_from_group("interactable")
		set_highlighted(false)
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", not present)


func _go(target: Marker2D, animation: String) -> void:
	_target = target
	_speed = _rng.randf_range(walk_speed.x, walk_speed.y)
	_face(target.position.x < position.x)
	_play(animation)


func _walk(delta: float) -> void:
	position = position.move_toward(_target.position, _speed * delta)
	if position.distance_to(_target.position) < 0.5:
		position = _target.position
		_target = null
		_enter(NEXT[state])


## Fin d'une pause : on refrappe, ou on passe à l'étape suivante.
func _resume() -> void:
	if state == State.FORGE and _hits_left > 0:
		_play("hammer", true)
	elif state == State.FORGE:
		_rounds_left -= 1
		if _rounds_left > 0:
			_enter(State.FORGE)
		else:
			_rounds_left = _rng.randi_range(rounds_before_wood.x, rounds_before_wood.y)
			_enter(State.TO_WOOD)
	else:
		_enter(NEXT[state])


func _on_frame() -> void:
	if _talking:
		return
	if _sprite.animation == &"hammer" and _sprite.frame == HAMMER_IMPACT:
		if anvil:
			anvil.strike()
			hammer_hit.emit(anvil.to_global(anvil.anvil_top()))
	elif _sprite.animation == &"add_wood" and _sprite.frame == WOOD_RELEASE:
		if furnace:
			furnace.boost()
		wood_added.emit()


func _on_animation_finished() -> void:
	if _talking:
		return
	match state:
		State.FORGE:
			_hits_left -= 1
			_play("idle")
			_wait = _rng.randf_range(hit_pause.x, hit_pause.y) if _hits_left > 0 else _rng.randf_range(look_pause.x, look_pause.y)
		State.PICK, State.ADD_WOOD:
			_play("walk_wood" if state == State.PICK else "idle")
			_sprite.pause()
			_wait = _rng.randf_range(0.2, 0.6)


func _play(animation: String, restart := false) -> void:
	if restart or _sprite.animation != animation:
		_sprite.play(animation)
		_sprite.frame = 0
	else:
		_sprite.play(animation)


## Tourne le forgeron (le dessin regarde à droite) en gardant ses pieds sur l'origine.
func _face(left: bool) -> void:
	_facing_left = left
	_sprite.flip_h = left
	var size := Vector2(48, 48)
	_sprite.position = -Vector2(size.x - FEET.x if left else FEET.x, FEET.y)


func _draw() -> void:
	pass  # dessiné par son AnimatedSprite2D


## Reflet (voir Reflection) : l'image en cours.
func draw_body(canvas: CanvasItem) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var texture := _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	if texture == null:
		return
	var rect := Rect2(_sprite.position, texture.get_size())
	if _facing_left:  # taille négative : image retournée
		rect = Rect2(rect.position + Vector2(rect.size.x, 0), Vector2(-rect.size.x, rect.size.y))
	canvas.draw_texture_rect(texture, rect, false)
