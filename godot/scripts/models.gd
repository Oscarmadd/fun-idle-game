class_name Models
## Guns and people, built from the same flat shapes as the world.

const METAL := Color(0.2, 0.205, 0.215)
const METAL_LIGHT := Color(0.3, 0.31, 0.32)
const GRIP := Color(0.33, 0.295, 0.235)

static var _cache := {}

static func _part(key: String, make: Callable, rough := 0.9, rim := 0.0) -> MeshInstance3D:
	if not _cache.has(key):
		var b := Blocks.new()
		b.single = true
		make.call(b)
		_cache[key] = b.mesh()
	var node := MeshInstance3D.new()
	node.mesh = _cache[key]
	node.material_override = Looks.grunge(0.0, rough, rim)
	return node

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

## One stretch of an arm or leg. It hangs down from its joint along -Y.
static func limb(key: String, length: float, thick: float, color: Color, extra := Callable()) -> MeshInstance3D:
	return _part(key, func(b: Blocks) -> void:
		b.box(_v(0, -length / 2, 0), _v(thick, length + thick * 0.35, thick * 1.08), color)
		if extra.is_valid():
			extra.call(b)
	, 0.9, 0.3)

static func part(key: String, make: Callable) -> MeshInstance3D:
	return _part(key, make, 0.9, 0.3)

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
