class_name Enemy
extends CharacterBody3D
## One armed stranger: what they notice, what they do about it, and how they move.

enum { PATROL, SEARCH, FIGHT, DEAD }

const THIGH := 0.46
const SHIN := 0.46
const ARM := 0.31

var game: Node
var kind := "scavenger"
var info: Dictionary
var state := PATROL
var hp := 80.0
var route: Array = []
## Rises while they can see you. At 1 they are sure.
var notice := 0.0
var sees := false
var loot := 0
var looted := false
var searched := 0.0

var _space: PhysicsDirectSpaceState3D
var _stop := 0
var _path := PackedVector3Array()
var _step := 0
var _wait := 0.0
var _look_wait := 0.0
var _last_seen := Vector3.ZERO
var _since_seen := 99.0
var _react := 0.0
var _left := 0
var _cool := 0.0
var _settled := 0.0
var _mag := 30
var _busy := 0.0
var _plan := 0.0
var _duck := false
var _speed := 0.0
var _facing := 0.0
var _hurt := 0.0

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
var _fall := 0.0
var _fall_turn := Vector3.RIGHT
var _fall_way := Vector3.ZERO

func setup(from: Node, post: Dictionary) -> void:
	game = from
	kind = post.kind
	info = Tune.ENEMIES[kind]
	hp = info.hp
	route = post.route
	loot = randi_range(14, 26)
	position = route[0]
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
	var tough := kind == "deserter"
	var look := randi() % 3 if not tough else 3
	var coat: Color = [Color(0.27, 0.23, 0.17), Color(0.21, 0.24, 0.26), Color(0.31, 0.27, 0.23), Color(0.235, 0.265, 0.18)][look]
	var trousers: Color = [Color(0.18, 0.18, 0.17), Color(0.23, 0.20, 0.15), Color(0.17, 0.19, 0.22), Color(0.2, 0.22, 0.155)][look]
	var skin := Color(0.56, 0.46, 0.39)
	var rig := Color(0.17, 0.165, 0.13)
	add_child(_hips)
	_torso = Models.part("torso%d" % look, func(b: Blocks) -> void:
		b.box(Vector3(0, -0.02, 0), Vector3(0.33, 0.18, 0.21), trousers)
		b.box(Vector3(0, 0.08, 0), Vector3(0.35, 0.06, 0.23), rig * 0.8)
		b.box(Vector3(0, 0.2, 0), Vector3(0.36, 0.2, 0.22), coat)
		b.box(Vector3(0, 0.39, 0), Vector3(0.42, 0.22, 0.25), coat * 1.06)
		b.box(Vector3(0, 0.52, 0.01), Vector3(0.24, 0.08, 0.17), coat * 0.9)
		if tough:
			b.box(Vector3(0, 0.33, -0.005), Vector3(0.37, 0.32, 0.31), rig)
			for i in 3:
				b.box(Vector3(-0.11 + i * 0.11, 0.24, -0.175), Vector3(0.085, 0.14, 0.05), rig * 1.35)
			b.box(Vector3(0, 0.36, 0.2), Vector3(0.27, 0.34, 0.12), coat * 0.75)
			b.box(Vector3(0.19, 0.44, 0.1), Vector3(0.05, 0.13, 0.06), Color(0.08, 0.08, 0.08))
		else:
			b.box(Vector3(0.0, 0.3, -0.125), Vector3(0.03, 0.4, 0.012), coat * 0.6)
			b.box(Vector3(0.08, 0.31, 0), Vector3(0.05, 0.42, 0.262), rig * 1.2, "", Basis(Vector3.BACK, 0.5))
			b.box(Vector3(-0.17, 0.06, 0.03), Vector3(0.12, 0.17, 0.2), rig * 1.3)
			if look == 0:
				b.box(Vector3(0, 0.34, 0.19), Vector3(0.3, 0.38, 0.16), Color(0.3, 0.2, 0.15)))
	_hips.add_child(_torso)
	_head = Models.part("head%d" % look, func(b: Blocks) -> void:
		b.box(Vector3(0, -0.02, 0.01), Vector3(0.1, 0.1, 0.11), skin * 0.85)
		b.box(Vector3(0, 0.12, 0), Vector3(0.165, 0.21, 0.195), skin)
		b.box(Vector3(0, 0.1, -0.105), Vector3(0.03, 0.05, 0.03), skin * 0.95)
		b.box(Vector3(0, 0.145, -0.098), Vector3(0.13, 0.025, 0.01), Color(0.07, 0.06, 0.05))
		if tough:
			b.box(Vector3(0, 0.06, -0.01), Vector3(0.18, 0.1, 0.205), Color(0.13, 0.14, 0.12))
			b.box(Vector3(0, 0.215, 0.005), Vector3(0.215, 0.1, 0.25), coat * 0.9)
			b.box(Vector3(0, 0.275, 0.005), Vector3(0.17, 0.04, 0.2), coat * 0.95)
			b.box(Vector3(0, 0.14, 0.07), Vector3(0.21, 0.12, 0.12), coat * 0.85)
		elif look == 0:
			b.box(Vector3(0, 0.225, 0.005), Vector3(0.185, 0.09, 0.215), Color(0.17, 0.13, 0.12))
			b.box(Vector3(0, 0.19, 0), Vector3(0.195, 0.04, 0.225), Color(0.21, 0.165, 0.15))
		elif look == 1:
			b.box(Vector3(0, 0.12, 0.015), Vector3(0.19, 0.24, 0.19), Color(0.13, 0.14, 0.15))
			b.box(Vector3(0, 0.145, -0.09), Vector3(0.14, 0.05, 0.03), skin * 0.9)
		else:
			b.box(Vector3(0, 0.23, 0.0), Vector3(0.18, 0.06, 0.21), Color(0.23, 0.24, 0.17))
			b.box(Vector3(0, 0.21, -0.14), Vector3(0.15, 0.018, 0.09), Color(0.2, 0.21, 0.15))
			b.box(Vector3(0, 0.05, -0.02), Vector3(0.175, 0.08, 0.17), Color(0.2, 0.14, 0.1)))
	_head.position = Vector3(0, 0.6, 0)
	_torso.add_child(_head)
	_gun = Models.carbine(tough)
	add_child(_gun)
	_flash = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.36
	_flash.mesh = quad
	var glow := Looks.glow(Color(1.0, 0.75, 0.4), true)
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var blob := GradientTexture2D.new()
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1, 0.5)
	blob.gradient = Gradient.new()
	blob.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	glow.albedo_texture = blob
	_flash.material_override = glow
	_flash.position = Vector3(0, 0.028, -0.66)
	_flash.visible = false
	_gun.add_child(_flash)
	var boot := func(b: Blocks) -> void:
		b.box(Vector3(0, -SHIN + 0.02, 0.0), Vector3(0.12, 0.13, 0.14), Color(0.11, 0.1, 0.09))
		b.box(Vector3(0, -SHIN - 0.02, -0.07), Vector3(0.115, 0.08, 0.26), Color(0.1, 0.09, 0.08))
	var knee := func(b: Blocks) -> void:
		b.box(Vector3(0, -THIGH + 0.02, -0.05), Vector3(0.12, 0.14, 0.09), rig)
	var hand := func(b: Blocks) -> void:
		b.box(Vector3(0, -ARM - 0.03, 0), Vector3(0.075, 0.1, 0.085), Color(0.16, 0.15, 0.13))
	for side in 2:
		_limbs.append(Models.limb("thigh%d" % look, THIGH, 0.15, trousers, knee if tough else Callable()))
		_limbs.append(Models.limb("shin%d" % look, SHIN, 0.12, trousers * 0.92, boot))
	for side in 2:
		_limbs.append(Models.limb("arm%d" % look, ARM, 0.115, coat))
		_limbs.append(Models.limb("fore%d" % look, ARM, 0.095, coat * 0.95, hand))
	for limb in _limbs:
		add_child(limb)
	_hitbox(_head, "head", Vector3(0.21, 0.29, 0.24), Vector3(0, 0.14, 0))
	_hitbox(_torso, "body", Vector3(0.46, 0.64, 0.34), Vector3(0, 0.24, 0))
	for i: int in [0, 1, 2, 3]:
		_hitbox(_limbs[i], "legs", Vector3(0.18, 0.5, 0.2), Vector3(0, -0.23, 0))
	for i: int in [4, 6]:
		_hitbox(_limbs[i], "legs", Vector3(0.14, 0.32, 0.14), Vector3(0, -0.16, 0))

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

func eyes() -> Vector3:
	return global_position + Vector3.UP * lerpf(1.62, 1.08, _low)

# ---- Noticing -------------------------------------------------------------

func _clear(from: Vector3, to: Vector3) -> bool:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()

func _notice(dt: float) -> void:
	var p: Player = game.player
	sees = false
	if p.active and p.health > 0.0:
		var to := p.eye() - eyes()
		var d := to.length()
		var off := absf(angle_difference(_facing, atan2(-to.x, -to.z)))
		var cone := deg_to_rad(115.0 if state == FIGHT else 68.0)
		if d < Tune.SIGHT and (off < cone or d < 2.5) and (_clear(eyes(), p.eye()) or _clear(eyes(), p.chest())):
			var rate := lerpf(5.0, 0.55, clampf(d / Tune.SIGHT, 0.0, 1.0))
			if p.crouched:
				rate *= 0.55
			if Vector2(p.velocity.x, p.velocity.z).length() < 0.5:
				rate *= 0.75
			if off > deg_to_rad(35.0):
				rate *= 0.5
			if state != PATROL:
				rate *= 3.0
			notice = minf(1.0, notice + rate * dt)
			sees = notice >= 1.0
			if notice > 0.35 and state == PATROL:
				_facing = lerp_angle(_facing, atan2(-to.x, -to.z), 0.25)
				_wait = maxf(_wait, 0.8)
		else:
			notice = maxf(0.0, notice - dt * 0.25)
	if sees:
		_last_seen = p.global_position
		_since_seen = 0.0
		if state != FIGHT:
			_react = info.react * randf_range(0.8, 1.25)
			_settled = 0.0
			state = FIGHT
			_path.clear()
			_plan = 0.6
			game.call_help(self, _last_seen)
	else:
		_since_seen += dt

## Someone fired, ran past or shouted at `where`.
func hear(where: Vector3, sure: bool) -> void:
	if state == DEAD or state == FIGHT:
		return
	_last_seen = where
	if sure and game.hunters() < Tune.HUNTERS:
		state = SEARCH
		_busy = randf_range(0.3, 1.1)
		_go(where + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
	else:
		# Too many already went. Turn to face it and hold.
		_wait = maxf(_wait, randf_range(4.0, 8.0))
		_path.clear()
	_turn_to(where)

func _turn_to(where: Vector3) -> void:
	_facing = atan2(-(where.x - global_position.x), -(where.z - global_position.z))

func hit(part: String, damage: float, along: Vector3) -> bool:
	if state == DEAD:
		return false
	hp -= damage * (Tune.HEAD if part == "head" else (Tune.LEGS if part == "legs" else 1.0))
	_hurt = 1.0
	_settled = 0.0
	if hp <= 0.0:
		_die(along)
		return true
	notice = 1.0
	_last_seen = game.player.global_position
	_since_seen = 0.0
	if state != FIGHT:
		state = FIGHT
		_react = info.react * 0.7
		game.call_help(self, _last_seen)
	_plan = minf(_plan, 0.15)
	return false

func _die(along: Vector3) -> void:
	state = DEAD
	collision_layer = 0
	_collider.disabled = true
	for a in _boxes:
		a.collision_layer = 0
	_flash.visible = false
	_fall_way = Vector3(along.x, 0, along.z).normalized()
	var side := _fall_way.cross(Vector3.UP)
	_fall_turn = -side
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
			_speed = 2.6
			if _path.is_empty() or _follow(dt):
				_path.clear()
				_speed = 0.0
				if _look_wait < 0.0:
					_look_wait = randf_range(0.8, 1.6)
					_facing += randf_range(-1.6, 1.6)
				_look_wait -= dt
				if _since_seen > 16.0 and _busy < -14.0:
					state = PATROL
					notice = 0.0
		FIGHT:
			_fight(dt)

func _fight(dt: float) -> void:
	_plan -= dt
	_react -= dt
	_cool -= dt
	if _busy > 0.0 and _mag == 0:
		if _busy < 0.1:
			_mag = 30
		_duck = true
		return
	if sees or _since_seen < 0.7:
		_settled += dt
		_turn_to(_last_seen)
		if not _path.is_empty():
			_speed = 3.3
			_duck = false
			if _follow(dt):
				_plan = randf_range(1.5, 3.2)
			_turn_to(_last_seen)
		if _react <= 0.0 and sees:
			_shoot()
		if _plan <= 0.0 and _path.is_empty():
			_plan = randf_range(2.6, 5.0)
			if randf() < 0.65:
				_take_cover()
			else:
				_duck = randf() < 0.5
	else:
		_settled = 0.0
		if not _path.is_empty():
			_speed = 3.3
			_duck = false
			_follow(dt)
			return
		# Ducked behind something: wait, peek, then come and look.
		if _duck and _since_seen > 1.6:
			_duck = false
		if _since_seen > 3.5 + float(get_index() % 3):
			if game.hunters() <= Tune.HUNTERS:
				state = SEARCH
				_busy = 0.0
				_go(_last_seen)
			elif _since_seen > 14.0:
				state = PATROL
				notice = 0.0

func _take_cover() -> void:
	var threat: Vector3 = game.player.eye()
	var best := Vector3.INF
	var score := 1e9
	var spots: Array[Vector3] = game.world.cover
	for i in 26:
		var c := spots[randi() % spots.size()]
		var d := c.distance_to(global_position)
		if d > 14.0 or d < 1.0 or c.distance_to(threat) < 6.0:
			continue
		# Hidden when crouched, able to shoot when standing.
		if _clear(threat, c + Vector3.UP * 0.8) or not _clear(threat, c + Vector3.UP * 1.6):
			continue
		var s := d + absf(c.distance_to(threat) - 16.0) * 0.4
		if s < score:
			score = s
			best = c
	if best != Vector3.INF:
		_go(best)
	else:
		_go(global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)))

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
	velocity = way.normalized() * _speed
	return false

func _shoot() -> void:
	if _cool > 0.0 or absf(angle_difference(rotation.y, _facing)) > 0.35:
		return
	if _left <= 0:
		_left = info.burst + randi_range(-1, 2)
		_cool = randf_range(0.45, 1.1)
		return
	_left -= 1
	_mag -= 1
	_cool = 1.0 / Tune.GUN.rate * 1.15
	if _mag <= 0:
		_mag = 0
		_busy = 2.6
	_kick = 1.0
	_flash_time = 0.045
	_flash.rotation.z = randf() * TAU
	# They start wide, then settle, and moving targets are harder.
	var p: Player = game.player
	var spread: float = info.spread + 2.8 * exp(-_settled * 1.3) + p.velocity.length() * 0.22 + _hurt * 1.5 + (1.2 if _speed > 0.0 else 0.0)
	var from := eyes() + Vector3.DOWN * 0.12
	var goal := p.chest() if _clear(from, p.chest()) else p.eye()
	var along := (goal - from).normalized()
	var x := along.cross(Vector3.UP).normalized()
	var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * deg_to_rad(spread)
	along = (along + x * off.x + x.cross(along) * off.y).normalized()
	game.enemy_shot(self, from, along, _gun.global_transform * Vector3(0, 0.028, -0.62))

var _flash_time := 0.0

# ---- Moving ---------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if state == DEAD:
		return
	_hurt = maxf(0.0, _hurt - dt * 1.6)
	velocity = Vector3.ZERO
	if game.running:
		_notice(dt)
		_think(dt)
	if velocity != Vector3.ZERO:
		move_and_slide()
		global_position.y = 0.0
		var before := _stride
		_stride += velocity.length() * dt * 1.75
		if floori(_stride / PI) != floori(before / PI) and global_position.distance_to(game.player.global_position) < 26.0:
			var ground := "step_hard%d" if game.world.is_hard(global_position) else "step_dirt%d"
			game.sfx.at(ground % (randi() % 3), global_position, -5.0 if _speed > 2.0 else -11.0, 2.5)

func _process(dt: float) -> void:
	if state == DEAD and _fall >= 1.0:
		return
	_flash_time -= dt
	_flash.visible = _flash_time > 0.0 and state != DEAD
	_kick = maxf(0.0, _kick - dt * 10.0)
	rotation.y = lerp_angle(rotation.y, _facing, minf(1.0, dt * 9.0)) if state != DEAD else rotation.y
	_low = lerpf(_low, 1.0 if _duck else 0.0, minf(1.0, dt * 7.0))
	_raise = lerpf(_raise, 1.0 if state == FIGHT else (0.55 if state == SEARCH else 0.0), minf(1.0, dt * 6.0))
	var goal := 0.0
	if state == FIGHT:
		var to: Vector3 = game.player.chest() - eyes()
		goal = atan2(to.y, Vector2(to.x, to.z).length())
	_pitch = lerpf(_pitch, goal, minf(1.0, dt * 8.0))
	if state == DEAD:
		_fall = minf(1.0, _fall + dt * 1.55)
	_pose()

func _pose() -> void:
	var down := _fall * _fall
	var going := minf(1.0, velocity.length() / 1.3) if state != DEAD else 0.0
	var fast := clampf(velocity.length() / 3.3, 0.0, 1.0)
	var bounce := absf(sin(_stride)) * 0.03 * going
	var hip := lerpf(0.93, 0.56, _low) - 0.02 * going + bounce
	hip = lerpf(hip, 0.15, down)
	var b := global_basis
	var lean := Basis.from_euler(Vector3(-0.1 - 0.18 * _low - 0.12 * fast + 0.1 * _hurt, 0.3 * _raise, sin(_stride) * 0.03 * going))
	var fallen := Basis(_fall_turn, -down * 1.45)
	_hips.global_transform = Transform3D(fallen * b * lean, global_position + Vector3.UP * hip + _fall_way * down * 0.3)
	_head.rotation = Vector3(_pitch * 0.6 + 0.1 * _low, -0.3 * _raise, 0) + Vector3(0.5, 0.6, 0.2) * down
	# The gun: across the chest, or up at the shoulder.
	var rest := Transform3D(Basis.from_euler(Vector3(-0.55, 0.95, 0.1)), Vector3(0.1, 0.27, -0.24))
	var up := Transform3D(Basis.from_euler(Vector3(_pitch, 0, 0)), Vector3(0.09, lerpf(0.62, 0.56, _low), -0.34 + _kick * 0.03))
	var hold := rest.interpolate_with(up, _raise)
	var body := Transform3D(fallen * b, _hips.global_position)
	var gun := body * hold
	if down > 0.0:
		var ground := Transform3D(b * Basis.from_euler(Vector3(0, 0.7, PI / 2)), global_position + _fall_way * 0.2 + b.x * 0.75 + Vector3.UP * 0.07)
		gun = gun.interpolate_with(ground, down)
	_gun.global_transform = gun
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var swing := _stride + (0.0 if side == 0 else PI)
		var root := _hips.global_transform * Vector3(s * 0.095, -0.05, 0)
		var foot := b * Vector3(s * (0.12 + 0.05 * _low), 0.09, 0.0)
		foot += b * Vector3(0, maxf(0.0, cos(swing)) * 0.17, sin(swing) * -0.36 - (0.1 * s * _low)) * going
		foot += b * Vector3(0, 0, s * 0.1 * (1.0 - going))
		if down > 0.0:
			foot += (_fall_way * -0.35 + b.x * s * 0.14) * down
		Models.reach(_limbs[side * 2], _limbs[side * 2 + 1], THIGH, SHIN, root, global_position + foot, -b.z + Vector3.UP * down * 0.6 + b.x * s * 0.25)
		var shoulder := _torso.global_transform * Vector3(s * 0.235, 0.45, 0)
		var grip := gun * (Vector3(-0.02, -0.02, -0.27) if side == 0 else Vector3(0.0, -0.08, 0.04))
		if down > 0.0:
			var limp := _torso.global_transform * Vector3(s * 0.62, 0.55 - 0.3 * side, 0.02)
			limp.y = maxf(0.08, limp.y)
			grip = grip.lerp(limp, minf(1.0, down * 2.0))
		Models.reach(_limbs[4 + side * 2], _limbs[5 + side * 2], ARM, ARM, shoulder, grip, b * Vector3(s * 0.7, -1.0, 0.25))
