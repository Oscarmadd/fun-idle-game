class_name Menu
extends Control
## Everything between raids: getting ready, the stash, vendors, the flea market, jobs, the hideout and your character.
## The list on the left goes everywhere, and so do the number keys.

const TABS := [["raid", "Raid"], ["stash", "Stash"], ["vendors", "Vendors"], ["flea", "Flea market"], ["jobs", "Jobs"], ["hideout", "Hideout"], ["skills", "Character"]]

var game: Node
var p: Profile:
	get:
		return game.profile
var tab := "raid"
var report := {}
var _tabs := {}
var _title: Label
var _who: Label
var _xp: Label
var _level: ProgressBar
var _money: Label
var _body: MarginContainer
var _shade: ColorRect
var _pages: Control
var _home: Control
var _home_line: Label
var _note_box: PanelContainer
var _note: Label
var _note_left := 0.0
var _tick := 0.0
## Labels that count down, as [label, function that gives its text].
var _live: Array = []
var _board: Board
var _vendor := "gunsmith"
var _room := "generator"
var _filter := "all"
var _asking := 0
var _offering := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Ui.look()
	visible = false
	add_child(Ui.blurred(1.15, 0.6))
	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_shade)
	var all := HBoxContainer.new()
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	all.add_theme_constant_override("separation", 0)
	add_child(all)
	_pages = all
	_rail(all)
	var frame := MarginContainer.new()
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	for side: Array in [["left", 26], ["right", 26], ["top", 16], ["bottom", 24]]:
		frame.add_theme_constant_override("margin_" + side[0], side[1])
	all.add_child(frame)
	var right := Ui.column(frame, 14)
	var top := Ui.row(right, 26)
	top.custom_minimum_size.y = 48
	_title = Ui.title(top, "", 34)
	Ui.gap(top)
	var who := Ui.column(top, 5)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.custom_minimum_size.x = 210
	var line := Ui.row(who)
	_who = Ui.label(line, "", 16)
	Ui.gap(line)
	_xp = Ui.label(line, "", 14, Ui.DIM)
	_level = Ui.bar(who, 0.0)
	_level.size_flags_horizontal = SIZE_FILL
	_money = Ui.title(top, "", 30)
	_body = MarginContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_body)
	_title_screen()
	_note_box = Ui.panel(self, Color(0.17, 0.18, 0.155, 0.98), 13)
	_note_box.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 34)
	_note_box.grow_horizontal = GROW_DIRECTION_BOTH
	_note_box.grow_vertical = GROW_DIRECTION_BEGIN
	_note_box.mouse_filter = MOUSE_FILTER_IGNORE
	_note = Ui.label(_note_box, "", 17)

## What the game opens on: its name over the valley, and where to go.
func home() -> void:
	report = {}
	_pages.visible = false
	_home.visible = true
	_shade.color = Color(0.03, 0.034, 0.03, 0.12)
	_home_line.text = "Level %d     %s" % [p.level, Data.cash(p.money)]

func _title_screen() -> void:
	_home = Control.new()
	_home.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_home.visible = false
	add_child(_home)
	# Darker down the left, where the words are.
	var side := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(0.02, 0.023, 0.02, 0.92), Color(0.02, 0.023, 0.02, 0.0)])
	side.texture = fade
	side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	side.set_anchors_preset(PRESET_FULL_RECT)
	side.anchor_right = 0.75
	_home.add_child(side)
	var words := Ui.column(_home, 2)
	words.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT, PRESET_MODE_MINSIZE, 120)
	words.grow_vertical = GROW_DIRECTION_BOTH
	Ui.title(words, "GREYLINE", 112)
	_home_line = Ui.label(words, "", 18, Ui.DIM)
	var space := Control.new()
	space.custom_minimum_size.y = 44
	words.add_child(space)
	for one: Array in [["Raid", show_tab.bind("raid")], ["Stash", show_tab.bind("stash")], ["Vendors", show_tab.bind("vendors")], ["Hideout", show_tab.bind("hideout")],
			["Character", show_tab.bind("skills")], ["Settings", func() -> void: game.screens.open("Settings")], ["Quit", func() -> void: game.quit("quit")]]:
		var b := Ui.button(words, one[0], func() -> void:
			game.sfx.near("tick", -14.0)
			one[1].call())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.custom_minimum_size = Vector2(300, 50)
		b.add_theme_font_override("font", Ui.title_font())
		b.add_theme_font_size_override("font_size", 28)
		b.add_theme_color_override("font_color", Color(0.78, 0.77, 0.71))
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var over := Ui.flat(Color(Ui.ACCENT, 0.12), Ui.ACCENT, 0)
		over.border_width_left = 3
		over.content_margin_left = 16
		b.add_theme_stylebox_override("hover", over)
		b.add_theme_stylebox_override("pressed", over)

## The list down the left side, always in the same place.
func _rail(to: Control) -> void:
	var rail := PanelContainer.new()
	rail.custom_minimum_size.x = 232
	rail.add_theme_stylebox_override("panel", Ui.flat(Color(Ui.BACK, 0.97), Ui.EDGE, 0))
	to.add_child(rail)
	var col := Ui.column(rail, 2)
	var name_box := MarginContainer.new()
	for side: Array in [["left", 24], ["top", 22], ["bottom", 26]]:
		name_box.add_theme_constant_override("margin_" + side[0], side[1])
	col.add_child(name_box)
	var back := Ui.button(name_box, "GREYLINE", home)
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back.add_theme_font_override("font", Ui.title_font())
	back.add_theme_font_size_override("font_size", 32)
	for state: String in ["normal", "hover", "pressed"]:
		back.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for i in TABS.size():
		var b := Tab.new(TABS[i][0], TABS[i][1], str(i + 1))
		b.pressed.connect(show_tab.bind(TABS[i][0]))
		col.add_child(b)
		_tabs[TABS[i][0]] = b
	Ui.gap(col)
	var settings := Tab.new("settings", "Settings", "")
	settings.pressed.connect(func() -> void: game.screens.open("Settings"))
	col.add_child(settings)
	var leave := Tab.new("quit", "Quit", "")
	leave.pressed.connect(func() -> void: game.quit("quit"))
	col.add_child(leave)
	var foot := Control.new()
	foot.custom_minimum_size.y = 14
	col.add_child(foot)

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or game.screens.visible or not event.is_pressed() or event.is_echo():
		return
	var i: int = event.physical_keycode - KEY_1
	if i >= 0 and i < TABS.size():
		get_viewport().set_input_as_handled()
		show_tab(TABS[i][0])

func open(with := {}) -> void:
	report = with
	visible = true
	_news(p.catch_up())
	show_tab("raid")

func say(text: String) -> void:
	if text == "":
		_note_left = minf(_note_left, 0.0)
		return
	_note.text = text
	_note_box.reset_size()
	_note_left = 4.0

func _news(lines: Array) -> void:
	if not lines.is_empty():
		say("     ".join(lines.slice(0, 4)))

## Runs a change, says what went wrong, saves, and redraws the page.
func act(wrong: String, done := "") -> void:
	say(wrong if wrong != "" else done)
	if wrong == "":
		game.sfx.near("tick", -14.0)
	p.refresh()
	p.save()
	show_tab(tab)

func _process(dt: float) -> void:
	if not visible:
		return
	_note_left -= dt
	_note_box.modulate.a = clampf(_note_left * 2.0, 0.0, 1.0)
	_note_box.visible = _note_left > 0.0
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 1.0
	var news := p.catch_up()
	if not news.is_empty() and not _home.visible and (_board == null or _board.held.is_empty()):
		_news(news)
		show_tab(tab)
	for pair: Array in _live:
		if is_instance_valid(pair[0]):
			pair[0].text = pair[1].call()
	_top()

func _top() -> void:
	_who.text = "Level %d" % p.level
	_xp.text = "%d / %d" % [p.xp, Profile.xp_need(p.level)]
	_level.value = float(p.xp) / Profile.xp_need(p.level)
	_money.text = Data.cash(p.money)

func show_tab(which: String) -> void:
	_pages.visible = true
	_home.visible = false
	# Stay where the list was scrolled to when only something on it changed.
	var at := []
	if which == tab:
		at = _body.find_children("*", "ScrollContainer", true, false).map(func(s: ScrollContainer) -> int: return s.scroll_vertical)
	else:
		report = {}
	var picked := _board.selected if _board != null and which == tab else 0
	tab = which
	_live.clear()
	_board = null
	Ui.clear(_body)
	for id: String in _tabs:
		_tabs[id].on = id == tab
	_tabs.jobs.count = p.open_jobs().filter(func(t: Dictionary) -> bool: return p.task_state(t).ready).size()
	_tabs.hideout.count = Workshop.waiting(p).size()
	_title.text = ("After the raid" if not report.is_empty() else TABS.filter(func(t: Array) -> bool: return t[0] == tab)[0][1]).to_upper()
	_shade.color = Color(0.03, 0.034, 0.03, 0.45 if tab == "raid" and report.is_empty() else 0.86)
	_top()
	call("_" + tab + "_page")
	if _board != null:
		_board.selected = picked
		_board.refresh()
	if not at.is_empty():
		await get_tree().process_frame
		var now := _body.find_children("*", "ScrollContainer", true, false)
		for i in mini(at.size(), now.size()):
			now[i].scroll_vertical = at[i]

func _need(to: Control, id: String, n: int) -> void:
	var line := Ui.row(to, 8)
	Ui.picture(line, id, Vector2(34, 26))
	var have := p.count(id)
	Ui.label(line, "%s  %d/%d" % [Data.name_of(id), mini(have, n), n], 14, Ui.GOOD if have >= n else Ui.DIM)

# ---- Raid -----------------------------------------------------------------

func _raid_page() -> void:
	if not report.is_empty():
		_report_page()
		return
	var page := Ui.row(_body, 16)
	var left := Ui.column(Ui.panel(page), 12)
	left.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	var where := Ui.row(left, 8)
	for id: String in game.MAPS:
		var b := Ui.choice(where, Data.all.maps[id], id == game.map, func() -> void:
			game.load_map(id)
			p.settings.map = id
			act(""))
		b.add_theme_font_override("font", Ui.title_font())
		b.add_theme_font_size_override("font_size", 20)
	Ui.label(left, game.world.about, 15, Ui.DIM, true)
	var map := Chart.new()
	map.game = game
	map.live = false
	map.size_flags_vertical = SIZE_EXPAND_FILL
	map.clip_contents = true
	left.add_child(map)
	var right := Ui.column(page, 12)
	right.custom_minimum_size.x = 440
	_kit_card(right)
	_plan_card(right)
	Ui.gap(right)
	var go := Ui.main_button(right, "START RAID", func() -> void: game.start(), false, 26)
	go.custom_minimum_size.y = 68
	var rest := ceili(p.scav_minutes())
	var drift := Ui.button(right, "Scav run, ready in %d min" % rest if rest > 0 else "Scav run", func() -> void: game.start(p.scav_setup()), rest > 0)
	drift.custom_minimum_size.y = 44
	drift.add_theme_font_override("font", Ui.font(true))
	drift.tooltip_text = "Go in as a scav with random gear. Nothing of yours is at risk, and other scavs are friendly."
	Ui.label(right, "Scav: random gear, nothing of yours at risk.", 14, Ui.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## What you would walk in with right now, and what is missing.
func _kit_card(to: Control) -> void:
	var card := Ui.column(Ui.panel(to), 10)
	var gun: Variant = p.kit.gun if p.kit.gun != null else p.kit.second
	if gun == null:
		Ui.heading(card, "Going in with")
		Ui.label(card, "A borrowed pistol", 20)
		Ui.label(card, "You have no gun, so you'll be lent a pistol, a vest and some supplies.", 14, Ui.GOLD, true)
	else:
		var line := Ui.row(card)
		Ui.heading(line, "Going in with")
		Ui.gap(line)
		var rounds: int = p.rounds_for(gun) + gun.loaded.n
		Ui.label(line, "%d rounds" % rounds, 14, Ui.BAD if rounds < 60 else Ui.INK)
		var middle := CenterContainer.new()
		card.add_child(middle)
		middle.add_child(GunView.new(gun, Vector2(330, 112)))
		Ui.label(card, Data.name_of(gun.id), 20, Board.ink_for(gun.id))
	var worn := Ui.row(card, 8)
	for pair: Array in [["armor", "No armor"], ["helmet", "No helmet"], ["pack", "No backpack"], ["eyes", "No night gear"]]:
		var item: Variant = p.kit[pair[0]]
		var one := Ui.column(Ui.panel(worn, Ui.RAISED, 7), 2)
		one.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
		if item != null:
			Ui.picture(one, item.id, Vector2(60, 44))
			one.get_parent().tooltip_text = Data.name_of(item.id)
			if item.has("points"):
				Ui.bar(one, item.points / Data.full_points(item.id))
		else:
			var l := Ui.label(one, pair[1], 13, Ui.BAD if pair[0] == "armor" and gun != null else Ui.DIM, true)
			l.custom_minimum_size = Vector2(60, 44)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var supplies := Ui.row(card, 8)
	for id: String in ["bandage", "medkit", "grenade"]:
		var n := Carry.count(p, id)
		var one := Ui.row(supplies, 4)
		one.size_flags_horizontal = SIZE_EXPAND_FILL
		Ui.picture(one, id, Vector2(34, 28))
		Ui.label(one, "%d %s" % [n, Data.name_of(id).to_lower().trim_suffix("s") + ("" if n == 1 else "s")], 14, Ui.INK if n > 0 else (Ui.DIM if id == "grenade" else Ui.BAD))
	var buttons := Ui.row(card, 8)
	Ui.button(buttons, "Change gear", show_tab.bind("stash")).size_flags_horizontal = SIZE_EXPAND_FILL
	var fill := Ui.button(buttons, "Fill the gaps", func() -> void:
		var before := p.money
		p.gear_up()
		act("", "Packed. That cost %s" % Data.cash(before - p.money) if p.money < before else "Packed from your stash"))
	fill.size_flags_horizontal = SIZE_EXPAND_FILL
	fill.tooltip_text = "Takes missing gear, rounds and supplies from your stash, and buys the rest."

## The weather, the hour, and what you can do about the odds.
func _plan_card(to: Control) -> void:
	var card := Ui.column(Ui.panel(to), 9)
	var sky: Dictionary = Data.all.weather[p.next.weather]
	var rumors: Array = p.next.rumors.filter(func(id: String) -> bool: return game.world.places.any(func(at: Dictionary) -> bool: return at.id == Data.all.bosses[id].home))
	Ui.heading(card, "Conditions")
	Ui.label(card, "%s. %d minutes to get out." % [{ clear = "Grey and dry" }.get(p.next.weather, sky.name), Data.all.limit / 60], 16)
	for id: String in rumors:
		Ui.label(card, Data.all.bosses[id].rumor, 15, Ui.GOLD, true)
	Ui.check(card, "Go at night, for more experience", p.settings.night, func(on: bool) -> void:
		p.settings.night = on
		act("")).tooltip_text = "Harder to see, and harder to be seen."
	if p.settings.night and p.kit.eyes == null:
		Ui.label(card, "You have no torch or goggles.", 14, Ui.BAD)
	for pair: Array in [["eat", "ration", "Eat a ration first: 25% more experience"], ["stim", "stims", "Take stims: 20% less damage taken"]]:
		if p.count(pair[1]) > 0:
			Ui.check(card, pair[2], p.settings[pair[0]], func(on: bool) -> void:
				p.settings[pair[0]] = on
				p.save())
	var cover := Ui.row(card, 12)
	Ui.label(cover, "Insurance", 16)
	var pick := OptionButton.new()
	pick.focus_mode = FOCUS_NONE
	pick.size_flags_horizontal = SIZE_EXPAND_FILL
	pick.add_item("None")
	var ids: Array = ["none"] + Data.all.cover.keys()
	for id: String in Data.all.cover:
		pick.add_item("%s, %s" % [Data.all.cover[id].name, "not offered yet" if p.cover_locked(id) else Data.cash(p.cover_price(id))])
		pick.set_item_disabled(pick.item_count - 1, p.cover_locked(id))
	pick.selected = maxi(0, ids.find(p.settings.cover))
	pick.item_selected.connect(func(i: int) -> void:
		p.settings.cover = ids[i]
		act(""))
	cover.add_child(pick)
	if not p.claims.is_empty():
		Ui.label(card, "Still looking for %d of your things." % p.claims.size(), 14, Ui.DIM)

func _report_page() -> void:
	var r := report
	var page := Ui.row(_body, 16)
	var left := Ui.column(Ui.panel(page, Ui.PAPER, 26), 12)
	left.custom_minimum_size.x = 430
	Ui.title(left, ("YOUR SCAV MADE IT" if r.survived else "YOUR SCAV DIED") if r.scav else "YOU GOT OUT" if r.survived else "YOU DIED", 42, Ui.GOOD if r.survived else Ui.BAD)
	if not r.survived:
		var how := "You bled out"
		if r.killer == "the clock":
			how = "You ran out of time"
		elif r.killer == "gave up":
			how = "You gave up"
		elif r.killer != "":
			how = "Killed by %s" % (r.killer if r.killer.begins_with("The ") or r.killer.begins_with("your") or r.killer.begins_with("Mother") else "a " + r.killer.to_lower())
		Ui.label(left, (how + (". Nothing of yours was lost." if r.scav else ". What you wore and carried is gone, apart from your pouch.")), 16, Ui.DIM, true)
	var accuracy := roundi(100.0 * r.hits / r.shots) if r.shots > 0 else 0
	for pair: Array in [["Time in the raid", "%d:%02d" % [int(r.time) / 60, int(r.time) % 60]], ["People killed", str(r.kill_list.size())], ["Accuracy", "%d%%" % accuracy], ["Things searched", str(r.searched)], ["Experience", "+%d" % r.xp]]:
		var line := Ui.row(left)
		Ui.label(line, pair[0], 16, Ui.DIM)
		Ui.gap(line)
		Ui.label(line, pair[1], 18)
	if r.get("levels", 0) > 0:
		Ui.label(left, "You reached level %d" % p.level, 18, Ui.GOLD)
	for id: String in r.skills:
		Ui.label(left, "%s is now level %d" % [Data.all.skills[id].name, r.skills[id]], 15, Ui.GOOD)
	for line: String in r.tasks:
		Ui.label(left, line, 15, Ui.JOB, true)
	Ui.gap(left)
	Ui.label(left, "How it ran: " + r.ran.replace("\n", ", "), 13, Ui.DIM, true)
	var on := Ui.main_button(left, "CONTINUE", func() -> void:
		report = {}
		show_tab("raid"), false, 24)
	on.custom_minimum_size.y = 56
	var frame := Ui.panel(page, Ui.PAPER, 26)
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	var right := Ui.scroll(frame)
	if r.items.is_empty():
		Ui.title(right, "Nothing brought home", 26, Ui.DIM)
	else:
		Ui.title(right, "Brought home, worth %s" % Data.cash(r.worth), 26)
		var many := HFlowContainer.new()
		many.add_theme_constant_override("h_separation", 8)
		many.add_theme_constant_override("v_separation", 8)
		right.add_child(many)
		for item: Dictionary in r.items:
			var one := Ui.column(Ui.panel(many, Color(Data.rarity(item.id) * 0.25, 1.0), 8), 2)
			one.custom_minimum_size.x = 112
			var icon := Ui.picture(one, item.id, Vector2(112, 60))
			var l := Ui.label(one, _named(item.id), 13, Ui.INK, true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.custom_minimum_size.y = 34
			if not p.knows(item.id):
				icon.modulate = Color(0, 0, 0, 0.85)
	if r.get("overflow", 0) > 0:
		Ui.label(right, "%d things didn't fit in the stash and were sold." % r.overflow, 15, Ui.DIM)
	if r.get("sold", 0) > 0:
		Ui.label(right, "Things nothing needs were sold for %s." % Data.cash(r.sold), 15, Ui.DIM)
	for item: Dictionary in r.recovered:
		Ui.label(right, "Friends brought back your %s" % Data.name_of(item.id), 15, Ui.GOOD)
	if r.insured > 0:
		Ui.label(right, "Insurance is looking for the rest. Anything found is back in %s." % Data.span(r.insured), 15, Ui.DIM)

func _named(id: String) -> String:
	return Data.name_of(id) if p.knows(id) else "Unknown item"

# ---- Stash ----------------------------------------------------------------

func _stash_page() -> void:
	var page := Ui.row(_body, 16)
	_board = Board.new()
	_board.whose = p
	_board.profile = p
	_board.slow = false
	_board.quick = _across
	_board.more = _stash_buttons
	page.add_child(_board)
	_board.said.connect(say)
	_board.changed.connect(func() -> void:
		p.save()
		_top())
	var mine := Ui.scroll(Ui.panel(page), Outfit.WIDE + 12)
	_board.worn(mine, 214)
	_board.carried(mine)
	var middle := Ui.column(Ui.panel(page))
	var line := Ui.row(middle)
	Ui.title(line, "%d / %d full" % [Carry.used(p.stash), p.stash.w * p.stash.h], 18, Ui.DIM)
	Ui.gap(line)
	Ui.button(line, "Tidy up", func() -> void:
		Carry.tidy(p.stash)
		act(""))
	Ui.button(line, "Unpack the bag", func() -> void:
		p.unload()
		act(""))
	var unknown: Array = p.stash.items.filter(func(i: Dictionary) -> bool: return not p.knows(i.id))
	if not unknown.is_empty():
		Ui.button(middle, "Examine %d new things" % unknown.size(), func() -> void:
			var gain := 0
			for i: Dictionary in unknown:
				gain += p.examine(i.id)
			act("", "Identified them all for %d experience" % roundi(gain * p.effects().xpGain)))
	_board.grid_view(Ui.scroll(middle, Board.CELL * p.stash.w + 16), "stash")
	var junk := p.junk()
	var worth := 0
	for i: Dictionary in junk:
		worth += p.best_offer(i).price
	Ui.button(middle, "Sell %d things nothing needs for %s" % [junk.size(), Data.cash(worth)] if not junk.is_empty() else "Nothing spare to sell", func() -> void:
		act("", "Sold for %s" % Data.cash(p.sell_junk())), junk.is_empty())
	Ui.check(middle, "Sell those automatically after each raid", p.settings.auto_sell, func(on: bool) -> void:
		p.settings.auto_sell = on
		p.save())
	var right := Ui.panel(page)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	_board.details(Ui.scroll(right))

func _across(uid: int) -> String:
	var found := Carry.find(p, uid)
	if found.place != "stash":
		if found.slot == "pack":
			p.unload()
		return Carry.move(p, uid, "stash")
	if Data.kind(found.item.id) in Carry.SLOTS:
		return Carry.equip(p, uid)
	var wrong := "There is no backpack."
	if p.kit.pack != null:
		wrong = Carry.move(p, uid, "pack")
	return Carry.move(p, uid, "pockets") if wrong != "" else ""

func _stash_buttons(to: Control, item: Dictionary, found: Dictionary) -> void:
	if item.has("mods") and found.slot in Carry.GUNS:
		Ui.button(to, "Load it", func() -> void:
			p.load_up(item)
			_board.act(""))
	var fix := p.repair_cost(item)
	if fix > 0:
		Ui.button(to, "Repair for %s" % Data.cash(fix), func() -> void: act(p.repair(item)), fix > p.money)
	var best := p.best_offer(item)
	Ui.button(to, "Sell to %s for %s" % [Data.all.vendors[best.vendor].name, Data.cash(best.price)], func() -> void:
		act(p.sell(item.uid), "Sold for %s" % Data.cash(best.price)))
	if p.flea_open() and found.place == "stash":
		var line := Ui.row(to)
		var price := SpinBox.new()
		price.max_value = 9999999
		price.step = 10
		price.value = Market.going_rate(item, Profile.now())
		price.prefix = "$"
		price.custom_minimum_size.x = 130
		line.add_child(price)
		Ui.button(line, "List on the flea market", func() -> void:
			act(p.flea_sell(item.uid, int(price.value)), "Listed. It sells sooner if the price is fair"))

# ---- Vendors --------------------------------------------------------------

func _vendors_page() -> void:
	var page := Ui.row(_body, 16)
	var list := Ui.scroll(Ui.panel(page, Ui.PAPER, 12), 264)
	for id: String in Data.all.vendors:
		var one: Dictionary = Data.all.vendors[id]
		var open_now := p.vendor_open(id)
		var card := Ui.column(Ui.pick(list, id == _vendor, func() -> void:
			_vendor = id
			show_tab("vendors")), 3)
		card.mouse_filter = MOUSE_FILTER_IGNORE
		var line := Ui.row(card)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		Ui.label(line, one.name, 17, Ui.INK if open_now else Ui.DIM)
		Ui.gap(line)
		line.get_child(1).mouse_filter = MOUSE_FILTER_IGNORE
		if open_now:
			Ui.pips(line, p.trust(id), 4)
		Ui.label(card, one.job if open_now else "Locked", 14, Ui.DIM)
	var v: Dictionary = Data.all.vendors[_vendor]
	var shop := Ui.panel(page)
	shop.size_flags_horizontal = SIZE_EXPAND_FILL
	var col := Ui.column(shop, 10)
	var top := Ui.row(col, 14)
	Ui.title(top, v.name, 26)
	Ui.gap(top)
	if p.vendor_open(_vendor):
		Ui.label(top, "Trust %d" % p.trust(_vendor), 16, Ui.ACCENT)
	Ui.label(col, v.about + " Doing jobs for them raises trust, and trust opens more stock.", 15, Ui.DIM, true)
	if not p.vendor_open(_vendor):
		var needs: Dictionary = v.opens
		var words := "Opens at level %d" % needs.get("level", 1)
		if needs.has("job"):
			var job: Array = Data.all.tasks.filter(func(t: Dictionary) -> bool: return t.id == needs.job)
			words += ", after the job \"%s\"" % job[0].name
		Ui.label(col, words + ".", 18, Ui.GOLD)
	var rows := Ui.scroll(col)
	var many := GridContainer.new()
	many.columns = 3
	many.add_theme_constant_override("h_separation", 10)
	many.add_theme_constant_override("v_separation", 10)
	many.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.add_child(many)
	var stock := p.stock_of(_vendor)
	stock.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.trust < b.trust if a.trust != b.trust else a.price < b.price)
	for offer: Dictionary in stock:
		_offer_card(many, offer)

func _offer_card(to: Control, offer: Dictionary) -> void:
	var item: Dictionary = offer.item
	var frame := Ui.panel(to, Ui.RAISED, 12)
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.size_flags_vertical = SIZE_FILL
	var card := Ui.column(frame, 6)
	card.custom_minimum_size = Vector2(260, 178)
	var top := Ui.row(card, 10)
	Ui.picture(top, item.id, Vector2(112, 58))
	var side := Ui.column(top, 0)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	var kind := Ui.label(side, Data.all.kinds[Data.kind(item.id)], 13, Ui.DIM)
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var left := Ui.label(side, "%d left" % offer.left, 13, Ui.DIM if offer.left > 0 else Ui.BAD)
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var fitted := ""
	for m: String in item.get("mods", {}).values():
		fitted += " + " + Data.name_of(m).to_lower()
	Ui.label(card, Data.name_of(item.id) + fitted, 17, Board.ink_for(item.id), true).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ui.label(card, Board.facts(item)[0] if item.has("mods") else Data.items[item.id].use, 14, Ui.DIM, true)
	Ui.gap(card)
	for id: String in offer.trade:
		_need(card, id, offer.trade[id])
	var words := "Buy for %s" % Data.cash(offer.price) if offer.trade.is_empty() else "Trade"
	if offer.locked:
		words = "Needs trust %d" % offer.trust
		frame.modulate = Color(1, 1, 1, 0.6)
	Ui.button(card, words, func() -> void: act(p.buy(offer), "Bought. It's in your stash"), offer.locked or offer.left <= 0 or offer.price > p.money or not p.has_all(offer.trade))

# ---- Flea market ----------------------------------------------------------

func _flea_page() -> void:
	var col := Ui.column(Ui.panel(_body))
	if not p.flea_open():
		Ui.label(col, "Opens at level %d. Other traders sell what vendors won't, at whatever price they feel like." % Data.all.flea.level, 18, Ui.GOLD, true)
		return
	if not p.market.mine.is_empty():
		Ui.label(col, "Your offers", 18)
		for offer: Dictionary in p.market.mine:
			var line := Ui.row(col)
			Ui.picture(line, offer.item.id, Vector2(60, 34))
			Ui.label(line, "%s for %s" % [Data.name_of(offer.item.id), Data.cash(offer.price)])
			Ui.button(line, "Take it back", func() -> void: act(p.flea_cancel(offer)))
	var kinds := HFlowContainer.new()
	col.add_child(kinds)
	for kind: String in ["all", "wanted", "gun", "mod", "armor", "helmet", "pack", "material", "medical", "food", "valuable", "key"]:
		var b := Ui.choice(kinds, { all = "All", wanted = "What you need" }.get(kind, Data.all.kinds.get(kind, kind)), kind == _filter, func() -> void:
			_filter = kind
			show_tab("flea"))
		b.add_theme_font_size_override("font_size", 14)
	var rows := Ui.scroll(col)
	var list: Array = p.market.listings.filter(func(l: Dictionary) -> bool:
		return _filter == "all" or (p.wants(l.item.id) > 0 if _filter == "wanted" else Data.kind(l.item.id) == _filter))
	var now := Profile.now()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.price < b.price)
	for l: Dictionary in list:
		var line := Ui.row(Ui.panel(rows, Ui.RAISED, 5), 12)
		Ui.picture(line, l.item.id, Vector2(80, 36))
		var name_label := Ui.label(line, Data.name_of(l.item.id), 16, Board.ink_for(l.item.id))
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		Ui.label(line, l.seller, 14, Ui.DIM)
		var ratio := float(l.price) / Market.asking_rate(l.item, now)
		Ui.label(line, "%d%% of the usual price" % roundi(ratio * 100), 14, Ui.GOOD if ratio < 0.85 else (Ui.BAD if ratio > 1.25 else Ui.DIM))
		var b := Ui.button(line, "Buy  %s" % Data.cash(l.price), func() -> void: act(p.flea_buy(l), "Bought. It's in your stash"), l.price > p.money)
		b.custom_minimum_size.x = 140

# ---- Jobs -----------------------------------------------------------------

func _jobs_page() -> void:
	var col := Ui.column(Ui.panel(_body), 12)
	var top := Ui.row(col, 14)
	Ui.label(top, "%d of %d done" % [p.tasks.done.size(), Data.all.tasks.size()], 18)
	Ui.bar(top, float(p.tasks.done.size()) / Data.all.tasks.size(), 200)
	Ui.label(top, "Jobs earn trust, and trust opens better stock. Things to hand in come from your stash.", 15, Ui.DIM)
	var rows := Ui.scroll(col)
	var jobs := p.open_jobs()
	# Finished ones first
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return p.task_state(a).ready and not p.task_state(b).ready)
	for task: Dictionary in jobs:
		var state := p.task_state(task)
		var card := Ui.panel(rows, Ui.RAISED, 14)
		if state.ready:
			var edge := Ui.flat(Color(0.17, 0.125, 0.145), Ui.JOB, 14)
			edge.border_width_left = 3
			card.add_theme_stylebox_override("panel", edge)
		var line := Ui.row(card, 18)
		var text := Ui.column(line, 3)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		Ui.label(text, task.name, 20, Ui.JOB)
		Ui.label(text, "%s: \"%s\"" % [Data.all.vendors[task.vendor].name, task.text], 15, Ui.DIM, true)
		Ui.label(text, _goal(task.goal), 16)
		if task.goal.type == "bring":
			for id: String in task.goal.items:
				_need(text, id, task.goal.items[id])
		var pay := "%s and %d experience" % [Data.cash(roundi(task.money * p.effects().jobPay)), task.xp]
		if task.has("item"):
			pay += ", and a " + Data.name_of(task.item).to_lower()
		Ui.label(text, "Pays " + pay, 14, Ui.GOLD)
		var side := Ui.column(line, 6)
		side.custom_minimum_size.x = 170
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		Ui.label(side, "%d of %d" % [state.have, state.need], 18)
		Ui.bar(side, float(state.have) / maxi(1, state.need), 170)
		var done := func() -> void: act(p.finish_task(task), "Job done: " + task.name)
		var words := "Hand it in" if task.goal.type == "bring" else "Collect the pay"
		if state.ready:
			Ui.main_button(side, words, done, false, 16)
		else:
			Ui.label(side, "In progress", 14, Ui.DIM)

func _goal(goal: Dictionary) -> String:
	var n: int = goal.get("count", 1)
	match goal.type:
		"bring":
			return "Bring these:"
		"kill":
			var who: String = Data.all.enemies[goal.kind].name if goal.has("kind") else "people"
			if n > 1 and goal.has("kind"):
				who = who.to_lower() + "s"
			return "Kill %s%s%s" % ["" if n == 1 else "%d " % n, who, " from %d m or more" % goal.range if goal.has("range") else ""]
		"survive":
			return "Survive %d raids" % n
		"night":
			return "Survive %d night raids" % n
		"visit":
			return "Get to the %s and out again%s" % [Data.all.places[goal.place][0], "" if n == 1 else ", %d times" % n]
		"search":
			return "Search %d containers" % n
		"vault":
			return "Open %d locked rooms" % n
		"build":
			return "Build %s to level %d" % [Data.all.rooms[goal.room].name.to_lower(), n]
		"craft":
			return "Make %d things at the %s" % [n, Data.all.rooms[goal.station].name.to_lower()]
	return ""

# ---- Hideout --------------------------------------------------------------

func _hideout_page() -> void:
	var page := Ui.row(_body, 16)
	var list := Ui.scroll(Ui.panel(page, Ui.PAPER, 12), 470)
	var ready := Workshop.waiting(p)
	for group: String in Data.all.groups:
		Ui.heading(list, Data.all.groups[group])
		var many := GridContainer.new()
		many.columns = 2
		many.add_theme_constant_override("h_separation", 6)
		many.add_theme_constant_override("v_separation", 6)
		list.add_child(many)
		for id: String in Data.all.rooms:
			var info: Dictionary = Data.all.rooms[id]
			if info.group != group:
				continue
			var to := p.next_level(id)
			var can: bool = not to.is_empty() and not p.base.builds.has(id) and p.missing_for(id).is_empty() and p.money >= to.money and p.has_all(to.needs)
			var state := "Built" if p.room(id) > 0 else "Not built"
			var color := Ui.DIM
			if id in ready:
				state = "Ready to collect"
				color = Ui.GOLD
			elif p.base.builds.has(id):
				state = "Being built"
				color = Ui.ACCENT
			elif can:
				state = "You can build this"
				color = Ui.GOOD
			elif p.base.jobs.has(id):
				state = "Busy"
				color = Ui.ACCENT
			var card := Ui.column(Ui.pick(many, id == _room, func() -> void:
				_room = id
				show_tab("hideout")), 3)
			card.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
			card.mouse_filter = MOUSE_FILTER_IGNORE
			Ui.label(card, info.name, 15, Ui.INK if p.room(id) > 0 or can else Ui.DIM)
			var line := Ui.row(card)
			line.mouse_filter = MOUSE_FILTER_IGNORE
			Ui.pips(line, p.room(id), info.levels.size(), Ui.GOLD)
			Ui.label(line, state, 13, color)
	var right := Ui.panel(page)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	_room_card(Ui.scroll(right), _room)

func _room_card(to: VBoxContainer, id: String) -> void:
	var info: Dictionary = Data.all.rooms[id]
	Ui.title(to, info.name, 28)
	Ui.label(to, info.about, 16, Ui.DIM, true)
	if p.room(id) > 0:
		Ui.label(to, "Level %d: %s" % [p.room(id), info.levels[p.room(id) - 1].gives], 17, Ui.GOOD, true)
	if info.get("power", false):
		Ui.label(to, "Needs power, which is %s" % ("on" if Workshop.powered(p) else "off"), 15, Ui.DIM if Workshop.powered(p) else Ui.BAD)
	var next := p.next_level(id)
	if p.base.builds.has(id):
		var l := Ui.label(to, "", 17, Ui.GOLD)
		var text := func() -> String: return "Being built: %s left" % Data.span(p.base.builds[id].left) if p.base.builds.has(id) else "Done"
		l.text = text.call()
		_live.append([l, text])
	elif not next.is_empty():
		var card := Ui.column(Ui.panel(to, Ui.RAISED), 5)
		Ui.label(card, "Next, level %d: %s" % [p.room(id) + 1, next.gives], 17, Ui.INK, true)
		for need: String in next.needs:
			_need(card, need, next.needs[need])
		var missing := p.missing_for(id)
		if not missing.is_empty():
			Ui.label(card, "First: " + ", ".join(missing), 15, Ui.BAD, true)
		var build := Ui.main_button if missing.is_empty() and p.money >= next.money and p.has_all(next.needs) else Ui.button
		build.call(card, "Build for %s%s" % [Data.cash(next.money), ", takes " + Data.span(next.minutes) if next.minutes > 0 else ""], func() -> void: act(p.upgrade(id), "Started" if next.minutes > 0 else "Built"),
			not missing.is_empty() or p.money < next.money or not p.has_all(next.needs))
	if p.room(id) == 0:
		return
	if id == "generator":
		_power(to)
	if Data.all.farms.has(id):
		_farm(to, id)
	if p.base.jobs.has(id):
		_busy(to, id)
	elif id == "crew":
		for job: Dictionary in Data.all.crew_jobs:
			var card := Ui.row(Ui.panel(to, Ui.RAISED, 8), 14)
			var text := Ui.column(card, 2)
			text.size_flags_horizontal = SIZE_EXPAND_FILL
			Ui.label(text, job.name, 17)
			Ui.label(text, "%s, brings back %s to %s" % [Data.span(job.minutes), Data.cash(job.worth[0]), Data.cash(job.worth[1])], 14, Ui.DIM)
			for need: String in job.needs:
				_need(text, need, job.needs[need])
			Ui.button(card, "Send for %s" % Data.cash(job.money) if job.money > 0 else "Send", func() -> void: act(Workshop.send_crew(p, job.id), "They're on their way"),
				p.room("crew") < job.level or p.money < job.money or not p.has_all(job.needs))
	elif id == "shrine":
		_shrine(to)
	for recipe: Dictionary in Workshop.recipes(id):
		var card := Ui.row(Ui.panel(to, Ui.RAISED, 8), 14)
		Ui.picture(card, recipe.gives, Vector2(90, 50))
		var text := Ui.column(card, 2)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		Ui.label(text, "%s%s" % [recipe.name, " x %d" % recipe.count if recipe.count > 1 else ""], 17, Board.ink_for(recipe.gives))
		Ui.label(text, Data.span(Workshop.minutes_for(p, recipe)) if p.room(id) >= recipe.level else "Needs level %d" % recipe.level, 14, Ui.DIM)
		var needs := Ui.column(card, 1)
		for need: String in recipe.needs:
			_need(needs, need, recipe.needs[need])
		Ui.button(card, "Make", func() -> void: act(Workshop.craft(p, recipe.id), "Started"), p.base.jobs.has(id) or p.room(id) < recipe.level or not p.has_all(recipe.needs))

func _busy(to: VBoxContainer, id: String) -> void:
	var job: Dictionary = p.base.jobs[id]
	var card := Ui.column(Ui.panel(to, Ui.RAISED))
	Ui.label(card, job.name, 18, Ui.GOLD)
	if job.left <= 0.0:
		Ui.button(card, "Collect", func() -> void: act(Workshop.collect(p, id), "It's in your stash"))
		return
	var l := Ui.label(card, "", 16)
	var text := func() -> String: return "%s left%s" % [Data.span(job.left), "" if Workshop.powered(p) or id in Data.all.hand_powered else ", four times that without power"]
	l.text = text.call()
	_live.append([l, text])
	Ui.bar(card, 1.0 - job.left / job.total)

func _power(to: VBoxContainer) -> void:
	var card := Ui.column(Ui.panel(to, Ui.RAISED))
	var l := Ui.label(card, "", 17)
	var text := func() -> String:
		if p.base.fuel <= 0.0:
			return "The tank is empty"
		return "%s of power left, and it's %s" % [Data.span(Workshop.fuel_left(p)), "running" if p.base.on else "switched off"]
	l.text = text.call()
	_live.append([l, text])
	Ui.bar(card, p.base.fuel / maxf(1.0, Workshop.tank(p)))
	var line := Ui.row(card)
	Ui.button(line, "Switch off" if p.base.on else "Switch on", func() -> void:
		p.base.on = not p.base.on
		act(""))
	Ui.button(line, "Pour in jerry cans (%d in the stash)" % p.count("fuel"), func() -> void:
		act("" if Workshop.refuel(p) > 0 else "There is no room in the tank for a whole can."), p.count("fuel") == 0)
	Ui.check(card, "Refill it by itself from the stash", p.settings.auto_fuel, func(on: bool) -> void:
		p.settings.auto_fuel = on
		p.save())

func _farm(to: VBoxContainer, id: String) -> void:
	var card := Ui.column(Ui.panel(to, Ui.RAISED))
	var farm: Dictionary = p.base.farms[id]
	var hours := Workshop.farm_hours(id, p)
	Ui.label(card, "%s: %d ready, holds %d" % [Data.name_of(Data.all.farms[id].item), farm.ready, Data.all.farms[id].cap], 17)
	Ui.label(card, "One every %s" % Data.span(hours * 60) if hours < INF else "It needs a graphics card", 15, Ui.DIM)
	Ui.button(card, "Collect", func() -> void: act(Workshop.collect(p, id), "It's in your stash"), farm.ready == 0)
	if id == "crypto":
		Ui.button(card, "Install a graphics card (%d of %d fitted)" % [p.base.cards, p.effects().cards], func() -> void: act(Workshop.install_card(p)), p.count("gpu") == 0)

func _shrine(to: VBoxContainer) -> void:
	Ui.label(to, "Leave up to %d things on it. In %s something else is there instead, worth anywhere from half as much to a good deal more." % [Data.all.shrine.limit, Data.span(Data.all.shrine.minutes)], 15, Ui.DIM, true)
	var many := HFlowContainer.new()
	to.add_child(many)
	for item: Dictionary in p.stash.items:
		var b := Button.new()
		b.icon = Data.icon(item.id)
		b.expand_icon = true
		b.toggle_mode = true
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(76, 54)
		b.tooltip_text = "%s, %s" % [_named(item.id), Data.cash(Data.value(item))]
		b.button_pressed = _offering.has(item.uid)
		b.toggled.connect(func(on: bool) -> void:
			if on:
				_offering[item.uid] = true
			else:
				_offering.erase(item.uid))
		many.add_child(b)
	Ui.button(to, "Leave them there", func() -> void:
		var gifts: Array = _offering.keys()
		_offering = {}
		act(Workshop.offer(p, gifts), "Come back later"))

# ---- Skills ---------------------------------------------------------------

func _skills_page() -> void:
	var col := Ui.column(_body, 14)
	var tiles := Ui.row(col, 10)
	var r := p.record
	for pair: Array in [[r.raids, "raids"], [r.survived, "survived"], [r.streak, "in a row"], [r.kills, "people killed"], [Data.cash(r.best), "best haul"], ["%d m" % roundi(r.longest), "longest kill"]]:
		Ui.number(tiles, str(pair[0]), pair[1])
	var under := Ui.column(Ui.panel(col), 12)
	under.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	Ui.heading(under, "Skills, which grow as you use them")
	var rows := Ui.scroll(under)
	var many := GridContainer.new()
	many.columns = 2
	many.add_theme_constant_override("h_separation", 10)
	many.add_theme_constant_override("v_separation", 10)
	rows.add_child(many)
	for id: String in Data.all.skills:
		var info: Dictionary = Data.all.skills[id]
		var at := Profile.skill_level(p.skills.get(id, 0.0))
		var card := Ui.column(Ui.panel(many, Ui.RAISED, 14), 6)
		card.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
		var line := Ui.row(card)
		Ui.label(line, info.name, 18)
		Ui.gap(line)
		Ui.label(line, "Level %d" % at[0], 16, Ui.ACCENT if at[0] > 0 else Ui.DIM)
		Ui.bar(card, at[1])
		Ui.label(card, "%s. Grows from %s." % [info.gives[at[0]], info.from], 14, Ui.DIM, true)
	if not p.trophies.is_empty():
		Ui.label(rows, "Trophies: " + ", ".join(p.trophies.map(func(id: String) -> String: return Data.name_of(id))), 16, Ui.GOLD, true)

## One entry in the list on the left: a small drawing, a name, and how many things wait there.
class Tab extends Button:
	var kind := ""
	var words := ""
	var key := ""
	var count := 0:
		set(to):
			count = to
			queue_redraw()
	var on := false:
		set(to):
			on = to
			queue_redraw()

	func _init(what: String, text_of: String, number: String) -> void:
		kind = what
		words = text_of
		key = number
		focus_mode = FOCUS_NONE
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		custom_minimum_size.y = 48
		for state: String in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _draw() -> void:
		var over := is_hovered()
		if on or over:
			draw_rect(Rect2(Vector2.ZERO, size), Color(Ui.ACCENT, 0.13 if on else 0.06))
		if on:
			draw_rect(Rect2(0, 0, 4, size.y), Ui.ACCENT)
		var ink := Color.WHITE if on else (Ui.INK if over else Color(0.72, 0.72, 0.66))
		var mid := size.y / 2
		_glyph(Vector2(36, mid), Ui.ACCENT if on else ink)
		draw_string(Ui.font(true), Vector2(62, mid + 6), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
		if count > 0:
			var c := Ui.JOB if kind == "jobs" else Ui.GOLD
			draw_circle(Vector2(size.x - 28, mid), 11, c)
			draw_string(Ui.font(true), Vector2(size.x - 39, mid + 5), str(count), HORIZONTAL_ALIGNMENT_CENTER, 22, 13, Color(0.08, 0.07, 0.06))
		elif key != "":
			draw_string(Ui.font(), Vector2(size.x - 32, mid + 5), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.28))

	func _glyph(c: Vector2, ink: Color) -> void:
		var line := func(points: Array) -> void: draw_polyline(PackedVector2Array(points.map(func(q: Vector2) -> Vector2: return c + q)), ink, 1.8, true)
		match kind:
			"raid":
				draw_arc(c + Vector2(0, -3), 6, PI * 0.86, PI * 2.14, 20, ink, 1.8, true)
				line.call([Vector2(-5.6, -0.6), Vector2(0, 9), Vector2(5.6, -0.6)])
				draw_circle(c + Vector2(0, -3), 2, ink)
			"stash":
				line.call([Vector2(-9, -3), Vector2(-9, 8), Vector2(9, 8), Vector2(9, -3)])
				line.call([Vector2(-9, -3), Vector2(-9, -8), Vector2(9, -8), Vector2(9, -3), Vector2(-9, -3)])
				line.call([Vector2(-3, 1), Vector2(3, 1)])
			"vendors":
				line.call([Vector2(-8, -1), Vector2(-8, 8), Vector2(8, 8), Vector2(8, -1)])
				line.call([Vector2(-10, -2), Vector2(-7, -8), Vector2(7, -8), Vector2(10, -2), Vector2(-10, -2)])
				line.call([Vector2(-2, 8), Vector2(-2, 2), Vector2(3, 2), Vector2(3, 8)])
			"flea":
				line.call([Vector2(-9, -4), Vector2(8, -4), Vector2(4, -8)])
				line.call([Vector2(9, 4), Vector2(-8, 4), Vector2(-4, 8)])
			"jobs":
				line.call([Vector2(-7, -7), Vector2(-7, 9), Vector2(7, 9), Vector2(7, -7), Vector2(-7, -7)])
				draw_rect(Rect2(c + Vector2(-3, -10), Vector2(6, 5)), ink)
				for y: float in [-1.0, 4.0]:
					line.call([Vector2(-3.5, y), Vector2(3.5, y)])
			"hideout":
				line.call([Vector2(-10, 0), Vector2(0, -9), Vector2(10, 0)])
				line.call([Vector2(-7, -1), Vector2(-7, 8), Vector2(7, 8), Vector2(7, -1)])
			"skills":
				draw_arc(c + Vector2(0, -4), 4.5, 0, TAU, 20, ink, 1.8, true)
				draw_arc(c + Vector2(0, 11), 8.5, PI * 1.08, PI * 1.92, 16, ink, 1.8, true)
			"settings":
				for i in 3:
					var y := -6.0 + i * 6.0
					line.call([Vector2(-9, y), Vector2(9, y)])
					draw_circle(c + Vector2([3.0, -4.0, 5.0][i], y), 3, ink)
			"quit":
				draw_arc(c, 7.5, -PI * 0.3, PI * 1.3, 24, ink, 1.8, true)
				line.call([Vector2(0, -10), Vector2(0, -2)])
