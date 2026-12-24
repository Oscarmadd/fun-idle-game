class_name Guns
## Every gun, seen up close and in other people's hands. Barrels point along -Z and the origin is above the grip.

const METAL := Models.METAL
const LIGHT := Models.METAL_LIGHT
const TAN := Models.GRIP
const BLACK := Color(0.06, 0.06, 0.06)
const WALNUT := Color(0.29, 0.235, 0.18)
const OLIVE := Color(0.21, 0.225, 0.165)
const BORE := 0.028

## `sight` is the height you aim along with iron sights, `rail` where glass sits (height, depth), `muzzle` how far the
## barrel reaches, `hold` where the left hand goes, `mag` where it takes the magazine, and `bolt` where it works the bolt.
## `works` is how it loads: "mag", or "shell" for one at a time. `wrist` is for guns held by
## the wrist of a stock instead of a pistol grip. `cycles` marks guns worked by hand after each shot.
const SPEC := {
	pm9 = { model = "pistol", sight = 0.0475, rail = Vector2(0.046, -0.04), muzzle = 0.146, hold = Vector3(0, -0.045, 0.04), mag = Vector3(-0.004, -0.16, 0.05), bolt = Vector3(0, 0.055, 0.0), voice = 1.28 },
	breaker = { wrist = true, sight = 0.071, rail = Vector2(0.055, -0.06), muzzle = 0.74, hold = Vector3(0, -0.028, -0.38), mag = Vector3(0, -0.05, -0.1), bolt = Vector3(0, -0.045, -0.38), works = "shell", cycles = true, voice = 0.8 },
	kestrel = { sight = 0.09, rail = Vector2(0.065, -0.06), muzzle = 0.42, hold = Vector3(0, -0.001, -0.23), mag = Vector3(-0.004, -0.14, -0.12), bolt = Vector3(-0.055, 0.05, -0.12), voice = 1.16 },
	kr5 = { sight = 0.092, rail = Vector2(0.07, -0.06), muzzle = 0.62, hold = Vector3(0, -0.01, -0.3), mag = Vector3(-0.004, -0.135, -0.13), bolt = Vector3(-0.055, 0.06, -0.14), voice = 1.0 },
	harrow = { wrist = true, sight = 0.08, rail = Vector2(0.06, -0.06), muzzle = 0.78, hold = Vector3(0, -0.025, -0.32), mag = Vector3(-0.004, -0.08, -0.13), bolt = Vector3(0.05, 0.045, -0.06), voice = 0.9 },
	mauler = { sight = 0.1, rail = Vector2(0.078, -0.06), muzzle = 0.8, hold = Vector3(0, -0.008, -0.34), mag = Vector3(-0.004, -0.13, -0.15), bolt = Vector3(-0.06, 0.05, -0.14), voice = 0.93 },
	wisp = { sight = 0.092, rail = Vector2(0.07, -0.06), muzzle = 0.62, hold = Vector3(0, -0.01, -0.29), mag = Vector3(-0.004, -0.135, -0.13), bolt = Vector3(-0.055, 0.06, -0.14), voice = 1.3 },
	vk308 = { sight = 0.092, rail = Vector2(0.07, -0.06), muzzle = 0.78, hold = Vector3(0, -0.01, -0.33), mag = Vector3(-0.004, -0.115, -0.14), bolt = Vector3(-0.055, 0.06, -0.14), voice = 0.87 },
	longbow = { wrist = true, sight = 0.085, rail = Vector2(0.062, -0.06), muzzle = 0.92, hold = Vector3(0, -0.028, -0.33), mag = Vector3(-0.004, -0.07, -0.13), bolt = Vector3(0.055, 0.04, 0.0), cycles = true, voice = 0.74 },
	rook = { sight = 0.074, rail = Vector2(0.056, -0.05), muzzle = 0.24, hold = Vector3(0, -0.07, 0.03), mag = Vector3(-0.03, 0.02, -0.03), bolt = Vector3(0, 0.05, 0.03), works = "shell", voice = 0.98 },
	tusk = { sight = 0.06, rail = Vector2(0.048, -0.06), muzzle = 0.4, hold = Vector3(0, -0.022, -0.2), mag = Vector3(-0.01, 0.05, -0.03), bolt = Vector3(0, -0.03, -0.2), works = "shell", voice = 0.76 },
	sparrow = { sight = 0.077, rail = Vector2(0.062, -0.06), muzzle = 0.24, hold = Vector3(0, -0.07, 0.025), mag = Vector3(-0.004, -0.17, 0.035), bolt = Vector3(0, 0.06, -0.02), voice = 1.36 },
	dray = { sight = 0.094, rail = Vector2(0.072, -0.06), muzzle = 0.72, hold = Vector3(0, -0.018, -0.32), mag = Vector3(-0.004, -0.135, -0.15), bolt = Vector3(0.055, 0.05, -0.1), voice = 0.92 },
	anvil = { sight = 0.1, rail = Vector2(0.078, -0.06), muzzle = 0.66, hold = Vector3(0, -0.007, -0.31), mag = Vector3(-0.004, -0.13, -0.15), bolt = Vector3(-0.055, 0.055, -0.14), voice = 0.84 },
	lynx = { sight = 0.098, rail = Vector2(0.076, -0.06), muzzle = 0.66, hold = Vector3(0, -0.008, -0.24), mag = Vector3(-0.004, -0.09, 0.15), bolt = Vector3(-0.05, 0.05, -0.16), voice = 0.89 },
}
## Guns small enough to hold out in front of you.
const SMALL := ["pm9", "rook", "sparrow"]
## Height of the glass above the rail.
const GLASS := 0.044

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func spec(id: String) -> Dictionary:
	return SPEC[id]

## The height you look along, with whatever is on the rail.
static func eye_line(id: String, mods: Dictionary) -> float:
	return SPEC[id].rail.x + GLASS if mods.has("sight") else SPEC[id].sight

## Where a front grip is screwed on.
static func under(id: String) -> Vector3:
	return SPEC[id].hold + _v(0, 0.002, 0.01)

static func muzzle(id: String, mods: Dictionary) -> float:
	return SPEC[id].muzzle + float({ brake = 0.07, suppressor = 0.19 }.get(mods.get("muzzle", ""), 0.0))

static func quiet(id: String, mods: Dictionary) -> bool:
	return id == "wisp" or mods.get("muzzle", "") == "suppressor"

## An attachment on its own, for its picture.
static func loose(mod: String) -> Node3D:
	return Models._part("loose_" + mod, func(b: Blocks) -> void:
		if Data.all.mods[mod].slot == "grip":
			_front_grip(mod, b)
		else:
			_stock(mod, b), Looks.GUNMETAL)

static func build(id: String, mods := {}) -> Node3D:
	var gun := Node3D.new()
	var s: Dictionary = SPEC[id]
	# The plain gun has iron sights, and one with glass on it does not, so they are kept apart.
	var bare := mods.has("sight")
	var model: String = s.get("model", "")
	var body := Models.found(model + "_body") if model != "" else Models._part("gun_%s%s" % [id, "_bare" if bare else ""], func(b: Blocks) -> void:
		_body(id, b)
		if not bare:
			_irons(b, s), Looks.GUNMETAL)
	gun.add_child(body)
	var size: String = mods.get("magazine", "")
	var mag := Models.found(model + "_mag") if model != "" else Models._part("mag_%s_%s" % [id, size], func(b: Blocks) -> void: _mag(id, size, b), Looks.GUNMETAL)
	mag.name = "Mag"
	gun.add_child(mag)
	var bolt := Models.found(model + "_slide") if model != "" else Models._part("bolt_" + id, func(b: Blocks) -> void: _bolt(id, b), Looks.GUNMETAL)
	bolt.name = "Bolt"
	gun.add_child(bolt)
	if mods.has("sight"):
		var glass := Models._part("glass_" + mods.sight, func(b: Blocks) -> void: _glass(mods.sight, b), Looks.GUNMETAL)
		glass.position = _v(0, s.rail.x, s.rail.y)
		gun.add_child(glass)
	if mods.has("grip"):
		var grip := Models._part("grip_" + mods.grip, func(b: Blocks) -> void: _front_grip(mods.grip, b), Looks.GUNMETAL)
		grip.position = under(id)
		gun.add_child(grip)
	if mods.has("stock"):
		var stock := Models._part("stock_%s" % mods.stock, func(b: Blocks) -> void: _stock(mods.stock, b), Looks.GUNMETAL)
		stock.position = _v(0, -0.035 if id in ["breaker", "harrow", "longbow"] else -0.01, 0.31)
		gun.add_child(stock)
	if mods.has("muzzle"):
		var end := Models._part("end_" + mods.muzzle, func(b: Blocks) -> void: _end(mods.muzzle, b), Looks.GUNMETAL)
		end.position = _v(0, BORE, -s.muzzle)
		gun.add_child(end)
	return gun

static func _barrel(b: Blocks, from: float, to: float, thick: float, color := LIGHT, y := BORE) -> void:
	b.tube(_v(0, y, -(from + to) / 2), thick, to - from, color, 8, -1.0, Basis(Vector3.RIGHT, -PI / 2))

static func _grip(b: Blocks, color: Color, tilt := -0.3) -> void:
	b.loft([[_v(0, -0.055, 0.002), 0.0165, 0.025], [_v(0, -0.047, 0.002), 0.0175, 0.026], [_v(0, -0.02, 0.001), 0.0155, 0.022], [_v(0, 0.02, 0.0), 0.0155, 0.021], [_v(0, 0.055, 0.0), 0.0165, 0.026]], color, _stuff(color), 12, 0.75, Transform3D(Basis(Vector3.RIGHT, tilt), _v(0, -0.075, 0.03)))

static func _stuff(color: Color) -> int:
	return Looks.PLANKS if color.r > color.b * 1.45 else Looks.GUNMETAL

static func _guard(b: Blocks) -> void:
	b.box(_v(0, -0.056, -0.045), _v(0.012, 0.005, 0.075), METAL)
	b.box(_v(0, -0.044, -0.082), _v(0.012, 0.026, 0.005), METAL)
	b.box(_v(0, -0.038, -0.04), _v(0.006, 0.026, 0.008), LIGHT)
	b.box(_v(0, -0.014, -0.035), _v(0.026, 0.036, 0.13), METAL)
	b.box(_v(0, -0.034, 0.0), _v(0.012, 0.046, 0.006), METAL)

## A one-piece wooden or plastic stock that runs back from the receiver.
static func _furniture(b: Blocks, color: Color, drop := 0.05) -> void:
	# A thin wrist, a rounded comb and a deep butt.
	var wood := _stuff(color)
	b.loft([[_v(0, -0.012, 0.0), 0.017, 0.024], [_v(0, -0.034, 0.05), 0.0155, 0.02], [_v(0, -0.036 - drop * 0.15, 0.1), 0.017, 0.027], [_v(0, -0.03 - drop * 0.35, 0.17), 0.019, 0.04], [_v(0, -0.03 - drop * 0.6, 0.27), 0.0205, 0.054], [_v(0, -0.032 - drop * 0.62, 0.345), 0.0205, 0.06]].map(_level),
		color, wood, 14, 0.8, LEVEL)
	b.loft([[_v(0, -0.032 - drop * 0.62, 0.345), 0.021, 0.0605], [_v(0, -0.032 - drop * 0.62, 0.36), 0.0205, 0.059]].map(_level), BLACK, Looks.GUNMETAL, 14, 0.8, LEVEL)

## Lays a shape down so that it runs back from the gun. Its rings give the middle, half the width and half the height.
const LEVEL := Transform3D(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0), Vector3.ZERO)

static func _level(ring: Array) -> Array:
	return [Vector3(ring[0].x, ring[0].z, -ring[0].y)] + ring.slice(1)

## Rounds off the back of a receiver, down to where the stock begins at height `to`.
static func _tang(b: Blocks, top: float, bottom: float, wide: float, from: float, to: float) -> void:
	var mid := (top + bottom) / 2
	var tall := (top - bottom) / 2
	b.loft([[_v(0, mid, from), wide * 0.49, tall * 0.98], [_v(0, mid, from + 0.004), wide * 0.48, tall * 0.94], [_v(0, lerpf(mid, to, 0.3), from + 0.014), wide * 0.44, tall * 0.76], [_v(0, lerpf(mid, to, 0.75), from + 0.027), wide * 0.38, minf(tall * 0.6, 0.02)], [_v(0, to, from + 0.034), wide * 0.3, 0.012]].map(_level),
		METAL, Looks.GUNMETAL, 14, 0.55, LEVEL)

static func _rail(b: Blocks, y: float, from: float, to: float) -> void:
	b.box(_v(0, y - 0.01, -(from + to) / 2), _v(0.02, 0.01, to - from), METAL)
	for i in int((to - from) / 0.03):
		b.box(_v(0, y - 0.003, -from - 0.015 - i * 0.03), _v(0.022, 0.006, 0.014), METAL)

static func _irons(b: Blocks, s: Dictionary) -> void:
	var front: float = -minf(s.muzzle - 0.05, 0.5)
	if s.muzzle < 0.3:
		front = -0.175
	for x: float in [-1.0, 1.0]:
		b.box(_v(x * 0.0085, s.sight - 0.008, 0.02), _v(0.007, 0.02, 0.01), BLACK)
	b.box(_v(0, s.sight - 0.016, 0.02), _v(0.024, 0.01, 0.012), METAL)
	b.box(_v(0, s.sight - 0.01, front), _v(0.004, 0.02, 0.008), Color(0.7, 0.68, 0.6))
	b.box(_v(0, (s.sight + BORE) / 2 - 0.012, front), _v(0.014, s.sight - BORE - 0.012, 0.016), METAL)

static func _body(id: String, b: Blocks) -> void:
	match id:
		"pm9":
			b.box(_v(0, -0.003, -0.075), _v(0.026, 0.026, 0.2), METAL)
			b.box(_v(0, -0.07, 0.025), _v(0.029, 0.115, 0.05), BLACK * 1.6, "", Basis(Vector3.RIGHT, -0.22))
			b.box(_v(0, -0.008, 0.05), _v(0.02, 0.012, 0.03), METAL)
			_guard(b)
			_barrel(b, 0.17, 0.2, 0.0075)
		"breaker":
			b.box(_v(0, 0.02, -0.05), _v(0.042, 0.07, 0.22), METAL)
			_tang(b, 0.055, -0.015, 0.042, 0.058, -0.014)
			b.box(_v(0.0215, 0.022, -0.07), _v(0.003, 0.025, 0.08), BLACK)
			b.box(_v(0, -0.018, -0.1), _v(0.026, 0.004, 0.08), BLACK)
			_barrel(b, 0.15, 0.74, 0.0125)
			_barrel(b, 0.15, 0.62, 0.0135, METAL, -0.004)
			b.box(_v(0, 0.012, -0.6), _v(0.03, 0.05, 0.02), METAL)
			_guard(b)
			_furniture(b, WALNUT)
		"kestrel":
			b.box(_v(0, 0.028, -0.06), _v(0.04, 0.056, 0.28), LIGHT)
			b.box(_v(0, -0.01, -0.09), _v(0.034, 0.05, 0.13), METAL)
			b.box(_v(0.021, 0.034, -0.05), _v(0.002, 0.02, 0.06), BLACK)
			b.box(_v(0, 0.022, -0.25), _v(0.04, 0.046, 0.12), BLACK * 1.8)
			_barrel(b, 0.3, 0.42, 0.009)
			_rail(b, 0.065, -0.06, 0.28)
			_grip(b, BLACK * 1.8)
			_guard(b)
			for y: float in [0.045, 0.0]:
				b.box(_v(0, y, 0.18), _v(0.01, 0.01, 0.2), LIGHT)
			b.box(_v(0, 0.0, 0.28), _v(0.018, 0.12, 0.012), METAL)
		"harrow":
			b.box(_v(0, 0.024, -0.06), _v(0.038, 0.05, 0.24), METAL)
			_tang(b, 0.049, -0.001, 0.038, 0.058, -0.012)
			b.box(_v(0.02, 0.034, -0.06), _v(0.002, 0.02, 0.07), BLACK)
			b.box(_v(0, -0.004, -0.27), _v(0.044, 0.042, 0.36), WALNUT)
			b.box(_v(0, 0.026, -0.3), _v(0.036, 0.03, 0.26), WALNUT * 1.15)
			_barrel(b, 0.42, 0.78, 0.0095)
			_guard(b)
			_furniture(b, WALNUT)
		"mauler":
			b.box(_v(0, 0.03, -0.06), _v(0.052, 0.07, 0.34), METAL)
			_tang(b, 0.065, -0.005, 0.052, 0.108, 0.02)
			b.box(_v(0, 0.068, -0.06), _v(0.046, 0.014, 0.24), LIGHT)
			b.box(_v(0, -0.014, -0.12), _v(0.042, 0.04, 0.14), METAL)
			b.box(_v(0, 0.02, -0.33), _v(0.05, 0.056, 0.22), LIGHT * 0.9)
			for i in 5:
				b.box(_v(0, 0.034, -0.25 - i * 0.04), _v(0.052, 0.012, 0.022), BLACK)
			_barrel(b, 0.42, 0.8, 0.0125)
			b.box(_v(0, 0.062, -0.52), _v(0.014, 0.05, 0.02), METAL)
			for s: float in [-1.0, 1.0]:
				b.box(_v(s * 0.016, -0.012, -0.5), _v(0.009, 0.012, 0.2), LIGHT)
			_grip(b, BLACK * 1.7)
			_guard(b)
			b.box(_v(0, 0.02, 0.2), _v(0.04, 0.05, 0.2), BLACK * 1.6)
			b.box(_v(0, -0.012, 0.29), _v(0.04, 0.12, 0.04), BLACK * 1.6)
		"longbow":
			b.box(_v(0, 0.034, -0.05), _v(0.034, 0.036, 0.26), LIGHT)
			_tang(b, 0.052, 0.016, 0.034, 0.078, 0.0)
			b.box(_v(0, -0.006, -0.2), _v(0.046, 0.044, 0.46), OLIVE)
			b.box(_v(0, 0.0, -0.44), _v(0.04, 0.034, 0.06), OLIVE * 0.85)
			_barrel(b, 0.18, 0.92, 0.0115)
			b.tube(_v(0, BORE, -0.9), 0.016, 0.05, METAL, 8, -1.0, Basis(Vector3.RIGHT, -PI / 2))
			for s: float in [-1.0, 1.0]:
				b.box(_v(s * 0.018, -0.032, -0.4), _v(0.008, 0.01, 0.16), METAL)
			_rail(b, 0.062, -0.05, 0.16)
			_guard(b)
			_furniture(b, OLIVE)
			b.box(_v(0, 0.004, 0.2), _v(0.03, 0.03, 0.14), OLIVE * 1.2)
		"rook":
			b.box(_v(0, 0.026, -0.03), _v(0.022, 0.066, 0.085), LIGHT)
			b.box(_v(0, 0.012, 0.02), _v(0.02, 0.05, 0.04), LIGHT)
			_barrel(b, 0.06, 0.24, 0.0125, LIGHT)
			b.box(_v(0, 0.006, -0.14), _v(0.012, 0.022, 0.13), METAL)
			b.box(_v(0, 0.048, -0.14), _v(0.01, 0.014, 0.18), METAL)
			b.box(_v(0, -0.052, 0.034), _v(0.03, 0.12, 0.048), WALNUT, "", Basis(Vector3.RIGHT, -0.3))
			_guard(b)
		"tusk":
			b.box(_v(0, 0.018, -0.02), _v(0.044, 0.056, 0.13), LIGHT)
			for x: float in [-1.0, 1.0]:
				b.tube(_v(x * 0.013, BORE, -0.24), 0.0125, 0.32, METAL, 8, -1.0, Basis(Vector3.RIGHT, -PI / 2))
				b.tube(_v(x * 0.013, BORE, -0.4), 0.009, 0.003, BLACK, 8, -1.0, Basis(Vector3.RIGHT, -PI / 2))
			b.box(_v(0, -0.004, -0.2), _v(0.046, 0.036, 0.18), WALNUT * 1.1)
			b.box(_v(0, -0.03, 0.055), _v(0.036, 0.055, 0.15), WALNUT, "", Basis(Vector3.RIGHT, -0.7))
			_guard(b)
		"sparrow":
			b.box(_v(0, 0.03, -0.07), _v(0.036, 0.054, 0.24), METAL)
			b.box(_v(0, 0.058, -0.07), _v(0.02, 0.006, 0.22), LIGHT)
			b.box(_v(0.0185, 0.036, -0.06), _v(0.002, 0.02, 0.05), BLACK)
			b.box(_v(0, -0.07, 0.025), _v(0.03, 0.11, 0.046), BLACK * 1.7, "", Basis(Vector3.RIGHT, -0.12))
			b.box(_v(0, -0.03, -0.145), _v(0.024, 0.07, 0.026), BLACK * 1.7)
			_barrel(b, 0.18, 0.24, 0.009)
			_guard(b)
			b.box(_v(0, 0.056, 0.13), _v(0.026, 0.008, 0.17), LIGHT)
			b.box(_v(0, 0.02, 0.215), _v(0.03, 0.08, 0.008), LIGHT)
		"dray":
			b.box(_v(0, 0.028, -0.05), _v(0.042, 0.06, 0.29), METAL)
			_tang(b, 0.058, -0.002, 0.042, 0.093, 0.0)
			b.box(_v(0, 0.062, -0.04), _v(0.034, 0.012, 0.25), LIGHT)
			b.box(_v(0.0215, 0.036, -0.06), _v(0.002, 0.018, 0.1), BLACK)
			b.box(_v(0, 0.004, -0.31), _v(0.046, 0.044, 0.2), WALNUT * 1.2)
			b.box(_v(0, 0.048, -0.3), _v(0.036, 0.03, 0.17), WALNUT * 1.05)
			b.box(_v(0, -0.02, -0.15), _v(0.036, 0.05, 0.08), METAL)
			b.box(_v(0, 0.026, -0.2), _v(0.04, 0.05, 0.03), METAL)
			_barrel(b, 0.4, 0.72, 0.0105)
			_barrel(b, 0.38, 0.5, 0.008, METAL, 0.052)
			b.box(_v(0, 0.042, -0.51), _v(0.02, 0.046, 0.026), METAL)
			b.tube(_v(0, BORE, -0.7), 0.0145, 0.06, METAL, 6, -1.0, Basis(Vector3.RIGHT, -PI / 2))
			_grip(b, WALNUT)
			_guard(b)
			b.box(_v(0, -0.004, 0.2), _v(0.034, 0.06, 0.22), WALNUT * 1.1, "", Basis(Vector3.RIGHT, 0.12))
			b.box(_v(0, -0.026, 0.3), _v(0.036, 0.11, 0.05), WALNUT)
			b.box(_v(0, -0.026, 0.328), _v(0.038, 0.115, 0.012), BLACK)
		"anvil":
			b.box(_v(0, 0.03, -0.06), _v(0.054, 0.07, 0.32), BLACK * 2.0)
			_tang(b, 0.065, -0.005, 0.054, 0.098, 0.02)
			b.box(_v(0, -0.012, -0.13), _v(0.046, 0.04, 0.13), METAL)
			b.box(_v(0.0275, 0.036, -0.06), _v(0.002, 0.03, 0.09), BLACK)
			b.box(_v(0, 0.022, -0.31), _v(0.056, 0.058, 0.2), BLACK * 1.6)
			for i in 4:
				b.box(_v(0, 0.022, -0.24 - i * 0.045), _v(0.058, 0.03, 0.02), BLACK)
			_barrel(b, 0.4, 0.66, 0.0155)
			b.tube(_v(0, BORE, -0.63), 0.021, 0.06, METAL, 8, -1.0, Basis(Vector3.RIGHT, -PI / 2))
			_rail(b, 0.078, -0.08, 0.36)
			_grip(b, BLACK * 1.8)
			_guard(b)
			b.box(_v(0, 0.02, 0.18), _v(0.036, 0.046, 0.18), BLACK * 1.8)
			b.box(_v(0, -0.01, 0.28), _v(0.042, 0.125, 0.04), BLACK * 1.6)
		"lynx":
			b.box(_v(0, 0.024, 0.08), _v(0.046, 0.076, 0.42), OLIVE * 1.15)
			b.box(_v(0, -0.03, 0.22), _v(0.042, 0.07, 0.14), OLIVE)
			b.box(_v(0, -0.004, 0.297), _v(0.046, 0.13, 0.016), BLACK)
			b.box(_v(0.0235, 0.04, 0.12), _v(0.002, 0.024, 0.08), BLACK)
			b.box(_v(0, 0.02, -0.22), _v(0.048, 0.056, 0.2), OLIVE * 0.9)
			for i in 3:
				b.box(_v(0, 0.034, -0.16 - i * 0.055), _v(0.05, 0.012, 0.03), BLACK)
			_barrel(b, 0.32, 0.66, 0.011)
			b.tube(_v(0, BORE, -0.63), 0.0165, 0.06, METAL, 8, -1.0, Basis(Vector3.RIGHT, -PI / 2))
			_rail(b, 0.076, -0.12, 0.3)
			_grip(b, OLIVE * 0.8)
			_guard(b)
		_:
			_carbine(id, b)

## The KR-5, and the two guns that share its bones.
static func _carbine(id: String, b: Blocks) -> void:
	var fur: Color = { kr5 = TAN, wisp = BLACK * 1.8, vk308 = WALNUT * 1.1 }[id]
	var along := Basis(Vector3.RIGHT, -PI / 2)
	# Receiver
	b.box(_v(0, 0.03, -0.03), _v(0.044, 0.05, 0.27), LIGHT)
	b.box(_v(0, -0.008, -0.05), _v(0.04, 0.04, 0.2), METAL)
	_tang(b, 0.055, 0.005, 0.044, 0.103, 0.025)
	b.box(_v(0.0225, 0.034, -0.05), _v(0.002, 0.022, 0.075), Color(0.05, 0.05, 0.05))
	b.box(_v(0.024, 0.02, 0.05), _v(0.006, 0.012, 0.03), METAL)
	b.box(_v(-0.024, 0.0, 0.02), _v(0.006, 0.01, 0.03), METAL)
	b.box(_v(0, -0.03, -0.12), _v(0.036, 0.05, 0.075), METAL)
	# Trigger guard and grip
	b.box(_v(0, -0.056, -0.05), _v(0.012, 0.005, 0.075), METAL)
	b.box(_v(0, -0.038, -0.045), _v(0.006, 0.026, 0.008), LIGHT)
	_grip(b, fur * 0.85)
	# Handguard with slots
	b.loft([[_v(0, 0.026, -0.415), 0.022, 0.024], [_v(0, 0.026, -0.405), 0.0255, 0.027], [_v(0, 0.026, -0.175), 0.0265, 0.028], [_v(0, 0.026, -0.165), 0.023, 0.025]].map(_level), fur * 0.85, _stuff(fur), 14, 0.7, LEVEL)
	for i in 4:
		b.box(_v(0, 0.038, -0.205 - i * 0.055), _v(0.0535, 0.01, 0.032), Color(0.06, 0.06, 0.06))
	b.box(_v(0, -0.004, -0.31), _v(0.028, 0.012, 0.16), fur * 0.75)
	# Rail
	b.box(_v(0, 0.06, -0.15), _v(0.02, 0.01, 0.5), METAL)
	for i in 16:
		b.box(_v(0, 0.067, 0.07 - i * 0.03), _v(0.022, 0.006, 0.014), METAL)
	# Barrel, gas tube, muzzle
	if id == "wisp":
		b.tube(_v(0, BORE, -0.5), 0.0215, 0.24, BLACK * 1.4, 10, -1.0, along)
		for i in 5:
			b.tube(_v(0, BORE, -0.42 - i * 0.04), 0.0222, 0.006, BLACK, 10, -1.0, along)
	else:
		var far: float = SPEC[id].muzzle
		_barrel(b, 0.4, far, 0.0095 if id == "kr5" else 0.0115)
		b.box(_v(0, 0.045, -0.435), _v(0.018, 0.04, 0.03), METAL)
		b.tube(_v(0, BORE, -far + 0.035), 0.0145, 0.07, METAL, 8, -1.0, along)
		b.box(_v(0, BORE, -far + 0.03), _v(0.031, 0.008, 0.03), Color(0.04, 0.04, 0.04))
	# Stock
	b.tube(_v(0, 0.025, 0.17), 0.016, 0.16, METAL, 8, -1.0, along)
	b.loft([[_v(0, 0.02, 0.175), 0.019, 0.022], [_v(0, 0.018, 0.19), 0.02, 0.027], [_v(0, 0.008, 0.25), 0.02, 0.038], [_v(0, -0.004, 0.305), 0.0205, 0.056]].map(_level), fur * 0.8, _stuff(fur), 14, 0.7, LEVEL)
	b.loft([[_v(0, -0.004, 0.305), 0.021, 0.0575], [_v(0, -0.004, 0.32), 0.0205, 0.056]].map(_level), BLACK, Looks.GUNMETAL, 14, 0.7, LEVEL)
	b.box(_v(0, -0.028, 0.215), _v(0.012, 0.012, 0.05), METAL)

static func _mag(id: String, size: String, b: Blocks) -> void:
	var c := LIGHT * 0.9
	var more := 0.06 if size == "bigmag" else 0.0
	var one := func(x: float) -> void:
		match id:
			"pm9":
				b.box(_v(x, -0.085 - more / 2, 0.028), _v(0.021, 0.11 + more, 0.038), c, "", Basis(Vector3.RIGHT, -0.22))
				b.box(_v(x, -0.142 - more, 0.041), _v(0.028, 0.01, 0.05), METAL, "", Basis(Vector3.RIGHT, -0.22))
			"breaker":
				if size != "":
					b.box(_v(0.028, 0.02, -0.06), _v(0.012, 0.05, 0.13), Color(0.3, 0.14, 0.11))
			"kestrel":
				b.box(_v(x, -0.1 - more / 2, -0.12), _v(0.024, 0.15 + more, 0.04), c, "", Basis(Vector3.RIGHT, 0.06))
				b.box(_v(x, -0.18 - more, -0.126), _v(0.028, 0.012, 0.046), METAL)
			"rook":
				# The cylinder turns with each shot.
				b.tube(_v(x, 0.02, -0.03), 0.021, 0.05, LIGHT * 1.15, 6, -1.0, Basis(Vector3.RIGHT, -PI / 2))
			"tusk":
				pass
			"sparrow":
				b.box(_v(x, -0.13 - more / 2, 0.03), _v(0.022, 0.12 + more, 0.032), c, "", Basis(Vector3.RIGHT, -0.12))
				b.box(_v(x, -0.19 - more, 0.038), _v(0.026, 0.01, 0.038), METAL, "", Basis(Vector3.RIGHT, -0.12))
			"anvil":
				b.box(_v(x, -0.095 - more / 2, -0.145), _v(0.034, 0.15 + more, 0.07), Color(0.2, 0.15, 0.13), "", Basis(Vector3.RIGHT, 0.12))
				b.box(_v(x, -0.17 - more, -0.155), _v(0.038, 0.012, 0.078), METAL, "", Basis(Vector3.RIGHT, 0.12))
			"lynx":
				b.box(_v(x, -0.07 - more / 2, 0.15), _v(0.026, 0.09 + more, 0.062), c)
			"harrow", "longbow":
				b.box(_v(x, -0.045 - more / 2, -0.13), _v(0.026, 0.05 + more, 0.08), METAL)
			"mauler":
				b.tube(_v(x, -0.095, -0.15), 0.082 + more * 0.3, 0.055, OLIVE * 0.8, 12, -1.0, Basis(Vector3.FORWARD, PI / 2))
				b.tube(_v(x, -0.095, -0.15), 0.03, 0.06, METAL, 8, -1.0, Basis(Vector3.FORWARD, PI / 2))
			"vk308":
				b.box(_v(x, -0.085 - more / 2, -0.14), _v(0.03, 0.12 + more, 0.075), METAL, "", Basis(Vector3.RIGHT, 0.05))
				b.box(_v(x, -0.15 - more, -0.143), _v(0.034, 0.012, 0.082), LIGHT, "", Basis(Vector3.RIGHT, 0.05))
			_:
				b.box(_v(x, -0.085, -0.125), _v(0.027, 0.08, 0.06), c, "", Basis(Vector3.RIGHT, 0.08))
				b.box(_v(x, -0.15, -0.137), _v(0.027, 0.075, 0.06), c, "", Basis(Vector3.RIGHT, 0.24))
				b.box(_v(x, -0.12, -0.13), _v(0.03, 0.03, 0.062), Color(0.2, 0.195, 0.18), "", Basis(Vector3.RIGHT, 0.16))
				b.box(_v(x, -0.19 - more, -0.146 - more * 0.3), _v(0.031, 0.012, 0.066), METAL, "", Basis(Vector3.RIGHT, 0.24))
				if more > 0.0:
					b.box(_v(x, -0.2, -0.152), _v(0.027, 0.08, 0.06), c, "", Basis(Vector3.RIGHT, 0.34))
	one.call(0.0)
	if size == "fastmag" and SPEC[id].get("works", "mag") == "mag" and id != "mauler":
		one.call(-0.032)
		b.box(_v(-0.016, -0.1, SPEC[id].mag.z), _v(0.066, 0.03, 0.068), Color(0.5, 0.48, 0.42))

static func _bolt(id: String, b: Blocks) -> void:
	match id:
		"pm9":
			b.box(_v(0, 0.03, -0.07), _v(0.028, 0.036, 0.215), LIGHT)
			for i in 4:
				b.box(_v(0, 0.03, 0.005 + i * 0.008), _v(0.0295, 0.03, 0.003), BLACK)
		"breaker":
			b.box(_v(0, -0.006, -0.38), _v(0.044, 0.044, 0.17), WALNUT * 1.1)
			for i in 5:
				b.box(_v(0, -0.006, -0.32 - i * 0.03), _v(0.0455, 0.046, 0.006), WALNUT * 0.6)
		"rook":
			b.box(_v(0, 0.052, 0.034), _v(0.01, 0.026, 0.012), METAL, "", Basis(Vector3.RIGHT, 0.5))
		"tusk":
			b.box(_v(0, 0.05, 0.02), _v(0.012, 0.01, 0.03), LIGHT)
		"sparrow":
			b.box(_v(0, 0.066, -0.02), _v(0.03, 0.01, 0.014), LIGHT * 1.3)
		"dray":
			b.box(_v(0.03, 0.045, -0.09), _v(0.034, 0.01, 0.014), LIGHT * 1.3)
		"harrow":
			b.box(_v(0.03, 0.04, -0.06), _v(0.03, 0.01, 0.014), LIGHT * 1.3)
		"longbow":
			b.box(_v(0.034, 0.028, 0.02), _v(0.045, 0.01, 0.01), LIGHT * 1.3, "", Basis(Vector3.BACK, -0.5))
			b.box(_v(0.056, 0.014, 0.02), _v(0.018, 0.018, 0.018), BLACK * 1.5)
		_:
			b.box(_v(-0.03, 0.045, -0.13), _v(0.03, 0.01, 0.014), LIGHT * 1.3)

## Sights sit on the rail with their glass GLASS above it.
static func _glass(kind: String, b: Blocks) -> void:
	if kind == "dot":
		b.box(_v(0, 0.008, 0), _v(0.034, 0.016, 0.075), METAL)
		for s: float in [-1.0, 1.0]:
			b.box(_v(s * 0.0225, 0.042, -0.01), _v(0.005, 0.054, 0.04), METAL)
			b.box(_v(s * 0.018, 0.068, -0.01), _v(0.013, 0.006, 0.04), METAL, "", Basis(Vector3.FORWARD, s * 0.7))
		b.box(_v(0, 0.072, -0.01), _v(0.03, 0.005, 0.04), METAL)
		b.box(_v(0, 0.017, -0.01), _v(0.042, 0.006, 0.04), METAL)
		b.box(_v(0.028, 0.03, -0.005), _v(0.012, 0.016, 0.018), LIGHT)
		return
	var long := 0.24 if kind == "scope8" else 0.17
	var along := Basis(Vector3.RIGHT, -PI / 2)
	b.tube(_v(0, GLASS, -0.02), 0.015, long, BLACK * 1.5, 10, -1.0, along)
	b.tube(_v(0, GLASS, -0.02 - long * 0.45), 0.024 if kind == "scope8" else 0.02, 0.06, BLACK * 1.7, 10, -1.0, along)
	b.tube(_v(0, GLASS, -0.02 + long * 0.45), 0.02, 0.04, BLACK * 1.7, 10, -1.0, along)
	b.tube(_v(0, GLASS, -0.052 - long * 0.45), 0.017, 0.002, Color(0.12, 0.2, 0.24), 10, -1.0, along)
	b.box(_v(0, GLASS + 0.02, -0.02), _v(0.018, 0.018, 0.018), METAL)
	b.box(_v(0.02, GLASS, -0.02), _v(0.018, 0.016, 0.016), METAL)
	for z: float in [-0.05, 0.03]:
		b.box(_v(0, 0.02, z), _v(0.024, 0.04, 0.014), METAL)

static func _front_grip(kind: String, b: Blocks) -> void:
	b.box(_v(0, -0.004, 0), _v(0.026, 0.012, 0.05), METAL)
	if kind == "vgrip":
		b.box(_v(0, -0.045, 0), _v(0.026, 0.08, 0.028), BLACK * 1.9)
		b.box(_v(0, -0.086, 0), _v(0.03, 0.008, 0.032), BLACK * 1.3)
	else:
		b.box(_v(0, -0.026, -0.004), _v(0.027, 0.03, 0.085), TAN * 0.8, "", Basis(Vector3.RIGHT, 0.42))

## Goes over the end of the gun's own stock.
static func _stock(kind: String, b: Blocks) -> void:
	if kind == "padstock":
		b.box(_v(0, 0, 0.022), _v(0.044, 0.135, 0.036), BLACK * 2.0)
		b.box(_v(0, 0.056, -0.05), _v(0.042, 0.022, 0.13), BLACK * 2.4)
		b.box(_v(0, 0, 0.044), _v(0.04, 0.125, 0.012), Color(0.3, 0.16, 0.1))
	else:
		b.box(_v(0, 0.046, -0.02), _v(0.014, 0.012, 0.13), LIGHT * 1.2)
		b.box(_v(0, -0.02, -0.02), _v(0.014, 0.012, 0.12), LIGHT * 1.2, "", Basis(Vector3.RIGHT, 0.5))
		b.box(_v(0, 0, 0.042), _v(0.034, 0.13, 0.014), LIGHT)

static func _end(kind: String, b: Blocks) -> void:
	var along := Basis(Vector3.RIGHT, -PI / 2)
	if kind == "suppressor":
		b.tube(_v(0, 0, -0.095), 0.0195, 0.19, BLACK * 1.5, 10, -1.0, along)
		for i in 4:
			b.tube(_v(0, 0, -0.04 - i * 0.035), 0.0202, 0.006, BLACK, 10, -1.0, along)
	else:
		b.tube(_v(0, 0, -0.035), 0.0165, 0.07, METAL, 8, -1.0, along)
		for i in 3:
			b.box(_v(0, 0, -0.02 - i * 0.018), _v(0.035, 0.012, 0.007), BLACK)
