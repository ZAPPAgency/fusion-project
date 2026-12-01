@tool
class_name House
extends StaticBody2D
## Maison habitée (scène world/props/house.tscn, dessin assets/props/maison/maison.aseprite) :
## colombages, toit, cheminée qui fume ; le soir, ses habitants allument une bougie : les
## fenêtres s'éclairent et dessinent au sol une tache de lumière chaude qui vacille, puis tout
## s'éteint quand ils vont se coucher. Chaque maison a ses propres heures (HouseSchedule).
##
## L'origine est le pied de la façade (repère « foot »). Fenêtres, cheminée et emprise au sol
## viennent des repères du dessin (calque #markers → markers.json) : retoucher la maison dans
## Aseprite et réexporter suffit, sans toucher aux scènes.
##
## Pour rester léger avec beaucoup de maisons : fenêtres et taches au sol sont de fausses
## lumières (images additives). La vraie lumière (InteriorLight, sans ombres) n'est allumée que
## sur quelques maisons (`interior_light`), et coupée quand la maison dort ou sort de l'écran.

signal house_lit  ## La bougie vient d'être allumée (point d'accroche pour le son)
signal lights_out  ## La maison vient de s'éteindre (bougie soufflée, habitants couchés)
signal candle_blown  ## L'habitant vient de souffler la bougie (silhouette au sol, point d'accroche pour le son)

enum Model { HOUSE, INN, SMALL, LONG, TWO_STOREY, GABLE }
enum Roof { RED, GREEN, BLUE }
## Ombre de l'habitant dans la tache de lumière d'une fenêtre.
enum Inhabitant {
	NONE,  ## Personne devant la fenêtre ; la lumière s'éteint en fondu au coucher
	EAT,  ## Mange à table le soir, puis souffle la bougie au coucher
	CANDLE,  ## Pas d'ombre le soir ; au coucher on le voit souffler la bougie
}

const FOLDER := "maison"
## Modèles de maison.aseprite : tag <modèle>_<toit> (voir tools/aseprite/gen/maison_models.lua).
const MODEL_TAGS := {
	Model.HOUSE: "house",  ## Façade de 80 px, 2 fenêtres
	Model.INN: "inn",  ## Auberge, enseigne (toit bleu seulement)
	Model.SMALL: "small",  ## 52 px, 1 fenêtre
	Model.LONG: "long",  ## 108 px, 3 fenêtres
	Model.TWO_STOREY: "two_storey",  ## Un étage, 4 fenêtres
	Model.GABLE: "gable",  ## Pignon sur rue, 1 fenêtre
}
const ROOF_TAGS := {Roof.RED: "red", Roof.GREEN: "green", Roof.BLUE: "blue"}
const HALO_FOLDER := "halo_bougie"
const SNAP_HOURS := 0.2  ## Saut d'heure plus grand (F5, curseur) : on passe directement au nouvel état
const GROUND_FLOOR := 45.0  ## Hauteur du rez-de-chaussée au-dessus du pied (pixels)
const BLOW_FRAME := 6  ## Image de « blow_candle » (fenetre_sol.aseprite) où la flamme est soufflée

@export var model := Model.HOUSE:
	set(value):
		model = value
		_load_model()
		queue_redraw()
@export var roof := Roof.RED:  ## Couleur du toit (si le modèle n'existe pas dans cette couleur : une autre)
	set(value):
		roof = value
		_load_model()
		queue_redraw()
@export var mirrored := false:  ## Retournée : cheminée et porte de l'autre côté
	set(value):
		mirrored = value
		_load_model()
		queue_redraw()

@export_group("Horaires")
## Graine des habitudes de la maison. 0 = tirée de sa position sur la carte.
@export var schedule_seed := 0
@export var light_on_hours := Vector2(18.0, 20.0)  ## Allumage, entre ces heures
@export var bedtime_hours := Vector2(21.0, 25.0)  ## Coucher, entre ces heures (25 = 1 h du matin)
@export_range(0.0, 60.0) var jitter_minutes := 12.0  ## Variation d'un jour à l'autre
@export var early_riser := false  ## Rallume une bougie avant l'aube
@export var rise_hours := Vector2(5.0, 6.5)  ## Lever des lève-tôt

@export_group("Lumière")
## Vraie lumière (PointLight2D) qui éclaire le relief du sol et les passants. Coûteuse avec
## beaucoup de maisons : à réserver à quelques-unes (les autres ont fenêtres et tache au sol).
@export var interior_light := false
@export var light_color := Color(1.0, 0.68, 0.38)  ## Lumière qui sort de la maison
@export_range(0.0, 3.0) var light_energy := 0.7  ## Force de la lumière qui éclaire les alentours
@export_range(0.2, 4.0) var light_range := 1.1  ## Portée de cette lumière
@export_range(0.0, 4.0) var window_glow := 2.3  ## Éclat des fenêtres (> 1 : elles rayonnent)
@export_range(0.0, 4.0) var ground_glow := 0.55  ## Éclat de la tache de lumière au sol
@export var ground_color := Color(1.0, 0.78, 0.5)  ## Teinte de la tache au sol
@export_range(0.0, 1.0) var flicker := 0.35  ## Vacillement de la bougie
@export_range(0.1, 10.0) var fade_in := 1.2  ## Secondes pour s'allumer
@export_range(0.1, 10.0) var fade_out := 1.8  ## Secondes pour s'éteindre

@export_group("Habitant")
@export var inhabitant := Inhabitant.NONE  ## Ombre projetée au sol par l'habitant
@export var silhouette_window := 0  ## Fenêtre où on le voit (0 = la plus à gauche)
@export_range(0.1, 5.0) var blow_fade := 0.7  ## Secondes pour que la flamme meure une fois soufflée

@export_group("Fumée")
@export_range(0.0, 3.0) var smoke_density := 1.0  ## Nombre de bouffées (1 = normal)
## Feu de cuisine en journée (fumée légère) : -1 = tiré pour la maison (souvent aucun).
@export_range(-1.0, 1.0) var daytime_fire := -1.0
@export_range(0.0, 1.0) var night_embers := 0.25  ## Filet de fumée des braises, la nuit
@export_range(0.1, 6.0) var fire_fade_hours := 1.5  ## Après le coucher, le feu retombe en ce temps (heures)
@export var smoke_day_color := Color(0.78, 0.78, 0.82, 0.6)
@export var smoke_night_color := Color(1.2, 1.24, 1.38, 0.55)  ## > 1 : lisible sur la nuit

var schedule := HouseSchedule.new()
var level := 0.0  ## Lumière intérieure, de 0 (éteinte) à 1, vacillement non compris

var _texture: Texture2D
var _glow: Texture2D
var _markers := {}
var _foot := Vector2.ZERO
var _halo: Texture2D
var _halo_frame := 0
var _halo_size := Vector2.ZERO
var _glow_drawn := false
var _flicker_value := 1.0
var _lit := false
var _last_time := -1.0  ## Heure absolue (jours × 24 + heure) à l'image précédente
var _time := 0.0
var _phase := 0.0
var _on_screen := true
var _smoke: ChimneySmoke
var _fire := 0.0  ## Feu du foyer, lissé
var _silhouette: WindowLight  ## Tache de lumière où passe l'ombre de l'habitant
var _blowing := false  ## L'habitant est en train de souffler la bougie
var _blown := false  ## Elle est soufflée : la lumière meurt

@onready var _light: PointLight2D = $InteriorLight
@onready var _windows: Node2D = $Windows
@onready var _chimney: Marker2D = $Chimney
@onready var _collision: CollisionShape2D = $Collision
@onready var _notifier: VisibleOnScreenNotifier2D = $OnScreen


func _ready() -> void:
	_load_model()
	if Engine.is_editor_hint():
		level = 1.0
		set_process(false)
		return
	_setup_schedule()
	_phase = schedule.unit(9) * TAU
	_layout()
	_light.texture = FxLibrary.light_texture()
	_light.color = light_color
	_light.texture_scale = light_range
	_notifier.screen_entered.connect(func() -> void: _on_screen = true)
	_notifier.screen_exited.connect(func() -> void: _on_screen = false)
	_on_screen = _notifier.is_on_screen()
	_lit = schedule.is_lit(DayCycle.hour, DayCycle.day)
	level = 1.0 if _lit else 0.0
	_last_time = _absolute_time()
	_smoke = ChimneySmoke.new()
	_smoke.density = smoke_density
	_smoke.day_color = smoke_day_color
	_smoke.night_color = smoke_night_color
	_fire = schedule.fire_level(DayCycle.hour, DayCycle.day)
	_smoke.fire = _fire
	_chimney.add_child(_smoke)
	_update(0.0)


func _setup_schedule() -> void:
	schedule.seed = schedule_seed if schedule_seed != 0 else hash(Vector2i(global_position.round()))
	schedule.light_on_hours = light_on_hours
	schedule.bedtime_hours = bedtime_hours
	schedule.jitter_minutes = jitter_minutes
	schedule.early_riser = early_riser
	schedule.rise_hours = rise_hours
	schedule.daytime_fire = daytime_fire
	schedule.embers = night_embers
	schedule.fire_fade = fire_fade_hours


## Collision, fenêtres (taches au sol), cheminée et zone de visibilité d'après les repères.
func _layout() -> void:
	var shape := RectangleShape2D.new()
	var base := _marker(&"base")
	shape.size = base.size
	_collision.shape = shape
	_collision.position = base.get_center()
	# Seules les fenêtres du rez-de-chaussée éclairent le sol devant la maison.
	var windows := _marker_list(&"window").filter(func(w: Rect2) -> bool: return w.end.y > -GROUND_FLOOR)
	for i in windows.size():
		var patch := WindowLight.new()
		patch.position = Vector2(windows[i].get_center().x, 1.0)
		patch.color = ground_color
		patch.strength = ground_glow
		_windows.add_child(patch)
		if inhabitant != Inhabitant.NONE and i == clampi(silhouette_window, 0, windows.size() - 1):
			_silhouette = patch
	_evening_animation()
	var chimney := _marker(&"chimney")
	_chimney.position = Vector2(chimney.get_center().x, chimney.position.y)
	var radius := FxLibrary.light_texture().get_width() * light_range / 2.0
	var drawn := _drawn_rect() if _texture else Rect2()
	_notifier.rect = drawn.merge(Rect2(_light.position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))


func _process(delta: float) -> void:
	_update(delta)


func _update(delta: float) -> void:
	_time += delta
	var now := _absolute_time()
	var jumped := absf(now - _last_time) > SNAP_HOURS
	_last_time = now
	var lit := schedule.is_lit(DayCycle.hour, DayCycle.day)
	if lit != _lit:
		_lit = lit
		if lit:
			_evening_animation()
			house_lit.emit()
		elif _silhouette and not jumped and level > 0.5:
			# L'habitant va souffler la bougie : la lumière reste jusqu'à son souffle.
			_blowing = true
			_silhouette.looping = false
			_silhouette.animation = &"blow_candle"
		else:
			lights_out.emit()
	if _blowing and not _blown and _silhouette.current_frame() >= BLOW_FRAME:
		_blown = true
		candle_blown.emit()
		lights_out.emit()
	var target := 1.0 if _lit or (_blowing and not _blown) else 0.0
	var fire := schedule.fire_level(DayCycle.hour, DayCycle.day)
	if jumped:
		level = target
		_blowing = false
		_blown = false
		_evening_animation()
		_fire = fire
		_smoke.fire = _fire
		_smoke.warm_up()
	_fire = move_toward(_fire, fire, delta * 0.5)
	_smoke.fire = _fire
	_smoke.active = _on_screen
	if level != target and not jumped:
		var fade := blow_fade if _blown else (fade_in if target > level else fade_out)
		level = move_toward(level, target, delta / fade)
	if _blowing and level == 0.0:
		_blowing = false
		_blown = false
		_evening_animation()

	# Vacillement : plus fort pendant que la flamme prend ou meurt.
	var unsteady := 1.0 + 3.0 * (1.0 - absf(level * 2.0 - 1.0)) if level < 1.0 else 1.0
	var wave := sin(_time * 6.1 + _phase) * 0.5 + sin(_time * 13.7 + _phase * 2.0) * 0.3 + sin(_time * 23.0 + _phase * 3.0) * 0.2
	_flicker_value = 1.0 + wave * 0.14 * flicker * unsteady
	var shown := level * _flicker_value * _daylight_factor()

	_light.enabled = interior_light and shown > 0.01 and _on_screen
	_light.energy = light_energy * shown
	for patch: WindowLight in _windows.get_children():
		patch.intensity = shown if _on_screen else 0.0
		if level > 0.0:
			patch.advance(delta)
	# Redessin à chaque image seulement quand les fenêtres brillent (et une fois en s'éteignant).
	var glowing := level > 0.0 and _on_screen
	if glowing or _glow_drawn:
		_halo_frame = AsepriteSheet.frame_at(HALO_FOLDER, "flicker", _time + _phase)
		_glow_drawn = glowing
		queue_redraw()


## Les fenêtres éclairées se voient moins en plein jour (lève-tôt à l'aube).
## Animation de la tache où passe l'habitant pendant la soirée (repas, ou personne).
func _evening_animation() -> void:
	if _silhouette:
		_silhouette.looping = true
		_silhouette.animation = &"eat" if inhabitant == Inhabitant.EAT else &"lit"


func _daylight_factor() -> float:
	return lerpf(1.0, 0.35, DayCycle.daylight())


func _absolute_time() -> float:
	return DayCycle.day * 24.0 + DayCycle.hour


func _load_model() -> void:
	var tag := model_tag()
	_texture = AsepriteSheet.strip(FOLDER, tag)
	_glow = AsepriteSheet.strip(FOLDER, tag, true)
	_halo = AsepriteSheet.strip(HALO_FOLDER, "flicker")
	_halo_size = AsepriteSheet.frame_size(HALO_FOLDER, "flicker")
	_markers = AsepriteSheet.markers(FOLDER, tag)
	var feet: Array = _markers.get("foot", [])
	_foot = feet[0].position if not feet.is_empty() else Vector2.ZERO


## Tag de maison.aseprite pour ce modèle et ce toit.
func model_tag() -> String:
	var base: String = MODEL_TAGS[model]
	var wanted := "%s_%s" % [base, ROOF_TAGS[roof]]
	if AsepriteSheet.strip(FOLDER, wanted) != null:
		return wanted
	for color: String in ROOF_TAGS.values():
		if AsepriteSheet.strip(FOLDER, "%s_%s" % [base, color]) != null:
			return "%s_%s" % [base, color]
	return wanted


## Repères d'un type, en coordonnées de la maison (origine au pied), de gauche à droite.
func _marker_list(kind: StringName) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for rect: Rect2 in _markers.get(String(kind), []):
		var local := Rect2(rect.position - _foot, rect.size)
		if mirrored:
			local.position.x = -local.position.x - local.size.x
		result.append(local)
	result.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	return result


func _marker(kind: StringName) -> Rect2:
	var list := _marker_list(kind)
	return list[0] if not list.is_empty() else Rect2()


## Maison retournée : les dessins suivants sont inversés autour du pied (jusqu'au
## draw_set_transform(Vector2.ZERO) qui suit).
func _flip(canvas: CanvasItem) -> void:
	if mirrored:
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))


## Où l'image est dessinée, pied sur l'origine (retournée autour du pied).
func _drawn_rect() -> Rect2:
	var rect := Rect2(-_foot, _texture.get_size())
	if mirrored:
		rect.position.x = -rect.end.x
	return rect


func _draw() -> void:
	draw_body(self)


## Dessin de l'objet sur `canvas` (lui-même, ou son reflet : voir Reflection).
func draw_body(canvas: CanvasItem) -> void:
	if _texture == null:
		return
	_flip(canvas)
	canvas.draw_texture(_texture, -_foot)
	canvas.draw_set_transform(Vector2.ZERO)
	var shown := level * _flicker_value * (_daylight_factor() if not Engine.is_editor_hint() else 1.0)
	if shown <= 0.0 or _glow == null:
		return
	var glow := window_glow * shown
	_flip(canvas)
	canvas.draw_texture(_glow, -_foot, Color(glow, glow, glow))
	canvas.draw_set_transform(Vector2.ZERO)
	if _halo == null:
		return
	# Lueur de la bougie derrière chaque vitre (assets/props/halo_bougie).
	var source := Rect2(Vector2(_halo_frame * _halo_size.x, 0), _halo_size)
	var halo := Color(glow * 0.8, glow * 0.8, glow * 0.8, minf(1.0, shown * 1.5))
	for window in _marker_list(&"window"):
		canvas.draw_texture_rect_region(_halo, Rect2(window.position, _halo_size), source, halo)
