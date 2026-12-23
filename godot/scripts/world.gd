class_name World
extends Node3D
## What every map is made from: ground, walls, wrecks, plants, and how people find their way.
## One script for each map says what goes where. East is +X and south is +Z.

const CELL := 0.5
const EXIT_SIZE := 3.4
const BUCKET := 8.0

const CONCRETE := Color(0.47, 0.465, 0.44)
const PLASTER := Color(0.60, 0.57, 0.49)
const BRICK := Color(0.40, 0.27, 0.22)
const RUST := Color(0.38, 0.265, 0.204)
const STEEL := Color(0.33, 0.35, 0.36)
const DARK := Color(0.13, 0.135, 0.14)
const WOOD := Color(0.36, 0.28, 0.2)
const TEAL := Color(0.19, 0.33, 0.33)
const SAND := Color(0.44, 0.40, 0.30)
const PINE_LIGHT := Color(1.0, 0.94, 0.86)

## The playable area reaches this far from the middle.
var half := Vector2(42, 36)
var title := ""
var about := ""
## Quiet places to begin: { at, side }.
var starts: Array[Dictionary] = []
## Ways out: { name, at, side }.
var exits: Array[Dictionary] = []
## Named places: { id, name, at, size, crew, routes }. `crew` lists who is usually there.
var places: Array[Dictionary] = []
## Where people without a post walk, in short hops.
var trails: Array = []
## Things worth opening: what it is, where, and which way it faces.
var boxes: Array = []
## Locked rooms: { id, name, at, turn }.
var vaults: Array[Dictionary] = []
## Streams of dirt between places: [points, width].
var tracks: Array = []
## Drawn on the map: paved roads and roofs.
var roads: Array[Rect2] = []
var roofs: Array[Rect2] = []
## Also on the map: containers and wagons, and railway lines as [from, to].
var yards: Array[Rect2] = []
var rails: Array = []
## Where a river runs, as a function of z, and how wide it is. 0 means there is none.
var river_wide := 0.0
## The road leaves through the hills at this z.
var road_z := 18.0
## Open water starts here and runs south. INF means there is none.
var shore := INF
## How thickly the ground is wooded. 1 is the valley.
var wooded := 1.0
## Nobody has a post closer than this to where you start.
var quiet := Tune.QUIET_START
## Where the camera stands behind the menus, and what it looks at.
var view := [Vector3(-20.5, 1.9, 13.2), Vector3(-4, 2.3, -1)]

var blocks: Blocks
var nav := AStarGrid2D.new()
var _cover := {}
var _rng := RandomNumberGenerator.new()
## Ground that stays clear of plants, and the part of it that is paved.
var _clear: Array[Rect2] = []
var _paved: Array[Rect2] = []
var _near := {}
## Roofs too small for the map.
var _lids: Array[Rect2] = []
## Every opening in a wall: { at (the middle of its sill), size (across, up), turn, thick }.
var openings: Array[Dictionary] = []
var _plan: ImageTexture
var _indexed := 0
## Solid for finding a way, though they can be moved: locked doors.
var _shut: Array[Dictionary] = []

func build() -> void:
	_rng.seed = 7481
	blocks = Blocks.new(self)
	_lay_out()
	for place_of: Array in boxes:
		var size: Vector3 = Box.SHAPES[place_of[0]].size
		blocks.solid(place_of[1] + w(0, size.y / 2, 0), size, "wood" if place_of[0] in ["drawers", "crate"] else "metal", Basis(Vector3.UP, place_of[2]))
	_rim()
	_ground()
	blocks.finish(Looks.grunge())
	_plants()
	_navigation()

## Each map fills this in.
func _lay_out() -> void:
	pass

func river_x(_z: float) -> float:
	return 0.0

func w(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

func _place(id: String, name_of: String, x: float, z: float, wide: float, deep: float, crew: Array, routes: Array) -> void:
	places.append({ id = id, name = name_of, at = w(x, 0, z), size = Vector2(wide, deep), crew = crew, routes = routes })

## Two posts and a rag, so a way out can be told from a gap in the trees.
func _gate(at: Vector3) -> void:
	_clear.append(Rect2(at.x - 3.6, at.z - 3.6, 7.2, 7.2))
	var along := w(0, 0, 1) if absf(at.x) > absf(at.z) + 20.0 else w(1, 0, 0)
	for side: float in [-1.0, 1.0]:
		blocks.tube(at + along * side * 3.2 + w(0, 1.4, 0), 0.09, 2.8, STEEL, 6, -1.0, Basis.IDENTITY, "metal")
		blocks.box(at + along * side * 3.2 + w(0, 2.45, 0), w(0.5, 0.55, 0.06) if along.x > 0.0 else w(0.06, 0.55, 0.5), Color(0.267, 0.389, 0.24))

# ---- Ground ---------------------------------------------------------------

func height_at(x: float, z: float) -> float:
	if z > shore:
		return -4.0
	var out := maxf(absf(x) - half.x - 1.0, absf(z) - half.y - 1.0 if z < 0.0 or shore == INF else -99.0)
	if river_wide > 0.0:
		# The bed is cut below the ground, and leaves through the hills.
		var bank := river_wide * 0.5 - absf(x - river_x(z))
		if bank > -14.0 and out > 0.0:
			return (1.0 - exp(-out * 0.045)) * 15.0 * smoothstep(0.0, 14.0, -bank)
		if bank > 0.0:
			return -1.5 * smoothstep(0.0, 1.6, bank)
	if out <= 0.0:
		return 0.0
	# The road leaves through a gap in the hills.
	var gap := smoothstep(7.0, 26.0, absf(z - road_z)) if absf(x) > half.x else 1.0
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
	var step := 2.0
	var reach := half + Vector2(72, 72)
	var n := Vector2i((reach * 2.0 / step).ceil())
	var spots := PackedVector3Array()
	for i in n.x + 1:
		for j in n.y + 1:
			var x := -reach.x + i * step
			var z := -reach.y + j * step
			spots.append(Vector3(x, height_at(x, z), z))
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	var deep := n.y + 1
	for i in n.x + 1:
		for j in deep:
			var at := spots[i * deep + j]
			var across := spots[mini(i + 1, n.x) * deep + j] - spots[maxi(i - 1, 0) * deep + j]
			var along := spots[i * deep + mini(j + 1, n.y)] - spots[i * deep + maxi(j - 1, 0)]
			normals.append(along.cross(across).normalized())
			var t := clampf(noise.get_noise_2d(at.x, at.z) * 1.6 + 0.5, 0.0, 1.0)
			var track := 1.0 - smoothstep(-0.6, 2.2, _off_track(at.x, at.z))
			var color := Color(0.31, 0.27, 0.205).lerp(Color(0.27, 0.265, 0.165), t).lerp(Color(0.32, 0.28, 0.225), track)
			# How much of it is grass. The shader mixes the two.
			color.a = clampf(0.3 + t * 0.75 - track * 1.2, 0.0, 1.0)
			colors.append(color)
			if i < n.x and j < n.y:
				var a := i * deep + j
				corners.append_array([a, a + deep, a + deep + 1, a, a + deep + 1, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Looks.ground()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

## How far a spot is from the edge of the nearest dirt track.
func _off_track(x: float, z: float) -> float:
	var best := 99.0
	var at := Vector2(x, z)
	for track: Array in tracks:
		var line: PackedVector2Array = track[0]
		for i in line.size() - 1:
			var near := Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])
			best = minf(best, at.distance_to(near) - float(track[1]) * 0.5)
	return best

## Water, its banks, and something to stop you wading in. `crossings` are the z of each bridge and how wide it is.
func _river(crossings: Array) -> void:
	var length := 5.0
	var z := -half.y - 70.0
	while z < half.y + 70.0:
		var a := Vector3(river_x(z), 0, z)
		var b := Vector3(river_x(z + length), 0, z + length)
		var turn := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
		var mid := (a + b) * 0.5
		blocks.box(mid + Vector3.DOWN * 0.62, w(river_wide + 0.6, 0.1, length + 0.4), Color(0.13, 0.165, 0.16), "", turn, Looks.WATER)
		_clear.append(Rect2(mid.x - river_wide / 2, z, river_wide, length))
		var bridged := crossings.any(func(c: Array) -> bool: return absf(mid.z - c[0]) < length * 0.5 + c[1] * 0.5)
		if absf(mid.z) < half.y + 1.0 and not bridged:
			blocks.solid(mid + Vector3.UP * 0.1, w(river_wide - 0.8, 1.6, length + 0.3), "dirt", turn)
		z += length
	for c: Array in crossings:
		# Fill the bank up to the railings, so nobody slips past the end of a bridge.
		var x := river_x(c[0])
		for side: float in [-1.0, 1.0]:
			blocks.solid(w(x, 0.1, c[0] + side * (c[1] * 0.5 + length * 0.55)), w(river_wide - 0.4, 1.6, length * 0.9), "dirt")

func _slab(x: float, z: float, sx: float, sz: float, color: Color, top := 0.04, stuff := Looks.PAVING) -> void:
	blocks.box(w(x, top - 0.1, z), w(sx, 0.2, sz), color, "", Basis.IDENTITY, stuff)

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
	# In order along the wall, or one piece would be built across the next hole.
	holes = holes.duplicate()
	holes.sort_custom(func(one: Array, two: Array) -> bool: return one[0] < two[0])
	for hole: Array in holes:
		var from: float = hole[0] - hole[1] * 0.5
		var to: float = hole[0] + hole[1] * 0.5
		openings.append({ at = a + (b - a).normalized() * float(hole[0]) + Vector3.UP * hole[2], size = Vector2(hole[1], hole[3] - hole[2]), turn = turn, thick = thick })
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

func _pump(at: Vector3) -> void:
	blocks.box(at + w(0, 0.8, 0), w(0.55, 1.6, 0.85), Color(0.378, 0.181, 0.153), "metal")
	blocks.box(at + w(0, 1.25, 0), w(0.58, 0.5, 0.62), Color(0.62, 0.6, 0.52))
	blocks.box(at + w(0, 1.3, 0), w(0.6, 0.2, 0.42), DARK)
	blocks.box(at + w(0, 1.7, 0), w(0.6, 0.2, 0.9), TEAL)
	for s: float in [-1.0, 1.0]:
		blocks.box(at + w(s * 0.32, 0.9, 0.3), w(0.08, 0.3, 0.1), DARK)
		blocks.box(at + w(s * 0.33, 0.55, 0.3), w(0.04, 0.6, 0.04), DARK)

func _shelf(at: Vector3, length: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + w(0, 0.85, 0), w(0.08, 1.7, length), STEEL * 0.9, "metal", b)
	for i in 4:
		var y := 0.18 + i * 0.44
		blocks.box(at + w(0, y, 0), w(0.7, 0.05, length), STEEL * 1.1, "", b)
		for k in int(length * 2.4):
			if _rng.randf() < 0.55:
				var tint := Color.from_hsv(_rng.randf(), 0.2, _rng.randf_range(0.18, 0.42))
				var side := 0.2 if _rng.randf() < 0.5 else -0.2
				var tall := _rng.randf_range(0.12, 0.28)
				blocks.box(at + b * w(side, y + 0.03 + tall / 2, -length / 2 + 0.25 + k * 0.4), w(0.2, tall, 0.22), tint, "", b)
	blocks.solid(at + w(0, 0.85, 0), w(0.7, 1.7, length), "metal", b)

func _bench(at: Vector3, length: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + w(0, 0.9, 0), w(length, 0.1, 0.8), WOOD, "wood", b)
	blocks.box(at + w(0, 0.42, 0), w(length - 0.2, 0.84, 0.6), STEEL * 0.7, "metal", b)
	for i in 5:
		blocks.box(at + b * w(-length / 2 + 0.4 + i * length / 5.5, 1.02, _rng.randf_range(-0.2, 0.2)), w(0.24, 0.14, 0.16), RUST * _rng.randf_range(0.6, 1.3), "", b)

func _fence(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var lean := b * Basis(Vector3.RIGHT, _rng.randf_range(-0.07, 0.07))
	blocks.box(at + b * w(-1.5, 1.15, 0), w(0.09, 2.3, 0.09), STEEL * 0.8, "", lean)
	for y: float in [0.35, 1.15, 1.95]:
		blocks.box(at + w(0, y, 0), w(3.0, 0.035, 0.03), STEEL * 0.7, "", lean)
	for i in 5:
		if _rng.randf() < 0.85:
			blocks.box(at + b * w(-1.2 + i * 0.6, 1.15, 0), w(0.03, 2.1, 0.025), STEEL * 0.7, "", lean)

## Stops anyone at the edge of the map. The slope beyond explains why.
func _rim() -> void:
	var long := half.x * 2 + 4
	var deep := half.y * 2 + 4
	for side: float in [-1.0, 1.0]:
		# Shots fly out over the water.
		var high := 10.0 if side < 0.0 or shore == INF else 2.4
		blocks.solid(w(0, high / 2, side * (half.y + 0.5)), w(long, high, 1), "dirt")
		blocks.solid(w(side * (half.x + 0.5), 5, 0), w(1, 10, deep), "dirt")

## A paved or bare yard: nothing grows on it.
func _pave(x0: float, z0: float, x1: float, z1: float, paved := true, color := CONCRETE) -> void:
	_clear.append(Rect2(x0, z0, x1 - x0, z1 - z0))
	if not paved:
		return
	_paved.append(Rect2(x0, z0, x1 - x0, z1 - z0))
	var across := maxi(1, roundi((x1 - x0) / 6.0))
	var down := maxi(1, roundi((z1 - z0) / 6.0))
	var size := Vector2((x1 - x0) / across, (z1 - z0) / down)
	for i in across:
		for j in down:
			var c := color * _rng.randf_range(0.72, 0.86)
			c.a = 1.0
			_slab(x0 + (i + 0.5) * size.x, z0 + (j + 0.5) * size.y, size.x - 0.06, size.y - 0.06, c, 0.04)

## Four walls, a floor and a roof. Holes are listed for each side as in `_wall`, from the west or the north.
func _room(x0: float, z0: float, x1: float, z1: float, high: float, color: Color, holes: Dictionary, roof := "flat", roof_color := Color(0.25, 0.25, 0.25), thick := 0.26, kind := "concrete", floor_color := Color(0.33, 0.32, 0.3)) -> void:
	var a := w(x0, 0, z0)
	var b := w(x1, 0, z0)
	var c := w(x1, 0, z1)
	var d := w(x0, 0, z1)
	_wall(a, b, high, color, holes.get("n", []), thick, kind)
	_wall(d, c, high, color, holes.get("s", []), thick, kind)
	_wall(a, d, high, color, holes.get("w", []), thick, kind)
	_wall(b, c, high, color, holes.get("e", []), thick, kind)
	var mid := w((x0 + x1) / 2, 0, (z0 + z1) / 2)
	var wide := x1 - x0
	var deep := z1 - z0
	_slab(mid.x, mid.z, wide, deep, floor_color, 0.06)
	_clear.append(Rect2(x0 - 0.3, z0 - 0.3, wide + 0.6, deep + 0.6))
	_paved.append(Rect2(x0, z0, wide, deep))
	roofs.append(Rect2(x0, z0, wide, deep))
	if roof == "flat":
		blocks.box(mid + w(0, high + 0.1, 0), w(wide + 0.8, 0.22, deep + 0.8), roof_color, "concrete")
		for side: float in [-1.0, 1.0]:
			blocks.box(mid + w(0, high + 0.36, side * (deep / 2 + 0.3)), w(wide + 0.8, 0.34, 0.18), color * 0.7)
			blocks.box(mid + w(side * (wide / 2 + 0.3), high + 0.36, 0), w(0.18, 0.34, deep + 0.8), color * 0.7)
	elif roof == "gable":
		# The ridge runs along the longer side.
		var along := wide >= deep
		var span := (deep if along else wide) / 2 + 0.5
		var length := (wide if along else deep) + 0.9
		var rise := span * 0.55
		var turn := Basis.IDENTITY if along else Basis(Vector3.UP, PI / 2)
		var slope := atan2(rise, span)
		for side: float in [-1.0, 1.0]:
			var tilt := turn * Basis(Vector3.RIGHT, side * slope)
			blocks.box(mid + w(0, high + rise / 2, 0) + turn * w(0, 0, side * span / 2), w(length, 0.12, span / cos(slope) + 0.06), roof_color, "wood", tilt)
			blocks.gable(mid + w(0, high - 0.02, 0) + turn * w(side * (length / 2 - 0.45), 0, 0), span * 2.0 - 0.8, rise - 0.24, thick, color * 0.92, turn * Basis(Vector3.UP, PI / 2))
		blocks.box(mid + w(0, high + rise + 0.02, 0), w(length, 0.1, 0.3), roof_color * 0.8, "", turn)

## A small locked store with a strongbox and a gun case inside. The door faces +Z before turning.
func _store(id: String, name_of: String, at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var c := Color(0.36, 0.37, 0.33)
	var corner := func(x: float, z: float) -> Vector3: return at + b * w(x, 0, z)
	_wall(corner.call(-2.2, -1.7), corner.call(2.2, -1.7), 2.6, c, [], 0.3)
	_wall(corner.call(-2.2, 1.7), corner.call(2.2, 1.7), 2.6, c, [[2.2, 1.3, 0.0, 2.15]], 0.3)
	_wall(corner.call(-2.2, -1.7), corner.call(-2.2, 1.7), 2.6, c, [], 0.3)
	_wall(corner.call(2.2, -1.7), corner.call(2.2, 1.7), 2.6, c, [], 0.3)
	blocks.box(at + w(0, 0.0, 0), w(4.4, 0.12, 3.4), Color(0.3, 0.3, 0.29), "", b)
	blocks.box(at + w(0, 2.7, 0), w(5.0, 0.22, 4.0), Color(0.28, 0.3, 0.24), "concrete", b)
	blocks.box(at + b * w(0, 2.45, 1.88), w(1.7, 0.1, 0.3), RUST, "", b)
	_clear.append(Rect2(at.x - 2.6, at.z - 2.6, 5.2, 5.2))
	_lids.append(Rect2(at.x - 1.7, at.z - 2.2, 3.4, 4.4) if absf(b.x.z) > 0.5 else Rect2(at.x - 2.2, at.z - 1.7, 4.4, 3.4))
	boxes.append(["vault", at + b * w(-1.2, 0.06, -1.15), turn])
	boxes.append(["guncase", at + b * w(1.0, 0.06, -1.15), turn])
	var door := at + b * w(0, 0, 1.7)
	vaults.append({ id = id, name = name_of, at = door, turn = turn })
	_shut.append({ at = door + Vector3.UP, size = w(1.5, 2.0, 0.6), turn = b })

func _bed(at: Vector3, turn: float, color := Color(0.3, 0.33, 0.36)) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + w(0, 0.28, 0), w(1.0, 0.2, 2.0), STEEL * 0.8, "", b)
	blocks.box(at + w(0, 0.46, 0), w(0.96, 0.18, 1.94), Color(0.5, 0.48, 0.42), "", b)
	blocks.box(at + b * w(0, 0.52, 0.3), w(1.0, 0.14, 1.3), color, "", b)
	blocks.box(at + b * w(0, 0.6, -0.72), w(0.6, 0.12, 0.36), Color(0.57, 0.55, 0.5), "", b)
	blocks.box(at + b * w(0, 0.6, -1.0), w(1.0, 0.85, 0.06), WOOD, "", b)
	blocks.solid(at + w(0, 0.35, 0), w(1.0, 0.7, 2.0), "wood", b)

func _table(at: Vector3, turn: float, size := Vector2(1.5, 0.8)) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.box(at + w(0, 0.76, 0), w(size.x, 0.07, size.y), WOOD * 1.1, "", b)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			blocks.box(at + b * w(x * (size.x / 2 - 0.08), 0.37, z * (size.y / 2 - 0.08)), w(0.07, 0.74, 0.07), WOOD * 0.8, "", b)
	blocks.solid(at + w(0, 0.4, 0), w(size.x, 0.8, size.y), "wood", b)

func _bale(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	blocks.tube(at + w(0, 0.65, 0), 0.65, 1.3, Color(0.447, 0.399, 0.277), 10, -1.0, b * Basis(Vector3.FORWARD, PI / 2))
	blocks.solid(at + w(0, 0.6, 0), w(1.3, 1.2, 1.2), "dirt", b)

func _tractor(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var c := Color(0.347, 0.184, 0.143)
	blocks.box(at + b * w(0, 1.0, -0.9), w(0.8, 0.7, 1.8), c, "metal", b)
	blocks.box(at + b * w(0, 0.95, 0.7), w(1.1, 0.5, 1.2), c * 0.85, "metal", b)
	blocks.box(at + b * w(0, 2.3, 0.6), w(1.4, 0.08, 1.5), c * 0.8, "", b)
	blocks.box(at + b * w(0.28, 1.75, -1.2), w(0.08, 0.9, 0.08), DARK, "", b)
	for s: float in [-1.0, 1.0]:
		blocks.tube(at + b * w(s * 0.85, 0.75, 0.8), 0.75, 0.36, Color(0.1, 0.1, 0.1), 11, -1.0, b * Basis(Vector3.FORWARD, PI / 2))
		blocks.tube(at + b * w(s * 0.6, 0.42, -1.4), 0.42, 0.24, Color(0.1, 0.1, 0.1), 9, -1.0, b * Basis(Vector3.FORWARD, PI / 2))
		for z: float in [0.0, 1.25]:
			blocks.box(at + b * w(s * 0.6, 1.75, z), w(0.06, 1.1, 0.06), DARK, "", b)
	blocks.solid(at + b * w(0, 0.7, 0.3), w(2.0, 1.4, 1.9), "metal", b)

func _logs(at: Vector3, turn: float, length := 5.0) -> void:
	var b := Basis(Vector3.UP, turn)
	for row in 3:
		for i in 4 - row:
			blocks.tube(at + b * w(0, 0.32 + row * 0.55, (i - (3 - row) / 2.0) * 0.64), 0.32, length * _rng.randf_range(0.92, 1.0), Color(0.3, 0.235, 0.17) * _rng.randf_range(0.85, 1.1), 7, 0.3, b * Basis(Vector3.FORWARD, PI / 2))
	blocks.solid(at + w(0, 0.75, 0), w(length, 1.5, 2.2), "wood", b)

func _tent(at: Vector3, turn: float, color := Color(0.29, 0.31, 0.2)) -> void:
	var b := Basis(Vector3.UP, turn)
	for s: float in [-1.0, 1.0]:
		blocks.box(at + b * w(s * 0.75, 0.95, 0), w(0.07, 2.4, 3.2), color, "wood", b * Basis(Vector3.BACK, s * 0.62))
	blocks.box(at + b * w(0, 0.9, -1.55), w(1.4, 1.7, 0.05), color * 0.8, "", b)
	blocks.box(at + b * w(0.2, 0.12, 0), w(0.8, 0.14, 1.9), Color(0.35, 0.3, 0.22), "", b)

func _fire(at: Vector3) -> void:
	for i in 6:
		blocks.rock(at + Vector3(cos(i * 1.05), 0, sin(i * 1.05)) * 0.55, w(0.3, 0.3, 0.3), Color(0.33, 0.32, 0.3), false)
	for i in 3:
		blocks.tube(at + w(0, 0.12, 0), 0.05, 0.8, Color(0.13, 0.1, 0.08), 5, -1.0, Basis(Vector3.UP, i * 1.1) * Basis(Vector3.FORWARD, 1.45))
	_lamp(at + w(0, 0.15, 0), Color(1.0, 0.55, 0.22), 1.6, 7.0, Vector3(0.22, 0.1, 0.22))

func _rack(at: Vector3, turn: float, length := 5.0) -> void:
	var b := Basis(Vector3.UP, turn)
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			blocks.box(at + b * w(x * length / 2, 1.9, z * 0.5), w(0.1, 3.8, 0.1), Color(0.2, 0.27, 0.36), "", b)
	for level in 3:
		var y := 0.25 + level * 1.35
		blocks.box(at + w(0, y, 0), w(length + 0.1, 0.1, 1.1), Color(0.45, 0.314, 0.191), "", b)
		var x := -length / 2 + 0.7
		while x < length / 2 - 0.3:
			if _rng.randf() < 0.75:
				var tall := _rng.randf_range(0.5, 1.05)
				blocks.box(at + b * w(x, y + 0.05 + tall / 2, 0), w(1.0, tall, 0.9), (WOOD * 1.2).lerp(Color(0.42, 0.42, 0.4), _rng.randf()) * _rng.randf_range(0.7, 1.0), "", b)
			x += 1.25
	blocks.solid(at + w(0, 2.0, 0), w(length + 0.1, 4.0, 1.1), "wood", b)

func _mast(at: Vector3, tall: float) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			blocks.box(at + w(x * 0.9, 1.2, z * 0.9), w(0.35, 2.4, 0.35), CONCRETE, "concrete")
			var foot := at + w(x * 0.8, 2.0, z * 0.8)
			var top := at + w(x * 0.12, tall, z * 0.12)
			blocks.box((foot + top) / 2, w(0.1, 0.1, foot.distance_to(top)), Color(0.372, 0.223, 0.196), "", Basis.looking_at(top - foot, Vector3.RIGHT))
	for i in 9:
		var t := (i + 0.5) / 9.0
		var r := lerpf(0.8, 0.12, t)
		var y := lerpf(2.0, tall, t)
		for s: float in [-1.0, 1.0]:
			blocks.box(at + w(0, y, s * r), w(r * 2, 0.06, 0.06), Color(0.5, 0.48, 0.44), "")
			blocks.box(at + w(s * r, y, 0), w(0.06, 0.06, r * 2), Color(0.5, 0.48, 0.44), "")
	for i in 3:
		blocks.tube(at + w(0.5, tall * (0.55 + i * 0.14), 0.0), 0.6 - i * 0.1, 0.25, Color(0.6, 0.6, 0.57), 9, -1.0, Basis(Vector3.BACK, PI / 2 + i * 0.4))
	_lamp(at + w(0, tall, 0), Color(1.0, 0.12, 0.08), 0.8, 5.0, Vector3(0.3, 0.3, 0.3))

func _tower(at: Vector3, tall: float, color: Color) -> void:
	for i in 4:
		var d := Vector3(cos(i * PI / 2 + PI / 4), 0, sin(i * PI / 2 + PI / 4)) * 2.0
		blocks.tube(at + d + w(0, tall / 2, 0), 0.16, tall, STEEL * 0.8, 6, -1.0, Basis.IDENTITY, "metal")
	for y: float in [tall * 0.35, tall * 0.7]:
		for i in 4:
			var turn := Basis(Vector3.UP, i * PI / 2)
			blocks.box(at + turn * w(0, y, 1.42), w(2.84, 0.08, 0.08), STEEL * 0.7, "", turn)
	blocks.tube(at + w(0, tall + 1.6, 0), 2.6, 3.2, color, 12, -1.0, Basis.IDENTITY, "metal")
	blocks.tube(at + w(0, tall + 3.8, 0), 2.7, 1.2, color * 0.8, 12, 0.2)

func _desk(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	_table(at, turn, Vector2(1.6, 0.75))
	blocks.box(at + b * w(0.55, 0.4, 0), w(0.42, 0.7, 0.66), STEEL * 0.9, "", b)
	blocks.box(at + b * w(-0.25, 1.0, -0.15), w(0.5, 0.36, 0.06), DARK, "", b)
	blocks.box(at + b * w(-0.25, 0.82, 0.12), w(0.45, 0.03, 0.16), DARK * 1.4, "", b)

func _apc(at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var c := Color(0.24, 0.27, 0.18)
	blocks.box(at + b * w(0, 1.25, 0.2), w(2.5, 1.1, 5.4), c, "metal", b)
	blocks.box(at + b * w(0, 1.05, -2.8), w(2.4, 0.6, 1.0), c * 0.95, "metal", b * Basis(Vector3.RIGHT, 0.25))
	blocks.box(at + b * w(0, 2.05, 0.3), w(1.5, 0.55, 1.7), c * 1.1, "metal", b)
	blocks.tube(at + b * w(0, 2.1, -1.4), 0.06, 2.0, DARK, 6, -1.0, b * Basis(Vector3.RIGHT, PI / 2))
	for s: float in [-1.0, 1.0]:
		for i in 4:
			blocks.tube(at + b * w(s * 1.15, 0.5, -2.1 + i * 1.45), 0.5, 0.34, Color(0.1, 0.1, 0.1), 9, -1.0, b * Basis(Vector3.FORWARD, PI / 2))

func _fence_line(from: Vector3, to: Vector3) -> void:
	var n := maxi(1, roundi(from.distance_to(to) / 3.0))
	var turn := atan2(-(to.z - from.z), to.x - from.x)
	for i in n:
		var at := from.lerp(to, (i + 0.5) / n)
		_fence(at, turn)
		blocks.solid(at + w(0, 1.1, 0), w(3.0, 2.2, 0.1), "metal", Basis(Vector3.UP, turn))

func _rail(from: Vector3, to: Vector3) -> void:
	var n := maxi(1, roundi(from.distance_to(to) / 2.4))
	var turn := Basis(Vector3.UP, atan2(-(to.z - from.z), to.x - from.x))
	for i in n:
		var at := from.lerp(to, (i + 0.5) / n)
		blocks.box(at + turn * w(-1.2, 0.45, 0), w(0.1, 0.9, 0.1), WOOD * 0.8, "", turn)
		for y: float in [0.45, 0.82]:
			blocks.box(at + w(0, y, 0), w(2.4, 0.09, 0.06), WOOD, "", turn)
	blocks.solid((from + to) / 2 + w(0, 0.45, 0), w(from.distance_to(to), 0.9, 0.14), "wood", turn)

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

func _lamp(at: Vector3, color: Color, energy: float, reach: float, bulb_size := Vector3(0.9, 0.06, 0.16)) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.position = at
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 10.0
	add_child(light)
	var bulb := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = bulb_size
	bulb.mesh = shape
	bulb.material_override = Looks.glow(color)
	bulb.position = at + (w(0, 0.3, 0) if bulb_size.y < 0.08 else Vector3.ZERO)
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
		blocks.box(at + b * w(s * 0.65, 0.72, 2.1), w(0.28, 0.17, 0.06), Color(0.293, 0.109, 0.096), "", b)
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
	var c := Color(0.422, 0.36, 0.224)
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
	if at.y < 0.1:
		var wide := (b * w(6, 0, 2.4)).abs()
		yards.append(Rect2(at.x - wide.x / 2, at.z - wide.z / 2, wide.x, wide.z))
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

## `reach` is how far off they can be seen. Beyond `near`, `rough` stands in for the full shape.
func _spread(mesh: Mesh, at: Array[Transform3D], material: Material, shadows: bool, reach := 0.0, rough: Mesh = null, near := 0.0) -> void:
	# Split into patches so the ones behind you are not drawn.
	var wide := 28.0 if reach > 0.0 or shadows else 60.0
	var patches := {}
	for t in at:
		var key := Vector2i(floori(t.origin.x / wide), floori(t.origin.z / wide))
		if not patches.has(key):
			patches[key] = []
		patches[key].append(t)
	for key: Vector2i in patches:
		var list: Array = patches[key]
		var center := Vector3(key.x * wide + wide / 2, 0, key.y * wide + wide / 2)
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
		if rough != null:
			node.visibility_range_end = near
			var far := node.duplicate() as MultiMeshInstance3D
			var less := MultiMesh.new()
			less.transform_format = MultiMesh.TRANSFORM_3D
			less.mesh = rough
			less.instance_count = multi.instance_count
			for i in multi.instance_count:
				less.set_instance_transform(i, multi.get_instance_transform(i))
			far.multimesh = less
			far.visibility_range_begin = near
			far.visibility_range_end = 0.0
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(far)

## The rough bounds of everything solid, looked up by where it stands.
func _index() -> void:
	while _indexed < blocks.solids.size():
		var s := blocks.solids[_indexed]
		_indexed += 1
		if s.size.y > 9.0:
			continue
		var reach := Vector2(s.size.x, s.size.z).length() / 2 + 1.2
		for i in range(floori((s.at.x - reach) / BUCKET), floori((s.at.x + reach) / BUCKET) + 1):
			for j in range(floori((s.at.z - reach) / BUCKET), floori((s.at.z + reach) / BUCKET) + 1):
				_near.get_or_add(Vector2i(i, j), []).append(s)

func _free(x: float, z: float, gap: float) -> bool:
	for r in _clear:
		if x > r.position.x - gap and x < r.end.x + gap and z > r.position.y - gap and z < r.end.y + gap:
			return false
	_index()
	for s: Dictionary in _near.get(Vector2i(floori(x / BUCKET), floori(z / BUCKET)), []):
		var p: Vector3 = (s.at - w(x, s.at.y, z)) * s.turn
		if absf(p.x) < s.size.x / 2 + gap and absf(p.z) < s.size.z / 2 + gap:
			return false
	return _off_track(x, z) > gap * 0.5

func _plants() -> void:
	# Trees stand in clumps with open ground between, so there are long views as well as cover.
	var clumps := FastNoiseLite.new()
	clumps.seed = 4
	clumps.frequency = 0.028
	for kind in 4:
		# The last kind died standing, and there are few of them.
		var dead := kind == 3
		var shapes: Array[Mesh] = []
		for rows: int in [19, 9]:
			var shape := Blocks.new()
			shape.single = true
			shape.tree(_rng, PINE_LIGHT * (0.85 + kind * 0.13), dead, rows)
			shapes.append(shape.mesh())
		var inside: Array[Transform3D] = []
		var outside: Array[Transform3D] = []
		for i in int(half.x * half.y * (0.04 if dead else 0.137)):
			var x := _rng.randf_range(-half.x - 46, half.x + 46)
			var z := _rng.randf_range(-half.y - 46, half.y + 46)
			var within := absf(x) < half.x + 1 and absf(z) < half.y + 1
			if (within and (_rng.randf() < 1.0 - wooded * (0.45 + clumps.get_noise_2d(x, z) * 1.3) or not _free(x, z, 1.1))) or (river_wide > 0.0 and absf(x - river_x(z)) < river_wide):
				continue
			if z > shore - 2.0:
				continue
			if not within and absf(z - road_z) < 9.0:
				continue
			var tall := _rng.randf_range(7.0, 13.0)
			var t := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(tall, tall * _rng.randf_range(0.9, 1.15), tall)), w(x, height_at(x, z) - 0.1, z))
			if within:
				inside.append(t)
				blocks.solid(w(x, 2.5, z), w(tall * 0.036, 5, tall * 0.036), "wood")
			else:
				outside.append(t)
		_spread(shapes[0], inside, Looks.needles(), true, 0.0, shapes[1], 40.0)
		_spread(shapes[1], outside, Looks.needles(), false)
	# Grass
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := i * 2.4 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.014
		for p: Vector3 in [out * 0.05 - side, out * 0.05 + side, out * (0.12 + 0.05 * (i % 4)) + Vector3.UP * (0.3 + 0.13 * (i % 3))]:
			blade.set_color(Color(0.42, 0.385, 0.27) * (0.8 + 0.05 * i))
			blade.set_normal(Vector3.UP)
			blade.add_vertex(p)
	var tufts: Array[Transform3D] = []
	for i in int(half.x * half.y * 3.2):
		var x := _rng.randf_range(-half.x - 3, half.x + 3)
		var z := _rng.randf_range(-half.y - 3, half.y + 3)
		if z < shore - 2.0 and _free(x, z, 0.1):
			var s := _rng.randf_range(0.6, 1.5)
			tufts.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.7, 1.2), s)), w(x, height_at(x, z), z)))
	_spread(blade.commit(), tufts, Looks.leaves(), false, 48.0)
	# Bushes
	var bush := Blocks.new()
	bush.single = true
	bush.shrub(_rng)
	var spots: Array[Transform3D] = []
	for i in int(half.x * half.y * 0.11):
		var x := _rng.randf_range(-half.x - 6, half.x + 6)
		var z := _rng.randf_range(-half.y - 6, half.y + 6)
		if z < shore - 2.0 and _free(x, z, 0.6):
			spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.7)), w(x, height_at(x, z) - 0.1, z)))
	_spread(bush.mesh(), spots, Looks.needles(), true)

# ---- Finding a way --------------------------------------------------------

func _navigation() -> void:
	var size := Vector2i(int(half.x * 2 / CELL), int(half.y * 2 / CELL))
	nav.region = Rect2i(Vector2i.ZERO, size)
	nav.cell_size = Vector2(CELL, CELL)
	nav.offset = Vector2(-half.x + CELL / 2, -half.y + CELL / 2)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	var room := 0.38
	for s: Dictionary in blocks.solids + _shut:
		if s.at.y - s.size.y / 2 > 1.7 or s.at.y + s.size.y / 2 < 0.2 or s.size.y > 9.0:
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
	_close_pockets(size)
	# Anywhere you can stand right beside something is worth hiding behind.
	for i in range(1, size.x - 1, 2):
		for j in range(1, size.y - 1, 2):
			var c := Vector2i(i, j)
			if nav.is_point_solid(c):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if nav.is_point_solid(c + d):
					var at := place(c)
					_cover.get_or_add(Vector2i(floori(at.x / BUCKET), floori(at.z / BUCKET)), PackedVector3Array()).append(at)
					break

## Fills in gaps nobody can walk out of, like the one behind a bed, so that every open cell leads everywhere.
func _close_pockets(size: Vector2i) -> void:
	var first := cell(starts[0].at)
	var wide := size.x
	var seen := PackedByteArray()
	seen.resize(size.x * size.y)
	var queue := PackedInt32Array([first.y * wide + first.x])
	seen[queue[0]] = 1
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		var x := c % wide
		for o: int in [c - wide, c + wide, c - 1 if x > 0 else -1, c + 1 if x < wide - 1 else -1]:
			if o >= 0 and o < seen.size() and seen[o] == 0:
				seen[o] = 1
				if not nav.is_point_solid(Vector2i(o % wide, o / wide)):
					queue.append(o)
				else:
					seen[o] = 2
	for c in seen.size():
		if seen[c] == 0:
			nav.set_point_solid(Vector2i(c % wide, c / wide))

## A plan of the map, two dots to the metre. Red is how much daylight gets there, and green is how high the roof is.
func covered() -> ImageTexture:
	if _plan != null:
		return _plan
	var wide := int(half.x * 4)
	var deep := int(half.y * 4)
	var tall := PackedFloat32Array()
	tall.resize(wide * deep)
	var lids := roofs + _lids
	for r: Rect2 in lids:
		var high := 0.0
		for s in blocks.solids:
			if s.size.y < 0.6 and s.at.y > 2.0 and s.at.y < 11.0 and r.has_point(Vector2(s.at.x, s.at.z)):
				high = maxf(high, s.at.y)
		var from := Vector2i(((r.position + half) * 2.0).round()).clamp(Vector2i.ZERO, Vector2i(wide, deep))
		var to := Vector2i(((r.end + half) * 2.0).round()).clamp(Vector2i.ZERO, Vector2i(wide, deep))
		for x in range(from.x, to.x):
			for y in range(from.y, to.y):
				tall[y * wide + x] = maxf(tall[y * wide + x], high if high > 0.0 else 3.0)
	# Walls stop the light. Windows and doorways do not.
	var walls := PackedByteArray()
	walls.resize(wide * deep)
	for s in blocks.solids:
		if s.at.y - s.size.y / 2 > 1.45 or s.at.y + s.size.y / 2 < 2.0 or minf(s.size.x, s.size.z) > 0.7 or s.size.y > 9.0:
			continue
		var length := maxf(s.size.x, s.size.z)
		var along: Vector3 = s.turn * (Vector3.RIGHT if s.size.x > s.size.z else Vector3.BACK)
		for i in int(length * 4) + 1:
			var p: Vector3 = s.at + along * (minf(i * 0.25, length) - length / 2)
			var c := Vector2i(floori((p.x + half.x) * 2.0), floori((p.z + half.y) * 2.0))
			if c.x >= 0 and c.y >= 0 and c.x < wide and c.y < deep:
				walls[c.y * wide + c.x] = 1
	# Light walks in from outside, and fades with every step.
	var far := PackedInt32Array()
	far.resize(wide * deep)
	var next: Array[PackedInt32Array] = []
	next.resize(160)
	for c in far.size():
		far[c] = 9999
		if tall[c] == 0.0:
			far[c] = 0
			var x := c % wide
			if (x > 0 and tall[c - 1] > 0.0) or (x < wide - 1 and tall[c + 1] > 0.0) or (c >= wide and tall[c - wide] > 0.0) or (c + wide < tall.size() and tall[c + wide] > 0.0):
				next[0].append(c)
	for at in 150:
		for c in next[at]:
			if far[c] != at:
				continue
			var x := c % wide
			for i in range(-1, 2):
				for j in range(-1, 2):
					var o := c + i + j * wide
					if x + i < 0 or x + i >= wide or o < 0 or o >= far.size() or walls[o] == 1:
						continue
					var cost := at + (7 if i != 0 and j != 0 else 5)
					if cost < far[o]:
						far[o] = cost
						if cost < 150:
							next[cost].append(o)
	var image := Image.create(wide, deep, false, Image.FORMAT_RGB8)
	for c in far.size():
		if tall[c] == 0.0:
			image.set_pixel(c % wide, c / wide, Color(1, 0, 0))
			continue
		# Smoothed, and a wall takes after the room beside it.
		var sum := 0.0
		var count := 0
		for i in range(-1, 2):
			for j in range(-1, 2):
				var o := c + i + j * wide
				if o >= 0 and o < far.size() and tall[o] > 0.0 and far[o] < 9999:
					sum += exp(-far[o] / 42.0)
					count += 1
		image.set_pixel(c % wide, c / wide, Color(sum / count if count > 0 else 0.0, tall[c] / 12.0, 0))
	_plan = ImageTexture.create_from_image(image)
	return _plan

func cell(at: Vector3) -> Vector2i:
	var c := Vector2i(floori((at.x + half.x) / CELL), floori((at.z + half.y) / CELL))
	return c.clamp(Vector2i.ZERO, nav.region.size - Vector2i.ONE)

func place(c: Vector2i) -> Vector3:
	var p := nav.get_point_position(c)
	return Vector3(p.x, 0, p.y)

func open_cell(at: Vector3) -> Vector2i:
	var c := cell(at)
	if not nav.is_point_solid(c):
		return c
	for ring in range(1, 8):
		var best := c
		var near := 1e9
		for i in range(-ring, ring + 1):
			for j in range(-ring, ring + 1):
				var o := c + Vector2i(i, j)
				if maxi(absi(i), absi(j)) == ring and nav.is_in_boundsv(o) and not nav.is_point_solid(o):
					# The nearest one, which is on this side of whatever is in the way.
					var d := place(o).distance_to(at)
					if d < near:
						near = d
						best = o
		if best != c:
			return best
	return c

## Spots to hide behind within about 12 metres.
func cover_near(at: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(-1, 2):
		for j in range(-1, 2):
			out.append_array(_cover.get(Vector2i(floori(at.x / BUCKET) + i, floori(at.z / BUCKET) + j), PackedVector3Array()))
	return out

func is_open(at: Vector3) -> bool:
	return not nav.is_point_solid(cell(at))

func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in nav.get_point_path(open_cell(from), open_cell(to), true):
		out.append(Vector3(p.x, 0, p.y))
	return out

## Whether a footstep here lands on something hard.
func is_hard(at: Vector3) -> bool:
	return _paved.any(func(r: Rect2) -> bool: return r.has_point(Vector2(at.x, at.z)))

## The named place someone is standing in, or nothing.
func place_at(at: Vector3) -> Dictionary:
	for p in places:
		if absf(at.x - p.at.x) < p.size.x / 2 and absf(at.z - p.at.z) < p.size.y / 2:
			return p
	return {}
