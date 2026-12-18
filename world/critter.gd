class_name Critter
extends Node2D
## Petit animal décoratif (écureuil, lapin, daim) : il flâne ou broute, file à travers le
## chemin, et s'enfuit quand le héros approche. Pas de collision : il passe entre les troncs.
## Les sprites viennent de assets/props/<animal>/<animal>.aseprite (tags run, idle, walk).
## Il disparaît une fois loin du héros (voir CritterSpawner, qui en fait apparaître d'autres).
## Il reste sur la terre ferme : chaque pas, chaque balade et chaque fuite évite l'eau (et la
## rive peinte, qui déborde jusqu'à 13 px des cases d'eau) ; acculé, il fuit le long de la rive.

enum Kind { ECUREUIL, LAPIN, DAIM }

## Par animal : dossier des sprites, taille d'une image, pied dans l'image, vitesses,
## distance de fuite, écart minimal (px) entre le pied et une case d'eau (14 px de rive peinte
## + la demi-largeur des pattes), et animations (tag → images par seconde).
const KINDS := {
	Kind.ECUREUIL: {"folder": "ecureuil", "frame": Vector2(18, 16), "foot": Vector2(9, 14),
		"walk": 0.0, "run": 95.0, "flee": 70.0, "clearance": 16.0, "anims": {"run": 14.0, "idle": 2.5}},
	Kind.LAPIN: {"folder": "lapin", "frame": Vector2(18, 16), "foot": Vector2(9, 14),
		"walk": 0.0, "run": 80.0, "flee": 80.0, "clearance": 16.0, "anims": {"run": 11.0, "idle": 2.0}},
	Kind.DAIM: {"folder": "daim", "frame": Vector2(48, 44), "foot": Vector2(24, 41),
		"walk": 22.0, "run": 120.0, "flee": 120.0, "clearance": 26.0, "anims": {"walk": 6.0, "run": 12.0, "idle": 1.6}},
}
const FORGET_DISTANCE := 520.0  ## Au-delà, l'animal disparaît (hors de vue depuis longtemps)
const FLEE_DISTANCE := 400.0  ## Longueur d'une fuite
const FLEE_PROBE := 96.0  ## Début de fuite qui doit être libre pour choisir une direction
const FLEE_TURNS: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0]  ## Écarts (rad) essayés
const PROBE_STEP := 12.0  ## Pas (px) des vérifications du sol le long d'un trajet
const CORNERED_WAIT := 0.5  ## Acculé sans issue : attente avant de chercher à nouveau

static var _frames := {}

var kind := Kind.LAPIN
var area: Rect2  ## Où il peut aller (la carte)
var ground: TileMapLayer  ## Le sol de la carte (null : il va partout)
var terrains: Array = []  ## Terrains où il peut marcher (vide : tous, sauf près de l'eau)
var tile_config := {}  ## Config du tileset (GroundDressing.config_for), gardée pour ne pas la relire

var _sprite: AnimatedSprite2D
var _target := Vector2.ZERO
var _timer := 0.0
var _fleeing := false
var _cornered := 0.0
var _rng := RandomNumberGenerator.new()


## Vrai si un animal de cette espèce peut se tenir en `point` (global) : sur un des `terrains`
## (tous si vide) et assez loin de l'eau pour ne pas avoir les pattes dans la rive.
static func can_stand(animal: Kind, ground: TileMapLayer, config: Dictionary, terrains: Array, point: Vector2) -> bool:
	if ground == null or config.is_empty():
		return true
	var local := ground.to_local(point)
	if not terrains.is_empty() and not terrains.has(GroundDressing.terrain_at(ground, ground.local_to_map(local), config)):
		return false
	return Shore.distance_to_water(ground, config, ground.position + local) >= float(KINDS[animal].clearance)


static func sprite_frames(animal: Kind) -> SpriteFrames:
	if _frames.has(animal):
		return _frames[animal]
	var config: Dictionary = KINDS[animal]
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for tag: String in config.anims:
		var strip: Texture2D = load("res://assets/props/%s/%s.png" % [config.folder, tag])
		frames.add_animation(tag)
		frames.set_animation_speed(tag, config.anims[tag])
		frames.set_animation_loop(tag, true)
		var size: Vector2 = config.frame
		for i in int(strip.get_width() / size.x):
			var atlas := AtlasTexture.new()
			atlas.atlas = strip
			atlas.region = Rect2(Vector2(i * size.x, 0), size)
			frames.add_frame(tag, atlas)
	_frames[animal] = frames
	return frames


func _ready() -> void:
	_rng.randomize()
	var config: Dictionary = KINDS[kind]
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = sprite_frames(kind)
	_sprite.centered = false
	_sprite.offset = -config.foot
	add_child(_sprite)
	_rest()


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var away := global_position - player.global_position
	if away.length() > FORGET_DISTANCE:
		queue_free()
		return
	var config: Dictionary = KINDS[kind]
	_cornered -= delta
	if not _fleeing and _cornered <= 0.0 and away.length() < config.flee:
		_flee(away)  # le héros est trop près : il détale
	_timer -= delta
	var speed: float = config.run if _fleeing else config.walk
	if _sprite.animation == &"run" and not _fleeing:
		speed = config.run * 0.8  # petite course de l'écureuil ou du lapin
	if speed > 0.0 and global_position.distance_to(_target) > 2.0:
		var step := (_target - global_position).limit_length(speed * delta)
		if can_stand(kind, ground, tile_config, terrains, global_position + step):
			global_position += step
			_sprite.flip_h = step.x < 0.0
		elif _fleeing:
			_flee(away)  # l'eau barre la route : il change de direction
		else:
			_rest()
	elif _fleeing:
		_fleeing = false  # bout de la fuite
		_rest()
	elif _timer <= 0.0:
		_next_action()


## Détale à l'opposé de `away` (un peu de biais), ou de plus en plus de côté si l'eau barre la
## route. Sans issue, il reste sur place et réessaie un peu plus tard.
func _flee(away: Vector2) -> void:
	var base := away.normalized() if away != Vector2.ZERO else Vector2.RIGHT
	var tilt := _rng.randf_range(-0.6, 0.6)
	for turn in FLEE_TURNS:
		var direction := base.rotated(tilt + turn)
		if _path_clear(global_position, global_position + direction * FLEE_PROBE):
			_fleeing = true
			_target = global_position + direction * FLEE_DISTANCE
			_play(&"run")
			return
	_fleeing = false
	_cornered = CORNERED_WAIT
	_rest()


## Vrai si tout le trajet en ligne droite de `from` à `to` reste sur la terre ferme.
func _path_clear(from: Vector2, to: Vector2) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / PROBE_STEP))
	for i in range(1, steps + 1):
		if not can_stand(kind, ground, tile_config, terrains, from.lerp(to, float(i) / steps)):
			return false
	return true


## Choisit la suite : se reposer (s'asseoir, brouter) ou bouger vers un point proche.
func _next_action() -> void:
	if _rng.randf() < 0.45:
		_rest()
		return
	var config: Dictionary = KINDS[kind]
	var reach := 120.0 if kind == Kind.DAIM else 70.0
	for attempt in 4:
		var target := (global_position + Vector2(_rng.randf_range(-reach, reach), _rng.randf_range(-reach, reach) * 0.6)).clamp(area.position, area.end)
		if _path_clear(global_position, target):
			_target = target
			_play(&"walk" if config.walk > 0.0 else &"run")
			_timer = 6.0
			return
	_rest()


func _rest() -> void:
	_target = global_position
	_timer = _rng.randf_range(1.5, 4.5)
	_play(&"idle")


func _play(animation: StringName) -> void:
	if _sprite.sprite_frames.has_animation(animation):
		_sprite.play(animation)
