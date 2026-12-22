class_name Carry
## Boxes of squares, and moving gear between them. It works the same way in the stash and in the middle of a raid.
##
## A grid is { w, h, items }, and every item knows its x, y and rot. An `owner` has a `kit`, a `grids()`
## of named grids, and `spill(item)`, which finds a home for whatever a change leaves over.
## Moves return what went wrong, or "" when they worked.

const SLOTS := ["gun", "second", "armor", "helmet", "eyes", "pack"]
const GUNS := ["gun", "second"]
const CARRIED := ["pockets", "pack", "pouch"]

# ---- Grids ----------------------------------------------------------------

static func grid(w: int, h: int) -> Dictionary:
	return { w = w, h = h, items = [] }

static func size_of(item: Dictionary, rot: bool) -> Vector2i:
	var s: Array = Data.items[item.id].size
	return Vector2i(s[1], s[0]) if rot else Vector2i(s[0], s[1])

static func fits(g: Dictionary, item: Dictionary, x: int, y: int, rot: bool) -> bool:
	var s := size_of(item, rot)
	if x < 0 or y < 0 or x + s.x > g.w or y + s.y > g.h:
		return false
	var r := Rect2i(Vector2i(x, y), s)
	for o: Dictionary in g.items:
		if o.uid != item.uid and r.intersects(Rect2i(Vector2i(o.x, o.y), size_of(o, o.rot))):
			return false
	return true

static func put(g: Dictionary, item: Dictionary, x: int, y: int, rot := false) -> bool:
	if not fits(g, item, x, y, rot):
		return false
	remove(g, item)
	item.x = x
	item.y = y
	item.rot = rot
	g.items.append(item)
	return true

static func remove(g: Dictionary, item: Dictionary) -> bool:
	for i in g.items.size():
		if g.items[i].uid == item.uid:
			g.items.remove_at(i)
			return true
	return false

static func _alike(a: Dictionary, b: Dictionary) -> bool:
	return a.has("count") and a.id == b.id and a.uid != b.uid and a.get("issued", false) == b.get("issued", false)

## Pours one box into another. True once nothing is left over.
static func _pour(from: Dictionary, into: Dictionary) -> bool:
	var some := mini(from.count, Data.items[into.id].stack - into.count)
	into.count += some
	from.count -= some
	return from.count == 0

static func item_at(g: Dictionary, x: int, y: int) -> Dictionary:
	for o: Dictionary in g.items:
		if Rect2i(Vector2i(o.x, o.y), size_of(o, o.rot)).has_point(Vector2i(x, y)):
			return o
	return {}

## Drops an item into the first gap it fits, turning it if that helps. Rounds top up open boxes first.
static func auto_put(g: Dictionary, item: Dictionary) -> bool:
	if item.has("count"):
		for o: Dictionary in g.items:
			if _alike(item, o) and _pour(item, o):
				return true
	var s: Array = Data.items[item.id].size
	for rot: bool in ([false] if s[0] == s[1] else [false, true]):
		for y in g.h:
			for x in g.w:
				if put(g, item, x, y, rot):
					return true
	return false

static func used(g: Dictionary) -> int:
	return g.items.reduce(func(n: int, i: Dictionary) -> int: return n + Data.items[i.id].size[0] * Data.items[i.id].size[1], 0)

## Packs everything tightly, biggest first. Leaves the grid alone if that somehow fails.
static func tidy(g: Dictionary) -> void:
	var before: Array = g.items.map(func(i: Dictionary) -> Dictionary: return { i = i, copy = i.duplicate() })
	var area := func(i: Dictionary) -> int: return Data.items[i.id].size[0] * Data.items[i.id].size[1]
	var list: Array = g.items.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.id < b.id if area.call(a) == area.call(b) else area.call(a) > area.call(b))
	g.items = []
	for item: Dictionary in list:
		if not auto_put(g, item):
			g.items = before.map(func(o: Dictionary) -> Dictionary:
				o.i.merge(o.copy, true)
				return o.i)
			return

# ---- Gear -----------------------------------------------------------------

static func empty_kit(pouch: Dictionary) -> Dictionary:
	return { gun = null, second = null, armor = null, helmet = null, eyes = null, pack = null, pack_grid = grid(0, 0), pockets = grid(5, 1), pouch = pouch }

static func grids_of(kit: Dictionary) -> Dictionary:
	var out := { pockets = kit.pockets, pouch = kit.pouch }
	if kit.pack != null:
		out.pack = kit.pack_grid
	return out

static func find(owner: Object, uid: int) -> Dictionary:
	var grids: Dictionary = owner.grids()
	for name: String in grids:
		for item: Dictionary in grids[name].items:
			if item.uid == uid:
				return { item = item, place = name, grid = grids[name], slot = "" }
	for slot: String in SLOTS:
		if owner.kit[slot] != null and owner.kit[slot].uid == uid:
			return { item = owner.kit[slot], place = slot, grid = null, slot = slot }
	return {}

static func wear_pack(kit: Dictionary, pack: Variant) -> void:
	kit.pack = pack
	kit.pack_grid = grid(Data.all.packs[pack.id].w, Data.all.packs[pack.id].h) if pack != null else grid(0, 0)

static func _swap_pack(owner: Object, found: Dictionary) -> String:
	var kit: Dictionary = owner.kit
	var old: Variant = kit.pack
	var size: Dictionary = Data.all.packs[found.item.id]
	var next := grid(size.w, size.h)
	for item: Dictionary in kit.pack_grid.items:
		if item.uid != found.item.uid and not auto_put(next, item.duplicate(true)):
			return "What you are carrying won't fit in that."
	remove(found.grid, found.item)
	var before: Dictionary = kit.pack_grid
	kit.pack = found.item
	kit.pack_grid = next
	if old == null or owner.spill(old):
		return ""
	kit.pack = old
	kit.pack_grid = before
	found.grid.items.append(found.item)
	return "There is no room for the old one."

static func equip(owner: Object, uid: int, into := "") -> String:
	var found := find(owner, uid)
	if found.is_empty():
		return "That is gone."
	var kind := Data.kind(found.item.id)
	if not kind in SLOTS:
		return "That can't be worn."
	var kit: Dictionary = owner.kit
	var slot := kind
	if kind == "gun" and (into in GUNS):
		slot = into
	elif kind == "gun" and kit.gun != null and kit.second == null:
		slot = "second"
	if found.slot != "":
		if kind == "gun" and found.slot != slot:
			var first: Variant = kit.gun
			kit.gun = kit.second
			kit.second = first
		return ""
	if slot == "pack":
		return _swap_pack(owner, found)
	var at := [found.item.x, found.item.y, found.item.rot]
	var old: Variant = kit[slot]
	remove(found.grid, found.item)
	if old != null and not auto_put(found.grid, old) and not owner.spill(old):
		put(found.grid, found.item, at[0], at[1], at[2])
		return "There is no room for the old one."
	kit[slot] = found.item
	return ""

## Moves an item to another grid, into the first gap or, with `at`, a chosen square.
static func move(owner: Object, uid: int, to: String, at := Vector2i(-1, -1), rot := false) -> String:
	var found := find(owner, uid)
	var g: Dictionary = owner.grids().get(to, {})
	if found.is_empty() or g.is_empty():
		return "That can't go there."
	if found.slot == "pack":
		if to == "pack":
			return "A backpack can't go inside itself."
		if not owner.kit.pack_grid.items.is_empty():
			return "Empty the backpack first."
	var item: Dictionary = found.item
	var was := [item.x, item.y, item.rot]
	if found.grid != null:
		remove(found.grid, item)
	var done := false
	if at.x < 0:
		done = auto_put(g, item)
	else:
		var under := item_at(g, at.x, at.y)
		done = (not under.is_empty() and _alike(item, under) and _pour(item, under)) or put(g, item, at.x, at.y, rot)
	if not done:
		if found.grid != null:
			item.x = was[0]
			item.y = was[1]
			item.rot = was[2]
			found.grid.items.append(item)
		return "There is no room for that." if at.x < 0 else "It doesn't fit there."
	if found.slot == "pack":
		wear_pack(owner.kit, null)
	elif found.slot != "":
		owner.kit[found.slot] = null
	return ""

## Fits an attachment to a gun, putting the old one where the new one was.
static func attach(owner: Object, mod_uid: int, gun_uid: int) -> String:
	var mod := find(owner, mod_uid)
	var gun := find(owner, gun_uid)
	if mod.is_empty() or not Data.all.mods.has(mod.item.id):
		return "That isn't an attachment."
	if gun.is_empty() or not gun.item.has("mods"):
		return "Equip a gun first."
	if not Data.takes(gun.item.id, mod.item.id):
		return "The %s has nowhere to put that." % Data.name_of(gun.item.id)
	var slot: String = Data.all.mods[mod.item.id].slot
	var at := [mod.item.x, mod.item.y, mod.item.rot]
	remove(mod.grid, mod.item)
	if gun.item.mods.has(slot):
		var spare := Data.make(gun.item.mods[slot])
		if not auto_put(mod.grid, spare) and not owner.spill(spare):
			put(mod.grid, mod.item, at[0], at[1], at[2])
			return "There is no room for the old one."
	gun.item.mods[slot] = mod.item.id
	_overfull(owner, gun.item)
	return ""

## Hands back the rounds that no longer fit once a bigger magazine is gone.
static func _overfull(owner: Object, gun: Dictionary) -> void:
	var extra: int = gun.loaded.n - Data.gun_stats(gun).mag
	if extra > 0 and owner.spill(Data.make(Data.caliber(gun) + "_" + gun.loaded.type, {}, extra)):
		gun.loaded.n -= extra

## Takes one attachment off. It goes wherever there is room, or exactly where `to`, `at` and `rot` say.
static func detach(owner: Object, gun_uid: int, slot: String, to := "", at := Vector2i.ZERO, rot := false) -> String:
	var gun := find(owner, gun_uid)
	if gun.is_empty() or not gun.item.get("mods", {}).has(slot):
		return ""
	var mod := Data.make(gun.item.mods[slot])
	if not (owner.spill(mod) if to == "" else put(owner.grids()[to], mod, at.x, at.y, rot)):
		return "There is no room for that."
	gun.item.mods.erase(slot)
	_overfull(owner, gun.item)
	return ""

# ---- Rounds and supplies --------------------------------------------------

static func _boxes(owner: Object, id: String) -> Array:
	var out := []
	var grids: Dictionary = owner.grids()
	for name: String in CARRIED:
		if grids.has(name):
			for item: Dictionary in grids[name].items:
				if item.id == id:
					out.append([item, grids[name]])
	return out

static func count(owner: Object, id: String) -> int:
	return _boxes(owner, id).reduce(func(n: int, b: Array) -> int: return n + b[0].count, 0)

## Takes up to `n` and returns how many there were.
static func take(owner: Object, id: String, n: int) -> int:
	var left := n
	var list := _boxes(owner, id)
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0].count < b[0].count)
	for box: Array in list:
		var some := mini(left, box[0].count)
		box[0].count -= some
		left -= some
		if box[0].count == 0:
			remove(box[1], box[0])
		if left == 0:
			break
	return n - left
