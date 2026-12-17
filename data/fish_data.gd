class_name FishData
extends ItemData
## Une espèce de poisson : silhouette dans les points d'eau, prise à la pêche, puis objet
## (on peut le manger cru en combat ou depuis le menu : `heal_amount`, le revendre au pêcheur,
## et plus tard le cuisiner : groupe « Cuisine »). Plus il est rare, plus il soigne, plus il
## se vend cher, et plus il est dur à ferrer (fenêtre courte, faux départs).
## Où et quand il nage : `places` (cartes), `hours` (moments de la journée), `weather`.

enum Size { SMALL, MEDIUM, LARGE }
enum RainRule {
	ANY,  ## Par tous les temps
	RAIN_BOOST,  ## Deux fois plus fréquent sous la pluie
	RAIN_ONLY,  ## Seulement sous la pluie
}

## Moments de la journée (drapeaux de `hours`) ; aube et crépuscule = TWILIGHT (voir DayCycle).
const HOUR_DAY := 1
const HOUR_TWILIGHT := 2
const HOUR_NIGHT := 4
const RAIN_THRESHOLD := 0.3  ## Weather.rain au-delà duquel il pleut pour les poissons
const RAIN_BOOST_FACTOR := 2.0
const SIZE_TAGS := ["small_swim", "medium_swim", "large_swim"]  ## Tags de assets/props/poisson

@export var rarity := CardData.Rarity.COMMON
@export var size := Size.SMALL
@export var places: PackedStringArray = []  ## Cartes où il nage (nom du fichier : "village", "forest")
@export_flags("Jour", "Aube et crépuscule", "Nuit") var hours := 7
@export var weather := RainRule.ANY
@export var weight := 10.0  ## Fréquence relative parmi les poissons du lieu

@export_group("Pêche")
@export var bite_window_ms := 260.0  ## Fenêtre pour ferrer après la vraie touche
@export var nibbles := Vector2i(0, 1)  ## Faux départs avant la vraie touche (min, max)
@export var swim_speed := 14.0  ## Pixels par seconde, en nageant tranquillement
@export var sell_price := 5  ## Prix de revente au pêcheur, en or

@export_group("Cuisine")
## Puissance de l'ingrédient pour la cuisine (pas encore utilisée : voir docs/cuisine.md).
@export var cook_hp := 0
@export var cook_attack := 0
@export var cook_defense := 0
@export var cook_speed := 0


## Moment de la journée (HOUR_DAY, HOUR_TWILIGHT ou HOUR_NIGHT) à l'heure `hour`.
static func period(hour: float) -> int:
	if (hour >= DayCycle.DAWN.x and hour < DayCycle.DAWN.y) or (hour >= DayCycle.DUSK.x and hour < DayCycle.DUSK.y):
		return HOUR_TWILIGHT
	if hour >= DayCycle.DAWN.y and hour < DayCycle.DUSK.x:
		return HOUR_DAY
	return HOUR_NIGHT


## Chance relative qu'il morde ici, à cette heure et par ce temps (0 = jamais).
func chance(place: String, hour: float, rain: float) -> float:
	if not places.has(place) or (hours & period(hour)) == 0:
		return 0.0
	var raining := rain > RAIN_THRESHOLD
	match weather:
		RainRule.RAIN_ONLY:
			return weight if raining else 0.0
		RainRule.RAIN_BOOST:
			return weight * (RAIN_BOOST_FACTOR if raining else 1.0)
	return weight


func is_legendary() -> bool:
	return rarity == CardData.Rarity.LEGENDARY


func rarity_color() -> Color:
	return CardData.RARITY_COLORS[rarity]


## Tag de sa silhouette dans assets/props/poisson.
func swim_tag() -> String:
	return SIZE_TAGS[size]
