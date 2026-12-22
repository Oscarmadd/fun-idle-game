extends Node3D
## Runs the raid and everything around it.

const SAVE := "user://settings.cfg"
const KEYS := {
	forward = [KEY_W, KEY_UP], back = [KEY_S, KEY_DOWN], left = [KEY_A, KEY_LEFT], right = [KEY_D, KEY_RIGHT],
	run = [KEY_SHIFT], crouch = [KEY_C, KEY_CTRL], jump = [KEY_SPACE], reload = [KEY_R], medkit = [KEY_Q], bandage = [KEY_X], search = [KEY_E],
	pause = [KEY_ESCAPE], fullscreen = [KEY_F11],
}
const CONTROLS := "WASD  move
Mouse  look, left click fires, right click aims
Shift  run      C  crouch      Space  jump
R  reload      E  search a body
X  bandage, stops bleeding      Q  medkit, heals a lot
Esc  pause and settings

Deal with the people at the fuel stop, or slip past them, then leave by the green smoke. Rounds are limited, and bodies carry more. Where you hit someone, what they wear and how far away they are all matter."

var settings := { quality = 1, scale = 1.0, sensitivity = 1.0, fov = 75.0, volume = 0.8, limit = 0, window = 0 }
var world := World.new()
var player := Player.new()
var fx := Fx.new()
var sfx := Sfx.new()
var hud := Hud.new()
var screens := Screens.new()
var meter := Meter.new()
var enemies: Array[Enemy] = []
var running := false
var leaving := 0.0
var near_body: Enemy = null
var kills := 0
var shots_taken := 0
var clock := 0.0
## Counts down while the player falls, before the results come up.
var dying := 0.0
var killer := ""
## Tests set this so nothing grabs the mouse or saves settings.
var quiet := false

var _sun := DirectionalLight3D.new()
var _air := WorldEnvironment.new()
var _scene := Camera3D.new()
var _search_sound := 0.0

func _ready() -> void:
	_keys()
	_load()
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
	screens.game = self
	layer.add_child(screens)
	screens.play.connect(start)
	screens.resume.connect(resume)
	screens.quit.connect(func() -> void:
		_record("quit")
		get_tree().quit())
	screens.changed.connect(func() -> void:
		_apply()
		_save())
	fx.smoke_from(World.EXIT)
	_people()
	_apply()
	fx.warm(_scene.global_position - _scene.global_basis.z * 5.0)
	screens.open("GREYLINE", "First-person test: the fuel stop", CONTROLS, "Start")

func _keys() -> void:
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			InputMap.action_add_event(action, e)
	for pair: Array in [["fire", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT]]:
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

func start() -> void:
	fx.clear()
	_people()
	hud.reset()
	kills = 0
	shots_taken = 0
	clock = 0.0
	leaving = 0.0
	dying = 0.0
	near_body = null
	player.reset(World.START, World.START_YAW)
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
	running = false
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	screens.open("PAUSED", "%d of %d hostiles left" % [alive(), enemies.size()], CONTROLS, "Resume", true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_record("closed")
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and running and dying <= 0.0 and not quiet:
		_pause()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		settings.window = 1 - int(settings.window)
		_apply()
		_save()
	elif event.is_action_pressed("pause") and running and dying <= 0.0:
		_pause()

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

func player_shot(from: Vector3, along: Vector3, muzzle: Vector3) -> void:
	sfx.near("shot%d" % (randi() % 3), -5.0, 0.03)
	fx.flash(muzzle, 2.2)
	var q := PhysicsRayQueryParameters3D.create(from, from + along * 180.0, 1 | 8)
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if hit else from + along * 120.0
	if randi() % 3 == 0:
		fx.tracer(muzzle, end)
	if hit:
		if hit.collider.has_meta("enemy"):
			var e: Enemy = hit.collider.get_meta("enemy")
			var part: String = hit.collider.get_meta("part")
			var far := from.distance_to(end)
			var damage: float = Tune.GUN.damage * Body.carry(far) * randf_range(0.9, 1.1)
			var pen: float = Tune.GUN.pen * lerpf(1.0, Tune.FAR_PEN, smoothstep(Tune.NEAR, Tune.FAR, far))
			player.hits += 1
			_struck(e, part, damage, pen, end, along)
			# An arm doesn't save what is behind it.
			if part.begins_with("arm") and e.state != Enemy.DEAD:
				q.from = end + along * 0.02
				q.to = end + along * 0.6
				q.exclude = e.arm_boxes()
				var behind := get_world_3d().direct_space_state.intersect_ray(q)
				if behind and behind.collider.has_meta("enemy") and behind.collider.get_meta("enemy") == e:
					_struck(e, behind.collider.get_meta("part"), damage * Tune.THROUGH_ARM, pen * 0.85, behind.position, along)
		else:
			fx.impact(end, hit.normal, hit.collider.get_meta("kind", "dirt"))
	noise(from, Tune.NOISE.shot)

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

func enemy_shot(who: Enemy, from: Vector3, along: Vector3, muzzle: Vector3) -> void:
	shots_taken += 1
	var far := from.distance_to(player.eye())
	sfx.at("shot%d" % (randi() % 3) if far < 24.0 else "shot_far", muzzle, 2.0, 9.0)
	fx.flash(muzzle, 2.4)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + along * 150.0, 1 | 2))
	var end: Vector3 = hit.position if hit else from + along * 110.0
	fx.tracer(muzzle, end, Color(1.0, 0.7, 0.4, 0.8))
	if hit and hit.collider == player:
		var share := Body.carry(far) * randf_range(0.9, 1.1) * float(Tune.PLAYER.toughness)
		var pen: float = Tune.GUN.pen * lerpf(1.0, Tune.FAR_PEN, smoothstep(Tune.NEAR, Tune.FAR, far))
		player.take_hit(player.part_at(hit.position), Tune.GUN.damage * share, pen, from, who.info.name)
		return
	if hit:
		fx.impact(end, hit.normal, hit.collider.get_meta("kind", "dirt"))
	var close := Geometry3D.get_closest_point_to_segment(player.eye(), from, end)
	if close.distance_to(player.eye()) < 1.4:
		player.near_miss()

func enemy_died(e: Enemy) -> void:
	kills += 1
	hud.note("%s down" % e.info.name + (", bled out" if e.body.bleeding > 0 and not e.body.hp.head <= 0.0 and e._hurt < 0.4 else ""))

func _process(dt: float) -> void:
	meter.tick(running)
	if not running:
		return
	if dying > 0.0:
		near_body = null
		leaving = 0.0
		dying -= dt
		if dying <= 0.0:
			_end(false, killer)
		return
	clock += dt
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

func _search(dt: float) -> void:
	near_body = null
	player.searching = false
	var best := 2.0
	for e in enemies:
		var d := e.global_position.distance_to(player.global_position)
		if e.state == Enemy.DEAD and not e.looted and d < best:
			best = d
			near_body = e
	for e in enemies:
		if e != near_body:
			e.searched = 0.0
	if near_body == null:
		return
	if not player._held("search"):
		near_body.searched = 0.0
		return
	if near_body.searched == 0.0:
		sfx.near("search", -8.0)
	player.searching = true
	near_body.searched += dt
	if near_body.searched >= 1.2:
		near_body.looted = true
		player.spare += near_body.loot
		hud.note("+%d rifle rounds" % near_body.loot)
		if near_body.kind == "deserter":
			player.medkits += 1
			hud.note("+1 medkit")
		else:
			player.bandages += 1
			hud.note("+1 bandage")
		_take_gear(near_body.body)

## Swaps onto anything they wore that would stop more than yours still can.
func _take_gear(from: Body) -> void:
	var mine := player.body
	if from.armor != "" and _worth(Body.ARMORS, from.armor, from.armor_left) > _worth(Body.ARMORS, mine.armor, mine.armor_left):
		mine.armor = from.armor
		mine.armor_left = from.armor_left
		hud.note("Put on their %s, %d%% left" % [Body.ARMORS[mine.armor].name.to_lower(), _left(Body.ARMORS, mine.armor, mine.armor_left)])
	if from.helmet != "" and _worth(Body.HELMETS, from.helmet, from.helmet_left) > _worth(Body.HELMETS, mine.helmet, mine.helmet_left):
		mine.helmet = from.helmet
		mine.helmet_left = from.helmet_left
		hud.note("Put on their %s, %d%% left" % [Body.HELMETS[mine.helmet].name.to_lower(), _left(Body.HELMETS, mine.helmet, mine.helmet_left)])

static func _worth(table: Dictionary, id: String, left: float) -> float:
	return table[id].grade * left if id != "" else 0.0

static func _left(table: Dictionary, id: String, left: float) -> int:
	return roundi(100.0 * left / table[id].points)

func _end(won: bool, by := "") -> void:
	if not running:
		return
	running = false
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sfx.near("win" if won else "lose", -8.0, 0.0)
	var accuracy := roundi(100.0 * player.hits / player.shots) if player.shots > 0 else 0
	var ran := _record("left" if won else "died")
	screens.open("YOU GOT OUT" if won else "YOU DIED", "" if won else ("You bled out" if by == "" else "Killed by a %s" % by.to_lower()),
		"Time  %d:%02d\nHostiles down  %d of %d\nAccuracy  %d%%\n\nHow it ran\n%s" % [int(clock) / 60, int(clock) % 60, kills, enemies.size(), accuracy, ran], "Go again")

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
