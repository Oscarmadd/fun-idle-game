extends Node
## Plays raids with a bot of average aim and prints how they went. Run it with:
## godot --headless --fixed-fps 60 --path . res://tests/raids.tscn -- 10
## It exits with an error if the basics are broken: nobody shoots, nobody can die, or nobody can leave.


var main: Node
## The nearest two places, then a way out.
var plan: Array[Vector3] = []
var p: Player
var path := PackedVector3Array()
var step := 0
var stop := 0
var target: Enemy
var seen := 0.0
var error := Vector2.ZERO
var stuck := 0.0
var damage := 0.0
var prize: Node3D
var facing := 0.0
var people := 0
## How long the bot has been standing about.
var still := 0.0
var last := Vector3.ZERO

func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	main.quiet = true
	add_child(main)
	p = main.player
	p.fired.connect(func() -> void: error += Vector2(randf_range(-0.004, 0.004), 0.003))
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() > 0 else 6
	var won := 0
	var shot_at := 0
	var kills := 0
	var died := 0
	var worth := 0
	for i in count:
		seed(i + (int(args[1]) if args.size() > 1 else 0) * 1000)
		_begin()
		while main.running and main.clock < 1500.0 and still < 60.0:
			await get_tree().physics_frame
			_play(1.0 / 60.0)
			still = 0.0 if p.global_position.distance_to(last) > 1.5 else still + 1.0 / 60.0
			if still == 0.0:
				last = p.global_position
		if p.health <= 0.0:
			died += 1
		elif main.leaving >= Tune.EXTRACT_TIME:
			won += 1
		shot_at += main.shots_taken
		kills += main.kill_list.size()
		worth += main.menu.report.get("worth", 0)
		print("raid %d: %s, %ds, kills %d of %d, health %d, shot at %d times, hit for %d, %d/%d rounds hit, searched %d, brought home %s" % [i, "died" if p.health <= 0.0 else ("left" if main.leaving >= Tune.EXTRACT_TIME else "STUCK at %s with %d + %d rounds" % [p.global_position, p.mag, p.spare]), main.clock, main.kill_list.size(), people, p.health, main.shots_taken, damage, p.hits, p.shots, main.tally.searched, Data.cash(main.menu.report.get("worth", 0))])
		var dear: Array = main.menu.report.get("items", []).duplicate()
		dear.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Data.value(a) > Data.value(b))
		print("    " + ", ".join(dear.slice(0, 5).map(func(d: Dictionary) -> String: return "%s %s" % [Data.name_of(d.id), Data.cash(Data.value(d))])))
		main.running = false
	print("TOTAL left %d, died %d, of %d. Kills %.1f and worth %d a raid" % [won, died, count, float(kills) / count, worth / count])
	get_tree().quit(0 if shot_at > 0 and kills > 0 and won + died == count else 1)

func _begin() -> void:
	# Everybody starts with the same fresh kit.
	main.profile = Profile.new()
	main.profile.quiet = true
	main.profile.first()
	main.menu.report = {}
	main.profile.settings.map = "docks" if OS.get_cmdline_user_args().has("docks") else "valley"
	main.profile.settings.night = OS.get_cmdline_user_args().has("night")
	main.start(main.profile.scav_setup() if OS.get_cmdline_user_args().has("drifter") else {})
	people = main.enemies.size()
	p.bot = { ready = true }
	path.clear()
	stop = 0
	plan.clear()
	var at := p.global_position
	var left: Array = main.world.places.duplicate()
	for i in 2:
		left.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_to(at) < b.at.distance_to(at))
		var place: Dictionary = left.pop_front()
		for route: Array in place.routes:
			for spot: Vector3 in route:
				plan.append(spot)
		at = place.at
	plan.append(main.exits[0].at if main.exits[0].at.distance_to(at) < main.exits[1].at.distance_to(at) else main.exits[1].at)
	target = null
	prize = null
	damage = 0.0
	stuck = 0.0
	still = 0.0
	if not p.hurt.is_connected(_ouch):
		p.hurt.connect(_ouch)

func _ouch(_from: Vector3) -> void:
	damage += 1

func _clear(e: Enemy) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p.eye(), e.global_position + Vector3.UP * 1.3, 1)
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _play(dt: float) -> void:
	var bot := { ready = true, move = Vector2.ZERO }
	if target != null and (target.state == Enemy.DEAD or not _clear(target)):
		target = null
	if target == null:
		var best := 55.0
		for e: Enemy in main.enemies:
			if e.calm:
				continue
			var to := e.global_position - p.global_position
			var ahead := absf(angle_difference(p.yaw, atan2(-to.x, -to.z))) < 0.9
			if e.state != Enemy.DEAD and to.length() < best and (ahead or e.state == Enemy.FIGHT) and _clear(e):
				best = to.length()
				target = e
				seen = 0.0
				error = Vector2(randf_range(-0.05, 0.05), randf_range(-0.03, 0.03))
	if target != null:
		main.close_bag()
		seen += dt
		var to := target.global_position + Vector3.UP * lerpf(1.32, 0.85, target._low) - p.eye()
		error = error.lerp(Vector2.from_angle(randf() * TAU) * 0.006, dt * 3.0)
		var want := Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length())) + error
		p.yaw = lerp_angle(p.yaw, want.x, minf(1.0, dt * 9.0))
		p.pitch = lerpf(p.pitch, want.y, minf(1.0, dt * 9.0))
		bot.aim = true
		bot.fire = seen > 0.45 and fmod(seen, 0.9) < 0.5 and absf(angle_difference(p.yaw, want.x)) < 0.05
		bot.move = Vector2(sin(main.clock * 1.6), 0) * 0.7
	else:
		if p.health < 60.0 or p.body.hp.chest < 40.0:
			p.heal("medkit")
		if p.body.bleeding > 0:
			p.heal("bandage")
		if p.mag < 12:
			p.reload()
		if main.searching != null:
			_loot()
		elif main.near != null and not main.near.has_meta("bot") and p._free_hands():
			main.near.set_meta("bot", true)
			main.begin_search(main.near)
		elif p.healing <= 0.0 and p.reloading <= 0.0:
			_walk(bot, dt)
	p.bot = bot

## Waits for everything to turn up, then takes it.
func _loot() -> void:
	if main.searching.has_meta("seen") and p.bag.loot.items.all(func(i: Dictionary) -> bool: return not i.get("hid", false)):
		main.bag._take_all()
		main.close_bag()

## The nearest body or container worth a detour.
func _prize() -> Node3D:
	var best: Node3D = null
	var things: Array[Node3D] = []
	things.append_array(main.boxes)
	things.append_array(main.enemies.filter(func(e: Enemy) -> bool: return e.state == Enemy.DEAD))
	for t in things:
		var d := t.global_position.distance_to(p.global_position)
		if d < 14.0 and not t.has_meta("bot") and (best == null or d < best.global_position.distance_to(p.global_position)):
			best = t
	return best

func _walk(bot: Dictionary, dt: float) -> void:
	if prize == null and path.is_empty():
		prize = _prize()
		if prize != null:
			var front := prize.global_basis.z if prize is Box else Vector3.ZERO
			path = main.world.path(p.global_position, prize.global_position + front * 0.95)
			step = 0
			if path.is_empty():
				prize.set_meta("bot", true)
				prize = null
	if prize != null and (step >= path.size() or stuck > 3.5):
		# Turn to face it, and give up on it if it can't be reached from here.
		var to := prize.global_position - p.global_position
		p.yaw = lerp_angle(p.yaw, atan2(-to.x, -to.z), minf(1.0, dt * 9.0))
		p.pitch = lerpf(p.pitch, -0.7, dt * 6.0)
		facing += dt
		if facing > 0.8 or prize.has_meta("bot"):
			prize.set_meta("bot", true)
			prize = null
			facing = 0.0
			stuck = 0.0
			path.clear()
		return
	if path.is_empty():
		path = main.world.path(p.global_position, plan[stop])
		step = 0
	if step >= path.size():
		path.clear()
		stop = mini(stop + 1, plan.size() - 1)
		return
	var to := path[step] - p.global_position
	to.y = 0
	if to.length() < 0.45:
		step += 1
		stuck = 0.0
		return
	stuck += dt
	if stuck > 4.0:
		stuck = 0.0
		path.clear()
		return
	p.yaw = lerp_angle(p.yaw, atan2(-to.x, -to.z), minf(1.0, dt * 6.0))
	p.pitch = lerpf(p.pitch, 0.0, dt * 4.0)
	var local := Basis(Vector3.UP, -p.yaw) * to.normalized()
	bot.move = Vector2(local.x, local.z)
