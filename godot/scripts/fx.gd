class_name Fx
extends Node3D
## Sparks, dust, tracers, shells and bullet holes. Each kind is one MultiMesh, so a firefight costs a handful of draws.

const BITS := 260
const PUFFS := 70
const LINES := 40
const HOLES := 160
const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))

var _bits: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []
var _lines: Array[Dictionary] = []
var _bit_mesh: MultiMesh
var _puff_mesh: MultiMesh
var _line_mesh: MultiMesh
var _hole_mesh: MultiMesh
var _hole := 0
var _smoke_at: Array = []
var _drops: MultiMeshInstance3D
var _smoke_wait := 0.0
var _flashes: Array[OmniLight3D] = []
var sfx: Sfx
var _things: Array[Dictionary] = []

func _ready() -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.9
	_bit_mesh = _multi(cube, paint, BITS)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var soft := StandardMaterial3D.new()
	soft.vertex_color_use_as_albedo = true
	soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	soft.billboard_keep_scale = true
	soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var blob := GradientTexture2D.new()
	blob.width = 64
	blob.height = 64
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	blob.gradient = Gradient.new()
	blob.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	blob.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	soft.albedo_texture = blob
	_puff_mesh = _multi(quad, soft, PUFFS)
	var streak := StandardMaterial3D.new()
	streak.vertex_color_use_as_albedo = true
	streak.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_line_mesh = _multi(cube, streak, LINES)
	var mark := StandardMaterial3D.new()
	mark.albedo_texture = blob
	mark.albedo_color = Color(0.03, 0.03, 0.03, 0.9)
	mark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mark.roughness = 1.0
	_hole_mesh = _multi(quad, mark, HOLES)
	for i in 4:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.72, 0.4)
		light.omni_range = 7.0
		light.light_energy = 0.0
		light.shadow_enabled = false
		add_child(light)
		_flashes.append(light)

func _multi(mesh: Mesh, material: Material, count: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = mesh
	m.instance_count = count
	for i in count:
		m.set_instance_transform(i, GONE)
		m.set_instance_color(i, Color.WHITE)
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-120, -60, -120), Vector3(240, 120, 240))
	add_child(node)
	return m

func _bit(at: Vector3, speed: Vector3, size: Vector3, color: Color, life: float, rings := false) -> void:
	if _bits.size() < BITS:
		_bits.append({ at = at, speed = speed, size = size, color = color, life = life, full = life, turn = Vector3(randf(), randf(), randf()) * TAU, rings = rings })

func puff(at: Vector3, speed: Vector3, from: float, to: float, color: Color, life: float) -> void:
	if _puffs.size() < PUFFS:
		_puffs.append({ at = at, speed = speed, from = from, to = to, color = color, life = life, full = life })

func tracer(from: Vector3, to: Vector3, color := Color(1.0, 0.8, 0.5, 0.7)) -> void:
	if _lines.size() < LINES and from.distance_to(to) > 2.0:
		_lines.append({ from = from, to = to, along = 0.0, color = color })

func flash(at: Vector3, energy := 2.6) -> void:
	var dimmest := _flashes[0]
	for light in _flashes:
		if light.light_energy < dimmest.light_energy:
			dimmest = light
	dimmest.global_position = at
	dimmest.light_energy = energy

func shell(at: Vector3, speed: Vector3) -> void:
	_bit(at, speed, Vector3(0.011, 0.011, 0.034), Color(0.66, 0.48, 0.2), 1.6, true)

func impact(at: Vector3, normal: Vector3, kind: String) -> void:
	var dust: Color = { concrete = Color(0.56, 0.54, 0.5), metal = Color(0.45, 0.42, 0.38), wood = Color(0.42, 0.33, 0.23), dirt = Color(0.32, 0.27, 0.19) }.get(kind, Color(0.5, 0.5, 0.5))
	for i in 7:
		var d := (normal + Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)) * 0.7) * randf_range(1.2, 3.6)
		var spark := kind == "metal" and i < 5
		_bit(at, d * (1.8 if spark else 1.0), Vector3.ONE * randf_range(0.012, 0.035), Color(2.2, 1.4, 0.6) if spark else dust, randf_range(0.25, 0.7))
	dust.a = 0.42
	puff(at + normal * 0.08, normal * 0.9 + Vector3.UP * 0.25, 0.12, 0.75, dust, 0.7)
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT
	var b := Basis.looking_at(-normal, up).scaled(Vector3.ONE * randf_range(0.055, 0.09))
	_hole_mesh.set_instance_transform(_hole, Transform3D(b, at + normal * 0.012))
	_hole = (_hole + 1) % HOLES
	sfx.at("hit_" + (kind if kind in ["concrete", "metal", "wood", "dirt"] else "dirt"), at, -6.0, 2.5)

func blood(at: Vector3, along: Vector3) -> void:
	for i in 8:
		_bit(at, (along + Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)) * 0.6) * randf_range(0.8, 2.6), Vector3.ONE * randf_range(0.015, 0.035), Color(0.24, 0.035, 0.03), randf_range(0.3, 0.7))
	puff(at, along * 0.8, 0.12, 0.45, Color(0.27, 0.05, 0.04, 0.5), 0.35)

## Takes a gun or magazine and lets it tumble to the ground, where it ends up on its side.
func drop(node: Node3D, speed: Vector3) -> void:
	node.reparent(self)
	_things.append({ node = node, speed = speed, spin = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4)), rest = 0.0 })

func _tumble(dt: float) -> void:
	for t in _things:
		var node: Node3D = t.node
		if t.rest > 0.6:
			continue
		if node.global_position.y > 0.1 or t.speed.y > 0.0:
			t.speed.y -= 9.8 * dt
			var way: Vector3 = t.speed * dt
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(node.global_position, node.global_position + way * 2.0, 1))
			if hit and hit.normal.y < 0.7:
				t.speed = t.speed.bounce(hit.normal) * 0.3
			else:
				node.global_position += way
			var spin: Vector3 = t.spin * dt
			if spin.length() > 0.0001:
				node.global_basis = (Basis(spin.normalized(), spin.length()) * node.global_basis).orthonormalized()
			if node.global_position.y <= 0.1:
				node.global_position.y = 0.1
				if t.speed.y < -1.4:
					sfx.at("clatter", node.global_position, -10.0, 2.0)
					t.speed = Vector3(t.speed.x * 0.4, -t.speed.y * 0.18, t.speed.z * 0.4)
				else:
					t.speed = Vector3.ZERO
		else:
			t.rest += dt
			var b := node.global_basis
			var x := Vector3.UP if b.x.y >= 0.0 else Vector3.DOWN
			var z := Vector3(b.z.x, 0, b.z.z)
			z = z.normalized() if z.length() > 0.05 else Vector3.BACK
			node.global_basis = b.orthonormalized().slerp(Basis(x, z.cross(x), z), minf(1.0, dt * 12.0))
			node.global_position.y = lerpf(node.global_position.y, 0.085, minf(1.0, dt * 10.0))

## Draws one of everything out of the way, because the first time a graphics card
## meets a new effect it stalls, and that should not be mid-fight.
func warm(at: Vector3) -> void:
	for light in _flashes:
		light.global_position = at + Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1))
		light.light_energy = 3.0
	_bit(at, Vector3.ZERO, Vector3.ONE * 0.01, Color.GRAY, 0.4)
	puff(at, Vector3.ZERO, 0.02, 0.02, Color(1, 1, 1, 0.1), 0.4)
	tracer(at, at + Vector3(4, 0, 0), Color(0.01, 0.01, 0.01, 0.1))
	_hole_mesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), at))
	var spark := MeshInstance3D.new()
	spark.mesh = QuadMesh.new()
	spark.scale = Vector3.ONE * 0.01
	spark.material_override = Looks.glow(Color(0.1, 0.1, 0.1, 0.1), true)
	add_child(spark)
	spark.global_position = at
	get_tree().create_timer(0.4).timeout.connect(spark.queue_free)

func blast(at: Vector3) -> void:
	flash(at, 9.0)
	for i in 26:
		var d := Vector3(randf_range(-1, 1), randf_range(0.1, 1.3), randf_range(-1, 1)).normalized()
		_bit(at, d * randf_range(3.0, 10.0), Vector3.ONE * randf_range(0.02, 0.07), Color(2.4, 1.3, 0.5) if i < 10 else Color(0.3, 0.26, 0.19), randf_range(0.4, 1.1))
	for i in 9:
		var d := Vector3(randf_range(-1, 1), randf_range(0.1, 0.9), randf_range(-1, 1))
		puff(at + d * 0.3, d * randf_range(1.0, 2.6), 0.6, randf_range(2.2, 3.8), Color(0.3, 0.28, 0.24, 0.65), randf_range(0.9, 1.9))
	puff(at, Vector3.UP, 0.8, 3.0, Color(1.0, 0.75, 0.4, 0.9), 0.14)

func drip(at: Vector3) -> void:
	_bit(at, Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), Vector3.ONE * 0.025, Color(0.24, 0.035, 0.03), 4.0)

## A round caught by armor: dust and fibres, no blood.
func caught(at: Vector3, along: Vector3) -> void:
	for i in 7:
		_bit(at, (along + Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)) * 0.8) * randf_range(1.0, 3.0), Vector3.ONE * randf_range(0.01, 0.025), Color(0.55, 0.52, 0.45), randf_range(0.2, 0.5))
	puff(at, along * 1.0, 0.1, 0.5, Color(0.7, 0.68, 0.62, 0.55), 0.4)

func smoke_from(at: Array) -> void:
	_smoke_at = at

## Rain falls in a box that follows the camera. The graphics card moves every drop by itself.
func rain(much: float) -> void:
	if _drops == null:
		var drop := QuadMesh.new()
		drop.size = Vector2(0.012, 0.55)
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = drop
		m.instance_count = 900
		for i in m.instance_count:
			m.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(randf_range(0, 26), randf_range(0, 14), randf_range(0, 26))))
		_drops = MultiMeshInstance3D.new()
		_drops.multimesh = m
		_drops.material_override = Looks.from_code(Looks.RAIN)
		_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_drops.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 100, 800))
		add_child(_drops)
	_drops.visible = much > 0.0
	_drops.multimesh.visible_instance_count = int(900 * much) if much > 0.0 else 0

## Rain stays outside: `roofs` is a plan of the map with everything covered in white.
func shelter(roofs: Texture2D, half: Vector2) -> void:
	if _drops != null:
		_drops.material_override.set_shader_parameter("roofs", roofs)
		_drops.material_override.set_shader_parameter("half_map", half)

func clear() -> void:
	for t in _things:
		t.node.queue_free()
	_things.clear()
	for i in HOLES:
		_hole_mesh.set_instance_transform(i, GONE)
	_bits.clear()
	_puffs.clear()
	_lines.clear()

func _process(dt: float) -> void:
	for light in _flashes:
		light.light_energy = maxf(0.0, light.light_energy - dt * 45.0)
	_tumble(dt)
	_smoke_wait -= dt
	if _smoke_wait < 0.0 and not _smoke_at.is_empty():
		_smoke_wait = 0.16 / _smoke_at.size()
		puff(_smoke_at.pick_random() + Vector3(randf_range(-0.1, 0.1), 0.15, randf_range(-0.1, 0.1)), Vector3(0.5, 1.15, 0.12), 0.3, 2.6, Color(0.30, 0.48, 0.24, 0.42), 3.6)
	for i in range(_bits.size() - 1, -1, -1):
		var b := _bits[i]
		b.life -= dt
		if b.life <= 0.0:
			_bits.remove_at(i)
			continue
		b.speed.y -= 9.8 * dt
		b.at += b.speed * dt
		if b.at.y < 0.07 and b.speed.y < 0.0:
			if b.rings and b.speed.y < -1.0:
				sfx.at("case", b.at, -14.0, 1.5)
			b.at.y = 0.07
			b.speed = Vector3(b.speed.x * 0.4, -b.speed.y * 0.3, b.speed.z * 0.4)
		b.turn += Vector3(9, 5, 7) * dt * minf(1.0, b.speed.length())
	for i in BITS:
		if i < _bits.size():
			var b := _bits[i]
			_bit_mesh.set_instance_transform(i, Transform3D(Basis.from_euler(b.turn) * Basis.from_scale(b.size * minf(1.0, b.life / b.full * 2.5)), b.at))
			_bit_mesh.set_instance_color(i, b.color)
	_bit_mesh.visible_instance_count = _bits.size()
	for i in range(_puffs.size() - 1, -1, -1):
		var p := _puffs[i]
		p.life -= dt
		if p.life <= 0.0:
			_puffs.remove_at(i)
			continue
		p.at += p.speed * dt
		p.speed *= 1.0 - dt * 0.5
	for i in _puffs.size():
		var p := _puffs[i]
		var t: float = 1.0 - p.life / p.full
		_puff_mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * lerpf(p.from, p.to, sqrt(t))), p.at))
		var c: Color = p.color
		c.a *= (1.0 - t) * minf(1.0, t * 12.0)
		_puff_mesh.set_instance_color(i, c)
	_puff_mesh.visible_instance_count = _puffs.size()
	for i in range(_lines.size() - 1, -1, -1):
		var l := _lines[i]
		l.along += dt * 320.0
		if l.along > l.from.distance_to(l.to):
			_lines.remove_at(i)
	for i in _lines.size():
		var l := _lines[i]
		var d: Vector3 = l.to - l.from
		var full := d.length()
		var a: float = minf(l.along + 5.0, full)
		var from: Vector3 = l.from + d / full * float(l.along)
		var to: Vector3 = l.from + d / full * a
		var b := Basis.looking_at(d, Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
		_line_mesh.set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(0.018, 0.018, from.distance_to(to))), (from + to) * 0.5))
		_line_mesh.set_instance_color(i, l.color)
	_line_mesh.visible_instance_count = _lines.size()
