class_name Haul
extends RefCounted
## What someone is carrying in a raid, and whatever container is open in front of them.

var kit: Dictionary
## The grid of the open container, or empty.
var loot := {}
## Called with anything that has to go on the ground.
var ground := Callable()

func _init(from: Dictionary) -> void:
	kit = from

## Lays things out in a container just big enough for them. They stay hidden until someone looks.
static func box(items: Array) -> Dictionary:
	var g := Carry.grid(6, 3)
	for item: Dictionary in items:
		item.hid = true
		while not Carry.auto_put(g, item):
			g.h += 1
	return g

func grids() -> Dictionary:
	var out := Carry.grids_of(kit)
	if not loot.is_empty():
		out.loot = loot
	return out

func spill(item: Dictionary) -> bool:
	for name: String in ["pack", "pockets"]:
		var g: Dictionary = grids().get(name, {})
		if not g.is_empty() and Carry.auto_put(g, item):
			return true
	if not loot.is_empty() and Carry.auto_put(loot, item):
		return true
	if ground.is_valid():
		ground.call(item)
		return true
	return false

## Puts a found item wherever there is room for it.
func stow(uid: int) -> String:
	var wrong := ""
	for name: String in ["pack", "pockets", "pouch"]:
		wrong = Carry.move(self, uid, name) if grids().has(name) else "There is no room for that."
		if wrong == "":
			return ""
	return wrong

func worth() -> int:
	var n := 0
	for g: Dictionary in [kit.pack_grid, kit.pockets, kit.pouch]:
		for item: Dictionary in g.items:
			n += Data.value(item)
	return n
