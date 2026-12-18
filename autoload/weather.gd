extends Node
## Météo des cartes extérieures : des averses espacées commencent et s'arrêtent d'elles-mêmes ;
## sous la pluie, le sol se mouille. Une courte averse ne fait que l'assombrir : les flaques ne se
## forment qu'après une trentaine de secondes de pluie, puis elles sèchent lentement.
## F4 lance ou arrête la pluie (pour tester). L'état continue pendant les combats.
##
## Les shaders lisent l'état dans les paramètres globaux (project.godot, section shader_globals) :
## weather_rain (force de la pluie) et weather_wetness (sol mouillé, taille des flaques), tous deux
## de 0 à 1, et à 0 à l'intérieur (`outdoor` = false).

signal raining_changed(raining: bool)

const CLEAR_TIME := Vector2(240.0, 480.0)  ## Durée d'une éclaircie (secondes, min et max)
const RAIN_TIME := Vector2(60.0, 150.0)  ## Durée d'une averse
const FIRST_RAIN := 150.0  ## Première averse quelques minutes après le début de la partie
const FADE_TIME := 6.0  ## La pluie met ce temps à atteindre sa force (ou à cesser)
const FILL_TIME := 100.0  ## Pluie continue pour que le sol soit trempé et les flaques pleines
const DRY_TIME := 120.0  ## Temps pour qu'elles sèchent complètement

var raining := false
var rain := 0.0  ## Force de la pluie, de 0 à 1 (lissée)
var wetness := 0.0  ## Sol mouillé et taille des flaques, de 0 à 1
## Faux à l'intérieur (chapelle) : ni pluie ni flaques affichées (la météo continue dehors).
var outdoor := true:
	set(value):
		outdoor = value
		_publish()

var _timer := FIRST_RAIN
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_publish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("weather"):
		set_raining(not raining)
		Settings.show_toast(tr("WEATHER_RAIN" if raining else "WEATHER_CLEAR"))


func _process(delta: float) -> void:
	step(delta)


## Avance la météo de `delta` secondes (appelé à chaque image ; les tests l'appellent directement).
func step(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		set_raining(not raining)
	rain = move_toward(rain, 1.0 if raining else 0.0, delta / FADE_TIME)
	if raining:
		wetness = minf(1.0, wetness + rain * delta / FILL_TIME)
	else:
		wetness = maxf(0.0, wetness - delta / DRY_TIME)
	_publish()


## Commence ou arrête une averse ; la prochaine bascule arrive après une durée tirée au hasard.
func set_raining(value: bool) -> void:
	raining = value
	var span := RAIN_TIME if raining else CLEAR_TIME
	_timer = _rng.randf_range(span.x, span.y)
	raining_changed.emit(raining)


## Force de la pluie et humidité vues par les shaders : nulles à l'intérieur.
func shader_values() -> Dictionary:
	return {&"weather_rain": rain if outdoor else 0.0, &"weather_wetness": wetness if outdoor else 0.0}


func _publish() -> void:
	var values := shader_values()
	for key: StringName in values:
		RenderingServer.global_shader_parameter_set(key, values[key])
