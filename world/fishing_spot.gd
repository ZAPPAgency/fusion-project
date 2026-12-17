class_name FishingSpot
extends Interactable
## Le bord de l'eau où l'on peut pêcher : un « ! » au point de rive le plus proche du héros,
## seulement quand il a la canne (donnée par le pêcheur du village : GameState.FISHING_ROD).
## Il suit le héros le long des rives (Shore.spots) ; Espace ou un clic à côté lance une
## FishingSession vers le large, le héros immobile le temps de la pêche.
## Un seul par carte (GameMap le crée s'il y a des points d'eau avec des poissons).
## Il laisse la place aux autres objets interactifs (le pêcheur sur sa rive, un coffre) : pas
## de coin de pêche tout près d'eux, sinon les deux « ! » se disputeraient le même appui.

const CLEAR_OF_OTHERS := 40.0  ## Distance minimale à un autre objet interactif (px)

var ground: TileMapLayer
var ponds: Array[FishPond] = []

var _spots: Array[Dictionary] = []
var _spot: Dictionary = {}
var _session: FishingSession


func _ready() -> void:
	super()
	_spots = Shore.spots(ground)
	_update_presence()


## Le point de rive où l'on pêcherait maintenant ({} si aucun).
func current_spot() -> Dictionary:
	return _spot


func is_fishing() -> bool:
	return _session != null


func _process(delta: float) -> void:
	super(delta)
	_update_presence()
	if _session or not is_in_group("interactable"):
		return
	var hero := get_tree().get_first_node_in_group("player") as Node2D
	if hero == null:
		return
	follow(get_parent().to_local(hero.global_position) if get_parent() else hero.global_position)


## Se place sur le point de rive le plus proche de `hero` (repère du parent).
func follow(hero: Vector2) -> void:
	var others: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group("interactable"):
		if node != self and node is Node2D:
			others.append(get_parent().to_local(node.global_position))
	var best := INF
	_spot = {}
	for spot in _spots:
		if others.any(func(other: Vector2) -> bool: return other.distance_to(spot.position) < CLEAR_OF_OTHERS):
			continue
		var distance: float = spot.position.distance_squared_to(hero)
		if distance < best:
			best = distance
			_spot = spot
	if not _spot.is_empty():
		position = _spot.position


## Sans canne, pas de « ! » : il quitte le groupe des objets interactifs.
func _update_presence() -> void:
	var has_rod := GameState.has_key_item(GameState.FISHING_ROD) and not _spots.is_empty()
	if has_rod and not is_in_group("interactable"):
		add_to_group("interactable")
	elif not has_rod and is_in_group("interactable"):
		remove_from_group("interactable")
		set_highlighted(false)


func interact(player: Node2D) -> void:
	if _session or _spot.is_empty():
		return
	await Tutorial.show_tip(&"fishing")
	set_highlighted(false)
	if "frozen" in player:
		player.frozen = true
	_session = FishingSession.new()
	_session.player = player
	_session.shore = _spot
	_session.ponds = ponds
	get_parent().add_child(_session)
	if _session.phase != FishingSession.Phase.DONE:
		await _session.finished
	_session = null
	if is_instance_valid(player) and "frozen" in player:
		player.frozen = false
