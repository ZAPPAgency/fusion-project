class_name TimeDebugPanel
extends CanvasLayer
## Panneau de test de l'heure (F6, voir DayCycle) : curseur de 0 à 24 h et vitesse du temps
## (pause, x1, x10, x60), pour vérifier les passages jour → soir → nuit sans attendre.
## Ne prend jamais le focus : le clavier continue de piloter le héros.

const SPEEDS: Array[float] = [0.0, 1.0, 10.0, 60.0]

var _slider: HSlider
var _clock: Label
var _speed_buttons: Array[Button] = []


func _ready() -> void:
	layer = 80
	var panel := PanelContainer.new()
	panel.theme = UiTheme.get_theme()
	panel.position = Vector2(6, 26)
	panel.custom_minimum_size = Vector2(210, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	header.add_child(UiTheme.label(tr("TIME_DEBUG_TITLE"), UiTheme.GOLD))
	_clock = UiTheme.label("")
	_clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(_clock)

	_slider = HSlider.new()
	_slider.min_value = 0.0
	_slider.max_value = 24.0
	_slider.step = 0.05
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.custom_minimum_size = Vector2(0, 12)
	_slider.value_changed.connect(_on_slider)
	column.add_child(_slider)

	var speeds := HBoxContainer.new()
	column.add_child(speeds)
	for speed in SPEEDS:
		var text := tr("TIME_DEBUG_PAUSE") if speed == 0.0 else "x%d" % int(speed)
		var button := UiTheme.button(text, _set_speed.bind(speed))
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.add_theme_color_override("font_pressed_color", UiTheme.GOLD)  # vitesse en cours
		speeds.add_child(button)
		_speed_buttons.append(button)
	column.add_child(UiTheme.label(tr("TIME_DEBUG_HINT"), UiTheme.DIM, 8))
	_refresh()


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	_slider.set_value_no_signal(DayCycle.hour)
	var minutes := int(DayCycle.hour * 60.0)
	_clock.text = tr("TIME_DEBUG_CLOCK").format({"time": "%02d:%02d" % [minutes / 60, minutes % 60], "day": DayCycle.day + 1})
	for i in SPEEDS.size():
		_speed_buttons[i].set_pressed_no_signal(is_equal_approx(DayCycle.time_scale, SPEEDS[i]))


func _on_slider(value: float) -> void:
	DayCycle.set_hour(value)


func _set_speed(speed: float) -> void:
	DayCycle.time_scale = speed
	_refresh()
