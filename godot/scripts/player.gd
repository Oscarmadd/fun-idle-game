class_name Player
extends CharacterBody3D
## The person playing: moving, looking, shooting, healing and searching.

signal fired
signal hurt(from: Vector3)
signal died(by: String)

const STAND := 1.68
const CROUCH := 1.02
const KNEEL := 0.92
const AIM_AT := -0.31

var game: Node
var active := false
var body := Body.new()
var health: float:
	get:
		return body.health()
var stamina := 9.0
## What is being carried, and what the hideout and skills do for it.
var bag := Haul.new(Carry.empty_kit(Carry.grid(0, 0)))
var fx := {}
## Which weapon is in hand, "gun" or "second", and how it handles.
var slot := "gun"
var gun := {}
var stats := {}
var medkits: int:
	get:
		return Carry.count(bag, "medkit")
var bandages: int:
	get:
		return Carry.count(bag, "bandage")
var grenades: int:
	get:
		return Carry.count(bag, "grenade")
var mag: int:
	get:
		return gun.loaded.n if not gun.is_empty() else 0
var spare: int:
	get:
		return Carry.count(bag, _rounds(gun.loaded.type)) if not gun.is_empty() else 0
var yaw := 0.0
var pitch := 0.0
var aim := 0.0
var crouched := false
var running := false
var healing := 0.0
var heal_full := 1.0
## What is being used: "medkit" or "bandage".
var using := ""
var reloading := 0.0
var shots := 0
var hits := 0
var walked := 0.0
var treated := 0
var damage_taken := 0.0
## What the hands are busy with, or empty: { t, look, right, left }. The points are places in the world to reach for.
var work := {}
## How many times the glass in use magnifies, or 1.
var zoom := 1.0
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
## The gun's weight: it trails behind when you move off, stop, land or fire, and swings past before it settles.
var _heft := Vector3.ZERO
var _heft_speed := Vector3.ZERO
var _twist := Vector3.ZERO
var _twist_speed := Vector3.ZERO
var _pace := Vector3.ZERO
## Seconds since you last did anything with the gun. It sinks a little when nothing is going on.
var _idle := 0.0
var _slack := 0.0
var _sway := Vector2.ZERO
var _look := Vector2.ZERO
var _stride := 0.0
var _lower := 0.0
var _sprint := 0.0
var _land := 0.0
var _reload_step := 0
var _reload_full := 2.1
## The kind of round going in.
var _reload_type := "std"
## Nothing left in the gun, so the bolt has to be worked too.
var _empty := false
var _reach := 0.0
var _last_work := {}
var _roll := 0.0
var _falling := 0.0
var _was := Vector3.ZERO
var _shake := 0.0
var _was_down := false
## Counts down while one weapon goes away and the other comes up.
var _swap := 0.0
## Where the barrel points against where you look, in radians. Shots follow the barrel.
var wander := Vector2.ZERO
var _swing := Vector2.ZERO
var _next_slot := ""
## Counts up after each shot of a gun worked by hand, and through a grenade throw.
var _cycle := 9.0
var _throw := 9.0
var _pulled := false

var _gun: Node3D
var _spec := {}
var _eye_line := 0.09
var _mag: Node3D
var _bolt: Node3D
var _dot: MeshInstance3D
var _flash: MeshInstance3D
var _left: Node3D
## The shapes the left hand can take, one shown at a time.
var _shapes := {}
var _shape_now := ""
var _right: MeshInstance3D
var _roll_of_cloth: Node3D
var _bomb: Node3D
var _lamp := OmniLight3D.new()
var _torch := SpotLight3D.new()
## Night gear is switched on.
var goggles := false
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
	leaned.collision_layer = 0
	leaned.collision_mask = 0
	var out := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.15
	out.shape = ball
	leaned.add_child(out)
	add_child(leaned)
	camera.near = 0.03
	camera.far = 190.0
	camera.position.y = STAND
	add_child(camera)
	_build_hands()
	# A little light to see into boxes by.
	_lamp.omni_range = 2.4
	_lamp.light_color = Color(1.0, 0.93, 0.8)
	_lamp.position = Vector3(0.1, 0.15, -0.1)
	_lamp.visible = false
	camera.add_child(_lamp)
	_torch.spot_range = 45.0
	_torch.spot_angle = 27.0
	_torch.light_energy = 13.0
	_torch.spot_attenuation = 0.7
	_torch.spot_angle_attenuation = 0.6
	_torch.light_color = Color(1.0, 0.95, 0.84)
	_torch.position = Vector3(0.12, 0.1, 0)
	_torch.visible = false
	camera.add_child(_torch)

func _build_hands() -> void:
	var sleeve := Color(0.25, 0.27, 0.2)
	_right = Models.found("hand_r_kr5")
	camera.add_child(_right)
	_left = Node3D.new()
	_take_shape("hand_l_wrap")
	camera.add_child(_left)
	var cuff := func(b: Blocks) -> void:
		b.loft([[Vector3(0, -0.33, 0), 0.038, 0.04], [Vector3(0, -0.3, 0), 0.043, 0.045], [Vector3(0, -0.265, 0), 0.044, 0.046], [Vector3(0, -0.262, 0), 0.036, 0.038]], sleeve * 1.05, Looks.CLOTH, 20)
		# The dark inside of the sleeve, round the wrist.
		b.loft([[Vector3(0, -0.3595, 0), 0.0255, 0.0265], [Vector3(0, -0.352, 0), 0.0275, 0.0285]], sleeve * 0.12, Looks.CLOTH, 20)
		b.loft([[Vector3(0, -0.2, 0), 0.042, 0.045], [Vector3(0, -0.185, 0), 0.047, 0.05], [Vector3(0, -0.165, 0), 0.043, 0.046]], sleeve * 0.92, Looks.CLOTH, 20)
	for i in 4:
		var part := Models.limb("own_upper" if i % 2 == 0 else "own_fore", 0.34, 0.1 if i % 2 == 0 else 0.078, sleeve, Callable() if i % 2 == 0 else cuff, 20)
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
	# Something found, on its way to a pocket.
	_bomb = grenade()
	_left.add_child(_bomb)
	_bomb.visible = false
	# A collimated dot: it floats on the bore line, wherever your eye is.
	_dot = MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * 0.0021
	_dot.mesh = disc
	_dot.material_override = Looks.glow(Color(1.0, 0.16, 0.1))
	_flash = MeshInstance3D.new()
	_flash.mesh = Looks.fire_shape(0.2, 0.32)
	_flash.material_override = Looks.fire(0)
	_flash.visible = false
	for node: Node in camera.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Every gun has its own left hand, closed on that gun. They load the first time they are needed.
func _take_shape(what: String) -> void:
	if what == _shape_now:
		return
	if not _shapes.has(what):
		var made := Models.found(what)
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_left.add_child(made)
		_shapes[what] = made
	_shape_now = what
	for shape: String in _shapes:
		_shapes[shape].visible = shape == what

## Where the left hand rests on a gun, and which of its shapes it takes there.
static func rest_on(id: String, mods: Dictionary) -> Array:
	if mods.has("grip"):
		return ["hand_l_" + mods.grip, Transform3D(Basis.IDENTITY, Guns.under(id))]
	return ["hand_l_" + id, Transform3D(Basis.IDENTITY, Guns.spec(id).hold)]

## Both hands by themselves, on a gun.
static func hands_on(id: String, mods: Dictionary) -> Node3D:
	var both := Node3D.new()
	both.add_child(Models.found("hand_r_" + id))
	var how := rest_on(id, mods)
	var left := Models.found(how[0])
	left.transform = how[1]
	both.add_child(left)
	return both

static func grenade() -> Node3D:
	return Models.part("grenade", func(b: Blocks) -> void:
		b.tube(Vector3(0, 0, 0), 0.03, 0.075, Color(0.24, 0.28, 0.17), 8, 0.024)
		b.box(Vector3(0, 0.05, 0), Vector3(0.022, 0.03, 0.022), Models.METAL_LIGHT)
		b.box(Vector3(0.018, 0.035, 0), Vector3(0.008, 0.06, 0.016), Models.METAL))

func reset(at: Vector3, turn: float, kit: Dictionary, effects: Dictionary) -> void:
	global_position = at
	velocity = Vector3.ZERO
	yaw = turn
	pitch = 0.0
	bag = Haul.new(kit)
	fx = effects
	body = Body.new()
	body.spared = true
	dress()
	stamina = Tune.PLAYER.stamina
	aim = 0.0
	crouched = false
	healing = 0.0
	reloading = 0.0
	shots = 0
	hits = 0
	walked = 0.0
	treated = 0
	damage_taken = 0.0
	_punch = Vector2.ZERO
	_head = STAND
	_was = at
	_falling = 0.0
	work = {}
	_reach = 0.0
	_swap = 0.0
	_cycle = 9.0
	_throw = 9.0
	_pulled = false
	_lower = 1.0
	for v: String in ["_heft", "_heft_speed", "_twist", "_twist_speed", "_pace"]:
		set(v, Vector3.ZERO)
	for turn_of in _wraps:
		turn_of.visible = false
	draw("gun" if kit.gun != null else "second")
	for a in _arms:
		a.visible = true

# ---- Gear -----------------------------------------------------------------

func _night_gear() -> String:
	var worn: Variant = bag.kit.eyes
	return worn.id if worn != null else ""

## A torch gives you away.
func lit() -> bool:
	return _torch.visible

## Switches the torch or goggles. At night they start switched on.
func see_at_night(on: bool) -> void:
	var gear := _night_gear()
	goggles = on and gear != ""
	_torch.visible = goggles and gear == "torch"
	game.look_through(gear if goggles else "")

## Puts on whatever armor and helmet the kit says, as worn as they are.
func dress() -> void:
	var a: Variant = bag.kit.armor
	var h: Variant = bag.kit.helmet
	body.armor = a.id if a != null else ""
	body.armor_left = a.points if a != null else 0.0
	body.helmet = h.id if h != null else ""
	body.helmet_left = h.points if h != null else 0.0

## Takes a weapon in hand, or nothing if that slot is empty.
func draw(which: String) -> void:
	slot = which
	reloading = 0.0
	var item: Variant = bag.kit[which]
	gun = item if item != null else {}
	if _gun != null:
		for part: Node in [_dot, _flash]:
			if part.get_parent() != null:
				part.get_parent().remove_child(part)
		_gun.queue_free()
		_gun = null
	if gun.is_empty():
		stats = {}
		zoom = 1.0
		_gun = Node3D.new()
		_spec = Guns.spec("pm9")
		_mag = Node3D.new()
		_bolt = Node3D.new()
		_gun.add_child(_mag)
		_gun.add_child(_bolt)
	else:
		stats = Tune.handling(Data.gun_stats(gun), fx)
		_spec = Guns.spec(gun.id)
		_eye_line = Guns.eye_line(gun.id, gun.mods)
		zoom = { scope4 = 3.4, scope8 = 6.2 }.get(gun.mods.get("sight", ""), 1.0)
		_gun = Guns.build(gun.id, gun.mods)
		_right.mesh = load("res://models/hand_r_%s.res" % gun.id)
		_mag = _gun.get_node("Mag")
		_bolt = _gun.get_node("Bolt")
	_gun.add_child(_dot)
	_gun.add_child(_flash)
	_flash.position = Vector3(0, Guns.BORE, -Guns.muzzle(gun.id, gun.mods) - 0.01) if not gun.is_empty() else Vector3.ZERO
	_flash.visible = false
	camera.add_child(_gun)
	for node: Node in _gun.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## After the bag has been rearranged: a changed gun or attachment shows at once.
func refit() -> void:
	dress()
	if goggles and _night_gear() == "":
		see_at_night(false)
	if _swap > 0.0:
		return
	if bag.kit[slot] == null and bag.kit["second" if slot == "gun" else "gun"] != null:
		slot = "second" if slot == "gun" else "gun"
	draw(slot)

func swap_to(which: String) -> void:
	if which != slot and bag.kit[which] != null and healing <= 0.0 and _throw > 1.0 and work.is_empty():
		_next_slot = which
		_swap = Tune.PLAYER.swap
		reloading = 0.0
		game.sfx.near("handle", -12.0)

func _rounds(type: String) -> String:
	return Data.caliber(gun) + "_" + type

func eye() -> Vector3:
	return camera.global_position

func chest() -> Vector3:
	return global_position + Vector3.UP * (_head * 0.72)

func _held(action: String) -> bool:
	if not bot.is_empty():
		return bot.get(action, false)
	if game.bag_open and action in ["fire", "aim", "jump", "run"]:
		return false
	return Input.is_action_pressed(action)

func _unhandled_input(event: InputEvent) -> void:
	if not active or game.bag_open:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Zoomed in, the same hand movement turns you less.
		var speed: float = game.settings.sensitivity * 0.0011 * camera.fov / 75.0
		yaw -= event.relative.x * speed
		pitch = clampf(pitch - event.relative.y * speed, -1.5, 1.5)
		_look += event.relative * camera.fov / 75.0
	elif event.is_action_pressed("reload"):
		reload()
	elif event.is_action_pressed("rounds"):
		change_rounds()
	elif event.is_action_pressed("medkit"):
		heal("medkit")
	elif event.is_action_pressed("bandage"):
		heal("bandage")
	elif event.is_action_pressed("grenade"):
		throw()
	elif event.is_action_pressed("first"):
		swap_to("gun")
	elif event.is_action_pressed("other"):
		swap_to("second")
	elif event.is_action_pressed("wheel"):
		swap_to("second" if slot == "gun" else "gun")
	elif event.is_action_pressed("gear") and bag.kit.eyes != null:
		see_at_night(not goggles)
		game.sfx.near("dry", -10.0)
	elif event.is_action_pressed("crouch"):
		_toggle_crouch()

func _toggle_crouch() -> void:
	if crouched:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.UP * 1.85, 1)
		if get_world_3d().direct_space_state.intersect_ray(q):
			return
	crouched = not crouched

# ---- Loading, healing and throwing ----------------------------------------

func _free_hands() -> bool:
	return healing <= 0.0 and reloading <= 0.0 and _swap <= 0.0 and _throw > 1.0 and work.is_empty()

func reload(type := "") -> void:
	if gun.is_empty() or not _free_hands():
		return
	if type == "":
		type = gun.loaded.type
		if Carry.count(bag, _rounds(type)) == 0:
			# Out of those: anything else that fits, once the last of them are gone.
			for other: String in Data.all.ammo:
				if Carry.count(bag, _rounds(other)) > 0:
					type = other
					break
	if Carry.count(bag, _rounds(type)) == 0 or (type == gun.loaded.type and mag >= stats.mag):
		return
	_reload_type = type
	_empty = mag == 0
	_reload_full = stats.reload_empty if _empty else stats.reload
	if _by_hand():
		_reload_full = stats.reload * 1.25 / stats.mag
	reloading = _reload_full
	_reload_step = 0
	game.sfx.near("handle", -13.0)

## Swaps to the next kind of round in the bag that this gun takes.
func change_rounds() -> void:
	if gun.is_empty():
		return
	var types: Array = Data.all.ammo.keys()
	for i in range(1, types.size()):
		var type: String = types[(types.find(gun.loaded.type) + i) % types.size()]
		if Carry.count(bag, _rounds(type)) > 0:
			reload(type)
			return
	game.hud.note("No other rounds for this gun")

## Loads one round at a time, and can be cut short.
func _by_hand() -> bool:
	return _spec.get("works", "mag") == "shell"

func heal(with: String) -> void:
	var left := medkits if with == "medkit" else bandages
	if not _free_hands() or left <= 0 or (body.bleeding == 0 and health > 99.0):
		return
	using = with
	heal_full = Tune.PLAYER.heal_time * fx.healSpeed
	healing = heal_full
	for turn in _wraps:
		turn.visible = false
	game.sfx.near("heal", -4.0)

func throw() -> void:
	if _free_hands() and grenades > 0:
		_throw = 0.0
		_pulled = false
		game.sfx.near("bolt_pull", -14.0)

func _physics_process(dt: float) -> void:
	_was = global_position
	if not active:
		return
	var move := Vector2.ZERO
	if bot.is_empty():
		move = Input.get_vector("left", "right", "forward", "back")
	else:
		move = bot.get("move", Vector2.ZERO)
	var want_run := _held("run") and move.y < -0.3 and healing <= 0.0 and not _held("aim") and work.is_empty()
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
	speed *= lerpf(1.0, Tune.PLAYER.aiming, aim) * fx.get("pace", 1.0)
	if healing > 0.0:
		speed *= 0.5
	speed *= 1.0 - 0.3 * absf(lean)
	speed *= [1.0, 0.65, 0.45][body.lost("leg")]
	if body.armor != "":
		speed *= Body.ARMORS[body.armor].slow
	var wish := Basis(Vector3.UP, yaw) * Vector3(move.x, 0, move.y) * speed
	# You have weight: it takes a moment to get going, and another to stop.
	var grip := (7.0 if wish.length() > 0.1 else 9.0) if is_on_floor() else 1.2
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
	walked += going * dt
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
		body.bleed(dt * fx.get("bleed", 1.0))
		if body.dead():
			_fall_over("")
			return
	_cool -= dt
	_cycle += dt
	_bloom = maxf(0.0, _bloom - dt * 5.0)
	if _swap > 0.0:
		var before := _swap
		_swap -= dt
		if before > Tune.PLAYER.swap * 0.5 and _swap <= Tune.PLAYER.swap * 0.5:
			draw(_next_slot)
	_throw_tick(dt)
	var wants_aim := _held("aim") and _free_hands() and not running and not gun.is_empty()
	var aim_time: float = stats.get("aim_time", 0.2)
	aim = move_toward(aim, 1.0 if wants_aim else 0.0, dt / (aim_time * (1.0 + body.lost("arm") * 0.8)))
	if healing > 0.0:
		healing -= dt
		if healing <= 0.0:
			_treat()
	var fire := _held("fire")
	if reloading > 0.0:
		_reload_tick(dt)
		# A half-loaded shotgun is still a shotgun.
		if _by_hand() and fire and mag > 0:
			reloading = 0.0
	elif fire and not gun.is_empty() and not running and _free_hands():
		var held: bool = _dry or (_shot_held and not gun.id in Data.all.auto and bot.is_empty())
		if _cool <= 0.0 and not held:
			if mag > 0:
				_shoot()
				_shot_held = true
			else:
				game.sfx.near("dry", -8.0)
				_dry = true
				reload()
	if not fire:
		_dry = false
		_shot_held = false
	if not gun.is_empty() and _spec.has("cycles"):
		_work_bolt(dt)
	_view(dt)

var _dry := false
var _shot_held := false
## Leans the view a little with whatever the hands are doing.
var _tilt := 0.0
## How far you lean out: -1 is left, 1 is right.
var lean := 0.0
## Your head and shoulder while they are out past the rest of you, so they can be shot.
var leaned := StaticBody3D.new()

func _treat() -> void:
	if randf() >= fx.get("thrift", 0.0):
		Carry.take(bag, using, 1)
	body.mend(Tune.PLAYER.heal * fx.get("healAmount", 1.0) if using == "medkit" else Tune.PLAYER.bandage)
	treated += 1

func _throw_tick(dt: float) -> void:
	if _throw > 1.0:
		return
	var before := _throw
	_throw += dt / 0.95
	if before < 0.62 and _throw >= 0.62 and Carry.take(bag, "grenade", 1) == 1:
		var b := camera.global_basis
		game.throw_grenade(eye() - b.x * 0.2 - b.z * 0.4, (-b.z + b.y * 0.22).normalized() * Tune.GRENADE.throw + velocity * 0.6)
		game.sfx.near("search", -14.0, 0.2)

func _work_bolt(_dt: float) -> void:
	var full: float = 1.0 / stats.rate
	if _cycle > full * 0.3 and not _pulled:
		_pulled = true
		game.sfx.near("bolt_pull", -8.0)
		var b := camera.global_basis
		game.fx.shell(_gun.global_transform * Vector3(0.03, 0.04, -0.05), b.x * 2.0 + b.y * 1.4 + velocity)
	elif _pulled and _cycle > full * 0.62 and _cycle < 8.0:
		_cycle = 8.0
		game.sfx.near("bolt_home", -7.0)

func _reload_tick(dt: float) -> void:
	reloading -= dt * (1.0 - 0.25 * body.lost("arm"))
	if _by_hand():
		if reloading < _reload_full * 0.35 and _reload_step == 0:
			_reload_step = 1
			_unload_other()
			if Carry.take(bag, _rounds(_reload_type), 1) == 1:
				gun.loaded.n += 1
			game.sfx.near("mag_out", -10.0)
		if reloading <= 0.0:
			if mag < stats.mag and Carry.count(bag, _rounds(_reload_type)) > 0:
				reloading = _reload_full
				_reload_step = 0
			elif _empty:
				_cycle = 0.0
				_pulled = false
		return
	var t := _reload_clock()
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
		_unload_other()
		gun.loaded.n += Carry.take(bag, _rounds(_reload_type), stats.mag - mag)
	elif _reload_step == 2 and _empty and t > 1.72:
		_reload_step = 3
		game.sfx.near("bolt_pull", -9.0)
	elif _reload_step == 3 and t > 1.9:
		_reload_step = 4
		game.sfx.near("bolt_home", -7.0)

## Rounds of another kind come out of the gun and back into the bag.
func _unload_other() -> void:
	if gun.loaded.type == _reload_type:
		return
	if gun.loaded.n > 0:
		bag.spill(Data.make(_rounds(gun.loaded.type), {}, gun.loaded.n))
	gun.loaded = { type = _reload_type, n = 0 }
	stats = Tune.handling(Data.gun_stats(gun), fx)

## Every reload plays the same moves, stretched to how long this gun takes.
func _reload_clock() -> float:
	return (_reload_full - reloading) / _reload_full * (2.7 if _empty else 2.1)

func _shoot() -> void:
	_cool = maxf(_cool, -0.02) + 1.0 / stats.rate
	gun.loaded.n -= 1
	shots += 1
	_cycle = 0.0
	_pulled = false
	var going := Vector2(velocity.x, velocity.z).length() / Tune.PLAYER.walk
	var spread: float = lerpf(stats.hip_spread + _bloom, stats.aim_spread + _bloom * 0.12, aim) + going * stats.move_spread * lerpf(1.0, 0.25, aim) + body.lost("arm") * lerpf(1.2, 0.5, aim)
	# Looking through a scope, the view itself wanders instead.
	var b := camera.global_basis if scoped() else camera.global_basis * Basis.from_euler(Vector3(wander.y, wander.x, 0))
	var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * deg_to_rad(spread)
	var lines: Array[Vector3] = []
	for i in stats.pellets:
		var o := off + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * deg_to_rad(stats.pattern)
		lines.append((-b.z + b.x * tan(o.x) + b.y * tan(o.y)).normalized())
	var muffled := Guns.quiet(gun.id, gun.mods)
	game.player_shot(eye(), lines, _flash.global_position, stats, gun.id, muffled)
	_bloom = minf(_bloom + 0.45, 2.4)
	# Part of the kick is yours to pull back down, and part settles by itself.
	var up: float = deg_to_rad(stats.kick_up) * randf_range(0.8, 1.2) * (0.8 if crouched else 1.0) * (1.0 + Tune.MOVING_KICK * minf(1.0, going))
	var side: float = deg_to_rad(stats.kick_side) * randf_range(-1.0, 1.0)
	pitch = minf(1.5, pitch + up * 0.5)
	yaw += side * 0.6
	_punch += Vector2(side * 0.5, up * 0.8)
	_kick = 1.0
	_roll = randf_range(-1.0, 1.0)
	_idle = 0.0
	var light := 1.0 / _weight()
	_heft_speed += Vector3(_roll * 0.08, 0.1, 0.55) * light
	_twist_speed += Vector3(1.5, _roll * 0.5, _roll * 1.1) * light
	if not muffled:
		_flash.visible = true
		_flash.material_override = Looks.fire(randi() % 3)
		_flash.rotation.z = randf() * TAU
		_flash.scale = Vector3.ONE * randf_range(0.75, 1.2)
		_flash_time = 0.035
	if not _spec.has("cycles"):
		var port := _gun.global_transform * Vector3(0.03, 0.04, -0.05)
		game.fx.shell(port, b.x * randf_range(1.6, 2.4) + b.y * randf_range(1.2, 2.0) + velocity)
	game.fx.puff(_flash.global_position, -b.z * 1.5 + Vector3.UP * 0.3, 0.05, 0.4, Color(0.6, 0.6, 0.58, 0.16), 0.5)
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
	var out := body.hit(part, damage * fx.get("damage", 1.0), pen)
	damage_taken += out.dealt
	if bag.kit.armor != null:
		bag.kit.armor.points = body.armor_left
	if bag.kit.helmet != null:
		bag.kit.helmet.points = body.helmet_left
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
	work = {}
	died.emit(by)

## Leans out as far as there is room to.
func _lean(dt: float, height: float) -> void:
	var want := (1.0 if _held("lean_right") else 0.0) - (1.0 if _held("lean_left") else 0.0)
	if running or not work.is_empty() or healing > 0.0 or game.bag_open:
		want = 0.0
	if want != 0.0:
		var from := global_position + Vector3.UP * height
		var out := Basis(Vector3.UP, yaw).x * signf(want)
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + out * (Tune.LEAN.out + 0.18), 1))
		if wall:
			want *= clampf((from.distance_to(wall.position) - 0.18) / Tune.LEAN.out, 0.0, 1.0)
	lean = lerpf(lean, want, minf(1.0, dt * Tune.LEAN.speed))
	if absf(lean) < 0.002:
		lean = 0.0
	leaned.collision_layer = 2 if absf(lean) > 0.3 else 0
	leaned.position = Vector3(lean * Tune.LEAN.out, height - Tune.LEAN.drop * absf(lean) - 0.02, 0)

## Looking through a scope, which hides the gun and draws the glass instead.
func scoped() -> bool:
	return zoom > 1.0 and aim > 0.9 and active

func _view(dt: float) -> void:
	_punch = _punch.lerp(Vector2.ZERO, minf(1.0, dt * 9.0))
	_kick = maxf(0.0, _kick - dt * 11.0)
	_shake = maxf(0.0, _shake - dt * 3.0)
	_land = lerpf(_land, 0.0, minf(1.0, dt * 8.0))
	_flash_time -= dt
	if _flash_time < 0.0:
		_flash.visible = false
	if not work.is_empty():
		_last_work = work
	_reach = move_toward(_reach, 0.0 if work.is_empty() else 1.0, dt * 2.8)
	var reach := smoothstep(0.0, 1.0, _reach)
	_lamp.visible = reach > 0.0
	_lamp.light_energy = reach * 0.7
	_head = lerpf(_head, CROUCH if crouched else STAND, minf(1.0, dt * 10.0))
	var going := clampf(Vector2(velocity.x, velocity.z).length() / Tune.PLAYER.walk, 0.0, 1.7) if is_on_floor() else 0.0
	var ease_aim := smoothstep(0.0, 1.0, aim)
	var steady := 1.0 - ease_aim * 0.82
	var bob := Vector2(sin(_stride) * 0.5, cos(_stride * 2.0) * -0.5 - 0.5) * going
	bob *= 1.0 + 0.9 * body.lost("leg")
	var jolt := Vector2(sin(Time.get_ticks_msec() * 0.071), cos(Time.get_ticks_msec() * 0.053)) * _shake * 0.007
	var breath := Time.get_ticks_msec() * 0.001
	# Drawn between physics steps, so it stays smooth above 60 FPS.
	var lag := (_was - global_position) * (1.0 - Engine.get_physics_interpolation_fraction())
	# Down on one knee beside whatever is being searched.
	var bend := Vector3.ZERO
	var stoop := Vector2.ZERO
	var height := _head
	if reach > 0.0:
		var to: Vector3 = _last_work.look - global_position
		var flat := Vector3(to.x, 0, to.z)
		height = lerpf(_head, minf(_head, clampf(to.y + 0.7, KNEEL, 1.55)), reach)
		bend = flat.normalized() * clampf(flat.length() - 0.72, 0.0, 0.8) * reach
		var from := Vector3(0, height, 0) + bend
		var want := to - from
		stoop.y = (atan2(want.y, Vector2(want.x, want.z).length()) - pitch) * reach * 0.85
		stoop.x = angle_difference(yaw, atan2(-want.x, -want.z)) * reach * 0.85
	_wander(dt, going, ease_aim, breath)
	var drift := wander if scoped() else Vector2.ZERO
	_lean(dt, height)
	camera.position = Vector3(bob.x * 0.018 * steady + lean * Tune.LEAN.out, height + bob.y * 0.022 * steady - _land - absf(lean) * Tune.LEAN.drop, 0) + Basis(Vector3.UP, -yaw) * (lag + bend)
	rotation.y = yaw
	camera.rotation = Vector3(pitch + _punch.y + jolt.y + turn_shake.y + stoop.y + drift.y, _punch.x + jolt.x + turn_shake.x + stoop.x + drift.x, -bob.x * 0.004 * steady + _tilt - lean * Tune.LEAN.tilt)
	var narrow: float = 1.0 / zoom if scoped() else 0.7
	camera.fov = lerpf(game.settings.fov, game.settings.fov * narrow, ease_aim) + (3.0 if running else 0.0) * _sprint
	var hidden := scoped()
	for node: Node3D in [_gun, _left, _right] + _arms:
		node.visible = not hidden
	# The gun: hip or aimed, carried low when running or against a wall.
	_sprint = move_toward(_sprint, 1.0 if running else 0.0, dt * 5.0)
	var q := PhysicsRayQueryParameters3D.create(eye(), eye() - camera.global_basis.z * 0.95, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(q)
	var squeeze := 1.0 - clampf((eye().distance_to(wall.position) - 0.3) / 0.65, 0.0, 1.0) if wall else 0.0
	_lower = lerpf(_lower, squeeze, minf(1.0, dt * 12.0))
	_look = _look.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
	_sway = _sway.lerp(_look.limit_length(60.0) * 0.0007, minf(1.0, dt * 12.0))
	var small: bool = gun.get("id", "") in Guns.SMALL
	_carry_weight(dt)
	# Canted a little, with the butt tucked in to the right shoulder.
	var hip := Vector3(0.085, -0.15, -0.46) if small else Vector3(0.125, -0.17, -0.39)
	var at := hip.lerp(Vector3(0.0, -_eye_line, AIM_AT - (0.16 if small else 0.0)), ease_aim)
	var turn := (Vector3(0.015, 0.05, -0.05) if small else Vector3(0.03, 0.055, -0.09)) * (1.0 - ease_aim)
	# On its way up to the eye it dips and rolls, instead of sliding there in a straight line.
	var rise := sin(aim * PI)
	at += Vector3(0.012, -0.022, 0.012) * rise
	turn += Vector3(-0.05, 0.02, -0.13) * rise
	# The hands follow the feet a moment late.
	var step := _stride - 0.45
	at += Vector3(sin(step) * 0.0085, cos(step * 2.0) * -0.0055, cos(step * 2.0 + 0.6) * 0.004) * going * steady
	turn += Vector3(cos(step * 2.0) * 0.008, sin(step) * 0.012, sin(step) * -0.02) * going * steady
	at += Vector3(sin(breath * 0.8) * 0.0009, sin(breath * 1.6) * 0.0022, 0) * steady
	turn.x += sin(breath * 1.6 - 0.7) * 0.004 * steady
	# Nothing happening: it sinks an inch and the muzzle drops.
	at += Vector3(0.006, -0.022, 0.012) * _slack * (1.0 - ease_aim)
	turn += Vector3(-0.07, 0.05, -0.03) * _slack * (1.0 - ease_aim)
	# A bad arm can't hold it still.
	var tremble := body.lost("arm") * 0.004
	turn_shake = Vector2(sin(breath * 5.3), cos(breath * 6.1)) * tremble
	at += Vector3(turn_shake.x, turn_shake.y, 0) * 0.4
	at += Vector3(-_sway.x, _sway.y, 0) * steady + Vector3(0, 0, _kick * (0.014 - 0.004 * ease_aim)) + Vector3.DOWN * _land * 0.4
	at += Vector3(_heft.x, _heft.y, _heft.z) * lerpf(1.0, 0.3, ease_aim)
	turn += (Vector3(_kick * 0.012 + _sway.y * 1.2, _sway.x * -1.6, _sway.x * -2.2) + _twist) * steady
	var s := smoothstep(0.0, 1.0, _sprint)
	if s > 0.0:
		# Running: across the chest with the muzzle up and to the left, pumping with each stride.
		var pump := Vector3(sin(step) * 0.022, cos(step * 2.0) * -0.014, sin(step) * 0.012)
		var roll := Vector3(cos(step * 2.0) * 0.035, sin(step) * 0.06, sin(step) * 0.05)
		at = at.lerp((Vector3(0.1, -0.21, -0.42) if small else Vector3(0.15, -0.255, -0.42)) + pump, s)
		turn = turn.lerp((Vector3(0.62, 0.3, 0.1) if small else Vector3(0.36, 0.82, 0.2)) + roll, s)
	# Too close to a wall: pulled in and tipped up out of the way.
	at += Vector3(0.01, -0.05, 0.12) * _lower
	turn += Vector3(0.62, 0.22, 0.08) * _lower
	# One weapon goes down past the hip, the other comes up.
	var gone := clampf(_swap / Tune.PLAYER.swap, 0.0, 1.0)
	var away := smoothstep(0.0, 1.0, 1.0 - absf(gone * 2.0 - 1.0))
	at += Vector3(0.05, -0.42, 0.12) * away
	turn += (Vector3(-0.9, 0.35, -0.5) if gone > 0.5 else Vector3(0.7, 0.5, 0.45)) * away
	# Slung out of the way while you look something over.
	at += Vector3(0.24, -0.75, 0.2) * reach
	turn += Vector3(-0.95, -0.35, -0.6) * reach
	var how := rest_on(gun.id, gun.mods) if not gun.is_empty() else ["hand_l_wrap", Transform3D(Basis.IDENTITY, _spec.hold)]
	var rest: Vector3 = how[1].origin
	var rest_basis: Basis = how[1].basis
	var hand := rest
	var hand_turn := Vector3.ZERO
	## How far the left hand has let go of the gun.
	var off := 0.0
	var mag_at := Vector3.ZERO
	var mag_seen := true
	var slide: bool = small
	var bolt_at := (0.05 if small else 0.04) if _kick > 0.5 and not _spec.has("cycles") else 0.0
	if small and mag == 0 and reloading <= 0.0:
		bolt_at = 0.05
	hand += Vector3(-0.05, -0.12, 0.06) * smoothstep(0.35, 1.0, away)
	var tilt := 0.0
	var grab := 0.0
	if _spec.has("cycles") and _cycle < 8.0 and not gun.is_empty():
		var c := _cycle * float(stats.rate)
		var back: float = Enemy.keys(c, [[0.28, 0.0], [0.45, 1.0], [0.52, 1.0], [0.68, 0.0]])
		bolt_at = back * (0.1 if _by_hand() else 0.075)
		if _by_hand():
			hand.z += bolt_at
		else:
			grab = Enemy.keys(c, [[0.12, 0.0], [0.27, 1.0], [0.7, 1.0], [0.86, 0.0]])
		turn += Vector3(0.03, 0.02, -0.12) * _bump(c, 0.5, 0.35)
		at += Vector3(0, -0.008, 0.02 * back) * steady
	if reloading > 0.0 and _by_hand():
		# Shells come up from the belt one at a time.
		var t := 1.0 - reloading / _reload_full
		tilt = 0.014
		at += Vector3(-0.03, 0.03, 0.05)
		turn += Vector3(0.28, 0.12, -0.5)
		var port: Vector3 = _spec.mag
		hand = Enemy.keys(t, [[0.0, port + Vector3(0, -0.05, 0.03)], [0.28, Vector3(-0.08, -0.36, 0.16)], [0.36, Vector3(-0.08, -0.36, 0.16)], [0.62, port + Vector3(0, -0.05, 0.02)], [0.78, port + Vector3(0, -0.015, -0.03)], [1.0, port + Vector3(0, -0.05, 0.03)]])
		hand_turn = Vector3(0.7, -0.3, -0.3)
		off = 1.0
		at.y += _bump(t, 0.76, 0.15) * 0.012
	elif reloading > 0.0:
		var t := _reload_clock()
		var on_mag: Vector3 = _spec.mag
		var fetch := Vector3(-0.12, -0.5, 0.16)
		var ready := on_mag + Vector3(-0.015, -0.1, 0.025)
		var handle: Vector3 = _spec.bolt
		var end := 2.7 if _empty else 2.1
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
			bolt_at = Enemy.keys(t, [[1.7, 0.05 if slide else 0.0], [1.86, 0.06 if slide else 0.075], [1.88, 0.06 if slide else 0.075], [1.91, 0.0]])
			turn.z += float(Enemy.keys(t, [[1.45, 0.0], [1.7, 0.45], [1.95, 0.45], [2.2, 0.0]]))
			at.z += _bump(t, 1.86, 0.16) * 0.025
			# The bolt slams home
			turn.x -= _bump(t, 1.93, 0.08) * 0.05
		else:
			stops.append_array([[1.5, on_mag], [1.85, rest]])
		hand = Enemy.keys(t, stops)
		var grip := Vector3(-0.1, -0.35, 0.1)
		hand_turn = Enemy.keys(t, [[0.0, Vector3.ZERO], [0.28, grip], [1.46, grip], [1.68, Vector3(-0.3, -0.5, -0.3) if _empty else Vector3.ZERO], [1.95, Vector3(-0.3, -0.5, -0.3) if _empty else Vector3.ZERO], [2.25, Vector3.ZERO]])
		off = Enemy.keys(t, [[0.0, 0.0], [0.26, 1.0], [end - 0.55, 1.0], [end - 0.2, 0.0]])
		if t > 0.42 and t < 1.22:
			mag_at = hand - on_mag
			mag_seen = t > 0.8 or (not _empty and t < 0.72)
	# Healing: the gun hangs while one hand winds a bandage round the other arm.
	var busy := 0.0
	var heal_t: float = (heal_full - healing) / heal_full * 3.2
	if healing > 0.0:
		busy = Enemy.keys(heal_t, [[0.0, 0.0], [0.4, 1.0], [2.75, 1.0], [3.2, 0.0]])
		at += Vector3(0.1, -0.34, 0.06) * busy
		turn += Vector3(-0.75, 0.35, 0.3) * busy
		tilt = -0.02 * busy
	_tilt = lerpf(_tilt, tilt, minf(1.0, dt * 14.0))
	# It turns about the eye, so sights and shots stay in agreement.
	_gun.transform = Transform3D(Basis.from_euler(Vector3(wander.y, wander.x, 0)), Vector3.ZERO) * Transform3D(Basis.from_euler(turn), at)
	_mag.position = mag_at
	_mag.visible = mag_seen
	_bolt.position.z = bolt_at
	var held := _gun.transform
	var left := held * Transform3D(rest_basis.slerp(Basis.from_euler(hand_turn), clampf(off, 0.0, 1.0)), hand)
	var right := held
	if grab > 0.0:
		var knob: Vector3 = _spec.bolt
		right = held.interpolate_with(held * Transform3D(Basis.from_euler(Vector3(0.2, -0.2, 0.5)), knob + Vector3(0.015, 0.05, 0.03 + bolt_at)), grab)
	if gun.is_empty():
		# Nothing in hand: fists up.
		left = Transform3D(Basis.from_euler(Vector3(0.9, 0.3, 0.6)), Vector3(-0.17, -0.24 + bob.y * 0.02, -0.42))
		right = Transform3D(Basis.from_euler(Vector3(0.9, -0.3, -0.4)), Vector3(0.17, -0.18 - bob.y * 0.02, -0.42))
	var world := camera.global_transform
	_bomb.visible = _throw > 0.12 and _throw < 0.62
	if _throw <= 1.0:
		var swing: Vector3 = Enemy.keys(_throw, [[0.0, left.origin], [0.18, Vector3(-0.16, -0.3, -0.3)], [0.34, Vector3(-0.2, -0.12, -0.34)], [0.5, Vector3(-0.3, 0.06, -0.12)], [0.64, Vector3(-0.1, 0.0, -0.58)], [0.78, Vector3(-0.06, -0.24, -0.5)], [1.0, left.origin]])
		var blend := clampf(minf(_throw / 0.15, (1.0 - _throw) / 0.2), 0.0, 1.0)
		left = left.interpolate_with(Transform3D(Basis.from_euler(Vector3(0.7, 0.2, 0.3)), swing), blend)
		_bomb.position = Vector3(0, 0.02, 0)
	if busy > 0.0:
		var tug := _bump(heal_t, 2.45, 0.22)
		left = left.interpolate_with(Transform3D(Basis.from_euler(Vector3(0.35, -1.25, 0.2)), Vector3(0.1 - 0.02 * tug, -0.1 + sin(heal_t * 7.0) * 0.004, -0.43)), busy)
	_left.transform = left
	# It closes round whatever it is holding.
	_take_shape("hand_l_wrap" if (reloading > 0.0 and off > 0.45) or busy > 0.4 or _throw <= 0.62 else how[0])
	world = camera.global_transform
	Models.reach(_arms[2], _arms[3], 0.34, 0.34, world * Vector3(-0.2, -0.36, -0.1).lerp(Vector3(-0.36, -0.2, -0.2), busy).lerp(Vector3(-0.24, -0.26, -0.12), reach), world * (left * (_shapes[_shape_now].mesh.get_meta("wrist") as Vector3)), world.basis * Vector3(-0.6, -1.0, 0.1))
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
	Models.reach(_arms[0], _arms[1], 0.34, 0.34, world * Vector3(0.21, -0.38, 0.06).lerp(Vector3(0.22, -0.28, -0.08), reach), world * (right * (_right.mesh.get_meta("wrist") as Vector3)), world.basis * (Vector3(0.5, -1.0, 0.65) if _spec.get("wrist", false) else Vector3(0.7, -1.0, 0.2)))
	# The dot sits where the eye's line, parallel to the bore, crosses the glass.
	var eye_in_gun := _gun.transform.affine_inverse() * Vector3.ZERO
	_dot.position = Vector3(eye_in_gun.x, eye_in_gun.y, -0.075)
	_dot.visible = not gun.is_empty() and gun.mods.get("sight", "") == "dot" and healing <= 0.0 and reloading <= 0.0 and absf(eye_in_gun.x) < 0.019 and absf(eye_in_gun.y - _eye_line) < 0.023

## How heavy the gun feels, 1 for a carbine.
func _weight() -> float:
	return clampf(float(_spec.get("muzzle", 0.6)) / 0.62, 0.55, 1.45)

## Two springs, one for where the gun is and one for how it is turned.
func _carry_weight(dt: float) -> void:
	var speed := Basis(Vector3.UP, -yaw) * velocity
	_pace = _pace.lerp(speed, minf(1.0, dt * 7.0))
	var pull := (_pace - speed).limit_length(5.0) * 0.0075
	var lean := Vector3((_pace.z - speed.z) * 0.012 - speed.y * 0.018, 0, speed.x * -0.014)
	var heavy := _weight()
	var stiff := 190.0 / heavy
	var damp := 15.0 / sqrt(heavy)
	# In small steps, so it feels the same at any frame rate.
	var left := minf(dt, 0.1)
	while left > 0.0:
		var h := minf(left, 0.008)
		left -= h
		_heft_speed += ((pull - _heft) * stiff - _heft_speed * damp) * h
		_heft += _heft_speed * h
		_twist_speed += ((lean - _twist) * stiff - _twist_speed * damp) * h
		_twist += _twist_speed * h
	_heft = _heft.limit_length(0.06)
	_twist = _twist.limit_length(0.3)
	_idle = _idle + dt if aim <= 0.0 and speed.length() < 0.4 and _free_hands() else 0.0
	_slack = lerpf(_slack, 1.0 if _idle > 2.5 else 0.0, minf(1.0, dt * (2.0 if _idle > 0.0 else 9.0)))

## The barrel never holds quite still. Walking swings it in time with your steps, and turning drags it behind.
func _wander(dt: float, going: float, ease_aim: float, breath: float) -> void:
	var s := Tune.SWAY
	var much: float = stats.get("sway", 1.0) * (s.crouch if crouched else 1.0) * lerpf(s.hip, 1.0, ease_aim) * (1.0 + s.arm * body.lost("arm"))
	if stamina < Tune.PLAYER.stamina * 0.35:
		much *= s.tired
	var still := Vector2(sin(breath * 0.9) + 0.5 * sin(breath * 2.3), sin(breath * 1.4) + 0.4 * sin(breath * 3.1)) * float(s.still)
	var step := Vector2(sin(_stride), sin(_stride * 2.0) * 0.7) * float(s.walk) * going * 0.55
	step += Vector2(sin(breath * 3.7), cos(breath * 4.9)) * float(s.walk) * going * 0.2
	_swing = _swing.lerp(Vector2(_look.x, _look.y).limit_length(60.0) / 60.0 * float(s.turn), minf(1.0, dt * 9.0))
	wander = wander.lerp((still + step + _swing) * deg_to_rad(much), minf(1.0, dt * 12.0))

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
