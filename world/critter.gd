class_name Critter
extends Node2D
## Petit animal décoratif (écureuil, lapin, daim) : il flâne ou broute, file à travers le
## chemin, et s'enfuit quand le héros approche. Pas de collision : il passe entre les troncs.
## Les sprites viennent de assets/props/<animal>/<animal>.aseprite (tags Course, Arret, Marche).
## Il disparaît une fois loin du héros (voir CritterSpawner, qui en fait apparaître d'autres).

enum Kind { ECUREUIL, LAPIN, DAIM }

## Par animal : dossier des sprites, taille d'une image, pied dans l'image, vitesses,
## distance de fuite, et animations (tag → images par seconde).
const KINDS := {
	Kind.ECUREUIL: {"folder": "ecureuil", "frame": Vector2(18, 16), "foot": Vector2(9, 14),
		"walk": 0.0, "run": 95.0, "flee": 70.0, "anims": {"Course": 14.0, "Arret": 2.5}},
	Kind.LAPIN: {"folder": "lapin", "frame": Vector2(18, 16), "foot": Vector2(9, 14),
		"walk": 0.0, "run": 80.0, "flee": 80.0, "anims": {"Course": 11.0, "Arret": 2.0}},
	Kind.DAIM: {"folder": "daim", "frame": Vector2(48, 44), "foot": Vector2(24, 41),
		"walk": 22.0, "run": 120.0, "flee": 120.0, "anims": {"Marche": 6.0, "Course": 12.0, "Arret": 1.6}},
}
const FORGET_DISTANCE := 520.0  ## Au-delà, l'animal disparaît (hors de vue depuis longtemps)

static var _frames := {}

var kind := Kind.LAPIN
var area: Rect2  ## Où il peut aller (la carte)

var _sprite: AnimatedSprite2D
var _target := Vector2.ZERO
var _timer := 0.0
var _fleeing := false
var _rng := RandomNumberGenerator.new()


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
	if not _fleeing and away.length() < config.flee:
		_fleeing = true  # le héros est trop près : il détale à l'opposé, un peu de biais
		_target = global_position + away.normalized().rotated(_rng.randf_range(-0.6, 0.6)) * 400.0
		_play(&"Course")
	_timer -= delta
	var speed: float = config.run if _fleeing else config.walk
	if _sprite.animation == &"Course" and not _fleeing:
		speed = config.run * 0.8  # petite course de l'écureuil ou du lapin
	if speed > 0.0 and global_position.distance_to(_target) > 2.0:
		var step := (_target - global_position).normalized() * speed * delta
		global_position += step
		_sprite.flip_h = step.x < 0.0
	elif _timer <= 0.0 and not _fleeing:
		_next_action()


## Choisit la suite : se reposer (s'asseoir, brouter) ou bouger vers un point proche.
func _next_action() -> void:
	if _rng.randf() < 0.45:
		_rest()
		return
	var config: Dictionary = KINDS[kind]
	var reach := 120.0 if kind == Kind.DAIM else 70.0
	_target = (global_position + Vector2(_rng.randf_range(-reach, reach), _rng.randf_range(-reach, reach) * 0.6)).clamp(area.position, area.end)
	_play(&"Marche" if config.walk > 0.0 else &"Course")
	_timer = 6.0


func _rest() -> void:
	_target = global_position
	_timer = _rng.randf_range(1.5, 4.5)
	_play(&"Arret")


func _play(animation: StringName) -> void:
	if _sprite.sprite_frames.has_animation(animation):
		_sprite.play(animation)
