class_name Ui
## The look of every menu, and short ways to build one.

const BACK := Color(0.043, 0.047, 0.043)
const PAPER := Color(0.071, 0.077, 0.07, 0.94)
const RAISED := Color(0.112, 0.12, 0.108)
const HOVER := Color(0.16, 0.17, 0.15)
const EDGE := Color(0.19, 0.2, 0.175)
const INK := Color(0.93, 0.92, 0.86)
const DIM := Color(0.63, 0.63, 0.56)
const GOOD := Color(0.6, 0.75, 0.45)
const BAD := Color(0.88, 0.42, 0.33)
## The one color for "you are here" and "press this".
const ACCENT := Color(0.85, 0.77, 0.55)
## Pink is for jobs and gold is for the hideout, everywhere.
const JOB := Color(0.95, 0.42, 0.68)
const GOLD := Color(0.88, 0.7, 0.3)

static var _look: Theme
static var _fonts := {}

static func font(heavy := false) -> Font:
	return load("res://fonts/Inter-SemiBold.otf" if heavy else "res://fonts/Inter-Medium.otf")

## Heavier, for titles. `open` puts more air between the letters, which only small capitals need.
static func title_font(open := 0) -> Font:
	if not _fonts.has(open):
		var f := FontVariation.new()
		f.base_font = load("res://fonts/InterDisplay-Bold.otf") if open == 0 else font(true)
		f.spacing_glyph = open
		_fonts[open] = f
	return _fonts[open]

static func flat(color: Color, edge := EDGE, margin := 10.0, line := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(line)
	box.set_content_margin_all(margin)
	box.set_corner_radius_all(2)
	return box

static func _wide(color: Color, edge := EDGE, line := 0) -> StyleBoxFlat:
	var box := flat(color, edge, 8, line)
	box.content_margin_left = 14
	box.content_margin_right = 14
	return box

static func look() -> Theme:
	if _look != null:
		return _look
	_look = Theme.new()
	_look.default_font = font()
	_look.default_font_size = 16
	# Signs in the world and anything without a theme use it too.
	ThemeDB.fallback_font = font(true)
	_look.set_color("font_color", "Label", INK)
	for type: String in ["Button", "OptionButton"]:
		_look.set_color("font_color", type, INK)
		_look.set_color("font_hover_color", type, Color.WHITE)
		_look.set_color("font_disabled_color", type, Color(0.43, 0.43, 0.39))
		_look.set_stylebox("normal", type, _wide(Color(0.175, 0.185, 0.165)))
		_look.set_stylebox("hover", type, _wide(Color(0.26, 0.27, 0.235)))
		_look.set_stylebox("pressed", type, _wide(Color(0.31, 0.31, 0.25)))
		_look.set_stylebox("disabled", type, _wide(Color(0.1, 0.106, 0.097)))
		_look.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_look.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	_look.set_icon("unchecked", "CheckBox", _tick(false))
	_look.set_icon("checked", "CheckBox", _tick(true))
	_look.set_constant("h_separation", "CheckBox", 10)
	_look.set_stylebox("panel", "PanelContainer", flat(PAPER, EDGE, 16))
	_look.set_stylebox("panel", "PopupMenu", flat(Color(0.12, 0.128, 0.115), Color(0.3, 0.31, 0.27), 8, 1))
	_look.set_stylebox("hover", "PopupMenu", flat(Color(0.26, 0.27, 0.235), EDGE, 4))
	_look.set_stylebox("panel", "TooltipPanel", flat(Color(0.12, 0.128, 0.115), Color(0.3, 0.31, 0.27), 8, 1))
	_look.set_stylebox("normal", "LineEdit", flat(Color(0.05, 0.054, 0.05), Color(0.3, 0.31, 0.27), 7, 1))
	_look.set_stylebox("background", "ProgressBar", flat(Color(1, 1, 1, 0.08), EDGE, 0))
	_look.set_stylebox("fill", "ProgressBar", flat(ACCENT, EDGE, 0))
	# Scroll bars: a thin line that lights up under the mouse.
	var rail := flat(Color(1, 1, 1, 0.04), EDGE, 3)
	_look.set_stylebox("scroll", "VScrollBar", rail)
	_look.set_stylebox("grabber", "VScrollBar", flat(Color(1, 1, 1, 0.22), EDGE, 3))
	_look.set_stylebox("grabber_highlight", "VScrollBar", flat(Color(ACCENT, 0.7), EDGE, 3))
	_look.set_stylebox("grabber_pressed", "VScrollBar", flat(ACCENT, EDGE, 3))
	var groove := flat(Color(1, 1, 1, 0.12), EDGE, 2)
	_look.set_stylebox("slider", "HSlider", groove)
	_look.set_stylebox("grabber_area", "HSlider", flat(Color(ACCENT, 0.75), EDGE, 2))
	_look.set_stylebox("grabber_area_highlight", "HSlider", flat(ACCENT, EDGE, 2))
	var knob := Image.create(10, 18, false, Image.FORMAT_RGBA8)
	knob.fill(INK)
	for state: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_look.set_icon(state, "HSlider", ImageTexture.create_from_image(knob))
	return _look

## A large title.
static func title(to: Control, text: String, size := 26, color := INK) -> Label:
	var l := label(to, text, size, color)
	l.add_theme_font_override("font", title_font())
	return l

## The small heading over a group of things.
static func heading(to: Control, text: String, color := DIM) -> Label:
	var l := label(to, text.to_upper(), 12, color)
	l.add_theme_font_override("font", title_font(1))
	return l

## The one button on a page that moves things along.
static func main_button(to: Control, text: String, press: Callable, off := false, size := 20) -> Button:
	var b := button(to, text, press, off)
	b.add_theme_font_override("font", title_font())
	b.add_theme_font_size_override("font_size", size)
	for state: Array in [["normal", ACCENT], ["hover", ACCENT.lightened(0.3)], ["pressed", ACCENT.darkened(0.15)]]:
		b.add_theme_stylebox_override(state[0], _wide(state[1]))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, Color(0.09, 0.085, 0.06))
	return b

## One of several choices, where the current one stands out.
static func choice(to: Control, text: String, on: bool, press: Callable) -> Button:
	var b := button(to, text, press)
	if on:
		for state: String in ["normal", "hover", "pressed"]:
			var box := _wide(Color(ACCENT, 0.2), ACCENT)
			box.border_width_bottom = 2
			b.add_theme_stylebox_override(state, box)
		b.add_theme_color_override("font_color", ACCENT.lightened(0.35))
	else:
		b.add_theme_color_override("font_color", DIM)
	return b

## A row in a list you pick from, with a bar down its left side when it is the one shown.
static func pick(to: Control, on: bool, press: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	var plain := flat(RAISED, ACCENT, 11)
	var over := flat(HOVER, ACCENT, 11)
	var chosen := flat(Color(0.2, 0.2, 0.165), ACCENT, 11)
	chosen.border_width_left = 3
	card.add_theme_stylebox_override("panel", chosen if on else plain)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			card.accept_event()
			press.call())
	if not on:
		card.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", over))
		card.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", plain))
	to.add_child(card)
	return card

## Small squares, `on` of them filled.
static func pips(to: Control, on: int, all: int, color := ACCENT) -> void:
	var line := row(to, 3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in all:
		var one := ColorRect.new()
		one.custom_minimum_size = Vector2(12, 5)
		one.color = color if i < on else Color(1, 1, 1, 0.12)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(one)

## A number with what it counts underneath.
static func number(to: Control, value: String, what: String, color := INK) -> void:
	var c := column(panel(to, RAISED, 14), 1)
	c.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title(c, value, 28, color)
	label(c, what, 14, DIM)

static func label(to: Control, text: String, size := 16, color := INK, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if size >= 18:
		l.add_theme_font_override("font", font(true))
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
	if not off:
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	to.add_child(b)
	return b

static func _tick(on: bool) -> ImageTexture:
	var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.58, 0.56, 0.48))
	image.fill_rect(Rect2i(2, 2, 14, 14), Color(0.09, 0.095, 0.085))
	if on:
		image.fill_rect(Rect2i(4, 4, 10, 10), ACCENT)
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

static func panel(to: Control, color := PAPER, margin := 16.0) -> PanelContainer:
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
	b.custom_minimum_size = Vector2(wide, 6)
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
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	to.add_child(t)
	return t

## Everything behind it out of focus and darker. Put it first in a screen that covers the view.
static func blurred(light: float, soft := 1.0) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = Looks.from_code("
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float light = 0.4;
uniform float soft = 1.0;
void fragment() {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.4;
		sum += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * sqrt(float(i) + 0.5) * vec2(0.0034, 0.006) * soft, 3.5 * soft).rgb;
	}
	sum /= 12.0;
	sum = mix(sum, vec3(dot(sum, vec3(0.3, 0.55, 0.15))), 0.35);
	COLOR = vec4(sum * light * (1.15 - 0.6 * length(UV - 0.5)), 1.0);
}")
	r.material.set_shader_parameter("light", light)
	r.material.set_shader_parameter("soft", soft)
	return r

static func clear(of: Control) -> void:
	for c in of.get_children():
		of.remove_child(c)
		c.queue_free()
