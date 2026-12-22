class_name Menu
extends Control
## Everything between raids: getting ready, the stash, vendors, the flea market, jobs, the hideout and skills.

const TABS := [["raid", "Raid"], ["stash", "Stash"], ["vendors", "Vendors"], ["flea", "Flea market"], ["jobs", "Jobs"], ["hideout", "Hideout"], ["skills", "Skills"]]

var game: Node
var p: Profile:
	get:
		return game.profile
var tab := "raid"
var report := {}
var _tabs := {}
var _who := Label.new()
var _level: ProgressBar
var _money := Label.new()
var _body: MarginContainer
var _note := Label.new()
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
	var back := ColorRect.new()
	back.color = Color(0.03, 0.034, 0.03, 0.82)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var all := VBoxContainer.new()
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 22)
	all.add_theme_constant_override("separation", 12)
	add_child(all)
	var top := Ui.row(all, 10)
	Ui.label(top, "GREYLINE", 30)
	var space := Control.new()
	space.custom_minimum_size.x = 14
	top.add_child(space)
	for t: Array in TABS:
		_tabs[t[0]] = Ui.button(top, t[1], show_tab.bind(t[0]))
	Ui.gap(top)
	var who := Ui.column(top, 3)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_child(_who)
	_level = Ui.bar(who, 0.0, 150)
	_money.add_theme_font_size_override("font_size", 24)
	_money.add_theme_color_override("font_color", Ui.GOLD)
	top.add_child(_money)
	Ui.button(top, "Settings", func() -> void: game.screens.open("SETTINGS", "", game.CONTROLS))
	_body = MarginContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(_body)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", 17)
	all.add_child(_note)

func open(with := {}) -> void:
	report = with
	visible = true
	_news(p.catch_up())
	show_tab("raid")

func say(text: String) -> void:
	_note.text = text
	_note_left = 5.0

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
	_note.modulate.a = clampf(_note_left, 0.0, 1.0)
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 1.0
	var news := p.catch_up()
	if not news.is_empty() and (_board == null or _board.held.is_empty()):
		_news(news)
		show_tab(tab)
	for pair: Array in _live:
		if is_instance_valid(pair[0]):
			pair[0].text = pair[1].call()
	_top()

func _top() -> void:
	_who.text = "Level %d" % p.level
	_level.value = float(p.xp) / Profile.xp_need(p.level)
	_money.text = Data.cash(p.money)

func show_tab(which: String) -> void:
	# Stay where the list was scrolled to when only something on it changed.
	var at := []
	if which == tab:
		at = _body.find_children("*", "ScrollContainer", true, false).map(func(s: ScrollContainer) -> int: return s.scroll_vertical)
	var picked := _board.selected if _board != null and which == tab else 0
	tab = which
	_live.clear()
	_board = null
	Ui.clear(_body)
	for id: String in _tabs:
		_tabs[id].modulate = Color(1.25, 1.2, 0.95) if id == tab else Color(0.85, 0.85, 0.85)
	_tabs.jobs.text = "Jobs *" if p.open_jobs().any(func(t: Dictionary) -> bool: return p.task_state(t).ready) else "Jobs"
	_tabs.hideout.text = "Hideout *" if not Workshop.waiting(p).is_empty() else "Hideout"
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
	var page := Ui.row(_body, 14)
	var left := Ui.column(Ui.panel(page), 10)
	left.custom_minimum_size.x = 420
	var where := Ui.row(left, 6)
	for id: String in game.MAPS:
		var b := Ui.button(where, Data.all.maps[id], func() -> void:
			game.load_map(id)
			p.settings.map = id
			act(""))
		b.modulate = Color(1.25, 1.2, 0.95) if id == game.map else Color(0.75, 0.75, 0.75)
		b.add_theme_font_size_override("font_size", 20)
	Ui.label(left, "%s You have %d minutes to leave by one of the green smokes. Whatever isn't in your pouch is lost if you die." % [game.world.about, Data.all.limit / 60], 16, Ui.DIM, true)
	var gun: Variant = p.kit.gun if p.kit.gun != null else p.kit.second
	if gun == null:
		Ui.label(left, "You have no gun. You'll be lent a pistol, a vest and some supplies, and the loan goes back afterwards.", 15, Ui.GOLD, true)
	else:
		Ui.label(left, "%s with %d rounds" % [Data.name_of(gun.id), p.rounds_for(gun) + gun.loaded.n], 16, Ui.BAD if p.rounds_for(gun) < 30 else Ui.INK)
	Ui.label(left, "%s, %s" % [Data.name_of(p.kit.armor.id) if p.kit.armor != null else "No armor", Data.name_of(p.kit.helmet.id).to_lower() if p.kit.helmet != null else "no helmet"], 16)
	Ui.label(left, "%d bandages, %d medkits, %d grenades" % [Carry.count(p, "bandage"), Carry.count(p, "medkit"), Carry.count(p, "grenade")], 16)
	Ui.button(left, "Fill the gaps: gear, rounds and supplies", func() -> void:
		var before := p.money
		p.gear_up()
		act("", "Packed. That cost %s" % Data.cash(before - p.money) if p.money < before else "Packed from your stash"))
	for pair: Array in [["eat", "ration", "Eat a ration first: 25% more experience"], ["stim", "stims", "Take stims: 20% less damage taken"]]:
		if p.count(pair[1]) > 0:
			Ui.check(left, pair[2], p.settings[pair[0]], func(on: bool) -> void:
				p.settings[pair[0]] = on
				p.save())
	var sky: Dictionary = Data.all.weather[p.next.weather]
	var rumors: Array = p.next.rumors.filter(func(id: String) -> bool: return game.world.places.any(func(at: Dictionary) -> bool: return at.id == Data.all.bosses[id].home))
	Ui.label(left, "Expect %s.%s" % [{ clear = "a grey, dry day" }.get(p.next.weather, sky.name.to_lower()), "" if rumors.is_empty() else " " + " ".join(rumors.map(func(id: String) -> String: return Data.all.bosses[id].rumor))], 16, Ui.GOLD, true)
	Ui.check(left, "Go at night: harder to see and be seen, more experience", p.settings.night, func(on: bool) -> void:
		p.settings.night = on
		act(""))
	if p.settings.night and p.kit.eyes == null:
		Ui.label(left, "You have no torch or goggles.", 15, Ui.BAD)
	var cover := Ui.row(left)
	Ui.label(cover, "Insurance", 15, Ui.DIM)
	var pick := OptionButton.new()
	pick.focus_mode = FOCUS_NONE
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
	Ui.gap(left)
	var go := Ui.button(left, "START THE RAID", func() -> void:
		game.start())
	go.add_theme_font_size_override("font_size", 24)
	var rest := ceili(p.scav_minutes())
	var drift := Ui.button(left, "Drifter run, ready in %d min" % rest if rest > 0 else "Drifter run: a stranger's gear, nothing of yours at risk", func() -> void:
		game.start(p.scav_setup()))
	drift.disabled = rest > 0
	var middle := Ui.panel(page)
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	if report.is_empty():
		_front(middle)
	else:
		_report_card(Ui.scroll(middle))

## The map on one side of the fold, your record and the controls on the other.
func _front(to: Control) -> void:
	var tabs := TabContainer.new()
	to.add_child(tabs)
	var map := Chart.new()
	map.game = game
	map.live = false
	map.name = "Map"
	tabs.add_child(map)
	var record := Ui.scroll(tabs)
	tabs.set_tab_title(1, "Record and controls")
	_record_card(record)

func _record_card(to: VBoxContainer) -> void:
	Ui.label(to, "Your record", 24)
	var r := p.record
	Ui.label(to, "Raids  %d\nSurvived  %d\nPeople killed  %d\nRaids survived in a row  %d\nBest haul  %s\nLongest kill  %d m" % [r.raids, r.survived, r.kills, r.streak, Data.cash(r.best), roundi(r.longest)], 17)
	if not p.claims.is_empty():
		Ui.label(to, "Insurance is out looking for %d of your things." % p.claims.size(), 15, Ui.DIM)
	Ui.label(to, "Controls", 24)
	Ui.label(to, game.CONTROLS, 17, Ui.INK, true)

func _report_card(to: VBoxContainer) -> void:
	var r := report
	Ui.label(to, ("YOUR DRIFTER MADE IT" if r.survived else "YOUR DRIFTER DIED") if r.scav else "YOU GOT OUT" if r.survived else "YOU DIED", 34, Ui.GOOD if r.survived else Ui.BAD)
	if not r.survived:
		var how := "You bled out"
		if r.killer == "the clock":
			how = "You ran out of time"
		elif r.killer == "gave up":
			how = "You gave up"
		elif r.killer != "":
			how = "Killed by %s" % (r.killer if r.killer.begins_with("The ") or r.killer.begins_with("your") or r.killer.begins_with("Mother") else "a " + r.killer.to_lower())
		Ui.label(to, (how + (". Nothing of yours was lost." if r.scav else ". What you wore and carried is gone, apart from your pouch.")), 16, Ui.DIM, true)
	var accuracy := roundi(100.0 * r.hits / r.shots) if r.shots > 0 else 0
	Ui.label(to, "Time %d:%02d     Killed %d     Accuracy %d%%     Searched %d     Experience %d" % [int(r.time) / 60, int(r.time) % 60, r.kill_list.size(), accuracy, r.searched, r.xp], 16)
	if r.get("levels", 0) > 0:
		Ui.label(to, "You reached level %d" % p.level, 18, Ui.GOLD)
	for id: String in r.skills:
		Ui.label(to, "%s is now level %d" % [Data.all.skills[id].name, r.skills[id]], 15, Ui.GOOD)
	for line: String in r.tasks:
		Ui.label(to, line, 15, Ui.JOB)
	if not r.items.is_empty():
		Ui.label(to, "Brought home, worth %s" % Data.cash(r.worth), 18)
		var many := HFlowContainer.new()
		to.add_child(many)
		for item: Dictionary in r.items:
			var one := Ui.panel(many, Color(Data.rarity(item.id) * 0.25, 1.0), 5)
			one.tooltip_text = _named(item.id)
			var icon := Ui.picture(one, item.id, Vector2(76, 50))
			icon.mouse_filter = MOUSE_FILTER_IGNORE
			if not p.knows(item.id):
				icon.modulate = Color(0, 0, 0, 0.85)
	if r.get("overflow", 0) > 0:
		Ui.label(to, "%d things didn't fit in the stash and were sold." % r.overflow, 15, Ui.DIM)
	if r.get("sold", 0) > 0:
		Ui.label(to, "Things nothing needs were sold for %s." % Data.cash(r.sold), 15, Ui.DIM)
	for item: Dictionary in r.recovered:
		Ui.label(to, "Friends brought back your %s" % Data.name_of(item.id), 15, Ui.GOOD)
	if r.insured > 0:
		Ui.label(to, "Insurance is looking for the rest. Anything found is back in %s." % Data.span(r.insured), 15, Ui.DIM)
	Ui.label(to, "How it ran: " + r.ran.replace("\n", ", "), 13, Ui.DIM, true)

func _named(id: String) -> String:
	return Data.name_of(id) if p.knows(id) else "Unknown item"

# ---- Stash ----------------------------------------------------------------

func _stash_page() -> void:
	var page := Ui.row(_body, 14)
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
	_board.gear(Ui.scroll(Ui.panel(page), 390))
	var middle := Ui.column(Ui.panel(page))
	var line := Ui.row(middle)
	Ui.label(line, "Stash", 22)
	Ui.gap(line)
	Ui.button(line, "Tidy up", func() -> void:
		Carry.tidy(p.stash)
		act(""))
	Ui.button(line, "Empty the backpack", func() -> void:
		p.unload()
		act(""))
	var unknown: Array = p.stash.items.filter(func(i: Dictionary) -> bool: return not p.knows(i.id))
	if not unknown.is_empty():
		Ui.button(middle, "Examine %d new things" % unknown.size(), func() -> void:
			var gain := 0
			for i: Dictionary in unknown:
				gain += p.examine(i.id)
			act("", "Identified them all for %d experience" % roundi(gain * p.effects().xpGain)))
	_board.grid_view(Ui.scroll(middle, Board.CELL * p.stash.w + 14), "stash")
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
	var page := Ui.row(_body, 14)
	var list := Ui.scroll(Ui.panel(page), 260)
	for id: String in Data.all.vendors:
		var v: Dictionary = Data.all.vendors[id]
		var open_now := p.vendor_open(id)
		var b := Ui.button(list, "%s\n%s" % [v.name, "%s, trust %d" % [v.job, p.trust(id)] if open_now else "Not open to you yet"], func() -> void:
			_vendor = id
			show_tab("vendors"))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.modulate = Color(1.25, 1.2, 0.95) if id == _vendor else (Color.WHITE if open_now else Color(0.6, 0.6, 0.6))
	var v: Dictionary = Data.all.vendors[_vendor]
	var shop := Ui.panel(page)
	shop.size_flags_horizontal = SIZE_EXPAND_FILL
	var col := Ui.column(shop)
	Ui.label(col, v.name, 26)
	Ui.label(col, v.about, 16, Ui.DIM, true)
	if not p.vendor_open(_vendor):
		var needs: Dictionary = v.opens
		var words := "Opens at level %d" % needs.get("level", 1)
		if needs.has("job"):
			var job: Array = Data.all.tasks.filter(func(t: Dictionary) -> bool: return t.id == needs.job)
			words += ", after the job \"%s\"" % job[0].name
		Ui.label(col, words + ".", 18, Ui.GOLD)
	var rows := Ui.scroll(col)
	var stock := p.stock_of(_vendor)
	stock.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.trust < b.trust if a.trust != b.trust else false)
	for offer: Dictionary in stock:
		var card := Ui.row(Ui.panel(rows, Ui.RAISED, 6), 12)
		Ui.picture(card, offer.item.id, Vector2(110, 50))
		var text := Ui.column(card, 1)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		var fitted := ""
		for m: String in offer.item.get("mods", {}).values():
			fitted += " + " + Data.name_of(m).to_lower()
		Ui.label(text, Data.name_of(offer.item.id) + fitted, 17, Board.ink_for(offer.item.id))
		Ui.label(text, "  ".join(Board.facts(offer.item).slice(0, 1) + [Data.items[offer.item.id].use]) if offer.item.has("mods") else Data.items[offer.item.id].use, 13, Ui.DIM, true)
		Ui.label(card, "%d left" % offer.left, 14, Ui.DIM)
		if not offer.trade.is_empty():
			var trade := Ui.column(card, 1)
			for id: String in offer.trade:
				_need(trade, id, offer.trade[id])
		var words := "Buy  %s" % Data.cash(offer.price) if offer.trade.is_empty() else "Trade"
		if offer.locked:
			words = "Trust %d" % offer.trust
		var b := Ui.button(card, words, func() -> void: act(p.buy(offer), "Bought. It's in your stash"), offer.locked or offer.left <= 0 or offer.price > p.money or not p.has_all(offer.trade))
		b.custom_minimum_size.x = 140

# ---- Flea market ----------------------------------------------------------

func _flea_page() -> void:
	var col := Ui.column(Ui.panel(_body))
	Ui.label(col, "Flea market", 26)
	if not p.flea_open():
		Ui.label(col, "Opens at level %d. Other traders sell what vendors won't, at whatever price they feel like." % Data.all.flea.level, 17, Ui.DIM, true)
		return
	if not p.market.mine.is_empty():
		Ui.label(col, "Your offers", 18)
		for offer: Dictionary in p.market.mine:
			var line := Ui.row(col)
			Ui.picture(line, offer.item.id, Vector2(60, 34))
			Ui.label(line, "%s for %s" % [Data.name_of(offer.item.id), Data.cash(offer.price)])
			Ui.button(line, "Take it back", func() -> void: act(p.flea_cancel(offer)))
	var kinds := Ui.row(col, 4)
	for kind: String in ["all", "wanted", "gun", "mod", "armor", "helmet", "pack", "material", "medical", "food", "valuable", "key"]:
		var b := Ui.button(kinds, { all = "All", wanted = "What you need" }.get(kind, Data.all.kinds.get(kind, kind)), func() -> void:
			_filter = kind
			show_tab("flea"))
		b.add_theme_font_size_override("font_size", 13)
		b.modulate = Color(1.25, 1.2, 0.95) if kind == _filter else Color.WHITE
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
	var col := Ui.column(Ui.panel(_body))
	Ui.label(col, "Jobs    %d of %d done" % [p.tasks.done.size(), Data.all.tasks.size()], 26)
	Ui.label(col, "Finishing jobs earns trust, and trust gets you better stock. Things to hand in come from your stash.", 15, Ui.DIM)
	var rows := Ui.scroll(col)
	for task: Dictionary in p.open_jobs():
		var state := p.task_state(task)
		var line := Ui.row(Ui.panel(rows, Ui.RAISED, 12), 18)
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
		Ui.button(side, "Hand it in" if task.goal.type == "bring" else "Finish", func() -> void: act(p.finish_task(task), "Job done: " + task.name), not state.ready)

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
	var page := Ui.row(_body, 14)
	var list := Ui.scroll(Ui.panel(page), 330)
	var ready := Workshop.waiting(p)
	for group: String in Data.all.groups:
		Ui.label(list, Data.all.groups[group], 17, Ui.DIM)
		for id: String in Data.all.rooms:
			var info: Dictionary = Data.all.rooms[id]
			if info.group != group:
				continue
			var to := p.next_level(id)
			var can: bool = not to.is_empty() and not p.base.builds.has(id) and p.missing_for(id).is_empty() and p.money >= to.money and p.has_all(to.needs)
			var state := "level %d of %d" % [p.room(id), info.levels.size()] if p.room(id) > 0 else "not built"
			if id in ready:
				state = "ready to collect"
			elif p.base.builds.has(id):
				state = "being built"
			elif p.base.jobs.has(id):
				state += ", busy"
			var b := Ui.button(list, "%s    %s" % [info.name, state], func() -> void:
				_room = id
				show_tab("hideout"))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 14)
			b.modulate = Color(1.3, 1.22, 0.9) if id == _room else (Color(1.0, 1.15, 0.9) if can or id in ready else Color(0.8, 0.8, 0.8))
	var right := Ui.panel(page)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	_room_card(Ui.scroll(right), _room)

func _room_card(to: VBoxContainer, id: String) -> void:
	var info: Dictionary = Data.all.rooms[id]
	Ui.label(to, info.name, 28)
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
		Ui.button(card, "Build for %s%s" % [Data.cash(next.money), ", takes " + Data.span(next.minutes) if next.minutes > 0 else ""], func() -> void: act(p.upgrade(id), "Started" if next.minutes > 0 else "Built"),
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
	var col := Ui.column(Ui.panel(_body))
	Ui.label(col, "Skills", 26)
	Ui.label(col, "They grow by doing.", 16, Ui.DIM)
	var rows := Ui.scroll(col)
	for id: String in Data.all.skills:
		var info: Dictionary = Data.all.skills[id]
		var at := Profile.skill_level(p.skills.get(id, 0.0))
		var line := Ui.row(Ui.panel(rows, Ui.RAISED, 12), 18)
		var text := Ui.column(line, 2)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		Ui.label(text, "%s    level %d" % [info.name, at[0]], 19)
		Ui.label(text, "Grows from %s" % info.from, 14, Ui.DIM)
		Ui.label(text, info.gives[at[0]], 15, Ui.GOOD)
		Ui.bar(line, at[1], 260)
	if not p.trophies.is_empty():
		Ui.label(rows, "Trophies: " + ", ".join(p.trophies.map(func(id: String) -> String: return Data.name_of(id))), 16, Ui.GOLD, true)
