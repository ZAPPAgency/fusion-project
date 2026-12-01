extends GutTest
## Maison habitée (house.tscn) : s'allume le soir, l'habitant souffle la bougie au coucher.

const HOUSE := preload("res://world/props/house.tscn")

var _saved_hour := 0.0
var _saved_day := 0
var _house: House


func before_each() -> void:
	_saved_hour = DayCycle.hour
	_saved_day = DayCycle.day
	DayCycle.set_process(false)


func after_each() -> void:
	if _house:
		_house.free()
		_house = null
	DayCycle.set_hour(_saved_hour)
	DayCycle.day = _saved_day
	DayCycle.set_process(true)


func _make_house(inhabitant: House.Inhabitant, hour: float) -> House:
	DayCycle.set_hour(hour)
	_house = HOUSE.instantiate()
	_house.schedule_seed = 99
	_house.light_on_hours = Vector2(19.0, 19.0)
	_house.bedtime_hours = Vector2(22.0, 22.0)
	_house.jitter_minutes = 0.0
	_house.inhabitant = inhabitant
	add_child(_house)
	_house.set_process(false)
	return _house


## Fait couler le temps de jeu de `hours` heures en `seconds` secondes réelles.
func _run(hours: float, seconds: float) -> void:
	var steps := int(seconds / 0.05)
	for i in steps:
		DayCycle.set_hour(DayCycle.hour + hours / steps)
		_house._update(0.05)


func test_lights_up_in_the_evening_and_is_dark_at_night() -> void:
	var house := _make_house(House.Inhabitant.NONE, 15.0)
	assert_eq(house.level, 0.0)
	DayCycle.set_hour(20.0)
	house._update(0.016)
	assert_eq(house.level, 1.0, "saut d'heure : allumée tout de suite")
	DayCycle.set_hour(23.5)
	house._update(0.016)
	assert_eq(house.level, 0.0)


func test_inhabitant_blows_the_candle_out_at_bedtime() -> void:
	var house := _make_house(House.Inhabitant.CANDLE, 21.95)
	watch_signals(house)
	assert_eq(house.level, 1.0)
	_run(0.1, 0.6)  # passe 22 h : il commence à souffler, la lumière tient encore
	assert_signal_not_emitted(house, "candle_blown")
	assert_eq(house.level, 1.0, "la bougie brûle jusqu'à son souffle")
	_run(0.0, 3.5)
	assert_signal_emitted(house, "candle_blown")
	assert_signal_emitted(house, "lights_out")
	assert_eq(house.level, 0.0, "la maison est éteinte")


func test_without_inhabitant_the_light_just_fades() -> void:
	var house := _make_house(House.Inhabitant.NONE, 21.95)
	watch_signals(house)
	_run(0.1, 0.6)
	assert_signal_emitted(house, "lights_out")
	assert_signal_not_emitted(house, "candle_blown")
