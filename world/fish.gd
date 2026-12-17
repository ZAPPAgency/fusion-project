class_name Fish
extends Node2D
## Un poisson dans un point d'eau (FishPond) : une silhouette sombre sous la surface
## (assets/props/poisson, fx/shaders/fish_shadow.gdshader), tournée dans le sens de sa nage.
## Il nage tranquillement de point en point avec des pauses, file vers le large quand le héros
## passe en marchant tout près du bord (puis reste farouche un moment), et vient goûter
## l'appât quand une ligne tombe près de lui (voir FishingSession).
## Il apparaît et s'en va en fondu ; `gone` prévient le point d'eau qu'il faut le remplacer.

signal gone(fish: Fish)

enum State { SWIM, REST, FLEE, BAIT, HOOKED, LEAVING }

const FOLDER := "poisson"
const FLEE_DISTANCE := 48.0  ## Le héros qui marche plus près le fait fuir
const HERO_MOVING := 30.0  ## Vitesse du héros (px/s) au-delà de laquelle il effraie
const SHY_TIME := Vector2(4.0, 8.0)  ## Farouche (n'approche pas l'appât) pendant ce temps
const FLEE_FACTOR := 4.5  ## Vitesse de fuite = vitesse de nage × ce facteur
const REST_TIME := Vector2(0.8, 3.0)
const TURN_RATE := 5.0  ## Vitesse à laquelle il se tourne (radians par seconde)
const FADE_TIME := 1.2
const ESCAPE_FADE := 1.6  ## Un poisson qui s'enfuit disparaît en ce temps
const SHARED_SHADER := preload("res://fx/shaders/fish_shadow.gdshader")
## Paillettes dorées par rareté (0 = aucune).
const GLINT := [0.0, 0.15, 0.35, 1.0]

static var _material: ShaderMaterial

var data: FishData
var pond: FishPond
var state := State.REST
var shy := 0.0  ## Secondes avant qu'il redevienne curieux

var _sprite: Sprite2D
var _rng := RandomNumberGenerator.new()
var _target := Vector2.ZERO
var _timer := 0.0
var _speed := 0.0
var _heading := 0.0
var _time := 0.0
var _alpha := 0.0
var _fade_speed := 1.0 / FADE_TIME
var _frame_size := Vector2.ZERO


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHARED_SHADER
	return _material


func _ready() -> void:
	_rng.randomize()
	var tag := data.swim_tag()
	_frame_size = AsepriteSheet.frame_size(FOLDER, tag)
	_sprite = Sprite2D.new()
	_sprite.texture = AsepriteSheet.strip(FOLDER, tag)
	_sprite.region_enabled = true
	_sprite.material = shared_material()
	add_child(_sprite)
	_heading = _rng.randf() * TAU
	_time = _rng.randf() * 2.0
	_rest()
	_update_sprite()


## Il apparaît en fondu (`instant` : déjà là au chargement de la carte).
func appear(instant := false) -> void:
	_alpha = 1.0 if instant else 0.0
	_fade_speed = 1.0 / FADE_TIME


## Il s'en va en fondu (l'heure ou le temps ne lui conviennent plus).
func leave() -> void:
	if state in [State.HOOKED, State.LEAVING]:
		return
	state = State.LEAVING
	_fade_speed = 1.0 / FADE_TIME


## Vient sous le bouchon (coordonnées du point d'eau), la tête vers lui.
func approach(bait: Vector2) -> void:
	state = State.BAIT
	var head := _frame_size.x * 0.3
	var from := position - bait
	if from.length() < 1.0:
		from = Vector2.from_angle(_heading + PI)
	_target = bait + from.normalized() * head
	_speed = data.swim_speed * 1.2


func at_bait() -> bool:
	return state == State.BAIT and position.distance_to(_target) < 1.5


## Petit coup de tête vers l'appât (faux départ).
func twitch() -> void:
	position += Vector2.from_angle(_heading) * 2.0


## Pris à l'hameçon : il quitte l'eau (le point d'eau en fera venir un autre).
func hook() -> void:
	state = State.HOOKED
	_alpha = 0.0
	_update_sprite()
	gone.emit(self)
	queue_free()


## Raté : il file loin de `from` et disparaît.
func escape(from: Vector2) -> void:
	_flee(from)
	state = State.LEAVING
	_fade_speed = 1.0 / ESCAPE_FADE


## La ligne remonte sans prise : il reprend sa nage, un peu farouche.
func release() -> void:
	if state == State.BAIT:
		shy = _rng.randf_range(SHY_TIME.x, SHY_TIME.y)
		_rest()


func is_available() -> bool:
	return state in [State.SWIM, State.REST] and shy <= 0.0 and _alpha > 0.5


func _process(delta: float) -> void:
	_time += delta
	shy = maxf(shy - delta, 0.0)
	if state == State.LEAVING:
		_alpha -= delta * _fade_speed
		if _alpha <= 0.0:
			gone.emit(self)
			queue_free()
			return
	else:
		_alpha = minf(_alpha + delta * _fade_speed, 1.0)
	if state in [State.SWIM, State.REST]:
		_watch_hero()
	match state:
		State.REST:
			_timer -= delta
			if _timer <= 0.0:
				_swim_somewhere()
		State.SWIM, State.FLEE, State.BAIT, State.LEAVING:
			_move(delta)
	_update_sprite()


func _move(delta: float) -> void:
	var to_target := _target - position
	if to_target.length() < 1.0:
		if state in [State.SWIM, State.FLEE]:
			_rest()
		return
	var wanted := to_target.angle()
	_heading = rotate_toward(_heading, wanted, TURN_RATE * delta * (3.0 if state == State.FLEE else 1.0))
	var step := minf(_speed * delta, to_target.length())
	# Il avance dans le sens de sa tête, et file droit sur la cible une fois tourné vers elle.
	var forward := Vector2.from_angle(_heading)
	var next := position + forward.lerp(to_target.normalized(), 0.5).normalized() * step
	if pond == null or pond.can_swim(next):
		position = next
	elif state != State.BAIT:
		_rest()


func _watch_hero() -> void:
	var hero := get_tree().get_first_node_in_group("player") as Node2D
	if hero == null or pond == null:
		return
	var hero_position := pond.to_local(hero.global_position)
	var moving: bool = hero is CharacterBody2D and (hero as CharacterBody2D).velocity.length() > HERO_MOVING
	if moving and hero_position.distance_to(position) < FLEE_DISTANCE:
		_flee(hero_position)


func _flee(from: Vector2) -> void:
	state = State.FLEE
	shy = _rng.randf_range(SHY_TIME.x, SHY_TIME.y)
	_speed = data.swim_speed * FLEE_FACTOR
	_target = pond.far_point(position, from, _rng) if pond else position + (position - from).normalized() * 40.0


func _swim_somewhere() -> void:
	if pond == null:
		_rest()
		return
	var target := pond.swim_target(position, _rng)
	if target == position:
		_rest()
		return
	state = State.SWIM
	_target = target
	_speed = data.swim_speed * _rng.randf_range(0.7, 1.2)


func _rest() -> void:
	state = State.REST
	_timer = _rng.randf_range(REST_TIME.x, REST_TIME.y)
	_speed = 0.0


## Image de la silhouette (la queue bat plus vite quand il nage vite), sens et fondu.
func _update_sprite() -> void:
	if _sprite == null:
		return
	var pace := 0.35 + _speed / maxf(data.swim_speed, 1.0)
	var frame := AsepriteSheet.frame_at(FOLDER, data.swim_tag(), _time * pace)
	_sprite.region_rect = Rect2(Vector2(frame * _frame_size.x, 0), _frame_size)
	_sprite.rotation = _heading
	_sprite.modulate = Color(1.0 - GLINT[data.rarity], 1.0, 1.0, _alpha)
