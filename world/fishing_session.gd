class_name FishingSession
extends Node2D
## Une partie de pêche, du lancer à la prise (créée par FishingSpot) :
##   1. le héros, tourné vers l'eau, lance : le bouchon décrit un arc et tombe dans l'eau ;
##   2. la silhouette disponible la plus proche du bouchon vient goûter l'appât (s'il n'y en a
##      aucune assez près, rien ne mord et la ligne remonte) ;
##   3. quelques faux départs (le bouchon tremble ; plus nombreux pour un poisson rare), puis la
##      vraie touche : le bouchon plonge ;
##   4. appuyer sur Espace (ou clic) juste après : TimingJudge juge l'appui comme un coup en
##      combat (PARFAIT / BON). Trop tôt (pendant un faux départ) ou trop tard : il s'échappe.
## Échap ou un déplacement remonte la ligne. La fenêtre pour ferrer est `bite_window_ms` du
## poisson (plus courte s'il est rare), corrigée de la calibration du joueur.
## L'horloge est la somme des `delta` ; `fake_now_ms` la remplace dans les tests.
## Canne (assets/props/canne) dans la main du héros, ligne dessinée en code, bouchon dans l'eau.

signal finished(result: StringName)  ## &"caught", &"escaped", &"nothing" ou &"cancelled"

enum Phase { CAST, WAIT, NIBBLE, BITE, REEL, DONE }

const FOLDER := "canne"
const ROD_TAGS: Array[String] = ["rod_hold", "rod_cast", "rod_wait", "rod_strike"]
const BOBBER_TAGS: Array[String] = ["bobber_float", "bobber_nibble", "bobber_plunge"]
const CAST_DISTANCE := Vector2(40.0, 56.0)  ## Le bouchon tombe à cette distance du bord (px)
const MIN_CAST := 16.0
const ATTRACT_RADIUS := 80.0  ## Un poisson plus loin du bouchon ne le voit pas
const NOTHING_TIME := 6.0  ## Sans poisson, la ligne remonte au bout de ce temps (secondes)
const FLIGHT_TIME := 0.45  ## Vol du bouchon
const FLIGHT_HEIGHT := 26.0
const FIRST_BITE := Vector2(0.8, 2.0)  ## Attente entre l'arrivée du poisson et la 1re touche
const NIBBLE_GAP := Vector2(0.6, 1.4)  ## Entre deux touches
const PERFECT_SHARE := 0.4  ## Part de la fenêtre où le ferrage est PARFAIT
const INPUT_GRACE := 0.25  ## L'appui qui a lancé la ligne ne ferre pas
const HAND := Vector2(0.28, -0.42)  ## Main du héros, en part de la taille de son corps (x vers l'avant)
const LINE_COLOR := Color(0.92, 0.92, 0.86, 0.8)
const LINE_SAG := 7.0  ## Mou de la ligne (pixels) quand elle n'est pas tendue
const FLYING_Z := 5  ## Le bouchon en vol passe devant le décor

var fake_now_ms := -1.0
var player: Node2D
var shore: Dictionary  ## Point de rive du héros : {"position": Vector2, "water": Vector2}
var ponds: Array[FishPond] = []
var show_popup := true  ## Fenêtre de prise (coupée dans les tests)
var fish: Fish
var phase := Phase.CAST
var result: StringName = &""

var _elapsed_ms := 0.0
var _rng := RandomNumberGenerator.new()
var _judge: TimingJudge
var _rod_holder: Node2D
var _rod: AnimatedSprite2D
var _bobber: AnimatedSprite2D
var _line: Node2D
var _pond: FishPond
var _cast_from := Vector2.ZERO
var _bobber_at := Vector2.ZERO
var _cast_ms := 0.0
var _deadline_ms := 0.0
var _next_ms := 0.0
var _nibbles_left := 0
var _bite_ms := 0.0


func _ready() -> void:
	_rng.randomize()
	_build_rod()
	_build_bobber()
	_line = Node2D.new()
	_line.z_index = -1
	_line.draw.connect(_draw_line)
	add_child(_line)
	var target: Variant = _cast_target()
	if target == null:
		_end(&"nothing")
		return
	_bobber_at = target
	_cast_from = _rod_tip()
	_cast_ms = _now_ms()
	_rod.play(&"rod_cast")
	_bobber.global_position = _cast_from
	_bobber.z_index = FLYING_Z
	_bobber.play(&"bobber_float")


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	step()
	_line.queue_redraw()


## Avance la partie d'après l'horloge (appelé à chaque image ; les tests l'appellent directement).
func step() -> void:
	var now := _now_ms()
	match phase:
		Phase.CAST:
			var k := clampf((now - _cast_ms) / (FLIGHT_TIME * 1000.0), 0.0, 1.0)
			_bobber.global_position = _cast_from.lerp(_bobber_at, k) + Vector2(0, -sin(k * PI) * FLIGHT_HEIGHT)
			if k >= 1.0:
				_land()
		Phase.WAIT:
			if fish == null or not is_instance_valid(fish) or fish.state != Fish.State.BAIT:
				if fish != null:  # il a eu peur en route : on attend encore un peu
					fish = null
					_deadline_ms = maxf(_deadline_ms, now + 2000.0)
				if now >= _deadline_ms:
					_reel_in(&"nothing")
			elif fish.at_bait():
				phase = Phase.NIBBLE
				_nibbles_left = _rng.randi_range(fish.data.nibbles.x, fish.data.nibbles.y)
				_next_ms = now + _rng.randf_range(FIRST_BITE.x, FIRST_BITE.y) * 1000.0
		Phase.NIBBLE:
			if now >= _next_ms:
				if _nibbles_left > 0:
					_nibble()
					_nibbles_left -= 1
					_next_ms = now + _rng.randf_range(NIBBLE_GAP.x, NIBBLE_GAP.y) * 1000.0
				else:
					_bite()
		Phase.BITE:
			if now > _bite_ms + _judge.late_limit_ms(true):
				_fail()


## Le joueur ferre (Espace ou clic).
func press() -> void:
	if _now_ms() - _cast_ms < INPUT_GRACE * 1000.0:
		return
	match phase:
		Phase.WAIT:
			if fish != null and is_instance_valid(fish):
				_fail()  # il tire avant la moindre touche : le poisson prend peur
			else:
				_reel_in(&"cancelled")
		Phase.NIBBLE:
			_fail()  # trop tôt : c'était un faux départ
		Phase.BITE:
			var judged := _judge.judge_attack(_now_ms() - _bite_ms)
			if TimingJudge.is_success(judged):
				_catch(judged)
			else:
				_fail()


## Échap ou déplacement : on remonte la ligne.
func cancel() -> void:
	if phase in [Phase.CAST, Phase.WAIT, Phase.NIBBLE, Phase.BITE]:
		_reel_in(&"cancelled")


func _unhandled_input(event: InputEvent) -> void:
	if phase in [Phase.REEL, Phase.DONE]:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or event.is_action_pressed("confirm"):
		get_viewport().set_input_as_handled()
		press()
	elif event.is_action_pressed("cancel") or event.is_action_pressed("move_left") or event.is_action_pressed("move_right") \
			or event.is_action_pressed("move_up") or event.is_action_pressed("move_down"):
		get_viewport().set_input_as_handled()
		cancel()


# --- Étapes ---------------------------------------------------------------------------

func _land() -> void:
	phase = Phase.WAIT
	_bobber.global_position = _bobber_at
	_bobber.z_index = -1
	_rod.play(&"rod_wait")
	AudioManager.play_splash(-16.0)
	FxLibrary.burst(self, to_local(_bobber_at), &"splash", Vector2.UP, 0.5)
	_deadline_ms = _now_ms() + NOTHING_TIME * 1000.0
	_pond = _pond_at(_bobber_at)
	if _pond:
		fish = _pond.nearest_fish(_pond.to_local(_bobber_at), ATTRACT_RADIUS)
		if fish:
			fish.approach(_pond.to_local(_bobber_at))
			var window := fish.data.bite_window_ms / TimingJudge.LATE_RATIO
			_judge = TimingJudge.new({"perfect": window * PERFECT_SHARE, "good": window}, Settings.latency_offset_ms)


func _nibble() -> void:
	_bobber.play(&"bobber_nibble")
	fish.twitch()
	AudioManager.play_nibble()


func _bite() -> void:
	phase = Phase.BITE
	_bite_ms = _now_ms()
	_bobber.play(&"bobber_plunge")
	AudioManager.play_splash()
	AudioManager.play_cue()
	FxLibrary.burst(self, to_local(_bobber_at), &"splash", Vector2.UP, 0.8)


func _catch(judged: TimingJudge.Result) -> void:
	phase = Phase.REEL
	result = &"caught"
	var data := fish.data
	var first := GameState.catch_fish(data)
	fish.hook()
	fish = null
	_rod.play(&"rod_strike")
	_bobber.hide()
	AudioManager.play_perfect()
	FxLibrary.burst(self, to_local(_bobber_at), &"splash", Vector2.UP, 1.2)
	await _fly_fish_out(data)
	if show_popup and is_inside_tree():
		var popup := CatchPopup.new()
		popup.fish = data
		popup.first = first
		popup.perfect = judged == TimingJudge.Result.PERFECT
		get_tree().current_scene.add_child(popup)
		await popup.closed
	_end(&"caught")


func _fail() -> void:
	phase = Phase.REEL
	result = &"escaped"
	if fish and is_instance_valid(fish) and _pond:
		fish.escape(_pond.to_local(player.global_position))
	fish = null
	_rod.play(&"rod_strike")
	_bobber.hide()
	Settings.show_toast(tr("FISH_ESCAPED"))
	if is_inside_tree():
		await get_tree().create_timer(0.4).timeout
	_end(&"escaped")


func _reel_in(why: StringName) -> void:
	phase = Phase.REEL
	result = why
	if fish and is_instance_valid(fish):
		fish.release()
	fish = null
	if why == &"nothing":
		Settings.show_toast(tr("FISH_NOTHING"))
	_end(why)


func _end(why: StringName) -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	result = why
	if _rod_holder and is_instance_valid(_rod_holder):
		_rod_holder.queue_free()
	finished.emit(why)
	queue_free()


## Le poisson pris sort de l'eau et vole jusqu'au héros (silhouette aux couleurs de sa rareté).
func _fly_fish_out(data: FishData) -> void:
	if not is_inside_tree():
		return
	var tag := data.swim_tag()
	var size := AsepriteSheet.frame_size(Fish.FOLDER, tag)
	var sprite := Sprite2D.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = AsepriteSheet.strip(Fish.FOLDER, tag)
	atlas.region = Rect2(Vector2.ZERO, size)
	sprite.texture = atlas
	sprite.modulate = data.rarity_color().lightened(0.2)
	sprite.z_index = FLYING_Z
	add_child(sprite)
	var to := player.global_position + Vector2(0, -36)
	var tween := create_tween()
	tween.tween_method(func(k: float) -> void:
		sprite.global_position = _bobber_at.lerp(to, k) + Vector2(0, -sin(k * PI) * 30.0)
		sprite.rotation = -PI * 0.5 + k * TAU, 0.0, 1.0, 0.5)
	await tween.finished
	sprite.queue_free()


# --- Outils ---------------------------------------------------------------------------

## Où tombe le bouchon : dans l'eau, vers le large depuis le point de rive. Null si impossible.
func _cast_target() -> Variant:
	var water: Vector2 = shore.water
	var distance := _rng.randf_range(CAST_DISTANCE.x, CAST_DISTANCE.y)
	while distance >= MIN_CAST:
		var point: Vector2 = shore.position + water * distance + water.orthogonal() * _rng.randf_range(-6.0, 6.0)
		if _pond_at(point):
			return point
		distance -= 4.0
	return null


## Point d'eau qui contient ce point (global), ou null.
func _pond_at(point: Vector2) -> FishPond:
	for pond in ponds:
		if is_instance_valid(pond) and pond.can_swim(pond.to_local(point)):
			return pond
	return null


func _build_rod() -> void:
	var water: Vector2 = shore.water
	if player.has_method("face") and absf(water.x) > 0.3:
		player.face(water.x)
	var facing: float = player.facing() if player.has_method("facing") else 1.0
	var body: Vector2 = player.hero_body_size() if player.has_method("hero_body_size") else Vector2(20, 40)
	_rod_holder = Node2D.new()
	_rod_holder.z_index = 1
	_rod_holder.position = Vector2(HAND.x * body.x * facing, HAND.y * body.y)
	_rod_holder.scale = Vector2(facing, 1.0)
	player.add_child(_rod_holder)
	_rod = AnimatedSprite2D.new()
	_rod.sprite_frames = AsepriteSheet.sprite_frames(FOLDER, ROD_TAGS, ["rod_wait"])
	_rod.centered = false
	_rod.offset = -_marker("rod_hold", "foot")
	_rod_holder.add_child(_rod)
	_rod.play(&"rod_hold")


func _build_bobber() -> void:
	_bobber = AnimatedSprite2D.new()
	_bobber.sprite_frames = AsepriteSheet.sprite_frames(FOLDER, BOBBER_TAGS, ["bobber_float"])
	_bobber.centered = false
	_bobber.offset = -_marker("bobber_float", "foot")
	_bobber.animation_finished.connect(func() -> void:
		if _bobber.animation == &"bobber_nibble":
			_bobber.play(&"bobber_float"))
	add_child(_bobber)


## Bout de la canne (d'où part la ligne), en coordonnées globales.
func _rod_tip() -> Vector2:
	var tag := "rod_strike" if _rod.animation == &"rod_strike" else ("rod_hold" if _rod.animation == &"rod_hold" else "rod_wait")
	return _rod_holder.to_global(_marker(tag, "door") - _marker(tag, "foot"))


func _marker(tag: String, key: String) -> Vector2:
	var rects: Array = AsepriteSheet.markers(FOLDER, tag).get(key, [Rect2()])
	return (rects[0] as Rect2).position


## Ligne du bout de la canne au bouchon : un peu de mou, tendue quand le poisson mord.
func _draw_line() -> void:
	if phase in [Phase.REEL, Phase.DONE] or _rod_holder == null or not is_instance_valid(_rod_holder):
		return
	var from := _line.to_local(_rod_tip())
	var to := _line.to_local(_bobber.global_position)
	var sag := 0.0 if phase in [Phase.CAST, Phase.BITE] else LINE_SAG
	var points := PackedVector2Array()
	for i in 9:
		var k := i / 8.0
		points.append((from.lerp(to, k) + Vector2(0, sin(k * PI) * sag)).round())
	_line.draw_polyline(points, LINE_COLOR, 1.0)


func _now_ms() -> float:
	if fake_now_ms >= 0.0:
		return fake_now_ms
	return _elapsed_ms
