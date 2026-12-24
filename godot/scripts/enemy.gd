class_name Enemy
extends CharacterBody3D
## One armed stranger: what they notice, what they do about it, and how they move.

enum { PATROL, SEARCH, FIGHT, DEAD }

const THIGH := 0.46
const SHIN := 0.46
const ARM := 0.31

var game: Node
var kind := "scav"
var info: Dictionary
## The gun they carry, how it handles for them, and where its parts are.
var gun: Dictionary
var stats: Dictionary
var spec: Dictionary
var state := PATROL
var body := Body.new()
var route: Array = []
## Rises while they can see you. At 1 they are sure.
var notice := 0.0
var sees := false
## Takes you for one of their own, on a drifter run, until you prove otherwise.
var calm := false
## What they had on them, laid out once they are dead.
var loot := {}
var searched := 0.0

var _space: PhysicsDirectSpaceState3D
var _stop := 0
var _path := PackedVector3Array()
var _step := 0
var _wait := 0.0
var _look_wait := 0.0
## Where they believe you are. It is only true while they can see you.
var _last_seen := Vector3.ZERO
## Which way you were going when they lost you.
var _last_way := Vector3.ZERO
var _since_seen := 99.0
var _react := 0.0
var _left := 0
var _cool := 0.0
var _settled := 0.0
var _mag := 30
var _busy := 0.0
var _plan := 0.0
var _duck := false
## What they are up to while they can't see you: hold, spray, flank or patch. Empty until they have made up their mind.
var _mood := ""
var _mood_left := 0.0
var _patched := false
## Places still to be looked at, the next one first.
var _spots: Array[Vector3] = []
var _looks := 0
## Stays on edge for a while after a fight.
var _wary := 0.0
## How far their gun is any good, in meters.
var _range := 30.0
var _speed := 0.0
var _facing := 0.0
var _hurt := 0.0
var _drip := 0.0

var _hips := Node3D.new()
var _torso: Node3D
var _head: Node3D
var _gun: Node3D
var _flash: MeshInstance3D
var _limbs: Array[Node3D] = []
var _boxes: Array[Area3D] = []
var _collider := CollisionShape3D.new()
var _stride := 0.0
var _low := 0.0
var _raise := 0.0
var _pitch := 0.0
var _kick := 0.0
## Knocked back by a hit, springing upright again.
var _jolt := Vector3.ZERO
var _doll: Ragdoll
var _doll_from := PackedVector3Array()
var _mag_part: Node3D
## Where they are drawn: smoothed between physics steps.
var _at := Vector3.ZERO
var _was := Vector3.ZERO

func setup(from: Node, post: Dictionary) -> void:
	game = from
	kind = post.kind
	info = Data.all.enemies[kind]
	calm = from.raid.scav and kind == "scav"
	var wears: Dictionary = Tune.WEARS[kind]
	body = Body.new(wears.armor.pick_random(), wears.helmet.pick_random(), maxf(1.0, info.hp / 100.0))
	var weapon: String = info.guns.pick_random()
	gun = Data.make(weapon, Data.random_mods(0.1 if kind == "scav" else 0.25, weapon))
	if gun.id == "longbow":
		gun.mods.sight = "scope8"
	stats = Tune.handling(Data.gun_stats(gun))
	spec = Guns.spec(gun.id)
	_mag = stats.mag
	_range = float(Data.all.guns[gun.id].range) * Tune.WORKS_TO
	route = post.route
	position = route[0]
	_at = position
	_was = position
	_facing = randf() * TAU
	_wait = randf_range(1.0, 5.0)

func _ready() -> void:
	_space = get_world_3d().direct_space_state
	collision_layer = 4
	collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	_collider.shape = capsule
	_collider.position.y = 0.87
	add_child(_collider)
	_build()

# ---- Body -----------------------------------------------------------------

func _build() -> void:
	# Three kinds of drifter, then one look for everybody with a job.
	var look: int = randi() % 3 if kind == "scav" else 2 + ["deserter", "guard", "rival", "crew", "boss", "butcher", "vesna", "heron", "harbor"].find(kind) + 1
	var tough := look >= 3
	var coat: Color = [Color(0.27, 0.23, 0.17), Color(0.21, 0.24, 0.26), Color(0.31, 0.27, 0.23), Color(0.235, 0.265, 0.18), Color(0.2, 0.23, 0.27), Color(0.13, 0.135, 0.14),
		Color(0.29, 0.26, 0.2), Color(0.16, 0.17, 0.2), Color(0.34, 0.31, 0.28), Color(0.36, 0.34, 0.31), Color(0.25, 0.28, 0.24), Color(0.12, 0.15, 0.22)][look]
	var trousers: Color = [Color(0.18, 0.18, 0.17), Color(0.23, 0.20, 0.15), Color(0.17, 0.19, 0.22), Color(0.2, 0.22, 0.155), Color(0.16, 0.18, 0.21), Color(0.16, 0.16, 0.15),
		Color(0.14, 0.14, 0.14), Color(0.13, 0.14, 0.17), Color(0.2, 0.14, 0.11), Color(0.21, 0.23, 0.27), Color(0.2, 0.2, 0.17), Color(0.13, 0.13, 0.15)][look]
	var skin := Color(0.56, 0.46, 0.39)
	var rig := Color(0.17, 0.165, 0.13)
	add_child(_hips)
	var plain := look < 3
	_torso = Models.part("torso%d%s" % [look, body.armor], func(b: Blocks) -> void:
		b.loft([[_at_y(-0.12), 0.1, 0.09], [_at_y(-0.07), 0.165, 0.105], [_at_y(0.02), 0.168, 0.112], [_at_y(0.08), 0.158, 0.108]], trousers, Looks.CLOTH, 12, 0.85)
		b.loft([[_at_y(0.055), 0.168, 0.118], [_at_y(0.105), 0.168, 0.118]], rig * 0.7, Looks.CLOTH, 12, 0.85, Transform3D.IDENTITY, true)
		# The coat hangs over the belt and hitches at the waist, and the shoulders slope.
		var low := -0.03 if plain else 0.06
		b.loft([[_at_y(low), 0.186, 0.135], [_at_y(low + 0.07), 0.178, 0.128, coat * 0.92], [_at_y(0.2), 0.168, 0.122], [_at_y(0.235), 0.178, 0.13, coat * 0.88], [_at_y(0.34), 0.198, 0.138], [_at_y(0.44), 0.208, 0.132], [_at_y(0.5), 0.186, 0.112], [_at_y(0.545), 0.105, 0.085], [_at_y(0.57), 0.07, 0.07]], coat, Looks.CLOTH, 14, 0.82)
		# Collar
		b.loft([[Vector3(0, 0.525, 0.005), 0.095, 0.088], [Vector3(0, 0.6, 0.015), 0.084, 0.084]], coat * 0.8, Looks.CLOTH, 12)
		_armor(b, body.armor)
		if plain:
			if body.armor == "":
				b.box(Vector3(0.0, 0.28, -0.129), Vector3(0.022, 0.42, 0.014), coat * 0.55, "", Basis(Vector3.RIGHT, -0.03))
				for s: float in [-1.0, 1.0]:
					b.box(Vector3(s * 0.095, 0.4, -0.13), Vector3(0.09, 0.1, 0.02), coat * 0.86, "", Basis(Vector3.UP, -s * 0.3))
					b.box(Vector3(s * 0.1, 0.13, -0.128), Vector3(0.1, 0.11, 0.022), coat * 0.86, "", Basis(Vector3.UP, -s * 0.25))
				b.box(Vector3(0.0, 0.31, 0), Vector3(0.042, 0.5, 0.285), rig * 1.1, "", Basis(Vector3.BACK, 0.62))
			b.box(Vector3(-0.185, 0.06, 0.03), Vector3(0.09, 0.17, 0.18), rig * 1.2)
			if look == 0:
				_pack(b, Color(0.25, 0.2, 0.15), 0.9)
		else:
			_pack(b, coat * 0.75, 0.8)
			_marks(b, kind))
	_hips.add_child(_torso)
	_head = Models.part("head%d%s" % [look, body.helmet], func(b: Blocks) -> void:
		b.loft([[Vector3(0, -0.07, 0.018), 0.062, 0.064], [Vector3(0, 0.05, 0.012), 0.055, 0.06]], skin * 0.82, Looks.SKIN, 10)
		_face(b, skin)
		if look >= 3:
			# A scarf or mask pulled up over the nose.
			var dark := Color(0.13, 0.14, 0.12)
			b.loft([[Vector3(0, -0.035, 0.01), 0.08, 0.085], [Vector3(0, 0.02, -0.004), 0.077, 0.094], [Vector3(0, 0.07, -0.011), 0.08, 0.103], [Vector3(0, 0.108, -0.013), 0.081, 0.101]], dark, Looks.CLOTH, 14, 0.95)
		elif look == 1:
			# Balaclava, open at the eyes.
			var wool := Color(0.13, 0.14, 0.15)
			b.loft([[Vector3(0, -0.05, 0.015), 0.078, 0.08], [Vector3(0, 0.02, -0.002), 0.075, 0.092], [Vector3(0, 0.07, -0.009), 0.08, 0.102], [Vector3(0, 0.12, -0.009), 0.082, 0.099]], wool, Looks.CLOTH, 14, 0.95)
			b.loft([[Vector3(0, 0.165, 0.003), 0.086, 0.101], [Vector3(0, 0.215, 0.007), 0.08, 0.095], [Vector3(0, 0.25, 0.01), 0.048, 0.058], [Vector3(0, 0.258, 0.01), 0.001, 0.001]], wool, Looks.CLOTH, 14)
			b.box(Vector3(0, 0.143, 0.055), Vector3(0.15, 0.06, 0.09), wool)
		else:
			# Stubble or a beard
			b.loft([[Vector3(0, -0.012, -0.018), 0.05, 0.065], [Vector3(0, 0.03, -0.014), 0.071, 0.087], [Vector3(0, 0.07, -0.004), 0.0765, 0.0885]], Color(0.17, 0.13, 0.1) if look == 2 else skin * 0.62, Looks.CLOTH, 14, 0.95)
		if look >= 3 and body.helmet == "":
			# Cropped hair
			var hair: Color = [Color(0.12, 0.1, 0.085), Color(0.2, 0.19, 0.18), Color(0.17, 0.12, 0.08)][look % 3]
			b.loft([[Vector3(0, 0.13, 0.028), 0.077, 0.076], [Vector3(0, 0.18, 0.018), 0.08, 0.092], [Vector3(0, 0.215, 0.01), 0.076, 0.094], [Vector3(0, 0.244, 0.01), 0.05, 0.062], [Vector3(0, 0.254, 0.01), 0.001, 0.001]], hair, Looks.CLOTH, 14)
		if body.helmet != "":
			_helmet(b, body.helmet)
		elif look == 0:
			# A knitted cap
			var wool := Color(0.19, 0.16, 0.145)
			b.loft([[Vector3(0, 0.15, 0.006), 0.087, 0.101, wool * 0.8], [Vector3(0, 0.192, 0.006), 0.089, 0.103, wool * 0.8], [Vector3(0, 0.194, 0.006), 0.084, 0.098], [Vector3(0, 0.235, 0.01), 0.074, 0.088], [Vector3(0, 0.265, 0.014), 0.04, 0.05], [Vector3(0, 0.272, 0.014), 0.001, 0.001]], wool, Looks.CLOTH, 14)
		elif look == 2:
			# A flat cap
			var c := Color(0.21, 0.215, 0.165)
			b.loft([[Vector3(0, 0.168, 0.004), 0.085, 0.1], [Vector3(0, 0.215, 0.0), 0.092, 0.11], [Vector3(0, 0.24, 0.0), 0.075, 0.09], [Vector3(0, 0.246, 0.0), 0.001, 0.001]], c, Looks.CLOTH, 14)
			b.box(Vector3(0, 0.178, -0.125), Vector3(0.13, 0.012, 0.075), c * 0.8, "", Basis(Vector3.RIGHT, -0.18)))
	_head.position = Vector3(0, 0.6, 0)
	_torso.add_child(_head)
	_gun = Guns.build(gun.id, gun.mods)
	add_child(_gun)
	_mag_part = _gun.get_node("Mag")
	_flash = MeshInstance3D.new()
	_flash.mesh = Looks.fire_shape(0.42, 0.5)
	_flash.material_override = Looks.fire(randi() % 3)
	_flash.position = Vector3(0, Guns.BORE, -Guns.muzzle(gun.id, gun.mods) - 0.03)
	_flash.visible = false
	_gun.add_child(_flash)
	var boot := func(b: Blocks) -> void:
		var leather := Color(0.13, 0.115, 0.1)
		b.loft([[_at_y(-SHIN - 0.04), 0.052, 0.062], [_at_y(-SHIN + 0.05), 0.053, 0.06], [_at_y(-SHIN + 0.13), 0.06, 0.066]], leather, Looks.CLOTH, 10)
		b.loft([[Vector3(0, 0, 0.07), 0.04, 0.03], [Vector3(0, 0.05, 0.075), 0.047, 0.044], [Vector3(0, 0.16, 0.068), 0.052, 0.036], [Vector3(0, 0.23, 0.062), 0.045, 0.026], [Vector3(0, 0.255, 0.06), 0.022, 0.013]], leather, Looks.CLOTH, 10, 0.8, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, -SHIN - 0.092, 0.07)))
		b.box(Vector3(0, -SHIN - 0.056, -0.055), Vector3(0.1, 0.022, 0.262), leather * 0.6)
	var knee := func(b: Blocks) -> void:
		b.loft([[Vector3(0, -THIGH - 0.06, -0.022), 0.05, 0.05], [Vector3(0, -THIGH - 0.01, -0.03), 0.062, 0.062], [Vector3(0, -THIGH + 0.05, -0.026), 0.06, 0.06], [Vector3(0, -THIGH + 0.09, -0.018), 0.05, 0.05]], rig, Looks.CLOTH, 10, 0.75)
	var hand := func(b: Blocks) -> void:
		var glove := Color(0.16, 0.15, 0.13)
		b.loft([[_at_y(-ARM - 0.09), 0.024, 0.034], [_at_y(-ARM - 0.06), 0.036, 0.046], [_at_y(-ARM - 0.02), 0.037, 0.045], [_at_y(-ARM + 0.03), 0.03, 0.032]], glove, Looks.CLOTH, 10, 0.8)
		b.box(Vector3(0, -ARM - 0.03, -0.045), Vector3(0.026, 0.07, 0.03), glove)
	for side in 2:
		_limbs.append(Models.limb("thigh%d" % look, THIGH, 0.15, trousers, knee if tough else Callable()))
		_limbs.append(Models.limb("shin%d" % look, SHIN, 0.12, trousers * 0.92, boot))
	# Every scavenger wears the same green rag on both arms, so they know their own.
	var band := func(b: Blocks) -> void:
		b.loft([[_at_y(-0.18), 0.066, 0.068], [_at_y(-0.13), 0.069, 0.071], [_at_y(-0.08), 0.068, 0.07]], Color(0.23, 0.4, 0.15), Looks.CLOTH, 10)
	for side in 2:
		_limbs.append(Models.limb("arm%d" % look, ARM, 0.115, coat, band if plain else Callable()))
		_limbs.append(Models.limb("fore%d" % look, ARM, 0.095, coat * 0.95, hand))
	for limb in _limbs:
		add_child(limb)
	_hitbox(_head, "head", Vector3(0.2, 0.27, 0.24), Vector3(0, 0.15, 0))
	_hitbox(_torso, "chest", Vector3(0.42, 0.29, 0.3), Vector3(0, 0.415, 0))
	_hitbox(_torso, "stomach", Vector3(0.38, 0.35, 0.28), Vector3(0, 0.09, 0))
	for side in 2:
		var end := "_l" if side == 0 else "_r"
		for i in 2:
			_hitbox(_limbs[side * 2 + i], "leg" + end, Vector3(0.17, 0.48, 0.19), Vector3(0, -0.23, 0))
			_hitbox(_limbs[4 + side * 2 + i], "arm" + end, Vector3(0.12, 0.33, 0.12), Vector3(0, -0.16, 0))

static func _at_y(y: float) -> Vector3:
	return Vector3(0, y, 0)

## Brow, eyes, nose, cheeks and jaw.
static func _face(b: Blocks, skin: Color) -> void:
	b.loft([[Vector3(0, -0.008, -0.022), 0.034, 0.042, skin * 0.9], [Vector3(0, 0.018, -0.014), 0.058, 0.077, skin * 0.93], [Vector3(0, 0.06, -0.004), 0.071, 0.088], [Vector3(0, 0.105, 0.0), 0.076, 0.092], [Vector3(0, 0.14, 0.002), 0.075, 0.087, skin * 0.9],
		[Vector3(0, 0.165, 0.003), 0.077, 0.094], [Vector3(0, 0.205, 0.006), 0.074, 0.09], [Vector3(0, 0.236, 0.008), 0.05, 0.063], [Vector3(0, 0.246, 0.008), 0.001, 0.001]], skin, Looks.SKIN, 16, 0.94)
	b.loft([[Vector3(0, 0.078, -0.098), 0.0155, 0.017], [Vector3(0, 0.1, -0.092), 0.011, 0.015], [Vector3(0, 0.14, -0.084), 0.007, 0.007]], skin * 0.97, Looks.SKIN, 8)
	for s: float in [-1.0, 1.0]:
		# Sunken sockets, and an ear.
		b.loft([[Vector3(s * 0.031, 0.128, -0.077), 0.012, 0.01], [Vector3(s * 0.031, 0.138, -0.0785), 0.019, 0.0105], [Vector3(s * 0.031, 0.148, -0.077), 0.013, 0.01]], Color(0.09, 0.07, 0.06), Looks.SKIN, 8)
		b.box(Vector3(s * 0.032, 0.157, -0.084), Vector3(0.036, 0.008, 0.012), skin * 0.35)
		b.box(Vector3(s * 0.078, 0.11, 0.012), Vector3(0.012, 0.05, 0.03), skin * 0.92)
	b.box(Vector3(0, 0.048, -0.0895), Vector3(0.042, 0.006, 0.008), skin * 0.5)

static func _pack(b: Blocks, c: Color, size: float) -> void:
	b.loft([[Vector3(0, 0.13, 0.19), 0.13 * size, 0.06], [Vector3(0, 0.17, 0.2), 0.16 * size, 0.09], [Vector3(0, 0.34, 0.2), 0.165 * size, 0.095], [Vector3(0, 0.46, 0.185), 0.15 * size, 0.07], [Vector3(0, 0.5, 0.17), 0.1 * size, 0.03]], c, Looks.CLOTH, 12, 0.6)
	b.box(Vector3(0, 0.23, 0.285), Vector3(0.2 * size, 0.13, 0.05), c * 0.88)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * 0.105, 0.36, -0.142), Vector3(0.035, 0.28, 0.014), c * 0.75, "", Basis(Vector3.RIGHT, 0.04))
		b.box(Vector3(s * 0.11, 0.518, 0.02), Vector3(0.036, 0.022, 0.25), c * 0.75)

## What tells the named ones apart: a warden's sash, a bloody apron, a red cross, a cape.
static func _marks(b: Blocks, who: String) -> void:
	match who:
		"boss":
			b.box(Vector3(0, 0.3, 0), Vector3(0.06, 0.55, 0.37), Color(0.42, 0.34, 0.16), "", Basis(Vector3.BACK, 0.6))
		"butcher":
			b.loft([[Vector3(0, -0.2, -0.02), 0.19, 0.16], [Vector3(0, 0.1, -0.03), 0.186, 0.152], [Vector3(0, 0.42, -0.04), 0.13, 0.15]], Color(0.31, 0.13, 0.1), Looks.PAINT, 14, 0.8)
		"vesna":
			b.box(Vector3(0, 0.36, -0.2), Vector3(0.05, 0.16, 0.02), Color(0.45, 0.1, 0.08))
			b.box(Vector3(0, 0.36, -0.2), Vector3(0.16, 0.05, 0.02), Color(0.45, 0.1, 0.08))
		"harbor":
			for x: float in [-0.08, 0.08]:
				for y: float in [0.2, 0.32, 0.44]:
					b.box(Vector3(x, y, -0.18), Vector3(0.028, 0.028, 0.02), Color(0.5, 0.42, 0.2))
		"heron":
			b.loft([[Vector3(0, -0.2, 0.1), 0.24, 0.17], [Vector3(0, 0.2, 0.09), 0.21, 0.2], [Vector3(0, 0.5, 0.04), 0.19, 0.15], [Vector3(0, 0.58, 0.02), 0.1, 0.1]], Color(0.24, 0.255, 0.2), Looks.CLOTH, 14, 0.9)

## Each class of armor has its own shape and color, so you can tell what you are up against.
static func _armor(b: Blocks, id: String) -> void:
	match id:
		"vest2":
			var c := Color(0.14, 0.155, 0.19)
			b.loft([[_at_y(0.12), 0.186, 0.142], [_at_y(0.2), 0.186, 0.142], [_at_y(0.36), 0.207, 0.152], [_at_y(0.45), 0.196, 0.146], [_at_y(0.5), 0.13, 0.125]], c, Looks.CLOTH, 14, 0.75)
			for s: float in [-1.0, 1.0]:
				b.box(Vector3(s * 0.12, 0.512, 0), Vector3(0.07, 0.03, 0.24), c * 1.15)
				b.box(Vector3(s * 0.19, 0.24, 0), Vector3(0.02, 0.05, 0.16), c * 1.35)
			b.box(Vector3(0.07, 0.4, -0.156), Vector3(0.09, 0.05, 0.012), c * 1.3)
		"plate3":
			var c := Color(0.36, 0.31, 0.22)
			b.loft([[_at_y(0.14), 0.186, 0.14], [_at_y(0.28), 0.197, 0.147], [_at_y(0.36), 0.2, 0.145]], c * 0.85, Looks.CLOTH, 14, 0.75)
			for s: float in [-1.0, 1.0]:
				b.box(Vector3(0, 0.34, s * 0.158), Vector3(0.265, 0.3, 0.045), c, "", Basis(Vector3.RIGHT, s * 0.05))
				b.box(Vector3(s * 0.11, 0.505, 0), Vector3(0.055, 0.03, 0.3), c * 0.8)
			for i in 3:
				b.box(Vector3(-0.09 + i * 0.09, 0.24, -0.198), Vector3(0.078, 0.15, 0.036), c * (0.86 + 0.06 * (i % 2)))
				b.box(Vector3(-0.09 + i * 0.09, 0.325, -0.198), Vector3(0.055, 0.04, 0.024), Color(0.1, 0.1, 0.1), "", Basis.IDENTITY, Looks.STEEL)
			b.box(Vector3(0.06, 0.43, -0.185), Vector3(0.09, 0.045, 0.014), c * 1.2)
			b.box(Vector3(0.17, 0.43, 0.1), Vector3(0.05, 0.13, 0.05), Color(0.08, 0.08, 0.08))
			b.tube(Vector3(0.17, 0.56, 0.1), 0.006, 0.16, Color(0.06, 0.06, 0.06), 6)
		"heavy4", "fort5":
			var c := Color(0.21, 0.22, 0.2) if id == "heavy4" else Color(0.125, 0.125, 0.135)
			b.loft([[_at_y(0.07), 0.198, 0.158], [_at_y(0.2), 0.2, 0.162], [_at_y(0.36), 0.216, 0.17], [_at_y(0.46), 0.205, 0.16], [_at_y(0.52), 0.13, 0.13]], c, Looks.CLOTH, 14, 0.72)
			b.box(Vector3(0, 0.35, -0.178), Vector3(0.29, 0.28, 0.045), c * 1.25, "", Basis(Vector3.RIGHT, -0.04))
			for i in 3:
				b.box(Vector3(-0.09 + i * 0.09, 0.24, -0.212), Vector3(0.078, 0.14, 0.04), c * 1.05)
			# Collar, shoulders and groin
			b.loft([[_at_y(0.5), 0.13, 0.13], [Vector3(0, 0.6, 0.01), 0.122, 0.122], [Vector3(0, 0.605, 0.01), 0.105, 0.105]], c * 1.12, Looks.CLOTH, 14)
			b.box(Vector3(0, 0.01, -0.135), Vector3(0.2, 0.2, 0.035), c * 0.9, "", Basis(Vector3.RIGHT, -0.08))
			for s: float in [-1.0, 1.0]:
				b.loft([[Vector3(s * 0.235, 0.36, 0), 0.068, 0.086], [Vector3(s * 0.235, 0.45, 0), 0.07, 0.09], [Vector3(s * 0.21, 0.515, 0), 0.045, 0.07]], c * 1.12, Looks.CLOTH, 10, 0.8)
			if id == "fort5":
				b.loft([[_at_y(0.52), 0.15, 0.15], [Vector3(0, 0.65, 0.01), 0.14, 0.14], [Vector3(0, 0.655, 0.01), 0.12, 0.12]], c * 1.35, Looks.CLOTH, 14)
				b.box(Vector3(0, -0.07, -0.14), Vector3(0.28, 0.26, 0.05), c * 1.25, "", Basis(Vector3.RIGHT, -0.08))

static func _helmet(b: Blocks, id: String) -> void:
	var c: Color = { cap2 = Color(0.17, 0.185, 0.21), helm3 = Color(0.35, 0.31, 0.22), helm4 = Color(0.21, 0.22, 0.2) }[id]
	b.loft([[Vector3(0, 0.163, 0.006), 0.102, 0.122, c * 0.8], [Vector3(0, 0.178, 0.006), 0.104, 0.124], [Vector3(0, 0.225, 0.008), 0.099, 0.117], [Vector3(0, 0.266, 0.01), 0.074, 0.088], [Vector3(0, 0.288, 0.01), 0.035, 0.042], [Vector3(0, 0.292, 0.01), 0.001, 0.001]], c, Looks.PAINT, 16)
	b.box(Vector3(0, 0.09, -0.012), Vector3(0.158, 0.16, 0.012), Color(0.1, 0.1, 0.09))
	if id != "cap2":
		b.loft([[Vector3(0, 0.09, 0.03), 0.093, 0.095, c * 0.85], [Vector3(0, 0.17, 0.02), 0.103, 0.113]], c * 0.95, Looks.PAINT, 16)
		b.box(Vector3(0, 0.225, -0.116), Vector3(0.05, 0.045, 0.022), Color(0.09, 0.09, 0.09), "", Basis(Vector3.RIGHT, -0.3), Looks.STEEL)
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(s * 0.104, 0.185, 0.01), Vector3(0.014, 0.02, 0.12), Color(0.1, 0.1, 0.1), "", Basis.IDENTITY, Looks.STEEL)
	if id == "helm4":
		b.loft([[Vector3(0, 0.055, -0.03), 0.092, 0.11, c * 0.7], [Vector3(0, 0.08, -0.03), 0.097, 0.118, c * 0.7], [Vector3(0, 0.082, -0.03), 0.096, 0.117], [Vector3(0, 0.17, -0.022), 0.1, 0.112]], Color(0.085, 0.1, 0.11), Looks.GUNMETAL, 16)

func _hitbox(on: Node3D, part: String, size: Vector3, at: Vector3) -> void:
	var area := Area3D.new()
	area.collision_layer = 8
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("enemy", self)
	area.set_meta("part", part)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	area.position = at
	on.add_child(area)
	_boxes.append(area)

func arm_boxes() -> Array[RID]:
	var out: Array[RID] = []
	for a in _boxes:
		if a.get_meta("part").begins_with("arm"):
			out.append(a.get_rid())
	return out

func eyes() -> Vector3:
	return global_position + Vector3.UP * lerpf(1.62, 1.08, _low)

# ---- Noticing -------------------------------------------------------------

func _clear(from: Vector3, to: Vector3) -> bool:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()

## Somewhere near `at`: nobody knows exactly where a sound came from.
static func _guess(at: Vector3, off: float) -> Vector3:
	var o := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * off
	return at + Vector3(o.x, 0, o.y)

func _notice(dt: float) -> void:
	var p: Player = game.player
	sees = false
	_wary = maxf(0.0, _wary - dt)
	if calm:
		return
	var shown := false
	if p.active and p.health > 0.0:
		var to := p.eye() - eyes()
		var d := to.length()
		var bearing := atan2(-to.x, -to.z)
		var off := absf(angle_difference(_facing, bearing))
		var on_you := state == FIGHT and _since_seen < 0.7
		var cone := deg_to_rad(115.0 if on_you else 68.0)
		var reach: float = info.view / 330.0 * Tune.SIGHT * game.view
		if d < reach and (off < cone or d < 2.5):
			var body_shows := _clear(eyes(), p.chest())
			shown = body_shows or _clear(eyes(), p.eye())
			if shown:
				var rate: float = lerpf(5.0, 0.55, clampf(d / reach, 0.0, 1.0)) * p.fx.get("spotting", 1.0)
				if p.crouched:
					rate *= 0.55
				if Vector2(p.velocity.x, p.velocity.z).length() < 0.5:
					rate *= 0.75
				if off > deg_to_rad(35.0):
					rate *= 0.5
				if not body_shows:
					# A head in a window, or round a corner.
					rate *= 0.5
				if on_you:
					rate *= 6.0
				elif state != PATROL:
					# Quick to spot you where they expect you, slow anywhere else.
					var believed := _last_seen - eyes()
					var astray := absf(angle_difference(bearing, atan2(-believed.x, -believed.z)))
					rate *= lerpf(2.4, 0.5, clampf(astray / deg_to_rad(30.0), 0.0, 1.0))
				elif _wary > 0.0:
					rate *= 1.4
				if p.lit():
					rate *= 1.5
				notice = minf(1.0, notice + rate * dt)
				sees = notice >= 1.0
				if notice > 0.35 and not sees and state != FIGHT:
					_facing = lerp_angle(_facing, bearing, 0.25)
					_wait = maxf(_wait, 0.8)
	if not shown:
		# Out of sight, they soon stop knowing.
		notice = move_toward(notice, 0.0, dt * (0.25 if state == PATROL or _since_seen < 0.4 else 0.9))
	if not sees:
		_since_seen += dt
		return
	if state != FIGHT:
		_react = float(info.react) * randf_range(0.8, 1.25)
		_settled = 0.0
		state = FIGHT
		_path.clear()
		_plan = 0.6
		game.call_help(self, p.global_position)
	elif _since_seen > 1.2:
		# There you are again. It takes a moment to bring the gun round.
		_react = float(info.react) * randf_range(0.6, 1.0)
		_settled = 0.0
		_path.clear()
		_plan = 0.8
	_last_seen = p.global_position
	_last_way = Vector3(p.velocity.x, 0, p.velocity.z)
	_since_seen = 0.0
	_mood = ""

## Someone fired, ran past or shouted at `where`. They only get a rough idea of the place.
func hear(where: Vector3, sure: bool) -> void:
	if state == DEAD or calm or (state == FIGHT and _since_seen < 0.7):
		return
	var far := global_position.distance_to(where)
	where = _guess(where, 0.5 + far * Tune.EARS)
	if state == FIGHT or (state == SEARCH and sure):
		# Already after you: now they have something newer to go by.
		if sure and where.distance_to(_last_seen) > 3.0:
			_last_seen = where
			_last_way = Vector3.ZERO
			if state == SEARCH:
				_spots.clear()
				_search()
			else:
				_turn_to(where)
		return
	_last_seen = where
	_last_way = Vector3.ZERO
	var close := far < Tune.HEAR_HELP
	if sure and game.hunters() < Tune.HUNTERS and (close or game.clock - game.answered > Tune.ANSWER):
		if not close:
			game.answered = game.clock
		_search()
		_busy = randf_range(0.3, 1.1)
	else:
		# Too many already went. Turn to face it and hold.
		_wait = maxf(_wait, randf_range(4.0, 8.0))
		_path.clear()
	_turn_to(where)

func _turn_to(where: Vector3) -> void:
	_facing = atan2(-(where.x - global_position.x), -(where.z - global_position.z))

## Takes a round and returns what it did.
func hit(part: String, damage: float, pen: float, along: Vector3) -> Dictionary:
	if state == DEAD:
		return { dealt = 0.0, stopped = false, broke = "", dead = false }
	for e: Enemy in game.enemies:
		if calm and e.global_position.distance_to(global_position) < 26.0 and e != self:
			e.calm = false
	calm = false
	var out := body.hit(part, damage, pen)
	_hurt = 0.5 if out.stopped else 1.0
	_settled = 0.0
	var push := along * global_basis
	var hard := (0.5 if part in ["chest", "stomach", "head"] else 0.35) * (0.6 if out.stopped else 1.0)
	_jolt += Vector3(push.z * hard, randf_range(-0.35, 0.35), -push.x * hard)
	if part == "head":
		# Rung like a bell, even through a helmet.
		_react = maxf(_react, 0.8)
	if out.dead:
		_die(along, part)
		return out
	if _since_seen > 0.7:
		# Hit from somewhere: they know the direction, not the spot, and get out of the way first.
		var from: Vector3 = game.player.global_position
		_last_seen = _guess(from, global_position.distance_to(from) * Tune.EARS)
		_last_way = Vector3.ZERO
		notice = maxf(notice, 0.4)
		_turn_to(_last_seen)
		_mood = ""
		_mood_left = 0.0
		if state != FIGHT:
			_react = maxf(_react, float(info.react) * 0.7)
			game.call_help(self, _last_seen)
			_take_cover()
		state = FIGHT
	_plan = minf(_plan, 0.15)
	return out

func _die(along: Vector3, part: String) -> void:
	state = DEAD
	collision_layer = 0
	_collider.disabled = true
	for a in _boxes:
		a.collision_layer = 0
	_flash.visible = false
	var points := PackedVector3Array()
	points.resize(13)
	for side in 2:
		points[Ragdoll.HIP_L + side] = _limbs[side * 2].global_position
		points[Ragdoll.KNEE_L + side] = _limbs[side * 2 + 1].global_position
		points[Ragdoll.FOOT_L + side] = _limbs[side * 2 + 1].global_transform * Vector3(0, -SHIN, 0)
		points[Ragdoll.SHOULDER_L + side] = _limbs[4 + side * 2].global_position
		points[Ragdoll.ELBOW_L + side] = _limbs[5 + side * 2].global_position
		points[Ragdoll.HAND_L + side] = _limbs[5 + side * 2].global_transform * Vector3(0, -ARM, 0)
	points[Ragdoll.HEAD] = _head.global_transform * Vector3(0, 0.12, 0)
	_doll = Ragdoll.new(points, velocity, 1.0 if part == "head" else randf_range(0.0, 0.5))
	_doll_from = points
	var flat := Vector3(along.x, along.y * 0.3, along.z).normalized()
	var spin := randf_range(-1.0, 1.0)
	if part == "head":
		_doll.push(Ragdoll.HEAD, flat * 4.4)
		_doll.push(Ragdoll.SHOULDER_L, flat * 2.0)
		_doll.push(Ragdoll.SHOULDER_R, flat * 1.6)
	elif part.begins_with("leg"):
		_doll.push(Ragdoll.KNEE_L, flat * 3.0)
		_doll.push(Ragdoll.KNEE_R, flat * 3.0)
	else:
		_doll.push(Ragdoll.SHOULDER_L, flat * (3.2 + spin))
		_doll.push(Ragdoll.SHOULDER_R, flat * (3.2 - spin))
		_doll.push(Ragdoll.HEAD, flat * 2.6)
		_doll.push(Ragdoll.HIP_L, flat * 0.8)
		_doll.push(Ragdoll.HIP_R, flat * 0.8)
	_mag_part.visible = true
	_mag_part.position = Vector3.ZERO
	var worn := []
	for pair: Array in [[body.armor, body.armor_left], [body.helmet, body.helmet_left]]:
		if pair[0] != "" and pair[1] > 0.0:
			var item := Data.make(pair[0])
			item.points = pair[1]
			item.battered = true
			worn.append(item)
	loot = Haul.box(Data.search_body(kind, gun, worn))
	game.fx.drop(_gun, velocity + flat * 0.8 + Vector3(randf_range(-0.6, 0.6), 0.7, randf_range(-0.6, 0.6)))
	game.sfx.at("fall", global_position, -4.0, 3.0)
	game.enemy_died(self)

# ---- Deciding -------------------------------------------------------------

func _go(to: Vector3) -> void:
	_path = game.world.path(global_position, to)
	_step = 0

func _think(dt: float) -> void:
	_wait -= dt
	_busy -= dt
	_speed = 0.0
	match state:
		PATROL:
			_duck = false
			if _wait <= 0.0:
				if _path.is_empty():
					_stop = (_stop + 1) % route.size()
					_go(route[_stop])
				_speed = 1.35
				if _follow(dt):
					_wait = randf_range(2.5, 7.0)
			elif _look_wait < 0.0:
				_look_wait = randf_range(1.2, 3.0)
				_facing += randf_range(-1.1, 1.1)
			_look_wait -= dt
		SEARCH:
			_duck = false
			if _busy > 0.0:
				return
			# At a run to where they think you are, then slowly from one hiding place to the next.
			_speed = 2.9 if _looks == 0 else 1.9
			if _path.is_empty() or _follow(dt):
				_path.clear()
				_speed = 0.0
				_look_wait -= dt
				if _look_wait < 0.0:
					_look_wait = randf_range(0.7, 1.5)
					_facing += randf_range(0.6, 1.7) * (1.0 if randf() < 0.5 else -1.0)
					_looks += 1
					if _looks % 3 == 0:
						if _spots.is_empty():
							_stand_down()
						else:
							_go(_spots.pop_front())
		FIGHT:
			_fight(dt)

## Goes to where they think you are, then through the places near it you could have gone to.
func _search(first := Vector3.INF) -> void:
	state = SEARCH
	_mood = ""
	_looks = 0
	_look_wait = 0.4
	_busy = 0.0
	_spots.clear()
	if first != Vector3.INF:
		_spots.append(_last_seen)
	var near: PackedVector3Array = game.world.cover_near(_last_seen)
	var picked := []
	for i in mini(24, near.size()):
		var c := near[randi() % near.size()]
		var d := c.distance_to(_last_seen)
		if d < 4.0 or d > 17.0:
			continue
		# Sooner the way you were heading.
		picked.append([d - (c - _last_seen).normalized().dot(_last_way) * 3.0, c])
	picked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for pair: Array in picked:
		if _spots.size() < 4 and _spots.all(func(o: Vector3) -> bool: return o.distance_to(pair[1]) > 4.0):
			_spots.append(pair[1])
	_go(_last_seen if first == Vector3.INF else first)

func _stand_down() -> void:
	state = PATROL
	_mood = ""
	_path.clear()
	_wait = randf_range(1.0, 4.0)
	_wary = 90.0

func _fight(dt: float) -> void:
	_plan -= dt
	_react -= dt
	_cool -= dt
	if info.get("mends", 0) > 0 and _since_seen > 4.0 and body.health() < 90.0:
		body.mend(info.mends * dt)
	if _busy > 0.0 and _mag == 0:
		if _busy < 0.1:
			_mag = stats.mag
		_duck = true
		return
	if sees or _since_seen < 0.7:
		_in_sight(dt)
	else:
		_out_of_sight(dt)

func _in_sight(dt: float) -> void:
	_settled += dt
	_turn_to(_last_seen)
	if not _path.is_empty():
		_speed = 3.3
		_duck = false
		if _follow(dt):
			_plan = randf_range(1.5, 3.2)
		_turn_to(_last_seen)
	if _react <= 0.0 and sees:
		_shoot(game.player.chest() if _clear(eyes(), game.player.chest()) else game.player.eye())
	if _plan > 0.0 or not _path.is_empty():
		return
	_plan = randf_range(2.6, 5.0)
	var far := global_position.distance_to(_last_seen)
	var bold := _bold()
	if far > _range * 1.4:
		# Too far for this gun: get closer or get out of sight.
		bold = maxf(bold, 0.35)
	if body.health() < 45.0:
		_take_cover()
	elif far > 7.0 and randf() < bold:
		# From cover to cover rather than straight at you, unless they are the kind that charges.
		if info.get("rush", 0.0) > 0.5 or not _take_cover(far - 4.0):
			_go(_last_seen)
	elif randf() < 0.65:
		_take_cover()
	else:
		_duck = randf() < 0.5

func _bold() -> float:
	return info.get("rush", { scav = 0.12, deserter = 0.25, guard = 0.25, rival = 0.4, crew = 0.35 }.get(kind, 0.3))

## They lost you. They act on where they last saw you, which you may have left long ago.
func _out_of_sight(dt: float) -> void:
	_settled = 0.0
	_mood_left -= dt
	if not _path.is_empty():
		_speed = 3.3
		_duck = false
		_follow(dt)
		return
	_turn_to(_last_seen)
	if _mood == "":
		_make_up_mind()
	match _mood:
		"spray":
			# Keeps your head down, or whoever's head they think it is.
			_duck = false
			if _react <= 0.0:
				_shoot(_last_seen + Vector3(randf_range(-0.7, 0.7), randf_range(0.7, 1.6), randf_range(-0.7, 0.7)), 1.5)
		"patch":
			_duck = true
			if _mood_left <= 0.0:
				_patched = true
				body.bleeding = 0
				body.mend(35.0)
		"hold":
			# Watches the spot, up and down behind whatever is in front.
			_duck = fmod(_mood_left, 3.4) > 2.0
	if _mood_left > 0.0:
		return
	if _mood in ["spray", "patch"]:
		_mood = "hold"
		_mood_left = randf_range(2.5, 6.0)
	elif game.hunters() <= Tune.HUNTERS or _since_seen > 25.0:
		if randf() < 0.45 and _way_round() != Vector3.INF:
			_search(_way_round())
		else:
			_search()
	else:
		_mood_left = randf_range(3.0, 6.0)

func _make_up_mind() -> void:
	var far := global_position.distance_to(_last_seen)
	if body.health() < 45.0 and not _patched:
		_mood = "patch"
		_mood_left = 4.5
		_take_cover()
	elif stats.mag >= 15 and _mag > 6 and far < _range * 1.3 and _since_seen < 3.0 and randf() < 0.4:
		_mood = "spray"
		_mood_left = randf_range(1.2, 2.4)
	elif randf() < _bold():
		_mood = "hold"
		_mood_left = 0.4
	else:
		_mood = "hold"
		_mood_left = randf_range(3.5, 9.0)
		if randf() < 0.5:
			_take_cover()

## A spot well to one side of where they think you are.
func _way_round() -> Vector3:
	var to := _last_seen - global_position
	to.y = 0
	if to.length() < 9.0:
		return Vector3.INF
	var side := to.normalized().cross(Vector3.UP) * (1.0 if get_index() % 2 == 0 else -1.0)
	var at := _last_seen - to.normalized() * 3.0 + side * minf(12.0, to.length() * 0.5)
	return at if game.world.is_open(at) else Vector3.INF

## Heads for something to hide behind, nearer to you than `within` if that is given. False if there is nothing.
func _take_cover(within := INF) -> bool:
	var threat := _last_seen + Vector3.UP * 1.6
	var best := Vector3.INF
	var score := 1e9
	var spots: PackedVector3Array = game.world.cover_near(global_position)
	for i in mini(26, spots.size()):
		var c := spots[randi() % spots.size()]
		var d := c.distance_to(global_position)
		var gap := c.distance_to(threat)
		if d > 14.0 or d < 1.0 or gap < 6.0 or gap > within:
			continue
		# Hidden when crouched, able to shoot when standing.
		if _clear(threat, c + Vector3.UP * 0.8) or not _clear(threat, c + Vector3.UP * 1.6):
			continue
		var s := d + absf(gap - clampf(_range * 0.6, 8.0, 30.0)) * 0.4
		if s < score:
			score = s
			best = c
	if best != Vector3.INF:
		_go(best)
		return true
	if within == INF:
		_go(global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)))
	return false

## Walks the path. True once it is finished.
func _follow(dt: float) -> bool:
	if _step >= _path.size():
		_path.clear()
		return true
	var to := _path[_step] - global_position
	to.y = 0
	if to.length() < 0.35:
		_step += 1
		return false
	var way := to.normalized()
	# Step around friends.
	for e: Enemy in game.enemies:
		if e != self and e.state != DEAD:
			var gap := global_position - e.global_position
			if gap.length() < 0.9 and gap.length() > 0.01:
				way += gap.normalized() * 0.6
	_facing = lerp_angle(_facing, atan2(-to.x, -to.z), minf(1.0, dt * 8.0))
	# Bad legs, or heavy armor
	velocity = way.normalized() * _speed * [1.0, 0.6, 0.35][body.lost("leg")] * (Body.ARMORS[body.armor].slow if body.armor != "" else 1.0)
	return false

## `wide` is for shots at a place rather than at a person.
func _shoot(goal: Vector3, wide := 0.0) -> void:
	if _cool > 0.0 or absf(angle_difference(rotation.y, _facing)) > 0.35:
		return
	# How far this is for the gun they carry: 1 is as far as it is any good.
	var far := global_position.distance_to(goal) / _range
	if _left <= 0:
		_left = maxi(1, stats.burst + (randi_range(-1, 2) if stats.burst > 1 else 0))
		if far > 1.0:
			_left = ceili(_left * 0.5)
		_cool = randf_range(0.45, 1.1) * (1.0 + 0.5 * clampf(far - 0.5, 0.0, 2.0))
		return
	_left -= 1
	_mag -= 1
	_cool = 1.15 / stats.rate
	if _mag <= 0:
		_mag = 0
		_busy = 2.6
	_kick = 1.0
	_flash_time = 0.0 if Guns.quiet(gun.id, gun.mods) else 0.045
	_flash.rotation.z = randf() * TAU
	# They start wide, then settle, and moving targets are harder. Past what the gun is good for they mostly miss.
	var p: Player = game.player
	var spread: float = info.shake * Tune.SHAKE + stats.aim_spread + 2.8 * exp(-_settled * 1.3 / (1.0 + 0.6 * far)) + p.velocity.length() * 0.22 + _hurt * 1.5 + (1.2 if _speed > 0.0 else 0.0) + 1.5 * body.lost("arm")
	spread = spread * (0.85 + Tune.FAR_SHAKE * far + 0.9 * pow(maxf(0.0, far - 1.0), 1.2)) + wide
	var from := eyes() + Vector3.DOWN * 0.12
	var along := (goal - from).normalized()
	var x := along.cross(Vector3.UP).normalized()
	var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * deg_to_rad(spread)
	along = (along + x * off.x + x.cross(along) * off.y).normalized()
	var lines: Array[Vector3] = []
	for i in stats.pellets:
		var o := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * deg_to_rad(stats.pattern)
		lines.append((along + x * o.x + x.cross(along) * o.y).normalized())
	game.enemy_shot(self, from, lines, _flash.global_position)

var _flash_time := 0.0
var _doze := 0

# ---- Moving ---------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if state == DEAD:
		if not _doll.done:
			_doll_from = _doll.points.duplicate()
			_doll.step(_space)
			# Keep the searchable spot under the body.
			global_position = Vector3(_doll.points[0].x, 0, _doll.points[0].z)
		return
	_was = global_position
	# Far off and unaware: think now and then, in bigger steps.
	if state == PATROL and notice <= 0.0 and global_position.distance_to(game.player.global_position) > Tune.DOZE:
		_doze += 1
		if _doze % 6 != get_index() % 6:
			return
		dt *= 6.0
	_hurt = maxf(0.0, _hurt - dt * 1.6)
	if body.bleeding > 0 and game.running:
		body.bleed(dt)
		_drip -= dt * body.bleeding
		if _drip < 0.0:
			_drip = randf_range(0.5, 1.0)
			game.fx.drip(global_position + Vector3(randf_range(-0.1, 0.1), 0.8, randf_range(-0.1, 0.1)))
		if body.dead():
			_die(velocity * 0.1 + Vector3.DOWN * 0.1, "stomach")
			return
	velocity = Vector3.ZERO
	if game.running:
		_notice(dt)
		_think(dt)
	if velocity != Vector3.ZERO:
		if dt > 0.05:
			global_position += velocity * dt
			_was = global_position
		else:
			move_and_slide()
		global_position.y = 0.0
		var before := _stride
		_stride += velocity.length() * dt * 1.75
		if floori(_stride / PI) != floori(before / PI) and global_position.distance_to(game.player.global_position) < 26.0:
			var ground := "step_hard%d" if game.world.is_hard(global_position) else "step_dirt%d"
			game.sfx.at(ground % (randi() % 3), global_position, -5.0 if _speed > 2.0 else -11.0, 2.5)

func _process(dt: float) -> void:
	var part_way := Engine.get_physics_interpolation_fraction()
	if state == DEAD:
		if not _doll.done:
			_flop(part_way)
		return
	_at = _was.lerp(global_position, part_way)
	var away := global_position.distance_to(game.player.global_position)
	visible = away < 150.0 * maxf(1.0, game.player.zoom * 0.7)
	if not visible or (away > Tune.DOZE and state == PATROL and (Engine.get_process_frames() + get_index()) % 4 != 0):
		return
	_jolt = _jolt.lerp(Vector3.ZERO, minf(1.0, dt * 6.0))
	_flash_time -= dt
	_flash.visible = _flash_time > 0.0
	_kick = maxf(0.0, _kick - dt * 10.0)
	rotation.y = lerp_angle(rotation.y, _facing, minf(1.0, dt * 9.0))
	_low = lerpf(_low, 1.0 if _duck else 0.0, minf(1.0, dt * 7.0))
	_raise = lerpf(_raise, 1.0 if state == FIGHT else (0.55 if state == SEARCH else 0.0), minf(1.0, dt * 6.0))
	var goal := 0.0
	if state == FIGHT:
		var to := _last_seen + Vector3.UP * 1.1 - eyes()
		goal = atan2(to.y, Vector2(to.x, to.z).length())
	_pitch = lerpf(_pitch, goal, minf(1.0, dt * 8.0))
	_pose()

## Blends through [time, value] stops, easing in and out of each.
static func keys(t: float, stops: Array) -> Variant:
	if t <= stops[0][0]:
		return stops[0][1]
	for i in range(1, stops.size()):
		if t < stops[i][0]:
			return lerp(stops[i - 1][1], stops[i][1], smoothstep(stops[i - 1][0], stops[i][0], t))
	return stops[-1][1]

func _pose() -> void:
	var going := minf(1.0, velocity.length() / 1.3)
	var fast := clampf(velocity.length() / 3.3, 0.0, 1.0)
	var bounce := absf(sin(_stride)) * 0.03 * going
	var breath := sin(Time.get_ticks_msec() * 0.0017 + get_index()) * 0.006
	var hip := lerpf(0.93, 0.56, _low) - 0.02 * going + bounce - _jolt.length() * 0.09
	var b := global_basis
	var lean := Basis.from_euler(Vector3(-0.1 - 0.18 * _low - 0.12 * fast, 0.3 * _raise, sin(_stride) * (0.03 + 0.12 * body.lost("leg")) * going) + _jolt)
	_hips.global_transform = Transform3D(b * lean, _at + Vector3.UP * hip)
	_head.rotation = Vector3(_pitch * 0.6 + 0.1 * _low, -0.3 * _raise, 0) - _jolt * 0.7
	# The gun: across the chest, or up at the shoulder.
	var rest := Transform3D(Basis.from_euler(Vector3(-0.55, 0.95, 0.1)), Vector3(0.1, 0.27 + breath, -0.24))
	var small: bool = gun.id in Guns.SMALL
	var up := Transform3D(Basis.from_euler(Vector3(_pitch + _jolt.x * 0.6, _jolt.y * 0.5, 0)), Vector3(0.09, lerpf(0.62, 0.56, _low) + breath, (-0.5 if small else -0.34) + _kick * 0.03))
	var hold := rest.interpolate_with(up, _raise)
	var left: Vector3 = spec.hold + Vector3(-0.02, -0.02, 0.0)
	# Out of rounds: tip the gun, swap the magazine and get it back up.
	var swapping := _mag == 0 and _busy > 0.0
	_mag_part.visible = true
	if swapping:
		var t := 2.6 - _busy
		var tip: float = keys(t, [[0.0, 0.0], [0.35, 1.0], [2.1, 1.0], [2.5, 0.0]])
		hold = hold * Transform3D(Basis.from_euler(Vector3(0.35, 0.2, -0.6) * tip), Vector3(0, -0.12, 0.05) * tip)
		var on_mag: Vector3 = spec.mag
		left = keys(t, [[0.1, left], [0.45, on_mag], [0.6, on_mag], [0.95, Vector3(-0.2, -0.45, 0.2)], [1.25, Vector3(-0.2, -0.45, 0.2)], [1.65, on_mag + Vector3(0, -0.08, 0)], [1.8, on_mag], [2.0, on_mag], [2.4, left]])
		_mag_part.visible = t < 1.0 or t > 1.25
		_mag_part.position = left - on_mag if t > 0.6 and t < 1.8 else Vector3.ZERO
	else:
		_mag_part.position = Vector3.ZERO
	var place := Transform3D(b, _hips.global_position) * hold
	_gun.global_transform = place
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var swing := _stride + (0.0 if side == 0 else PI)
		var root := _hips.global_transform * Vector3(s * 0.095, -0.05, 0)
		var foot := b * Vector3(s * (0.12 + 0.05 * _low), 0.09, 0.0)
		foot += b * Vector3(0, maxf(0.0, cos(swing)) * 0.17, sin(swing) * -0.36 - (0.1 * s * _low)) * going
		foot += b * Vector3(0, 0, s * 0.1 * (1.0 - going))
		Models.reach(_limbs[side * 2], _limbs[side * 2 + 1], THIGH, SHIN, root, _at + foot, -b.z + b.x * s * 0.25)
		var shoulder := _torso.global_transform * Vector3(s * 0.235, 0.45, 0)
		var grip := place * (left if side == 0 else Vector3(0.0, -0.08, 0.04))
		Models.reach(_limbs[4 + side * 2], _limbs[5 + side * 2], ARM, ARM, shoulder, grip, b * Vector3(s * 0.7, -1.0, 0.25))

## Draws the falling body from its points.
func _flop(part_way: float) -> void:
	var p := PackedVector3Array()
	for i in _doll.points.size():
		p.append(_doll_from[i].lerp(_doll.points[i], part_way))
	var hips := (p[Ragdoll.HIP_L] + p[Ragdoll.HIP_R]) * 0.5
	var neck := (p[Ragdoll.SHOULDER_L] + p[Ragdoll.SHOULDER_R]) * 0.5
	var y := (neck - hips).normalized()
	var x := p[Ragdoll.SHOULDER_R] - p[Ragdoll.SHOULDER_L] + p[Ragdoll.HIP_R] - p[Ragdoll.HIP_L]
	x = (x - y * x.dot(y)).normalized()
	var b := Basis(x, y, x.cross(y))
	_hips.global_transform = Transform3D(b, hips + y * 0.05)
	var throat := _hips.global_transform * Vector3(0, 0.56, 0)
	var top := (p[Ragdoll.HEAD] - throat).normalized()
	var side_on := (x - top * x.dot(top)).normalized()
	_head.global_transform = Transform3D(Basis(side_on, top, side_on.cross(top)), throat)
	for side in 2:
		_bone(_limbs[side * 2], p[Ragdoll.HIP_L + side], p[Ragdoll.KNEE_L + side], -b.z)
		_bone(_limbs[side * 2 + 1], p[Ragdoll.KNEE_L + side], p[Ragdoll.FOOT_L + side], -b.z)
		_bone(_limbs[4 + side * 2], p[Ragdoll.SHOULDER_L + side], p[Ragdoll.ELBOW_L + side], -b.z)
		_bone(_limbs[5 + side * 2], p[Ragdoll.ELBOW_L + side], p[Ragdoll.HAND_L + side], -b.z)

func _bone(limb: Node3D, from: Vector3, to: Vector3, front: Vector3) -> void:
	limb.global_transform = Transform3D(Models.hang(to - from, front), from)

# ---- Being searched -------------------------------------------------------

## Where to look while the body is being searched.
func look_spot() -> Vector3:
	return _hips.global_transform * Vector3(0, 0.25, 0)

## Rocks a little while someone goes through the pockets.
func nudge(much: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	_torso.rotation = Vector3(sin(t * 5.3) * 0.02, sin(t * 3.7) * 0.05, sin(t * 4.4) * 0.03) * much
