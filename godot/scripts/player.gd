class_name Player
extends CharacterBody3D
## The person playing: moving, looking, shooting, healing and searching.

signal fired
signal hurt(from: Vector3)
signal died(by: String)

const STAND := 1.68
const CROUCH := 1.02
const HIP := Vector3(0.13, -0.185, -0.44)
const AIM := Vector3(0.0, -0.112, -0.27)

var game: Node
var active := false
var health := 100.0
var stamina := 9.0
var medkits := 2
var mag := 30
var spare := 90
var yaw := 0.0
var pitch := 0.0
var aim := 0.0
var crouched := false
var running := false
var healing := 0.0
var reloading := 0.0
var shots := 0
var hits := 0
## Lets a test drive the player without a keyboard.
var bot := {}

var camera := Camera3D.new()
var _head := STAND
var _shape := CapsuleShape3D.new()
var _collider := CollisionShape3D.new()
var _cool := 0.0
var _winded := false
var _punch := Vector2.ZERO
var _kick := 0.0
var _bloom := 0.0
var _sway := Vector2.ZERO
var _look := Vector2.ZERO
var _stride := 0.0
var _side := 1.0
var _lower := 0.0
var _sprint := 0.0
var _land := 0.0
var _reload_step := 0
var _shake := 0.0
var _was_down := false

var _gun: Node3D
var _mag: Node3D
var _bolt: Node3D
var _dot: MeshInstance3D
var _flash: MeshInstance3D
var _left: Node3D
var _arms: Array[Node3D] = []

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3
	_shape.radius = 0.32
	_shape.height = 1.8
	_collider.shape = _shape
	_collider.position.y = 0.9
	add_child(_collider)
	camera.near = 0.03
	camera.far = 190.0
	camera.position.y = STAND
	add_child(camera)
	_build_hands()

func _build_hands() -> void:
	_gun = Models.carbine()
	camera.add_child(_gun)
	_mag = _gun.get_node("Mag")
	_bolt = _gun.get_node("Bolt")
	var glove := Color(0.17, 0.165, 0.15)
	var sleeve := Color(0.25, 0.27, 0.2)
	var right := Models.part("hand_r", func(b: Blocks) -> void:
		b.box(Vector3(0.026, -0.068, 0.04), Vector3(0.026, 0.085, 0.075), glove)
		b.box(Vector3(0, -0.07, 0.068), Vector3(0.06, 0.08, 0.024), glove)
		for i in 3:
			b.box(Vector3(0.0, -0.057 - i * 0.022, -0.002), Vector3(0.052, 0.02, 0.022), glove * (1.15 - i * 0.08))
			b.box(Vector3(-0.024, -0.057 - i * 0.022, 0.016), Vector3(0.016, 0.02, 0.05), glove * (1.15 - i * 0.08))
		b.box(Vector3(0.024, -0.03, -0.028), Vector3(0.016, 0.018, 0.07), glove * 1.1)
		b.box(Vector3(-0.022, -0.028, 0.045), Vector3(0.018, 0.02, 0.06), glove * 1.1))
	_gun.add_child(right)
	_left = Models.part("hand_l", func(b: Blocks) -> void:
		b.box(Vector3(0, -0.034, 0), Vector3(0.062, 0.03, 0.095), glove)
		b.box(Vector3(-0.034, -0.012, 0.008), Vector3(0.018, 0.045, 0.07), glove)
		b.box(Vector3(-0.034, 0.018, -0.012), Vector3(0.017, 0.022, 0.055), glove * 1.12)
		for i in 4:
			b.box(Vector3(0.034, -0.008, -0.034 + i * 0.023), Vector3(0.017, 0.05, 0.02), glove * (1.15 - i * 0.06)))
	_gun.add_child(_left)
	var cuff := func(b: Blocks) -> void:
		b.box(Vector3(0, -0.29, 0), Vector3(0.082, 0.05, 0.088), sleeve * 0.75)
		b.box(Vector3(0, -0.12, 0), Vector3(0.094, 0.03, 0.1), sleeve * 0.85)
	for i in 4:
		var part := Models.limb("own_upper" if i % 2 == 0 else "own_fore", 0.34, 0.1 if i % 2 == 0 else 0.078, sleeve, Callable() if i % 2 == 0 else cuff)
		camera.add_child(part)
		_arms.append(part)
	# A collimated dot: it floats on the bore line, wherever your eye is.
	_dot = MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * 0.0021
	_dot.mesh = disc
	_dot.material_override = Looks.glow(Color(1.0, 0.16, 0.1))
	_gun.add_child(_dot)
	var star := SurfaceTool.new()
	star.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := TAU * i / 7.0
		var tip := Vector3(cos(a), sin(a), 0) * (0.13 if i % 2 == 0 else 0.075)
		var across := Vector3(-sin(a), cos(a), 0) * 0.018
		for p: Vector3 in [-across, tip, across]:
			star.set_color(Color.WHITE)
			star.add_vertex(p)
	for turn: float in [0.0, PI / 2]:
		var out := Vector3(cos(turn), sin(turn), 0) * 0.022
		for p: Vector3 in [-out, Vector3(0, 0, -0.24), out]:
			star.add_vertex(p)
	_flash = MeshInstance3D.new()
	_flash.mesh = star.commit()
	_flash.material_override = Looks.glow(Color(1.0, 0.72, 0.36, 0.95), true)
	_flash.position = Vector3(0, 0.028, -0.63)
	_flash.visible = false
	_gun.add_child(_flash)
	for node: Node in _gun.find_children("*", "MeshInstance3D", true, false) + _arms:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func reset(at: Vector3, turn: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	yaw = turn
	pitch = 0.0
	health = Tune.PLAYER.health
	stamina = Tune.PLAYER.stamina
	medkits = Tune.PLAYER.medkits
	mag = Tune.GUN.mag
	spare = Tune.GUN.spare
	aim = 0.0
	crouched = false
	healing = 0.0
	reloading = 0.0
	shots = 0
	hits = 0
	_punch = Vector2.ZERO
	_head = STAND
	_gun.visible = true
	for a in _arms:
		a.visible = true

func eye() -> Vector3:
	return camera.global_position

func chest() -> Vector3:
	return global_position + Vector3.UP * (_head * 0.72)

func _held(action: String) -> bool:
	return bot.get(action, false) if not bot.is_empty() else Input.is_action_pressed(action)

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Zoomed in, the same hand movement turns you less.
		var speed: float = game.settings.sensitivity * 0.0011 * camera.fov / 75.0
		yaw -= event.relative.x * speed
		pitch = clampf(pitch - event.relative.y * speed, -1.5, 1.5)
		_look += event.relative
	elif event.is_action_pressed("reload"):
		reload()
	elif event.is_action_pressed("medkit"):
		heal()
	elif event.is_action_pressed("crouch"):
		_toggle_crouch()

func _toggle_crouch() -> void:
	if crouched:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.UP * 1.85, 1)
		if get_world_3d().direct_space_state.intersect_ray(q):
			return
	crouched = not crouched

func reload() -> void:
	if reloading <= 0.0 and healing <= 0.0 and mag < Tune.GUN.mag and spare > 0:
		reloading = Tune.GUN.reload
		_reload_step = 0

func heal() -> void:
	if healing <= 0.0 and reloading <= 0.0 and medkits > 0 and health < Tune.PLAYER.health:
		healing = Tune.PLAYER.heal_time
		game.sfx.near("heal", -4.0)

func _physics_process(dt: float) -> void:
	if not active:
		return
	var move := Vector2.ZERO
	if bot.is_empty():
		move = Input.get_vector("left", "right", "forward", "back")
	else:
		move = bot.get("move", Vector2.ZERO)
	var want_run := _held("run") and move.y < -0.3 and healing <= 0.0 and not _held("aim")
	if want_run and crouched:
		_toggle_crouch()
	running = want_run and not crouched and not _winded and is_on_floor()
	if running:
		stamina -= dt
		if stamina <= 0.0:
			_winded = true
	else:
		stamina = minf(Tune.PLAYER.stamina, stamina + dt * Tune.PLAYER.stamina / Tune.PLAYER.rest)
		if stamina > 2.0:
			_winded = false
	var speed: float = Tune.PLAYER.run if running else (Tune.PLAYER.sneak if crouched else Tune.PLAYER.walk)
	speed *= lerpf(1.0, Tune.PLAYER.aiming, aim)
	if healing > 0.0:
		speed *= 0.5
	var wish := Basis(Vector3.UP, yaw) * Vector3(move.x, 0, move.y) * speed
	var grip := 11.0 if is_on_floor() else 1.6
	velocity.x = lerpf(velocity.x, wish.x, minf(1.0, grip * dt))
	velocity.z = lerpf(velocity.z, wish.z, minf(1.0, grip * dt))
	if is_on_floor():
		if _was_down:
			_land = clampf(-_fall * 0.02, 0.0, 0.12)
			game.sfx.near("step_dirt0", -8.0)
		_was_down = false
		if _held("jump") and not crouched and stamina > 0.8:
			velocity.y = Tune.PLAYER.jump
			stamina -= 0.8
	else:
		_was_down = true
		_fall = velocity.y
		velocity.y -= 11.0 * dt
	move_and_slide()
	_shape.height = 1.2 if crouched else 1.8
	_collider.position.y = _shape.height / 2
	_steps(dt)

var _fall := 0.0

func _steps(dt: float) -> void:
	var going := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or going < 0.5:
		return
	var before := _stride
	_stride += going * dt * (1.15 if running else 1.45)
	if floori(_stride / PI) != floori(before / PI):
		var pave := game.world.is_hard(global_position) as bool
		var loud := -8.0 if running else (-25.0 if crouched else -15.0)
		game.sfx.near(("step_hard%d" if pave else "step_dirt%d") % (randi() % 3), loud)
		game.noise(global_position, Tune.NOISE.run if running else (Tune.NOISE.sneak if crouched else Tune.NOISE.walk))

func _process(dt: float) -> void:
	if not active:
		return
	_cool -= dt
	_bloom = maxf(0.0, _bloom - dt * 5.0)
	var wants_aim := _held("aim") and reloading <= 0.0 and healing <= 0.0 and not running
	aim = move_toward(aim, 1.0 if wants_aim else 0.0, dt / Tune.GUN.aim_time)
	if healing > 0.0:
		healing -= dt
		if healing <= 0.0:
			medkits -= 1
			health = minf(Tune.PLAYER.health, health + Tune.PLAYER.heal)
	if reloading > 0.0:
		_reload_tick(dt)
	elif _held("fire") and not running and healing <= 0.0:
		if _cool <= 0.0:
			if mag > 0:
				_shoot()
			elif not _dry:
				game.sfx.near("dry", -8.0)
				_dry = true
				reload()
	if not _held("fire"):
		_dry = false
	_view(dt)

var _dry := false

func _reload_tick(dt: float) -> void:
	reloading -= dt
	var t: float = 1.0 - reloading / Tune.GUN.reload
	if _reload_step == 0 and t > 0.18:
		_reload_step = 1
		game.sfx.near("mag_out", -9.0)
	elif _reload_step == 1 and t > 0.6:
		_reload_step = 2
		game.sfx.near("mag_in", -8.0)
		var take := mini(Tune.GUN.mag - mag, spare)
		mag += take
		spare -= take
	elif _reload_step == 2 and t > 0.8:
		_reload_step = 3
		game.sfx.near("bolt", -9.0)

func _shoot() -> void:
	_cool = maxf(_cool, -0.02) + 1.0 / Tune.GUN.rate
	mag -= 1
	shots += 1
	var going := Vector2(velocity.x, velocity.z).length() / Tune.PLAYER.walk
	var spread: float = lerpf(Tune.GUN.hip_spread + _bloom, Tune.GUN.aim_spread + _bloom * 0.12, aim) + going * Tune.GUN.move_spread * lerpf(1.0, 0.25, aim)
	var b := camera.global_basis
	var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * deg_to_rad(spread)
	var along := (-b.z + b.x * tan(off.x) + b.y * tan(off.y)).normalized()
	game.player_shot(eye(), along, _flash.global_position)
	_bloom = minf(_bloom + 0.45, 2.4)
	# Part of the kick is yours to pull back down, and part settles by itself.
	var up: float = deg_to_rad(Tune.GUN.kick_up) * randf_range(0.8, 1.2) * (0.8 if crouched else 1.0)
	var side: float = deg_to_rad(Tune.GUN.kick_side) * randf_range(-1.0, 1.0)
	pitch = minf(1.5, pitch + up * 0.5)
	yaw += side * 0.6
	_punch += Vector2(side * 0.5, up * 0.8)
	_kick = 1.0
	_flash.visible = true
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.75, 1.25)
	_flash_time = 0.035
	var port := _gun.global_transform * Vector3(0.03, 0.04, -0.05)
	game.fx.shell(port, b.x * randf_range(1.6, 2.4) + b.y * randf_range(1.2, 2.0) + velocity)
	game.fx.puff(_flash.global_position, along * 1.5 + Vector3.UP * 0.3, 0.05, 0.4, Color(0.6, 0.6, 0.58, 0.16), 0.5)
	fired.emit()

var _flash_time := 0.0

func take_hit(damage: float, from: Vector3, by: String) -> void:
	if not active or health <= 0.0:
		return
	health -= damage
	_shake = 1.0
	_punch += Vector2(randf_range(-0.02, 0.02), 0.018)
	game.sfx.near("hurt", -3.0)
	hurt.emit(from)
	if health <= 0.0:
		health = 0.0
		died.emit(by)

func near_miss() -> void:
	_shake = maxf(_shake, 0.45)
	game.sfx.near("whiz", -7.0, 0.12)

func _view(dt: float) -> void:
	_head = lerpf(_head, CROUCH if crouched else STAND, minf(1.0, dt * 10.0))
	_punch = _punch.lerp(Vector2.ZERO, minf(1.0, dt * 9.0))
	_kick = maxf(0.0, _kick - dt * 11.0)
	_shake = maxf(0.0, _shake - dt * 3.0)
	_land = lerpf(_land, 0.0, minf(1.0, dt * 8.0))
	_flash_time -= dt
	if _flash_time < 0.0:
		_flash.visible = false
	var going := clampf(Vector2(velocity.x, velocity.z).length() / Tune.PLAYER.walk, 0.0, 1.7) if is_on_floor() else 0.0
	var ease_aim := smoothstep(0.0, 1.0, aim)
	var steady := 1.0 - ease_aim * 0.82
	var bob := Vector2(sin(_stride) * 0.5, -absf(cos(_stride))) * going
	var jolt := Vector2(sin(Time.get_ticks_msec() * 0.071), cos(Time.get_ticks_msec() * 0.053)) * _shake * 0.007
	camera.position = Vector3(bob.x * 0.018 * steady, _head + bob.y * 0.022 * steady - _land, 0)
	rotation.y = yaw
	camera.rotation = Vector3(pitch + _punch.y + jolt.y, _punch.x + jolt.x, -bob.x * 0.004 * steady)
	camera.fov = lerpf(game.settings.fov, game.settings.fov * 0.7, ease_aim) + (3.0 if running else 0.0) * _sprint
	# The gun: hip or aimed, carried low when running or against a wall.
	_sprint = move_toward(_sprint, 1.0 if running else 0.0, dt * 5.0)
	var q := PhysicsRayQueryParameters3D.create(eye(), eye() - camera.global_basis.z * 0.95, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(q)
	var squeeze := 1.0 - clampf((eye().distance_to(wall.position) - 0.3) / 0.65, 0.0, 1.0) if wall else 0.0
	_lower = lerpf(_lower, squeeze, minf(1.0, dt * 12.0))
	_look = _look.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
	_sway = _sway.lerp(_look.limit_length(60.0) * 0.0007, minf(1.0, dt * 12.0))
	var breath := Time.get_ticks_msec() * 0.001
	var at := HIP.lerp(AIM, ease_aim)
	at += Vector3(bob.x * 0.016, bob.y * 0.014 + sin(breath * 1.6) * 0.0018, 0) * steady
	at += Vector3(-_sway.x, _sway.y, 0) * steady + Vector3(0, 0, _kick * (0.026 - 0.008 * ease_aim)) + Vector3.DOWN * _land * 0.4
	var turn := Vector3(_kick * 0.022 * steady + _sway.y * 1.2, _sway.x * -1.6, bob.x * 0.03 + _sway.x * -1.5) * steady
	var s := smoothstep(0.0, 1.0, _sprint)
	at += Vector3(-0.05, -0.05, 0.05) * s
	turn += Vector3(-0.42, 0.75, 0.22) * s
	at += Vector3(0.0, -0.05, 0.14) * _lower
	turn += Vector3(0.5, 0.25, 0.0) * _lower
	if healing > 0.0:
		var down := smoothstep(0.0, 0.3, minf(Tune.PLAYER.heal_time - healing, healing))
		at += Vector3(0.05, -0.28, 0.05) * down
		turn += Vector3(-0.5, 0.2, 0.0) * down
	# Reloading: tip the gun, swap the magazine, work the bolt.
	var hand := Vector3(0, 0, -0.3)
	var mag_at := Vector3.ZERO
	var bolt_at := 0.0
	if reloading > 0.0:
		var t: float = 1.0 - reloading / Tune.GUN.reload
		var tip := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.88, 1.0, t))
		at += Vector3(-0.02, 0.025, 0.05) * tip
		turn += Vector3(0.22, 0.12, -0.5) * tip
		var on_mag := Vector3(0, -0.15, -0.135)
		var away := Vector3(-0.1, -0.42, 0.12)
		var gone := smoothstep(0.18, 0.34, t) * (1.0 - smoothstep(0.42, 0.6, t))
		mag_at = away * gone
		hand = hand.lerp(on_mag, smoothstep(0.03, 0.16, t))
		if t > 0.16:
			hand = on_mag + mag_at
		if t > 0.62:
			hand = on_mag.lerp(Vector3(-0.045, 0.07, -0.13), smoothstep(0.62, 0.74, t))
		if t > 0.75:
			bolt_at = smoothstep(0.75, 0.8, t) * (1.0 - smoothstep(0.82, 0.84, t)) * 0.06
			hand = Vector3(-0.045, 0.07, -0.13 + bolt_at)
		if t > 0.86:
			hand = Vector3(-0.045, 0.07, -0.13).lerp(Vector3(0, 0, -0.3), smoothstep(0.86, 0.98, t))
	elif _kick > 0.5:
		bolt_at = 0.04
	_gun.transform = Transform3D(Basis.from_euler(turn), at)
	_mag.position = mag_at
	_bolt.position.z = bolt_at
	_left.position = hand
	# The dot sits where the eye's line, parallel to the bore, crosses the glass.
	var eye_in_gun := _gun.transform.affine_inverse() * Vector3.ZERO
	_dot.position = Vector3(eye_in_gun.x, eye_in_gun.y, -0.075)
	_dot.visible = absf(eye_in_gun.x) < 0.019 and absf(eye_in_gun.y - 0.114) < 0.023
	var world := camera.global_transform
	var gun := _gun.global_transform
	Models.reach(_arms[0], _arms[1], 0.34, 0.34, world * Vector3(0.21, -0.38, 0.06), gun * Vector3(0.012, -0.095, 0.095), world.basis * Vector3(0.7, -1.0, 0.2))
	Models.reach(_arms[2], _arms[3], 0.34, 0.34, world * Vector3(-0.2, -0.36, -0.1), gun * (hand + Vector3(-0.02, -0.05, 0.05)), world.basis * Vector3(-0.6, -1.0, 0.1))
