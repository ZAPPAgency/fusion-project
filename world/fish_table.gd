class_name FishTable
extends RefCounted
## Toutes les espèces de poissons (data/fish/*.tres) et le tirage de celles qui nagent à un
## endroit, à une heure et par un temps donnés (voir FishData.chance).

const FOLDER := "res://data/fish"

static var _all: Array[FishData] = []


## Toutes les espèces, de la plus commune à la plus rare (ordre du carnet de pêche).
static func all() -> Array[FishData]:
	if _all.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			if file.ends_with(".tres"):
				_all.append(load(FOLDER.path_join(file)))
		_all.sort_custom(func(a: FishData, b: FishData) -> bool:
			if a.rarity != b.rarity:
				return a.rarity < b.rarity
			return a.weight > b.weight)
	return _all


static func by_id(id: StringName) -> FishData:
	for fish in all():
		if fish.id == id:
			return fish
	return null


## Espèces qui peuvent nager ici en ce moment.
static func available(place: String, hour: float, rain: float) -> Array[FishData]:
	return all().filter(func(fish: FishData) -> bool: return fish.chance(place, hour, rain) > 0.0)


## Tire une espèce selon les chances de chacune ; null s'il n'y en a aucune.
## `no_legendary` : le légendaire nage déjà (un seul à la fois sur la carte).
static func pick(place: String, hour: float, rain: float, rng: RandomNumberGenerator, no_legendary := false) -> FishData:
	var total := 0.0
	var chances := {}
	for fish in all():
		if no_legendary and fish.is_legendary():
			continue
		var chance := fish.chance(place, hour, rain)
		if chance > 0.0:
			chances[fish] = chance
			total += chance
	if total <= 0.0:
		return null
	var roll := rng.randf() * total
	for fish: FishData in chances:
		roll -= chances[fish]
		if roll < 0.0:
			return fish
	return chances.keys().back()
