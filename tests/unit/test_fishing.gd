extends GutTest
## Pêche : espèces selon le lieu, l'heure et la pluie (FishTable), points d'eau (Shore,
## FishPond), poissons qui restent dans l'eau et fuient le héros (Fish), partie de pêche
## (FishingSession, horloge simulée), revente et sauvegarde (GameState), « ! » au bord de
## l'eau seulement avec la canne (FishingSpot).

const TILESET := preload("res://assets/tilesets/valbrune_tiles.tres")
const HERBE := Vector2i(0, 0)
const EAU := Vector2i(8, 0)
const PONT := Vector2i(10, 0)
const NOON := 12.0
const MIDNIGHT := 0.5

var _parent: Node2D
var _ground: TileMapLayer
var _saved_hour: float
var _saved_day: int
var _saved_rain: float
var _saved_latency: float


func before_each() -> void:
	_saved_hour = DayCycle.hour
	_saved_day = DayCycle.day
	_saved_rain = Weather.rain
	_saved_latency = Settings.latency_offset_ms
	DayCycle.set_process(false)
	Weather.set_process(false)
	DayCycle.set_hour(NOON)
	Weather.rain = 0.0
	Settings.latency_offset_ms = 0.0
	GameState.new_game()
	_parent = Node2D.new()
	add_child_autofree(_parent)
	_ground = TileMapLayer.new()
	_ground.tile_set = TILESET
	_parent.add_child(_ground)


func after_each() -> void:
	DayCycle.set_hour(_saved_hour)
	DayCycle.day = _saved_day
	DayCycle.set_process(true)
	Weather.rain = _saved_rain
	Weather.set_process(true)
	Settings.latency_offset_ms = _saved_latency


func after_all() -> void:
	GameState.new_game()


## Pré de 16×10 ; une mare de 4×4 (cases 7 à 10, lignes 3 à 6).
func _paint_pond() -> void:
	_fill(Rect2i(0, 0, 16, 10), HERBE)
	_fill(Rect2i(7, 3, 4, 4), EAU)


func _fill(rect: Rect2i, tile: Vector2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_ground.set_cell(Vector2i(x, y), 0, tile)


func _ids(list: Array) -> Array:
	return list.map(func(fish: FishData) -> StringName: return fish.id)


func _pond() -> FishPond:
	_paint_pond()
	var ponds := FishPond.create_all(_ground, "village")
	assert_eq(ponds.size(), 1)
	_parent.add_child(ponds[0])
	return ponds[0]


## Un seul poisson dans la mare, de l'espèce voulue, à cette position.
func _only_fish(pond: FishPond, id: StringName, at: Vector2) -> Fish:
	for other in pond.fishes():
		pond.remove_child(other)
		other.free()
	var fish := Fish.new()
	fish.data = FishTable.by_id(id)
	fish.pond = pond
	fish.position = at
	pond.add_child(fish)
	fish.appear(true)
	return fish


## Point de rive à droite de la mare, face à sa 2e ligne (l'eau à gauche).
func _right_bank() -> Dictionary:
	for spot in Shore.spots(_ground):
		if spot.water == Vector2.LEFT and is_equal_approx(spot.position.y, 4 * 32 + 16):
			return spot
	return {}


func _session(pond: FishPond) -> FishingSession:
	var hero := Node2D.new()
	var shore := _right_bank()
	hero.position = shore.position
	_parent.add_child(hero)
	var session := FishingSession.new()
	session.player = hero
	session.shore = shore
	session.ponds = [pond]
	session.show_popup = false
	session.fake_now_ms = 0.0
	_parent.add_child(session)
	return session


## Avance l'horloge de la partie, image par image (pas de 50 ms).
func _advance(session: FishingSession, ms: float) -> void:
	var end := session.fake_now_ms + ms
	while session.fake_now_ms < end and session.phase != FishingSession.Phase.DONE:
		session.fake_now_ms = minf(session.fake_now_ms + 50.0, end)
		session.step()


## Lance, pose le poisson sous le bouchon et attend la vraie touche.
func _until_bite(session: FishingSession) -> void:
	_advance(session, FishingSession.FLIGHT_TIME * 1000.0 + 50.0)
	assert_true(session.phase in [FishingSession.Phase.WAIT, FishingSession.Phase.NIBBLE], "le bouchon est dans l'eau")
	assert_not_null(session.fish, "le poisson tout proche vient voir l'appât")
	session.fish.position = session.fish._target
	for i in 200:
		_advance(session, 50.0)
		if session.phase == FishingSession.Phase.BITE:
			return
	fail_test("le poisson n'a jamais mordu")


# --- Espèces -------------------------------------------------------------------------

func test_eight_species_sorted_by_rarity() -> void:
	var all := FishTable.all()
	assert_eq(all.size(), 8)
	for i in range(1, all.size()):
		assert_true(all[i - 1].rarity <= all[i].rarity, "du plus commun au plus rare")
	for fish in all:
		assert_ne(tr(fish.display_name), String(fish.display_name), "nom traduit : %s" % fish.id)
		assert_gt(fish.heal_amount, 0, "on peut le manger cru")
		assert_eq(GameState.item_data(fish.id), fish, "c'est un objet de l'inventaire")


func test_species_depend_on_place_and_hour() -> void:
	assert_eq(_ids(FishTable.available("village", NOON, 0.0)), [&"gardon", &"carpe", &"brochet"])
	assert_eq(_ids(FishTable.available("village", MIDNIGHT, 0.0)), [&"gardon", &"tanche", &"brochet"])
	assert_eq(_ids(FishTable.available("forest", NOON, 0.0)), [&"gardon", &"vairon", &"truite", &"brochet"])
	assert_eq(FishTable.available("house", NOON, 0.0).size(), 0, "pas de poissons ailleurs")


func test_rain_boosts_some_species() -> void:
	var trout := FishTable.by_id(&"truite")
	var roach := FishTable.by_id(&"gardon")
	assert_eq(trout.chance("forest", NOON, 1.0), trout.chance("forest", NOON, 0.0) * FishData.RAIN_BOOST_FACTOR)
	assert_eq(roach.chance("forest", NOON, 1.0), roach.chance("forest", NOON, 0.0))


func test_legendary_only_at_night_in_the_rain() -> void:
	var legend := FishTable.by_id(&"ombre_lune")
	assert_true(legend.is_legendary())
	assert_eq(legend.chance("forest", MIDNIGHT, 0.0), 0.0, "pas sans pluie")
	assert_eq(legend.chance("forest", NOON, 1.0), 0.0, "pas de jour")
	assert_gt(legend.chance("forest", MIDNIGHT, 1.0), 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 300:
		assert_false(FishTable.pick("forest", MIDNIGHT, 1.0, rng, true).is_legendary(), "déjà un légendaire")


func test_pick_follows_weights() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var counts := {}
	for i in 2000:
		var id := FishTable.pick("village", NOON, 0.0, rng).id
		counts[id] = counts.get(id, 0) + 1
	assert_eq(counts.keys().size(), 3)
	assert_gt(counts[&"gardon"], counts[&"brochet"] * 3, "le brochet est bien plus rare que le gardon")


# --- Points d'eau ----------------------------------------------------------------------

func test_water_bodies() -> void:
	_fill(Rect2i(0, 0, 20, 10), HERBE)
	assert_eq(Shore.water_bodies(_ground).size(), 0)
	_fill(Rect2i(2, 2, 3, 3), EAU)
	assert_eq(Shore.water_bodies(_ground).size(), 1)
	_fill(Rect2i(10, 2, 4, 2), EAU)
	var bodies := Shore.water_bodies(_ground)
	assert_eq(bodies.size(), 2)
	assert_eq(bodies[0].size(), 9, "le plus grand d'abord")
	# Une rivière coupée par un pont : deux points d'eau.
	_fill(Rect2i(0, 0, 20, 10), HERBE)
	_fill(Rect2i(0, 6, 20, 2), EAU)
	_fill(Rect2i(9, 6, 1, 2), PONT)
	assert_eq(Shore.water_bodies(_ground).size(), 2)
	_ground.set_cell(Vector2i(8, 5), 0, EAU)
	_ground.set_cell(Vector2i(10, 5), 0, EAU)
	assert_eq(Shore.water_bodies(_ground).size(), 2, "une diagonale ne relie pas")


func test_pond_gets_fish_and_tiny_puddles_do_not() -> void:
	var pond := _pond()
	assert_between(pond.fishes().size(), FishPond.COUNT.x, FishPond.COUNT.y)
	_ground.clear()
	_fill(Rect2i(0, 0, 8, 8), HERBE)
	_fill(Rect2i(2, 2, 1, 3), EAU)
	assert_eq(FishPond.create_all(_ground, "village").size(), 0, "trop petit pour des poissons")


func test_fish_stay_in_the_water() -> void:
	var pond := _pond()
	var config := GroundDressing.config_for(TILESET)
	for i in 600:
		for fish in pond.fishes():
			fish._process(1.0 / 30.0)
			assert_true(Shore.is_water(_ground, config, pond.to_global(fish.position)), "%s hors de l'eau" % fish.data.id)
			if not pond.can_swim(fish.position):
				fail_test("%s trop près de la rive : %s" % [fish.data.id, fish.position])
				return


func test_fish_flee_from_a_walking_hero() -> void:
	var pond := _pond()
	var fish := _only_fish(pond, &"gardon", Vector2(9 * 32, 5 * 32))
	fish._rng.seed = 11
	var hero := CharacterBody2D.new()
	hero.add_to_group("player")
	hero.position = fish.position + Vector2(30, 0)
	_parent.add_child(hero)
	fish._process(0.016)
	assert_ne(fish.state, Fish.State.FLEE, "un héros immobile ne l'effraie pas")
	hero.velocity = Vector2(120, 0)
	fish._process(0.016)
	assert_eq(fish.state, Fish.State.FLEE)
	assert_false(fish.is_available(), "farouche, il ne vient pas à l'appât")
	assert_gt(fish._target.distance_to(hero.position), fish.position.distance_to(hero.position), "il s'éloigne")


# --- Partie de pêche -------------------------------------------------------------------

func test_strike_in_the_window_catches_the_fish() -> void:
	var pond := _pond()
	var bank := _right_bank()
	_only_fish(pond, &"gardon", bank.position + Vector2(-48, 0))
	var before: int = GameState.inventory.get(&"gardon", 0)
	var session := _session(pond)
	_until_bite(session)
	session.fake_now_ms += 40.0
	session.press()
	assert_eq(session.result, &"caught")
	assert_eq(GameState.inventory.get(&"gardon", 0), before + 1)
	assert_eq(GameState.fish_log.get(&"gardon", 0), 1, "noté au carnet")
	assert_eq(pond.fishes().size(), 0, "il a quitté l'eau")
	await wait_for_signal(session.finished, 2.0)


func test_strike_during_a_nibble_scares_the_fish() -> void:
	var pond := _pond()
	var bank := _right_bank()
	var fish := _only_fish(pond, &"gardon", bank.position + Vector2(-48, 0))
	var session := _session(pond)
	_advance(session, FishingSession.FLIGHT_TIME * 1000.0 + 50.0)
	fish.position = fish._target
	_advance(session, 50.0)
	assert_eq(session.phase, FishingSession.Phase.NIBBLE)
	session.press()
	assert_eq(session.result, &"escaped")
	assert_eq(fish.state, Fish.State.LEAVING, "il s'enfuit")
	assert_false(GameState.fish_log.has(&"gardon"))
	await wait_for_signal(session.finished, 2.0)


func test_no_strike_lets_the_fish_go() -> void:
	var pond := _pond()
	var bank := _right_bank()
	_only_fish(pond, &"gardon", bank.position + Vector2(-48, 0))
	var session := _session(pond)
	_until_bite(session)
	_advance(session, FishTable.by_id(&"gardon").bite_window_ms + 100.0)
	assert_eq(session.result, &"escaped")
	assert_false(GameState.fish_log.has(&"gardon"))
	await wait_for_signal(session.finished, 2.0)


func test_strike_too_late_misses() -> void:
	var pond := _pond()
	var bank := _right_bank()
	_only_fish(pond, &"gardon", bank.position + Vector2(-48, 0))
	var session := _session(pond)
	_until_bite(session)
	# Pressé juste avant la limite, mais au-delà de la fenêtre : step() n'a pas encore tranché.
	session.fake_now_ms += FishTable.by_id(&"gardon").bite_window_ms + 20.0
	session.press()
	assert_eq(session.result, &"escaped")
	await wait_for_signal(session.finished, 2.0)


func test_nothing_bites_without_fish_nearby() -> void:
	var pond := _pond()
	for fish in pond.fishes():
		pond.remove_child(fish)
		fish.free()
	var session := _session(pond)
	watch_signals(session)
	_advance(session, FishingSession.FLIGHT_TIME * 1000.0 + 50.0)
	assert_eq(session.phase, FishingSession.Phase.WAIT)
	_advance(session, FishingSession.NOTHING_TIME * 1000.0 + 100.0)
	assert_eq(session.result, &"nothing")
	assert_signal_emitted_with_parameters(session, "finished", [&"nothing"])


func test_cancel_reels_in() -> void:
	var pond := _pond()
	var bank := _right_bank()
	var fish := _only_fish(pond, &"gardon", bank.position + Vector2(-48, 0))
	var session := _session(pond)
	_advance(session, FishingSession.FLIGHT_TIME * 1000.0 + 50.0)
	assert_eq(fish.state, Fish.State.BAIT)
	session.cancel()
	assert_eq(session.result, &"cancelled")
	assert_ne(fish.state, Fish.State.BAIT, "il retourne nager")
	assert_gt(fish.shy, 0.0)


# --- Inventaire, revente, sauvegarde --------------------------------------------------

func test_sell_fish() -> void:
	GameState.add_item(&"brochet")
	var gold := GameState.gold
	assert_true(GameState.sell(&"brochet"))
	assert_eq(GameState.gold, gold + FishTable.by_id(&"brochet").sell_price)
	assert_eq(GameState.inventory.get(&"brochet", 0), 0)
	assert_false(GameState.sell(&"brochet"), "plus de brochet")
	assert_false(GameState.sell(&"potion"), "le pêcheur n'achète que du poisson")


func test_catch_fish_reports_the_first_catch() -> void:
	var roach := FishTable.by_id(&"gardon")
	assert_true(GameState.catch_fish(roach))
	assert_false(GameState.catch_fish(roach))
	assert_eq(GameState.fish_log[&"gardon"], 2)
	assert_eq(GameState.inventory[&"gardon"], 2)


func test_owned_items_list_fish_last_rarest_first() -> void:
	GameState.add_item(&"gardon")
	GameState.add_item(&"brochet")
	var ids := GameState.owned_item_ids()
	assert_lt(ids.find(&"potion"), ids.find(&"brochet"), "les objets d'abord")
	assert_lt(ids.find(&"brochet"), ids.find(&"gardon"), "le plus rare d'abord")


func test_save_keeps_rod_and_fishing_log() -> void:
	GameState.give_key_item(GameState.FISHING_ROD)
	GameState.catch_fish(FishTable.by_id(&"tanche"))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.new_game()
	assert_false(GameState.has_key_item(GameState.FISHING_ROD))
	GameState.load_dict(saved)
	assert_true(GameState.has_key_item(GameState.FISHING_ROD))
	assert_eq(GameState.fish_log.get(&"tanche", 0), 1)
	assert_eq(GameState.inventory.get(&"tanche", 0), 1)


func test_old_save_without_fishing_still_loads() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	saved.erase("key_items")
	saved.erase("fish_log")
	GameState.give_key_item(GameState.FISHING_ROD)
	GameState.load_dict(saved)
	assert_false(GameState.has_key_item(GameState.FISHING_ROD))
	assert_eq(GameState.fish_log.size(), 0)


# --- Coin de pêche ---------------------------------------------------------------------

func test_fishing_spot_needs_the_rod() -> void:
	_paint_pond()
	var spot := FishingSpot.new()
	spot.ground = _ground
	_parent.add_child(spot)
	assert_false(spot.is_in_group("interactable"), "pas de « ! » sans canne")
	GameState.give_key_item(GameState.FISHING_ROD)
	spot._process(0.016)
	assert_true(spot.is_in_group("interactable"))


func test_fishing_spot_follows_the_hero_along_the_bank() -> void:
	_paint_pond()
	GameState.give_key_item(GameState.FISHING_ROD)
	var spot := FishingSpot.new()
	spot.ground = _ground
	_parent.add_child(spot)
	var hero := Vector2(13 * 32, 4 * 32 + 16)
	spot.follow(hero)
	var shore := spot.current_spot()
	assert_false(shore.is_empty())
	assert_eq(spot.position, shore.position)
	assert_eq(shore.water, Vector2.LEFT, "au bord de la rive droite, l'eau à gauche")
	assert_eq(spot.position, Vector2(11 * 32 + 16, 4 * 32 + 16))


func test_fishing_spot_leaves_room_for_the_fisherman() -> void:
	_paint_pond()
	GameState.give_key_item(GameState.FISHING_ROD)
	var spot := FishingSpot.new()
	spot.ground = _ground
	_parent.add_child(spot)
	var fisher := Node2D.new()
	fisher.add_to_group("interactable")
	fisher.position = Vector2(11 * 32 + 16, 4 * 32 + 16)
	_parent.add_child(fisher)
	spot.follow(fisher.position)
	assert_false(spot.current_spot().is_empty(), "un autre coin de la rive")
	assert_gte(spot.position.distance_to(fisher.position), FishingSpot.CLEAR_OF_OTHERS, "pas sur la rive du pêcheur")
