class_name CatchPopup
extends CanvasLayer
## Fenêtre de prise après un ferrage réussi : silhouette du poisson aux couleurs de sa rareté,
## nom, rareté, ferrage parfait, « Nouveau ! » pour une première prise, soin s'il est mangé cru.
## Espace, Échap ou un clic la ferment.
## Utilisation : var popup := CatchPopup.new(); popup.fish = data; add_child(popup); await popup.closed

signal closed

const INPUT_DELAY := 0.3  ## L'appui qui a ferré ne ferme pas la fenêtre
const ICON_SCALE := 3.0

var fish: FishData
var first := false  ## Première prise de cette espèce
var perfect := false  ## Ferrage parfait

var _opened_ms := 0


func _ready() -> void:
	layer = 45
	_opened_ms = Time.get_ticks_msec()
	var root := Control.new()
	root.theme = UiTheme.get_theme()
	root.size = Vector2(640, 360)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(260, 0)
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	row.add_child(icon(fish, ICON_SCALE))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	row.add_child(box)
	box.add_child(UiTheme.label(tr("FISH_CAUGHT"), UiTheme.GOLD))
	box.add_child(UiTheme.label(tr(fish.display_name), fish.rarity_color(), 14))
	box.add_child(UiTheme.label(tr(CardData.RARITY_NAMES[fish.rarity]), fish.rarity_color(), 9))
	if perfect:
		box.add_child(UiTheme.label(tr("FISH_PERFECT"), UiTheme.GOLD, 9))
	box.add_child(UiTheme.label(tr("FISH_RAW_HEAL").format({"hp": fish.heal_amount}), UiTheme.DIM, 9))
	if first:
		box.add_child(UiTheme.label(tr("FISH_NEW"), UiTheme.GOLD, 9))
	box.add_child(UiTheme.label(tr("FISH_POPUP_HINT"), UiTheme.DIM, 8))
	await get_tree().process_frame
	panel.position = Vector2((640 - panel.size.x) * 0.5, 220 - panel.size.y * 0.5)
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.6, 0.6)
	panel.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(panel, "scale", Vector2.ONE, 0.25)


## Icône d'un poisson : la 1re image de sa silhouette, aux couleurs de sa rareté (ou sombre
## pour une espèce pas encore pêchée).
static func icon(data: FishData, scale_factor := 2.0, known := true) -> TextureRect:
	var tag := data.swim_tag()
	var size := AsepriteSheet.frame_size(Fish.FOLDER, tag)
	var atlas := AtlasTexture.new()
	atlas.atlas = AsepriteSheet.strip(Fish.FOLDER, tag)
	atlas.region = Rect2(Vector2.ZERO, size)
	var rect := TextureRect.new()
	rect.texture = atlas
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = size * scale_factor
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.modulate = data.rarity_color().lightened(0.15) if known else Color(0.12, 0.14, 0.2)
	return rect


func _unhandled_input(event: InputEvent) -> void:
	if Time.get_ticks_msec() - _opened_ms < INPUT_DELAY * 1000.0:
		return
	var click: bool = event is InputEventMouseButton and event.pressed
	if click or event.is_action_pressed("confirm") or event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
		queue_free()
