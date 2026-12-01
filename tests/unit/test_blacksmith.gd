extends GutTest
## Forge du village : feu attisé qui retombe, routine du forgeron, absent la nuit.

const FORGE := preload("res://world/props/forge.tscn")

var _saved_hour := 0.0
var _forge: Node2D


func before_each() -> void:
	_saved_hour = DayCycle.hour
	DayCycle.set_process(false)


func after_each() -> void:
	if _forge:
		_forge.free()
		_forge = null
	DayCycle.set_hour(_saved_hour)
	DayCycle.set_process(true)


func _make_forge(hour: float) -> Node2D:
	DayCycle.set_hour(hour)
	_forge = FORGE.instantiate()
	add_child(_forge)
	return _forge


func test_routine_goes_from_anvil_to_woodpile_to_hearth_and_back() -> void:
	var order: Array = [Blacksmith.State.FORGE]
	for i in 6:
		order.append(Blacksmith.NEXT[order.back()])
	assert_eq(order, [Blacksmith.State.FORGE, Blacksmith.State.TO_WOOD, Blacksmith.State.PICK,
		Blacksmith.State.TO_HEARTH, Blacksmith.State.ADD_WOOD, Blacksmith.State.TO_ANVIL, Blacksmith.State.FORGE])


func test_wood_makes_the_fire_flare_up_then_settle() -> void:
	var furnace: ForgeFurnace = _make_forge(14.0).get_node("Furnace")
	furnace.step(5.0)
	assert_almost_eq(furnace.heat, 1.0, 0.01)
	furnace.boost()
	furnace.step(0.5)
	assert_gt(furnace.heat, 1.4, "le feu s'intensifie")
	for i in int(furnace.boost_duration * 2.0 / 0.1):
		furnace.step(0.1)
	assert_almost_eq(furnace.heat, 1.0, 0.02, "puis redescend")


func test_smith_works_by_day_and_is_away_at_night() -> void:
	var smith: Blacksmith = _make_forge(14.0).get_node("Smith")
	assert_eq(smith.state, Blacksmith.State.FORGE)
	assert_true(smith.is_in_group("interactable"))
	DayCycle.set_hour(23.0)
	smith._process(0.016)
	assert_eq(smith.state, Blacksmith.State.AWAY)
	assert_false(smith.visible)
	assert_false(smith.is_in_group("interactable"))
	var furnace: ForgeFurnace = _forge.get_node("Furnace")
	for i in 100:
		furnace.step(0.1)
	assert_almost_eq(furnace.heat, furnace.embers_level, 0.02, "la nuit, des braises")
	DayCycle.set_hour(8.0)
	smith._process(0.016)
	assert_eq(smith.state, Blacksmith.State.FORGE, "au matin il revient")
	assert_true(smith.visible)


func test_hammer_hits_emit_a_signal_with_sparks() -> void:
	var smith: Blacksmith = _make_forge(14.0).get_node("Smith")
	watch_signals(smith)
	await wait_seconds(1.2)
	assert_signal_emitted(smith, "hammer_hit")
