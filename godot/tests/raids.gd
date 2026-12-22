extends Node
## Plays raids with a bot of average aim and prints how they went. Run it with:
## godot --headless --fixed-fps 60 --path . res://tests/raids.tscn -- 10
## It exits with an error if the basics are broken: nobody shoots, nobody can die, or nobody can leave.

const ROUTE := [Vector3(-26, 0, 21), Vector3(-15, 0, 12.5), Vector3(-9.4, 0, -5), Vector3(-9.4, 0, -9), Vector3(5, 0, -5), Vector3(16, 0, 0), Vector3(26, 0, -5), Vector3(27, 0, -18), Vector3(36.5, 0, -30.5)]

var main: Node
var p: Player
var path := PackedVector3Array()
var step := 0
var stop := 0
var target: Enemy
var seen := 0.0
var error := Vector2.ZERO
var stuck := 0.0
var damage := 0.0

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
	for i in count:
		seed(i + (int(args[1]) if args.size() > 1 else 0) * 1000)
		_begin()
		while main.running and main.clock < 420.0:
			await get_tree().physics_frame
			_play(1.0 / 60.0)
		if p.health <= 0.0:
			died += 1
		elif main.leaving >= Tune.EXTRACT_TIME:
			won += 1
		shot_at += main.shots_taken
		kills += main.kills
		print("raid %d: %s, %ds, kills %d, health %d, shot at %d times, hit for %d, %d/%d rounds hit, medkits left %d" % [i, "died" if p.health <= 0.0 else ("left" if main.leaving >= Tune.EXTRACT_TIME else "STUCK at %s" % p.global_position), main.clock, main.kills, p.health, main.shots_taken, damage, p.hits, p.shots, p.medkits])
		main.running = false
	print("TOTAL left %d, died %d, of %d. Kills %.1f a raid" % [won, died, count, float(kills) / count])
	get_tree().quit(0 if shot_at > 0 and kills > 0 and won + died == count else 1)

func _begin() -> void:
	main.start()
	p.bot = { ready = true }
	path.clear()
	stop = 0
	target = null
	damage = 0.0
	stuck = 0.0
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
			var to := e.global_position - p.global_position
			var ahead := absf(angle_difference(p.yaw, atan2(-to.x, -to.z))) < 0.9
			if e.state != Enemy.DEAD and to.length() < best and (ahead or e.state == Enemy.FIGHT) and _clear(e):
				best = to.length()
				target = e
				seen = 0.0
				error = Vector2(randf_range(-0.05, 0.05), randf_range(-0.03, 0.03))
	if target != null:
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
		if main.near_body != null:
			bot.search = true
		elif p.healing <= 0.0 and p.reloading <= 0.0:
			_walk(bot, dt)
	p.bot = bot

func _walk(bot: Dictionary, dt: float) -> void:
	if path.is_empty():
		path = main.world.path(p.global_position, ROUTE[stop])
		step = 0
	if step >= path.size():
		path.clear()
		stop = mini(stop + 1, ROUTE.size() - 1)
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
