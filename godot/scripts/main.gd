extends Node3D
## Runs the raid and everything around it.

const SAVE := "user://settings.cfg"
const KEYS := {
	forward = [KEY_W, KEY_UP], back = [KEY_S, KEY_DOWN], left = [KEY_A, KEY_LEFT], right = [KEY_D, KEY_RIGHT],
	run = [KEY_SHIFT], crouch = [KEY_C, KEY_CTRL], jump = [KEY_SPACE], reload = [KEY_R], medkit = [KEY_Q], bandage = [KEY_X], search = [KEY_E, KEY_F],
	first = [KEY_1], other = [KEY_2], rounds = [KEY_T], grenade = [KEY_G], bag = [KEY_TAB, KEY_I],
	pause = [KEY_ESCAPE], fullscreen = [KEY_F11],
}
const CONTROLS := "WASD  move      Shift  run      C  crouch      Space  jump
Left click  fire      Right click  aim      R  reload      T  change rounds
1, 2 or the wheel  change guns      G  throw a grenade
E  search a body or container      Tab  open your bag
X  bandage, stops bleeding      Q  medkit, heals a lot
Esc  pause and settings

In the bag, drag things to move them, press R to turn them, and double-click to send them across. Click something you have never seen to examine it.

Your gun sways, and shots go where the barrel points. Stand still, crouch, or fit a grip and a stock to steady it."

var settings := { quality = 1, scale = 1.0, sensitivity = 1.0, fov = 75.0, volume = 0.8, limit = 0, window = 0 }
var world := World.new()
var player := Player.new()
var fx := Fx.new()
var sfx := Sfx.new()
var hud := Hud.new()
var profile := Profile.new()
var menu := Menu.new()
var bag := Bag.new()
var screens := Screens.new()
var meter := Meter.new()
var enemies: Array[Enemy] = []
var running := false
var leaving := 0.0
## Everything that can be searched besides bodies.
var boxes: Array[Box] = []
## What is close enough to search, and what is being searched.
var near: Node3D = null
var searching: Node3D = null
var bag_open: bool:
	get:
		return bag.visible
var kill_list := []
var shots_taken := 0
## How far people can see tonight, as a share of a clear day.
var view := 1.0
## What the raid was started with, and what gets counted for jobs.
var raid := {}
var tally := {}
var clock := 0.0
## Counts down while the player falls, before the results come up.
var dying := 0.0
var killer := ""
## Tests set this so nothing grabs the mouse or saves settings.
var quiet := false

var _sun := DirectionalLight3D.new()
var _air := WorldEnvironment.new()
var _scene := Camera3D.new()
var _bombs: Array[Dictionary] = []
var _rustle := 0.0

func _ready() -> void:
	_keys()
	_load()
	if quiet:
		profile.quiet = true
		profile.first()
	else:
		profile = Profile.load_or_new()
	add_child(world)
	world.build()
	_light()
	fx.sfx = sfx
	add_child(sfx)
	add_child(fx)
	player.game = self
	add_child(player)
	player.hurt.connect(hud.wound)
	player.died.connect(func(by: String) -> void:
		killer = by
		dying = 1.9)
	_scene.position = Vector3(-20.5, 1.9, 13.2)
	_scene.fov = 62
	add_child(_scene)
	_scene.look_at(Vector3(-4, 2.3, -1))
	_scene.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	layer.add_child(hud)
	bag.game = self
	layer.add_child(bag)
	menu.game = self
	layer.add_child(menu)
	screens.game = self
	layer.add_child(screens)
	screens.back.connect(func() -> void: screens.visible = false)
	screens.leave.connect(func() -> void: _end(false, "gave up"))
	screens.resume.connect(resume)
	screens.quit.connect(func() -> void:
		quit("quit"))
	screens.changed.connect(func() -> void:
		_apply()
		_save())
	fx.smoke_from(World.EXIT)
	_people()
	_fill()
	_apply()
	fx.warm(_scene.global_position - _scene.global_basis.z * 5.0)
	screens.visible = false
	menu.open()

func quit(how: String) -> void:
	_record(how)
	profile.save()
	get_tree().quit()

func _keys() -> void:
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			InputMap.action_add_event(action, e)
	for pair: Array in [["fire", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT], ["wheel", MOUSE_BUTTON_WHEEL_UP], ["wheel", MOUSE_BUTTON_WHEEL_DOWN]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var e := InputEventMouseButton.new()
		e.button_index = pair[1]
		InputMap.action_add_event(pair[0], e)

func _light() -> void:
	_sun.basis = Basis.looking_at(-Vector3(-0.62, 0.62, 0.5))
	_sun.light_color = Color(1.0, 0.9, 0.74)
	_sun.light_energy = 1.6
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 60.0
	_sun.directional_shadow_split_1 = 0.22
	_sun.shadow_bias = 0.05
	_sun.shadow_normal_bias = 1.5
	add_child(_sun)
	var e := Environment.new()
	var sky := Sky.new()
	Looks.setup()
	var paint := Looks.from_code(Looks.SKY)
	paint.set_shader_parameter("noise", Looks.noise)
	sky.sky_material = paint
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.60, 0.66, 0.72)
	e.ambient_light_energy = 0.92
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.fog_enabled = true
	e.fog_light_color = Color(0.6, 0.61, 0.59)
	e.fog_density = 0.0042
	e.fog_sky_affect = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.3
	_air.environment = e
	add_child(_air)

# ---- Settings -------------------------------------------------------------

func _load() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE) == OK:
		for key: String in settings:
			settings[key] = file.get_value("settings", key, settings[key])

func _save() -> void:
	if quiet:
		return
	var file := ConfigFile.new()
	for key: String in settings:
		file.set_value("settings", key, settings[key])
	file.save(SAVE)

func _apply() -> void:
	var view := get_viewport()
	var q: int = settings.quality
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	view.scaling_3d_scale = settings.scale
	_sun.shadow_enabled = q > 0
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, settings.volume)))
	if quiet or DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.limit == 1 else DisplayServer.VSYNC_DISABLED)
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.window == 0 else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)

# ---- The raid -------------------------------------------------------------

func _people() -> void:
	for e in enemies:
		e.queue_free()
	enemies.clear()
	for post: Dictionary in World.POSTS:
		var e := Enemy.new()
		e.setup(self, post)
		add_child(e)
		enemies.append(e)

## Puts out the containers. What is in them is decided when they are opened.
func _fill() -> void:
	for b in boxes:
		b.queue_free()
	boxes.clear()
	for spot: Array in World.BOXES:
		_place(Box.new(spot[0], spot[1], spot[2]))

func _place(b: Box) -> void:
	add_child(b)
	boxes.append(b)

func start(setup := {}) -> void:
	raid = setup if not setup.is_empty() else profile.raid_setup()
	menu.visible = false
	fx.clear()
	for b in _bombs:
		b.node.queue_free()
	_bombs.clear()
	_people()
	_fill()
	hud.reset()
	bag.shut()
	kill_list = []
	tally = { searched = 0, containers = 0, vaults = 0, places = ["fuel"], longest = 0.0 }
	shots_taken = 0
	clock = 0.0
	leaving = 0.0
	dying = 0.0
	near = null
	searching = null
	player.reset(World.START, World.START_YAW, raid.kit, raid.effects)
	player.bag.ground = put_down
	player.camera.make_current()
	meter.start()
	resume()

func resume() -> void:
	screens.visible = false
	running = true
	player.active = true
	get_tree().paused = false
	if not quiet:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _pause() -> void:
	close_bag()
	running = false
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	screens.open("PAUSED", "", CONTROLS, true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_record("closed")
		profile.save()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and running and dying <= 0.0 and not quiet:
		_pause()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		settings.window = 1 - int(settings.window)
		_apply()
		_save()
	elif not running or dying > 0.0:
		return
	elif event.is_action_pressed("pause"):
		if bag_open or searching != null:
			close_bag()
		else:
			_pause()
	elif event.is_action_pressed("bag"):
		if bag_open:
			close_bag()
		elif searching == null:
			open_bag(null)
	elif event.is_action_pressed("search"):
		if searching != null or bag_open:
			close_bag()
		elif near != null:
			begin_search(near)

func alive() -> int:
	return enemies.filter(func(e: Enemy) -> bool: return e.state != Enemy.DEAD).size()

func hunters() -> int:
	return enemies.filter(func(e: Enemy) -> bool: return e.state == Enemy.FIGHT or e.state == Enemy.SEARCH).size()

func noise(where: Vector3, reach: float) -> void:
	for e in enemies:
		var d := e.global_position.distance_to(where)
		if d < reach:
			e.hear(where, d < reach * 0.6 or randf() < 0.5)

func call_help(from: Enemy, where: Vector3) -> void:
	for e in enemies:
		if e != from and e.global_position.distance_to(from.global_position) < Tune.HEAR_HELP:
			e.hear(where, true)

## Fires every pellet of a shot. `muffled` shots are quiet and show no flash.
func player_shot(from: Vector3, lines: Array[Vector3], muzzle: Vector3, stats: Dictionary, gun: String, muffled: bool) -> void:
	sfx.shot(gun, muffled)
	if not muffled:
		fx.flash(muzzle, 2.2)
	var landed := false
	for along in lines:
		landed = _pellet(from, along, muzzle, stats) or landed
	if landed:
		player.hits += 1
	noise(from, stats.noise)

func _pellet(from: Vector3, along: Vector3, muzzle: Vector3, stats: Dictionary) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, from + along * 180.0, 1 | 8)
	q.collide_with_areas = true
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(q)
	var end: Vector3 = hit.position if hit else from + along * 120.0
	if randi() % 3 == 0:
		fx.tracer(muzzle, end)
	if not hit:
		return false
	if not hit.collider.has_meta("enemy"):
		fx.impact(end, hit.normal, hit.collider.get_meta("kind", "dirt"))
		return false
	var e: Enemy = hit.collider.get_meta("enemy")
	var part: String = hit.collider.get_meta("part")
	var far := from.distance_to(end)
	var damage: float = stats.damage * Body.carry(stats, far) * randf_range(0.9, 1.1)
	var pen := Body.bite(stats, far)
	_struck(e, part, damage, pen, end, along)
	# An arm doesn't save what is behind it.
	if part.begins_with("arm") and e.state != Enemy.DEAD:
		q.from = end + along * 0.02
		q.to = end + along * 0.6
		q.exclude = e.arm_boxes()
		var behind := space.intersect_ray(q)
		if behind and behind.collider.has_meta("enemy") and behind.collider.get_meta("enemy") == e:
			_struck(e, behind.collider.get_meta("part"), damage * Tune.THROUGH_ARM, pen * 0.85, behind.position, along)
	return true

func _struck(e: Enemy, part: String, damage: float, pen: float, at: Vector3, along: Vector3) -> void:
	var out := e.hit(part, damage, pen, along)
	if out.stopped:
		fx.caught(at, -along)
		sfx.at("armor", at, 0.0, 8.0)
	else:
		fx.blood(at, -along)
		sfx.at("hit_body", at, 0.0, 6.0)
	hud.mark(out.dead, out.stopped)
	if out.dead:
		hud.note("Hit in the %s from %dm" % [Body.PARTS[part].name, roundi(at.distance_to(player.eye()))])
	elif out.broke != "":
		hud.note("Broke their %s" % out.broke.to_lower())

func enemy_shot(who: Enemy, from: Vector3, lines: Array[Vector3], muzzle: Vector3) -> void:
	shots_taken += 1
	var far := from.distance_to(player.eye())
	var muffled := Guns.quiet(who.gun.id, who.gun.mods)
	sfx.shot(who.gun.id, muffled, muzzle, far)
	if not muffled:
		fx.flash(muzzle, 2.4)
	var closest := Vector3.INF
	var way := Vector3.ZERO
	for along in lines:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + along * 150.0, 1 | 2))
		var end: Vector3 = hit.position if hit else from + along * 110.0
		fx.tracer(muzzle, end, Color(1.0, 0.7, 0.4, 0.8))
		if hit and hit.collider == player:
			var damage: float = who.stats.damage * Body.carry(who.stats, far) * randf_range(0.9, 1.1) * float(Tune.PLAYER.toughness)
			player.take_hit(player.part_at(hit.position), damage, Body.bite(who.stats, far), from, who.info.name)
			continue
		if hit:
			fx.impact(end, hit.normal, hit.collider.get_meta("kind", "dirt"))
		var near_ear := Geometry3D.get_closest_point_to_segment(player.eye(), from, end)
		# Only what gets as far as your head goes past it.
		if near_ear.distance_to(player.eye()) < closest.distance_to(player.eye()) and near_ear.distance_to(end) > 0.3:
			closest = near_ear
			way = along
	if closest.distance_to(player.eye()) < Tune.WHIZ:
		sfx.whiz(closest, way, closest.distance_to(player.eye()) / Tune.WHIZ)

func enemy_died(e: Enemy) -> void:
	var far := e.global_position.distance_to(player.global_position)
	kill_list.append({ kind = e.kind, gun = player.gun.get("id", ""), range = far })
	tally.longest = maxf(tally.longest, far)
	hud.note("%s down" % e.info.name + (", bled out" if e.body.bleeding > 0 and not e.body.hp.head <= 0.0 and e._hurt < 0.4 else ""))

# ---- Grenades -------------------------------------------------------------

func throw_grenade(from: Vector3, speed: Vector3) -> void:
	var node := Player.grenade()
	add_child(node)
	node.global_position = from
	_bombs.append({ node = node, speed = speed, fuse = Tune.GRENADE.fuse })

func _roll(dt: float) -> void:
	for i in range(_bombs.size() - 1, -1, -1):
		var b := _bombs[i]
		var node: Node3D = b.node
		b.fuse -= dt
		if b.fuse <= 0.0:
			_blast(node.global_position + Vector3.UP * 0.15)
			node.queue_free()
			_bombs.remove_at(i)
			continue
		b.speed.y -= 9.8 * dt
		var way: Vector3 = b.speed * dt
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(node.global_position, node.global_position + way + way.normalized() * 0.05, 1))
		if hit:
			if b.speed.length() > 2.0:
				sfx.at("clatter", hit.position, -12.0, 2.0, 0.1, 1.5)
			node.global_position = hit.position + hit.normal * 0.045
			b.speed = b.speed.bounce(hit.normal) * 0.42
		else:
			node.global_position += way
		if b.speed.length() > 0.3:
			node.rotation += Vector3(7, 3, 5) * dt

func _blast(at: Vector3) -> void:
	var size: float = player.fx.get("blast", 1.0)
	fx.blast(at)
	sfx.at("blast", at, 4.0, 14.0)
	noise(at, 85.0)
	var space := get_world_3d().direct_space_state
	var share := func(where: Vector3) -> float:
		var d := where.distance_to(at)
		if d > Tune.GRENADE.far * size or space.intersect_ray(PhysicsRayQueryParameters3D.create(at, where, 1)):
			return 0.0
		return 1.0 - smoothstep(Tune.GRENADE.near, Tune.GRENADE.far * size, d) * 0.95
	for e in enemies:
		var much: float = share.call(e.global_position + Vector3.UP) if e.state != Enemy.DEAD else 0.0
		if much > 0.0:
			var along := (e.global_position + Vector3.UP - at).normalized()
			for part: Array in [["leg_l", 0.45], ["leg_r", 0.45], ["stomach", 0.55], ["chest", 0.8]]:
				if e.state != Enemy.DEAD:
					var out := e.hit(part[0], Data.all.grenade.damage * size * much * part[1], 3.0, along)
					hud.mark(out.dead, out.stopped)
	var mine: float = share.call(player.chest())
	if mine > 0.0:
		for part: Array in [["leg_l", 0.4], ["leg_r", 0.4], ["stomach", 0.5], ["chest", 0.7]]:
			player.take_hit(part[0], Data.all.grenade.damage * mine * part[1], 3.0, at, "your own grenade")

func _process(dt: float) -> void:
	meter.tick(running and not bag_open)
	if not running:
		return
	_roll(dt)
	if dying > 0.0:
		near = null
		leaving = 0.0
		dying -= dt
		if dying <= 0.0:
			_end(false, killer)
		return
	clock += dt
	if clock > Data.all.limit:
		player._fall_over("the clock")
		return
	_search(dt)
	var out := Vector2(player.global_position.x - World.EXIT.x, player.global_position.z - World.EXIT.z).length()
	if out < World.EXIT_SIZE:
		if floori(leaving) != floori(leaving + dt) or leaving == 0.0:
			sfx.near("tick", -12.0, 0.0)
		leaving += dt
		if leaving >= Tune.EXTRACT_TIME:
			_end(true)
	else:
		leaving = 0.0

# ---- Searching ------------------------------------------------------------

## The nearest thing in reach that you are roughly facing.
func _find_near() -> void:
	near = null
	var best: float = Tune.SEARCH.reach
	var ahead := -player.camera.global_basis.z
	var things: Array[Node3D] = []
	things.append_array(boxes)
	things.append_array(enemies.filter(func(e: Enemy) -> bool: return e.state == Enemy.DEAD))
	for t in things:
		var to: Vector3 = t.global_position + Vector3.UP * (0.15 if t is Enemy else Box.SHAPES[t.type].size.y * 0.6) - player.eye()
		var d := Vector2(to.x, to.z).length() + (0.0 if to.normalized().dot(ahead) > 0.75 else 0.6)
		if d < best and (d < 0.8 or to.normalized().dot(ahead) > 0.35):
			best = d
			near = t

func begin_search(t: Node3D) -> void:
	if not player._free_hands():
		return
	searching = t
	player.work = t.search_spots()
	player.work.t = 0.0
	_rustle = 0.0
	if t is Box:
		t.wanted = 1.0
		sfx.near("handle", -8.0, 0.1, 0.8)

func _search(dt: float) -> void:
	if searching == null:
		if not bag_open:
			_find_near()
		return
	near = null
	# Walking off ends it, once you have had a moment to come to a stop.
	var moved: bool = player.work.t > 0.15 and Vector2(player.velocity.x, player.velocity.z).length() > 1.2
	if moved or player.global_position.distance_to(searching.global_position) > Tune.SEARCH.reach + 1.0:
		close_bag()
		return
	var fast: float = player.fx.get("searchSpeed", 1.0)
	_rustle -= dt
	if player.work.t < 1.0:
		var full: float = Tune.SEARCH.body
		if searching is Box:
			full = Tune.SEARCH.door if Box.SHAPES[searching.type].opens == "door" else Tune.SEARCH.body * 0.85
		# Coming back to something you already went through is quick.
		player.work.t += dt / (full * fast * (0.35 if not searching.loot.is_empty() else 1.0))
		searching.nudge(1.0)
		if _rustle <= 0.0:
			_rustle = randf_range(0.65, 0.95)
			sfx.near("search", -9.0, 0.12)
		if player.work.t >= 1.0:
			_opened(searching)
	elif bag_open:
		# Hands keep bringing things out for as long as there is something to find.
		var part := bag.turn_up(dt)
		player.work.t = lerpf(1.0, 1.42, part) if part < 1.0 else 1.42
		searching.nudge(0.6 if part < 1.0 else 0.0)

func _opened(t: Node3D) -> void:
	if t is Box and t.loot.is_empty():
		t.loot = Haul.box([] if randf() < Tune.SEARCH.bare else Data.open_container(t.type, profile.luck))
		tally.containers += 1
	if not t.has_meta("seen"):
		t.set_meta("seen", true)
		tally.searched += 1
	open_bag(t)

func open_bag(t: Node3D) -> void:
	if t == null and not player._free_hands():
		return
	player.bag.loot = t.loot if t != null else {}
	bag.open(t)
	if not quiet:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_bag() -> void:
	bag.shut()
	player.bag.loot = {}
	player.work = {}
	if searching != null:
		searching.nudge(0.0)
		if searching is Box:
			if searching.type == "pile" and searching.loot.items.is_empty():
				boxes.erase(searching)
				searching.queue_free()
			else:
				searching.shut()
	searching = null
	if running and not quiet:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Leaves something on the ground, with anything else lying nearby.
func put_down(item: Dictionary) -> void:
	var pile: Box = null
	for b in boxes:
		if b.type == "pile" and b.global_position.distance_to(player.global_position) < 1.6:
			pile = b
	if pile == null:
		var ahead := Basis(Vector3.UP, player.yaw) * Vector3(0, 0, -0.75)
		if not world.is_open(player.global_position + ahead):
			ahead = Vector3.ZERO
		pile = Box.new("pile", player.global_position + ahead, player.yaw)
		pile.loot = Carry.grid(6, 3)
		pile.set_meta("seen", true)
		_place(pile)
	while not Carry.auto_put(pile.loot, item):
		pile.loot.h += 1

func _end(won: bool, by := "") -> void:
	if not running:
		return
	close_bag()
	running = false
	player.active = false
	screens.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sfx.near("win" if won else "lose", -8.0, 0.0)
	var r := { survived = won, night = raid.night, kill_list = kill_list, hits = player.hits, walked = player.walked, treated = player.treated, damage = player.damage_taken,
		time = clock, shots = player.shots, killer = by, ran = _record("left" if won else "died") }
	r.merge(tally)
	for g: Dictionary in [raid.kit.pack_grid, raid.kit.pockets, raid.kit.pouch]:
		for item: Dictionary in g.items:
			item.erase("hid")
	var report := profile.finish_scav(r, raid.kit) if raid.scav else profile.finish_raid(r)
	menu.open(report)

## Writes down how the raid ran, once, and returns it in words.
func _record(how: String) -> String:
	if meter.frames.size() < 300:
		return "Too short to measure"
	var graphics: String = ["Low", "Medium", "High"][settings.quality]
	var screen := DisplayServer.window_get_size()
	var card := RenderingServer.get_video_adapter_name()
	var speed := "Average %d FPS, lowest 1%% %d FPS" % [roundi(meter.average()), roundi(Meter.worst(meter.frames))]
	var detail := "%s graphics, %d%% sharpness, %d x %d\n%s" % [graphics, roundi(settings.scale * 100), screen.x, screen.y, card]
	_log("%s | %s | %s | limit %s | %ds | %s" % [Time.get_datetime_string_from_system(), speed, detail.replace("\n", " | "), settings.limit, roundi(clock), how])
	meter.frames.clear()
	return speed + "\n" + detail

## Keeps each run's frame rate in a text file beside the project, or beside the exe, so they can be compared later.
func _log(line: String) -> void:
	print(line)
	if quiet:
		return
	var path := "res://perf_log.txt" if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("perf_log.txt")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file:
		file.seek_end()
		file.store_line(line)
