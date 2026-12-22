class_name Screens
extends Control
## The start, pause and results screens.

signal play
signal resume
signal quit
signal changed

var game: Node
var _title := Label.new()
var _sub := Label.new()
var _body := Label.new()
var _go := Button.new()
var _quit := Button.new()
var _paused := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var look := Theme.new()
	look.default_font_size = 18
	look.set_color("font_color", "Label", Hud.INK)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = { normal = Color(0.2, 0.21, 0.18), hover = Color(0.3, 0.32, 0.25), pressed = Color(0.15, 0.16, 0.13), focus = Color(0, 0, 0, 0) }[state]
		box.border_color = Color(0.5, 0.5, 0.4)
		box.set_border_width_all(1)
		box.set_content_margin_all(10)
		look.set_stylebox(state, "Button", box)
	theme = look
	var back := ColorRect.new()
	back.color = Color(0.03, 0.035, 0.03, 0.62)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(0.085, 0.09, 0.08, 0.94)
	paper.border_color = Color(0.3, 0.3, 0.25)
	paper.set_border_width_all(1)
	paper.set_content_margin_all(34)
	panel.add_theme_stylebox_override("panel", paper)
	center.add_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 56)
	panel.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 430
	left.add_theme_constant_override("separation", 14)
	columns.add_child(left)
	_title.add_theme_font_size_override("font_size", 44)
	left.add_child(_title)
	_sub.add_theme_color_override("font_color", Color(0.62, 0.6, 0.52))
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_sub)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(_body)
	_go.pressed.connect(func() -> void:
		if _paused:
			resume.emit()
		else:
			play.emit())
	left.add_child(_go)
	_quit.text = "Quit"
	_quit.pressed.connect(func() -> void: quit.emit())
	left.add_child(_quit)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 360
	right.add_theme_constant_override("separation", 10)
	columns.add_child(right)
	_heading(right, "Settings")
	_choice(right, "Graphics", "quality", ["Low", "Medium", "High"])
	_slider(right, "Sharpness", "scale", 0.5, 1.0, 0.05, func(v: float) -> String: return "%d%%" % roundi(v * 100))
	_slider(right, "Mouse speed", "sensitivity", 0.2, 4.0, 0.05, func(v: float) -> String: return "%.2f" % v)
	_slider(right, "Field of view", "fov", 60.0, 100.0, 1.0, func(v: float) -> String: return "%d" % roundi(v))
	_slider(right, "Volume", "volume", 0.0, 1.0, 0.05, func(v: float) -> String: return "%d%%" % roundi(v * 100))
	_choice(right, "Frame limit", "limit", ["None", "Match the screen"])
	_choice(right, "Window", "window", ["Full screen", "Windowed"])

func _heading(to: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 24)
	to.add_child(label)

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

func open(title: String, sub: String, body: String, button: String, paused := false) -> void:
	_title.text = title
	_sub.text = sub
	_body.text = body
	_go.text = button
	_paused = paused
	visible = true
	_go.grab_focus()
