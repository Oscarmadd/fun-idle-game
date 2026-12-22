class_name Bag
extends Control
## The bag during a raid, with whatever is being searched beside it. The raid keeps going while it is open.

var game: Node
var board: Board
## What is being searched, or null when only looking through your own bag.
var thing: Node3D
var _loot_name := Label.new()
var _loot_side: Control
var _note := Label.new()
var _note_left := 0.0
var _full: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Ui.look()
	visible = false

func open(what: Node3D) -> void:
	shut()
	thing = what
	board = Board.new()
	board.whose = game.player.bag
	board.profile = game.profile
	board.quick = _across
	board.drop = func(item: Dictionary) -> String:
		var found := Carry.find(board.whose, item.uid)
		if found.slot == "pack" and not board.whose.kit.pack_grid.items.is_empty():
			return "Empty the backpack first."
		if found.slot == "pack":
			Carry.wear_pack(board.whose.kit, null)
		elif found.slot != "":
			board.whose.kit[found.slot] = null
		else:
			Carry.remove(found.grid, item)
		game.put_down(item)
		return ""
	board.more = func(to: Control, item: Dictionary, _found: Dictionary) -> void:
		Ui.button(to, "Drop", func() -> void: board.act(board.drop.call(item)))
	add_child(board)
	board.said.connect(say)
	board.changed.connect(func() -> void: game.player.refit())
	var left := Ui.panel(self, Color(Ui.PAPER, 0.9))
	left.mouse_filter = MOUSE_FILTER_STOP
	left.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE, PRESET_MODE_MINSIZE, 24)
	left.custom_minimum_size.x = 380
	board.gear(Ui.scroll(left))
	_loot_side = Ui.panel(self, Color(Ui.PAPER, 0.9))
	_loot_side.mouse_filter = MOUSE_FILTER_STOP
	_loot_side.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE, PRESET_MODE_MINSIZE, 24)
	_loot_side.grow_horizontal = GROW_DIRECTION_BEGIN
	var right := Ui.scroll(_loot_side, 330)
	if thing != null:
		_loot_name = Ui.label(right, title(thing), 22)
		board.grid_view(right, "loot")
		_full = Ui.button(right, "Take everything", _take_all)
	board.details(right)
	_note = Ui.label(self, "", 18)
	_note.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 70)
	_note.grow_horizontal = GROW_DIRECTION_BOTH
	_note.grow_vertical = GROW_DIRECTION_BEGIN
	visible = true
	board.refresh()

static func title(what: Node3D) -> String:
	if what is Door:
		return what.place.name
	return what.info.name if what is Enemy else Box.title(what.type)

func shut() -> void:
	visible = false
	thing = null
	board = null
	for c in get_children():
		remove_child(c)
		c.queue_free()

func say(text: String) -> void:
	_note.text = text
	_note_left = 3.0

func _across(uid: int) -> String:
	var found := Carry.find(board.whose, uid)
	if found.place == "loot":
		return board.whose.stow(uid)
	if thing != null:
		return Carry.move(board.whose, uid, "loot")
	if found.slot != "":
		return board.whose.stow(uid)
	return Carry.equip(board.whose, uid) if Data.kind(found.item.id) in Carry.SLOTS else ""

func _take_all() -> void:
	var wrong := ""
	var items: Array = board.whose.loot.items.duplicate()
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Data.value(a) > Data.value(b))
	for item: Dictionary in items:
		if not item.get("hid", false):
			var one: String = board.whose.stow(item.uid)
			wrong = one if one != "" else wrong
	board.changed.emit()
	board.act(wrong)

## Turns up one hidden thing at a time. Returns how far along the current one is, or 1 when there is nothing left to find.
func turn_up(dt: float) -> float:
	if thing == null:
		return 1.0
	for item: Dictionary in board.whose.loot.items:
		if not item.get("hid", false):
			continue
		if board.turning.get("uid", 0) != item.uid:
			board.turning = { uid = item.uid, part = 0.0 }
		board.turning.part += dt / (float(Tune.REVEAL[Data.items[item.id].rarity]) * float(game.player.fx.get("searchSpeed", 1.0)))
		if board.turning.part >= 1.0:
			item.erase("hid")
			board.turning = {}
			game.sfx.near("search", -14.0, 0.12)
			if Data.items[item.id].rarity in ["epic", "legendary"]:
				game.sfx.near("tick", -6.0)
			board.refresh()
			return 1.0
		return board.turning.part
	board.turning = {}
	return 1.0

func _process(dt: float) -> void:
	if not visible:
		return
	_note_left -= dt
	_note.modulate.a = clampf(_note_left, 0.0, 1.0)
