class_name DayTint
extends CanvasModulate
## Teinte générale d'une scène qui suit l'heure (DayCycle) : la couleur de nuit du lieu
## la nuit, dorée à l'aube et au crépuscule, claire le jour.

var night_color := Color.WHITE
var indoor := false  ## Intérieur : le jour n'éclaire qu'à moitié


func _process(_delta: float) -> void:
	color = DayCycle.tint(night_color, indoor)
