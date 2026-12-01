class_name HouseSchedule
extends RefCounted
## Habitudes des habitants d'une maison : à quelle heure ils allument la bougie le soir, quand
## ils vont se coucher et, pour les lève-tôt, quand ils la rallument avant l'aube.
##
## Tout se calcule d'après l'heure et le jour (DayCycle), sans horloge à soi : sauter dans le
## temps (F5, panneau F6) donne tout de suite le bon état. Chaque maison tire ses heures dans les
## plages données grâce à sa graine : elles ne changent pas d'un jour à l'autre, à quelques
## minutes près (`jitter_minutes`). Les heures du soir peuvent dépasser minuit (25 = 1 h du matin).

var seed := 1
var light_on_hours := Vector2(18.0, 20.0)  ## Allumage, entre ces heures
var bedtime_hours := Vector2(21.0, 25.0)  ## Coucher (bougie éteinte), entre ces heures
var jitter_minutes := 12.0  ## Variation d'un jour à l'autre, en plus ou en moins
var early_riser := false  ## Rallume une bougie avant l'aube
var rise_hours := Vector2(5.0, 6.5)  ## Lever des lève-tôt
var rise_until := 7.5  ## Le jour s'est levé : plus besoin de bougie
var min_evening := 0.75  ## Une soirée allumée dure au moins ça (heures)


## Valeur entre 0 et 1, toujours la même pour cette maison, ce `salt` et ce jour.
func unit(salt: int, day := 0) -> float:
	return float(hash([seed, salt, day]) & 0xFFFFFF) / float(0x1000000)


## Petit écart du jour, en heures (± jitter_minutes).
func _jitter(salt: int, day: int) -> float:
	return (unit(salt, day) * 2.0 - 1.0) * jitter_minutes / 60.0


## Heure d'allumage le soir du jour `day` (de 12 à 36, voir DayCycle.evening_hour).
func light_on_hour(day: int) -> float:
	return lerpf(light_on_hours.x, light_on_hours.y, unit(1)) + _jitter(2, day)


## Heure du coucher le soir du jour `day` (de 12 à 36 : 25 = 1 h du matin le lendemain).
func bedtime(day: int) -> float:
	var hour := lerpf(bedtime_hours.x, bedtime_hours.y, unit(3)) + _jitter(4, day)
	return maxf(hour, light_on_hour(day) + min_evening)


## Heure du lever (lève-tôt), le matin du jour `day`.
func rise_hour(day: int) -> float:
	return lerpf(rise_hours.x, rise_hours.y, unit(5)) + _jitter(6, day)


## La bougie est-elle allumée à cette heure (0–24) de ce jour ?
func is_lit(hour: float, day: int) -> bool:
	var evening_day := day - 1 if hour < 12.0 else day  # après minuit : soirée de la veille
	var evening := DayCycle.evening_hour(hour)
	if evening >= light_on_hour(evening_day) and evening < bedtime(evening_day):
		return true
	return early_riser and hour < 12.0 and hour >= rise_hour(day) and hour < rise_until
