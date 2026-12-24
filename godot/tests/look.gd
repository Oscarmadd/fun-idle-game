extends Node
## Takes pictures of menus, guns and the search for a person to look over:
## godot --path . res://tests/look.tscn -- <folder> menus|guns|search

var main: Node
var p: Player
var out := ""

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	main = load("res://main.tscn").instantiate()
	main.quiet = true
	add_child(main)
	p = main.player
	main.settings.quality = 1
	main.settings.scale = 1.0
	main._apply()
	seed(4)
	await _wait(6)
	await call(args[1])
	get_tree().quit()

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(title: String) -> void:
	await _wait(2)
	print("SHOT %s: %d triangles, %d draws" % [title, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, title], 0.85)

func menus() -> void:
	await _shot("menu_home")
	var own: Profile = main.profile
	own.money = 400000
	own.level = 16
	for id: String in ["gold", "bolts", "planks", "hose", "wires", "scope8", "longbow", "mauler", "nvg", "vgrip", "padstock", "fuel", "gpu", "ration", "dray"]:
		Carry.auto_put(own.stash, Data.make(id))
	own.rooms = { generator = 1, workbench = 2, crew = 1 }
	own.refresh()
	own.catch_up()
	for t: Array in Menu.TABS.filter(func(m: Array) -> bool: return OS.get_cmdline_user_args().size() < 3 or m[0] in OS.get_cmdline_user_args()):
		main.menu.show_tab(t[0])
		await _wait(3)
		if main.menu._board != null:
			main.menu._board.select(own.kit.gun.uid)
		await _shot("menu_" + t[0])

func _begin(kit: Dictionary) -> void:
	var setup: Dictionary = main.profile.raid_setup()
	setup.kit = kit
	main.start(setup)
	main.hud._open = 99.0
	p.bot = { ready = true }

func _kit(id: String, mods := {}) -> Dictionary:
	var k := Carry.empty_kit(Carry.grid(2, 2))
	k.gun = Data.make(id, mods)
	k.gun.loaded.n = 5
	k.armor = Data.make("plate3")
	Carry.wear_pack(k, Data.make("field"))
	Carry.auto_put(k.pack_grid, Data.make(Data.caliber(k.gun) + "_std"))
	Carry.auto_put(k.pack_grid, Data.make("grenade"))
	return k

func guns() -> void:
	var only := OS.get_cmdline_user_args().slice(2)
	for id: String in only if not only.is_empty() else Data.all.guns.keys():
		_begin(_kit(id, { grip = "vgrip" } if Data.takes(id, "vgrip") else {}))
		for e: Enemy in main.enemies:
			e.global_position.x += 60
		await _wait(25)
		await _shot("gun_%s_hip" % id)
		p.bot = { ready = true, aim = true }
		await _wait(30)
		await _shot("gun_%s_aim" % id)
		p.bot = { ready = true }
		p.reload()
		await _wait(40)
		await _shot("gun_%s_load" % id)

## The bag with a gun picked out, a scavenger on a scav run before and after a shot, the results and the settings.
func raid() -> void:
	_begin(_kit("kr5", { sight = "dot", muzzle = "brake", grip = "vgrip" }))
	Carry.auto_put(p.bag.kit.pack_grid, Data.make("scope4"))
	main.profile.examine("scope4")
	for id: String in ["dot", "brake", "vgrip", "scope4", "plate3", "field"]:
		main.profile.examine(id)
	await _wait(6)
	# What is left on screen once nothing has changed for a while.
	p.mag = 30
	for part: String in main.hud._up:
		main.hud._up[part] = 0.0
		main.hud._shown[part] = 0.0
	await _shot("raid_quiet")
	await _wait(24)
	main.open_bag(null)
	await _wait(6)
	await _shot("raid_bag")
	main.bag.board.select(p.gun.uid)
	await _wait(4)
	await _shot("raid_inspect")
	main.bag.board.select(0)
	p.body.hp.chest = 41.0
	p.body.hp.leg_l = 0.0
	main.close_bag()
	p.global_position = main.boxes[0].global_position + Vector3(0.9, 0.1, 0)
	await _wait(3)
	main.searching = main.boxes[0]
	main.boxes[0].loot = Haul.box(Data.open_container(main.boxes[0].type, main.profile.luck) + [Data.make("bolts"), Data.make("scope8")])
	main.open_bag(main.boxes[0])
	await _wait(20)
	await _shot("raid_loot")
	main.close_bag()
	main.hud.check()
	await _wait(24)
	await _shot("raid_check")
	main.start(main.profile.scav_setup())
	main.hud._open = 99.0
	p.bot = { ready = true }
	var e: Enemy = main.enemies.filter(func(x: Enemy) -> bool: return x.kind == "scav")[0]
	for far: float in [5.0, 30.0]:
		e.global_position = p.global_position - Basis(Vector3.UP, p.yaw) * Vector3(0, 0, far)
		e._was = e.global_position
		e.route = [e.global_position]
		e._wait = 99.0
		e.calm = true
		await _wait(20)
		await _shot("raid_scav_%d" % int(far))
	e.calm = false
	e._react = 99.0
	await _wait(3)
	await _shot("raid_scav_hostile")
	main._end(true)
	await _wait(4)
	await _shot("raid_report")
	main.menu.show_tab("raid")
	main.screens.open("Settings")
	await _wait(3)
	await _shot("raid_settings")

func search() -> void:
	_begin(_kit("kr5", { sight = "dot" }))
	for e: Enemy in main.enemies:
		e.global_position.x += 60
	var only := OS.get_cmdline_user_args().slice(2)
	for box: Box in main.boxes:
		if box.type in only and not p.has_meta(box.type):
			p.set_meta(box.type, 1)
			await _try(box, box.type)
	if not "body" in only:
		return
	var e: Enemy = main.enemies[0]
	e.global_position = Vector3(-30, 0, 28)
	e._was = e.global_position
	await _wait(6)
	e._die(Vector3(0.6, 0, -0.4), "chest")
	await _wait(110)
	await _try(e, "body")

func _try(t: Node3D, title: String) -> void:
	var front := t.global_basis.z if t is Box else Vector3(1, 0, 0.3).normalized()
	p.global_position = Vector3(t.global_position.x, 0, t.global_position.z) + front * 1.05
	p.velocity = Vector3.ZERO
	p.yaw = atan2(front.x, front.z)
	await _wait(20)
	main.begin_search(t)
	for i in 5:
		await _wait(35)
		await _shot("%s_%d" % [title, i])
	await _wait(200)
	await _shot(title + "_bag")
	main.close_bag()
	await _wait(20)

## Walks a camera through the map: places from above and from the ground, then the weather.
func places() -> void:
	var only := OS.get_cmdline_user_args().slice(2)
	for id: String in only:
		var part := id.split(":")
		var setup: Dictionary = main.profile.raid_setup()
		setup.kit = _kit("kr5")
		setup.weather = part[1] if part.size() > 1 else "clear"
		setup.night = part.size() > 2
		setup.map = Data.all.places[part[0]][1]
		if part.size() > 2 and part[2] != "bare":
			setup.kit.eyes = Data.make(part[2])
		main.start(setup)
		main.hud._open = 99.0
		p.bot = { ready = true }
		for e: Enemy in main.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		for place in main.world.places:
			if place.id != part[0]:
				continue
			var spots: Array = [[place.at + Vector3(-place.size.x * 0.55, 15, place.size.y * 0.75), place.at], [place.at + Vector3(place.size.x * 0.6, 12, -place.size.y * 0.7), place.at],
				[place.routes[0][0] + Vector3.UP * 1.65, place.routes[0][1] + Vector3.UP * 1.2], [place.routes[1][0] + Vector3.UP * 1.65, place.routes[1][1] + Vector3.UP * 1.2]]
			if part.size() > 1:
				spots = [spots[2], [place.at + Vector3(-place.size.x * 0.7, 1.7, place.size.y * 0.4), place.at + Vector3.UP]]
			for i in spots.size():
				p.global_position = Vector3(spots[i][0].x, spots[i][0].y - 1.65, spots[i][0].z)
				p._was = p.global_position
				p.set_physics_process(false)
				var to: Vector3 = spots[i][1] - spots[i][0]
				p.yaw = atan2(-to.x, -to.z)
				p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
				await _wait(24 if part.size() > 1 else 6)
				await _shot("%s_%d" % [id.replace(":", "_"), i])
				print("%s %d: %d draw calls, %dk triangles" % [id, i, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])

## Looks through the doorway nearest each x,z given: doors <map> 112,59.5 86,-5
func doors() -> void:
	var asked := OS.get_cmdline_user_args().slice(2)
	var setup: Dictionary = main.profile.raid_setup()
	setup.kit = _kit("kr5")
	setup.map = asked[0]
	setup.weather = "clear"
	main.start(setup)
	main.hud._open = 99.0
	p.bot = { ready = true }
	p.set_physics_process(false)
	for e: Enemy in main.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	for spot: String in asked.slice(1):
		var at := Vector3(float(spot.get_slice(",", 0)), 0, float(spot.get_slice(",", 1)))
		var gaps: Array = main.world.openings.filter(func(o: Dictionary) -> bool: return o.at.y < 0.3)
		gaps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_to(at) < b.at.distance_to(at))
		for side: float in [-1.0, 1.0]:
			var from: Vector3 = gaps[0].at + gaps[0].turn * Vector3(0.7, 0, side * 3.6)
			p.global_position = from
			p._was = from
			var to: Vector3 = gaps[0].at - from
			p.yaw = atan2(-to.x, -to.z)
			await _wait(8)
			await _shot("door_%s_%d" % [spot, int(side)])

func chart() -> void:
	main.load_map("docks")
	main.menu.show_tab("raid")
	await _wait(6)
	await _shot("menu_docks")
	main.profile.settings.map = "docks"
	_begin(_kit("kr5"))
	main.chart.visible = true
	await _wait(10)
	await _shot("chart")

## Everyone you can meet, side by side, by day.
func people() -> void:
	_begin(_kit("kr5"))
	p.bot = { ready = true }
	p.set_physics_process(false)
	for e: Enemy in main.enemies:
		e.queue_free()
	main.enemies.clear()
	main.hud.visible = false
	p.camera.get_children().map(func(c: Node) -> void: if c is Node3D: c.visible = false)
	var from := Vector3(-46, 0, 19)
	p.global_position = from
	p._was = from
	p.yaw = -PI / 2
	p.pitch = -0.08
	var all := [["scav", "", ""], ["scav", "", ""], ["scav", "vest2", "cap2"], ["scav", "", ""], ["deserter", "plate3", "helm3"], ["guard", "heavy4", "helm4"],
		["rival", "fort5", "helm4"], ["crew", "vest2", ""], ["boss", "plate3", ""], ["butcher", "", ""], ["vesna", "vest2", "helm3"], ["heron", "", ""], ["harbor", "", ""]]
	for i in all.size():
		var e := Enemy.new()
		var row := i / 5
		var at := from + Vector3(2.7, 0, (i % 5 - 2.0) * 0.85)
		e.setup(main, { kind = all[i][0], route = [at, at + Vector3.LEFT] })
		e.body.armor = all[i][1]
		e.body.helmet = all[i][2]
		add_child(e)
		e._facing = PI / 2 + 0.35
		e.calm = true
		await _wait(4)
		e.process_mode = Node.PROCESS_MODE_DISABLED
		if i % 5 == 4 or i == all.size() - 1:
			await _wait(4)
			await _shot("people_%d" % row)
			for c in get_children():
				if c is Enemy:
					c.free()

## How each gun is held: at the hip, walking, running, aiming, firing and loading. Nothing else is drawn, so it is quick.
func hold() -> void:
	var only := OS.get_cmdline_user_args().slice(2)
	for id: String in only if not only.is_empty() else Data.all.guns.keys():
		_begin(_kit(id))
		main.world.visible = false
		main.hud.visible = false
		for e: Enemy in main.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.global_position.y -= 50
		p.gun.loaded.n = p.stats.mag
		for pose: Array in [["hip", { ready = true }, 40], ["walk", { ready = true, move = Vector2(0, -1) }, 17], ["walk2", { ready = true, move = Vector2(0, -1) }, 9],
				["run", { ready = true, move = Vector2(0, -1), run = true }, 26], ["run2", { ready = true, move = Vector2(0, -1), run = true }, 10], ["aim", { ready = true, aim = true }, 45]]:
			p.bot = pose[1]
			await _wait(pose[2])
			await _shot("hold_%s_%s" % [id, pose[0]])
		p.bot = { ready = true }
		await _wait(25)
		p.bot = { ready = true, fire = true }
		await _wait(1)
		p._flash_time = 1.0
		p._flash.visible = true
		await _shot("hold_%s_fire" % id)
		p.bot = { ready = true }
		await _wait(90)
		p.gun.loaded.n = 0
		p.reload()
		for i in 5:
			await _wait(int(p._reload_full * 60.0 / 5.5) - 2)
			await _shot("hold_%s_load%d" % [id, i])

## The first seconds of a raid, and the water.
func opening() -> void:
	_begin(_kit("kr5"))
	p.bot = { ready = true }
	for spot: Array in [["valley", Vector3(0, 0, 6)], ["docks", Vector3(-60, 0, 57)]]:
		var setup: Dictionary = main.profile.raid_setup()
		setup.kit = _kit("breaker")
		setup.map = spot[0]
		setup.weather = "clear"
		main.start(setup)
		main.hud._open = 99.0
		p.bot = { ready = true }
		p.set_physics_process(false)
		var at: Vector3 = spot[1]
		if spot[0] == "valley":
			at.x = main.world.river_x(6.0) - main.world.river_wide * 0.5 - 2.5
		p.global_position = at
		p._was = at
		p.yaw = -PI / 2 - 0.5 if spot[0] == "valley" else PI
		p.pitch = -0.12
		await _wait(20)
		await _shot("water_" + spot[0])

## Leaning out past a corner, both ways, and a front grip in the hand.
func lean() -> void:
	_begin(_kit("kr5", { grip = "vgrip", sight = "dot" }))
	for e: Enemy in main.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = main.world.path(main.world.places[0].at, main.world.places[0].at + Vector3(12, 0, 12))[0]
	for way: Array in [["none", {}], ["left", { lean_left = true }], ["right", { lean_right = true }], ["aim", { lean_right = true, aim = true }]]:
		p.bot = { ready = true }.merged(way[1])
		await _wait(26)
		await _shot("lean_" + way[0])
