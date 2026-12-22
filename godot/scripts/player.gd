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
var body := Body.new()
var health: float:
	get:
		return body.health()
var stamina := 9.0
var medkits := 1
var bandages := 3
var mag := 30
var spare := 90
var yaw := 0.0
var pitch := 0.0
var aim := 0.0
var crouched := false
var running := false
var healing := 0.0
## What is being used: "medkit" or "bandage".
var using := ""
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
var _reload_full := 2.1
## Nothing left in the gun, so the bolt has to be worked too.
var _empty := false
var searching := false
var _reach := 0.0
var _roll := 0.0
var _falling := 0.0
var _was := Vector3.ZERO
var _shake := 0.0
var _was_down := false

var _gun: Node3D
var _mag: Node3D
var _bolt: Node3D
var _dot: MeshInstance3D
var _flash: MeshInstance3D
var _left: Node3D
var _right: Node3D
var _roll_of_cloth: Node3D
var _wraps: Array[Node3D] = []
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
	var glove := Color(0.31, 0.29, 0.25)
	var sleeve := Color(0.25, 0.27, 0.2)
	_right = Models.part("hand_r", func(b: Blocks) -> void:
		b.box(Vector3(0.026, -0.068, 0.04), Vector3(0.026, 0.085, 0.075), glove)
		b.box(Vector3(0, -0.07, 0.068), Vector3(0.06, 0.08, 0.024), glove)
		for i in 3:
			b.box(Vector3(0.0, -0.057 - i * 0.022, -0.002), Vector3(0.052, 0.02, 0.022), glove * (1.15 - i * 0.08))
			b.box(Vector3(-0.024, -0.057 - i * 0.022, 0.016), Vector3(0.016, 0.02, 0.05), glove * (1.15 - i * 0.08))
		b.box(Vector3(0.024, -0.03, -0.028), Vector3(0.016, 0.018, 0.07), glove * 1.1)
		b.box(Vector3(-0.022, -0.028, 0.045), Vector3(0.018, 0.02, 0.06), glove * 1.1))
	camera.add_child(_right)
	_left = Models.part("hand_l", func(b: Blocks) -> void:
		b.box(Vector3(0, -0.034, 0), Vector3(0.062, 0.03, 0.095), glove)
		b.box(Vector3(-0.034, -0.012, 0.008), Vector3(0.018, 0.045, 0.07), glove)
		b.box(Vector3(-0.034, 0.018, -0.012), Vector3(0.017, 0.022, 0.055), glove * 1.12)
		for i in 4:
			b.box(Vector3(0.034, -0.008, -0.034 + i * 0.023), Vector3(0.017, 0.05, 0.02), glove * (1.15 - i * 0.06)))
	camera.add_child(_left)
	var cuff := func(b: Blocks) -> void:
		b.box(Vector3(0, -0.29, 0), Vector3(0.082, 0.05, 0.088), sleeve * 0.75)
		b.box(Vector3(0, -0.12, 0), Vector3(0.094, 0.03, 0.1), sleeve * 0.85)
	for i in 4:
		var part := Models.limb("own_upper" if i % 2 == 0 else "own_fore", 0.34, 0.1 if i % 2 == 0 else 0.078, sleeve, Callable() if i % 2 == 0 else cuff)
		camera.add_child(part)
		_arms.append(part)
	# A bandage: the roll in one hand and the turns it leaves on the other arm.
	var cloth := Color(0.52, 0.51, 0.47)
	_roll_of_cloth = Models.part("cloth", func(b: Blocks) -> void:
		b.tube(Vector3.ZERO, 0.026, 0.055, cloth, 9)
		b.tube(Vector3.ZERO, 0.009, 0.057, cloth * 0.5, 6))
	_roll_of_cloth.position = Vector3(-0.03, -0.05, -0.02)
	_right.add_child(_roll_of_cloth)
	_roll_of_cloth.visible = false
	for i in 6:
		var turn := Models.part("wrap%d" % (i % 2), func(b: Blocks) -> void:
			b.box(Vector3.ZERO, Vector3(0.088 + 0.002 * (i % 2), 0.03, 0.094 + 0.002 * (i % 2)), cloth * (0.92 + 0.08 * (i % 2)), "", Basis(Vector3.FORWARD, 0.12)))
		turn.position.y = -0.15 - i * 0.026
		turn.visible = false
		_arms[3].add_child(turn)
		_wraps.append(turn)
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
	for node: Node in camera.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func reset(at: Vector3, turn: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	yaw = turn
	pitch = 0.0
	body = Body.new(Tune.PLAYER.armor, Tune.PLAYER.helmet)
	stamina = Tune.PLAYER.stamina
	medkits = Tune.PLAYER.medkits
	bandages = Tune.PLAYER.bandages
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
	_was = at
	_falling = 0.0
	searching = false
	_lower = 1.0
	for turn_of in _wraps:
		turn_of.visible = false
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
		heal("medkit")
	elif event.is_action_pressed("bandage"):
		heal("bandage")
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
		_empty = mag == 0
		_reload_full = Tune.GUN.reload_empty if _empty else Tune.GUN.reload
		reloading = _reload_full
		_reload_step = 0
		game.sfx.near("handle", -13.0)

func heal(with: String) -> void:
	var left := medkits if with == "medkit" else bandages
	if healing > 0.0 or reloading > 0.0 or left <= 0 or (body.bleeding == 0 and health > 99.0):
		return
	using = with
	healing = Tune.PLAYER.heal_time
	for turn in _wraps:
		turn.visible = false
	game.sfx.near("heal", -4.0)

func _physics_process(dt: float) -> void:
	_was = global_position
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
	running = want_run and not crouched and not _winded and is_on_floor() and body.lost("leg") == 0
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
	speed *= [1.0, 0.65, 0.45][body.lost("leg")]
	if body.armor != "":
		speed *= Body.ARMORS[body.armor].slow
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
		if game.dying > 0.0:
			_collapse(dt)
		return
	if body.bleeding > 0:
		body.bleed(dt)
		if body.dead():
			_fall_over("")
			return
	_cool -= dt
	_bloom = maxf(0.0, _bloom - dt * 5.0)
	var wants_aim := _held("aim") and reloading <= 0.0 and healing <= 0.0 and not running
	aim = move_toward(aim, 1.0 if wants_aim else 0.0, dt / (Tune.GUN.aim_time * (1.0 + body.lost("arm") * 0.8)))
	if healing > 0.0:
		healing -= dt
		if healing <= 0.0:
			if using == "medkit":
				medkits -= 1
				body.mend(Tune.PLAYER.heal)
			else:
				bandages -= 1
				body.mend(Tune.PLAYER.bandage)
	if reloading > 0.0:
		_reload_tick(dt)
	elif _held("fire") and not running and healing <= 0.0 and not searching:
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
## Leans the view a little with whatever the hands are doing.
var _tilt := 0.0

func _reload_tick(dt: float) -> void:
	reloading -= dt * (1.0 - 0.25 * body.lost("arm"))
	var t: float = _reload_full - reloading
	if _reload_step == 0 and t > 0.42:
		_reload_step = 1
		game.sfx.near("mag_out", -9.0)
		if _empty:
			# Nothing worth keeping: let it fall.
			var old: Node3D = _mag.duplicate()
			_gun.add_child(old)
			game.fx.drop(old, velocity + camera.global_basis * Vector3(-0.3, -0.9, 0.1))
	elif _reload_step == 1 and t > 1.22:
		_reload_step = 2
		game.sfx.near("mag_in", -8.0)
		var take := mini(Tune.GUN.mag - mag, spare)
		mag += take
		spare -= take
	elif _reload_step == 2 and _empty and t > 1.72:
		_reload_step = 3
		game.sfx.near("bolt_pull", -9.0)
	elif _reload_step == 3 and t > 1.9:
		_reload_step = 4
		game.sfx.near("bolt_home", -7.0)

func _shoot() -> void:
	_cool = maxf(_cool, -0.02) + 1.0 / Tune.GUN.rate
	mag -= 1
	shots += 1
	var going := Vector2(velocity.x, velocity.z).length() / Tune.PLAYER.walk
	var spread: float = lerpf(Tune.GUN.hip_spread + _bloom, Tune.GUN.aim_spread + _bloom * 0.12, aim) + going * Tune.GUN.move_spread * lerpf(1.0, 0.25, aim) + body.lost("arm") * lerpf(1.2, 0.5, aim)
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
	_roll = randf_range(-1.0, 1.0)
	_flash.visible = true
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.75, 1.25)
	_flash_time = 0.035
	var port := _gun.global_transform * Vector3(0.03, 0.04, -0.05)
	game.fx.shell(port, b.x * randf_range(1.6, 2.4) + b.y * randf_range(1.2, 2.0) + velocity)
	game.fx.puff(_flash.global_position, along * 1.5 + Vector3.UP * 0.3, 0.05, 0.4, Color(0.6, 0.6, 0.58, 0.16), 0.5)
	fired.emit()

var _flash_time := 0.0
var turn_shake := Vector2.ZERO

## Which part of you a round struck, from where it landed.
func part_at(where: Vector3) -> String:
	var up := (where.y - global_position.y) / (_shape.height * 0.97)
	var across := Basis(Vector3.UP, yaw).x.dot(where - global_position)
	if up > 0.87:
		return "head"
	if up < 0.48:
		return "leg_r" if across > 0.0 else "leg_l"
	if absf(across) > 0.21:
		return "arm_r" if across > 0.0 else "arm_l"
	return "chest" if up > 0.64 else "stomach"

func take_hit(part: String, damage: float, pen: float, from: Vector3, by: String) -> void:
	if not active or body.dead():
		return
	var out := body.hit(part, damage, pen)
	_shake = 0.6 if out.stopped else 1.0
	_punch += Vector2(randf_range(-0.02, 0.02), 0.018)
	game.sfx.near("armor" if out.stopped else "hurt", -3.0)
	if out.broke != "":
		game.hud.note("Your %s is worn out" % out.broke.to_lower())
	hurt.emit(from)
	if out.dead:
		_fall_over(by)

func _fall_over(by: String) -> void:
	active = false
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
	bob *= 1.0 + 0.9 * body.lost("leg")
	var jolt := Vector2(sin(Time.get_ticks_msec() * 0.071), cos(Time.get_ticks_msec() * 0.053)) * _shake * 0.007
	# Drawn between physics steps, so it stays smooth above 60 FPS.
	var lag := (_was - global_position) * (1.0 - Engine.get_physics_interpolation_fraction())
	camera.position = Vector3(bob.x * 0.018 * steady, _head + bob.y * 0.022 * steady - _land, 0) + Basis(Vector3.UP, -yaw) * lag
	rotation.y = yaw
	camera.rotation = Vector3(pitch + _punch.y + jolt.y + turn_shake.y, _punch.x + jolt.x + turn_shake.x, -bob.x * 0.004 * steady + _tilt)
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
	# A bad arm can't hold it still.
	var tremble := body.lost("arm") * 0.004
	turn_shake = Vector2(sin(breath * 5.3), cos(breath * 6.1)) * tremble
	at += Vector3(turn_shake.x, turn_shake.y, 0) * 0.4
	at += Vector3(-_sway.x, _sway.y, 0) * steady + Vector3(0, 0, _kick * (0.026 - 0.008 * ease_aim)) + Vector3.DOWN * _land * 0.4
	var turn := Vector3(_kick * 0.022 * steady + _sway.y * 1.2, _sway.x * -1.6 + _kick * _roll * 0.012, bob.x * 0.03 + _sway.x * -1.5 + _kick * _roll * 0.05) * steady
	var s := smoothstep(0.0, 1.0, _sprint)
	at += Vector3(-0.05, -0.05, 0.05) * s
	turn += Vector3(-0.42, 0.75, 0.22) * s
	at += Vector3(0.0, -0.05, 0.14) * _lower
	turn += Vector3(0.5, 0.25, 0.0) * _lower
	_reach = move_toward(_reach, 1.0 if searching else 0.0, dt * 4.0)
	var reach := smoothstep(0.0, 1.0, _reach)
	at += Vector3(0.06, -0.1, 0.03) * reach
	turn += Vector3(-0.35, 0.3, -0.25) * reach
	var rest := Vector3(0, 0, -0.3)
	var hand := rest
	var hand_turn := Vector3.ZERO
	var mag_at := Vector3.ZERO
	var mag_seen := true
	var bolt_at := 0.04 if _kick > 0.5 else 0.0
	var tilt := 0.0
	if reloading > 0.0:
		var t: float = _reload_full - reloading
		var on_mag := Vector3(-0.004, -0.135, -0.13)
		var fetch := Vector3(-0.12, -0.5, 0.16)
		var ready := on_mag + Vector3(-0.015, -0.1, 0.025)
		var handle := Vector3(-0.055, 0.06, -0.14)
		var end := _reload_full
		var tip: float = Enemy.keys(t, [[0.0, 0.0], [0.3, 1.0], [end - 0.5, 1.0], [end, 0.0]])
		# The gun gives a little each time something hits it.
		var pull := _bump(t, 0.44, 0.13)
		var seat := _bump(t, 1.22, 0.14)
		var slap := _bump(t, 1.42, 0.11)
		at += Vector3(-0.025, 0.035, 0.06) * tip + Vector3(0, -0.018 * pull + 0.026 * seat + 0.014 * slap, 0)
		turn += Vector3(0.3, 0.16, -0.52) * tip + Vector3(-0.05 * pull + 0.07 * seat + 0.04 * slap, 0, 0.05 * pull)
		turn.z += float(Enemy.keys(t, [[0.5, 0.0], [0.8, 0.12], [1.15, 0.0]]))
		tilt = tip * 0.016 - seat * 0.008
		var stops := [[0.0, rest], [0.3, on_mag], [0.42, on_mag], [0.7, fetch], [0.86, fetch], [1.1, ready], [1.22, on_mag], [1.3, on_mag], [1.37, on_mag + Vector3(0, -0.05, 0)], [1.42, on_mag]]
		if _empty:
			stops.append_array([[1.48, on_mag], [1.7, handle], [1.86, handle + Vector3(-0.01, 0, 0.075)], [1.94, handle + Vector3(-0.05, 0.02, 0.06)], [2.3, rest]])
			bolt_at = Enemy.keys(t, [[1.7, 0.0], [1.86, 0.075], [1.88, 0.075], [1.91, 0.0]])
			turn.z += float(Enemy.keys(t, [[1.45, 0.0], [1.7, 0.45], [1.95, 0.45], [2.2, 0.0]]))
			at.z += _bump(t, 1.86, 0.16) * 0.025
			# The bolt slams home
			turn.x -= _bump(t, 1.93, 0.08) * 0.05
		else:
			stops.append_array([[1.5, on_mag], [1.85, rest]])
		hand = Enemy.keys(t, stops)
		var grip := Vector3(0.35, 0.1, 0.5)
		hand_turn = Enemy.keys(t, [[0.0, Vector3.ZERO], [0.28, grip], [1.46, grip], [1.68, Vector3(0.1, 0.3, -1.1) if _empty else Vector3.ZERO], [1.95, Vector3(0.1, 0.3, -1.1) if _empty else Vector3.ZERO], [2.25, Vector3.ZERO]])
		if t > 0.42 and t < 1.22:
			mag_at = hand - on_mag
			mag_seen = t > 0.8 or (not _empty and t < 0.72)
	# Healing: the gun hangs while one hand winds a bandage round the other arm.
	var busy := 0.0
	var heal_t: float = Tune.PLAYER.heal_time - healing
	if healing > 0.0:
		busy = Enemy.keys(heal_t, [[0.0, 0.0], [0.4, 1.0], [2.75, 1.0], [3.2, 0.0]])
		at += Vector3(0.1, -0.34, 0.06) * busy
		turn += Vector3(-0.75, 0.35, 0.3) * busy
		tilt = -0.02 * busy
	_tilt = lerpf(_tilt, tilt, minf(1.0, dt * 14.0))
	_gun.transform = Transform3D(Basis.from_euler(turn), at)
	_mag.position = mag_at
	_mag.visible = mag_seen
	_bolt.position.z = bolt_at
	var gun := _gun.transform
	var left := gun * Transform3D(Basis.from_euler(hand_turn), hand)
	var right := gun
	if reach > 0.0:
		var pat := Vector3(sin(breath * 9.0) * 0.05, sin(breath * 13.0) * 0.025, 0)
		left = left.interpolate_with(Transform3D(Basis.from_euler(Vector3(-0.5, 0.2, 0.3)), Vector3(-0.06, -0.24, -0.5) + pat), reach)
	if busy > 0.0:
		var tug := _bump(heal_t, 2.45, 0.22)
		left = left.interpolate_with(Transform3D(Basis.from_euler(Vector3(0.35, -1.25, 0.2)), Vector3(0.1 - 0.02 * tug, -0.1 + sin(heal_t * 7.0) * 0.004, -0.43)), busy)
	_left.transform = left
	var world := camera.global_transform
	Models.reach(_arms[2], _arms[3], 0.34, 0.34, world * Vector3(-0.2, -0.36, -0.1).lerp(Vector3(-0.36, -0.2, -0.2), busy), world * (left * Vector3(-0.02, -0.05, 0.05)), world.basis * Vector3(-0.6, -1.0, 0.1))
	_roll_of_cloth.visible = busy > 0.3
	if busy > 0.0:
		var wound := smoothstep(0.55, 2.3, heal_t)
		for i in _wraps.size():
			_wraps[i].visible = _wraps[i].visible or wound > (i + 0.6) / _wraps.size()
		# Circle the forearm, creeping toward the wrist, then pull it tight.
		var arm := world.affine_inverse() * _arms[3].global_transform
		var angle := -wound * TAU * 3.0 + 0.6
		var ring := Vector3(cos(angle) * 0.1, -lerpf(0.14, 0.29, wound), sin(angle) * 0.1)
		var hold := arm * ring + Vector3(0.09, -0.02, 0.05) * _bump(heal_t, 2.45, 0.22)
		var facing := Basis.from_euler(Vector3(-0.2 + sin(angle) * 0.35, 0.5, 0.9 + cos(angle) * 0.4))
		right = right.interpolate_with(Transform3D(facing, hold - facing * Vector3(-0.03, -0.05, -0.02)), busy)
	_right.transform = right
	Models.reach(_arms[0], _arms[1], 0.34, 0.34, world * Vector3(0.21, -0.38, 0.06), world * (right * Vector3(0.012, -0.095, 0.095)), world.basis * Vector3(0.7, -1.0, 0.2))
	# The dot sits where the eye's line, parallel to the bore, crosses the glass.
	var eye_in_gun := _gun.transform.affine_inverse() * Vector3.ZERO
	_dot.position = Vector3(eye_in_gun.x, eye_in_gun.y, -0.075)
	_dot.visible = healing <= 0.0 and reloading <= 0.0 and absf(eye_in_gun.x) < 0.019 and absf(eye_in_gun.y - 0.114) < 0.023

## Rises to 1 at `peak` and falls away within `width` either side.
static func _bump(t: float, peak: float, width: float) -> float:
	var d := clampf(1.0 - absf(t - peak) / width, 0.0, 1.0)
	return d * d * (3.0 - 2.0 * d)

## Your own fall: knees first, then onto your side.
func _collapse(dt: float) -> void:
	_falling = minf(1.0, _falling + dt / 1.05)
	var knees := smoothstep(0.0, 0.45, _falling)
	var side := _falling * _falling
	var settle := _bump(_falling, 0.97, 0.12) * 0.04
	camera.position.y = lerpf(_head, 0.95, knees) - 0.72 * smoothstep(0.35, 1.0, _falling) + settle
	camera.rotation = Vector3(lerpf(pitch, -0.12, knees) + 0.25 * side, 0.3 * side, 1.15 * smoothstep(0.3, 1.0, _falling))
	camera.fov = lerpf(camera.fov, game.settings.fov, minf(1.0, dt * 6.0))
	_flash.visible = false
	for node: Node3D in [_gun, _left, _right] + _arms:
		node.position += Vector3(0.02, -0.9, 0.1) * dt * _falling
