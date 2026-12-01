extends Node
## Heure du jour : aube, jour, crépuscule et nuit s'enchaînent (une journée en DAY_LENGTH secondes).
## Donne la teinte de la scène, la couleur et la force de la lumière (soleil le jour, lune la nuit,
## coupées par la pluie) et la force du vent. F5 avance de 3 heures, F6 ouvre le panneau de test
## de l'heure (curseur, vitesse : voir TimeDebugPanel).
##
## Tout ce qui dépend de l'heure (maisons, fumée, forgeron) lit `hour` et `day` ici, plutôt que
## de tenir sa propre horloge : un saut d'heure (F5, panneau) se répercute partout.
##
## Les shaders lisent l'état dans les paramètres globaux (project.godot, shader_globals) :
## daylight (0 = nuit, 1 = plein jour), light_color, light_strength (rayons de soleil ou de lune),
## wind_strength (arbres, feuilles).

signal hour_changed(hour: float)

const DAY_LENGTH := 960.0  ## Secondes pour 24 heures de jeu (16 minutes)
const START_HOUR := 9.0
const SKIP_HOURS := 3.0  ## F5
const DAWN := Vector2(5.0, 8.0)  ## La nuit devient jour entre ces heures
const DUSK := Vector2(18.0, 21.0)  ## Le jour devient nuit entre ces heures

const DAY_TINT := Color(1.0, 0.97, 0.92)
const GOLDEN_TINT := Color(1.0, 0.74, 0.58)  ## Aube et crépuscule
const SUN_COLOR := Color(1.0, 0.9, 0.68)
const GOLDEN_LIGHT := Color(1.0, 0.62, 0.38)
const MOON_COLOR := Color(0.62, 0.72, 1.0)
const MOON_STRENGTH := 0.55  ## La lune éclaire moins que le soleil

var hour := START_HOUR
var day := 0  ## Jours écoulés (+1 à chaque minuit) : petites variations d'un jour à l'autre
var time_scale := 1.0  ## Vitesse du temps (panneau de test F6) ; 0 = arrêté

var _debug_panel: CanvasLayer


func _ready() -> void:
	_publish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("time_skip"):
		set_hour(hour + SKIP_HOURS)
		Settings.show_toast(tr("TIME_LABEL").format({"hour": "%d h" % int(hour)}))
	elif event.is_action_pressed("time_debug"):
		toggle_debug_panel()


func _process(delta: float) -> void:
	if time_scale != 0.0:
		set_hour(hour + delta * time_scale * 24.0 / DAY_LENGTH)


## Change l'heure. Au-delà de 24 h, on passe au(x) jour(s) suivant(s) ; une valeur entre 0 et 24
## reste dans la même journée (le curseur du panneau de test ne change pas de jour).
func set_hour(value: float) -> void:
	day += floori(value / 24.0)
	hour = fposmod(value, 24.0)
	hour_changed.emit(hour)
	_publish()


## Heure sur une soirée qui déborde après minuit : de 12 h à 36 h (1 h du matin = 25 h).
## Pour comparer des heures de coucher comme 23 h et 0 h 30 sans se tromper de sens.
static func evening_hour(value: float) -> float:
	return value + 24.0 if value < 12.0 else value


## Jour auquel appartient la soirée en cours : après minuit, c'est encore la soirée de la veille.
func evening_day() -> int:
	return day - 1 if hour < 12.0 else day


## Affiche ou cache le panneau de test de l'heure (F6).
func toggle_debug_panel() -> void:
	if is_instance_valid(_debug_panel):
		_debug_panel.queue_free()
		_debug_panel = null
	else:
		_debug_panel = TimeDebugPanel.new()
		add_child(_debug_panel)


## 0 la nuit, 1 en plein jour, en douceur à l'aube et au crépuscule.
func daylight() -> float:
	if hour < 12.0:
		return smoothstep(DAWN.x, DAWN.y, hour)
	return 1.0 - smoothstep(DUSK.x, DUSK.y, hour)


## 1 au milieu de l'aube et du crépuscule (lumière dorée), 0 ailleurs.
func golden() -> float:
	var dawn := 1.0 - absf(hour - (DAWN.x + DAWN.y) / 2.0) / ((DAWN.y - DAWN.x) / 2.0)
	var dusk := 1.0 - absf(hour - (DUSK.x + DUSK.y) / 2.0) / ((DUSK.y - DUSK.x) / 2.0)
	return clampf(maxf(dawn, dusk), 0.0, 1.0)


## Teinte de la scène : `night_color` la nuit (celle du lieu), dorée à l'aube et au crépuscule,
## claire le jour. `indoor` : la journée n'éclaire qu'à moitié (chapelle).
func tint(night_color: Color, indoor := false) -> Color:
	var day := DAY_TINT.lerp(GOLDEN_TINT, golden())
	if indoor:
		day = night_color.lerp(day, 0.45)
	return night_color.lerp(day, daylight()).darkened(Weather.rain * 0.12 * daylight())


## Couleur des rayons : soleil (doré matin et soir), ou lune la nuit.
func light_color() -> Color:
	var sun := SUN_COLOR.lerp(GOLDEN_LIGHT, golden())
	return MOON_COLOR.lerp(sun, daylight())


## Force des rayons de soleil ou de lune : faible au moment où l'un se couche et l'autre se lève,
## et presque rien sous la pluie.
func light_strength() -> float:
	var d := daylight()
	var sky := lerpf(MOON_STRENGTH, 1.0, d) * absf(d * 2.0 - 1.0) * 0.6 + lerpf(MOON_STRENGTH, 1.0, d) * 0.4
	return sky * (1.0 - Weather.rain * 0.85)


## Part d'éclairage des lampes (lanternes, fenêtres) : pleine la nuit, faible le jour.
func lamp_factor() -> float:
	return lerpf(1.0, 0.3, daylight())


## Vent : léger par beau temps, fort sous la pluie.
func wind_strength() -> float:
	return 0.35 + Weather.rain * 0.65


func shader_values() -> Dictionary:
	var color := light_color()
	return {
		&"daylight": daylight(),
		&"light_color": Vector3(color.r, color.g, color.b),
		&"light_strength": light_strength(),
		&"wind_strength": wind_strength(),
	}


func _publish() -> void:
	var values := shader_values()
	for key: StringName in values:
		RenderingServer.global_shader_parameter_set(key, values[key])
