class_name Models
## Guns and people, built from the same flat shapes as the world.

const METAL := Color(0.205, 0.207, 0.21)
const METAL_LIGHT := Color(0.285, 0.288, 0.29)
## A light edge that keeps people from melting into the background.
const RIM := 0.3
const GRIP := Color(0.3, 0.285, 0.245)

static var _cache := {}

static func _part(key: String, make: Callable, cover := -1, rim := 0.0) -> MeshInstance3D:
	if not _cache.has(key):
		var b := Blocks.new()
		b.single = true
		b.cover = cover
		make.call(b)
		_cache[key] = b.mesh()
	var node := MeshInstance3D.new()
	node.mesh = _cache[key]
	node.material_override = Looks.grunge(0.0, rim, 0.55)
	return node

## A shape made from a free model, saved in models/. Where each came from is in models/SOURCES.md.
static func found(name: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh: ArrayMesh = load("res://models/%s.res" % name)
	node.mesh = mesh
	for i in mesh.get_surface_count():
		var what := mesh.surface_get_name(i)
		node.set_surface_override_material(i, Looks.grunge(0.0, 0.0, 0.55) if what == "glove" else Looks.real(what, 0.34 if what == "skin" else 0.34))
	return node

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

## One stretch of an arm or leg. It hangs down from its joint along -Y.
static func limb(key: String, length: float, thick: float, color: Color, extra := Callable(), sides := 10) -> MeshInstance3D:
	return _part(key, func(b: Blocks) -> void:
		# Fuller near the top, with a few folds where the cloth bunches at the joint.
		var r := thick * 0.5
		b.loft([[_v(0, -length - r * 0.4, 0), r * 0.7, r * 0.72, color * 0.85], [_v(0, -length + r * 0.6, 0), r * 0.9, r * 0.95], [_v(0, -length * 0.8, 0), r * 0.86, r * 0.92, color * 0.9], [_v(0, -length * 0.7, 0), r * 0.98, r * 1.05],
			[_v(0, -length * 0.35, 0), r * 1.08, r * 1.16], [_v(0, -length * 0.14, 0), r * 1.03, r * 1.1, color * 0.92], [_v(0, r * 0.1, 0), r * 1.06, r * 1.1], [_v(0, r * 0.8, 0), r * 0.6, r * 0.62], [_v(0, r * 0.95, 0), 0.001, 0.001]], color, Looks.CLOTH, sides)
		if extra.is_valid():
			extra.call(b)
	, Looks.CLOTH, RIM)

static func part(key: String, make: Callable) -> MeshInstance3D:
	return _part(key, make, Looks.CLOTH, RIM)

## Points a node's -Y axis along `along`, with its front roughly toward `front`.
static func hang(along: Vector3, front: Vector3) -> Basis:
	var y := -along.normalized()
	var x := y.cross(-front).normalized() if absf(y.dot(front.normalized())) < 0.98 else y.cross(Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))

## Bends a two-part limb so its end reaches `goal`, with the joint pushed toward `pole`.
static func reach(upper: Node3D, lower: Node3D, l1: float, l2: float, from: Vector3, goal: Vector3, pole: Vector3) -> void:
	var d := goal - from
	var far := clampf(d.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.002)
	var dir := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var a := acos(clampf((l1 * l1 + far * far - l2 * l2) / (2.0 * l1 * far), -1.0, 1.0))
	var out := pole - dir * pole.dot(dir)
	out = out.normalized() if out.length() > 0.001 else dir.cross(Vector3.RIGHT).normalized()
	var joint := from + dir * cos(a) * l1 + out * sin(a) * l1
	var end := from + dir * far
	upper.global_transform = Transform3D(hang(joint - from, out), from)
	lower.global_transform = Transform3D(hang(end - joint, out), joint)
