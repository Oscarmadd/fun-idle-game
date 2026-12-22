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
	main.settings.quality = 0
	main.settings.scale = 0.7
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
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, title], 0.85)

func menus() -> void:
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
		var goal := 0.08 + i * 0.2
		while p.work.get("t", 9.0) < goal:
			await get_tree().process_frame
		await _shot("%s_%d" % [title, i])
	while not main.bag_open:
		await get_tree().process_frame
	await _wait(70)
	await _shot(title + "_bag")
	main.close_bag()
	await _wait(20)
