class_name AsepriteSheet
extends RefCounted
## Lecture des exports Aseprite d'un décor (tools/export_aseprite.sh) dans
## assets/props/<dossier>/ : bandes <tag>.png et <tag>_glow.png, durées des images
## (durations.json) et repères (markers.json, calque #markers).
## Les scènes ne connaissent que les noms des tags : retoucher un dessin, changer le nombre
## d'images ou leur durée ne demande qu'un réexport.

const ROOT := "res://assets/props"

static var _json := {}


## Bande d'un tag (`glow` : son calque glow), ou null si elle n'existe pas.
static func strip(folder: String, tag: String, glow := false) -> Texture2D:
	var path := "%s/%s/%s%s.png" % [ROOT, folder, tag, "_glow" if glow else ""]
	return load(path) if ResourceLoader.exists(path) else null


## Durée de chaque image du tag, en secondes.
static func durations(folder: String, tag: String) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for ms in _data(folder, "durations").get(tag, [100]):
		result.append(ms / 1000.0)
	return result


## Taille d'une image du tag.
static func frame_size(folder: String, tag: String) -> Vector2:
	var texture := strip(folder, tag)
	if texture == null:
		return Vector2.ZERO
	return Vector2(texture.get_width() / durations(folder, tag).size(), texture.get_height())


## Repères du tag : {"window": [Rect2, ...], "chimney": [...], ...} en pixels de l'image.
static func markers(folder: String, tag: String) -> Dictionary:
	var result := {}
	var tags: Dictionary = _data(folder, "markers").get(tag, {})
	for kind: String in tags:
		var rects: Array[Rect2] = []
		for r: Array in tags[kind]:
			rects.append(Rect2(r[0], r[1], r[2], r[3]))
		result[kind] = rects
	return result


## Image à afficher `time` secondes après le début du tag (en boucle si `loop`).
static func frame_at(folder: String, tag: String, time: float, loop := true) -> int:
	var times := durations(folder, tag)
	var total := 0.0
	for t in times:
		total += t
	if total <= 0.0:
		return 0
	time = fposmod(time, total) if loop else minf(time, total - 0.0001)
	for i in times.size():
		time -= times[i]
		if time < 0.0:
			return i
	return times.size() - 1


## Animations (SpriteFrames) des tags donnés, avec la durée de chaque image réglée dans
## Aseprite. `looping` : tags qui tournent en boucle (les autres s'arrêtent à la fin).
static func sprite_frames(folder: String, tags: Array[String], looping: Array[String] = []) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for tag in tags:
		var texture := strip(folder, tag)
		if texture == null:
			push_warning("%s : pas de bande pour le tag %s" % [folder, tag])
			continue
		var times := durations(folder, tag)
		var size := Vector2(texture.get_width() / times.size(), texture.get_height())
		frames.add_animation(tag)
		frames.set_animation_speed(tag, 1.0)  # 1 image par seconde × durée en secondes
		frames.set_animation_loop(tag, tag in looping)
		for i in times.size():
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(Vector2(i * size.x, 0), size)
			frames.add_frame(tag, atlas, times[i])
	return frames


## Durée totale du tag, en secondes.
static func length(folder: String, tag: String) -> float:
	var total := 0.0
	for t in durations(folder, tag):
		total += t
	return total


static func _data(folder: String, file: String) -> Dictionary:
	var path := "%s/%s/%s.json" % [ROOT, folder, file]
	if not _json.has(path):
		var resource: JSON = load(path) if ResourceLoader.exists(path) else null
		_json[path] = resource.data if resource and resource.data is Dictionary else {}
	return _json[path]
