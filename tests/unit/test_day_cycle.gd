extends GutTest
## Heure du jour (autoload DayCycle) : jour, nuit, lumière, animaux selon l'heure.

var _saved_hour := 0.0
var _saved_day := 0
var _saved_rain := 0.0


func before_each() -> void:
	_saved_hour = DayCycle.hour
	_saved_day = DayCycle.day
	_saved_rain = Weather.rain
	DayCycle.set_process(false)
	Weather.rain = 0.0


func after_each() -> void:
	DayCycle.set_hour(_saved_hour)
	DayCycle.day = _saved_day
	Weather.rain = _saved_rain
	DayCycle.set_process(true)


func test_noon_is_day_and_midnight_is_night() -> void:
	DayCycle.set_hour(12.0)
	assert_eq(DayCycle.daylight(), 1.0)
	DayCycle.set_hour(0.0)
	assert_eq(DayCycle.daylight(), 0.0)


func test_dawn_and_dusk_are_in_between_and_golden() -> void:
	DayCycle.set_hour((DayCycle.DAWN.x + DayCycle.DAWN.y) / 2.0)
	assert_almost_eq(DayCycle.daylight(), 0.5, 0.01)
	assert_almost_eq(DayCycle.golden(), 1.0, 0.01)
	DayCycle.set_hour(12.0)
	assert_eq(DayCycle.golden(), 0.0)


func test_hours_wrap_around_midnight() -> void:
	DayCycle.set_hour(23.0)
	DayCycle.set_hour(DayCycle.hour + DayCycle.SKIP_HOURS)
	assert_almost_eq(DayCycle.hour, 2.0, 0.001)


func test_tint_is_the_place_color_at_night_and_light_by_day() -> void:
	var night := Color(0.5, 0.55, 0.8)
	DayCycle.set_hour(0.0)
	assert_eq(DayCycle.tint(night), night)
	DayCycle.set_hour(12.0)
	assert_eq(DayCycle.tint(night), DayCycle.DAY_TINT)
	assert_lt(DayCycle.tint(night, true).r, DayCycle.DAY_TINT.r, "à l'intérieur, le jour éclaire moins")


func test_rain_dims_the_rays_and_raises_the_wind() -> void:
	DayCycle.set_hour(12.0)
	var clear := DayCycle.light_strength()
	var calm := DayCycle.wind_strength()
	Weather.rain = 1.0
	assert_lt(DayCycle.light_strength(), clear * 0.3)
	assert_gt(DayCycle.wind_strength(), calm)


func test_lamps_burn_brighter_at_night() -> void:
	DayCycle.set_hour(0.0)
	var night := DayCycle.lamp_factor()
	DayCycle.set_hour(12.0)
	assert_gt(night, DayCycle.lamp_factor())


func test_squirrels_only_come_out_by_day() -> void:
	var spawner := CritterSpawner.new()
	spawner.counts = {Critter.Kind.ECUREUIL: 3, Critter.Kind.DAIM: 2}
	DayCycle.set_hour(12.0)
	assert_eq(spawner.wanted(Critter.Kind.ECUREUIL), 3)
	DayCycle.set_hour(0.0)
	assert_eq(spawner.wanted(Critter.Kind.ECUREUIL), 0)
	assert_eq(spawner.wanted(Critter.Kind.DAIM), 1, "moins d'animaux la nuit, mais il en reste")
	spawner.free()


func test_passing_midnight_starts_a_new_day() -> void:
	DayCycle.set_hour(23.0)
	var day := DayCycle.day
	DayCycle.set_hour(DayCycle.hour + 2.0)
	assert_eq(DayCycle.day, day + 1)
	assert_eq(DayCycle.evening_day(), day, "à 1 h, c'est encore la soirée de la veille")
	DayCycle.set_hour(10.0)  # curseur : on reste dans la même journée
	assert_eq(DayCycle.day, day + 1)


func test_evening_hours_run_past_midnight() -> void:
	assert_eq(DayCycle.evening_hour(23.0), 23.0)
	assert_eq(DayCycle.evening_hour(1.0), 25.0)
	assert_gt(DayCycle.evening_hour(0.5), DayCycle.evening_hour(22.0))
