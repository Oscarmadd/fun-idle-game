class_name Ui
## The look of every menu, and short ways to build one.

const PAPER := Color(0.085, 0.09, 0.08, 0.95)
const RAISED := Color(0.125, 0.13, 0.115)
const EDGE := Color(0.3, 0.3, 0.25)
const INK := Hud.INK
const DIM := Color(0.62, 0.6, 0.52)
const GOOD := Color(0.62, 0.74, 0.46)
const BAD := Color(0.86, 0.38, 0.3)
## Pink is for jobs and gold is for the hideout, everywhere.
const JOB := Color(0.95, 0.42, 0.68)
const GOLD := Color(0.88, 0.7, 0.3)

static var _look: Theme

static func flat(color: Color, edge := EDGE, margin := 10.0, line := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(line)
	box.set_content_margin_all(margin)
	return box

static func look() -> Theme:
	if _look != null:
		return _look
	_look = Theme.new()
	_look.default_font_size = 16
	_look.set_color("font_color", "Label", INK)
	_look.set_color("font_disabled_color", "Button", Color(0.5, 0.49, 0.44))
	for type: String in ["Button", "OptionButton"]:
		_look.set_stylebox("normal", type, flat(Color(0.2, 0.21, 0.18), Color(0.5, 0.5, 0.4), 8))
		_look.set_stylebox("hover", type, flat(Color(0.3, 0.32, 0.25), Color(0.7, 0.68, 0.52), 8))
		_look.set_stylebox("pressed", type, flat(Color(0.36, 0.36, 0.25), Color(0.8, 0.76, 0.55), 8))
		_look.set_stylebox("disabled", type, flat(Color(0.12, 0.125, 0.115), Color(0.24, 0.24, 0.21), 8))
		_look.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_look.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	_look.set_icon("unchecked", "CheckBox", _tick(false))
	_look.set_icon("checked", "CheckBox", _tick(true))
	_look.set_stylebox("panel", "PanelContainer", flat(PAPER, EDGE, 14))
	_look.set_stylebox("background", "ProgressBar", flat(Color(0.05, 0.05, 0.045), EDGE, 0))
	_look.set_stylebox("fill", "ProgressBar", flat(Color(0.52, 0.55, 0.36), EDGE, 0, 0))
	return _look

static func label(to: Control, text: String, size := 16, color := INK, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	to.add_child(l)
	return l

static func button(to: Control, text: String, press: Callable, off := false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = off
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(press)
	to.add_child(b)
	return b

static func _tick(on: bool) -> ImageTexture:
	var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.58, 0.56, 0.48))
	image.fill_rect(Rect2i(2, 2, 14, 14), Color(0.09, 0.095, 0.085))
	if on:
		image.fill_rect(Rect2i(4, 4, 10, 10), GOLD)
	return ImageTexture.create_from_image(image)

static func check(to: Control, text: String, on: bool, change: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(change)
	to.add_child(c)
	return c

static func column(to: Control, gap := 8) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	to.add_child(c)
	return c

static func row(to: Control, gap := 8) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	to.add_child(r)
	return r

static func panel(to: Control, color := PAPER, margin := 14.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(color, EDGE, margin))
	to.add_child(p)
	return p

static func gap(to: Control) -> void:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	to.add_child(c)

## A column that scrolls once it gets too long.
static func scroll(to: Control, wide := 0.0) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wide == 0.0 else Control.SIZE_FILL
	s.custom_minimum_size.x = wide
	to.add_child(s)
	var c := column(s)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func bar(to: Control, full: float, wide := 0.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.0
	b.value = full
	b.show_percentage = false
	b.custom_minimum_size = Vector2(wide, 8)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if wide == 0.0:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	to.add_child(b)
	return b

static func picture(to: Control, id: String, size := Vector2(64, 48)) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Data.icon(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = size
	to.add_child(t)
	return t

static func clear(of: Control) -> void:
	for c in of.get_children():
		of.remove_child(c)
		c.queue_free()
