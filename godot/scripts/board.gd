class_name Board
extends Node
## Gear you can pick up and move with the mouse: the grids, the worn slots, and the details of whatever is selected.
## The stash and the bag in a raid both use one. Put its views wherever they belong on the screen.

signal changed
signal said(text: String)

const CELL := 44.0
const PARTS := { sight = "Sight", muzzle = "Muzzle", magazine = "Magazine", grip = "Foregrip", stock = "Stock" }

## Whose gear it is: the Profile between raids, or the Haul during one.
var whose: Object
var profile: Profile
## Double-click or Ctrl+click runs this with the item's uid, and it returns what went wrong.
var quick := Callable()
## Letting go outside every grid runs this with the item. Leave it out where nothing can be dropped.
var drop := Callable()
## Adds buttons under the details of the selected item.
var more := Callable()
## New kinds of thing take a while to work out in a raid.
var slow := true
var selected := 0
## The kind being examined, and how far along it is.
var studying := {}
## The hidden item being turned up: { uid, part }.
var turning := {}
var views: Array[View] = []
var held := {}
var _details: VBoxContainer
var _window: PanelContainer
var _roll: ScrollContainer
var _wide := 340.0
var _shown := 0
var _ghost := Ghost.new()

func _ready() -> void:
	_ghost.board = self
	_ghost.z_index = 50
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.top_level = true
	get_parent().add_child.call_deferred(_ghost)

func _exit_tree() -> void:
	_ghost.queue_free()

func grid_view(to: Control, place: String) -> View:
	return _view(to, place, false)

func slot_view(to: Control, slot: String, size: Vector2) -> View:
	var v := _view(to, slot, true)
	v.custom_minimum_size = size
	return v

func _view(to: Control, place: String, worn: bool) -> View:
	var v := View.new()
	v.board = self
	v.place = place
	v.worn = worn
	to.add_child(v)
	views.append(v)
	v.tree_exiting.connect(func() -> void: views.erase(v))
	return v

## Everything worn: the outline with its slots, and the two guns. `of` is the body to report on.
func worn(to: Control, tall: float, of: Body = null) -> void:
	to.add_child(Outfit.new(self, tall, of))
	for pair: Array in [["gun", "Main gun  [1]"], ["second", "Second gun  [2]"]]:
		slot_view(to, pair[0], Vector2(Outfit.WIDE, 80)).caption = pair[1]

## Everything carried: pockets and pouch side by side, and the backpack under them.
func carried(to: Control) -> void:
	var small := Ui.row(to, 16)
	for pair: Array in [["pockets", "Pockets"], ["pouch", "Pouch, kept if you die"]]:
		_carried(Ui.column(small, 4), pair[0], pair[1])
	_carried(to, "pack", "Backpack")

func _carried(to: Control, place: String, text: String) -> void:
	var l := Ui.label(to, text, 13, Ui.DIM)
	var v := grid_view(to, place)
	v.title = l
	v.refresh()

func knows(id: String) -> bool:
	return profile.knows(id)

func item_of(uid: int) -> Dictionary:
	var found := Carry.find(whose, uid)
	return found.get("item", {})

func refresh() -> void:
	for v in views:
		v.refresh()
	show_details()

## Runs a change, says what went wrong, and redraws.
func act(wrong: String) -> void:
	if wrong != "":
		said.emit(wrong)
	else:
		changed.emit()
	refresh()

func select(uid: int) -> void:
	selected = uid
	var item := item_of(uid)
	if not item.is_empty() and not knows(item.id):
		study(item.id)
	refresh()

func study(id: String) -> void:
	if not slow:
		_learn(id)
	elif studying.get("id", "") != id:
		studying = { id = id, part = 0.0 }

func _learn(id: String) -> void:
	studying = {}
	var gain := profile.examine(id)
	if gain > 0:
		said.emit("Identified: %s   +%d experience" % [Data.name_of(id), roundi(gain * profile.effects().xpGain)])
	refresh()

func _process(dt: float) -> void:
	if not studying.is_empty():
		studying.part += dt / (float(Tune.EXAMINE[Data.items[studying.id].rarity]) * profile.effects().searchSpeed)
		if studying.part >= 1.0:
			_learn(studying.id)
	if not studying.is_empty() or not turning.is_empty():
		for v in views:
			v.queue_redraw()

# ---- Dragging -------------------------------------------------------------

func press(view: View, item: Dictionary, at: Vector2, twice: bool, fast: bool) -> void:
	if item.get("hid", false):
		return
	if (twice or fast) and quick.is_valid():
		held = {}
		if view.gun != 0:
			act(Carry.detach(whose, view.gun, view.place))
		elif knows(item.id) or not view.worn:
			act(quick.call(item.uid))
		return
	held = { gun = view.gun, slot = view.place, item = item, rot = item.rot, off = at, start = view.get_global_mouse_position(), moving = false, worn = view.worn }

func _input(event: InputEvent) -> void:
	if held.is_empty():
		return
	if event is InputEventMouseMotion:
		if not held.moving and _ghost.get_global_mouse_position().distance_to(held.start) > 6.0:
			held.moving = true
			if held.worn:
				var s := Carry.size_of(held.item, false)
				held.rot = false
				held.off = Vector2(s) * CELL * 0.5
		_ghost.queue_redraw()
		for v in views:
			v.queue_redraw()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_R and held.moving:
		held.rot = not held.rot
		held.off = Vector2(held.off.y, held.off.x)
		_ghost.queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var was := held
		held = {}
		_ghost.queue_redraw()
		if was.moving:
			_let_go(was)
		elif was.gun == 0:
			select(was.item.uid)

func over() -> View:
	var at := _ghost.get_global_mouse_position()
	for v in views:
		if v.is_visible_in_tree() and v.seen().has_point(at):
			return v
	return null

func _let_go(was: Dictionary) -> void:
	var v := over()
	var uid: int = was.item.uid
	if was.gun != 0:
		_pull_off(was, v)
		return
	if v == null:
		if drop.is_valid() and not _on_panel():
			act(drop.call(was.item))
		else:
			refresh()
		return
	if v.gun != 0:
		if not knows(was.item.id):
			said.emit("Work out what it is first.")
			study(was.item.id)
		elif Data.kind(was.item.id) != "mod" or Data.all.mods[was.item.id].slot != v.place:
			said.emit("That doesn't go there.")
			refresh()
		else:
			act(Carry.attach(whose, uid, v.gun))
		return
	if v.worn:
		if not knows(was.item.id):
			said.emit("Work out what it is first.")
			study(was.item.id)
		elif Data.kind(was.item.id) == "mod" and v.item() != {} and v.place in Carry.GUNS:
			act(Carry.attach(whose, uid, v.item().uid))
		else:
			act(Carry.equip(whose, uid, v.place))
		return
	var at := v.cell_for(was)
	var under := Carry.item_at(v.grid(), int((v.get_local_mouse_position() / CELL).x), int((v.get_local_mouse_position() / CELL).y))
	if not under.is_empty() and Data.kind(under.id) == "gun" and Data.kind(was.item.id) == "mod" and knows(was.item.id):
		act(Carry.attach(whose, uid, under.uid))
	else:
		act(Carry.move(whose, uid, v.place, at, was.rot))

## An attachment dragged off its gun: into a grid, onto the ground, or back where it was.
func _pull_off(was: Dictionary, v: View) -> void:
	if v == null:
		if not drop.is_valid() or _on_panel():
			refresh()
			return
		var gun := item_of(was.gun)
		var loose := Data.make(was.item.id)
		gun.mods.erase(was.slot)
		act(drop.call(loose))
	elif v.worn:
		refresh()
	else:
		act(Carry.detach(whose, was.gun, was.slot, v.place, v.cell_for(was), was.rot))

## Whether the mouse is over a window rather than the world behind it.
func _on_panel() -> bool:
	var c := _ghost.get_viewport().gui_get_hovered_control()
	while c != null:
		if c.mouse_filter == Control.MOUSE_FILTER_STOP:
			return true
		c = c.get_parent() as Control
	return false

# ---- Details --------------------------------------------------------------

func details(to: Control) -> void:
	_details = Ui.column(to, 7)
	_details.custom_minimum_size.x = 290

## Shows the details in a window that is only there while something is selected.
func window(to: PanelContainer, wide: float) -> void:
	_window = to
	_wide = wide
	var all := Ui.column(to, 10)
	var line := Ui.row(all)
	Ui.heading(line, "Inspect").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.gap(line)
	Ui.button(line, "Close", func() -> void: select(0))
	_roll = ScrollContainer.new()
	_roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	all.add_child(_roll)
	details(_roll)
	_details.custom_minimum_size.x = wide

## Makes the window as tall as what it says, up to most of the screen.
func _fit() -> void:
	await get_tree().process_frame
	if is_instance_valid(_roll):
		_roll.custom_minimum_size = Vector2(_wide + 10, minf(_details.get_combined_minimum_size().y, 790))
		_window.reset_size()

## The gun as it is fitted out, with a slot for every attachment. Each comes off by itself.
func _fittings(to: Control, item: Dictionary, wide: float) -> void:
	Ui.heading(to, "Attachments")
	var picture := CenterContainer.new()
	to.add_child(picture)
	picture.add_child(GunView.new(item, Vector2(minf(wide, 560), minf(wide, 560) * 0.32)))
	var many := HFlowContainer.new()
	many.add_theme_constant_override("h_separation", 8)
	many.add_theme_constant_override("v_separation", 12)
	to.add_child(many)
	var names: Array = PARTS.keys().filter(func(slot: String) -> bool: return Data.all.mods.keys().any(func(id: String) -> bool: return Data.all.mods[id].get("slot", "") == slot and Data.takes(item.id, id)))
	var cell := minf(124, floorf((wide - 16) / 3))
	for slot: String in names:
		var one := Ui.column(many, 4)
		one.custom_minimum_size.x = cell
		Ui.label(one, PARTS[slot], 13, Ui.DIM)
		var v := slot_view(one, slot, Vector2(cell, cell * 0.62))
		v.gun = item.uid
		var on: String = item.mods.get(slot, "")
		v.tooltip_text = Data.items[on].use if on != "" and knows(on) else ""
		var b := Ui.button(one, "Take off", func() -> void: act(Carry.detach(whose, item.uid, slot)), on == "")
		b.modulate.a = 0.0 if on == "" else 1.0
		b.add_theme_font_size_override("font_size", 14)
	# Whatever is lying around that would go on it.
	var spare := {}
	for g: Dictionary in whose.grids().values():
		for i: Dictionary in g.items:
			if Data.kind(i.id) == "mod" and knows(i.id) and not i.get("hid", false) and Data.takes(item.id, i.id) and item.mods.get(Data.all.mods[i.id].slot, "") != i.id:
				spare[i.id] = i
	if spare.is_empty():
		return
	Ui.label(to, "You have these that fit", 13, Ui.DIM)
	var fits := HFlowContainer.new()
	to.add_child(fits)
	for id: String in spare:
		var b := Ui.button(fits, "Fit " + Data.name_of(id).to_lower(), func() -> void: act(Carry.attach(whose, spare[id].uid, item.uid)))
		b.tooltip_text = Data.items[id].use
		b.add_theme_font_size_override("font_size", 14)

func show_details() -> void:
	if _details == null:
		return
	Ui.clear(_details)
	var item := item_of(selected)
	var fitted: bool = item.has("mods") and not item.get("hid", false) and knows(item.id)
	if _window != null:
		_window.visible = not item.is_empty() and not item.get("hid", false)
		_fit()
	if item.is_empty() or item.get("hid", false):
		Ui.label(_details, "Drag things to move them, and press R to turn them.\n\nDouble-click to send something across quickly.\n\nClick something new to work out what it is.", 14, Ui.DIM, true)
		return
	if not knows(item.id):
		Ui.label(_details, "Unknown item", 22)
		Ui.label(_details, "You have never seen one of these. Look it over to find out what it is.", 15, Ui.DIM, true)
		Ui.button(_details, "Examine", study.bind(item.id))
		return
	var info: Dictionary = Data.items[item.id]
	Ui.title(_details, info.name, 24, ink_for(item.id)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ui.label(_details, "%s   %s" % [Data.all.rarities[info.rarity].name, Data.all.kinds[info.kind]], 14, Ui.DIM)
	if fitted:
		_fittings(_details, item, _wide)
	else:
		Ui.picture(_details, item.id, Vector2(290, 90))
	Ui.label(_details, info.about, 15, Ui.INK, true)
	for line in facts(item):
		Ui.label(_details, line, 14, Ui.DIM, true)
	if info.use != "" and info.kind != "gun":
		Ui.label(_details, info.use, 14, Ui.GOOD, true)
	var jobs := profile.open_jobs().filter(func(t: Dictionary) -> bool: return t.goal.get("items", {}).has(item.id))
	for t: Dictionary in jobs:
		Ui.label(_details, "Wanted for the job: %s" % t.name, 14, Ui.JOB, true)
	if jobs.is_empty() and profile.wants(item.id) > 0:
		Ui.label(_details, "The hideout needs %d more" % profile.wants(item.id), 14, Ui.GOLD, true)
	Ui.label(_details, "Worth %s" % Data.cash(Data.value(item)), 15)
	var found := Carry.find(whose, item.uid)
	if info.kind in Carry.SLOTS and (found.slot == "" or info.kind == "gun"):
		var to := "Equip" if found.slot == "" else "Swap main and second"
		Ui.button(_details, to, func() -> void: act(Carry.equip(whose, item.uid, "" if found.slot == "" else ("second" if found.slot == "gun" else "gun"))))
	if info.kind == "mod":
		for slot: String in Carry.GUNS:
			var gun: Variant = whose.kit[slot]
			if gun != null:
				Ui.button(_details, "Fit to the %s" % Data.name_of(gun.id), func() -> void: act(Carry.attach(whose, item.uid, gun.uid)))
	if more.is_valid():
		more.call(_details, item, found)

static func ink_for(id: String) -> Color:
	return Data.rarity(id).lightened(0.15)

static func facts(item: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if item.has("mods"):
		var s := Data.gun_stats(item)
		var pellets := " x %d" % s.pellets if s.pellets > 1 else ""
		out.append("Damage %d%s, beats class %d armor" % [roundi(s.damage), pellets, s.pen])
		out.append("%d rounds, %s, %d a minute" % [s.mag, "automatic" if item.id in Data.all.auto else "one shot a click", roundi(s.rate * 60)])
		out.append("Takes %s, %d %s loaded" % [Data.name_of(Data.caliber(item) + "_std").to_lower(), item.loaded.n, Data.all.ammo[item.loaded.type].name.to_lower()])
	if item.has("points"):
		var full := Data.full_points(item.id)
		var table: Dictionary = Body.ARMORS if Body.ARMORS.has(item.id) else Body.HELMETS
		out.append("Class %d, %d of %d left" % [table[item.id].grade, ceili(item.points), full])
	if item.has("uses"):
		out.append("%d uses left" % item.uses)
	if item.has("count"):
		out.append("%d of %d" % [item.count, Data.items[item.id].stack])
	if Data.all.packs.has(item.id):
		out.append("Holds %d by %d" % [Data.all.packs[item.id].w, Data.all.packs[item.id].h])
	return out

# ---- Drawing --------------------------------------------------------------

## Draws an item into `r`, turned if it lies that way.
func paint(on: Control, item: Dictionary, r: Rect2, rot: bool, solid := true) -> void:
	var font := Ui.font(true)
	if item.get("hid", false):
		on.draw_rect(r.grow(-1), Color(0.05, 0.052, 0.048))
		on.draw_rect(r.grow(-1), Color(0.2, 0.2, 0.17), false, 1.0)
		if turning.get("uid", 0) == item.uid:
			on.draw_arc(r.get_center(), 11, -PI / 2, -PI / 2 + TAU * turning.part, 24, Ui.INK, 3.0)
		else:
			on.draw_arc(r.get_center(), 7, 0, TAU, 16, Color(1, 1, 1, 0.08), 2.0)
		return
	var known := knows(item.id)
	var tint := Data.rarity(item.id) if known else Color(0.45, 0.45, 0.42)
	if solid:
		on.draw_rect(r.grow(-1), Color(tint.r * 0.22, tint.g * 0.22, tint.b * 0.22, 0.95))
	on.draw_rect(r.grow(-1), Color(tint, 0.75 if item.uid != selected else 1.0), false, 1.0 if item.uid != selected else 2.5)
	var icon := Data.icon(item.id)
	var s := icon.get_size()
	var room := r.size - Vector2(6, 6)
	var k := minf(room.x / (s.y if rot else s.x), room.y / (s.x if rot else s.y))
	on.draw_set_transform(r.get_center() + Vector2(0, 5 if known and r.size.x > CELL * 1.5 and r.size.y > CELL * 1.2 else 0), PI / 2 if rot else 0.0, Vector2.ONE * k)
	# An unknown thing is only an outline.
	on.draw_texture(icon, -s / 2, Color.WHITE if known else Color(0.0, 0.0, 0.0, 0.85))
	on.draw_set_transform(Vector2.ZERO)
	var low := r.end - Vector2(5, 5)
	if not known:
		if studying.get("id", "") == item.id:
			on.draw_arc(r.get_center(), 11, -PI / 2, -PI / 2 + TAU * studying.part, 24, Ui.GOLD, 3.5)
		else:
			on.draw_string_outline(font, r.get_center() + Vector2(-6, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color.BLACK)
			on.draw_string(font, r.get_center() + Vector2(-6, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Ui.INK)
		return
	var text := ""
	if item.has("count"):
		text = str(item.count)
	elif item.has("loaded"):
		text = "%d" % item.loaded.n
	elif item.has("uses"):
		text = "%dx" % item.uses
	if text != "":
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		on.draw_string_outline(font, low - Vector2(wide, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
		on.draw_string(font, low - Vector2(wide, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.INK)
	if item.has("points"):
		var share: float = item.points / Data.full_points(item.id)
		on.draw_rect(Rect2(r.position.x + 4, r.end.y - 7, (r.size.x - 8) * share, 3), Color(0.45, 0.62, 0.78))
	for i in item.get("mods", {}).size():
		on.draw_rect(Rect2(r.position + Vector2(5 + i * 8, r.size.y - 11), Vector2(5, 5)), Ui.GOLD)
	# Its name, where there is room for one.
	if r.size.x > CELL * 1.5:
		var short: String = Data.name_of(item.id).get_slice(" (", 0)
		on.draw_string_outline(font, r.position + Vector2(5, 14), short, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18, 11, 3, Color(0, 0, 0, 0.7))
		on.draw_string(font, r.position + Vector2(5, 14), short, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18, 11, Color(0.8, 0.8, 0.74))
	var color := Ui.JOB if profile.job_wants(item.id) else (Ui.GOLD if profile.wants(item.id) > 0 else Color.TRANSPARENT)
	if color.a > 0.0:
		var c := Vector2(r.end.x - 1, r.position.y + 1)
		on.draw_colored_polygon(PackedVector2Array([c, c + Vector2(-13, 0), c + Vector2(0, 13)]), color)

## One grid, or one worn slot.
class View extends Control:
	var board: Board
	var place := ""
	var worn := false
	## Set on a slot for an attachment: the uid of the gun it is part of.
	var gun := 0
	## What goes in it, written in the corner of an empty slot.
	var caption := ""
	## A label that hides along with an empty grid.
	var title: Label

	func grid() -> Dictionary:
		return board.whose.grids().get(place, {})

	func item() -> Dictionary:
		if gun != 0:
			var on: String = board.item_of(gun).get("mods", {}).get(place, "")
			return { id = on, uid = -1, x = 0, y = 0, rot = false } if on != "" else {}
		var it: Variant = board.whose.kit.get(place)
		return it if it != null else {}

	func refresh() -> void:
		if not worn:
			var g := grid()
			visible = not g.is_empty() and g.w > 0
			if visible:
				custom_minimum_size = Vector2(g.w, g.h) * CELL
			size_flags_horizontal = SIZE_SHRINK_BEGIN
			size_flags_vertical = SIZE_SHRINK_BEGIN
			if title != null:
				title.visible = visible
		queue_redraw()

	## The part of it that a scrolling window lets through.
	func seen() -> Rect2:
		var r := get_global_rect()
		var up := get_parent()
		while up is Control:
			if up is ScrollContainer:
				r = r.intersection(up.get_global_rect())
			up = up.get_parent()
		return r

	func cell_for(was: Dictionary) -> Vector2i:
		var p: Vector2 = (get_local_mouse_position() - was.off) / CELL
		var s := Carry.size_of(was.item, was.rot)
		var g := grid()
		return Vector2i(clampi(roundi(p.x), 0, maxi(0, g.w - s.x)), clampi(roundi(p.y), 0, maxi(0, g.h - s.y)))

	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
			return
		var it := item() if worn else Carry.item_at(grid(), int(event.position.x / CELL), int(event.position.y / CELL))
		if it.is_empty():
			return
		accept_event()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			board.select(it.uid)
			return
		var corner := Vector2.ZERO if worn else Vector2(it.x, it.y) * CELL
		board.press(self, it, event.position - corner, event.double_click, event.ctrl_pressed)

	func _draw() -> void:
		var held: Dictionary = board.held
		var moving: bool = not held.is_empty() and held.moving
		if worn:
			var r := Rect2(Vector2.ZERO, size)
			var fits: bool = moving and (Data.kind(held.item.id) == "mod" and Data.all.mods[held.item.id].slot == place if gun != 0 else Data.kind(held.item.id) == place or (place == "second" and Data.kind(held.item.id) == "gun"))
			draw_rect(r, Color(0.028, 0.031, 0.028, 0.82))
			draw_rect(r, Ui.GOOD if fits else Color(1, 1, 1, 0.13), false, 1.0)
			var it := item()
			if not it.is_empty() and not (moving and held.item.uid == it.uid and held.gun == gun and held.slot == place):
				board.paint(self, it, r, false)
				return
			# Empty: a faint outline of the kind of thing it takes.
			var hint: String = { gun = "kr5", second = "breaker", armor = "plate3", helmet = "helm3", eyes = "nvg", pack = "field", sight = "dot", muzzle = "brake", magazine = "bigmag", grip = "vgrip", stock = "padstock" }.get(place, "")
			if hint != "":
				var icon := Data.icon(hint)
				var k := minf((size.x - 20) / icon.get_width(), (size.y - 26) / icon.get_height())
				var s := icon.get_size() * k
				draw_texture_rect(icon, Rect2((size - s) / 2 + Vector2(0, 5), s), false, Color(0.0, 0.0, 0.0, 0.8))
				draw_texture_rect(icon, Rect2((size - s) / 2 + Vector2(0, 5), s), false, Color(1, 1, 1, 0.2))
			if caption != "":
				draw_string(Ui.font(), Vector2(6, 15), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Ui.DIM, 0.8))
			return
		var g := grid()
		if g.is_empty():
			return
		draw_rect(Rect2(Vector2.ZERO, Vector2(g.w, g.h) * CELL), Color(0.028, 0.031, 0.028, 0.82))
		for x in g.w + 1:
			draw_line(Vector2(x * CELL, 0), Vector2(x * CELL, g.h * CELL), Color(1, 1, 1, 0.085))
		for y in g.h + 1:
			draw_line(Vector2(0, y * CELL), Vector2(g.w * CELL, y * CELL), Color(1, 1, 1, 0.085))
		for it: Dictionary in g.items:
			if not (moving and held.item.uid == it.uid):
				board.paint(self, it, Rect2(Vector2(it.x, it.y) * CELL, Vector2(Carry.size_of(it, it.rot)) * CELL), it.rot)
		if moving and board.over() == self:
			var at := cell_for(held)
			var ok := Carry.fits(g, held.item, at.x, at.y, held.rot)
			draw_rect(Rect2(Vector2(at) * CELL, Vector2(Carry.size_of(held.item, held.rot)) * CELL), Color(Ui.GOOD if ok else Ui.BAD, 0.28))

## The thing under the mouse while it is being moved.
class Ghost extends Control:
	var board: Board

	func _draw() -> void:
		var held: Dictionary = board.held
		if held.is_empty() or not held.moving:
			return
		board.paint(self, held.item, Rect2(get_global_mouse_position() - global_position - held.off, Vector2(Carry.size_of(held.item, held.rot)) * CELL), held.rot, false)
