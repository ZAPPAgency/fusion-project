class_name FallingLeaf
extends Node2D
## Une feuille détachée par le vent (voir LeafFall, qui les fait tomber). Elle descend en
## tournoyant et se balance de part et d'autre de sa route, poussée par le vent, avec son ombre
## au sol qui fonce à mesure qu'elle approche. Puis :
## - au sol, elle reste un moment à plat, puis s'efface ;
## - sur l'eau, un petit rond s'élargit au contact, puis elle suit le courant (RiverFlow) : elle
##   longe les rives, passe sous les ponts (cachée dessous) et quitte la carte à l'embouchure.
##   Sur l'eau dormante, elle dérive à peine, puis s'efface.
## La position du nœud est toujours le point du sol sous la feuille ; la feuille est dessinée
## `altitude` pixels plus haut. Sprites : assets/props/feuille/feuille.aseprite (tags
## <sorte>_fall et <sorte>_rest, sorte = oak, beech ou green).

enum State { FALLING, ON_GROUND, ON_WATER }

const FOLDER := "feuille"
const KINDS: Array[String] = ["oak", "beech", "green"]
const SIZE := Vector2(8, 8)  ## Taille d'une image

# Chute
const AIR_Z := 45  ## En l'air : au-dessus des personnages, comme les feuilles portées par le vent
const FALL_SPEED := 18.0  ## Descente (pixels par seconde)
const SWAY := 7.0  ## Balancement de part et d'autre de la route (pixels), qui s'amortit en bas
const SWAY_SPEED := 2.4  ## Vitesse du balancement (radians par seconde)
const SHADOW := Color(0.04, 0.05, 0.1, 0.32)  ## Ombre au sol quand la feuille est tout près

# Au sol
const GROUND_Z := GroundDressing.EDGES_Z  ## Sur le sol et ses bords, sous les personnages
const GROUND_LIFETIME := Vector2(25.0, 45.0)  ## Secondes avant de s'effacer (min, max)
const FADE := 3.0  ## Durée du fondu (secondes)

# Sur l'eau
const WATER_Z := -2  ## Au-dessus de l'eau et des poissons, sous les bords du sol (comme les reflets)
const CURRENT_SPEED := 16.0  ## Vitesse au milieu de la rivière (pixels par seconde)
const DRIFT := 1.5  ## Dérive due au vent sur l'eau dormante (pixels par seconde)
const WOBBLE := 2.0  ## Écart de flottement de part et d'autre du courant (pixels par seconde)
const WATER_LIFETIME := 90.0  ## Secondes sur l'eau avant de s'effacer (si elle n'a pas quitté la carte)
const RIPPLE_TIME := 0.8  ## Durée du rond dans l'eau au contact
const RIPPLE_RADIUS := 7.0

static var _strips := {}  ## Bandes chargées, gardées en mémoire (sinon libérées pendant _draw)

var kind := "oak"
var altitude := 60.0  ## Hauteur de départ au-dessus du sol (pixels)
var landing := Vector2.ZERO  ## Où elle se pose (repère du parent)
var wind := Vector2.ZERO  ## Vent pendant la chute (pixels par seconde)
var flow: RiverFlow  ## Courant de la carte (null : pas d'eau)
var bounds := Rect2()  ## La carte : sur l'eau, elle disparaît en en sortant

var state := State.FALLING
var height := 0.0  ## Hauteur actuelle

var _start := Vector2.ZERO
var _duration := 1.0
var _time := 0.0
var _life := 0.0
var _ripple := -1.0
var _phase := 0.0
var _flip := false
var _shadow: Node2D
var _rng := RandomNumberGenerator.new()


## Feuille de sorte `leaf_kind` qui part de `altitude` pixels et se pose en `land_at` avec ce
## vent (elle part d'autant en amont du vent).
static func create(leaf_kind: String, land_at: Vector2, start_altitude: float, wind_velocity: Vector2) -> FallingLeaf:
	var leaf := FallingLeaf.new()
	leaf.kind = leaf_kind
	leaf.landing = land_at
	leaf.altitude = start_altitude
	leaf.wind = wind_velocity
	return leaf


static func fall_duration(start_altitude: float) -> float:
	return maxf(0.1, start_altitude / FALL_SPEED)


static func _strip(tag: String) -> Texture2D:
	if not _strips.has(tag):
		_strips[tag] = AsepriteSheet.strip(FOLDER, tag)
	return _strips[tag]


func _ready() -> void:
	_rng.randomize()
	_phase = _rng.randf() * TAU
	_flip = _rng.randf() < 0.5
	_duration = fall_duration(altitude)
	_start = landing - wind * _duration
	position = _start
	height = altitude
	z_index = AIR_Z
	_shadow = Node2D.new()
	_shadow.z_as_relative = false
	_shadow.z_index = GROUND_Z
	_shadow.draw.connect(_draw_shadow.bind(_shadow))
	add_child(_shadow)


func _process(delta: float) -> void:
	_time += delta
	match state:
		State.FALLING:
			_fall()
		State.ON_GROUND:
			_life -= delta
			_fade_or_free()
		State.ON_WATER:
			_float(delta)


## Descend le long de la route, en se balançant de moins en moins.
func _fall() -> void:
	var t := minf(_time / _duration, 1.0)
	height = altitude * (1.0 - t)
	var sway := sin(_phase + _time * SWAY_SPEED) * SWAY * (height / altitude)
	position = _start.lerp(landing, t) + Vector2(sway, 0.0)
	queue_redraw()
	_shadow.queue_redraw()
	if t >= 1.0:
		_land()


func _land() -> void:
	position = landing
	height = 0.0
	_time = 0.0
	_shadow.queue_free()
	_shadow = null
	if flow and flow.can_float(landing):
		state = State.ON_WATER
		z_index = WATER_Z
		_life = WATER_LIFETIME
		_ripple = 0.0
	else:
		state = State.ON_GROUND
		z_index = GROUND_Z
		_life = _rng.randf_range(GROUND_LIFETIME.x, GROUND_LIFETIME.y)
	queue_redraw()


## Suit le courant ; contre la rive, garde ce qui la fait avancer le long de l'eau.
func _float(delta: float) -> void:
	var current := flow.velocity_at(position) * CURRENT_SPEED
	var side := current.orthogonal().normalized() if current != Vector2.ZERO else Vector2.UP
	var velocity := current + wind.normalized() * DRIFT + side * sin(_phase + _time * 0.9) * WOBBLE
	var step := velocity * delta
	for attempt: Vector2 in [step, Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if attempt != Vector2.ZERO and flow.can_float(position + attempt):
			position += attempt
			break
	visible = not flow.is_under_bridge(position)
	if bounds.has_area() and not bounds.has_point(position):
		queue_free()  # partie avec le courant
		return
	if _ripple >= 0.0:
		_ripple += delta
		if _ripple > RIPPLE_TIME:
			_ripple = -1.0
	queue_redraw()  # la feuille reste calée sur les pixels du jeu
	_life -= delta
	_fade_or_free()


func _fade_or_free() -> void:
	if _life > 0.0:
		return
	modulate.a = clampf(1.0 + _life / FADE, 0.0, 1.0)
	if _life <= -FADE:
		queue_free()


func _draw() -> void:
	if _ripple >= 0.0:
		var k := _ripple / RIPPLE_TIME
		draw_arc(Vector2.ZERO, 2.0 + RIPPLE_RADIUS * k, 0.0, TAU, 16, Color(0.85, 0.92, 1.0, 0.45 * (1.0 - k)), 1.0)
	var tag := kind + ("_fall" if state == State.FALLING else "_rest")
	var texture := _strip(tag)
	if texture == null:
		return
	var frame := AsepriteSheet.frame_at(FOLDER, tag, _time + _phase) if state == State.FALLING else 0
	# Au pixel près : la feuille tombe sur la grille des pixels du jeu, même entre deux.
	var at := (position + Vector2(0.0, -height)).round() - position
	draw_set_transform(at, 0.0, Vector2(-1.0 if _flip else 1.0, 1.0))
	draw_texture_rect_region(texture, Rect2(-SIZE / 2, SIZE), Rect2(Vector2(frame * SIZE.x, 0.0), SIZE))
	draw_set_transform(Vector2.ZERO)


## Ombre au sol, sous la feuille en l'air : plus nette et plus sombre à mesure qu'elle descend.
func _draw_shadow(canvas: Node2D) -> void:
	var near := 1.0 - height / altitude
	var at := position.round() - position
	var color := Color(SHADOW, SHADOW.a * near * near)
	canvas.draw_rect(Rect2(at + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), color)
	if near > 0.6:
		canvas.draw_rect(Rect2(at + Vector2(-2.0, 0.0), Vector2(1.0, 1.0)), Color(color, color.a * 0.5))
