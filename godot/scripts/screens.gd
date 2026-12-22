class_name Screens
extends Control
## The pause screen and the settings.

signal back
signal leave
signal resume
signal quit
signal changed

var game: Node
var _title: Label
var _go: Button
var _leave: Button
var _paused := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Ui.look()
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.024, 0.02, 0.72)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var all := Ui.column(Ui.panel(center, Color(Ui.PAPER, 0.98), 32), 24)
	_title = Ui.title(all, "", 36)
	var columns := Ui.row(all, 56)
	var left := Ui.column(columns, 12)
	left.custom_minimum_size.x = 380
	Ui.heading(left, "Game")
	_choice(left, "Graphics", "quality", ["Low", "Medium", "High"])
	_slider(left, "Sharpness", "scale", 0.5, 1.0, 0.05, func(v: float) -> String: return "%d%%" % roundi(v * 100))
	_slider(left, "Mouse speed", "sensitivity", 0.2, 4.0, 0.05, func(v: float) -> String: return "%.2f" % v)
	_slider(left, "Field of view", "fov", 60.0, 100.0, 1.0, func(v: float) -> String: return "%d" % roundi(v))
	_slider(left, "Volume", "volume", 0.0, 1.0, 0.05, func(v: float) -> String: return "%d%%" % roundi(v * 100))
	_choice(left, "On screen", "display", ["Only what you need", "Everything, always"])
	_choice(left, "Frame counter", "frames", ["Shown", "Hidden"])
	_choice(left, "Frame limit", "limit", ["None", "Match the screen"])
	_choice(left, "Window", "window", ["Full screen", "Windowed"])
	var right := Ui.column(columns, 12)
	Ui.heading(right, "Controls")
	var keys := GridContainer.new()
	keys.columns = 4
	keys.add_theme_constant_override("h_separation", 14)
	keys.add_theme_constant_override("v_separation", 7)
	right.add_child(keys)
	for pair: Array in game.CONTROLS:
		var cap := Ui.panel(keys, Color(0.19, 0.2, 0.175), 5)
		cap.size_flags_horizontal = SIZE_FILL
		var l := Ui.label(cap, pair[0], 14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = 84
		Ui.label(keys, pair[1], 15, Ui.DIM).custom_minimum_size.x = 210
	var tips := Ui.label(right, "In the bag, drag things to move them, press R to turn them, and double-click to send them across. Your gun sways, and shots go where the barrel points. Stand still, crouch, or fit a grip and a stock to steady it.", 14, Ui.DIM, true)
	tips.custom_minimum_size.x = 620
	var buttons := Ui.row(all, 10)
	_go = Ui.main_button(buttons, "", func() -> void:
		if _paused:
			resume.emit()
		else:
			back.emit())
	_go.custom_minimum_size.x = 200
	Ui.gap(buttons)
	_leave = Ui.button(buttons, "Give up this raid and lose what you carry", func() -> void: leave.emit())
	Ui.button(buttons, "Quit the game", func() -> void: quit.emit())

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_go.pressed.emit()

func _row(to: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 130
	row.add_child(label)
	to.add_child(row)
	return row

func _slider(to: Control, text: String, key: String, low: float, high: float, step: float, show_as: Callable) -> void:
	var row := _row(to, text)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = game.settings[key]
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	var value := Label.new()
	value.text = show_as.call(s.value)
	value.custom_minimum_size.x = 60
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float) -> void:
		game.settings[key] = v
		value.text = show_as.call(v)
		changed.emit())
	row.add_child(s)
	row.add_child(value)

func _choice(to: Control, text: String, key: String, names: Array) -> void:
	var row := _row(to, text)
	var b := OptionButton.new()
	for n: String in names:
		b.add_item(n)
	b.selected = game.settings[key]
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.item_selected.connect(func(i: int) -> void:
		game.settings[key] = i
		changed.emit())
	row.add_child(b)

func open(title: String, paused := false) -> void:
	_title.text = title.to_upper()
	_go.text = "RESUME" if paused else "BACK"
	_leave.visible = paused
	_paused = paused
	visible = true
