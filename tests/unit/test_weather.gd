extends GutTest
## Météo (autoload Weather) : averses, sol qui se mouille sous la pluie puis sèche.

var _saved := {}


func before_each() -> void:
	for key in ["raining", "rain", "wetness", "outdoor", "_timer"]:
		_saved[key] = Weather.get(key)
	Weather.set_process(false)  # le test fait avancer le temps lui-même
	Weather.raining = false
	Weather.rain = 0.0
	Weather.wetness = 0.0
	Weather.outdoor = true


func after_each() -> void:
	for key in _saved:
		Weather.set(key, _saved[key])
	Weather.set_process(true)


## Commence ou arrête la pluie, sans bascule automatique pendant le test.
func _hold(raining: bool) -> void:
	Weather.set_raining(raining)
	Weather.set("_timer", 1.0e9)


func _advance(seconds: float) -> void:
	for i in int(seconds * 10):
		Weather.step(0.1)


func test_rain_fades_in_and_out() -> void:
	_hold(true)
	_advance(Weather.FADE_TIME / 2)
	assert_almost_eq(Weather.rain, 0.5, 0.05)
	_advance(Weather.FADE_TIME)
	assert_eq(Weather.rain, 1.0)
	_hold(false)
	_advance(Weather.FADE_TIME + 0.1)
	assert_eq(Weather.rain, 0.0)


func test_puddles_fill_under_rain_then_dry() -> void:
	_hold(true)
	_advance(Weather.FADE_TIME + Weather.FILL_TIME)
	assert_almost_eq(Weather.wetness, 1.0, 0.01)
	_hold(false)
	_advance(Weather.DRY_TIME / 2)
	assert_almost_eq(Weather.wetness, 0.5, 0.05, "à moitié sec")
	_advance(Weather.DRY_TIME)
	assert_eq(Weather.wetness, 0.0)


func test_showers_come_and_go_by_themselves() -> void:
	var changes: Array[bool] = []  # (une lambda ne peut pas modifier un entier capturé)
	var record := func(raining: bool) -> void: changes.append(raining)
	Weather.raining_changed.connect(record)
	Weather.set("_timer", Weather.FIRST_RAIN)
	_advance(Weather.FIRST_RAIN + Weather.RAIN_TIME.y + 1.0)
	Weather.raining_changed.disconnect(record)
	assert_eq(changes, [true, false], "une averse commence puis s'arrête")


func test_nothing_reaches_the_shaders_indoors() -> void:
	Weather.rain = 1.0
	Weather.wetness = 1.0
	Weather.outdoor = false
	assert_eq(Weather.shader_values(), {&"weather_rain": 0.0, &"weather_wetness": 0.0})
	Weather.outdoor = true
	assert_eq(Weather.shader_values(), {&"weather_rain": 1.0, &"weather_wetness": 1.0})
