class_name Profile
extends RefCounted
## Everything you own between raids, and every change you can make to it. Times are in minutes.

const FILE := "user://profile.dat"
const STASH_W := 10
const STASH_ROWS := 16
## Boxes of rounds packed for each weapon when gearing up.
const PACKED_BOXES := 2
## Of each kind of gear, how many of the best are kept when the stash gets full.
const SPARE_GEAR := 3
const SKILL_NEED := [60, 45]
const KILL_XP := { scav = 40, deserter = 65, guard = 95, crew = 110, rival = 130 }
## Experience for working out what something is.
const EXAMINE_XP := { common = 8, uncommon = 15, rare = 30, epic = 60, legendary = 200 }

var money := 25000
var xp := 0
var level := 1
var rooms := {}
var skills := {}
var luck := { misses = 0, found = 0 }
var trophies := []
## Kinds of item you have examined, so you know them on sight.
var known := {}
var stash := Carry.grid(STASH_W, STASH_ROWS)
var kit := Carry.empty_kit(Carry.grid(2, 2))
var tasks := { done = [], progress = {} }
var stock := { at = 0.0, left = {} }
var market := Market.fresh()
var record := { raids = 0, survived = 0, kills = 0, streak = 0, best = 0, longest = 0.0, scavs = 0 }
var base := {}
var claims := []
var scav_at := 0.0
var settings := { auto_sell = true, auto_fuel = true, eat = false, stim = false, night = false, map = "valley", cover = "none" }
var next := {}
## Cover paid for the raid under way.
var cover := ""
## Tests keep their profiles off the disk.
var quiet := false
var _effects := {}

const SAVED := ["money", "xp", "level", "rooms", "skills", "luck", "trophies", "known", "stash", "kit", "tasks", "stock", "market", "record", "base", "claims", "scav_at", "settings", "next", "cover"]

static func now() -> float:
	return Time.get_unix_time_from_system() / 60.0

static func load_or_new() -> Profile:
	var p := Profile.new()
	for path: String in [FILE, FILE + ".old"]:
		var file := FileAccess.open(path, FileAccess.READ)
		var saved: Variant = file.get_var() if file and file.get_length() > 8 else null
		if saved is Dictionary:
			for key: String in SAVED:
				if not saved.has(key):
					continue
				if key == "settings":
					p.settings.merge(saved.settings, true)
				else:
					p.set(key, saved[key])
			for item: Dictionary in p.everything():
				Data.reserve(item.uid)
			p.begin()
			return p
	p.first()
	return p

func save() -> void:
	if quiet:
		return
	var out := {}
	for key: String in SAVED:
		out[key] = get(key)
	var file := FileAccess.open(FILE + ".new", FileAccess.WRITE)
	if file == null:
		return
	file.store_var(out)
	file.close()
	# The last good save is kept, in case the machine stops halfway through.
	var dir := DirAccess.open("user://")
	if dir.file_exists(FILE.get_file()):
		dir.rename(FILE.get_file(), FILE.get_file() + ".old")
	dir.rename(FILE.get_file() + ".new", FILE.get_file())

## A new player owns what they are wearing. The stash starts empty.
func first() -> void:
	base = Workshop.fresh(now())
	kit.gun = Data.make("kr5", { sight = "dot" })
	kit.gun.loaded = { type = "std", n = 30 }
	kit.armor = Data.make("vest2")
	Carry.wear_pack(kit, Data.make("field"))
	for id: String in ["rifle_std", "rifle_std", "rifle_std", "bandage", "medkit"]:
		Carry.auto_put(kit.pockets, Data.make(id))
	for id: String in ["kr5", "dot", "vest2", "field", "rifle_std", "pistol_std", "shell_std", "bandage", "medkit", "pm9"]:
		known[id] = true
	begin()

func begin() -> void:
	if next.is_empty():
		_look_ahead()
	refresh()

## Every item anywhere, so new ids don't clash with old ones.
func everything() -> Array:
	var out: Array = stash.items + kit.pack_grid.items + kit.pockets.items + kit.pouch.items
	for slot: String in Carry.SLOTS:
		if kit[slot] != null:
			out.append(kit[slot])
	for list: Array in [market.listings, market.mine, claims]:
		for l: Dictionary in list:
			out.append(l.item)
	for job: Dictionary in base.get("jobs", {}).values():
		out.append_array(job.get("items", []))
	return out

# ---- What the hideout and skills give -------------------------------------

func room(id: String) -> int:
	return rooms.get(id, 0)

static func skill_level(points: float) -> Array:
	var n := 0
	while n < Data.all.skill_cap and points >= SKILL_NEED[0] + n * SKILL_NEED[1]:
		points -= SKILL_NEED[0] + n * SKILL_NEED[1]
		n += 1
	return [n, 1.0 if n >= Data.all.skill_cap else points / (SKILL_NEED[0] + n * SKILL_NEED[1])]

func skill(id: String) -> int:
	return skill_level(skills.get(id, 0.0))[0]

func effects() -> Dictionary:
	return _effects

## Works out the effects again, after anything that could change them.
func refresh() -> void:
	var out: Dictionary = Data.all.effects.duplicate()
	out.haggle = 1.0
	var on := Workshop.powered(self)
	for id: String in Data.all.rooms:
		var info: Dictionary = Data.all.rooms[id]
		if room(id) == 0 or (info.get("power", false) and not on and id != "crypto"):
			continue
		var gives: Dictionary = info.levels[room(id) - 1].effect
		for key: String in gives:
			if key in ["rows", "thrift", "recover", "pouch", "tank", "cards"]:
				out[key] += gives[key]
			else:
				out[key] *= gives[key]
	for id: String in Data.all.skills:
		var gives: Dictionary = Data.all.skills[id].effect[skill(id)]
		for key: String in gives:
			out[key] *= gives[key]
	_effects = out
	stash.h = STASH_ROWS + out.rows
	kit.pouch.w = Data.all.pouches[out.pouch].w
	kit.pouch.h = Data.all.pouches[out.pouch].h

## Runs whatever happened since last time. Returns lines of news.
func catch_up() -> Array:
	var t := now()
	var news := Workshop.run(self, t)
	claims = claims.filter(func(c: Dictionary) -> bool:
		if c.at > t or not Carry.auto_put(stash, c.item):
			return true
		news.append("Insurance returned your %s" % Data.name_of(c.item.id))
		return false)
	if t - stock.at > Data.all.restock:
		stock = { at = t, left = {} }
	for s: Dictionary in Market.move(market, t):
		money += s.price
		market.log.push_front({ id = s.item.id, price = s.price, buyer = s.buyer })
		news.append("%s bought your %s for %s" % [s.buyer, Data.name_of(s.item.id), Data.cash(s.price)])
	market.log.resize(mini(market.log.size(), 12))
	refresh()
	return news

# ---- Moving gear around ---------------------------------------------------

func grids() -> Dictionary:
	var out := Carry.grids_of(kit)
	out.stash = stash
	return out

func spill(item: Dictionary) -> bool:
	return Carry.auto_put(stash, item)

func unload() -> void:
	for item: Dictionary in kit.pack_grid.items.duplicate():
		Carry.move(self, item.uid, "stash")

func unequip(slot: String) -> String:
	if kit[slot] == null:
		return ""
	if slot == "pack":
		unload()
	return Carry.move(self, kit[slot].uid, "stash")

func repair_cost(item: Dictionary) -> int:
	var full := Data.full_points(item.id)
	return roundi(Data.items[item.id].value * 0.45 * (1.0 - item.points / full) * _effects.repair) if full > 0.0 else 0

func repair(item: Dictionary) -> String:
	var cost := repair_cost(item)
	if cost > money:
		return "You can't afford that."
	money -= cost
	item.points = Data.full_points(item.id)
	return ""

func knows(id: String) -> bool:
	return known.has(id)

## Works out what something is, and returns the experience for it.
func examine(id: String) -> int:
	if known.has(id):
		return 0
	known[id] = true
	var gain: int = EXAMINE_XP[Data.items[id].rarity]
	add_xp(gain)
	return gain

# ---- What things are wanted for -------------------------------------------

func open_jobs() -> Array:
	var out := []
	var offered := {}
	for task: Dictionary in Data.all.tasks:
		if not task.id in tasks.done and not offered.has(task.vendor):
			offered[task.vendor] = true
			if vendor_open(task.vendor):
				out.append(task)
	return out

func _job_needs(id: String) -> int:
	return open_jobs().reduce(func(n: int, t: Dictionary) -> int: return n + t.goal.get("items", {}).get(id, 0), 0)

func job_wants(id: String) -> bool:
	return _job_needs(id) > count(id)

func next_level(id: String, levels := rooms) -> Dictionary:
	var at: int = levels.get(id, 0)
	var list: Array = Data.all.rooms[id].levels
	return list[at] if at < list.size() else {}

## What still has to happen before the next level can be built.
func missing_for(id: String, levels := rooms) -> Array:
	var to := next_level(id, levels)
	var out := []
	if to.is_empty():
		return out
	for other: String in to.after:
		if levels.get(other, 0) < to.after[other]:
			out.append("%s level %d" % [Data.all.rooms[other].name, to.after[other]])
	if level < to.rank:
		out.append("player level %d" % to.rank)
	return out

func _planned() -> Dictionary:
	var out := rooms.duplicate()
	for id: String in base.builds:
		out[id] = out.get(id, 0) + 1
	return out

## How many more of an item the hideout and open jobs want than you have.
func wants(id: String) -> int:
	var n := _job_needs(id)
	var levels := _planned()
	for r: String in Data.all.rooms:
		if missing_for(r, levels).is_empty():
			n += next_level(r, levels).get("needs", {}).get(id, 0)
	return maxi(0, n - count(id))

## How many of an item are worth holding on to, looking a little further ahead.
func _keep(id: String) -> int:
	var n := _job_needs(id)
	var levels := _planned()
	for r: String in Data.all.rooms:
		var to := next_level(r, levels)
		if not to.is_empty() and to.rank <= level + 3:
			n += to.needs.get(id, 0)
	var most := 0
	for c: Dictionary in Data.all.crafts:
		if room(c.station) >= c.level:
			most = maxi(most, c.needs.get(id, 0))
	return n + most + int({ gpu = 12, fuel = 3, ration = 4, stims = 4, moonshine = 2, tag = 6, coin = 1 }.get(id, 0 if Data.kind(id) == "valuable" else 1))

func count(id: String) -> int:
	return stash.items.reduce(func(n: int, i: Dictionary) -> int: return n + int(i.id == id), 0)

func has_all(needs: Dictionary) -> bool:
	return needs.keys().all(func(id: String) -> bool: return count(id) >= needs[id])

func spend(needs: Dictionary) -> void:
	for id: String in needs:
		for i in needs[id]:
			for item: Dictionary in stash.items:
				if item.id == id:
					Carry.remove(stash, item)
					break

# ---- Hideout --------------------------------------------------------------

func upgrade(id: String) -> String:
	if base.builds.has(id):
		return "It is already being built."
	var to := next_level(id)
	if to.is_empty():
		return "%s is finished." % Data.all.rooms[id].name
	var missing := missing_for(id)
	if not missing.is_empty():
		return "Needs %s first." % " and ".join(missing)
	if money < to.money:
		return "You can't afford that yet."
	if not has_all(to.needs):
		return "You are missing materials."
	money -= to.money
	spend(to.needs)
	if to.minutes > 0:
		base.builds[id] = { left = float(to.minutes), total = float(to.minutes) }
	else:
		finish_build(id)
	return ""

func finish_build(id: String) -> void:
	rooms[id] = room(id) + 1
	# A new generator comes with something in the tank.
	if id == "generator" and rooms.generator == 1:
		base.fuel = 120.0
	upkeep(20)
	refresh()

## Building and crafting teach the hideout skill.
func upkeep(minutes: float) -> void:
	skills.upkeep = skills.get("upkeep", 0.0) + 8.0 + minf(60.0, minutes * 0.5)

# ---- Vendors --------------------------------------------------------------

func trust(vendor: String) -> int:
	var done: int = Data.all.tasks.filter(func(t: Dictionary) -> bool: return t.vendor == vendor and t.id in tasks.done).size()
	return mini(3, 1 + floori(done / 1.5))

func vendor_open(vendor: String) -> bool:
	var needs: Dictionary = Data.all.vendors[vendor].get("opens", {})
	return level >= needs.get("level", 1) and (not needs.has("job") or needs.job in tasks.done)

func stock_of(vendor: String) -> Array:
	var out := []
	for row: Array in Data.all.vendors[vendor].stock:
		var extra: Dictionary = row[3] if row.size() > 3 else {}
		var item := Data.make(row[0], extra.get("mods", {}))
		var trade: Dictionary = extra.get("trade", {})
		out.append({ item = item, trust = row[1], trade = trade, locked = not vendor_open(vendor) or row[1] > trust(vendor), vendor = vendor,
			left = stock.left.get("%s.%s" % [vendor, row[0]], row[2]), price = 0 if not trade.is_empty() else _price(item) })
	return out

func _price(item: Dictionary) -> int:
	return roundi(Data.value(item) * float(Data.all.markup[Data.items[item.id].rarity]) * float(Data.all.scarcity[item.id]))

func buy(offer: Dictionary) -> String:
	if offer.locked:
		return "Needs trust level %d." % offer.trust
	if offer.left <= 0:
		return "Sold out until the next restock."
	if offer.price > money:
		return "You can't afford that."
	if not has_all(offer.trade):
		return "You don't have what they want for it."
	var item := Data.make(offer.item.id, offer.item.get("mods", {}))
	if not Carry.auto_put(stash, item):
		return "The stash is full."
	money -= offer.price
	spend(offer.trade)
	known[item.id] = true
	stock.left["%s.%s" % [offer.vendor, item.id]] = offer.left - 1
	return ""

## The best vendor offer for an item, as { vendor, price }.
func best_offer(item: Dictionary) -> Dictionary:
	var best := 0.0
	var who := "fixer"
	for id: String in Data.all.vendors:
		var pays: float = Data.all.vendors[id].buys.get(Data.kind(item.id), 0.0)
		if pays > best and vendor_open(id):
			best = pays
			who = id
	return { vendor = who, price = roundi(Data.value(item) * minf(0.9, best * _effects.haggle)) }

func sell(uid: int) -> String:
	var found := Carry.find(self, uid)
	if found.is_empty():
		return "That is gone."
	if found.slot == "pack":
		unload()
		if not kit.pack_grid.items.is_empty():
			return "Empty the backpack first."
	var price: int = best_offer(found.item).price
	if found.slot == "pack":
		Carry.wear_pack(kit, null)
	elif found.slot != "":
		kit[found.slot] = null
	else:
		Carry.remove(found.grid, found.item)
	money += price
	skills.haggling = skills.get("haggling", 0.0) + minf(12.0, 1.0 + price / 1500.0)
	return ""

## Things from the stash that nothing needs. Spare gear only counts once the stash is getting full.
func junk() -> Array:
	var seen := {}
	var keep := {}
	var best := {}
	var crowded: bool = Carry.used(stash) > stash.w * stash.h * 0.7
	if crowded:
		var sorted: Array = stash.items.duplicate()
		sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Data.value(a) > Data.value(b))
		for item: Dictionary in sorted:
			var key := item.id as String if Data.kind(item.id) == "mod" else Data.kind(item.id)
			best.get_or_add(key, []).append(item.uid)
	return stash.items.filter(func(item: Dictionary) -> bool:
		var id: String = item.id
		var kind := Data.kind(id)
		if crowded and kind in Carry.SLOTS:
			return best[kind].find(item.uid) >= SPARE_GEAR
		if crowded and kind == "mod":
			return best[id].find(item.uid) >= 2
		seen[id] = seen.get(id, 0) + 1
		if kind == "key" or Data.is_spent(item):
			return crowded and seen[id] > (2 if kind == "key" else 6)
		if not kind in ["valuable", "material", "medical", "food"]:
			return false
		if not keep.has(id):
			keep[id] = _keep(id)
		return seen[id] > keep[id])

func sell_junk() -> int:
	var before := money
	for item: Dictionary in junk():
		sell(item.uid)
	return money - before

# ---- Jobs -----------------------------------------------------------------

func task_state(task: Dictionary) -> Dictionary:
	var goal: Dictionary = task.goal
	var have := 0
	var need := 0
	if goal.type == "bring":
		for id: String in goal.items:
			have += mini(goal.items[id], count(id))
			need += goal.items[id]
	else:
		need = goal.count
		have = mini(need, room(goal.room) if goal.type == "build" else tasks.progress.get(task.id, 0))
	return { have = have, need = need, ready = have >= need }

## Moves jobs that count things done outside a raid.
func count_job(type: String, what: String) -> void:
	for task: Dictionary in open_jobs():
		if task.goal.type == type and task.goal.get("station", what) == what:
			tasks.progress[task.id] = tasks.progress.get(task.id, 0) + 1

func finish_task(task: Dictionary) -> String:
	if task.id in tasks.done or not task_state(task).ready:
		return "That job isn't finished yet."
	spend(task.goal.get("items", {}))
	if task.has("item"):
		known[task.item] = true
		if not Carry.auto_put(stash, Data.make(task.item, { sight = "scope8" } if task.item == "longbow" else {})):
			money += Data.items[task.item].value
	tasks.done.append(task.id)
	money += roundi(task.money * _effects.jobPay)
	add_xp(task.xp)
	return ""

static func xp_need(at: int) -> int:
	return 700 + (at - 1) * 420

func add_xp(amount: float) -> int:
	xp += roundi(amount * _effects.xpGain)
	var from := level
	while xp >= xp_need(level):
		xp -= xp_need(level)
		level += 1
	return level - from

static func _raid_progress(goal: Dictionary, r: Dictionary) -> int:
	match goal.type:
		"survive":
			return int(r.survived)
		"night":
			return int(r.survived and r.night)
		"vault":
			return r.vaults
		"visit":
			return int(r.survived and goal.place in r.places)
		"search":
			return r.containers
		"kill":
			return r.kill_list.filter(func(k: Dictionary) -> bool:
				return goal.get("kind", k.kind) == k.kind and k.range >= goal.get("range", 0)).size()
	return 0

## Places that unfinished jobs send you to, each with the names of those jobs.
func job_places() -> Dictionary:
	var out := {}
	for task: Dictionary in open_jobs():
		var goal: Dictionary = task.goal
		var who: String = goal.get("kind", "")
		var id: String = goal.get("place", Data.all.bosses[who].home if Data.all.bosses.has(who) else ("checkpoint" if who == "guard" else ""))
		if id != "" and not task_state(task).ready:
			out.get_or_add(id, []).append(task.name)
	return out

# ---- Flea market ----------------------------------------------------------

func flea_open() -> bool:
	return level >= Data.all.flea.level

func flea_buy(listing: Dictionary) -> String:
	if not flea_open():
		return "The flea market opens at level %d." % Data.all.flea.level
	if not listing in market.listings:
		return "Someone else bought it first."
	if listing.price > money:
		return "You can't afford that."
	if not Carry.auto_put(stash, listing.item):
		return "The stash is full."
	money -= listing.price
	known[listing.item.id] = true
	market.listings.erase(listing)
	return ""

func flea_fee(price: int) -> int:
	return roundi(price * float(Data.all.flea.fee) * _effects.fee)

func flea_sell(uid: int, price: int) -> String:
	var found := Carry.find(self, uid)
	if not flea_open():
		return "The flea market opens at level %d." % Data.all.flea.level
	if found.is_empty() or found.place != "stash":
		return "Only things from your stash can be listed."
	if price < 1:
		return "Set a price first."
	if market.mine.size() >= Data.all.flea.offers:
		return "You can have %d offers at a time." % Data.all.flea.offers
	if flea_fee(price) > money:
		return "You can't afford the listing fee."
	money -= flea_fee(price)
	Carry.remove(stash, found.item)
	market.mine.append({ item = found.item, price = price })
	return ""

func flea_cancel(offer: Dictionary) -> String:
	if not offer in market.mine:
		return "It has already sold."
	if not Carry.auto_put(stash, offer.item):
		return "The stash is full."
	market.mine.erase(offer)
	return ""

# ---- Raids ----------------------------------------------------------------

## Fills empty slots with the best spare gear, then the cheapest sensible buys, then packs rounds and supplies.
func gear_up() -> void:
	var score := func(i: Dictionary) -> float: return (Data.gun_stats(i).pen * 1e6 if i.has("mods") else 0.0) + Data.value(i)
	for slot: String in Carry.SLOTS:
		if kit[slot] != null or slot == "second":
			continue
		var spare: Array = stash.items.filter(func(i: Dictionary) -> bool: return Data.kind(i.id) == slot)
		spare.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return score.call(a) > score.call(b))
		if not spare.is_empty():
			Carry.equip(self, spare[0].uid)
			continue
		if slot == "eyes" and not settings.night:
			continue
		var best := {}
		for vendor: String in Data.all.vendors:
			for o: Dictionary in stock_of(vendor):
				if Data.kind(o.item.id) == slot and not o.locked and o.trade.is_empty() and o.left > 0 and o.price < money * (0.6 if slot == "gun" else 0.3) and o.price > best.get("price", 0):
					best = o
		if not best.is_empty() and buy(best) == "":
			for item: Dictionary in stash.items:
				if item.id == best.item.id:
					Carry.equip(self, item.uid)
					break
	for slot: String in ["armor", "helmet"]:
		if kit[slot] != null and repair_cost(kit[slot]) > 0 and repair_cost(kit[slot]) < money * 0.25:
			repair(kit[slot])
	for slot: String in Carry.GUNS:
		if kit[slot] != null:
			_pack_rounds(kit[slot])
	for id: String in Data.all.supplies:
		var want: int = Data.all.supplies[id]
		_pack(id, func() -> bool: return Carry.count(self, id) >= want, money * (0.1 if id == "grenade" else 0.4))

func rounds_for(gun: Dictionary) -> int:
	return Data.all.ammo.keys().reduce(func(n: int, type: String) -> int: return n + Carry.count(self, Data.caliber(gun) + "_" + type), 0)

func _pack_rounds(gun: Dictionary) -> void:
	var plain := Data.caliber(gun) + "_std"
	var enough: int = Data.items[plain].stack * PACKED_BOXES
	_pack(plain, func() -> bool: return rounds_for(gun) >= enough, money, Data.caliber(gun) + "_")
	load_up(gun)

## Moves boxes from the stash to the bag until there are enough, buying more for up to `budget` a box.
func _pack(id: String, enough: Callable, budget: float, starts := "") -> void:
	for tries in 8:
		if enough.call():
			return
		var box := _box(id, starts)
		if box.is_empty():
			for vendor: String in Data.all.vendors:
				for o: Dictionary in stock_of(vendor):
					if box.is_empty() and o.item.id == id and o.trade.is_empty() and o.price <= budget and buy(o) == "":
						box = _box(id, starts)
		if box.is_empty() or (Carry.move(self, box.uid, "pockets") != "" and Carry.move(self, box.uid, "pack") != ""):
			return

func _box(id: String, starts: String) -> Dictionary:
	var other := {}
	for item: Dictionary in stash.items:
		if item.id == id:
			return item
		if starts != "" and item.id.begins_with(starts) and Data.kind(item.id) == "ammo":
			other = item
	return other

## Tops up a magazine from what is being carried.
func load_up(gun: Dictionary) -> void:
	var stats := Data.gun_stats(gun)
	if gun.loaded.n == 0:
		for type: String in Data.all.ammo:
			if Carry.count(self, Data.caliber(gun) + "_" + type) > 0:
				gun.loaded.type = type
				break
	gun.loaded.n += Carry.take(self, Data.caliber(gun) + "_" + gun.loaded.type, maxi(0, stats.mag - gun.loaded.n))

static func _issue(id: String, n := -1) -> Dictionary:
	var item := Data.make(id, {}, n)
	item.issued = true
	return item

func cover_locked(id: String) -> bool:
	return Data.all.cover.has(id) and not vendor_open(Data.all.cover[id].vendor)

func cover_price(id: String) -> int:
	if not Data.all.cover.has(id):
		return 0
	var worth := 0
	for slot: String in Carry.SLOTS:
		worth += Data.value(kit[slot]) if kit[slot] != null else 0
	return roundi(worth * float(Data.all.cover[id].rate))

## Pays for cover, eats, hands out a loaned kit if there is no gun, and returns what the raid needs to know.
func raid_setup() -> Dictionary:
	refresh()
	cover = ""
	var price := cover_price(settings.cover)
	if price > 0 and price <= money and not cover_locked(settings.cover):
		money -= price
		cover = settings.cover
	base.boost = { fed = settings.eat and count("ration") > 0, stim = settings.stim and count("stims") > 0 }
	if base.boost.fed:
		spend({ ration = 1 })
	if base.boost.stim:
		spend({ stims = 1 })
	var fx := _effects.duplicate()
	if base.boost.stim:
		fx.damage *= 0.8
	if kit.gun == null and kit.second == null:
		kit.gun = _issue("pm9")
		if kit.armor == null:
			kit.armor = _issue("vest2")
		for item: Dictionary in [_issue("pistol_std"), _issue("bandage", 2), _issue("medkit", 2)]:
			if not Carry.auto_put(kit.pockets, item):
				Carry.auto_put(kit.pack_grid, item)
	for slot: String in Carry.GUNS:
		if kit[slot] != null:
			load_up(kit[slot])
	save()
	return { kit = kit, effects = fx, scav = false, night = settings.night, weather = next.weather, bosses = next.bosses }

## Rolls the weather and who is around for the next raid. Rumors are mostly right.
func _look_ahead() -> void:
	var odds := {}
	for id: String in Data.all.weather:
		odds[id] = Data.all.weather[id].weight
	var bosses: Array = Data.all.bosses.keys().filter(func(id: String) -> bool: return randf() < Data.all.bosses[id].chance)
	next = { weather = Data.pick(odds), bosses = bosses,
		rumors = Data.all.bosses.keys().filter(func(id: String) -> bool: return randf() < (0.75 if id in bosses else 0.05)) }

## Loot goes home, dearest first, and anything that won't fit is sold on the spot.
func _bring_home(items: Array, report: Dictionary) -> void:
	report.overflow = 0
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Data.value(a) > Data.value(b))
	for item: Dictionary in items:
		if Data.kind(item.id) == "trophy" and not item.id in trophies:
			trophies.append(item.id)
		for g: Dictionary in [kit.pack_grid, kit.pockets, kit.pouch]:
			Carry.remove(g, item)
		if not Carry.auto_put(stash, item):
			money += best_offer(item).price
			report.overflow += 1
	report.sold = sell_junk() if settings.auto_sell else 0

## Banks a finished raid. `r` says how it went, and what comes back is ready to show.
func finish_raid(r: Dictionary) -> Dictionary:
	var fx := _effects
	var report := r.duplicate()
	var gain := 0.0
	for k: Dictionary in r.kill_list:
		gain += KILL_XP.get(k.kind, 500)
	gain += r.searched * 18 + r.places.size() * 60 + r.vaults * 150 + (300 if r.survived else 0)
	gain *= (1.0 if r.survived else 0.6) * (1.25 if base.boost.get("fed", false) else 1.0) * (float(Data.all.night.xp) if r.night else 1.0)
	base.boost = {}
	report.levels = add_xp(gain)
	report.xp = roundi(gain * fx.xpGain)
	report.skills = {}
	var gains := { marksmanship = minf(r.hits, 60) * 1.2, awareness = r.kill_list.size() * 9.0, endurance = r.walked / 14.0, firstaid = r.treated * 14.0,
		quickhands = r.searched * 4.0 + r.vaults * 10.0, toughness = r.damage / 8.0 }
	for id: String in gains:
		var before := skill(id)
		skills[id] = skills.get(id, 0.0) + gains[id] * fx.skillGain
		if skill(id) > before:
			report.skills[id] = skill(id)
	report.tasks = []
	for task: Dictionary in open_jobs():
		var n := _raid_progress(task.goal, r)
		if n > 0:
			tasks.progress[task.id] = tasks.progress.get(task.id, 0) + n
			var state := task_state(task)
			report.tasks.append("%s  %d of %d" % [task.name, state.have, state.need])
	var home := []
	report.recovered = []
	report.insured = 0
	if r.survived:
		# Issued kit is handed back.
		for slot: String in Carry.SLOTS:
			if kit[slot] != null and kit[slot].get("issued", false):
				kit[slot] = null
		for g: Dictionary in [kit.pack_grid, kit.pockets, kit.pouch]:
			g.items = g.items.filter(func(i: Dictionary) -> bool: return not i.get("issued", false))
			home.append_array(g.items.filter(func(i: Dictionary) -> bool: return not Data.is_spent(i) or is_same(g, kit.pouch)))
	else:
		home = kit.pouch.items.duplicate()
		for slot: String in Carry.SLOTS:
			var item: Variant = kit[slot]
			if item == null or item.get("issued", false):
				continue
			# Friends of the hideout sometimes get to the body first.
			if randf() < fx.recover:
				report.recovered.append(item)
			elif cover != "" and randf() < Data.all.cover[cover].chance:
				claims.append({ item = item, at = now() + Data.all.cover[cover].minutes })
		report.insured = Data.all.cover[cover].minutes if cover != "" else 0
		kit = Carry.empty_kit(kit.pouch)
	cover = ""
	report.items = home.map(func(i: Dictionary) -> Dictionary: return i.duplicate())
	report.worth = home.reduce(func(n: int, i: Dictionary) -> int: return n + Data.value(i), 0)
	record.raids += 1
	record.survived += int(r.survived)
	record.streak = record.streak + 1 if r.survived else 0
	record.best = maxi(record.best, report.worth) if r.survived else record.best
	record.kills += r.kill_list.size()
	record.longest = maxf(record.longest, r.longest)
	_look_ahead()
	_bring_home(home + report.recovered, report)
	# Nothing is left of a key once it has been used up.
	stash.items = stash.items.filter(func(i: Dictionary) -> bool: return i.get("uses", 1) > 0)
	refresh()
	save()
	return report

# ---- Drifter runs ---------------------------------------------------------

func scav_minutes() -> float:
	return maxf(0.0, scav_at - now())

## A stranger with whatever they had on them. Nothing of yours is at risk.
func scav_setup() -> Dictionary:
	var k := Carry.empty_kit(Carry.grid(0, 0))
	k.gun = Data.make(Data.pick({ pm9 = 30, breaker = 28, kestrel = 24, kr5 = 10, harrow = 6, vk308 = 1.5, mauler = 0.5 }), Data.random_mods(0.15))
	k.gun.loaded = { type = "std", n = ceili(Data.gun_stats(k.gun).mag * 0.7) }
	if randf() < 0.45:
		k.armor = Data.make("vest2" if randf() < 0.85 else "plate3")
		k.armor.points = roundi(k.armor.points * randf_range(0.4, 0.9))
	if randf() < 0.25:
		k.helmet = Data.make("cap2")
	if settings.night:
		k.eyes = Data.make("torch")
	Carry.wear_pack(k, Data.make(Data.pick({ sling = 60, field = 34, hauler = 6 })))
	for i in randi_range(1, 3):
		Carry.auto_put(k.pack_grid, Data.find_one(["crate", "drawers", "fridge"].pick_random()))
	var rounds := Data.caliber(k.gun) + "_std"
	Carry.auto_put(k.pockets, Data.make(rounds, {}, ceili(Data.items[rounds].stack * randf_range(0.6, 1.0))))
	for pair: Array in [["bandage", 2], ["medkit", 1], ["grenade", 1]]:
		Carry.auto_put(k.pockets, Data.make(pair[0], {}, pair[1]))
	return { kit = k, effects = Data.all.effects.duplicate(), scav = true, night = settings.night, weather = next.weather, bosses = next.bosses }

## Banks a drifter run. They hand over everything if they make it out.
func finish_scav(r: Dictionary, their: Dictionary) -> Dictionary:
	var report := r.duplicate()
	var items: Array = []
	if r.survived:
		items = their.pack_grid.items + their.pockets.items
		for slot: String in Carry.SLOTS:
			if their[slot] != null:
				items.append(their[slot])
	var gain: float = r.searched * 12 + r.places.size() * 40 + r.kill_list.size() * 30 + (150 if r.survived else 0)
	report.levels = add_xp(gain)
	report.xp = roundi(gain * _effects.xpGain)
	report.merge({ skills = {}, tasks = [], recovered = [], insured = 0, items = items.map(func(i: Dictionary) -> Dictionary: return i.duplicate()),
		worth = items.reduce(func(n: int, i: Dictionary) -> int: return n + Data.value(i), 0) }, true)
	scav_at = now() + Data.all.scav_wait * _effects.scavWait
	record.scavs += 1
	_look_ahead()
	_bring_home(items, report)
	refresh()
	save()
	return report
