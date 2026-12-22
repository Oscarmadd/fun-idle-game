class_name Valley
extends World
## The valley: a road from west to east, a river across it, and eight places worth the walk.

const SLATE := Color(0.2, 0.21, 0.23)
const TAR := Color(0.17, 0.17, 0.17)
const PALE := Color(0.62, 0.62, 0.58)

func _lay_out() -> void:
	half = Vector2(132, 98)
	title = "The valley"
	about = "Eight places along a road and a river. The west is quieter. The army holds the east."
	river_wide = 10.0
	starts = [{ at = w(-126, 0, -14), side = "west" }, { at = w(-118, 0, -90), side = "west" }, { at = w(-126, 0, 90), side = "west" }, { at = w(-126, 0, 38), side = "west" },
		{ at = w(127, 0, -32), side = "east" }, { at = w(127, 0, 92), side = "east" }, { at = w(126, 0, -92), side = "east" }, { at = w(127, 0, 46), side = "east" }]
	exits = [{ name = "West road", at = w(-127, 0, 18), side = "west" }, { name = "Logging track", at = w(-46, 0, -93), side = "west" }, { name = "Quarry path", at = w(-48, 0, 93), side = "west" },
		{ name = "East road", at = w(127, 0, 18), side = "east" }, { name = "River path", at = w(44, 0, -93), side = "east" }, { name = "South culvert", at = w(47, 0, 93), side = "east" }]
	tracks = [
		[PackedVector2Array([Vector2(-70, -36), Vector2(-64, -12), Vector2(-60, 16)]), 3.4],
		[PackedVector2Array([Vector2(-88, 46), Vector2(-84, 34), Vector2(-86, 20)]), 3.4],
		[PackedVector2Array([Vector2(-8, -64), Vector2(-20, -46), Vector2(-32, -30), Vector2(-34, 16)]), 3.4],
		[PackedVector2Array([Vector2(-2, 52), Vector2(-14, 38), Vector2(-14, 20)]), 4.4],
		[PackedVector2Array([Vector2(98, 46), Vector2(92, 34), Vector2(94, 20)]), 3.6],
		[PackedVector2Array([Vector2(94, -46), Vector2(82, -28), Vector2(78, -4), Vector2(80, 16)]), 3.4],
		[PackedVector2Array([Vector2(12, -76), Vector2(34, -66), Vector2(56, -60), Vector2(74, -60), Vector2(84, -58)]), 1.8],
		[PackedVector2Array([Vector2(26, 68), Vector2(44, 62), Vector2(64, 66), Vector2(84, 62)]), 1.8],
		[PackedVector2Array([Vector2(-62, -44), Vector2(-46, -60), Vector2(-24, -74)]), 1.8],
		[PackedVector2Array([Vector2(-68, 62), Vector2(-46, 70), Vector2(-26, 66)]), 1.8],
	]
	trails = [
		[w(-60, 0, 10), w(-62, 0, -12), w(-66, 0, -32), w(-50, 0, -54), w(-34, 0, -30), w(-36, 0, 2)],
		[w(-30, 0, 34), w(-46, 0, 66), w(-64, 0, 44), w(-84, 0, 32), w(-52, 0, 24)],
		[w(40, 0, -30), w(36, 0, -62), w(22, 0, -48), w(46, 0, -8)],
		[w(40, 0, 44), w(46, 0, 60), w(34, 0, 84), w(44, 0, 28)],
		[w(80, 0, -14), w(84, 0, -34), w(116, 0, -36), w(100, 0, -24)],
		[w(80, 0, 30), w(78, 0, 60), w(112, 0, 38), w(94, 0, 34)],
		[w(-50, 0, 6), w(-30, 0, 12), w(-24, 0, -30), w(-46, 0, -16)],
	]
	_road()
	_river([[18.0, 11.0], [-60.0, 3.4], [66.0, 3.4]])
	_bridges()
	_fuel()
	_motel()
	_farm()
	_sawmill()
	_warehouse()
	_clinic()
	_army()
	_radio()
	for e in exits:
		_gate(e.at)

func river_x(z: float) -> float:
	return 62.0 + 5.0 * sin(z * 0.035)

func _place(id: String, name_of: String, x: float, z: float, wide: float, deep: float, crew: Array, routes: Array) -> void:
	places.append({ id = id, name = name_of, at = w(x, 0, z), size = Vector2(wide, deep), crew = crew, routes = routes })

# ---- The road and the river -----------------------------------------------

func _road() -> void:
	var far := half.x + 72.0
	var n := int(far * 2 / 8.0)
	for i in n:
		_slab(-far + (i + 0.5) * 8.0, 18, 8.0, 8, Color(0.215, 0.215, 0.22), 0.05)
		_slab(-far + (i + 0.5) * 8.0, 18, 2.6, 0.16, Color(0.52, 0.5, 0.42), 0.062)
		for side: float in [-1.0, 1.0]:
			_slab(-far + (i + 0.5) * 8.0, 18 + side * 4.35, 8, 0.7, Color(0.34, 0.32, 0.27), 0.045)
	_clear.append(Rect2(-far, 12.8, far * 2, 10.4))
	_paved.append(Rect2(-far, 13.8, far * 2, 8.4))
	roads.append(Rect2(-half.x, 14, half.x * 2, 8))
	var posts: Array[float] = []
	var x := -122.0
	while x < 128.0:
		posts.append(x)
		x += 22.0
	for i in posts.size():
		blocks.tube(w(posts[i], 4.2, 24.2), 0.13, 8.4, WOOD * 0.8, 6, 0.09, Basis.IDENTITY, "wood")
		blocks.box(w(posts[i], 7.7, 24.2), w(0.12, 0.14, 2.2), WOOD * 0.7)
		if i > 0:
			for side: float in [-0.9, 0.9]:
				_wire(w(posts[i - 1], 7.8, 24.2 + side), w(posts[i], 7.8, 24.2 + side), 0.9)
	# Things left on the road break up the long view along it.
	_car(w(-108, 0, 16.2), 1.5, Color(0.33, 0.33, 0.35))
	_car(w(-71, 0, 20.4), 1.9, Color(0.28, 0.2, 0.15))
	_van(w(-50, 0, 15.6), 1.35, Color(0.36, 0.38, 0.4))
	_barrier(w(-40, 0, 17.0), 1.5)
	_car(w(44, 0, 20.0), 1.2, Color(0.4, 0.36, 0.28))
	_barrier(w(51, 0, 15.6), 1.2)
	_truck(w(77, 0, 20.2), -1.5)
	_car(w(119, 0, 15.8), 1.7, Color(0.25, 0.28, 0.22))
	# Scattered cover in the open ground
	for i in 46:
		var at := w(_rng.randf_range(-124, 124), 0, _rng.randf_range(-92, 92))
		if _open_ground(at):
			blocks.rock(at, w(_rng.randf_range(1.4, 3.0), _rng.randf_range(1.0, 2.2), _rng.randf_range(1.4, 2.8)), Color(0.37, 0.365, 0.34))
	for i in 26:
		var at := w(_rng.randf_range(-124, 124), 0, _rng.randf_range(-92, 92))
		if _open_ground(at):
			_log(at, _rng.randf_range(3.0, 4.6), _rng.randf() * PI)

## Well away from the road, the river, the tracks and every place.
func _open_ground(at: Vector3) -> bool:
	if absf(at.z - 18.0) < 8.0 or absf(at.x - river_x(at.z)) < 9.0 or _off_track(at.x, at.z) < 2.5:
		return false
	for r: Rect2 in [Rect2(-44, -36, 88, 72), Rect2(-108, -68, 52, 36), Rect2(-110, 42, 52, 40), Rect2(-28, -98, 54, 38), Rect2(-30, 46, 68, 46), Rect2(74, 40, 48, 48), Rect2(80, -12, 42, 48), Rect2(74, -80, 44, 38)]:
		if r.has_point(Vector2(at.x, at.z)):
			return false
	for spot: Dictionary in starts + exits:
		if at.distance_to(spot.at) < 5.0:
			return false
	return true

func _bridges() -> void:
	var x := river_x(18.0)
	blocks.box(w(x, -0.12, 18), w(15, 0.36, 10.6), CONCRETE * 0.9, "concrete")
	_slab(x, 18, 15, 8, Color(0.215, 0.215, 0.22), 0.07)
	for side: float in [-1.0, 1.0]:
		blocks.box(w(x, 0.5, 18 + side * 5.1), w(15, 0.9, 0.3), CONCRETE, "concrete")
		for i in 3:
			blocks.box(w(x - 5 + i * 5, -1.0, 18 + side * 3.6), w(0.9, 1.6, 1.4), CONCRETE * 0.8)
	for z: float in [-60.0, 66.0]:
		x = river_x(z)
		for i in 26:
			blocks.box(w(x - 6.5 + i * 0.52, 0.03, z), w(0.46, 0.1, 2.6), WOOD * _rng.randf_range(0.85, 1.15))
		for side: float in [-1.0, 1.0]:
			_rail(w(x - 6.6, 0, z + side * 1.35), w(x + 6.6, 0, z + side * 1.35))
			blocks.box(w(x, -0.2, z + side), w(13.4, 0.3, 0.2), WOOD * 0.6)
		_clear.append(Rect2(x - 7, z - 2, 14, 4))

## Two posts and a rag, so a way out can be told from a gap in the trees.
func _gate(at: Vector3) -> void:
	_clear.append(Rect2(at.x - 3.6, at.z - 3.6, 7.2, 7.2))
	var along := w(0, 0, 1) if absf(at.x) > absf(at.z) + 20.0 else w(1, 0, 0)
	for side: float in [-1.0, 1.0]:
		blocks.tube(at + along * side * 3.2 + w(0, 1.4, 0), 0.09, 2.8, STEEL, 6, -1.0, Basis.IDENTITY, "metal")
		blocks.box(at + along * side * 3.2 + w(0, 2.45, 0), w(0.5, 0.55, 0.06) if along.x > 0.0 else w(0.06, 0.55, 0.5), Color(0.24, 0.42, 0.2))

# ---- Pinewood motel -------------------------------------------------------

func _motel() -> void:
	_place("motel", "Pinewood motel", -82, -50, 46, 34, ["scav", "deserter"], [
		[w(-92, 0, -53.5), w(-70, 0, -53.5), w(-74, 0, -42)], [w(-84, 0, -42), w(-85, 0, -38), w(-84, 0, -50)], [w(-65, 0, -60), w(-65, 0, -48), w(-78, 0, -38)]])
	_pave(-104, -66, -60, -34)
	var c := Color(0.55, 0.45, 0.36)
	var fronts := []
	var backs := []
	for i in 6:
		fronts.append([i * 6.5 + 1.6, 1.5, 0.0, 2.15])
		fronts.append([i * 6.5 + 4.3, 1.9, 0.9, 2.1])
		backs.append([i * 6.5 + 4.6, 0.8, 1.5, 2.2])
	_room(-101, -64, -62, -56, 3.0, c, { s = fronts, n = backs, e = [[4.0, 1.3, 0.0, 2.15]] }, "flat", TAR, 0.24)
	for i in range(1, 6):
		_wall(w(-101 + i * 6.5, 0, -63.9), w(-101 + i * 6.5, 0, -56.1), 2.95, c * 0.9, [[5.4, 1.5, 0.0, 2.2]] if i in [1, 3, 4] else [], 0.16)
	for i in 6:
		var x := -101 + i * 6.5
		_bed(w(x + 5.2, 0.06, -62.6), 0.0, [Color(0.36, 0.2, 0.18), Color(0.22, 0.3, 0.34), Color(0.32, 0.31, 0.2)][i % 3])
	# The walkway along the doors
	blocks.box(w(-81.5, 2.95, -55.0), w(40, 0.14, 2.2), TAR, "wood")
	for i in 7:
		blocks.box(w(-101 + i * 6.5, 1.45, -54.1), w(0.14, 2.9, 0.14), WOOD, "wood")
	_room(-102, -47, -88, -37, 3.2, c * 0.95, { n = [[6.0, 1.4, 0.0, 2.2], [11.0, 2.0, 0.9, 2.2]], e = [[3.2, 1.4, 0.0, 2.2], [7.4, 2.0, 0.9, 2.2]], w = [[6.0, 1.2, 1.0, 2.1]] }, "flat", TAR)
	_wall(w(-101.9, 0, -41.6), w(-88.1, 0, -41.6), 3.1, c * 0.85, [[9.0, 1.4, 0.0, 2.2]], 0.16)
	_desk(w(-95.5, 0.06, -45.3), PI)
	_table(w(-92, 0.06, -39.2), 0.3)
	_lamp(w(-95, 2.8, -44), Color(1.0, 0.8, 0.55), 1.4, 8.0)
	_lamp(w(-78, 2.6, -60), Color(1.0, 0.75, 0.5), 1.1, 6.0)
	_litter(-81, -60, 36, 6, 30)
	_car(w(-80, 0, -46), 0.4, Color(0.2, 0.28, 0.3))
	_car(w(-70, 0, -50), -0.2, Color(0.4, 0.33, 0.2))
	_van(w(-66, 0, -39), 1.4, Color(0.42, 0.4, 0.36))
	_barrier(w(-78, 0, -36), 0.05)
	_crates(w(-86, 0, -52))
	blocks.box(w(-61.4, 0.65, -62), w(1.3, 1.3, 2.3), Color(0.2, 0.27, 0.2), "metal")
	# The sign by the road
	for s: float in [-1.0, 1.0]:
		blocks.box(w(-55 + s * 1.6, 3.0, 10.4), w(0.22, 6.0, 0.22), STEEL, "metal")
	blocks.box(w(-55, 5.0, 10.4), w(4.6, 1.9, 0.24), Color(0.3, 0.12, 0.1), "metal")
	_sign("PINEWOOD", w(-55, 5.35, 10.54), 0.0, 120, Color(0.75, 0.68, 0.52))
	_sign("MOTEL", w(-55, 4.65, 10.54), 0.0, 120, Color(0.75, 0.68, 0.52))
	boxes.append_array([["drawers", w(-98.6, 0.06, -63.4), 0.0], ["drawers", w(-85.8, 0.06, -63.4), 0.0], ["guncase", w(-73.4, 0.06, -63.3), 0.0], ["medbox", w(-65.4, 0.06, -59.0), -PI / 2],
		["safe", w(-101.3, 0.06, -39.0), PI / 2], ["computer", w(-96.0, 0.82, -45.2), PI], ["fridge", w(-98.6, 0.06, -46.4), 0.0], ["drawers", w(-90.0, 0.06, -46.4), 0.0]])
	_store("motel", "Motel strongroom", w(-54, 0, -48), -PI / 2)

# ---- The old farm ---------------------------------------------------------

func _farm() -> void:
	_place("farm", "Old farm", -88, 61, 42, 36, ["scav", "scav"], [
		[w(-92, 0, 60), w(-78, 0, 53), w(-88, 0, 48)], [w(-79, 0, 64), w(-90, 0, 66), w(-90, 0, 74)], [w(-100, 0, 59), w(-108, 0, 52), w(-100, 0, 62)]])
	_clear.append(Rect2(-96, 58, 10, 12))
	_room(-107, 47, -94, 56, 2.9, Color(0.5, 0.49, 0.44), { s = [[3.4, 1.7, 0.9, 2.1], [6.5, 1.3, 0.0, 2.15], [10.4, 1.7, 0.9, 2.1]], e = [[5.6, 1.3, 0.0, 2.15]], n = [[3.0, 1.4, 1.0, 2.1], [9.6, 1.4, 1.0, 2.1]] }, "gable", SLATE, 0.24, "wood", WOOD * 0.9)
	_wall(w(-100.8, 0, 47.1), w(-100.8, 0, 55.9), 2.85, Color(0.46, 0.43, 0.36), [[6.6, 1.3, 0.0, 2.15]], 0.16, "wood")
	_table(w(-97.4, 0.06, 50.6), 0.1)
	_bed(w(-105.9, 0.06, 49.0), 0.0, Color(0.3, 0.24, 0.2))
	_lamp(w(-97.5, 2.6, 51.5), Color(1.0, 0.72, 0.42), 1.4, 7.0)
	# The barn
	_room(-87, 56, -73, 73, 4.6, Color(0.42, 0.2, 0.15), { w = [[4.6, 3.6, 0.0, 3.2]], s = [[7.0, 3.2, 0.0, 3.2]], e = [[4.0, 1.6, 1.4, 2.6], [12.5, 1.4, 0.0, 2.2]] }, "gable", RUST * 0.9, 0.18, "wood", Color(0.31, 0.27, 0.19))
	for at: Vector3 in [w(-75, 0.06, 58), w(-75.2, 0.06, 59.6), w(-85.4, 0.06, 71), w(-77, 0.06, 57.8)]:
		_bale(at, _rng.randf_range(-0.2, 0.2))
	_bale(w(-75.4, 1.3, 58.8), 0.1)
	for x: float in [-83.0, -77.0]:
		blocks.box(w(x, 2.4, 64.5), w(0.24, 4.8, 0.24), WOOD * 0.8, "wood")
	_crates(w(-83.5, 0.06, 58.4))
	_tractor(w(-92, 0, 68), 0.7)
	_bale(w(-98, 0, 65), 0.4)
	_bale(w(-100, 0, 72), 1.1)
	_bale(w(-97, 0, 74.4), 0.2)
	blocks.tube(w(-69, 4.0, 60), 1.9, 8.0, Color(0.5, 0.5, 0.47), 12, -1.0, Basis.IDENTITY, "metal")
	blocks.tube(w(-69, 8.7, 60), 2.0, 1.4, Color(0.42, 0.42, 0.4), 12, 0.2)
	_drum(w(-92.8, 0, 57.3), RUST)
	_rail(w(-109, 0, 78), w(-72, 0, 78))
	_rail(w(-109, 0, 60), w(-109, 0, 78))
	_rail(w(-109, 0, 44), w(-93, 0, 44))
	_rail(w(-80, 0, 44), w(-69, 0, 44))
	boxes.append_array([["drawers", w(-103.4, 0.06, 47.5), 0.0], ["fridge", w(-95.0, 0.06, 47.6), 0.0], ["medbox", w(-97.2, 0.86, 50.6), 0.1], ["drawers", w(-106.5, 0.06, 53.4), PI / 2],
		["crate", w(-74.0, 0.06, 65.6), -PI / 2], ["toolbox", w(-86.4, 0.06, 66.4), PI / 2], ["crate", w(-81.2, 0.06, 72.2), PI]])
	_store("farm", "Farm cellar", w(-62, 0, 54), -PI / 2)

# ---- The sawmill ----------------------------------------------------------

func _sawmill() -> void:
	_place("sawmill", "Sawmill camp", -5, -78, 44, 34, ["scav"], [
		[w(-4, 0, -72), w(-14, 0, -70), w(-6, 0, -80)], [w(6, 0, -80), w(10, 0, -72), w(-2, 0, -68)]])
	_clear.append(Rect2(-22, -90, 34, 26))
	# The cutting shed: a roof on posts, open all round
	for x: float in [-20.0, -13.0, -6.0]:
		for z: float in [-91.0, -83.0]:
			blocks.box(w(x, 2.0, z), w(0.3, 4.0, 0.3), WOOD * 0.85, "wood")
	blocks.box(w(-13, 4.3, -87), w(16, 0.16, 10), RUST * 0.85, "metal", Basis(Vector3.RIGHT, 0.07))
	blocks.box(w(-13, 0.7, -87), w(8, 0.35, 1.1), STEEL, "metal")
	blocks.box(w(-13, 0.3, -87), w(7, 0.6, 0.7), STEEL * 0.6, "metal")
	blocks.tube(w(-13, 1.05, -87), 0.75, 0.05, Color(0.55, 0.55, 0.54), 16, -1.0, Basis(Vector3.RIGHT, PI / 2))
	for i in 5:
		blocks.box(w(-18.5, 0.12 + i * 0.12, -85.2), w(1.2, 0.1, 3.4), WOOD * _rng.randf_range(1.1, 1.4))
	blocks.solid(w(-18.5, 0.35, -85.2), w(1.2, 0.7, 3.4), "wood")
	_logs(w(-14, 0, -76), 0.05)
	_logs(w(-18, 0, -70), 0.1)
	_logs(w(-3, 0, -65), -0.2)
	_room(2, -92, 12, -84, 2.8, WOOD * 1.05, { s = [[2.6, 1.3, 0.0, 2.15], [7.0, 2.0, 0.9, 2.1]], w = [[4.0, 1.3, 0.0, 2.15]], e = [[4.0, 1.6, 0.9, 2.1]] }, "gable", SLATE, 0.18, "wood", WOOD * 0.8)
	_bed(w(10.9, 0.06, -90.6), 0.0, Color(0.27, 0.3, 0.2))
	_table(w(6.4, 0.06, -87.4), 0.2)
	_lamp(w(7, 2.5, -88), Color(1.0, 0.72, 0.42), 1.4, 7.0)
	# The burner, which can be seen over the trees
	blocks.tube(w(17, 6.0, -72), 2.4, 12.0, RUST * 0.8, 10, 1.3, Basis.IDENTITY, "metal")
	blocks.tube(w(17, 12.6, -72), 1.6, 1.2, DARK, 10, 1.2)
	_tent(w(-1, 0, -75), 0.5)
	_tent(w(3.4, 0, -73.6), -0.5, Color(0.33, 0.28, 0.2))
	_fire(w(2.2, 0, -78))
	_log(w(4.4, 0, -79.6), 2.4, 0.6)
	_crates(w(-8, 0, -80))
	_truck(w(9, 0, -66), 1.2)
	boxes.append_array([["toolbox", w(-13.8, 0.88, -87), 0.0], ["crate", w(-8.4, 0.0, -90.6), 0.1], ["medbox", w(6.2, 0.86, -87.4), 0.2], ["fridge", w(3.0, 0.06, -91.4), 0.0],
		["toolbox", w(11.4, 0.06, -86.4), -PI / 2], ["crate", w(-4.6, 0.0, -77.6), 0.5]])
	_store("sawmill", "Foreman's shed", w(22, 0, -86), -PI / 2)

# ---- The freight warehouse ------------------------------------------------

func _warehouse() -> void:
	_place("warehouse", "Freight warehouse", 1, 69, 56, 42, ["deserter", "scav"], [
		[w(-6, 0, 60), w(-6, 0, 76), w(8, 0, 68)], [w(-21, 0, 60), w(-21, 0, 80), w(-10, 0, 85)], [w(17, 0, 60), w(17, 0, 76), w(4, 0, 68)], [w(8, 0, 53), w(-14, 0, 53), w(12, 0, 51)]])
	_pave(-27, 49, 29, 89)
	var c := Color(0.36, 0.4, 0.42)
	_room(-17, 56, 23, 81, 6.2, c, { w = [[10.0, 4.0, 0.0, 3.6]], n = [[15.0, 5.0, 0.0, 3.8], [33.0, 1.4, 0.0, 2.2]], e = [[14.0, 1.6, 0.0, 2.3]], s = [[7.0, 1.5, 0.0, 2.3], [29.0, 4.0, 0.0, 3.6]] }, "gable", RUST * 0.8, 0.26, "metal", Color(0.29, 0.29, 0.28))
	_wall(w(13, 0, 56.1), w(13, 0, 80.9), 6.0, c * 0.9, [[5.0, 1.6, 0.0, 2.3], [18.0, 3.4, 0.0, 3.0]], 0.2, "metal")
	for x: float in [-11.0, -3.5, 7.0]:
		_rack(w(x, 0.06, 62.6), PI / 2, 6.0)
		_rack(w(x, 0.06, 74.6), PI / 2, 6.0)
	_crates(w(1.6, 0.06, 68))
	_crates(w(-13.5, 0.06, 77.6))
	_crates(w(3.4, 0.06, 78.4))
	_desk(w(20.6, 0.06, 58.6), -PI / 2)
	_crates(w(16, 0.06, 71))
	for at: Vector3 in [w(-3, 5.4, 68), w(18, 4.4, 66), w(-3, 5.4, 77)]:
		_lamp(at, Color(0.86, 0.93, 0.95), 1.7, 12.0)
	_litter(3, 68, 36, 22, 40)
	_container(w(-8, 0, 52), 0.04, Color(0.19, 0.27, 0.31))
	_container(w(-22.4, 0, 72), PI / 2, Color(0.36, 0.27, 0.14))
	_container(w(-22.4, 2.6, 71.4), PI / 2 + 0.05, Color(0.31, 0.17, 0.13))
	_container(w(4, 0, 86), 0.0, Color(0.24, 0.29, 0.2))
	_container(w(12, 0, 86.4), 0.06, Color(0.33, 0.32, 0.24))
	_truck(w(18, 0, 52.4), 1.5)
	_barrier(w(-22, 0, 52), 0.8)
	_barrier(w(26, 0, 76), 1.5)
	_drum(w(26, 0, 58), RUST)
	_drum(w(26.6, 0, 58.7), TEAL)
	_sign("FREIGHT", w(-2, 5.0, 55.8), PI, 190, Color(0.62, 0.6, 0.52))
	boxes.append_array([["crate", w(-15.9, 0.06, 57.4), PI / 2], ["crate", w(-7.6, 0.06, 80.2), PI], ["crate", w(11.9, 0.06, 57.8), -PI / 2], ["crate", w(10.0, 0.06, 80.2), PI], ["toolbox", w(12.4, 0.06, 68.4), -PI / 2],
		["guncase", w(22.2, 0.06, 78.4), -PI / 2], ["gearbox", w(13.7, 0.06, 65.4), PI / 2], ["computer", w(20.5, 0.82, 58.8), -PI / 2], ["drawers", w(16.4, 0.06, 56.7), 0.0]])
	_store("warehouse", "Customs cage", w(36, 0, 74), -PI / 2)

# ---- The clinic -----------------------------------------------------------

func _clinic() -> void:
	_place("clinic", "District clinic", 98, 61, 40, 42, ["deserter", "deserter"], [
		[w(98, 0, 59.6), w(90, 0, 59.6), w(108, 0, 59.6)], [w(92, 0, 47), w(108, 0, 47), w(113.6, 0, 58)], [w(83, 0, 58), w(84, 0, 72), w(98, 0, 73)]])
	_pave(81, 44, 116, 80)
	var walls := PALE
	_room(86, 50, 112, 69, 3.3, walls, { n = [[3.4, 2.0, 0.9, 2.2], [9.4, 2.0, 0.9, 2.2], [13.0, 2.0, 0.0, 2.3], [21.0, 2.4, 0.9, 2.2]], s = [[4.0, 2.0, 0.9, 2.2], [11.0, 1.4, 0.0, 2.2], [17.0, 2.0, 0.9, 2.2], [23.0, 1.6, 0.9, 2.2]],
		w = [[9.5, 1.5, 0.0, 2.2]], e = [[9.5, 1.5, 0.0, 2.2], [3.6, 1.6, 0.9, 2.2]] }, "flat", Color(0.3, 0.3, 0.3), 0.26, "concrete", Color(0.44, 0.46, 0.44))
	var inner := walls * 0.86
	_wall(w(86.1, 0, 58.2), w(111.9, 0, 58.2), 3.2, inner, [[4.0, 1.4, 0.0, 2.2], [13.0, 2.4, 0.0, 2.4], [21.6, 1.4, 0.0, 2.2]], 0.16)
	_wall(w(86.1, 0, 61.0), w(111.9, 0, 61.0), 3.2, inner, [[3.0, 1.4, 0.0, 2.2], [11.0, 1.4, 0.0, 2.2], [19.0, 1.4, 0.0, 2.2]], 0.16)
	for x: float in [95.6, 103.2]:
		_wall(w(x, 0, 50.1), w(x, 0, 58.1), 3.2, inner, [], 0.16)
	for x: float in [94.2, 101.6]:
		_wall(w(x, 0, 61.1), w(x, 0, 68.9), 3.2, inner, [[6.0, 1.4, 0.0, 2.2]], 0.16)
	for at: Vector3 in [w(88, 0.06, 66.6), w(91.4, 0.06, 66.6), w(103.4, 0.06, 66.8), w(106.4, 0.06, 66.8), w(109.6, 0.06, 66.8)]:
		_bed(at, PI, Color(0.4, 0.5, 0.48))
	_desk(w(98.6, 0.06, 55.4), 0.0)
	_table(w(90.2, 0.06, 54.0), 0.0)
	_table(w(107.6, 0.06, 53.6), PI / 2)
	_shelf(w(87.0, 0, 53.6), 2.6, 0.0)
	_shelf(w(110.8, 0, 56.0), 2.4, 0.0)
	for at: Vector3 in [w(99, 2.9, 54), w(92, 2.9, 59.6), w(106, 2.9, 59.6), w(98, 2.9, 65)]:
		_lamp(at, Color(0.82, 0.95, 0.92), 1.3, 7.5)
	_litter(99, 59.5, 24, 17, 34)
	blocks.box(w(99, 3.0, 49.0), w(5, 0.16, 2.4), Color(0.5, 0.5, 0.48), "concrete")
	for s: float in [-1.0, 1.0]:
		blocks.box(w(99 + s * 2.3, 1.5, 48.0), w(0.2, 3.0, 0.2), Color(0.5, 0.5, 0.48), "concrete")
	_sign("CLINIC", w(99, 3.35, 47.7), PI, 130, Color(0.5, 0.16, 0.13))
	_van(w(105, 0, 46.8), 1.2, Color(0.6, 0.6, 0.57))
	_van(w(90, 0, 75.6), 0.3, Color(0.6, 0.6, 0.57))
	_barrier(w(92, 0, 45.4), 0.1)
	_barrier(w(108, 0, 73), 0.4)
	_sandbags(w(99, 0, 72.6), 0.0, 3.6)
	_tower(w(116, 0, 86), 9.0, Color(0.42, 0.45, 0.43))
	boxes.append_array([["medbox", w(90.2, 0.86, 54.0), 0.0], ["medbox", w(107.6, 0.86, 53.6), PI / 2], ["medbox", w(105.0, 0.06, 68.2), PI], ["medbox", w(89.7, 0.06, 68.2), PI], ["drawers", w(93.4, 0.06, 50.7), 0.0],
		["drawers", w(97.0, 0.06, 68.4), PI], ["safe", w(102.6, 0.06, 56.4), -PI / 2], ["computer", w(98.4, 0.82, 55.4), 0.0], ["fridge", w(104.0, 0.06, 50.7), 0.0]])
	_store("clinic", "Pharmacy store", w(76, 0, 50), PI / 2)

# ---- The army checkpoint --------------------------------------------------

func _army() -> void:
	_place("checkpoint", "Army checkpoint", 101, 10, 34, 40, ["guard", "guard", "guard"], [
		[w(96, 0, 14), w(108, 0, 14), w(102, 0, 9)], [w(90, 0, 3), w(96, 0, -3), w(94, 0, 8)], [w(105, 0, 0), w(105, 0, 8), w(110, 0, 9)], [w(92, 0, 26), w(104, 0, 26), w(98, 0, 21)]])
	_pave(85, -9, 117, 13)
	_pave(85, 23, 117, 30)
	_room(99, -7, 114, 4, 3.2, Color(0.35, 0.38, 0.3), { w = [[4.0, 1.4, 0.0, 2.2], [8.4, 1.6, 0.9, 2.1]], s = [[7.0, 1.6, 0.0, 2.3], [12.0, 2.0, 0.9, 2.1]], n = [[4.0, 1.8, 0.9, 2.1], [11.0, 1.8, 0.9, 2.1]] }, "flat", Color(0.24, 0.27, 0.19))
	for i in 3:
		_bed(w(100.6 + i * 2.2, 0.06, -5.4), 0.0, Color(0.25, 0.28, 0.18))
	_desk(w(111.4, 0.06, -5.8), 0.0)
	_table(w(110, 0.06, 1.0), 0.2)
	_lamp(w(106, 2.8, -2), Color(0.95, 0.9, 0.75), 1.5, 9.0)
	_apc(w(95, 0, 11.0), 1.3)
	_tent(w(88, 0, -5), 0.2, Color(0.27, 0.3, 0.2))
	_tent(w(92, 0, -6), -0.1, Color(0.27, 0.3, 0.2))
	_sandbags(w(88.5, 0, 14.6), PI / 2, 2.8)
	_sandbags(w(88.5, 0, 22.6), PI / 2, 3.2)
	_sandbags(w(112, 0, 14.4), PI / 2 + 0.1, 3.0)
	_sandbags(w(113, 0, 22.0), PI / 2 - 0.1, 3.0)
	_sandbags(w(93, 0, 27.6), 0.0, 3.6)
	_barrier(w(100, 0, 16.0), 0.0)
	_barrier(w(103.4, 0, 20.4), 0.1)
	_crates(w(107, 0, 27))
	_drum(w(97.5, 0, -8), TEAL)
	# A watch post you can see from the bridge
	for x: float in [-1.2, 1.2]:
		for z: float in [-1.2, 1.2]:
			blocks.box(w(87.4 + x, 2.4, 27 + z), w(0.2, 4.8, 0.2), WOOD, "wood")
	blocks.box(w(87.4, 3.4, 27), w(2.9, 0.16, 2.9), WOOD, "wood")
	blocks.box(w(87.4, 4.9, 27), w(3.3, 0.14, 3.3), RUST, "wood")
	for turn: float in [0.0, PI / 2, PI, -PI / 2]:
		blocks.box(w(87.4, 3.95, 27) + Basis(Vector3.UP, turn) * w(0, 0, 1.35), w(2.8, 0.9, 0.08), WOOD * 0.85, "wood", Basis(Vector3.UP, turn))
	_fence_line(w(84.4, 0, -10), w(84.4, 0, 11))
	_fence_line(w(84.4, 0, 25), w(84.4, 0, 31))
	_fence_line(w(84.4, 0, -10), w(108, 0, -10))
	boxes.append_array([["guncase", w(113.3, 0.06, 1.8), -PI / 2], ["gearbox", w(107.8, 0.06, -6.5), 0.0], ["crate", w(100.0, 0.06, 1.6), PI / 2], ["safe", w(113.3, 0.06, -3.2), -PI / 2], ["computer", w(111.2, 0.82, -5.8), 0.0],
		["guncase", w(92.2, 0.1, -5.2), 0.0], ["medbox", w(110.2, 0.86, 1.0), 0.2]])
	_store("checkpoint", "Checkpoint armory", w(121, 0, 4), -PI / 2)

# ---- The radio station ----------------------------------------------------

func _radio() -> void:
	_place("radio", "Radio station", 95, -60, 40, 36, ["deserter", "scav"], [
		[w(101, 0, -60), w(101, 0, -52), w(90, 0, -51)], [w(103, 0, -70), w(92, 0, -73), w(103, 0, -62)], [w(81, 0, -62), w(81, 0, -52), w(88, 0, -48)]])
	_pave(80, -76, 104, -48, false)
	_room(84, -69, 99, -56, 3.3, Color(0.44, 0.46, 0.45), { e = [[3.6, 1.4, 0.0, 2.2], [9.0, 2.2, 0.9, 2.2]], s = [[4.0, 1.5, 0.0, 2.2], [10.6, 2.4, 0.9, 2.2]], w = [[6.0, 2.0, 0.9, 2.2]], n = [[11.0, 1.6, 1.2, 2.2]] }, "flat", Color(0.33, 0.34, 0.35))
	_wall(w(91, 0, -68.9), w(91, 0, -56.1), 3.2, Color(0.4, 0.42, 0.41), [[8.4, 1.4, 0.0, 2.2]], 0.16)
	for i in 4:
		blocks.box(w(92.2 + i * 0.85, 1.0, -68.3), w(0.78, 2.0, 0.6), DARK * 1.3, "metal")
		blocks.box(w(92.2 + i * 0.85, 1.3, -67.98), w(0.5, 0.5, 0.03), Color(0.2, 0.34, 0.24))
	_desk(w(97.6, 0.06, -58.4), -PI / 2)
	_table(w(87.2, 0.06, -62.6), 0.1)
	_bed(w(85.2, 0.06, -67.4), 0.0, Color(0.24, 0.27, 0.31))
	_lamp(w(95, 2.9, -62.5), Color(0.8, 0.92, 1.0), 1.4, 8.0)
	_lamp(w(87.6, 2.9, -62.5), Color(1.0, 0.8, 0.55), 1.1, 7.0)
	_mast(w(108, 0, -66), 34.0)
	_container(w(88, 0, -73.4), 0.03, Color(0.24, 0.29, 0.31))
	_sandbags(w(103.6, 0, -55), PI / 2, 3.6)
	_sandbags(w(98, 0, -49.6), 0.1, 3.0)
	_barrier(w(82, 0, -48), 0.6)
	_car(w(91, 0, -47.8), 1.2, Color(0.24, 0.27, 0.2))
	_drum(w(100.3, 0, -68), RUST)
	_drum(w(100.4, 0, -67.2), RUST * 0.85)
	_crates(w(102, 0, -73))
	boxes.append_array([["toolbox", w(96.6, 0.06, -68.4), 0.0], ["guncase", w(98.3, 0.06, -61.6), -PI / 2], ["drawers", w(88.6, 0.06, -68.4), 0.0], ["crate", w(84.7, 0.06, -58.0), PI / 2], ["computer", w(97.5, 0.82, -58.2), -PI / 2],
		["medbox", w(87.2, 0.86, -62.6), 0.1], ["toolbox", w(103.4, 0.0, -51.4), -PI / 2]])
	_store("radio", "Transmitter room", w(115, 0, -52), -PI / 2)

# ---- The fuel stop --------------------------------------------------------

func _fuel() -> void:
	_place("fuel", "Fuel stop", 0, -5, 72, 56, ["scav", "deserter"], [
		[w(-9, 0, -8.5), w(-7.8, 0, -11), w(-9, 0, -8.5), w(-13.5, 0, -9.5)], [w(2, 0, 9), w(-15, 0, 9), w(-15, 0, -0.5), w(2, 0, -0.5)],
		[w(18.8, 0, -8), w(20, 0, -1), w(13, 0, -2)], [w(29, 0, -20), w(17, 0, -20), w(12, 0, -25)]])
	_pave(-25.5, -27, 22.5, 14)
	for i in 14:
		var c := Color(0.14, 0.14, 0.145)
		_slab(_rng.randf_range(-24, 20), _rng.randf_range(-4, 13), _rng.randf_range(0.6, 2.2), _rng.randf_range(0.5, 1.6), c, 0.046)
	roofs.append_array([Rect2(-17, -16, 16, 9), Rect2(9, -15, 15, 11), Rect2(-14.5, -0.5, 17, 9), Rect2(0, 27.8, 6, 4.4)])
	_canopy()
	_shop()
	_garage()
	_yard()
	_roadblock()
	_field()
	boxes.append_array([["medbox", w(-2.6, 0.42, -14.6), 0.2], ["drawers", w(-8.6, 0.06, -15.6), 0.0], ["safe", w(-13.2, 0.06, -15.5), 0.0], ["fridge", w(-12.6, 0.06, -11.98), 0.0],
		["toolbox", w(19.4, 0.95, -14.1), 0.1], ["gearbox", w(15.0, 0.06, -14.55), 0.0], ["crate", w(-9.8, 0.04, -27.7), 0.05], ["crate", w(28.4, 0, -27.8), 0.5],
		["medbox", w(26.8, 0, 24.2), -1.2], ["drawers", w(1.0, 0, 31.85), PI]])
	_store("fuel", "Fuel stop lock-up", w(-34, 0, -24), PI / 2)

func _canopy() -> void:
	blocks.box(w(-6, 4.95, 4), w(17, 0.7, 9), Color(0.55, 0.53, 0.48), "metal")
	blocks.box(w(-6, 4.95, 8.53), w(17.1, 0.72, 0.08), TEAL)
	blocks.box(w(-6, 4.95, -0.53), w(17.1, 0.72, 0.08), TEAL)
	blocks.box(w(2.53, 4.95, 4), w(0.08, 0.72, 9.1), TEAL)
	blocks.box(w(-14.53, 4.95, 4), w(0.08, 0.72, 9.1), TEAL)
	blocks.box(w(-6, 4.57, 4), w(16, 0.06, 8), Color(0.36, 0.36, 0.34))
	for x: float in [-11.0, -1.0]:
		blocks.box(w(x, 0.06, 4), w(1.5, 0.12, 7), CONCRETE * 0.95)
		for z: float in [1.6, 6.4]:
			blocks.box(w(x, 2.35, z), w(0.4, 4.7, 0.4), Color(0.5, 0.48, 0.44), "metal")
			blocks.box(w(x, 0.8, z), w(0.44, 0.9, 0.44), Color(0.47, 0.37, 0.13))
		for z: float in [3.1, 4.9]:
			_pump(w(x, 0.12, z))
		for z: float in [2.4, 5.6]:
			blocks.box(w(x, 4.51, z), w(1.3, 0.08, 0.35), Color(0.7, 0.7, 0.64))
	# Price sign by the road
	blocks.box(w(6.5, 3.2, 12), w(0.3, 6.4, 0.3), STEEL, "metal")
	blocks.box(w(6.5, 5.3, 12), w(0.36, 2.8, 2.2), TEAL * 0.9, "metal")
	for i in 3:
		blocks.box(w(6.5, 6.1 - i * 0.75, 12), w(0.4, 0.5, 1.8), Color(0.62, 0.59, 0.49) * (0.95 - i * 0.12))
	_car(w(-14.0, 0, 3.6), 1.45, Color(0.36, 0.17, 0.13))
	_van(w(2.6, 0, 5.2), 1.72, Color(0.45, 0.46, 0.43))
	_barrier(w(-6, 0, 11.2), 0.05)
	_barrier(w(-8.4, 0, 11.4), -0.1)
	_crates(w(-5.6, 0, 1.2))

func _shop() -> void:
	var a := w(-17, 0, -16)
	var b := w(-1, 0, -16)
	var c := w(-1, 0, -7)
	var d := w(-17, 0, -7)
	_wall(d, c, 3.4, PLASTER, [[2.6, 2.6, 0.9, 2.4], [7.6, 1.5, 0.0, 2.25], [12.4, 3.4, 0.9, 2.4]])
	_wall(a, b, 3.4, PLASTER, [[3.0, 1.0, 1.4, 2.3], [11.0, 1.4, 0.0, 2.2]])
	_wall(a, d, 3.4, PLASTER, [[6.0, 1.8, 1.0, 2.3]])
	_wall(b, c, 3.4, PLASTER, [[5.5, 1.4, 0.0, 2.2]])
	_wall(w(-16.9, 0, -12.4), w(-1.1, 0, -12.4), 3.3, PLASTER * 0.86, [[9.6, 1.4, 0.0, 2.2]], 0.18)
	_slab(-9, -11.5, 16, 9, Color(0.36, 0.35, 0.31), 0.06)
	blocks.box(w(-9, 3.5, -11.5), w(17, 0.24, 10), Color(0.25, 0.25, 0.25), "concrete")
	for z: float in [-16.45, -6.55]:
		blocks.box(w(-9, 3.78, z), w(17, 0.36, 0.18), PLASTER * 0.7)
	for x: float in [-17.45, -0.55]:
		blocks.box(w(x, 3.78, -11.5), w(0.18, 0.36, 10), PLASTER * 0.7)
	blocks.box(w(-9, 3.05, -6.75), w(9, 0.8, 0.16), TEAL)
	_sign("FUEL + FOOD", w(-9, 3.05, -6.65), 0.0, 118, Color(0.72, 0.68, 0.55))
	blocks.box(w(-14, 4.0, -13), w(1.4, 0.8, 1.2), STEEL, "metal")
	blocks.box(w(-5, 3.95, -10), w(1.0, 0.7, 1.0), STEEL * 0.9, "metal")
	# Inside: shelves, a counter, fridges and a back room
	for x: float in [-14.4, -11.8]:
		_shelf(w(x, 0, -9.7), 3.0, 0.0)
	_shelf(w(-5.6, 0, -9.0), 2.6, PI / 2)
	blocks.box(w(-3.2, 0.52, -10.9), w(0.7, 1.04, 2.5), WOOD * 1.1, "wood")
	blocks.box(w(-3.2, 1.07, -10.9), w(0.82, 0.06, 2.6), DARK)
	blocks.box(w(-3.2, 1.25, -11.3), w(0.4, 0.3, 0.45), Color(0.4, 0.39, 0.34))
	for i in 3:
		blocks.box(w(-15.9 + i * 1.05, 1.02, -12.0), w(1.0, 2.04, 0.6), Color(0.5, 0.51, 0.49), "metal")
		blocks.box(w(-15.9 + i * 1.05, 1.1, -11.69), w(0.84, 1.6, 0.03), Color(0.1, 0.14, 0.15))
	_shelf(w(-15.2, 0, -14.4), 2.6, 0.0)
	_crates(w(-11.5, 0, -14.8))
	blocks.box(w(-2.6, 0.38, -14.6), w(1.8, 0.07, 0.85), WOOD, "wood")
	blocks.box(w(-2.6, 0.18, -14.6), w(1.6, 0.36, 0.7), WOOD * 0.7)
	_litter(-9, -10, 14, 5, 26)
	_lamp(w(-9, 2.9, -9.5), Color(1.0, 0.82, 0.55), 1.5, 8.0)

func _garage() -> void:
	var a := w(9, 0, -15)
	var b := w(24, 0, -15)
	var c := w(24, 0, -4)
	var d := w(9, 0, -4)
	_wall(d, c, 4.3, BRICK, [[3.9, 4.0, 0.0, 3.3], [10.6, 4.0, 0.0, 3.3]])
	_wall(a, b, 4.3, BRICK, [[11.5, 1.4, 0.0, 2.2]])
	_wall(a, d, 4.3, BRICK, [[4.0, 1.4, 0.0, 2.2], [8.0, 1.6, 1.2, 2.3]])
	_wall(b, c, 4.3, BRICK, [[5.0, 2.2, 1.2, 2.4]])
	_slab(16.5, -9.5, 15, 11, Color(0.3, 0.3, 0.295), 0.06)
	blocks.box(w(16.5, 4.42, -9.5), w(15.8, 0.24, 11.8), Color(0.29, 0.22, 0.19), "metal")
	for i in 16:
		blocks.box(w(9.1 + i, 4.58, -9.5), w(0.08, 0.09, 11.8), Color(0.25, 0.18, 0.15))
	# Half-open shutters
	blocks.box(w(12.9, 3.0, -4.05), w(4, 0.75, 0.1), STEEL, "metal")
	blocks.box(w(19.6, 2.95, -4.05), w(4, 0.9, 0.1), STEEL * 0.9, "metal")
	_sign("REPAIRS", w(16.5, 3.8, -3.84), 0.0, 100, Color(0.62, 0.58, 0.47))
	# Car on a lift, benches, tyres
	for s: float in [-1.0, 1.0]:
		blocks.box(w(13 + s * 1.35, 1.4, -9.5), w(0.25, 2.8, 0.35), Color(0.45, 0.33, 0.1), "metal")
		blocks.box(w(13 + s * 0.8, 1.42, -9.5), w(0.9, 0.12, 2.6), STEEL)
	_car(w(13, 1.42, -9.5), 0.0, Color(0.24, 0.29, 0.33), false)
	blocks.solid(w(13, 2.1, -9.5), w(1.9, 1.4, 4.2), "metal")
	_bench(w(20.5, 0, -14.2), 3.6, 0.0)
	_bench(w(23.2, 0, -12.0), 2.4, PI / 2)
	_tyres(w(10.1, 0, -14.1), 4)
	_tyres(w(11.0, 0, -14.2), 3)
	_tyres(w(18.0, 0, -5.4), 2)
	_drum(w(22.9, 0, -5.2), RUST)
	_drum(w(22.2, 0, -5.0), TEAL * 1.1)
	_crates(w(16.6, 0, -8.6))
	_litter(16.5, -9.5, 13, 9, 20)
	_lamp(w(19, 3.7, -9.5), Color(0.85, 0.92, 0.9), 1.5, 10.0)
	_drum(w(8.2, 0, -4.9), RUST)
	_tyres(w(8.0, 0, -6.1), 3)

func _yard() -> void:
	_container(w(-12, 0, -29.5), 0.0, Color(0.31, 0.17, 0.13))
	_container(w(-4.6, 0, -30.2), 0.12, Color(0.19, 0.27, 0.31))
	_container(w(-11.4, 2.6, -29.8), 0.05, Color(0.33, 0.32, 0.24))
	_container(w(9, 0, -22), PI / 2, Color(0.24, 0.29, 0.2))
	_container(w(17, 0, -31), 0.0, Color(0.36, 0.27, 0.14))
	for z: float in [-15.0, -10.5]:
		var turn := Basis(Vector3.FORWARD, PI / 2)
		blocks.tube(w(31.5, 2.0, z), 1.4, 6.0, Color(0.52, 0.51, 0.46), 12, -1.0, turn)
		blocks.solid(w(31.5, 2.0, z), w(6, 2.6, 2.4), "metal")
		for x: float in [29.5, 33.5]:
			blocks.box(w(x, 0.4, z), w(0.4, 0.8, 2.2), CONCRETE, "concrete")
	_truck(w(24.5, 0, -24), 0.25)
	_crates(w(-1, 0, -22))
	_crates(w(14, 0, -24.5))
	_crates(w(29, 0, -25.5))
	_barrier(w(3.6, 0, -27), 1.4)
	_barrier(w(20.5, 0, -19), 0.1)
	_barrier(w(-9, 0, -21), 0.05)
	_tyres(w(-17.5, 0, -19.5), 4)
	_tyres(w(-16.6, 0, -19.3), 2)
	_drum(w(5.6, 0, -17.2), RUST)
	_drum(w(6.3, 0, -17.0), RUST * 0.8)
	_drum(w(5.9, 0, -17.8), TEAL)
	_sandbags(w(31, 0, -26), 0.7, 3.2)
	_sandbags(w(12, 0, -28), 0.0, 3.0)
	# A dumpster by the shop
	blocks.box(w(-19.3, 0.65, -13), w(1.3, 1.3, 2.3), Color(0.2, 0.27, 0.2), "metal")
	blocks.box(w(-19.3, 1.34, -13), w(1.4, 0.08, 2.4), DARK)

func _roadblock() -> void:
	_sandbags(w(23, 0, 16), PI / 2 + 0.1, 4.0)
	_sandbags(w(24.5, 0, 20.6), PI / 2 - 0.2, 3.0)
	_barrier(w(19, 0, 15.4), 1.3)
	_barrier(w(18.4, 0, 20.2), 1.8)
	_car(w(33, 0, 15.8), 1.3, Color(0.3, 0.31, 0.28))
	blocks.box(w(28.5, 1.25, 24.6), w(2.4, 2.5, 2.4), Color(0.33, 0.36, 0.28), "metal")
	blocks.box(w(28.5, 2.56, 24.6), w(2.8, 0.14, 2.8), STEEL)
	blocks.box(w(28.5, 1.6, 23.38), w(1.5, 0.8, 0.04), DARK)
	_bus(w(-27, 0, 16.6), 0.32)
	_car(w(-1.5, 0, 19.8), 1.75, Color(0.42, 0.39, 0.31))
	_car(w(10.5, 0, 17.0), 2.0, Color(0.17, 0.21, 0.27))

func _field() -> void:
	# A shed south of the road
	var c := w(3, 0, 30)
	_wall(c + w(-3, 0, -2.2), c + w(3, 0, -2.2), 2.6, WOOD, [[1.4, 1.2, 1.0, 1.9], [4.3, 1.3, 0.0, 2.1]], 0.14, "wood")
	_wall(c + w(-3, 0, 2.2), c + w(3, 0, 2.2), 2.6, WOOD, [], 0.14, "wood")
	_wall(c + w(-3, 0, -2.2), c + w(-3, 0, 2.2), 2.6, WOOD, [[2.2, 1.3, 1.0, 1.9]], 0.14, "wood")
	_wall(c + w(3, 0, -2.2), c + w(3, 0, 2.2), 2.6, WOOD, [], 0.14, "wood")
	for s: float in [-1.0, 1.0]:
		blocks.box(c + w(0, 3.0, s * 1.3), w(6.8, 0.1, 2.9), RUST * 0.9, "metal", Basis(Vector3.RIGHT, s * 0.32))
	_crates(c + w(-1.7, 0, 1.0))
	for at: Vector3 in [w(-24, 0, 27), w(-13, 0, 31), w(-8, 0, 25.5), w(16, 0, 27), w(22, 0, 32), w(-31, 0, 23.5), w(34, 0, 29), w(-20, 0, 23)]:
		blocks.rock(at, w(_rng.randf_range(1.4, 2.6), _rng.randf_range(1.0, 1.9), _rng.randf_range(1.4, 2.4)), Color(0.37, 0.365, 0.34))
	for x: float in [-33.0, -26.0]:
		_log(w(x, 0, 26.5 + (x + 33) * 0.3), 3.6, 0.4)
	_log(w(-16, 0, 28), 4.0, -0.3)
	_log(w(11, 0, 26), 3.4, 0.1)
	# West side, along the forecourt
	_barrier(w(-23, 0, 6), 1.5)
	_barrier(w(-26, 0, -3), 0.3)
	_crates(w(-22, 0, -7))
	_car(w(-31, 0, -14), 0.6, Color(0.27, 0.2, 0.16))
	blocks.rock(w(-32, 0, 5), w(2.6, 2.0, 2.2), Color(0.36, 0.355, 0.33))
	blocks.rock(w(-35, 0, -24), w(3.2, 2.4, 2.6), Color(0.36, 0.355, 0.33))
	blocks.rock(w(33, 0, 4), w(2.6, 1.8, 2.4), Color(0.36, 0.355, 0.33))
	_sandbags(w(28.5, 0, 3), 0.4, 3.0)
	_crates(w(30, 0, -3.4))
