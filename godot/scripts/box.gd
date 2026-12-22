class_name Box
extends Node3D
## Something to search: a crate, a locker, a safe, or a pile of dropped things. The front faces +Z.

## Size, how it opens ("lid", "door", "drawer" or "none"), and its main color.
const SHAPES := {
	crate = { size = Vector3(0.95, 0.55, 0.6), opens = "lid", color = Color(0.3, 0.33, 0.21) },
	toolbox = { size = Vector3(0.52, 0.26, 0.26), opens = "lid", color = Color(0.45, 0.14, 0.1) },
	medbox = { size = Vector3(0.46, 0.26, 0.3), opens = "lid", color = Color(0.62, 0.6, 0.53) },
	drawers = { size = Vector3(0.8, 0.85, 0.46), opens = "drawer", color = Color(0.44, 0.36, 0.26) },
	guncase = { size = Vector3(1.25, 0.2, 0.42), opens = "lid", color = Color(0.14, 0.145, 0.15) },
	gearbox = { size = Vector3(0.72, 1.85, 0.5), opens = "door", color = Color(0.25, 0.33, 0.34) },
	fridge = { size = Vector3(0.7, 1.6, 0.6), opens = "door", color = Color(0.62, 0.62, 0.58) },
	computer = { size = Vector3(0.24, 0.46, 0.46), opens = "door", color = Color(0.17, 0.175, 0.18) },
	vault = { size = Vector3(0.5, 0.42, 0.42), opens = "door", color = Color(0.3, 0.31, 0.32) },
	safe = { size = Vector3(0.7, 0.9, 0.6), opens = "door", color = Color(0.2, 0.22, 0.21) },
	pile = { size = Vector3(0.5, 0.2, 0.4), opens = "none", color = Color(0.31, 0.29, 0.21) },
}

var type := "crate"
## What is inside, once somebody has looked.
var loot := {}
## 0 is shut and 1 is wide open. It eases toward `wanted`.
var wanted := 0.0
var _open := 0.0
var _lid: Node3D
var _hinge := Vector3.ZERO

static func title(kind: String) -> String:
	return "Dropped things" if kind == "pile" else Data.all.containers[kind].name

func _init(kind: String, at: Vector3, turn: float) -> void:
	type = kind
	position = at
	rotation.y = turn
	var s: Vector3 = SHAPES[kind].size
	var c: Color = SHAPES[kind].color
	add_child(Models._part("box_" + kind, func(b: Blocks) -> void: _shell(b, kind, s, c), 0.85))
	if SHAPES[kind].opens == "none":
		return
	_lid = Models._part("lid_" + kind, func(b: Blocks) -> void: _front(b, kind, s, c), 0.85)
	match SHAPES[kind].opens:
		"lid":
			_hinge = Vector3(0, s.y, -s.z / 2)
		"door":
			_hinge = Vector3(-s.x / 2, 0, s.z / 2)
		"drawer":
			_hinge = Vector3(0, s.y * 0.72, s.z / 2)
	_lid.position = _hinge
	add_child(_lid)
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		part.visibility_range_end = 75.0

## An open box with thin walls, so there is something to reach into.
static func _shell(b: Blocks, kind: String, s: Vector3, c: Color) -> void:
	var dark := c * 0.35
	var t := 0.03
	match SHAPES[kind].opens:
		"none":
			b.box(Vector3(0, 0.08, 0), Vector3(0.46, 0.16, 0.34), c, "", Basis(Vector3.UP, 0.3))
			b.box(Vector3(0.16, 0.15, 0.06), Vector3(0.22, 0.12, 0.2), c * 1.25, "", Basis(Vector3.UP, -0.5))
			b.box(Vector3(-0.14, 0.17, -0.04), Vector3(0.16, 0.08, 0.14), Color(0.4, 0.37, 0.3), "", Basis(Vector3.UP, 0.8))
		"lid":
			b.box(Vector3(0, t / 2, 0), Vector3(s.x, t, s.z), dark)
			for side: float in [-1.0, 1.0]:
				b.box(Vector3(side * (s.x - t) / 2, s.y / 2, 0), Vector3(t, s.y, s.z), c)
				b.box(Vector3(0, s.y / 2, side * (s.z - t) / 2), Vector3(s.x, s.y, t), c * 0.95)
				b.box(Vector3(side * s.x * 0.34, s.y * 0.45, s.z / 2 + 0.006), Vector3(0.05, s.y * 0.85, 0.016), c * 0.7)
			b.box(Vector3(0, s.y * 0.35, 0), Vector3(s.x * 0.85, s.y * 0.5, s.z * 0.8), Color(0.25, 0.23, 0.18))
			if kind == "crate":
				b.box(Vector3(0, s.y * 0.5, s.z / 2 + 0.004), Vector3(0.3, 0.12, 0.01), Color(0.6, 0.58, 0.45))
		"drawer":
			b.box(Vector3(0, s.y / 2, -0.02), Vector3(s.x, s.y, s.z - 0.04), c)
			b.box(Vector3(0, s.y + 0.015, 0), Vector3(s.x + 0.05, 0.03, s.z + 0.04), c * 1.2)
			for i in 2:
				b.box(Vector3(0, s.y * (0.16 + i * 0.28), s.z / 2 - 0.01), Vector3(s.x * 0.9, s.y * 0.24, 0.03), c * 1.15)
				b.box(Vector3(0, s.y * (0.16 + i * 0.28), s.z / 2 + 0.015), Vector3(0.14, 0.02, 0.02), Models.METAL_LIGHT)
		"door":
			b.box(Vector3(0, s.y / 2, -s.z / 2 + t / 2), Vector3(s.x, s.y, t), dark)
			for side: float in [-1.0, 1.0]:
				b.box(Vector3(side * (s.x - t) / 2, s.y / 2, 0), Vector3(t, s.y, s.z), c)
				b.box(Vector3(0, s.y / 2 + side * (s.y - t) / 2, 0), Vector3(s.x, t, s.z), c)
			for i in 3 if s.y > 0.8 else 1:
				b.box(Vector3(0, s.y * (0.28 + i * 0.24), -0.02), Vector3(s.x - 0.06, 0.02, s.z - 0.08), c * 0.7)
				b.box(Vector3(0.05, s.y * (0.28 + i * 0.24) + 0.06, -0.06), Vector3(s.x * 0.5, 0.1, s.z * 0.4), Color(0.33, 0.29, 0.2))

## The part that moves, drawn around its hinge.
static func _front(b: Blocks, kind: String, s: Vector3, c: Color) -> void:
	match SHAPES[kind].opens:
		"lid":
			b.box(Vector3(0, 0.025, s.z / 2), Vector3(s.x + 0.02, 0.05, s.z + 0.02), c * 1.15)
			for side: float in [-1.0, 1.0]:
				b.box(Vector3(side * s.x * 0.34, 0.0, s.z + 0.014), Vector3(0.05, 0.07, 0.018), Models.METAL_LIGHT)
			if kind in ["toolbox", "guncase"]:
				b.box(Vector3(0, 0.07, s.z / 2), Vector3(0.2, 0.03, 0.03), Models.METAL)
			if kind == "medbox":
				b.box(Vector3(0, 0.052, s.z / 2), Vector3(0.17, 0.006, 0.05), Color(0.6, 0.1, 0.08))
				b.box(Vector3(0, 0.052, s.z / 2), Vector3(0.05, 0.006, 0.17), Color(0.6, 0.1, 0.08))
		"drawer":
			b.box(Vector3(0, 0, 0.0), Vector3(s.x * 0.9, s.y * 0.24, 0.03), c * 1.2)
			b.box(Vector3(0, 0, 0.025), Vector3(0.14, 0.02, 0.02), Models.METAL_LIGHT)
			b.box(Vector3(0, -s.y * 0.09, -0.18), Vector3(s.x * 0.84, 0.02, 0.36), c * 0.6)
			for side: float in [-1.0, 1.0]:
				b.box(Vector3(side * s.x * 0.41, -0.02, -0.18), Vector3(0.02, s.y * 0.16, 0.36), c * 0.8)
		"door":
			b.box(Vector3(s.x / 2, s.y / 2, 0.02), Vector3(s.x, s.y, 0.04), c * 1.1)
			match kind:
				"safe", "vault":
					b.tube(Vector3(s.x * 0.6, s.y * 0.55, 0.055), 0.05, 0.04, Models.METAL_LIGHT, 10, -1.0, Basis(Vector3.RIGHT, PI / 2))
					b.box(Vector3(s.x * 0.82, s.y * 0.55, 0.06), Vector3(0.03, 0.14, 0.03), Models.METAL_LIGHT)
				"gearbox":
					for i in 4:
						b.box(Vector3(s.x / 2, s.y * 0.82 + i * 0.045, 0.042), Vector3(s.x * 0.5, 0.012, 0.006), c * 0.4)
					b.box(Vector3(s.x * 0.86, s.y * 0.5, 0.05), Vector3(0.03, 0.14, 0.03), Models.METAL_LIGHT)
				"computer":
					b.box(Vector3(s.x / 2, s.y * 0.85, 0.042), Vector3(s.x * 0.7, 0.05, 0.006), c * 1.8)
					b.box(Vector3(s.x * 0.8, s.y * 0.7, 0.043), Vector3(0.016, 0.016, 0.006), Color(0.3, 0.9, 0.4))
				_:
					b.box(Vector3(s.x * 0.88, s.y * 0.6, 0.06), Vector3(0.03, 0.34, 0.04), Models.METAL_LIGHT)

func _process(dt: float) -> void:
	if _lid == null or is_equal_approx(_open, wanted):
		return
	_open = move_toward(_open, wanted, dt * 2.6)
	var k := smoothstep(0.0, 1.0, _open)
	match SHAPES[type].opens:
		"lid":
			_lid.rotation.x = -1.75 * k
		"door":
			_lid.rotation.y = -1.9 * k
		"drawer":
			_lid.position.z = _hinge.z + 0.32 * k

func shut() -> void:
	wanted = 0.0

## Where hands go. See Enemy.search_spots.
func search_spots() -> Dictionary:
	var s: Vector3 = SHAPES[type].size
	var t := global_transform
	var right: Array
	var left: Array
	match SHAPES[type].opens:
		"none":
			right = [Vector3(0.1, 0.12, 0.05), Vector3(-0.1, 0.12, 0.08), Vector3(0.02, 0.12, 0)]
			left = [Vector3(-0.2, 0.2, 0.1), Vector3(-0.22, 0.2, 0.12)]
		"lid":
			right = [Vector3(s.x * 0.2, s.y * 0.7, 0.03), Vector3(-s.x * 0.12, s.y * 0.65, 0.02), Vector3(s.x * 0.08, s.y * 0.7, 0.04)]
			left = [Vector3(-s.x * 0.3, s.y + 0.03, s.z / 2), Vector3(-s.x * 0.3, s.y + minf(s.z * 0.85, 0.4), -s.z * 0.45)]
		"drawer":
			right = [Vector3(0.14, s.y * 0.72, s.z / 2 + 0.14), Vector3(-0.1, s.y * 0.72, s.z / 2 + 0.16), Vector3(0.06, s.y * 0.72, s.z / 2 + 0.14)]
			left = [Vector3(-0.06, s.y * 0.72, s.z / 2 + 0.04), Vector3(-0.2, s.y * 0.78, s.z / 2 + 0.34)]
		_:
			var high := minf(s.y * 0.62, 1.0)
			right = [Vector3(0.06, high, 0.0), Vector3(-0.08, high * 0.72, 0.04), Vector3(0.05, high * 0.9, 0.02)]
			left = [Vector3(s.x * 0.38, high, s.z / 2 + 0.07), Vector3(-s.x * 0.5 - 0.1, high, s.z / 2 + minf(s.x * 0.8, 0.45))]
	return { look = t * Vector3(0, minf(s.y * 0.62, 0.95), s.z * 0.45), right = right.map(func(p: Vector3) -> Vector3: return t * p), left = left.map(func(p: Vector3) -> Vector3: return t * p) }

func nudge(_much: float) -> void:
	pass
