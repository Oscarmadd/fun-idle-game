class_name Blocks
## Builds scenery, guns and people out of simple shapes. Everything ends up in a
## few big meshes, one for each patch of ground, so it is cheap to draw.

const PATCH := 24.0

var solids: Array[Dictionary] = []
var _tools := {}
## What every shape is made of unless it says otherwise: one of the surfaces in `Looks`. -1 works it out from the color.
var cover := -1
var _bodies := {}
var _parent: Node3D
var _rng := RandomNumberGenerator.new()
## Set this to put later shapes in one mesh at the origin instead of patches.
var single := false
## Tests set this to get a list of every box that is drawn.
static var watched := false
var drawn: Array[Dictionary] = []

func _init(parent: Node3D = null) -> void:
	_parent = parent
	_rng.seed = 41

## The raw corners of one mesh.
class Patch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var stuffs := PackedVector2Array()

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = stuffs
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out

func _tool(at: Vector3) -> Patch:
	var key := Vector2i.ZERO if single else Vector2i(floori(at.x / PATCH), floori(at.z / PATCH))
	if not _tools.has(key):
		_tools[key] = Patch.new()
	return _tools[key]

func _pick(color: Color, kind: String) -> int:
	# Guns are metal, apart from their walnut.
	if cover == Looks.GUNMETAL and color.r > color.b * 1.45:
		return Looks.PLANKS
	return cover if cover >= 0 else stuff_of(color, kind)

## What something is probably made of, going by its color and what it sounds like when shot.
static func stuff_of(color: Color, kind: String) -> int:
	var red := color.r / maxf(0.01, color.g)
	var warm := color.r / maxf(0.01, color.b)
	match kind:
		"wood":
			return Looks.PLANKS
		"dirt":
			return Looks.DIRT
		"concrete":
			return Looks.BRICK if red > 1.25 else Looks.PLASTER
		"metal":
			return Looks.STEEL
	if red > 1.12 and red < 1.45 and warm > 1.4:
		return Looks.PLANKS
	if red >= 1.45:
		return Looks.STEEL
	var gray := maxf(color.r, maxf(color.g, color.b)) - minf(color.r, minf(color.g, color.b))
	return Looks.STEEL if gray < 0.06 and color.g < 0.45 else Looks.PAINT

## One flat side. `u` is the way its texture runs, and pieces in the same plane line up with each other.
func face(st: Patch, points: Array[Vector3], color: Color, normal := Vector3.ZERO, stuff := Looks.PAINT, u := Vector3.ZERO) -> void:
	var n := normal
	if n == Vector3.ZERO:
		n = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	if u == Vector3.ZERO:
		u = Vector3.UP.cross(n)
		u = u.normalized() if u.length() > 0.1 else Vector3.RIGHT
	var v := n.cross(u)
	var shade := _rng.randf_range(0.95, 1.04)
	var c := Color(color.r * shade, color.g * shade, color.b * shade)
	for i in range(1, points.size() - 1):
		for p: Vector3 in [points[0], points[i], points[i + 1]]:
			corner(st, p, n, u, c, Vector2(p.dot(u), -p.dot(v)), stuff)

func corner(st: Patch, p: Vector3, n: Vector3, u: Vector3, color: Color, uv: Vector2, stuff: int) -> void:
	st.points.append(p)
	st.normals.append(n)
	st.tangents.append_array([u.x, u.y, u.z, 1.0])
	st.colors.append(color)
	st.uvs.append(uv)
	st.stuffs.append(Vector2(stuff, 0))

## `kind` is what it is made of, which decides the sparks and sounds. Leave it empty for no collision.
func box(at: Vector3, size: Vector3, color: Color, kind := "", turn := Basis.IDENTITY, stuff := -1) -> void:
	if watched:
		drawn.append({ at = at, size = size, turn = turn })
	if stuff < 0:
		stuff = _pick(color, kind)
	if single:
		_eased(at, size, color, turn, stuff)
	else:
		var st := _tool(at)
		var h := size * 0.5
		for axis in 3:
			var one := (axis + 1) % 3
			var two := (axis + 2) % 3
			var along := _grain(axis, size, stuff)
			for side: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = side
				var u := Vector3.ZERO
				u[one] = h[one]
				var v := Vector3.ZERO
				v[two] = h[two] * side
				var c := n * h
				var points: Array[Vector3] = []
				for p: Vector3 in [c - u - v, c - u + v, c + u + v, c + u - v]:
					points.append(at + turn * p)
				face(st, points, color, turn * n, stuff, turn * along)
	if kind != "":
		solid(at, size, kind, turn)

## Which way the texture runs on a side of a box: boards run the long way, except on walls, where they stand up.
func _grain(axis: int, size: Vector3, stuff: int) -> Vector3:
	if axis == 1:
		return Vector3.RIGHT if stuff != Looks.PLANKS or size.x >= size.z else Vector3.BACK
	var flat := 2 if axis == 0 else 0
	if stuff == Looks.PLANKS and (size.y > size[flat] or (size.y > 1.4 and size[flat] > 1.4)):
		return Vector3.UP
	var out := Vector3.ZERO
	out[flat] = 1.0
	return out

## A box with its edges taken off, for things seen close up. Bare metal shows along the edges.
func _eased(at: Vector3, size: Vector3, color: Color, turn: Basis, stuff: int) -> void:
	var st := _tool(at)
	var h := size * 0.5
	var least := minf(size.x, minf(size.y, size.z))
	var cut := minf(least * 0.24, 0.0045 if stuff == Looks.GUNMETAL else 0.016)
	var worn := color.lerp(Color(0.5, 0.5, 0.5), 0.16) * 1.12 if stuff == Looks.GUNMETAL else color
	var u_of := func(axis: int) -> Vector3: return turn * _grain(axis, size, stuff)
	for axis in 3:
		var one := (axis + 1) % 3
		var two := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var u := Vector3.ZERO
			u[one] = h[one] - cut
			var v := Vector3.ZERO
			v[two] = (h[two] - cut) * side
			var c := n * h
			var points: Array[Vector3] = []
			for p: Vector3 in [c - u - v, c - u + v, c + u + v, c + u - v]:
				points.append(at + turn * p)
			face(st, points, color, turn * n, stuff, u_of.call(axis))
			# The four edges that run along this axis.
			for other: float in [-1.0, 1.0]:
				var half := Vector3.ZERO
				half[axis] = h[axis] - cut
				var a := Vector3.ZERO
				a[one] = side * h[one]
				a[two] = other * (h[two] - cut)
				var b := Vector3.ZERO
				b[one] = side * (h[one] - cut)
				b[two] = other * h[two]
				var out := (a + b).normalized()
				out[one] = side
				out[two] = other
				var slope: Array[Vector3] = [a - half, a + half, b + half, b - half]
				if (slope[2] - slope[0]).cross(slope[1] - slope[0]).dot(out) < 0.0:
					slope.reverse()
				var edge: Array[Vector3] = []
				for p in slope:
					edge.append(at + turn * p)
				face(st, edge, worn, turn * out.normalized(), stuff, turn * half.normalized())
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var s := Vector3(x, y, z)
				var three: Array[Vector3] = []
				for axis in 3:
					var p := h - Vector3.ONE * cut
					p[axis] = h[axis]
					three.append(p * s)
				if (three[2] - three[0]).cross(three[1] - three[0]).dot(s) < 0.0:
					three.reverse()
				var tip: Array[Vector3] = []
				for p in three:
					tip.append(at + turn * p)
				face(st, tip, worn, turn * s.normalized(), stuff)

func solid(at: Vector3, size: Vector3, kind: String, turn := Basis.IDENTITY) -> void:
	if not _bodies.has(kind):
		var body := StaticBody3D.new()
		body.name = "Solid_" + kind
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("kind", kind)
		_parent.add_child(body)
		_bodies[kind] = body
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = Transform3D(turn, at)
	_bodies[kind].add_child(node)
	solids.append({ at = at, size = size, turn = turn })

## A tube, cone or drum. `top` is the radius at the far end.
func tube(at: Vector3, radius: float, height: float, color: Color, sides := 8, top := -1.0, turn := Basis.IDENTITY, kind := "", stuff := -1) -> void:
	if stuff < 0:
		stuff = _pick(color, kind)
	var r2 := radius if top < 0.0 else top
	if single or radius < 0.8:
		sides = maxi(sides, 10)
	loft([[Vector3.DOWN * height * 0.5, radius, radius], [Vector3.UP * height * 0.5, r2, r2]], color, stuff, sides, 1.0, Transform3D(turn, at), true)
	if kind != "":
		solid(at, Vector3(radius * 1.8, height, radius * 1.8), kind, turn)

## A smooth body drawn through rings, each [middle, half width, half depth, color?], from the bottom up.
## `square` is 1 for round rings, and less for ones that are closer to a box.
func loft(rings: Array, color: Color, stuff: int, sides := 10, square := 1.0, place := Transform3D.IDENTITY, sharp := false) -> void:
	var st := _tool(place.origin)
	var rows := rings.size()
	var spots: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []
	var around := 0.0
	for ring: Array in rings:
		around = maxf(around, (ring[1] + ring[2]) * PI)
	for r in rows:
		var ring: Array = rings[r]
		var line := PackedVector3Array()
		for i in sides + 1:
			var a := TAU * i / sides
			var c := cos(a)
			var s := sin(a)
			line.append(ring[0] + Vector3(signf(c) * pow(absf(c), square) * ring[1], 0, signf(s) * pow(absf(s), square) * ring[2]))
		spots.append(line)
	for r in rows:
		var below := spots[maxi(r - 1, 0)]
		var above := spots[mini(r + 1, rows - 1)]
		var line := PackedVector3Array()
		for i in sides + 1:
			var rise := above[i] - below[i]
			var round_it := spots[r][(i + 1) % sides] - spots[r][(i - 1 + sides) % sides]
			if round_it.length_squared() < 1e-10:
				round_it = above[(i + 1) % sides] + below[(i + 1) % sides] - above[(i - 1 + sides) % sides] - below[(i - 1 + sides) % sides]
			line.append(rise.cross(round_it).normalized())
		outs.append(line)
	var b := place.basis.orthonormalized()
	var run := 0.0
	for r in rows - 1:
		var next := run + (rings[r + 1][0] as Vector3).distance_to(rings[r][0]) + absf(rings[r + 1][1] - rings[r][1]) * 0.5
		for i in sides:
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var row := r + k.y
				var n := outs[row][i + k.x]
				var tint: Color = rings[row][3] if rings[row].size() > 3 else color
				var u := (spots[row][(i + k.x + 1) % sides] - spots[row][(i + k.x - 1 + sides) % sides])
				u = u.normalized() if u.length_squared() > 1e-10 else Vector3.RIGHT
				corner(st, place * spots[row][i + k.x], b * n, b * u, tint, Vector2(around * (i + k.x) / sides, -(next if k.y == 1 else run)), stuff)
		run = next
	for end in 2:
		var ring: Array = rings[0 if end == 0 else rows - 1]
		if ring[1] < 0.0015:
			continue
		var lid: Array[Vector3] = []
		for i in sides:
			lid.append(place * spots[0 if end == 0 else rows - 1][i if end == 1 else sides - 1 - i])
		face(st, lid, ring[3] if ring.size() > 3 else color, b * (Vector3.DOWN if end == 0 else Vector3.UP), stuff, b * Vector3.RIGHT)

## The triangle of wall under a sloping roof. `wide` runs along X.
func gable(at: Vector3, wide: float, tall: float, thick: float, color: Color, turn: Basis, stuff := Looks.PLASTER) -> void:
	var st := _tool(at)
	for side: float in [-1.0, 1.0]:
		var z := side * thick / 2
		var points: Array[Vector3] = [at + turn * Vector3(-wide / 2, 0, z), at + turn * Vector3(0, tall, z), at + turn * Vector3(wide / 2, 0, z)]
		if side < 0.0:
			points.reverse()
		face(st, points, color, turn * Vector3(0, 0, side), stuff, turn * (Vector3.UP if stuff == Looks.PLANKS else Vector3.RIGHT))

## A pine one unit tall: a trunk with boughs cut out of a picture. A dead one only has bare branches.
## Ten rows of boughs or fewer make a simpler one, for far away.
func tree(rng: RandomNumberGenerator, color: Color, dead := false, rows := 19) -> void:
	var bark := Color(0.2, 0.17, 0.145)
	var lean := Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03))
	var on := func(up: float) -> Vector3: return Vector3.UP * up + lean * up
	loft([[on.call(-0.03), 0.024, 0.024], [on.call(0.04), 0.017, 0.017], [on.call(0.45), 0.011, 0.011], [on.call(0.97), 0.0015, 0.0015]], bark, Looks.BARK, 6 if rows > 10 else 4)
	for i in 26 if dead else (7 if rows > 10 else 0):
		var up := rng.randf_range(0.18, 0.93) if dead else rng.randf_range(0.14, 0.34)
		var length := (1.05 - up) * rng.randf_range(0.1, 0.26) if dead else rng.randf_range(0.03, 0.1)
		var a := i * 2.4
		var way := Vector3(cos(a), rng.randf_range(-0.25, 0.3), sin(a)).normalized()
		loft([[Vector3.ZERO, 0.0035, 0.0035], [Vector3.UP * length, 0.0007, 0.0007]], bark * 0.9, Looks.BARK, 3, 1.0, Transform3D(Basis(Quaternion(Vector3.UP, way)), on.call(up)))
	if dead:
		return
	var st := _tool(Vector3.ZERO)
	for row in rows:
		var t := pow(float(row) / (rows - 1), 0.9)
		var up := lerpf(0.27, 0.96, t)
		var around := roundi(lerpf(8.0, 4.0, t))
		for i in around:
			var a := TAU * (i + rng.randf_range(-0.25, 0.25)) / around + row * 1.9
			var length := (lerpf(0.23, 0.045, t) + 0.015) * rng.randf_range(0.75, 1.2) * (0.75 if row == 0 else 1.0)
			var wide := length * 0.36 + 0.012
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-out.z, 0, out.x) * wide
			var root: Vector3 = on.call(up + rng.randf_range(-0.02, 0.02))
			var droop := lerpf(0.42, -0.35, t) * length
			var mid := root + out * length * 0.55 + Vector3.DOWN * droop * 0.35
			var tip := root + out * length + Vector3.DOWN * droop
			side = side.rotated(out, rng.randf_range(-0.5, 0.5))
			var tint := color * rng.randf_range(0.75, 1.15)
			var spots := [[root, 0.0, 0.3], [mid, 0.55, 0.75], [tip, 1.0, 1.05]]
			if rows <= 10:
				spots.remove_at(1)
			for k in spots.size() - 1:
				var one: Array = spots[k]
				var two: Array = spots[k + 1]
				for q: Array in [[one, -1.0], [one, 1.0], [two, 1.0], [one, -1.0], [two, 1.0], [two, -1.0]]:
					var c := tint * float(q[0][2])
					c.a = 1.0
					corner(st, q[0][0] + side * q[1], (out * 0.75 + Vector3.UP * 0.7).normalized(), out, c, Vector2(q[0][1], 0.5 + q[1] * 0.5), -1)

## A low tangle of needles and twigs, about a metre across.
func shrub(rng: RandomNumberGenerator) -> void:
	var st := _tool(Vector3.ZERO)
	for i in 16:
		var a := i * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		var rise := rng.randf_range(0.35, 1.25)
		var way := (out + Vector3.UP * rise).normalized()
		var length := rng.randf_range(0.6, 0.95)
		var side := Vector3(-out.z, 0, out.x).rotated(way, rng.randf_range(-0.6, 0.6)) * length * 0.3
		var root := out * 0.06
		var tip := root + way * length + Vector3.DOWN * 0.12
		var tint := Color(1.25, 1.02, 0.72) * rng.randf_range(0.6, 0.95)
		for q: Array in [[root, 0.0, -1.0, 0.45], [root, 0.0, 1.0, 0.45], [tip, 1.0, 1.0, 1.0], [root, 0.0, -1.0, 0.45], [tip, 1.0, 1.0, 1.0], [tip, 1.0, -1.0, 1.0]]:
			corner(st, q[0] + side * q[2], (out * 0.5 + Vector3.UP).normalized(), out, tint * q[3], Vector2(q[1], 0.5 + q[2] * 0.5), -1)

func rock(at: Vector3, size: Vector3, color: Color, collide := true) -> void:
	var spin := Basis.from_euler(Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2)))
	var st := _tool(at)
	var lumps := FastNoiseLite.new()
	lumps.seed = _rng.randi()
	lumps.frequency = 0.9
	var spot := func(i: int, j: int) -> Vector3:
		var a := TAU * (i % 9) / 9.0
		var tilt := PI * j / 6.0
		var d := Vector3(sin(tilt) * cos(a), cos(tilt), sin(tilt) * sin(a))
		return at + Vector3.UP * size.y * 0.28 + spin * (d * (0.56 + lumps.get_noise_3dv(d) * 0.3) * size)
	for j in 6:
		for i in 9:
			for three: Array in [[spot.call(i, j), spot.call(i, j + 1), spot.call(i + 1, j + 1)], [spot.call(i, j), spot.call(i + 1, j + 1), spot.call(i + 1, j)]]:
				var points: Array[Vector3] = [three[0], three[2], three[1]]
				if points[0].distance_squared_to(points[1]) + points[1].distance_squared_to(points[2]) > 1e-6 and (points[2] - points[0]).cross(points[1] - points[0]).length_squared() > 1e-9:
					face(st, points, color, Vector3.ZERO, Looks.PAVING)
	if collide:
		solid(at + Vector3.UP * size.y * 0.3, size * Vector3(0.8, 1.0, 0.8), "concrete", Basis(Vector3.UP, spin.get_euler().y))

func mesh() -> ArrayMesh:
	for key: Vector2i in _tools:
		return _tools[key].mesh()
	return null

func finish(material: Material) -> void:
	for key: Vector2i in _tools:
		var node := MeshInstance3D.new()
		node.mesh = _tools[key].mesh()
		node.material_override = material
		_parent.add_child(node)
