extends Node
## Tries out what a raid bot doesn't: swapping, every way of loading, grenades, sway, putting things
## down, dying, selling, building and saving. Run it with:
## godot --headless --fixed-fps 60 --path . res://tests/rules.tscn
## or with "-- 0 3" at the end for only every third gun, starting at the first; "-- none" for no guns.

var main: Node
var p: Player
var wrong := 0

func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	main.quiet = true
	add_child(main)
	p = main.player
	seed(7)
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] != "none":
		await _loading(int(args[0]) if args.size() > 1 else 0, int(args[1]) if args.size() > 1 else 1)
	if args.size() < 2:
		await _hands()
		_sway()
		await _fittings()
		await _ground()
		_money()
		await _death()
		_saving()
		await _doors()
		await _night()
		await _drifter()
		await _leaning()
		await _losing_you()
		await _maps()
		_doorways()
	print("RULES %s" % ("all fine" if wrong == 0 else "%d WRONG" % wrong))
	get_tree().quit(1 if wrong > 0 else 0)

func _check(good: bool, what: String) -> void:
	if not good:
		wrong += 1
		print("WRONG: " + what)

func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await get_tree().process_frame

func _start(gun: String, second := "") -> void:
	main.profile = Profile.new()
	main.profile.quiet = true
	main.profile.first()
	var k: Dictionary = main.profile.kit
	k.gun = Data.make(gun)
	k.gun.loaded.n = 0
	k.second = Data.make(second) if second != "" else null
	Carry.wear_pack(k, Data.make("field"))
	main.start()
	p.gun.loaded.n = 0
	p.bot = { ready = true }
	for e: Enemy in main.enemies:
		e.global_position = Vector3(60, -50, 60)
		e.process_mode = Node.PROCESS_MODE_DISABLED

## A locked room stays shut without its key, and each opening wears the key.
func _doors() -> void:
	_start("kr5")
	var d: Door = main.doors[0]
	main._unlock(d)
	_check(main.tally.vaults == 0, "a door opened without a key")
	var key := Data.make(d.key())
	var uses: int = key.uses
	p.bag.spill(key)
	main._unlock(d)
	await _wait(1.0)
	_check(main.tally.vaults == 1, "the key didn't open its door")
	_check(key.uses == uses - 1, "the key didn't wear")

func _night() -> void:
	for gear: String in ["torch", "nvg", "thermal"]:
		main.profile = Profile.new()
		main.profile.quiet = true
		main.profile.first()
		main.profile.settings.night = true
		main.profile.kit.eyes = Data.make(gear)
		main.start()
		p.bot = { ready = true }
		await _wait(0.1)
		_check(p.goggles, "%s didn't start on at night" % gear)
		_check(p.lit() == (gear == "torch"), "%s and the light don't match" % gear)
		p.see_at_night(false)
		_check(not p.lit() and main.hud.gear == "", "%s didn't switch off" % gear)

## Every map has its keys, names and jobs in order, and can be raided after another one.
func _maps() -> void:
	for id: String in main.MAPS:
		_start("kr5")
		main.profile.settings.map = id
		main.start()
		await _wait(0.1)
		_check(main.map == id and main.world.places.size() > 5, "%s didn't load" % id)
		_check(main.exits.size() == 2 and main.boxes.size() == main.world.boxes.size(), "%s is missing ways out or containers" % id)
		for v in main.world.vaults:
			_check(Data.items.has("key_" + v.id), "no key opens the %s" % v.name)
		for place in main.world.places:
			_check(Data.all.places.get(place.id, ["", ""])[1] == id, "%s has no name for jobs" % place.id)
		for spot in main.world.starts + main.world.exits:
			_check(main.world.is_open(spot.at), "%s has a start or a way out inside something" % id)
	for task: Dictionary in Data.all.tasks:
		_check(task.goal.get("place", "fuel") in Data.all.places, "%s sends you nowhere" % task.name)

## Drifters leave you alone until you shoot one, and your own kit stays home.
## No wall, shelf or box may stand in a doorway, and no wall may cross a window.
func _doorways() -> void:
	Blocks.watched = true
	for id: String in main.MAPS:
		var map: World = main.MAPS[id].new()
		add_child(map)
		map.build()
		var things := map.blocks.drawn + map.blocks.solids
		for spot: Array in map.boxes:
			var tall: Vector3 = Box.SHAPES[spot[0]].size
			things.append({ at = spot[1] + Vector3.UP * tall.y / 2, size = tall, turn = Basis(Vector3.UP, spot[2]) })
		for o in map.openings:
			var door: bool = o.at.y < 0.3
			var high := minf(o.size.y, 2.1) - 0.3
			var gap := Vector3(o.size.x - 0.24, high, o.thick + (1.5 if door else 0.24))
			var from := Transform3D(o.turn, o.at + Vector3.UP * (0.18 + high / 2))
			for t: Dictionary in things:
				if t.at.distance_to(from.origin) < 30.0 and _overlap(from, gap, Transform3D(t.turn, t.at), t.size):
					_check(false, "something %s stands in the %s at %s on %s" % [t.size, "doorway" if door else "window", o.at, id])
					break
		map.queue_free()
	Blocks.watched = false

func _overlap(a: Transform3D, a_size: Vector3, b: Transform3D, b_size: Vector3) -> bool:
	for axis: Vector3 in [a.basis.x, a.basis.y, a.basis.z, b.basis.x, b.basis.y, b.basis.z]:
		var reach := 0.0
		for i in 3:
			reach += (absf(axis.dot(a.basis[i])) * a_size[i] + absf(axis.dot(b.basis[i])) * b_size[i]) / 2
		if absf((b.origin - a.origin).dot(axis)) > reach - 0.01:
			return false
	return true

func _drifter() -> void:
	_start("kr5")
	var mine: Dictionary = main.profile.kit
	var jobs: Dictionary = main.profile.tasks.duplicate(true)
	main.start(main.profile.scav_setup())
	p.bot = { ready = true }
	var them: Array = main.enemies.filter(func(e: Enemy) -> bool: return e.kind == "scav")
	_check(them.size() > 1 and them.all(func(e: Enemy) -> bool: return e.calm), "drifters aren't friendly on a drifter run")
	them[1].global_position = them[0].global_position + Vector3(3, 0, 0)
	them[0].hit("arm_l", 5.0, 1.0, Vector3.FORWARD)
	_check(not them[0].calm and not them[1].calm, "shooting a drifter upset nobody")
	main._end(false, "a test")
	await _wait(0.2)
	_check(is_same(main.profile.kit, mine) and mine.gun != null, "a drifter run cost you your own gear")
	_check(main.profile.tasks == jobs, "a drifter run counted for a job")
	_check(main.profile.scav_minutes() > 10.0, "a drifter run can be repeated at once")

func _leaning() -> void:
	_start("kr5")
	await _wait(0.2)
	for way: float in [-1.0, 1.0]:
		p.bot = { ready = true, lean_left = way < 0.0, lean_right = way > 0.0 }
		await _wait(0.8)
		var out := (p.eye() - p.global_position).dot(Basis(Vector3.UP, p.yaw).x)
		_check(out * way > 0.3 and p.leaned.collision_layer == 2, "leaning moved the eye %.2f m" % out)
	p.bot = { ready = true }
	await _wait(1.0)
	_check(absf(p.lean) < 0.05 and p.leaned.collision_layer == 0, "the lean never ended")

## Out of sight, an enemy goes by where you were, and needs a moment to find you somewhere else.
func _losing_you() -> void:
	_start("kr5")
	var e: Enemy = main.enemies.filter(func(o: Enemy) -> bool: return o.kind != "scav")[0]
	var spots := []
	var up := Vector3.UP * 1.4
	for n in 4000:
		var at := Vector3(randf_range(-100, 100), 0, randf_range(-100, 100))
		var one := at + Vector3(0, 0, -26)
		var two := at + Vector3(19, 0, -18)
		if main.world.is_open(at) and main.world.is_open(one) and main.world.is_open(two) and p.get_world_3d() != null:
			var free := func(o: Vector3) -> bool: return p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + up, o + up, 1)).is_empty()
			if free.call(one) and free.call(two):
				spots = [at, one, two]
				break
	if spots.is_empty():
		_check(false, "no open ground to test on")
		return
	var stand := func(at: Vector3) -> void:
		p.global_position = at
		p.velocity = Vector3.ZERO
		p.body = Body.new("", "", 50.0)
	e.process_mode = Node.PROCESS_MODE_INHERIT
	e.global_position = spots[0]
	e._facing = 0.0
	stand.call(spots[1])
	var first := 0
	while not e.sees and first < 600:
		e.global_position = spots[0]
		first += 1
		await get_tree().physics_frame
	_check(e.sees, "nobody noticed you standing in the open")
	stand.call(Vector3(0, -40, 0))
	await _wait(3.0)
	_check(not e.sees and Vector2(e._last_seen.x - spots[1].x, e._last_seen.z - spots[1].z).length() < 1.5, "they still knew where you were")
	e.global_position = spots[0]
	e._path.clear()
	e._duck = false
	e._turn_to(spots[1])
	stand.call(spots[2])
	var again := 0
	while not e.sees and again < 1200:
		e.global_position = spots[0]
		again += 1
		await get_tree().physics_frame
	print("seen after %.1f s the first time, %.1f s after moving" % [first / 60.0, again / 60.0])
	_check(again > 25, "they knew at once where you had moved to")
	_check(again < 1200, "they never found you again")
	for i in 600:
		stand.call(Vector3(0, -40, 0))
		await get_tree().physics_frame
	var here := e.global_position
	for i in 3600:
		await get_tree().physics_frame
		if e.state == Enemy.PATROL:
			break
	_check(e.state == Enemy.PATROL and here.distance_to(spots[0]) > 0.5, "they never gave up looking")

## Every gun loads fully from the bag, and no round is made or lost.
func _loading(from: int, every: int) -> void:
	for id: String in Data.all.guns.keys().slice(from, 99, every):
		_start(id)
		var type := Data.caliber(p.gun) + "_std"
		var other := Data.caliber(p.gun) + "_ap"
		Carry.take(p.bag, type, 999)
		Carry.auto_put(p.bag.kit.pack_grid, Data.make(type, {}, 90))
		Carry.auto_put(p.bag.kit.pack_grid, Data.make(other, {}, 40))
		await _wait(0.1)
		p.reload()
		await _wait(p.stats.reload_empty * 2.2 + 1.5)
		_check(p.mag == p.stats.mag, "%s loaded %d of %d" % [id, p.mag, p.stats.mag])
		_check(p.mag + Carry.count(p.bag, type) == 90, "%s: %d rounds of 90 after loading" % [id, p.mag + Carry.count(p.bag, type)])
		var before := p.shots
		p.bot = { ready = true, fire = true, aim = true }
		await _wait(0.4)
		p.bot = { ready = true }
		_check(p.shots > before, id + " does not fire")
		var left := p.mag + Carry.count(p.bag, type)
		await _wait(2.0)
		p.change_rounds()
		await _wait(p.stats.reload_empty * 2.2 + 1.5)
		_check(p.gun.loaded.type != "std", id + " did not change rounds")
		_check(Carry.count(p.bag, type) == left, "%s lost rounds when changing them: %d, not %d" % [id, Carry.count(p.bag, type), left])

func _hands() -> void:
	_start("kr5", "pm9")
	await _wait(0.2)
	p.swap_to("second")
	await _wait(1.5)
	_check(p.gun.get("id") == "pm9", "swapping guns")
	Carry.take(p.bag, "grenade", 9)
	Carry.auto_put(p.bag.kit.pack_grid, Data.make("grenade"))
	var had := p.grenades
	p.pitch = -0.6
	p.throw()
	await _wait(0.9)
	_check(p.grenades == had - 1 and main._bombs.size() == 1, "throwing a grenade")
	if main._bombs.size() == 1:
		main._bombs[0].node.global_position = p.global_position + Vector3(1.0, 0.1, 0)
	var health := p.health
	await _wait(6.0)
	_check(main._bombs.is_empty() and p.health < health, "a grenade at your feet hurts")
	if p.health > 0.0:
		Carry.auto_put(p.bag.kit.pack_grid, Data.make("medkit"))
		var hurt := p.health
		p.heal("medkit")
		await _wait(8.0)
		_check(p.health > hurt, "healing")

## Shots wander more on the move, and less with a grip and a stock.
func _sway() -> void:
	var plain := Tune.handling(Data.gun_stats(Data.make("kr5")), {})
	var steady := Tune.handling(Data.gun_stats(Data.make("kr5", { grip = "vgrip", stock = "padstock" })), {})
	_check(steady.sway < plain.sway and steady.kick_up < plain.kick_up, "grips and stocks steady the gun")
	var most := [0.0, 0.0]
	for i in 2:
		p.wander = Vector2.ZERO
		p.stats = plain
		for n in 1200:
			p._stride += i * 0.13
			p._wander(1.0 / 60.0, float(i), 1.0, 1.0)
			most[i] += p.wander.length() / 1200.0
	print("sway aiming, degrees: still %.2f, walking %.2f; with grip and stock x%.2f" % [rad_to_deg(most[0]), rad_to_deg(most[1]), steady.sway / plain.sway])
	_check(most[1] > most[0] * 1.5, "walking makes the aim worse")

## Every attachment comes off by itself in a raid, and rounds that no longer fit go back in the bag.
func _fittings() -> void:
	_start("kr5")
	var gun: Dictionary = p.gun
	for id: String in ["dot", "brake", "bigmag", "vgrip", "padstock"]:
		gun.mods[Data.all.mods[id].slot] = id
	Carry.wear_pack(p.bag.kit, Data.make("field"))
	p.refit()
	gun.loaded.n = p.stats.mag
	var rounds: int = gun.loaded.n + Carry.count(p.bag, "rifle_std")
	for slot: String in ["grip", "magazine", "sight", "stock", "muzzle"]:
		var others: int = gun.mods.size()
		var id: String = gun.mods[slot]
		main.open_bag(null)
		_check(main.bag.board.selected == gun.uid, "the bag opened without showing the gun in hand")
		main.bag.board.act(Carry.detach(p.bag, gun.uid, slot))
		_check(gun.mods.size() == others - 1 and not gun.mods.has(slot), "%s did not come off by itself" % id)
		_check(p.bag.kit.pack_grid.items.any(func(i: Dictionary) -> bool: return i.id == id) or p.bag.kit.pockets.items.any(func(i: Dictionary) -> bool: return i.id == id), "%s did not end up in the bag" % id)
		main.close_bag()
		await _wait(0.1)
	_check(gun.loaded.n <= p.stats.mag and gun.loaded.n + Carry.count(p.bag, "rifle_std") == rounds, "rounds were made or lost with the big magazine")
	_check(p.gun == gun and Data.gun_stats(gun).view == Data.all.mods.iron.view, "the gun still has its sight")

func _ground() -> void:
	_start("kr5")
	var gold := Data.make("gold")
	Carry.auto_put(p.bag.kit.pack_grid, gold)
	main.open_bag(null)
	await _wait(0.3)
	var found := Carry.find(p.bag, gold.uid)
	Carry.remove(found.grid, gold)
	main.put_down(gold)
	main.close_bag()
	await _wait(0.5)
	_check(main.boxes.any(func(b: Box) -> bool: return b.type == "pile"), "things put down stay on the ground")

func _money() -> void:
	var own: Profile = main.profile
	var item := Data.make("gold")
	Carry.auto_put(own.stash, item)
	var had := own.money
	_check(own.sell(item.uid) == "" and own.money > had, "selling")
	own.money = 500000
	var tried := 0
	for offer: Dictionary in own.stock_of(Data.all.vendors.keys()[0]):
		if own.buy(offer) == "":
			tried += 1
	_check(tried > 0, "buying")

func _death() -> void:
	_start("kr5")
	var gold := Data.make("gold")
	Carry.auto_put(p.bag.kit.pack_grid, gold)
	var safe := Data.make("bolts")
	Carry.auto_put(p.bag.kit.pouch, safe)
	for i in 12:
		p.take_hit("chest", 60.0, 6.0, Vector3(5, 1, 5), "a test")
	await _wait(6.0)
	var own: Profile = main.profile
	_check(not main.running, "dying ends the raid")
	_check(own.count("gold") == 0, "the backpack is lost on death")
	_check(own.count("bolts") == 1, "the pouch is kept on death")

func _saving() -> void:
	var own: Profile = main.profile
	var plain: String = JSON.stringify(Data._whole(JSON.parse_string(JSON.stringify(own.stash))))
	_check(JSON.stringify(own.stash) == plain, "a stash survives saving and loading")
