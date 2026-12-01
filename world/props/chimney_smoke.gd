class_name ChimneySmoke
extends Node2D
## Fumée d'une cheminée (bouffées de assets/props/fumee/fumee.aseprite) : elles montent
## lentement, dérivent avec le vent, grossissent et se défont.
##
## La maison règle `fire` (0 = foyer éteint, 1 = on chauffe) : plus le feu est fort, plus il
## sort de bouffées. Teinte selon l'heure : grise le jour, gris-bleu éclairé par la lune la nuit
## (couleurs > 1 pour rester lisible sur le sol sombre), chaude juste au-dessus du feu.
##
## Petit émetteur maison plutôt que CPUParticles2D : on peut faire varier le nombre de bouffées
## en douceur (CPUParticles2D repart de zéro quand on change `amount`). Mis à jour seulement
## quand la maison est à l'écran ; il se remplit d'un coup en y revenant.

const FOLDER := "fumee"
const TAG := "puff"

var fire := 0.0  ## Force du feu, de 0 à 1
var density := 1.0  ## Multiplie le nombre de bouffées (réglage de la maison)
var rate := 2.4  ## Bouffées par seconde, feu au maximum
var lifetime := Vector2(5.0, 6.5)  ## Durée de vie d'une bouffée (secondes)
var rise_speed := Vector2(6.0, 9.0)  ## Vitesse de montée au départ (pixels par seconde)
var drift := 5.0  ## Dérive avec le vent (pixels par seconde, vent normal)
var day_color := Color(0.78, 0.78, 0.82, 0.6)
var night_color := Color(1.2, 1.24, 1.38, 0.55)  ## > 1 : compense la teinte de nuit
var fire_color := Color(1.7, 1.05, 0.6, 0.6)  ## Bas du panache la nuit, éclairé par le feu
var active := true:
	set(value):
		if value and not active:
			warm_up()
		active = value
		visible = value

var _puffs: Array[Dictionary] = []
var _spawn := 0.0
var _rng := RandomNumberGenerator.new()
var _texture: Texture2D
var _frame_size := Vector2.ZERO
var _frames := 1


func _ready() -> void:
	z_index = 2  # au-dessus des toits
	_rng.seed = hash(get_instance_id())
	_texture = AsepriteSheet.strip(FOLDER, TAG)
	_frame_size = AsepriteSheet.frame_size(FOLDER, TAG)
	_frames = AsepriteSheet.durations(FOLDER, TAG).size()
	warm_up()


## Remplit le panache comme s'il fumait depuis un moment (arrivée sur la carte, saut d'heure).
func warm_up() -> void:
	_puffs.clear()
	var steps := int(lifetime.y / 0.1)
	for i in steps:
		_step(0.1)
	queue_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	_step(delta)
	queue_redraw()


func _max_puffs() -> int:
	return Settings.particles(18)


func _step(delta: float) -> void:
	var wind := DayCycle.wind_strength() / 0.35
	for puff in _puffs:
		puff.age += delta
		var t: float = puff.age / puff.life
		puff.pos.y -= puff.rise * (1.0 - t * 0.7) * delta
		puff.pos.x += (drift * wind * (0.3 + t) + sin(puff.age * 1.3 + puff.phase) * 1.5) * delta
	_puffs = _puffs.filter(func(p: Dictionary) -> bool: return p.age < p.life)
	_spawn += delta * rate * density * fire
	while _spawn >= 1.0:
		_spawn -= 1.0
		if _puffs.size() < _max_puffs():
			_puffs.append({
				"pos": Vector2(_rng.randf_range(-1.0, 1.0), 0.0),
				"age": 0.0,
				"life": _rng.randf_range(lifetime.x, lifetime.y),
				"rise": _rng.randf_range(rise_speed.x, rise_speed.y),
				"phase": _rng.randf() * TAU,
				"flip": _rng.randf() < 0.5,
			})


func _draw() -> void:
	if _texture == null or _puffs.is_empty():
		return
	var night := 1.0 - DayCycle.daylight()
	var sky := day_color.lerp(night_color, night)
	for puff in _puffs:
		var t: float = puff.age / puff.life
		var frame := mini(int(t * _frames), _frames - 1)
		var color := sky.lerp(fire_color, night * clampf(1.0 - t * 4.0, 0.0, 1.0) * fire)
		# Apparition rapide, disparition lente.
		color.a *= clampf(t * 8.0, 0.0, 1.0) * (1.0 - t * t)
		var size := _frame_size * (Vector2(-1, 1) if puff.flip else Vector2.ONE)
		var source := Rect2(Vector2(frame * _frame_size.x, 0), _frame_size)
		draw_texture_rect_region(_texture, Rect2(puff.pos - Vector2(size.x / 2.0, _frame_size.y * 0.75), size), source, color)
