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

## The KR-5 carbine. The barrel points along -Z and the origin is above the grip.
static func carbine(detail := true) -> Node3D:
	var gun := Node3D.new()
	var body := _part("kr5", func(b: Blocks) -> void:
		var tilt := Basis(Vector3.RIGHT, -0.3)
		var along := Basis(Vector3.RIGHT, -PI / 2)
		# Receiver
		b.box(_v(0, 0.03, -0.03), _v(0.044, 0.05, 0.27), METAL_LIGHT)
		b.box(_v(0, -0.008, -0.05), _v(0.04, 0.04, 0.2), METAL)
		b.box(_v(0.0225, 0.034, -0.05), _v(0.002, 0.022, 0.075), Color(0.05, 0.05, 0.05))
		b.box(_v(0.024, 0.02, 0.05), _v(0.006, 0.012, 0.03), METAL)
		b.box(_v(-0.024, 0.0, 0.02), _v(0.006, 0.01, 0.03), METAL)
		b.box(_v(0, -0.03, -0.12), _v(0.036, 0.05, 0.075), METAL)
		# Trigger guard and grip
		b.box(_v(0, -0.056, -0.05), _v(0.012, 0.005, 0.075), METAL)
		b.box(_v(0, -0.038, -0.045), _v(0.006, 0.026, 0.008), METAL_LIGHT)
		b.box(_v(0, -0.075, 0.03), _v(0.03, 0.105, 0.046), GRIP, "", tilt)
		# Handguard with slots
		b.box(_v(0, 0.026, -0.29), _v(0.046, 0.05, 0.25), GRIP)
		b.box(_v(0, 0.026, -0.29), _v(0.052, 0.022, 0.235), GRIP * 0.85)
		for i in 4:
			b.box(_v(0, 0.038, -0.205 - i * 0.055), _v(0.0535, 0.01, 0.032), Color(0.06, 0.06, 0.06))
		b.box(_v(0, -0.004, -0.31), _v(0.028, 0.012, 0.16), GRIP * 0.75)
		# Rail
		b.box(_v(0, 0.06, -0.15), _v(0.02, 0.01, 0.5), METAL)
		for i in 16:
			b.box(_v(0, 0.067, 0.07 - i * 0.03), _v(0.022, 0.006, 0.014), METAL)
		# Barrel, gas tube, muzzle
		b.tube(_v(0, 0.028, -0.48), 0.0095, 0.16, METAL_LIGHT, 8, -1.0, along)
		b.box(_v(0, 0.045, -0.435), _v(0.018, 0.04, 0.03), METAL)
		b.tube(_v(0, 0.028, -0.585), 0.0145, 0.07, METAL, 8, -1.0, along)
		b.box(_v(0, 0.028, -0.59), _v(0.031, 0.008, 0.03), Color(0.04, 0.04, 0.04))
		# Folded front sight
		b.box(_v(0, 0.074, -0.38), _v(0.014, 0.012, 0.045), METAL)
		# Stock
		b.tube(_v(0, 0.025, 0.17), 0.016, 0.16, METAL, 8, -1.0, along)
		b.box(_v(0, 0.018, 0.245), _v(0.034, 0.055, 0.13), GRIP * 0.9)
		b.box(_v(0, -0.02, 0.285), _v(0.032, 0.075, 0.05), GRIP * 0.9)
		b.box(_v(0, -0.004, 0.317), _v(0.036, 0.12, 0.016), Color(0.07, 0.07, 0.07))
		b.box(_v(0, 0.02, 0.2), _v(0.037, 0.05, 0.02), Color(0.24, 0.23, 0.19))
	, 0.55)
	gun.add_child(body)
	var mag := _part("kr5_mag", func(b: Blocks) -> void:
		b.box(_v(0, -0.085, -0.125), _v(0.027, 0.08, 0.06), METAL_LIGHT * 0.9, "", Basis(Vector3.RIGHT, 0.08))
		b.box(_v(0, -0.15, -0.137), _v(0.027, 0.075, 0.06), METAL_LIGHT * 0.9, "", Basis(Vector3.RIGHT, 0.24))
		b.box(_v(0, -0.12, -0.13), _v(0.03, 0.03, 0.062), Color(0.36, 0.33, 0.24), "", Basis(Vector3.RIGHT, 0.16))
		b.box(_v(0, -0.19, -0.146), _v(0.031, 0.012, 0.066), METAL, "", Basis(Vector3.RIGHT, 0.24))
	, 0.55)
	mag.name = "Mag"
	gun.add_child(mag)
	var bolt := _part("kr5_bolt", func(b: Blocks) -> void:
		b.box(_v(-0.03, 0.045, -0.13), _v(0.03, 0.01, 0.014), METAL_LIGHT * 1.3)
	, 0.45)
	bolt.name = "Bolt"
	gun.add_child(bolt)
	if detail:
		var sight := _part("dot_sight", func(b: Blocks) -> void:
			b.box(_v(0, 0.078, -0.06), _v(0.034, 0.016, 0.075), METAL)
			for s: float in [-1.0, 1.0]:
				b.box(_v(s * 0.0225, 0.112, -0.07), _v(0.005, 0.054, 0.04), METAL)
				b.box(_v(s * 0.018, 0.138, -0.07), _v(0.013, 0.006, 0.04), METAL, "", Basis(Vector3.FORWARD, s * 0.7))
			b.box(_v(0, 0.142, -0.07), _v(0.03, 0.005, 0.04), METAL)
			b.box(_v(0, 0.087, -0.07), _v(0.042, 0.006, 0.04), METAL)
			b.box(_v(0.028, 0.1, -0.065), _v(0.012, 0.016, 0.018), METAL_LIGHT)
		, 0.55)
		gun.add_child(sight)
	return gun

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
