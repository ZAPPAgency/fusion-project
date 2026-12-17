class_name Bird
extends Node2D
## Petit oiseau d'un groupe posé au bord de l'eau (voir BirdFlock) : moineau ou mésange.
## Au sol, il picore, boit (tourné vers l'eau), sautille et regarde autour de lui. Quand le
## groupe s'affole, il décolle, monte et file à l'opposé du danger. Un groupe qui arrive se
## pose en planant (décollage joué à l'envers).
##
## La position du nœud est le point au sol (avec une petite ombre) ; `altitude` ne monte que
## le dessin. Le reflet (fx/reflection.gd) recopie la position du dessin : un oiseau en vol au-dessus
## de l'eau s'y reflète, plus bas. En vol, le dessin passe au-dessus des toits et des arbres.
## Sprites : assets/props/oiseau/oiseau.aseprite (tags <espèce>_idle, _peck, _hop, _takeoff, _fly).
## Tout se fait en coordonnées du groupe (le nœud parent, qui ne bouge pas).

enum Species { SPARROW, TIT }
enum State { GROUND, FLYING, LANDING }

const FOLDER := "oiseau"
const SPECIES_PREFIX := {Species.SPARROW: "sparrow", Species.TIT: "tit"}
const ANIMATIONS: Array[String] = ["idle", "peck", "hop", "takeoff", "fly"]
const LOOPING: Array[String] = ["idle", "peck", "fly"]

const FLY_SPEED := Vector2(125.0, 170.0)  ## Vitesse de fuite, pixels par seconde (min, max)
const FLEE_SPREAD := 0.5  ## Écart d'angle de chaque oiseau autour de la direction de fuite (radians)
const CRUISE_ALTITUDE := Vector2(60.0, 90.0)  ## Altitude atteinte en fuyant (min, max)
const CLIMB_TIME := 1.4  ## Secondes pour l'atteindre
const BOB := 1.5  ## Vol ondulé des passereaux : amplitude (pixels)
const FLY_Z := 35  ## Dessin en vol : au-dessus des toits et de la brume, sous les ombres de nuages
const LAND_ALTITUDE := 80.0  ## Altitude de départ d'un oiseau qui arrive
const LAND_SPEED := 135.0  ## Vitesse moyenne d'arrivée
const FLARE_AT := 0.86  ## Part du trajet d'arrivée où il ouvre les ailes pour se poser
const HOP_DISTANCE := Vector2(4.0, 10.0)  ## Longueur d'un sautillement
const SHADOW_FADE := 40.0  ## Altitude où l'ombre a disparu
const SHADOW_COLOR := Color(0.04, 0.04, 0.09, 0.3)

static var _frames := {}

var species := Species.SPARROW
var state := State.GROUND
var altitude := 0.0:
	set(value):
		altitude = value
		if _sprite:
			_sprite.position.y = -roundf(value)
			_sprite.z_index = FLY_Z if value > 6.0 else 0
		queue_redraw()
## Direction de l'eau (pour boire face à elle) ; nulle si inconnue.
var water_dir := Vector2.ZERO
## Dit si l'oiseau peut se poser en un point (coordonnées du groupe) : rive, pas dans l'eau.
var can_stand := func(_point: Vector2) -> bool: return true

var _sprite: AnimatedSprite2D
var _rng := RandomNumberGenerator.new()
var _timer := 0.0
var _delay := 0.0
var _hop_from := Vector2.ZERO
var _hop_to := Vector2.ZERO
var _hop_t := -1.0
var _hop_time := 0.24
var _heading := Vector2.RIGHT
var _speed := 0.0
var _cruise := 0.0
var _start_altitude := 0.0
var _air_time := 0.0
var _launched := false
var _land_from := Vector2.ZERO
var _land_to := Vector2.ZERO
var _land_t := 0.0
var _land_time := 1.0
var _flared := false


## Animations d'une espèce (mises en commun entre tous les oiseaux de cette espèce).
static func sprite_frames(kind: Species) -> SpriteFrames:
	if not _frames.has(kind):
		var prefix: String = SPECIES_PREFIX[kind]
		var tags: Array[String] = []
		var looping: Array[String] = []
		for animation in ANIMATIONS:
			tags.append("%s_%s" % [prefix, animation])
			if animation in LOOPING:
				looping.append("%s_%s" % [prefix, animation])
		_frames[kind] = AsepriteSheet.sprite_frames(FOLDER, tags, looping)
	return _frames[kind]


func _ready() -> void:
	_rng.randomize()
	var prefix: String = SPECIES_PREFIX[species]
	var foot: Rect2 = AsepriteSheet.markers(FOLDER, prefix + "_idle").get("foot", [Rect2()])[0]
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = sprite_frames(species)
	_sprite.centered = false
	_sprite.offset = -foot.position
	_sprite.animation_finished.connect(_on_animation_finished)
	add_child(_sprite)
	_hop_time = AsepriteSheet.length(FOLDER, prefix + "_hop")
	altitude = altitude  # place le dessin
	_sprite.flip_h = _rng.randf() < 0.5
	match state:
		State.GROUND:
			_rest(_rng.randf_range(0.2, 2.0))
			_sprite.frame = _rng.randi_range(0, 1)  # pas tous en même temps
		State.LANDING:
			_play(&"fly")
			_sprite.flip_h = _land_to.x < _land_from.x
			visible = _land_t >= 0.0


## Le groupe s'affole : décolle après `delay` secondes et file à l'opposé de `threat`.
func take_off(threat: Vector2, delay: float) -> void:
	if state == State.FLYING:
		return
	state = State.FLYING
	_delay = delay
	_launched = false
	_air_time = 0.0
	var away := position - threat
	if away.length() < 1.0:
		away = Vector2.from_angle(_rng.randf() * TAU)
	_heading = away.normalized().rotated(_rng.randf_range(-FLEE_SPREAD, FLEE_SPREAD))
	_speed = _rng.randf_range(FLY_SPEED.x, FLY_SPEED.y)
	_cruise = _rng.randf_range(CRUISE_ALTITUDE.x, CRUISE_ALTITUDE.y)
	_start_altitude = altitude  # surpris en train de se poser : il remonte d'où il est
	if not visible:  # il n'était pas encore arrivé : il repart d'où il est
		visible = true
		_delay = 0.0
	_hop_t = -1.0


## Arrive en vol depuis `from` (coordonnées du groupe) et se pose à sa place, après `delay`.
func fly_in(from: Vector2, delay: float) -> void:
	state = State.LANDING
	_land_to = position
	_land_from = from
	position = from
	altitude = LAND_ALTITUDE
	_land_time = maxf(from.distance_to(_land_to) / LAND_SPEED, 0.5)
	_land_t = -delay
	_flared = false
	visible = delay <= 0.0
	if _sprite:
		_play(&"fly")
		_sprite.flip_h = _land_to.x < _land_from.x


func is_flying() -> bool:
	return state == State.FLYING


func _process(delta: float) -> void:
	match state:
		State.GROUND:
			_process_ground(delta)
		State.FLYING:
			_process_flight(delta)
		State.LANDING:
			_process_landing(delta)


func _process_ground(delta: float) -> void:
	if _hop_t >= 0.0:
		_hop_t += delta
		var k := clampf(_hop_t / _hop_time, 0.0, 1.0)
		position = _hop_from.lerp(_hop_to, k).round()
		if k >= 1.0:
			_hop_t = -1.0
			_rest(_rng.randf_range(0.3, 1.2))
		return
	_timer -= delta
	if _timer <= 0.0:
		_next_action()


func _process_flight(delta: float) -> void:
	if _delay > 0.0:
		_delay -= delta
		return
	if not _launched:
		_launched = true
		_sprite.flip_h = _heading.x < 0.0
		_play(&"takeoff" if _start_altitude < 6.0 else &"fly")
	_air_time += delta
	var speed := _speed
	if _start_altitude < 6.0:
		speed *= clampf(0.35 + _air_time * 1.2, 0.0, 1.0)  # il prend son élan
	position += _heading * speed * delta
	var climb := clampf(_air_time / CLIMB_TIME, 0.0, 1.0)
	altitude = lerpf(_start_altitude, _cruise, 1.0 - pow(1.0 - climb, 2.0)) + sin(_air_time * 9.0) * BOB * climb


func _process_landing(delta: float) -> void:
	_land_t += delta
	if _land_t < 0.0:
		return
	visible = true
	var k := clampf(_land_t / _land_time, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - k, 2.0)  # ralentit en approchant
	position = _land_from.lerp(_land_to, eased)
	altitude = LAND_ALTITUDE * pow(1.0 - k, 1.4)
	if k >= FLARE_AT and not _flared:
		_flared = true
		_sprite.play_backwards(_tag(&"takeoff"))
	if k >= 1.0:
		state = State.GROUND
		position = _land_to
		altitude = 0.0
		_rest(_rng.randf_range(0.4, 1.5))


## Au sol : picorer ou boire, regarder autour, sautiller, se retourner.
func _next_action() -> void:
	var roll := _rng.randf()
	if roll < 0.4:
		if water_dir != Vector2.ZERO and absf(water_dir.x) > 0.3 and _rng.randf() < 0.6:
			_sprite.flip_h = water_dir.x < 0.0  # boit face à l'eau
		_play(&"peck")
		_timer = _rng.randf_range(0.5, 2.0)
	elif roll < 0.7:
		_rest(_rng.randf_range(0.8, 2.5))
	elif roll < 0.95 and _start_hop():
		pass
	else:
		_sprite.flip_h = not _sprite.flip_h
		_rest(_rng.randf_range(0.5, 1.5))


func _start_hop() -> bool:
	for attempt in 4:
		var step := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(HOP_DISTANCE.x, HOP_DISTANCE.y) * Vector2(1.0, 0.6)
		var target := (position + step).round()
		if can_stand.call(target):
			_hop_from = position
			_hop_to = target
			_hop_t = 0.0
			if absf(step.x) > 1.0:
				_sprite.flip_h = step.x < 0.0
			_play(&"hop")
			return true
	return false


func _rest(duration: float) -> void:
	_timer = duration
	_play(&"idle")


func _play(animation: StringName) -> void:
	_sprite.play(_tag(animation))


func _tag(animation: StringName) -> StringName:
	return StringName("%s_%s" % [SPECIES_PREFIX[species], animation])


func _on_animation_finished() -> void:
	if state == State.FLYING and _sprite.animation == _tag(&"takeoff"):
		_play(&"fly")


## Ombre au sol, qui pâlit quand il monte.
func _draw() -> void:
	var fade := 1.0 - clampf(altitude / SHADOW_FADE, 0.0, 1.0)
	if fade <= 0.0:
		return
	var color := SHADOW_COLOR
	color.a *= fade
	draw_rect(Rect2(-3, 0, 7, 1), color)
	draw_rect(Rect2(-2, 1, 5, 1), color)
