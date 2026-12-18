extends GutTest
## Petits animaux (Critter) : ils restent sur la terre ferme, ne marchent jamais sur l'eau ni
## sur la rive peinte, que ce soit en flânant ou en fuyant le héros vers une mare.

const TILESET := preload("res://assets/tilesets/valbrune_tiles.tres")
const HERBE := Vector2i(0, 0)
const EAU := Vector2i(8, 0)
const SHORE := 14.0  ## Rive peinte (voir Shore)
const TERRAINS: Array = ["sous_bois", "chemin", "herbe", "terre"]

var _parent: Node2D
var _ground: TileMapLayer
var _config: Dictionary
var _player: Node2D


func before_each() -> void:
	_parent = Node2D.new()
	add_child_autofree(_parent)
	_ground = TileMapLayer.new()
	_ground.tile_set = TILESET
	_parent.add_child(_ground)
	_config = GroundDressing.config_for(TILESET)
	# Pré de 20×10 cases, mare de 4×4 (cases 10 à 13, lignes 3 à 6).
	for y in 10:
		for x in 20:
			_ground.set_cell(Vector2i(x, y), 0, EAU if x >= 10 and x <= 13 and y >= 3 and y <= 6 else HERBE)
	_player = Node2D.new()
	_player.add_to_group("player")
	_parent.add_child(_player)


func _critter(at: Vector2) -> Critter:
	var critter := Critter.new()
	critter.kind = Critter.Kind.DAIM
	critter.area = Rect2(0, 0, 640, 320)
	critter.ground = _ground
	critter.terrains = TERRAINS
	critter.tile_config = _config
	critter.position = at
	_parent.add_child(critter)
	return critter


## Fait vivre l'animal `frames` images et vérifie à chacune qu'il est hors de l'eau.
func _run(critter: Critter, frames: int) -> bool:
	for i in frames:
		critter._process(1.0 / 30.0)
		if not is_instance_valid(critter) or critter.is_queued_for_deletion():
			return true
		if Shore.distance_to_water(_ground, _config, critter.position) < SHORE:
			fail_test("dans l'eau en %s (image %d)" % [critter.position, i])
			return false
	return true


func test_can_stand_keeps_away_from_water() -> void:
	var daim := Critter.Kind.DAIM
	assert_false(Critter.can_stand(daim, _ground, _config, TERRAINS, Vector2(380, 160)), "dans la mare")
	assert_false(Critter.can_stand(daim, _ground, _config, TERRAINS, Vector2(310, 160)), "sur la rive peinte")
	assert_true(Critter.can_stand(daim, _ground, _config, TERRAINS, Vector2(200, 160)), "dans le pré")


func test_fleeing_toward_pond_goes_around() -> void:
	var start := Vector2(285, 176)
	var critter := _critter(start)
	_player.position = Vector2(230, 176)  # le héros arrive de la gauche : fuir tout droit mène à l'eau
	assert_true(_run(critter, 300))
	assert_gt(critter.position.distance_to(start), 60.0, "il a quand même fui")


func test_wandering_never_enters_water() -> void:
	var critter := _critter(Vector2(290, 120))
	_player.position = Vector2(-150, 120)  # assez loin pour ne pas l'effrayer
	assert_true(_run(critter, 6000))
