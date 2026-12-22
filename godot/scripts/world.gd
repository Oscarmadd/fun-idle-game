class_name World
extends Node3D
## The fuel stop: a road, a shop, a garage, a yard and the woods around them.
## East is +X and south is +Z.

const HALF := Vector2(42, 36)
const CELL := 0.5

const START := Vector3(-37, 0, 30)
const START_YAW := -0.95
const EXIT := Vector3(36.5, 0, -30.5)
const EXIT_SIZE := 3.4

const CONCRETE := Color(0.47, 0.465, 0.44)
const PLASTER := Color(0.60, 0.57, 0.49)
const BRICK := Color(0.40, 0.27, 0.22)
const RUST := Color(0.42, 0.25, 0.16)
const STEEL := Color(0.33, 0.35, 0.36)
const DARK := Color(0.13, 0.135, 0.14)
const WOOD := Color(0.36, 0.28, 0.2)
const TEAL := Color(0.19, 0.33, 0.33)
const SAND := Color(0.44, 0.40, 0.30)
const PINE := Color(0.135, 0.19, 0.125)

## Who starts where, and the points they walk between.
const POSTS := [
	{ kind = "scav", route = [Vector3(-9, 0, -8.5), Vector3(-7.8, 0, -11), Vector3(-9, 0, -8.5), Vector3(-13.5, 0, -9.5)] },
	{ kind = "scav", route = [Vector3(2, 0, 9), Vector3(-15, 0, 9), Vector3(-15, 0, -0.5), Vector3(2, 0, -0.5)] },
	{ kind = "deserter", route = [Vector3(18.8, 0, -8), Vector3(20, 0, -1), Vector3(13, 0, -2)] },
	{ kind = "deserter", route = [Vector3(29, 0, -20), Vector3(33, 0, -29), Vector3(20, 0, -29)] },
]

## Things worth opening: what it is, where, and which way it faces.
const BOXES := [
	["medbox", Vector3(-2.6, 0.42, -14.6), 0.2], ["drawers", Vector3(-8.6, 0.06, -15.6), 0.0], ["safe", Vector3(-13.2, 0.06, -15.5), 0.0],
	["fridge", Vector3(-12.6, 0.06, -11.98), 0.0], ["computer", Vector3(-3.2, 1.1, -10.3), -PI / 2],
	["toolbox", Vector3(19.4, 0.95, -14.1), 0.1], ["toolbox", Vector3(23.4, 0.06, -7.6), -PI / 2], ["gearbox", Vector3(15.0, 0.06, -14.55), 0.0],
	["crate", Vector3(-9.8, 0.04, -27.7), 0.05], ["guncase", Vector3(12.2, 0.0, -29.3), 0.0], ["crate", Vector3(28.4, 0, -27.8), 0.5],
	["guncase", Vector3(25.0, 0, 18.3), -1.4], ["medbox", Vector3(26.8, 0, 24.2), -1.2],
	["crate", Vector3(5.35, 0, 31.1), -PI / 2], ["drawers", Vector3(1.0, 0, 31.85), PI],
]

var blocks: Blocks
var nav := AStarGrid2D.new()
var cover: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()

func build() -> void:
	_rng.seed = 7481
	blocks = Blocks.new(self)
	_ground()
	_road()
	_canopy()
	_shop()
	_garage()
	_yard()
	_checkpoint()
	_field()
	_edges()
	for place_of: Array in BOXES:
		var size: Vector3 = Box.SHAPES[place_of[0]].size
		blocks.solid(place_of[1] + w(0, size.y / 2, 0), size, "wood" if place_of[0] in ["drawers", "crate"] else "metal", Basis(Vector3.UP, place_of[2]))
	blocks.finish(Looks.grunge())
	_plants()
	_navigation()

func w(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

# ---- Ground ---------------------------------------------------------------

func height_at(x: float, z: float) -> float:
	var out := maxf(absf(x) - HALF.x - 1.0, absf(z) - HALF.y - 1.0)
	if out <= 0.0:
		return 0.0
	# The road leaves through a gap in the hills.
	var gap := smoothstep(7.0, 26.0, absf(z - 18.0)) if absf(x) > HALF.x else 1.0
	var bumps := 0.7 + 0.35 * sin(x * 0.13 + 1.0) + 0.35 * sin(z * 0.17 + x * 0.05)
	return (1.0 - exp(-out * 0.045)) * 15.0 * bumps * gap

func _ground() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.set_meta("kind", "dirt")
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(plane)
	add_child(floor_body)
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.045
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 3.0
	var reach := 114.0
	var n := int(reach * 2 / step)
	var point := func(i: int, j: int) -> Vector3:
		var x := -reach + i * step
		var z := -reach + j * step
		return Vector3(x, height_at(x, z), z)
	for i in n:
		for j in n:
			var a: Vector3 = point.call(i, j)
			var b: Vector3 = point.call(i + 1, j)
			var c: Vector3 = point.call(i + 1, j + 1)
			var d: Vector3 = point.call(i, j + 1)
			for tri: Array in [[a, b, c], [a, c, d]]:
				var mid: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
				var t := clampf(noise.get_noise_2d(mid.x, mid.z) * 1.6 + 0.5, 0.0, 1.0)
				var color := Color(0.30, 0.255, 0.18).lerp(Color(0.255, 0.27, 0.145), t)
				var normal: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
				for p: Vector3 in tri:
					st.set_color(color)
					st.set_normal(normal)
					st.add_vertex(p)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = Looks.grunge()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _slab(x: float, z: float, sx: float, sz: float, color: Color, top := 0.04) -> void:
	blocks.box(w(x, top - 0.1, z), w(sx, 0.2, sz), color)

func _road() -> void:
	for i in 26:
		_slab(-100 + i * 8.0, 18, 8.0, 8, Color(0.215, 0.215, 0.22), 0.05)
		_slab(-100 + i * 8.0, 18, 2.6, 0.16, Color(0.52, 0.5, 0.42), 0.062)
	for side: float in [-1.0, 1.0]:
		for i in 13:
			_slab(-100 + i * 16.0, 18 + side * 4.35, 16, 0.7, Color(0.34, 0.32, 0.27), 0.045)
	# Forecourt and yard
	for i in 8:
		for j in 7:
			var c := CONCRETE * _rng.randf_range(0.72, 0.86)
			c.a = 1.0
			_slab(-22.5 + i * 6.0, -24.0 + j * 6.0, 5.94, 5.94, c, 0.04)
	# Patches and oil
	for i in 14:
		var c := Color(0.14, 0.14, 0.145)
		_slab(_rng.randf_range(-24, 20), _rng.randf_range(-4, 13), _rng.randf_range(0.6, 2.2), _rng.randf_range(0.5, 1.6), c, 0.046)
	# Power line
	for x: float in [-34.0, -12.0, 10.0, 32.0]:
		blocks.tube(w(x, 4.2, 24.2), 0.13, 8.4, WOOD * 0.8, 6, 0.09, Basis.IDENTITY, "wood")
		blocks.box(w(x, 7.7, 24.2), w(0.12, 0.14, 2.2), WOOD * 0.7)
	for side: float in [-0.9, 0.9]:
		for i in 3:
			_wire(w(-34 + i * 22, 7.8, 24.2 + side), w(-12 + i * 22, 7.8, 24.2 + side), 0.9)

func _wire(from: Vector3, to: Vector3, sag: float) -> void:
	var last := from
	for i in range(1, 9):
		var t := i / 8.0
		var p := from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var d := p - last
		blocks.box((p + last) * 0.5, w(0.025, 0.025, d.length()), DARK, "", Basis.looking_at(d))
		last = p

# ---- Buildings ------------------------------------------------------------

## A wall from `a` to `b`, with holes given as [distance along, width, bottom, top].
func _wall(a: Vector3, b: Vector3, high: float, color: Color, holes: Array = [], thick := 0.26, kind := "concrete") -> void:
	var length := a.distance_to(b)
	var turn := Basis(Vector3.UP, atan2(-(b.z - a.z), b.x - a.x))
	var put := func(from: float, to: float, low: float, top: float) -> void:
		if to - from < 0.02 or top - low < 0.02:
			return
		var mid := a + (b - a).normalized() * (from + to) * 0.5
		mid.y = (low + top) * 0.5
		blocks.box(mid, w(to - from, top - low, thick), color, kind, turn)
	var at := -thick * 0.5
	for hole: Array in holes:
		var from: float = hole[0] - hole[1] * 0.5
		var to: float = hole[0] + hole[1] * 0.5
		put.call(at, from, 0.0, high)
		put.call(from, to, 0.0, hole[2])
		put.call(from, to, hole[3], high)
		# Frame
		for edge: float in [from + 0.04, to - 0.04]:
			var p := a + (b - a).normalized() * edge
			p.y = (hole[2] + hole[3]) * 0.5
			blocks.box(p, w(0.09, hole[3] - hole[2], thick + 0.06), color * 0.45, "", turn)
		var sill := a + (b - a).normalized() * float(hole[0])
		sill.y = hole[3] - 0.04
		blocks.box(sill, w(hole[1], 0.09, thick + 0.06), color * 0.45, "", turn)
		if hole[2] > 0.1:
			sill.y = hole[2] + 0.02
			blocks.box(sill, w(hole[1] + 0.1, 0.07, thick + 0.16), color * 0.6, "", turn)
		at = to
	put.call(at, length + thick * 0.5, 0.0, high)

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

func _pump(at: Vector3) -> void:
	blocks.box(at + w(0, 0.8, 0), w(0.55, 1.6, 0.85), Color(0.44, 0.15, 0.11), "metal")
	blocks.box(at + w(0, 1.25, 0), w(0.58, 0.5, 0.62), Color(0.62, 0.6, 0.52))
	blocks.box(at + w(0, 1.3, 0), w(0.6, 0.2, 0.42), DARK)
	blocks.box(at + w(0, 1.7, 0), w(0.6, 0.2, 0.9), TEAL)
	for s: float in [-1.0, 1.0]:
		blocks.box(at + w(s * 0.32, 0.9, 0.3), w(0.08, 0.3, 0.1), DARK)
		blocks.box(at + w(s * 0.33, 0.55, 0.3), w(0.04, 0.6, 0.04), DARK)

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

func _shelf(at: Vector3, length: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + w(0, 0.85, 0), w(0.08, 1.7, length), STEEL * 0.9, "metal", b)
	for i in 4:
		var y := 0.18 + i * 0.44
		blocks.box(at + w(0, y, 0), w(0.7, 0.05, length), STEEL * 1.1, "", b)
		for k in int(length * 2.4):
			if _rng.randf() < 0.55:
				var tint := Color.from_hsv(_rng.randf(), 0.35, _rng.randf_range(0.25, 0.5))
				var side := 0.2 if _rng.randf() < 0.5 else -0.2
				var tall := _rng.randf_range(0.12, 0.28)
				blocks.box(at + b * w(side, y + 0.03 + tall / 2, -length / 2 + 0.25 + k * 0.4), w(0.2, tall, 0.22), tint, "", b)
	blocks.solid(at + w(0, 0.85, 0), w(0.7, 1.7, length), "metal", b)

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

func _bench(at: Vector3, length: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + w(0, 0.9, 0), w(length, 0.1, 0.8), WOOD, "wood", b)
	blocks.box(at + w(0, 0.42, 0), w(length - 0.2, 0.84, 0.6), STEEL * 0.7, "metal", b)
	for i in 5:
		blocks.box(at + b * w(-length / 2 + 0.4 + i * length / 5.5, 1.02, _rng.randf_range(-0.2, 0.2)), w(0.24, 0.14, 0.16), RUST * _rng.randf_range(0.6, 1.3), "", b)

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
	# The way out: a gap in the fence, marked with green smoke
	blocks.box(w(EXIT.x - 2.2, 1.6, -34.6), w(0.3, 3.2, 0.3), STEEL, "metal")
	blocks.box(w(EXIT.x + 2.2, 1.6, -34.6), w(0.3, 3.2, 0.3), STEEL, "metal")
	_sign("EXIT", w(EXIT.x, 2.8, -34.5), 0.0, 90, Color(0.5, 0.62, 0.42))
	blocks.box(w(EXIT.x, 2.8, -34.6), w(4.4, 0.7, 0.08), DARK)

func _checkpoint() -> void:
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

func _edges() -> void:
	# Nobody walks past here. The fence and the slope explain why.
	var long := HALF.x * 2 + 4
	var deep := HALF.y * 2 + 4
	blocks.solid(w(0, 5, -HALF.y - 0.5), w(long, 10, 1), "dirt")
	blocks.solid(w(0, 5, HALF.y + 0.5), w(long, 10, 1), "dirt")
	blocks.solid(w(-HALF.x - 0.5, 5, 0), w(1, 10, deep), "dirt")
	blocks.solid(w(HALF.x + 0.5, 5, 0), w(1, 10, deep), "dirt")
	for i in 29:
		var x := -42.0 + i * 3.0
		if absf(x - EXIT.x) > 3.0:
			_fence(w(x, 0, -35.6), 0.0)
	for i in 23:
		var z := -33.0 + i * 3.0
		if z < 11.5 or z > 24.5:
			_fence(w(41.6, 0, z), PI / 2)
			_fence(w(-41.6, 0, z), PI / 2)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			blocks.box(w(s * 41.0, 0.55, 15.4 + i * 2.6), w(0.7, 1.1, 2.3), CONCRETE * 0.95, "concrete")

func _fence(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var lean := b * Basis(Vector3.RIGHT, _rng.randf_range(-0.07, 0.07))
	blocks.box(at + b * w(-1.5, 1.15, 0), w(0.09, 2.3, 0.09), STEEL * 0.8, "", lean)
	for y: float in [0.35, 1.15, 1.95]:
		blocks.box(at + w(0, y, 0), w(3.0, 0.035, 0.03), STEEL * 0.7, "", lean)
	for i in 5:
		if _rng.randf() < 0.85:
			blocks.box(at + b * w(-1.2 + i * 0.6, 1.15, 0), w(0.03, 2.1, 0.025), STEEL * 0.7, "", lean)

# ---- Props ----------------------------------------------------------------

func _sign(text: String, at: Vector3, turn: float, size: int, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.pixel_size = 0.0055
	label.outline_size = 0
	label.modulate = color
	label.shaded = true
	label.position = at
	label.rotation.y = turn
	add_child(label)

func _lamp(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.position = at
	add_child(light)
	var bulb := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = w(0.9, 0.06, 0.16)
	bulb.mesh = shape
	bulb.material_override = Looks.glow(color)
	bulb.position = at + w(0, 0.3, 0)
	add_child(bulb)

func _wheel(at: Vector3, b: Basis) -> void:
	blocks.tube(at, 0.34, 0.24, Color(0.1, 0.1, 0.1), 9, -1.0, b * Basis(Vector3.FORWARD, PI / 2))
	blocks.tube(at, 0.17, 0.26, Color(0.3, 0.29, 0.28), 6, -1.0, b * Basis(Vector3.FORWARD, PI / 2))

func _car(at: Vector3, turn: float, color: Color, collide := true) -> void:
	var b := Basis(Vector3.UP, turn)
	var glass := Color(0.09, 0.11, 0.12)
	blocks.box(at + b * w(0, 0.62, 0), w(1.76, 0.56, 4.2), color, "", b)
	blocks.box(at + b * w(0, 0.36, 0), w(1.66, 0.2, 4.0), DARK, "", b)
	blocks.box(at + b * w(0, 1.16, 0.25), w(1.5, 0.54, 1.9), glass, "", b)
	blocks.box(at + b * w(0, 1.45, 0.25), w(1.46, 0.07, 1.7), color * 0.95, "", b)
	for s: float in [-1.0, 1.0]:
		blocks.box(at + b * w(s * 0.74, 1.17, 0.25), w(0.06, 0.55, 0.1), color, "", b)
		for z: float in [-0.68, 1.18]:
			blocks.box(at + b * w(s * 0.72, 1.17, z), w(0.09, 0.56, 0.09), color, "", b)
		blocks.box(at + b * w(s * 0.6, 0.7, -2.1), w(0.36, 0.17, 0.06), Color(0.6, 0.58, 0.5), "", b)
		blocks.box(at + b * w(s * 0.65, 0.72, 2.1), w(0.28, 0.17, 0.06), Color(0.35, 0.08, 0.06), "", b)
		for z: float in [-1.3, 1.3]:
			_wheel(at + b * w(s * 0.8, 0.34, z), b)
	blocks.box(at + b * w(0, 0.48, -2.14), w(1.7, 0.18, 0.12), DARK, "", b)
	blocks.box(at + b * w(0, 0.48, 2.14), w(1.7, 0.18, 0.12), DARK, "", b)
	if collide:
		blocks.solid(at + b * w(0, 0.5, 0), w(1.8, 0.86, 4.3), "metal", b)
		blocks.solid(at + b * w(0, 1.2, 0.25), w(1.5, 0.6, 1.9), "metal", b)

func _van(at: Vector3, turn: float, color: Color) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + b * w(0, 1.2, 0.4), w(1.95, 1.7, 3.9), color, "metal", b)
	blocks.box(at + b * w(0, 0.75, -1.95), w(1.9, 0.8, 0.9), color, "metal", b)
	blocks.box(at + b * w(0, 1.5, -1.62), w(1.7, 0.75, 0.3), Color(0.09, 0.11, 0.12), "metal", b)
	blocks.box(at + b * w(0, 0.32, 0), w(1.8, 0.2, 4.6), DARK, "", b)
	blocks.box(at + b * w(0, 1.2, 0.6), w(1.98, 0.14, 3.2), TEAL, "", b)
	for s: float in [-1.0, 1.0]:
		blocks.box(at + b * w(s * 0.97, 1.55, -1.05), w(0.04, 0.55, 0.8), Color(0.09, 0.11, 0.12), "", b)
		for z: float in [-1.5, 1.5]:
			_wheel(at + b * w(s * 0.86, 0.34, z), b)

func _bus(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn) * Basis(Vector3.UP, PI / 2)
	var c := Color(0.45, 0.36, 0.16)
	blocks.box(at + b * w(0, 0.95, 0), w(2.4, 1.1, 9), c, "metal", b)
	blocks.box(at + b * w(0, 1.95, 0), w(2.3, 0.9, 8.8), Color(0.09, 0.1, 0.11), "metal", b)
	blocks.box(at + b * w(0, 2.5, 0), w(2.4, 0.22, 9), c * 0.9, "metal", b)
	for i in 8:
		for s: float in [-1.0, 1.0]:
			blocks.box(at + b * w(s * 1.15, 1.95, -4.3 + i * 1.23), w(0.1, 0.95, 0.12), c * 0.85, "", b)
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.9, 2.9]:
			_wheel(at + b * w(s * 1.08, 0.36, z), b)

func _truck(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var c := Color(0.25, 0.29, 0.2)
	blocks.box(at + b * w(0, 1.3, -2.5), w(2.2, 1.7, 1.7), c, "metal", b)
	blocks.box(at + b * w(0, 1.75, -3.36), w(1.9, 0.6, 0.04), Color(0.09, 0.11, 0.12), "", b)
	blocks.box(at + b * w(0, 0.95, 0.9), w(2.3, 0.25, 4.8), WOOD, "metal", b)
	blocks.box(at + b * w(0, 0.45, 0.9), w(1.2, 0.8, 4.6), DARK, "metal", b)
	blocks.box(at + b * w(0, 2.0, 1.2), w(2.25, 1.7, 4.0), Color(0.33, 0.33, 0.24), "wood", b)
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.4, 1.2, 2.3]:
			_wheel(at + b * w(s * 1.0, 0.36, z), b)

func _container(at: Vector3, turn: float, color: Color) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + w(0, 1.3, 0), w(6, 2.55, 2.4), color, "metal", b)
	for i in 12:
		for s: float in [-1.0, 1.0]:
			blocks.box(at + b * w(-2.75 + i * 0.5, 1.3, s * 1.21), w(0.2, 2.3, 0.07), color * 0.86, "", b)
	for y: float in [0.08, 2.52]:
		blocks.box(at + w(0, y, 0), w(6.06, 0.15, 2.5), color * 0.7, "", b)
	for z: float in [-0.35, 0.35]:
		blocks.box(at + b * w(3.04, 1.3, z), w(0.05, 2.2, 0.05), STEEL, "", b)

func _crates(at: Vector3) -> void:
	var b := Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3))
	_crate(at + w(0, 0.45, 0), 0.9, b)
	_crate(at + b * w(1.0, 0.45, 0.1), 0.9, b.rotated(Vector3.UP, 0.12))
	_crate(at + b * w(0.3, 1.2, 0.0), 0.6, b.rotated(Vector3.UP, 0.5))

func _crate(at: Vector3, size: float, b: Basis) -> void:
	var c := WOOD * _rng.randf_range(0.9, 1.25)
	blocks.box(at, Vector3.ONE * size * 0.95, c * 0.8, "", b)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			blocks.box(at + b * w(s, 0, t) * size * 0.46, w(0.1, size, 0.1), c * 1.1, "", b)
			blocks.box(at + b * w(0, s, t) * size * 0.46, w(size, 0.1, 0.1), c * 1.1, "", b)
			blocks.box(at + b * w(s, t, 0) * size * 0.46, w(0.1, 0.1, size), c * 1.1, "", b)
	blocks.solid(at, Vector3.ONE * size, "wood", b)

func _barrier(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + w(0, 0.18, 0), w(2.4, 0.36, 0.62), CONCRETE, "", b)
	blocks.box(at + w(0, 0.66, 0), w(2.4, 0.64, 0.3), CONCRETE * 1.05, "", b)
	blocks.solid(at + w(0, 0.49, 0), w(2.4, 0.98, 0.5), "concrete", b)

func _sandbags(at: Vector3, turn: float, length: float) -> void:
	var b := Basis(Vector3.UP, turn)
	for row in 4:
		var n := int(length / 0.55)
		for i in n:
			var x := -length / 2 + (i + 0.5 + (row % 2) * 0.35) * length / n
			blocks.box(at + b * w(x, 0.14 + row * 0.25, _rng.randf_range(-0.04, 0.04)), w(0.56, 0.25, 0.42 - row * 0.02), SAND * _rng.randf_range(0.8, 1.05), "", b.rotated(Vector3.UP, _rng.randf_range(-0.08, 0.08)))
	blocks.solid(at + w(0, 0.52, 0), w(length + 0.3, 1.04, 0.44), "dirt", b)

func _tyres(at: Vector3, count: int) -> void:
	for i in count:
		blocks.tube(at + w(_rng.randf_range(-0.04, 0.04), 0.12 + i * 0.23, 0), 0.38, 0.22, Color(0.105, 0.105, 0.105), 9)
	blocks.solid(at + w(0, count * 0.115, 0), w(0.7, count * 0.23, 0.7), "dirt")

func _drum(at: Vector3, color: Color) -> void:
	blocks.tube(at + w(0, 0.45, 0), 0.3, 0.9, color, 10, -1.0, Basis.IDENTITY, "metal")
	for y: float in [0.3, 0.6, 0.88]:
		blocks.tube(at + w(0, y, 0), 0.32, 0.04, color * 0.8, 10)

func _log(at: Vector3, length: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.tube(at + w(0, 0.3, 0), 0.36, length, Color(0.27, 0.22, 0.17), 7, 0.3, b * Basis(Vector3.FORWARD, PI / 2))
	blocks.solid(at + w(0, 0.32, 0), w(length, 0.66, 0.6), "wood", b)

func _litter(x: float, z: float, sx: float, sz: float, count: int) -> void:
	for i in count:
		var c := Color(0.45, 0.42, 0.35) * _rng.randf_range(0.4, 1.0)
		blocks.box(w(x + _rng.randf_range(-sx, sx) / 2, 0.075, z + _rng.randf_range(-sz, sz) / 2), w(_rng.randf_range(0.1, 0.3), 0.015, _rng.randf_range(0.08, 0.22)), c, "", Basis(Vector3.UP, _rng.randf() * TAU))

# ---- Plants ---------------------------------------------------------------

func _spread(mesh: Mesh, at: Array[Transform3D], material: Material, shadows: bool, reach := 0.0) -> void:
	# Split into patches so the ones behind you are not drawn.
	var patches := {}
	for t in at:
		var key := Vector2i(floori(t.origin.x / 28.0), floori(t.origin.z / 28.0))
		if not patches.has(key):
			patches[key] = []
		patches[key].append(t)
	for key: Vector2i in patches:
		var list: Array = patches[key]
		var center := Vector3(key.x * 28.0 + 14.0, 0, key.y * 28.0 + 14.0)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = list.size()
		for i in list.size():
			var t: Transform3D = list[i]
			t.origin -= center
			multi.set_instance_transform(i, t)
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.position = center
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if reach > 0.0:
			node.visibility_range_end = reach
		add_child(node)

func _free(x: float, z: float, gap: float) -> bool:
	if absf(z - 18.0) < 5.2 + gap:
		return false
	if x > -26 - gap and x < 23 + gap and z > -28 - gap and z < 13 + gap:
		return false
	if Vector2(x - START.x, z - START.z).length() < 3.0 + gap or Vector2(x - EXIT.x, z - EXIT.z).length() < 4.0 + gap:
		return false
	for s in blocks.solids:
		if s.size.y > 9.0:
			continue
		var p: Vector3 = (s.at - w(x, s.at.y, z)) * s.turn
		if absf(p.x) < s.size.x / 2 + gap and absf(p.z) < s.size.z / 2 + gap:
			return false
	return true

func _plants() -> void:
	var trunks := Blocks.new(self)
	for kind in 3:
		var shape := Blocks.new()
		shape.single = true
		shape.pine(Vector3.ZERO, 1.0, PINE * (0.85 + kind * 0.16))
		var mesh := shape.mesh()
		var inside: Array[Transform3D] = []
		var outside: Array[Transform3D] = []
		for i in 170:
			var x := _rng.randf_range(-88, 88)
			var z := _rng.randf_range(-82, 82)
			var within := absf(x) < HALF.x + 1 and absf(z) < HALF.y + 1
			if within and (i > 80 or not _free(x, z, 1.1)):
				continue
			if absf(z - 18.0) < 9.0:
				continue
			var tall := _rng.randf_range(7.0, 13.0)
			var t := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(tall, tall * _rng.randf_range(0.9, 1.15), tall)), w(x, height_at(x, z) - 0.1, z))
			if within:
				inside.append(t)
				blocks.solid(w(x, 2.5, z), w(tall * 0.05, 5, tall * 0.05), "wood")
			else:
				outside.append(t)
		_spread(mesh, inside, Looks.grunge(0.6), true)
		_spread(mesh, outside, Looks.grunge(0.6), false)
	trunks.finish(Looks.grunge())
	# Grass
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := i * 1.256 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.035
		for p: Vector3 in [out * 0.08 - side, out * 0.08 + side, out * 0.26 + Vector3.UP * (0.42 + 0.12 * (i % 3))]:
			blade.set_color(Color(0.37, 0.36, 0.19) * (0.9 + 0.08 * i))
			blade.set_normal(Vector3.UP)
			blade.add_vertex(p)
	var tufts: Array[Transform3D] = []
	for i in 9000:
		var x := _rng.randf_range(-HALF.x - 3, HALF.x + 3)
		var z := _rng.randf_range(-HALF.y - 3, HALF.y + 3)
		if _free(x, z, 0.1):
			var s := _rng.randf_range(0.6, 1.5)
			tufts.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.7, 1.2), s)), w(x, height_at(x, z), z)))
	_spread(blade.commit(), tufts, Looks.leaves(), false, 48.0)
	# Bushes
	var bush := Blocks.new()
	bush.single = true
	for i in 5:
		var a := i * 1.3
		bush.tube(w(cos(a) * 0.35, 0.35 + 0.08 * (i % 2), sin(a) * 0.35), 0.42, 0.75, Color(0.2, 0.225, 0.125) * (0.85 + i * 0.08), 6, 0.14, Basis.from_euler(Vector3(cos(a) * 0.4, a, sin(a) * 0.4)))
	var spots: Array[Transform3D] = []
	for i in 260:
		var x := _rng.randf_range(-HALF.x - 6, HALF.x + 6)
		var z := _rng.randf_range(-HALF.y - 6, HALF.y + 6)
		if _free(x, z, 0.6):
			spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.7)), w(x, height_at(x, z) - 0.1, z)))
	_spread(bush.mesh(), spots, Looks.grunge(0.7), true)

# ---- Finding a way --------------------------------------------------------

func _navigation() -> void:
	var size := Vector2i(int(HALF.x * 2 / CELL), int(HALF.y * 2 / CELL))
	nav.region = Rect2i(Vector2i.ZERO, size)
	nav.cell_size = Vector2(CELL, CELL)
	nav.offset = Vector2(-HALF.x + CELL / 2, -HALF.y + CELL / 2)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	var room := 0.38
	for s in blocks.solids:
		if s.at.y - s.size.y / 2 > 1.7 or s.at.y + s.size.y / 2 < 0.35 or s.size.y > 9.0:
			continue
		var reach: float = Vector2(s.size.x, s.size.z).length() / 2 + room
		var low := cell(s.at - w(reach, 0, reach))
		var high := cell(s.at + w(reach, 0, reach))
		for i in range(low.x, high.x + 1):
			for j in range(low.y, high.y + 1):
				var p := nav.get_point_position(Vector2i(i, j))
				var d: Vector3 = (w(p.x, s.at.y, p.y) - s.at) * s.turn
				if absf(d.x) < s.size.x / 2 + room and absf(d.z) < s.size.z / 2 + room:
					nav.set_point_solid(Vector2i(i, j))
	# Anywhere you can stand right beside something is worth hiding behind.
	for i in range(1, size.x - 1, 2):
		for j in range(1, size.y - 1, 2):
			var c := Vector2i(i, j)
			if nav.is_point_solid(c):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if nav.is_point_solid(c + d):
					cover.append(place(c))
					break

func cell(at: Vector3) -> Vector2i:
	var c := Vector2i(floori((at.x + HALF.x) / CELL), floori((at.z + HALF.y) / CELL))
	return c.clamp(Vector2i.ZERO, nav.region.size - Vector2i.ONE)

func place(c: Vector2i) -> Vector3:
	var p := nav.get_point_position(c)
	return Vector3(p.x, 0, p.y)

func open_cell(at: Vector3) -> Vector2i:
	var c := cell(at)
	if not nav.is_point_solid(c):
		return c
	for ring in range(1, 8):
		for i in range(-ring, ring + 1):
			for j in range(-ring, ring + 1):
				var o := c + Vector2i(i, j)
				if maxi(absi(i), absi(j)) == ring and nav.is_in_boundsv(o) and not nav.is_point_solid(o):
					return o
	return c

func is_open(at: Vector3) -> bool:
	return not nav.is_point_solid(cell(at))

func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in nav.get_point_path(open_cell(from), open_cell(to), true):
		out.append(Vector3(p.x, 0, p.y))
	return out

## Whether a footstep here lands on something hard.
func is_hard(at: Vector3) -> bool:
	return absf(at.z - 18.0) < 4.2 or (at.x > -25.5 and at.x < 22.5 and at.z > -27.0 and at.z < 15.0)
