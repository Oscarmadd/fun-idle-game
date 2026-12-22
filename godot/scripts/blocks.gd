class_name Blocks
## Builds low-poly scenery out of flat-shaded shapes. Everything ends up in a
## few big meshes, one for each patch of ground, so it is cheap to draw.

const PATCH := 24.0

var solids: Array[Dictionary] = []
var _tools := {}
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

func _tool(at: Vector3) -> SurfaceTool:
	var key := Vector2i.ZERO if single else Vector2i(floori(at.x / PATCH), floori(at.z / PATCH))
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = st
	return _tools[key]

func face(st: SurfaceTool, points: Array[Vector3], color: Color, normal := Vector3.ZERO) -> void:
	var n := normal
	if n == Vector3.ZERO:
		n = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	var shade := _rng.randf_range(0.94, 1.04)
	var c := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
	for i in range(1, points.size() - 1):
		for p: Vector3 in [points[0], points[i], points[i + 1]]:
			st.set_color(c)
			st.set_normal(n)
			st.add_vertex(p)

## `kind` is what it is made of, which decides the sparks and sounds. Leave it empty for no collision.
func box(at: Vector3, size: Vector3, color: Color, kind := "", turn := Basis.IDENTITY) -> void:
	if watched:
		drawn.append({ at = at, size = size, turn = turn })
	var st := _tool(at)
	var h := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3] * side
			var c := n * h
			var points: Array[Vector3] = []
			for p: Vector3 in [c - u - v, c - u + v, c + u + v, c + u - v]:
				points.append(at + turn * p)
			face(st, points, color, turn * n)
	if kind != "":
		solid(at, size, kind, turn)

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
func tube(at: Vector3, radius: float, height: float, color: Color, sides := 8, top := -1.0, turn := Basis.IDENTITY, kind := "") -> void:
	var st := _tool(at)
	var r2 := radius if top < 0.0 else top
	var lower: Array[Vector3] = []
	var upper: Array[Vector3] = []
	for i in sides:
		var a := TAU * i / sides
		var d := Vector3(cos(a), 0, sin(a))
		lower.append(at + turn * (d * radius + Vector3.DOWN * height * 0.5))
		upper.append(at + turn * (d * r2 + Vector3.UP * height * 0.5))
	for i in sides:
		var j := (i + 1) % sides
		if r2 > 0.001:
			face(st, [lower[i], lower[j], upper[j], upper[i]], color)
		else:
			face(st, [lower[i], lower[j], upper[i]], color)
	if r2 > 0.001:
		face(st, upper, color, turn * Vector3.UP)
	lower.reverse()
	face(st, lower, color, turn * Vector3.DOWN)
	if kind != "":
		solid(at, Vector3(radius * 1.8, height, radius * 1.8), kind, turn)

## The triangle of wall under a sloping roof. `wide` runs along X.
func gable(at: Vector3, wide: float, tall: float, thick: float, color: Color, turn: Basis) -> void:
	var st := _tool(at)
	for side: float in [-1.0, 1.0]:
		var z := side * thick / 2
		var points: Array[Vector3] = [at + turn * Vector3(-wide / 2, 0, z), at + turn * Vector3(0, tall, z), at + turn * Vector3(wide / 2, 0, z)]
		if side < 0.0:
			points.reverse()
		face(st, points, color)

## An upright pine, in jagged layers.
func pine(at: Vector3, tall: float, color: Color) -> void:
	tube(at + Vector3.UP * tall * 0.15, tall * 0.028, tall * 0.34, Color(0.2, 0.16, 0.13), 5)
	var layers := 4
	for i in layers:
		var f := float(i) / layers
		var spin := Basis(Vector3.UP, i * 1.3).rotated(Vector3.RIGHT, _rng.randf_range(-0.05, 0.05))
		var c := color.lerp(color * 1.35, f)
		tube(at + Vector3.UP * tall * (0.33 + f * 0.62), tall * (0.21 - f * 0.13), tall * 0.34, c, 7, 0.0, spin)

func rock(at: Vector3, size: Vector3, color: Color, collide := true) -> void:
	var spin := Basis.from_euler(Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2)))
	tube(at + Vector3.UP * size.y * 0.3, 0.5, 1.0, color, 6, 0.3, spin * Basis.from_scale(size))
	if collide:
		solid(at + Vector3.UP * size.y * 0.3, size * Vector3(0.8, 1.0, 0.8), "concrete", Basis(Vector3.UP, spin.get_euler().y))

func mesh() -> ArrayMesh:
	for key: Vector2i in _tools:
		return _tools[key].commit()
	return null

func finish(material: Material) -> void:
	for key: Vector2i in _tools:
		var node := MeshInstance3D.new()
		node.mesh = _tools[key].commit()
		node.material_override = material
		_parent.add_child(node)
