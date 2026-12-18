class_name LeafFall
extends Node2D
## Le vent détache de temps en temps une feuille des feuillus autour du héros (FallingLeaf).
## Elle tombe sous la cime d'un chêne ou d'un hêtre proche, ou parfois dans la rivière. Posée
## au sol, elle finit par s'effacer ; sur l'eau, elle suit le courant (RiverFlow).
## Combien en tombe : `rate` feuilles par minute (Atmosphere.PRESETS, clé "fallen_leaves"), plus
## quand le vent forcit (pluie, voir DayCycle.wind_strength), moitié moins en qualité basse, et
## jamais plus de MAX_LEAVES à la fois (en l'air, au sol et sur l'eau).
## À placer à l'origine de la carte, dans le repère des objets.

const VIEW := Vector2(360.0, 220.0)  ## Demi-taille de la zone autour du héros (écran 640×360 + marge)
const MAX_LEAVES := 24  ## Plafond de feuilles à la fois
const MAX_LEAVES_LOW := 10  ## Plafond en qualité basse
const WATER_SHARE := 0.35  ## Part des feuilles qui tombent dans l'eau, quand de l'eau est en vue
const GREEN_SHARE := 0.2  ## Part de feuilles encore vertes
const BANK_CLEARANCE := 14.0  ## Au sol : distance minimale à une case d'eau (la rive peinte déborde de 13 px)
const ALTITUDE := Vector2(0.5, 0.8)  ## Hauteur de départ, en part de la hauteur de la cime
const CROWN_SPREAD := 0.8  ## Écart du point de chute au tronc, en part de la demi-largeur de la cime
const WIND_DIRECTION := Vector2(1.0, 0.35)  ## Le vent pousse vers la droite (comme la pluie, fx/rain.gd)
const WIND_SPEED := 10.0  ## Vitesse du vent (pixels par seconde) pour wind_strength = 1

var objects: Node2D  ## Où sont les arbres
var ground: TileMapLayer
var area: Rect2  ## La carte, en pixels
var flow: RiverFlow  ## Courant de l'eau (null : pas d'eau)
var rate := 10.0  ## Feuilles par minute par vent léger

var _timer := 1.0
var _rng := RandomNumberGenerator.new()
var _trees: Array[LeafyTree] = []
var _trees_ready := false
var _tile_config := {}


func _ready() -> void:
	_rng.randomize()
	_timer = _rng.randf_range(0.5, 2.0)


func _process(delta: float) -> void:
	if rate <= 0.0:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = interval() * _rng.randf_range(0.5, 1.5)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or leaves().size() >= max_leaves():
		return
	spawn_near(to_local(player.global_position))


## Secondes en moyenne entre deux feuilles, selon le vent et la qualité.
func interval() -> float:
	var amount := rate * (0.5 + DayCycle.wind_strength())
	if Settings.quality == Settings.Quality.LOW:
		amount *= 0.5
	return 60.0 / maxf(amount, 0.01)


func max_leaves() -> int:
	return MAX_LEAVES_LOW if Settings.quality == Settings.Quality.LOW else MAX_LEAVES


func leaves() -> Array[FallingLeaf]:
	var result: Array[FallingLeaf] = []
	for child in get_children():
		if child is FallingLeaf and not child.is_queued_for_deletion():
			result.append(child)
	return result


## Vent pendant la chute (pixels par seconde).
static func wind_velocity() -> Vector2:
	return WIND_DIRECTION.normalized() * WIND_SPEED * DayCycle.wind_strength()


## Fait tomber une feuille en vue de `hero` : dans l'eau ou sous un feuillu. Null si aucun
## endroit ne convient.
func spawn_near(hero: Vector2) -> FallingLeaf:
	var view := Rect2(hero - VIEW, VIEW * 2.0).intersection(area)
	var wind := wind_velocity()
	if flow and flow.has_water() and _rng.randf() < WATER_SHARE:
		var point: Variant = flow.random_point(view, _rng)
		if point != null:
			var kind: String = FallingLeaf.KINDS[_rng.randi() % FallingLeaf.KINDS.size()]
			return _drop(kind, point, LeafyTree.CROWN.y * _rng.randf_range(ALTITUDE.x, ALTITUDE.y), wind)
	var trees := _trees_in(view)
	for attempt in 6:
		if trees.is_empty():
			return null
		var tree := trees[_rng.randi() % trees.size()]
		var altitude := LeafyTree.CROWN.y * _rng.randf_range(ALTITUDE.x, ALTITUDE.y)
		var spread := LeafyTree.CROWN.x * CROWN_SPREAD
		var below := to_local(tree.global_position) + Vector2(_rng.randf_range(-spread, spread), _rng.randf_range(-10.0, 10.0))
		var land := below + wind * FallingLeaf.fall_duration(altitude)
		if not can_land(land):
			continue
		var kind := "green" if _rng.randf() < GREEN_SHARE else ("beech" if tree.species == LeafyTree.Species.HETRE else "oak")
		return _drop(kind, land, altitude, wind)
	return null


## Vrai si une feuille peut se poser au sol en `point` : dans la carte, sur un terrain où l'on
## marche (pas un mur ni l'eau), loin de la rive peinte.
func can_land(point: Vector2) -> bool:
	if not area.has_point(point) or ground == null:
		return false
	if _tile_config.is_empty():
		_tile_config = GroundDressing.config_for(ground.tile_set)
	var cell := ground.local_to_map(ground.to_local(to_global(point)))
	if GroundDressing.terrain_at(ground, cell, _tile_config) == "":
		return false
	if (_tile_config.get("solid", []) as Array).has(float(ground.get_cell_atlas_coords(cell).x)):
		return false  # mur ou eau (colonnes du tileset qui bloquent)
	return Shore.distance_to_water(ground, _tile_config, point) >= BANK_CLEARANCE


func _drop(kind: String, land: Vector2, altitude: float, wind: Vector2) -> FallingLeaf:
	var leaf := FallingLeaf.create(kind, land, altitude, wind)
	leaf.flow = flow
	leaf.bounds = area
	add_child(leaf)
	return leaf


## Feuillus dont le pied est dans `view` (la liste des arbres est lue une fois).
func _trees_in(view: Rect2) -> Array[LeafyTree]:
	if not _trees_ready:
		_trees_ready = true
		if objects:
			for child in objects.get_children():
				if child is LeafyTree:
					_trees.append(child)
	return Array(_trees.filter(func(tree: LeafyTree) -> bool:
		return is_instance_valid(tree) and view.has_point(to_local(tree.global_position))), TYPE_OBJECT, &"StaticBody2D", LeafyTree)
