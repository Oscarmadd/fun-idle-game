class_name Docks
extends World
## Port Greave: a dead harbor between the hills and the sea. Closer and harder than the valley.

const TAR := Color(0.2, 0.2, 0.205)
const YARD := Color(0.43, 0.425, 0.41)
const WHITE := Color(0.6, 0.62, 0.61)
const FROST := Color(0.5, 0.58, 0.6)
const PAINTS := [Color(0.318, 0.189, 0.155), Color(0.185, 0.253, 0.307), Color(0.2, 0.31, 0.24), Color(0.404, 0.315, 0.186), Color(0.4, 0.4, 0.37), Color(0.27, 0.2, 0.3)]

func _lay_out() -> void:
	half = Vector2(96, 62)
	title = "Port Greave"
	about = "A dead harbor under the hills. Tight lanes, short sight lines and better loot, with somebody around most corners."
	road_z = -8.0
	shore = 62.0
	wooded = 0.5
	quiet = 45.0
	view = [w(-54, 3.2, -3), w(-10, 7.0, 40)]
	starts = [{ at = w(-90, 0, -56), side = "west" }, { at = w(-91, 0, 36), side = "west" }, { at = w(-54, 0, -57), side = "west" },
		{ at = w(91, 0, -28), side = "east" }, { at = w(91, 0, 38), side = "east" }, { at = w(58, 0, -57), side = "east" }]
	exits = [{ name = "Port gate", at = w(-91, 0, -8), side = "west" }, { name = "Breakwater", at = w(-90, 0, 56), side = "west" }, { name = "North fence", at = w(-46, 0, -57), side = "west" },
		{ name = "Rail tunnel", at = w(89, 0, -46), side = "east" }, { name = "East gate", at = w(91, 0, -8), side = "east" }, { name = "Pilot pier", at = w(90, 0, 56), side = "east" }]
	tracks = [
		[PackedVector2Array([Vector2(-72, -24), Vector2(-70, -12)]), 4.0],
		[PackedVector2Array([Vector2(-73, 8), Vector2(-72, -4)]), 3.4],
		[PackedVector2Array([Vector2(-90, 54), Vector2(-76, 44), Vector2(-64, 40), Vector2(-52, 44)]), 2.4],
		[PackedVector2Array([Vector2(-88, -54), Vector2(-70, -52), Vector2(-50, -50)]), 1.8],
	]
	trails = [
		[w(-56, 0, -8), w(-56, 0, 6), w(-54, 0, 30), w(-54, 0, 46), w(-52, 0, 20)],
		[w(-48, 0, -14), w(-24, 0, -10), w(6, 0, -8), w(34, 0, -8), w(6, 0, -14)],
		[w(34, 0, 0), w(36, 0, 18), w(35, 0, 40), w(60, 0, 41), w(35, 0, 30)],
		[w(40, 0, -56), w(60, 0, -55), w(84, 0, -54), w(62, 0, -56)],
		[w(-84, 0, 36), w(-62, 0, 44), w(-60, 0, 30), w(-78, 0, 34)],
	]
	_streets()
	_customs()
	_rail_yard()
	_market()
	_hostel()
	_stacks()
	_cold()
	_quay()
	for e in exits:
		_gate(e.at)

# ---- Streets and water ----------------------------------------------------

func _streets() -> void:
	var far := half.x + 72.0
	for i in int(far * 2 / 8.0):
		_slab(-far + (i + 0.5) * 8.0, road_z, 8.0, 8, TAR, 0.05)
		_slab(-far + (i + 0.5) * 8.0, road_z, 2.6, 0.16, Color(0.52, 0.5, 0.42), 0.062)
	_clear.append(Rect2(-far, road_z - 5, far * 2, 10))
	_paved.append(Rect2(-far, road_z - 4, far * 2, 8))
	roads.append(Rect2(-half.x, road_z - 4, half.x * 2, 8))
	# The working part of the port is one slab of concrete.
	_pave(-50, -3.5, 88, 43, true, YARD)
	_pave(-86, 43, 88, 61.5, true, CONCRETE * 0.92)
	# The quay wall, and gray water as far as the fog lets you see.
	for i in 24:
		blocks.box(w(-96 + (i + 0.5) * 8.0, -1.9, 62.6), w(8.0, 3.9, 3.6), CONCRETE * _rng.randf_range(0.62, 0.72))
		_drop(w(-92 + i * 8.0, 0, 61.6))
	for i in 12:
		for j in 7:
			blocks.box(w(-330 + i * 60.0, -1.75, 92 + j * 60.0), w(60, 0.1, 60), Color(0.15, 0.185, 0.195), "", Basis.IDENTITY, Looks.WATER)
	for i in 5:
		_flood(w(-44 + i * 32.0, 0, 44.4), PI)
	for i in 6:
		_flood(w(-78 + i * 31.0, 0, road_z + 4.9), PI)
	_car(w(-66, 0, -9.6), 1.4, Color(0.3, 0.32, 0.34))
	_truck(w(-31, 0, -5.9), -1.52)
	_barrier(w(-20, 0, -10.4), 1.4)
	_barrier(w(-19.4, 0, -6.4), 1.7)
	_van(w(15, 0, -10), 1.75, Color(0.42, 0.4, 0.34))
	_car(w(44, 0, -6.2), 1.62, Color(0.324, 0.215, 0.174))
	_barrier(w(66, 0, -9.8), 1.5)
	_sandbags(w(70, 0, -5.8), PI / 2, 3.4)
	_truck(w(83, 0, -9.8), 1.7)
	for at: Vector3 in [w(-88, 0, 12), w(-84, 0, -20), w(-52, 0, -30), w(-92, 0, -36), w(90, 0, -20), w(92, 0, 16), w(72, 0, -55), w(48, 0, -52), w(-76, 0, -56), w(-60, 0, 36)]:
		blocks.rock(at, w(_rng.randf_range(1.6, 3.0), _rng.randf_range(1.2, 2.2), _rng.randf_range(1.6, 2.8)), Color(0.36, 0.36, 0.35))

## A bollard on the edge.
func _drop(at: Vector3) -> void:
	blocks.tube(at + w(0, 0.3, -0.7), 0.2, 0.6, Color(0.17, 0.17, 0.18), 8, -1.0, Basis.IDENTITY, "metal")
	blocks.tube(at + w(0, 0.62, -0.7), 0.3, 0.14, Color(0.2, 0.2, 0.21), 8)
	blocks.box(at + w(4, 0.12, 0.3), w(7.9, 0.24, 0.3), Color(0.47, 0.416, 0.225) if int(at.x) % 16 == 4 else CONCRETE * 0.8)

## A tall lamp. Only the ones near you are lit, which is all anyone can tell.
func _flood(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.tube(at + w(0, 3.6, 0), 0.1, 7.2, STEEL * 0.8, 6, 0.07, Basis.IDENTITY, "metal")
	blocks.box(at + b * w(0, 7.1, -0.8), w(0.1, 0.1, 1.7), STEEL * 0.8, "", b)
	_lamp(at + b * w(0, 6.7, -1.5), Color(1.0, 0.74, 0.42), 2.2, 15.0)

# ---- The customs house ----------------------------------------------------

func _customs() -> void:
	_place("customs", "Customs house", -72, -35, 42, 34, ["guard", "deserter"], [
		[w(-82, 0, -31), w(-72.6, 0, -31), w(-62.6, 0, -34)], [w(-72, 0, -22), w(-58, 0, -24), w(-57, 0, -40)], [w(-80, 0, -41.5), w(-73, 0, -36.6), w(-68, 0, -41)]])
	_pave(-88, -48, -54, -19)
	var c := Color(0.42, 0.3, 0.25)
	_room(-86, -45, -60, -27, 3.6, c, { s = [[3.4, 2.4, 0.9, 2.4], [9.0, 2.4, 0.9, 2.4], [14.0, 2.4, 0.0, 2.6], [19.0, 2.4, 0.9, 2.4], [23.6, 1.6, 0.9, 2.4]], n = [[4.0, 1.4, 0.0, 2.2], [11.0, 2.0, 1.0, 2.2], [20.2, 2.0, 1.0, 2.2]],
		e = [[12.0, 1.6, 0.0, 2.3], [5.0, 2.0, 1.0, 2.2]], w = [[13.0, 2.4, 0.9, 2.4], [4.0, 2.0, 1.0, 2.2]] }, "gable", Color(0.2, 0.21, 0.23), 0.3, "concrete", Color(0.38, 0.36, 0.32))
	var inner := PLASTER * 0.9
	_wall(w(-85.8, 0, -37.8), w(-60.2, 0, -37.8), 3.5, inner, [[3.4, 1.4, 0.0, 2.2], [12.0, 1.6, 0.0, 2.2], [21.6, 1.4, 0.0, 2.2]], 0.18)
	for x: float in [-77.4, -68.6]:
		_wall(w(x, 0, -44.8), w(x, 0, -37.9), 3.5, inner, [[2.4, 1.4, 0.0, 2.2]] if x < -70.0 else [], 0.18)
	# The search hall: long tables, a counter and a dead scanner
	for x: float in [-81.0, -76.6]:
		_table(w(x, 0.06, -33.6), 0.0, Vector2(2.6, 0.9))
	blocks.box(w(-66.2, 0.58, -33.4), w(0.8, 1.16, 5.0), WOOD * 1.05, "wood")
	blocks.box(w(-66.2, 1.18, -33.4), w(0.95, 0.06, 5.1), DARK)
	blocks.box(w(-70.6, 0.75, -29.6), w(1.2, 1.5, 2.4), STEEL * 1.2, "metal")
	blocks.box(w(-70.6, 1.0, -29.6), w(1.24, 0.7, 1.4), DARK)
	_desk(w(-81.6, 0.06, -43.4), 0.0)
	_desk(w(-73.0, 0.06, -43.4), 0.0)
	_desk(w(-64.6, 0.06, -43.4), 0.0)
	_shelf(w(-84.9, 0, -41.0), 2.4, 0.0)
	_shelf(w(-61.2, 0, -41.0), 3.0, 0.0)
	_litter(-73, -36, 24, 16, 40)
	_lamp(w(-73, 3.1, -32), Color(0.95, 0.88, 0.68), 1.5, 10.0)
	_lamp(w(-73, 3.1, -41.5), Color(0.95, 0.88, 0.68), 1.0, 7.0)
	_sign("CUSTOMS", w(-72, 3.15, -26.78), 0.0, 130, Color(0.75, 0.7, 0.56))
	blocks.tube(w(-58, 4.2, -21.6), 0.07, 8.4, WHITE, 6, -1.0, Basis.IDENTITY, "metal")
	blocks.box(w(-57.1, 7.5, -21.6), w(1.7, 1.0, 0.04), Color(0.158, 0.199, 0.281))
	_van(w(-80, 0, -22.8), 1.5, WHITE * 0.9)
	_car(w(-62.4, 0, -22.4), 0.2, Color(0.15, 0.17, 0.2))
	_barrier(w(-70, 0, -18.4), 0.0)
	_barrier(w(-75, 0, -18.2), 0.08)
	_crates(w(-56.6, 0, -33))
	_fence_line(w(-88, 0, -17), w(-78, 0, -17))
	_fence_line(w(-66, 0, -17), w(-54, 0, -17))
	boxes.append_array([["safe", w(-75.0, 0.06, -44.3), 0.0], ["computer", w(-81.8, 0.82, -43.4), 0.0], ["drawers", w(-79.4, 0.06, -44.3), 0.0], ["computer", w(-64.8, 0.82, -43.4), 0.0], ["drawers", w(-67.4, 0.06, -44.3), 0.0],
		["crate", w(-84.8, 0.06, -28.4), PI / 2], ["medbox", w(-80.8, 0.86, -33.6), 0.1]])
	_store("customs", "Bonded store", w(-92, 0, -46), PI / 2)

# ---- The rail yard --------------------------------------------------------

func _rail_yard() -> void:
	_place("rail", "Rail yard", -4, -38, 84, 40, ["deserter", "scav"], [
		[w(-30, 0, -46), w(-8, 0, -46), w(12, 0, -46), w(30, 0, -46)], [w(-22, 0, -24), w(-12, 0, -24), w(-6, 0, -16.5), w(-26, 0, -16.5)], [w(18, 0, -38), w(28, 0, -30), w(18, 0, -22)]])
	_clear.append(Rect2(-46, -56, 142, 27))
	for z: float in [-52.0, -42.0, -34.0]:
		_line(z, -46.0, 32.0 if z > -36.0 else 97.0)
	# Where the lines go into the hill
	for z: float in [-52.0, -42.0]:
		blocks.box(w(95.8, 2.6, z), w(0.5, 5.2, 4.6), Color(0.03, 0.03, 0.035), "concrete")
		blocks.box(w(95.4, 5.4, z), w(1.2, 0.9, 6.4), CONCRETE * 0.8, "concrete")
		for s: float in [-1.0, 1.0]:
			blocks.box(w(95.4, 2.6, z + s * 2.8), w(1.2, 5.2, 1.0), CONCRETE * 0.85, "concrete")
	for spot: Array in [[-36, -52, 0], [-24.4, -52, 2], [0, -52, 1], [11.6, -52, 0], [40, -52, 0], [-30, -42, 1], [-1, -42, 0], [22, -42, 2], [52, -42, 1], [63.6, -42, 0], [-14, -34, 0], [8, -34, 2]]:
		_wagon(w(spot[0], 0, spot[1]), spot[2], PAINTS[int(absf(spot[0])) % 5] * 0.9)
	blocks.box(w(33.2, 0.7, -34), w(0.7, 1.4, 2.6), Color(0.38, 0.156, 0.135), "metal")
	# The goods shed
	_room(-32, -30, -4, -18.6, 4.6, Color(0.34, 0.29, 0.22), { n = [[5.0, 3.6, 0.0, 3.2], [14.0, 3.6, 0.0, 3.2], [23.0, 3.6, 0.0, 3.2]], s = [[7.0, 3.2, 0.0, 3.0], [20.0, 3.2, 0.0, 3.0]], e = [[5.6, 1.6, 0.0, 2.2]], w = [[5.6, 1.8, 1.2, 2.4]] },
		"gable", RUST * 0.75, 0.2, "wood", Color(0.3, 0.27, 0.22))
	for at: Vector3 in [w(-28, 0, -20.6), w(-19, 0, -27.8), w(-8.4, 0, -21), w(-14, 0, -20.4)]:
		_crates(at)
	_sacks(w(-22.6, 0, -21.0), 0.2)
	_sacks(w(-10.6, 0, -27.6), 1.4)
	_lamp(w(-18, 4.2, -24), Color(1.0, 0.8, 0.5), 1.6, 11.0)
	_litter(-18, -24, 26, 10, 26)
	# The signal box
	_room(22, -28, 30, -20, 3.0, BRICK * 1.1, { s = [[2.2, 1.4, 0.0, 2.2], [5.6, 2.6, 1.0, 2.3]], n = [[4.0, 4.6, 1.0, 2.3]], w = [[4.0, 2.4, 1.0, 2.3]], e = [[4.0, 2.4, 1.0, 2.3]] }, "flat", Color(0.24, 0.25, 0.24))
	for i in 9:
		blocks.box(w(23.4 + i * 0.6, 0.65, -26.9), w(0.06, 1.2, 0.06), [RUST, TEAL, STEEL][i % 3], "", Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3)))
	blocks.box(w(25.8, 0.2, -26.9), w(5.6, 0.4, 0.5), DARK, "metal")
	_lamp(w(26, 2.7, -24), Color(1.0, 0.8, 0.5), 0.9, 6.0)
	for x: float in [-40.0, 38.0, 70.0]:
		blocks.tube(w(x, 2.4, -47), 0.09, 4.8, STEEL * 0.8, 6, -1.0, Basis.IDENTITY, "metal")
		blocks.box(w(x - 0.14, 4.4, -47), w(0.16, 0.9, 0.4), DARK)
		blocks.box(w(x - 0.24, 4.6, -47), w(0.05, 0.2, 0.2), Color(0.494, 0.154, 0.127))
	_logs(w(-37, 0, -25), 0.0, 6.0)
	_drum(w(-34, 0, -20), RUST)
	_drum(w(-33.4, 0, -20.7), TEAL)
	_barrier(w(12, 0, -24), 0.8)
	_container(w(13, 0, -18), 0.1, PAINTS[1])
	boxes.append_array([["crate", w(-31.2, 0.06, -24.4), PI / 2], ["toolbox", w(-5.0, 0.06, -28.6), -PI / 2], ["crate", w(-16.4, 0.06, -19.4), PI], ["drawers", w(29.4, 0.06, -21.6), -PI / 2], ["guncase", w(28.8, 0.06, -27.2), 0.0], ["gearbox", w(6.6, 0, -30), 0.0]])
	_store("rail", "Mail room", w(40, 0, -26), -PI / 2)

## Two rails on their sleepers.
func _line(z: float, from: float, to: float) -> void:
	rails.append([w(from, 0, z), w(minf(to, half.x), 0, z)])
	var x := from
	while x < to:
		blocks.box(w(x, 0.02, z), w(0.26, 0.12, 2.5), WOOD * _rng.randf_range(0.55, 0.75))
		x += 0.85
	for side: float in [-0.75, 0.75]:
		var at := from
		while at < to:
			var long := minf(12.0, to - at)
			blocks.box(w(at + long / 2, 0.13, z + side), w(long, 0.12, 0.08), Color(0.36, 0.27, 0.21))
			at += 12.0

## A freight wagon: 0 is a boxcar, 1 a flat car with a container on it, 2 a tank.
func _wagon(at: Vector3, kind: int, color: Color) -> void:
	yards.append(Rect2(at.x - 5.2, at.z - 1.3, 10.4, 2.6))
	blocks.box(at + w(0, 0.95, 0), w(10.4, 0.3, 2.5), DARK * 1.3)
	blocks.solid(at + w(0, 0.55, 0), w(10.4, 1.1, 2.3), "metal")
	for x: float in [-3.6, -2.4, 2.4, 3.6]:
		for s: float in [-0.75, 0.75]:
			blocks.tube(at + w(x, 0.5, s), 0.42, 0.14, RUST * 0.7, 9, -1.0, Basis(Vector3.RIGHT, PI / 2))
	match kind:
		0:
			blocks.box(at + w(0, 2.4, 0), w(10.0, 2.6, 2.5), color, "wood")
			blocks.box(at + w(0, 3.76, 0), w(10.2, 0.16, 2.7), color * 0.6)
			for s: float in [-1.0, 1.0]:
				blocks.box(at + w(0, 2.35, s * 1.28), w(2.4, 2.3, 0.08), color * 0.78)
				for i in 9:
					blocks.box(at + w(-4.8 + i * 1.2, 2.4, s * 1.27), w(0.1, 2.6, 0.06), color * 0.7)
		1:
			_container(at + w(-1.6, 1.1, 0), 0.0, color * 1.1)
		2:
			blocks.tube(at + w(0, 2.3, 0), 1.2, 9.4, color.lerp(DARK, 0.4), 12, -1.0, Basis(Vector3.BACK, PI / 2))
			blocks.solid(at + w(0, 2.2, 0), w(9.4, 2.3, 2.1), "metal")
			blocks.tube(at + w(0, 3.6, 0), 0.4, 0.5, DARK * 1.4, 8)

func _sacks(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	for row in 3:
		for i in 3:
			for j in 2:
				blocks.box(at + b * w((i - 1) * 0.72, 0.17 + row * 0.27, (j - 0.5) * 0.5), w(0.7, 0.27, 0.48), Color(0.45, 0.39, 0.28) * _rng.randf_range(0.85, 1.1), "", b.rotated(Vector3.UP, _rng.randf_range(-0.08, 0.08)))
	blocks.solid(at + w(0, 0.42, 0), w(2.2, 0.84, 1.0), "dirt", b)

# ---- The fish market ------------------------------------------------------

func _market() -> void:
	_place("market", "Fish market", 66, -26, 42, 26, ["scav", "scav"], [
		[w(54, 0, -26), w(66, 0, -26), w(79, 0, -26)], [w(79, 0, -18), w(66, 0, -17), w(52, 0, -18)], [w(79, 0, -35.4), w(60, 0, -35.4), w(50.4, 0, -28)]])
	_pave(48, -37, 86, -13)
	for x0: float in [52.0, 69.0]:
		_shed(x0, -33, x0 + 13.0, -19, 3.6, Color(0.24, 0.33, 0.34))
		for i in 3:
			for z: float in [-30.0, -22.6]:
				_stall(w(x0 + 2.4 + i * 4.1, 0, z), PI if z < -26.0 else 0.0, [Color(0.364, 0.187, 0.16), Color(0.18, 0.28, 0.36), Color(0.44, 0.4, 0.3)][(i + int(x0)) % 3])
		_lamp(w(x0 + 6.5, 3.3, -26), Color(0.85, 0.94, 0.95), 1.1, 8.0)
	_van(w(50, 0, -33), 0.1, Color(0.44, 0.48, 0.48))
	_truck(w(84, 0, -20), 0.05)
	_ice(w(67, 0, -18.6))
	_crates(w(58, 0, -15.6))
	_drum(w(66.8, 0, -34.6), TEAL)
	_litter(66, -26, 32, 14, 46)
	_sign("FISH", w(58.5, 3.95, -18.68), 0.0, 150, Color(0.7, 0.72, 0.68))
	boxes.append_array([["fridge", w(67.2, 0.04, -29.4), PI / 2], ["crate", w(83.6, 0.04, -28.6), -PI / 2], ["drawers", w(51.2, 0.04, -22.6), PI / 2], ["toolbox", w(67.0, 0.04, -23.4), PI / 2]])

## A roof on posts.
func _shed(x0: float, z0: float, x1: float, z1: float, high: float, color: Color) -> void:
	roofs.append(Rect2(x0, z0, x1 - x0, z1 - z0))
	for i in 4:
		for z: float in [z0 + 0.2, z1 - 0.2]:
			var x := lerpf(x0 + 0.2, x1 - 0.2, i / 3.0)
			blocks.box(w(x, high / 2, z), w(0.2, high, 0.2), STEEL * 0.8, "metal")
	var mid := w((x0 + x1) / 2, high, (z0 + z1) / 2)
	var span := (z1 - z0) / 2 + 0.5
	for s: float in [-1.0, 1.0]:
		blocks.box(mid + w(0, 0.75, s * span / 2), w(x1 - x0 + 0.8, 0.1, span / cos(0.22) + 0.06), color, "metal", Basis(Vector3.RIGHT, s * 0.22))
	for i in 4:
		blocks.box(mid + w(lerpf(-1, 1, i / 3.0) * ((x1 - x0) / 2 - 0.2), 0.05, 0), w(0.12, 0.14, z1 - z0), STEEL * 0.7)

func _stall(at: Vector3, turn: float, color: Color) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + w(0, 0.45, 0), w(2.6, 0.9, 1.1), WOOD * 1.1, "wood", b)
	blocks.box(at + b * w(0, 0.94, 0.06), w(2.7, 0.07, 1.25), Color(0.5, 0.52, 0.5), "", b)
	for i in 3:
		if _rng.randf() < 0.75:
			var c := at + b * w(-0.85 + i * 0.85, 1.04, 0.05)
			blocks.box(c, w(0.7, 0.14, 0.8), [WOOD * 1.3, WHITE, Color(0.227, 0.295, 0.376)][i], "", b)
			blocks.box(c + w(0, 0.08, 0), w(0.6, 0.04, 0.7), Color(0.55, 0.6, 0.62), "", b)
	for x: float in [-1.3, 1.3]:
		blocks.box(at + b * w(x, 1.2, 0.5), w(0.06, 2.4, 0.06), STEEL, "", b)
	blocks.box(at + b * w(0, 2.35, 0.55), w(2.9, 0.05, 1.3), color, "", b * Basis(Vector3.RIGHT, 0.28))

func _ice(at: Vector3) -> void:
	blocks.box(at + w(0, 0.7, 0), w(1.8, 1.4, 1.0), WHITE, "metal")
	blocks.box(at + w(0, 1.43, 0), w(1.86, 0.08, 1.06), FROST)
	_sign("ICE", at + w(0, 0.8, 0.52), 0.0, 90, Color(0.231, 0.313, 0.401))

# ---- The dockers' hostel --------------------------------------------------

func _hostel() -> void:
	_place("hostel", "Dockers’ hostel", -73, 18, 36, 32, ["scav"], [
		[w(-81, 0, 18), w(-73, 0, 18), w(-65, 0, 18)], [w(-60, 0, 10), w(-60, 0, 26), w(-73, 0, 29)], [w(-73, 0, 6), w(-86, 0, 8), w(-87, 0, 20)]])
	_pave(-88, 4, -56, 32, true, Color(0.36, 0.34, 0.31))
	var c := Color(0.5, 0.45, 0.36)
	_room(-84, 10, -62, 26, 3.2, c, { n = [[3.0, 1.8, 0.9, 2.2], [5.8, 1.8, 0.9, 2.2], [11.4, 1.6, 0.0, 2.2], [16.0, 1.8, 0.9, 2.2], [20.0, 1.6, 0.9, 2.2]], s = [[4.0, 2.0, 0.9, 2.2], [7.4, 2.0, 0.9, 2.2], [17.0, 1.5, 0.0, 2.2]],
		w = [[8.0, 1.5, 0.0, 2.2]], e = [[8.0, 1.5, 0.0, 2.2]] }, "gable", Color(0.28, 0.2, 0.17), 0.26, "concrete", Color(0.33, 0.29, 0.24))
	var inner := c * 0.85
	_wall(w(-83.8, 0, 16.4), w(-62.2, 0, 16.4), 3.1, inner, [[3.0, 1.4, 0.0, 2.2], [11.2, 1.8, 0.0, 2.2], [18.6, 1.4, 0.0, 2.2]], 0.16)
	_wall(w(-83.8, 0, 19.6), w(-62.2, 0, 19.6), 3.1, inner, [[4.6, 1.4, 0.0, 2.2], [16.0, 2.4, 0.0, 2.2]], 0.16)
	for x: float in [-76.6, -69.0]:
		_wall(w(x, 0, 10.1), w(x, 0, 16.3), 3.1, inner, [], 0.16)
	_wall(w(-74, 0, 19.7), w(-74, 0, 25.9), 3.1, inner, [[3.0, 1.4, 0.0, 2.2]], 0.16)
	for x: float in [-82.8, -80.2, -78.0, -67.8, -63.2]:
		_bed(w(x, 0.06, 11.6), 0.0, [Color(0.3, 0.33, 0.36), Color(0.36, 0.26, 0.2)][int(-x) % 2])
	for x: float in [-82.8, -79.6]:
		_bed(w(x, 0.06, 24.4), PI, Color(0.28, 0.32, 0.26))
	# The canteen
	for x: float in [-71.0, -67.0]:
		_table(w(x, 0.06, 22.0), 0.0, Vector2(2.0, 0.8))
	blocks.box(w(-63.6, 0.52, 23.0), w(0.7, 1.04, 3.4), WOOD, "wood")
	_lamp(w(-73, 2.8, 18), Color(1.0, 0.78, 0.5), 1.1, 8.0)
	_lamp(w(-68, 2.8, 23), Color(1.0, 0.78, 0.5), 0.9, 6.0)
	_litter(-73, 18, 20, 14, 30)
	_fire(w(-59, 0, 20))
	_log(w(-59.2, 0, 22.6), 2.4, 0.1)
	_car(w(-80, 0, 6.6), 1.5, Color(0.22, 0.26, 0.22))
	_crates(w(-58, 0, 13.6))
	_boat(w(-80, 0, 40), 0.5, Color(0.368, 0.204, 0.17))
	_boat(w(-68, 0, 49), 1.9, Color(0.2, 0.32, 0.4))
	boxes.append_array([["drawers", w(-74.0, 0.06, 10.7), 0.0], ["drawers", w(-65.6, 0.06, 10.7), 0.0], ["fridge", w(-65.0, 0.06, 25.4), PI], ["medbox", w(-71.0, 0.86, 22.0), 0.2], ["drawers", w(-76.4, 0.06, 25.3), PI], ["crate", w(-70.6, 0.0, 41.6), 0.4]])

## A small wooden boat, hauled out and left.
func _boat(at: Vector3, turn: float, color: Color) -> void:
	var b := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 0.12)
	for s: float in [-1.0, 1.0]:
		blocks.box(at + b * w(s * 0.85, 0.75, 0.2), w(0.12, 1.0, 5.0), color, "", b * Basis(Vector3.BACK, -s * 0.3))
		blocks.box(at + b * w(s * 0.48, 0.78, -2.9), w(0.12, 1.0, 1.7), color, "", b * Basis(Vector3.UP, -s * 0.62))
		blocks.box(at + b * w(s * 1.0, 1.24, 0.2), w(0.16, 0.08, 5.1), WHITE, "", b)
	blocks.box(at + b * w(0, 0.35, 0), w(1.2, 0.14, 5.2), color * 0.7, "", b)
	blocks.box(at + b * w(0, 0.8, 2.68), w(1.7, 0.95, 0.12), color, "", b)
	for z: float in [-1.0, 1.2]:
		blocks.box(at + b * w(0, 0.95, z), w(1.7, 0.07, 0.35), WOOD * 1.1, "", b)
	blocks.solid(at + w(0, 0.65, 0), w(2.1, 1.3, 6.2), "wood", Basis(Vector3.UP, turn))

# ---- The container stacks -------------------------------------------------

func _stacks() -> void:
	_place("stacks", "Container stacks", -10, 21, 76, 40, ["deserter", "scav"], [
		[w(-25.6, 0, 14.4), w(-7.6, 0, 14.4), w(-7.6, 0, 24.4), w(-25.6, 0, 24.4)], [w(10.4, 0, 24.4), w(10.4, 0, 34.4), w(-7.6, 0, 34.4)], [w(-44, 0, 2), w(-25.6, 0, 2), w(-7.6, 0, 2), w(12, 0, 2)]])
	var n := 0
	for z: float in [8.0, 18.0, 28.0]:
		for x: float in [-38.0, -31.8, -19.4, -13.2, -1.8, 4.4, 16.4, 22.6]:
			for row in 2:
				n += 1
				var at := w(x, 0, z + row * 2.55)
				if [x, z, row] in [[-31.8, 18.0, 1], [4.4, 8.0, 1], [-19.4, 28.0, 0], [16.4, 18.0, 0], [-1.8, 28.0, 1], [22.6, 28.0, 0]]:
					continue
				if [x, z, row] in [[-13.2, 18.0, 1], [-38.0, 28.0, 0], [22.6, 8.0, 0], [-1.8, 18.0, 0]]:
					_hollow(at, PAINTS[n * 5 % 6])
					continue
				for level in [1, 2, 1, 3, 2, 1, 2][n * 3 % 7]:
					_container(at + w(_rng.randf_range(-0.1, 0.1), level * 2.6, 0), 0.0, PAINTS[(n * 5 + level * 2) % 6] * _rng.randf_range(0.85, 1.05))
	_container(w(-46, 0, 33), PI / 2, PAINTS[0])
	_container(w(30, 0, 13), 1.2, PAINTS[3])
	_crates(w(-25, 0, 9.6))
	_crates(w(-8.6, 0, 19.6))
	_crates(w(11.6, 0, 29.4))
	_barrier(w(-26, 0, 30), 0.2)
	_barrier(w(10, 0, 10), 1.5)
	_barrier(w(-8, 0, 38), 0.1)
	_lifter(w(-30, 0, 38), 0.4)
	_lifter(w(12.6, 0, 19.6), 2.7)
	_drum(w(-23.4, 0, 20.8), RUST)
	_drum(w(8.6, 0, 27.6), TEAL)
	_litter(-8, 21, 66, 36, 50)
	boxes.append_array([["crate", w(-15.4, 0.12, 20.55), PI / 2], ["gearbox", w(-35.9, 0.12, 28.0), -PI / 2], ["toolbox", w(20.5, 0.12, 8.0), PI / 2], ["crate", w(0.4, 0.12, 18.0), -PI / 2],
		["toolbox", w(-31.8, 0.04, 20.4), PI], ["crate", w(4.4, 0.04, 10.6), PI]])

## A container with its doors open at both ends, big enough to stand in.
func _hollow(at: Vector3, color: Color) -> void:
	yards.append(Rect2(at.x - 3, at.z - 1.2, 6, 2.4))
	_lids.append(yards[-1])
	for s: float in [-1.0, 1.0]:
		blocks.box(at + w(0, 1.3, s * 1.16), w(6, 2.5, 0.1), color, "metal")
		for i in 12:
			blocks.box(at + w(-2.75 + i * 0.5, 1.3, s * 1.22), w(0.2, 2.3, 0.06), color * 0.86)
		# Doors folded back along the side
		blocks.box(at + w(3.5, 1.3, s * 1.2), w(1.05, 2.4, 0.06), color * 0.9)
	blocks.box(at + w(0, 2.55, 0), w(6, 0.1, 2.42), color * 0.8, "metal")
	blocks.box(at + w(0, 0.04, 0), w(6, 0.12, 2.3), WOOD * 0.7)
	for x: float in [-3.0, 3.0]:
		blocks.box(at + w(x, 2.44, 0), w(0.12, 0.2, 2.42), color * 0.65)

## A forklift.
func _lifter(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var c := Color(0.458, 0.363, 0.186)
	blocks.box(at + b * w(0, 0.75, 0.4), w(1.2, 0.8, 1.9), c, "metal", b)
	blocks.box(at + b * w(0, 1.25, 0.95), w(1.1, 0.4, 0.7), DARK, "", b)
	blocks.box(at + b * w(0, 2.2, 0.2), w(1.2, 0.07, 1.5), c * 0.8, "", b)
	for s: float in [-1.0, 1.0]:
		blocks.box(at + b * w(s * 0.4, 1.4, -0.75), w(0.1, 2.6, 0.12), DARK, "", b)
		blocks.box(at + b * w(s * 0.3, 0.14, -1.35), w(0.14, 0.06, 1.2), STEEL, "", b)
		for z: float in [-0.45, 0.85]:
			blocks.box(at + b * w(s * 0.55, 1.65, z), w(0.06, 1.1, 0.06), DARK, "", b)
		for z: float in [-0.4, 1.0]:
			blocks.tube(at + b * w(s * 0.6, 0.3, z), 0.3, 0.22, Color(0.1, 0.1, 0.1), 9, -1.0, b * Basis(Vector3.FORWARD, PI / 2))

# ---- The cold store -------------------------------------------------------

func _cold() -> void:
	_place("cold", "Cold store", 62, 17, 46, 38, ["deserter", "guard"], [
		[w(56, 0, 10), w(56, 0, 24), w(48, 0, 24), w(48, 0, 10)], [w(62.6, 0, 22), w(62.6, 0, 8), w(56, 0, 17)], [w(42, 0, 2), w(60, 0, 0.6), w(83, 0, 4), w(83, 0, 20)]])
	_room(44, 4, 80, 30, 6.4, WHITE, { w = [[6.0, 4.0, 0.0, 3.6], [19.0, 4.0, 0.0, 3.6]], n = [[8.0, 1.6, 0.0, 2.3], [17.5, 4.0, 0.0, 3.6]], s = [[6.0, 1.6, 0.0, 2.3], [24.0, 1.6, 0.0, 2.3]], e = [[18.0, 1.6, 0.0, 2.3]] },
		"flat", Color(0.4, 0.42, 0.42), 0.4, "metal", Color(0.4, 0.42, 0.42))
	blocks.box(w(43.75, 5.2, 17), w(0.1, 1.2, 26), Color(0.209, 0.317, 0.392))
	_sign("GREAVE COLD STORAGE", w(43.68, 5.2, 17), -PI / 2, 150, Color(0.75, 0.78, 0.76))
	# Three freezer rooms along the east side, doors hanging open
	var cold := FROST * 1.02
	_wall(w(66, 0, 4.2), w(66, 0, 29.8), 4.2, cold, [[4.0, 2.0, 0.0, 2.6], [12.6, 2.0, 0.0, 2.6], [21.6, 2.0, 0.0, 2.6]], 0.4)
	for z: float in [12.6, 21.0]:
		_wall(w(66.1, 0, z), w(79.8, 0, z), 4.2, cold, [[9.0, 1.6, 0.0, 2.3]] if z < 15.0 else [], 0.4)
	blocks.box(w(73, 4.3, 17), w(13.8, 0.16, 25.6), cold * 0.8, "metal")
	for z: float in [7.0, 15.6, 24.6]:
		blocks.box(w(65.4, 1.3, z - 0.85), w(0.16, 2.5, 1.9), cold * 0.9, "", Basis(Vector3.UP, 0.12))
		blocks.box(w(65.3, 1.3, z - 0.35), w(0.1, 0.4, 0.1), STEEL)
		_lamp(w(73, 3.8, z + 1.2), Color(0.62, 0.86, 1.0), 1.4, 8.5)
	# Sides of beef on their rail, long past saving
	for i in 7:
		var at := w(69.4 + i * 1.35, 2.3, 26.2)
		blocks.box(at, w(0.5, 1.5, 0.36), Color(0.32, 0.19, 0.177).lerp(FROST, 0.25), "", Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)))
		blocks.box(at + w(0, 1.1, 0), w(0.03, 0.8, 0.03), STEEL)
	blocks.box(w(73.4, 3.8, 26.2), w(10.0, 0.08, 0.08), STEEL)
	for z: float in [9.0, 13.0, 21.6, 26.2]:
		_rack(w(51.6, 0.06, z), 0.0, 4.6)
	_rack(w(60.4, 0.06, 13.0), PI / 2, 5.0)
	_rack(w(60.4, 0.06, 24.6), PI / 2, 5.0)
	_rack(w(78.0, 0.06, 8.4), PI / 2, 5.0)
	_sacks(w(70, 0.06, 18.8), 0.3)
	_lifter(w(47.4, 0.06, 17.0), 1.2)
	_crates(w(56.6, 0.0, 28.2))
	for z: float in [10.6, 22.4]:
		_lamp(w(54.6, 5.8, z), Color(0.86, 0.94, 0.98), 1.8, 12.0)
	for i in 3:
		blocks.box(w(50 + i * 9.0, 7.2, 24), w(3.0, 1.5, 2.4), STEEL * 1.1, "metal")
	_litter(56, 17, 20, 24, 24)
	_truck(w(38.6, 0, 10), 1.5)
	_truck(w(39.6, 0, 27.6), 1.68)
	_barrier(w(52, 0, -1), 0.1)
	_crates(w(82.6, 0, 11.6))
	boxes.append_array([["fridge", w(79.2, 0.06, 14.4), -PI / 2], ["fridge", w(79.2, 0.06, 17.6), -PI / 2], ["crate", w(68.0, 0.06, 5.6), 0.0], ["crate", w(78.9, 0.06, 28.8), -PI / 2], ["medbox", w(74.0, 0.06, 28.9), PI], ["crate", w(57.6, 0.06, 5.4), 0.0], ["gearbox", w(63.4, 0.06, 29.0), PI]])
	_store("cold", "Cold store cage", w(85, 0, 28), -PI / 2)

# ---- The quay -------------------------------------------------------------

func _quay() -> void:
	_place("quay", "Crane quay", -4, 52, 112, 18, ["scav", "deserter"], [
		[w(-42, 0, 56), w(-22, 0, 56), w(0, 0, 56), w(20, 0, 56)], [w(-34.6, 0, 50), w(-37.6, 0, 48), w(-31, 0, 48)], [w(44, 0, 50), w(28, 0, 48), w(12, 0, 50)]])
	for z: float in [46.4, 58.6]:
		for i in 11:
			blocks.box(w(-50 + i * 10.0, 0.05, z), w(10, 0.12, 0.16), Color(0.3, 0.24, 0.2))
	rails.append_array([[w(-55, 0, 46.4), w(55, 0, 46.4)], [w(-55, 0, 58.6), w(55, 0, 58.6)]])
	_crane(-12.0, Color(0.459, 0.364, 0.194))
	_crane(34.0, Color(0.356, 0.22, 0.179))
	_ship()
	# The harbor office
	_room(-41, 45, -29, 53, 3.1, Color(0.35, 0.42, 0.45), { n = [[2.4, 1.6, 0.9, 2.2], [6.0, 1.6, 0.0, 2.2], [9.6, 1.6, 0.9, 2.2]], s = [[3.4, 3.4, 0.9, 2.3], [8.8, 3.0, 0.9, 2.3]], e = [[4.0, 1.5, 0.0, 2.2]], w = [[4.0, 1.8, 0.9, 2.2]] }, "flat", Color(0.25, 0.26, 0.27))
	_desk(w(-38.6, 0.06, 50.8), PI)
	_shelf(w(-40.2, 0, 47.4), 2.2, 0.0)
	_table(w(-32.2, 0.06, 51.2), 0.0)
	_lamp(w(-35, 2.7, 49), Color(1.0, 0.82, 0.56), 1.2, 8.0)
	blocks.tube(w(-29.6, 5.4, 45.6), 0.06, 4.4, STEEL, 5)
	_lamp(w(-29.6, 7.7, 45.6), Color(1.0, 0.12, 0.08), 0.7, 4.0, w(0.24, 0.24, 0.24))
	_sign("HARBOR OFFICE", w(-35, 2.75, 44.82), PI, 90, Color(0.78, 0.76, 0.66))
	_container(w(-22, 0, 48.6), 0.05, PAINTS[2])
	_container(w(6, 0, 48.4), 0.0, PAINTS[1])
	_container(w(6, 2.6, 48.4), 0.0, PAINTS[4])
	_container(w(52, 0, 49), 1.4, PAINTS[0])
	_container(w(70, 0, 47.6), 0.0, PAINTS[3])
	for at: Vector3 in [w(-17, 0, 57), w(12, 0, 56.6), w(26, 0, 52), w(46, 0, 56.4), w(-48, 0, 53), w(64, 0, 55)]:
		_crates(at)
	_barrier(w(18, 0, 49), 0.4)
	_sandbags(w(-26, 0, 55.4), PI / 2, 3.2)
	_sandbags(w(2, 0, 54), PI / 2, 3.2)
	_nets(w(-6, 0, 58.8))
	_nets(w(58, 0, 59))
	_boat(w(77, 0, 55), 0.9, Color(0.24, 0.36, 0.3))
	boxes.append_array([["safe", w(-29.9, 0.06, 47.0), -PI / 2], ["computer", w(-38.4, 0.82, 50.9), PI], ["medbox", w(-32.0, 0.86, 51.2), 0.1], ["crate", w(27.6, 0.04, 54.4), PI], ["toolbox", w(-9.6, 0.04, 47.8), 0.0], ["gearbox", w(67.0, 0.04, 51.2), 0.6]])
	_store("quay", "Harbormaster’s lock-up", w(-52, 0, 58), PI)

func _nets(at: Vector3) -> void:
	for i in 5:
		blocks.tube(at + w(_rng.randf_range(-0.9, 0.9), 0.16, _rng.randf_range(-0.6, 0.6)), 0.55, 0.32, Color(0.19, 0.27, 0.24) * _rng.randf_range(0.8, 1.2), 7, 0.3)
	for i in 6:
		blocks.tube(at + w(_rng.randf_range(-1.1, 1.1), 0.36, _rng.randf_range(-0.7, 0.7)), 0.09, 0.14, Color(0.442, 0.279, 0.17), 6)

## A gantry crane on rails, its arm out over the water.
func _crane(x: float, color: Color) -> void:
	for side: float in [-5.5, 5.5]:
		for z: float in [46.4, 58.6]:
			blocks.box(w(x + side, 0.65, z), w(2.4, 1.1, 0.8), color * 0.7, "metal")
			blocks.solid(w(x + side, 3.0, z), w(0.8, 6.0, 0.8), "metal")
			blocks.box(w(x + side, 12.0, z), w(0.7, 22.0, 0.7), color)
		blocks.box(w(x + side, 8.0, 52.5), w(0.45, 0.5, 12.2), color * 0.9)
		blocks.box(w(x + side, 15.5, 52.5), w(0.35, 0.35, 17.6), color * 0.85, "", Basis(Vector3.RIGHT, 0.8))
		blocks.box(w(x + side * 0.36, 23.0, 58), w(0.6, 1.2, 62), color)
	for z: float in [46.4, 58.6]:
		blocks.box(w(x, 22.6, z), w(11.6, 0.9, 0.7), color * 0.9)
	for i in 11:
		blocks.box(w(x, 23.4, 29 + i * 5.8), w(4.4, 0.2, 0.3), color * 0.75)
	for s: float in [-1.0, 1.0]:
		var foot := w(x, 32.0, 58.6)
		var tip := w(x, 23.8, 58.6 + s * 28.0)
		blocks.box((foot + tip) / 2, w(0.2, 0.2, foot.distance_to(tip)), color * 0.7, "", Basis.looking_at(tip - foot))
	blocks.box(w(x, 28.0, 58.6), w(0.8, 9.0, 0.8), color)
	blocks.box(w(x + 2.6, 21.6, 64), w(2.0, 2.0, 2.4), WHITE)
	blocks.box(w(x + 2.6, 21.6, 65.25), w(1.7, 1.2, 0.05), DARK)
	for dx: float in [-0.8, 0.8]:
		blocks.box(w(x + dx, 17.0, 72), w(0.05, 12.0, 0.05), DARK)
	blocks.box(w(x, 11.0, 72), w(5.8, 0.4, 2.2), color * 0.6)
	_lamp(w(x, 23.0, 52), Color(1.0, 0.8, 0.5), 2.6, 30.0, w(1.2, 0.3, 0.6))

## A freighter that never left. Nobody can board it: it is there to be looked at.
func _ship() -> void:
	var hull := Color(0.13, 0.16, 0.19)
	for i in 10:
		var x := -46.0 + i * 10.0
		var narrow: float = 1.0 if i < 8 else [0.72, 0.36][i - 8]
		blocks.box(w(x, 1.8, 75), w(10.1, 7.2, 17.0 * narrow), hull * _rng.randf_range(0.94, 1.06))
		blocks.box(w(x, -1.2, 75), w(10.1, 1.2, 17.1 * narrow), Color(0.301, 0.144, 0.124))
		blocks.box(w(x, 5.7, 75 - 8.4 * narrow), w(10.1, 0.9, 0.2), WHITE * 0.9)
		if i > 2 and i < 8:
			for j in 4:
				for level in _rng.randi_range(1, 3):
					var c: Color = PAINTS[_rng.randi() % 6]
					blocks.box(w(x, 6.8 + level * 2.6, 68.6 + j * 2.7), w(8.6, 2.5, 2.5), c * 0.9)
	blocks.box(w(-41, 9.6, 75), w(11, 8.6, 14), WHITE * 0.92)
	blocks.box(w(-41, 15.2, 75), w(8, 2.8, 16.4), WHITE)
	blocks.box(w(-41, 15.6, 75), w(8.2, 1.1, 16.6), DARK)
	for y: float in [8.0, 11.0]:
		for i in 5:
			blocks.box(w(-45 + i * 2.0, y, 67.96), w(0.8, 0.8, 0.06), DARK)
	blocks.tube(w(-45, 18.6, 75), 1.6, 5.0, Color(0.434, 0.23, 0.175), 10)
	blocks.tube(w(-38, 19.6, 75), 0.15, 6.0, WHITE, 6)
	_sign("GREAVE LINE", w(4, 2.4, 66.4), PI, 420, Color(0.62, 0.62, 0.58))
	for x: float in [-49.0, 38.0]:
		_wire(w(x, 5.0, 67.6), w(x + (4.0 if x < 0.0 else -6.0), 0.6, 60.9), 0.6)
