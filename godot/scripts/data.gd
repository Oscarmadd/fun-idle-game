class_name Data
## Every item, price and recipe. The numbers come from the top-down game: tools/export_data.mjs copies them into data/.

static var all := _read()
static var items: Dictionary = all.items
static var _icons := {}
static var _last := 0

static func _read() -> Dictionary:
	var out: Dictionary = _whole(JSON.parse_string(FileAccess.get_file_as_string("res://data/game.json")))
	_add_more(out, _whole(JSON.parse_string(FileAccess.get_file_as_string("res://data/more.json"))))
	return out

## Puts in what only this version of the game has. data/more.json is written by hand.
static func _add_more(out: Dictionary, more: Dictionary) -> void:
	for table: String in ["guns", "rounds", "mods", "items"]:
		out[table].merge(more[table])
	out.auto.append_array(more.auto)
	for table: String in ["enemies", "bosses"]:
		out[table].merge(more[table])
	# Vendors give their jobs out one by one, in this order.
	for task: Dictionary in more.tasks:
		out.tasks.insert(out.tasks.find_custom(func(t: Dictionary) -> bool: return t.id == task.after) + 1, task)
	out.maps = more.maps
	out.places = more.places
	out.no_grip = more.no_grip
	out.no_stock = more.no_stock
	for id: String in out.guns:
		# Long, heavy guns wander more.
		out.guns[id].sway = 0.7 + out.guns[id].aim * 0.45
	for id: String in more.items:
		out.scarcity[id] = 1.0
	for type: String in more.found:
		out.containers[type].loot.merge(more.found[type])
	# Ammunition says which guns take it.
	for id: String in out.items:
		if out.items[id].kind == "ammo":
			var guns: Array = out.guns.keys().filter(func(g: String) -> bool: return id.begins_with(out.rounds[g] + "_")).map(func(g: String) -> String: return out.items[g].name.get_slice(" ", 0))
			var rest: String = out.items[id].use.get_slice(". ", 1) if ". " in out.items[id].use else ""
			out.items[id].use = "Loads the %s and %s. %s" % [", ".join(guns.slice(0, -1)), guns[-1], rest]
	for vendor: String in more.stock:
		out.vendors[vendor].stock.append_array(more.stock[vendor])
	for kind: String in more.carried:
		out.enemies[kind].guns.append_array(more.carried[kind])

## JSON makes every number a float, which counts and sizes should not be.
static func _whole(v: Variant) -> Variant:
	if v is Dictionary:
		for key: String in v:
			v[key] = _whole(v[key])
	elif v is Array:
		for i in v.size():
			v[i] = _whole(v[i])
	elif v is float and v == floorf(v) and absf(v) < 1e9:
		return int(v)
	return v

static func icon(id: String) -> AtlasTexture:
	if not _icons.has(id):
		var t := AtlasTexture.new()
		if not items[id].has("icon") or all.guns.has(id):
			# Pictures of the real models, one row each. tools/gun_icons.gd takes them.
			t.atlas = load("res://data/guns.png")
			t.region = Rect2(0, modelled().find(id) * 256, items[id].size[0] * 128, items[id].size[1] * 128)
		else:
			t.atlas = load("res://data/icons.png")
			var r: Array = items[id].icon
			t.region = Rect2(r[0], r[1], r[2], r[3])
		_icons[id] = t
	return _icons[id]

## Items whose picture is taken from their model.
static func modelled() -> Array:
	return items.keys().filter(func(id: String) -> bool: return all.guns.has(id) or not items[id].has("icon"))

## Whether an attachment has somewhere to go on a gun.
static func takes(gun: String, mod: String) -> bool:
	var slot: String = all.mods[mod].slot
	return not (slot == "grip" and gun in all.no_grip or slot == "stock" and gun in all.no_stock)

static func name_of(id: String) -> String:
	return items[id].name

static func kind(id: String) -> String:
	return items[id].kind

static func rarity(id: String) -> Color:
	return Color(all.rarities[items[id].rarity].color)

static func cash(n: float) -> String:
	var digits := str(absi(roundi(n)))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-$" if n < 0 else "$") + out

## 95 becomes "1 h 35 min".
static func span(minutes: float) -> String:
	var m := maxi(1, ceili(minutes))
	if m < 60:
		return "%d min" % m
	return "%d h %d min" % [m / 60, m % 60] if m % 60 else "%d h" % (m / 60)

## Keeps new ids clear of ones already used in a save.
static func reserve(up_to: int) -> void:
	_last = maxi(_last, up_to)

## `count` is for rounds and supplies, which otherwise come as a full box.
static func make(id: String, mods := {}, count := -1) -> Dictionary:
	_last += 1
	var item := { id = id, uid = _last, x = 0, y = 0, rot = false }
	var info: Dictionary = items[id]
	if info.has("stack"):
		item.count = info.stack if count < 0 else count
	match info.kind:
		"gun":
			item.mods = mods.duplicate()
			item.loaded = { type = "std", n = 0 }
		"key":
			item.uses = all.key_uses
		"armor":
			item.points = all.armors[id].points
		"helmet":
			item.points = all.helmets[id].points
	return item

## Things a raid uses up. They stay in the bag between raids instead of going to the stash.
static func is_spent(item: Dictionary) -> bool:
	return kind(item.id) in ["ammo", "supply"]

static func full_points(id: String) -> float:
	return all.armors[id].points if all.armors.has(id) else (all.helmets[id].points if all.helmets.has(id) else 0.0)

## Share of its price that a gun, armor or a helmet off a body is worth.
const BATTERED := 0.3

static func value(item: Dictionary) -> int:
	if item.get("issued", false):
		return 0
	var mods := 0
	for id: String in item.get("mods", {}).values():
		mods += items[id].value
	var full := full_points(item.id)
	var worth: float = items[item.id].value * (BATTERED if item.get("battered", false) else 1.0)
	if full > 0.0:
		worth *= 0.4 + 0.6 * item.points / full
	if item.has("count"):
		worth *= float(item.count) / items[item.id].stack
	if item.has("uses"):
		worth *= float(item.uses) / all.key_uses
	return roundi(worth + mods)

static func caliber(gun: Dictionary) -> String:
	return all.rounds[gun.id]

## The gun's numbers with its attachments, and the rounds in it, counted in.
static func gun_stats(item: Dictionary) -> Dictionary:
	var out: Dictionary = all.guns[item.id].duplicate()
	out.view = all.mods.iron.view
	for id: String in item.mods.values():
		var mod: Dictionary = all.mods[id]
		out.view = mod.get("view", out.view)
		for key: String in ["aim", "spread", "recoil", "noise", "mag", "reload", "sway"]:
			out[key] *= mod.get(key, 1.0)
	var ammo: Dictionary = all.ammo[item.loaded.type]
	out.damage *= ammo.damage
	out.pen = maxi(0, out.pen + ammo.pen)
	out.mag = roundi(out.mag)
	return out

# ---- Where things are found -----------------------------------------------

static func pick(table: Dictionary) -> String:
	var total := 0.0
	for w: float in table.values():
		total += w
	var roll := randf() * total
	for id: String in table:
		roll -= table[id]
		if roll < 0.0:
			return id
	return table.keys()[-1]

static func random_mods(chance: float, gun := "") -> Dictionary:
	var out := {}
	for pair: Array in [["sight", ["dot", "dot", "scope4"]], ["muzzle", ["brake", "brake", "suppressor"]], ["magazine", ["fastmag", "bigmag"]]]:
		if randf() < chance:
			out[pair[0]] = pair[1].pick_random()
	if gun != "":
		for pair: Array in [["grip", ["vgrip", "agrip"]], ["stock", ["padstock", "lightstock"]]]:
			var id: String = pair[1].pick_random()
			if randf() < chance and takes(gun, id):
				out[pair[0]] = id
	return out

static func find_one(type: String) -> Dictionary:
	return make(pick(all.containers[type].loot))

## Chance that the next container holds a legendary, after `misses` without one.
static func legendary_chance(misses: int, before: bool) -> float:
	var l: Dictionary = all.legendary
	if not before and misses + 1 >= l.firstBy or misses + 1 >= l.hardPity:
		return 1.0
	if misses < l.softPity:
		return l.chance
	return l.chance + (1.0 - l.chance) * (misses + 1 - l.softPity) / float(l.hardPity - l.softPity)

## Opens a container. `luck` carries over between raids.
static func open_container(type: String, luck: Dictionary) -> Array:
	var info: Dictionary = all.containers[type]
	var out := []
	for i in randi_range(info.rolls[0], info.rolls[1]):
		var id := pick(info.loot)
		out.append(make(id, { sight = "scope8" } if id == "longbow" else random_mods(0.25, id if all.guns.has(id) else "")))
	if randf() < legendary_chance(luck.misses, luck.found > 0):
		var trophies: Array = items.keys().filter(func(id: String) -> bool: return items[id].kind == "trophy" and items[id].rarity == "legendary")
		out.append(make(trophies.pick_random()))
		luck.misses = 0
		luck.found += 1
	else:
		luck.misses += 1
	return out

## What someone had on them. `worn` is the armor and helmet they died in.
static func search_body(who: String, gun: Dictionary, worn: Array) -> Array:
	var strong := who != "scav"
	var stack: int = items[caliber(gun) + "_std"].stack
	var type: String = ["hp", "ap"].pick_random() if strong and randf() < 0.18 else "std"
	var taken := gun.duplicate(true)
	taken.battered = true
	taken.loaded = { type = "std", n = randi_range(0, ceili(gun_stats(gun).mag * 0.6)) }
	var out := [taken, make(caliber(gun) + "_" + type, {}, randi_range(ceili(stack * 0.15), ceili(stack * (0.7 if strong else 0.45))))]
	out.append_array(worn)
	if randf() < 0.55:
		out.append(find_one("drawers"))
	if randf() < (0.45 if strong else 0.35):
		var id := pick({ bandage = 5, medkit = 3, grenade = 3 if strong else 1 })
		out.append(make(id, {}, randi_range(1, items[id].stack)))
	if who == "rival":
		out.append_array([make("tag"), find_one("crate"), find_one("guncase")])
	if all.bosses.has(who):
		if randf() < 0.6:
			out.append(make(all.bosses[who].drops))
		var keys: Array = items.keys().filter(func(id: String) -> bool: return items[id].kind == "key")
		out.append_array([make(keys.pick_random()), find_one("safe"), find_one("safe")])
	return out
