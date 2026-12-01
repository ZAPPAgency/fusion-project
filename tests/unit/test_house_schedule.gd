extends GutTest
## Habitudes des maisons (HouseSchedule) : allumage le soir, coucher à des heures différentes,
## village éteint au milieu de la nuit, lève-tôt.


func _schedule(seed: int) -> HouseSchedule:
	var schedule := HouseSchedule.new()
	schedule.seed = seed
	return schedule


func test_same_seed_gives_same_hours() -> void:
	assert_eq(_schedule(42).bedtime(3), _schedule(42).bedtime(3))
	assert_eq(_schedule(42).light_on_hour(3), _schedule(42).light_on_hour(3))


func test_hours_stay_in_their_ranges_with_a_few_minutes_of_jitter() -> void:
	for seed in range(1, 40):
		var schedule := _schedule(seed)
		for day in 5:
			var on := schedule.light_on_hour(day)
			var bed := schedule.bedtime(day)
			assert_between(on, 18.0 - 0.21, 20.0 + 0.21)
			assert_between(bed, 21.0 - 0.21, 25.0 + 0.21)
			assert_gt(bed, on)
		# D'un jour à l'autre, quelques minutes d'écart au plus.
		assert_almost_eq(schedule.bedtime(0), schedule.bedtime(1), 0.41)


func test_houses_go_to_bed_at_different_times() -> void:
	var minutes := {}
	for seed in range(1, 17):
		minutes[int(_schedule(seed).bedtime(0) * 60.0)] = true
	assert_gt(minutes.size(), 12, "16 maisons : presque toutes des heures différentes")


func test_village_lights_up_one_by_one_then_sleeps() -> void:
	var lit_at := func(hour: float, day: int) -> int:
		var count := 0
		for seed in range(1, 21):
			if _schedule(seed).is_lit(hour, day):
				count += 1
		return count
	assert_eq(lit_at.call(15.0, 2), 0, "personne n'allume en plein après-midi")
	var early: int = lit_at.call(18.5, 2)
	var evening: int = lit_at.call(20.5, 2)
	assert_between(early, 1, 19, "à 18 h 30, certaines maisons seulement")
	assert_gt(evening, early)
	assert_lt(lit_at.call(23.5, 2), evening, "elles s'éteignent peu à peu")
	assert_eq(lit_at.call(2.0, 3), 0, "à 2 h tout le monde dort")


func test_bedtime_after_midnight_belongs_to_the_previous_evening() -> void:
	var schedule := _schedule(7)
	schedule.jitter_minutes = 0.0
	schedule.light_on_hours = Vector2(19.0, 19.0)
	schedule.bedtime_hours = Vector2(24.5, 24.5)  # 0 h 30
	assert_true(schedule.is_lit(23.0, 4))
	assert_true(schedule.is_lit(0.25, 5), "0 h 15 : encore la soirée du jour 4")
	assert_false(schedule.is_lit(0.75, 5))
	assert_false(schedule.is_lit(18.5, 5))


func test_early_riser_lights_a_candle_before_dawn() -> void:
	var schedule := _schedule(11)
	schedule.early_riser = true
	schedule.jitter_minutes = 0.0
	schedule.rise_hours = Vector2(5.5, 5.5)
	assert_false(schedule.is_lit(5.0, 2))
	assert_true(schedule.is_lit(6.0, 2))
	assert_false(schedule.is_lit(8.0, 2), "le jour est levé")
	schedule.early_riser = false
	assert_false(schedule.is_lit(6.0, 2))


func test_hearth_fire_is_low_by_day_full_in_the_evening_then_dies_down() -> void:
	var schedule := _schedule(5)
	schedule.jitter_minutes = 0.0
	schedule.daytime_fire = 0.0
	schedule.light_on_hours = Vector2(19.0, 19.0)
	schedule.bedtime_hours = Vector2(22.0, 22.0)
	assert_eq(schedule.fire_level(14.0, 1), 0.0, "pas de feu l'après-midi")
	assert_between(schedule.fire_level(18.5, 1), 0.1, 0.9, "on allume le foyer avant la bougie")
	assert_eq(schedule.fire_level(21.0, 1), 1.0, "on chauffe la maison le soir")
	var after_bed := schedule.fire_level(22.5, 1)
	assert_between(after_bed, schedule.embers + 0.01, 0.99, "le feu retombe doucement après le coucher")
	assert_almost_eq(schedule.fire_level(2.0, 2), schedule.embers, 0.001, "des braises la nuit")
	assert_eq(schedule.fire_level(10.0, 2), 0.0, "éteint au matin")


func test_some_houses_cook_at_noon_but_not_all() -> void:
	var cooking := 0
	for seed in range(1, 31):
		var fire := _schedule(seed).fire_level(12.0, 1)
		assert_lt(fire, 0.35, "en journée, la fumée reste légère")
		if fire > 0.0:
			cooking += 1
	assert_between(cooking, 3, 27)


func test_early_riser_rekindles_the_fire() -> void:
	var schedule := _schedule(3)
	schedule.jitter_minutes = 0.0
	schedule.daytime_fire = 0.0
	schedule.early_riser = true
	schedule.rise_hours = Vector2(5.5, 5.5)
	assert_gt(schedule.fire_level(6.0, 2), 0.7)
	schedule.early_riser = false
	assert_lt(schedule.fire_level(6.0, 2), 0.3)
