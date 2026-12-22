class_name Sfx
extends Node3D
## Plays sounds from a small pool of players, so nothing is created mid-fight.

const NAMES := ["far_light", "far_heavy", "quiet0", "quiet1", "whiz0", "whiz1", "whiz2", "dry", "mag_out", "mag_in", "bolt_pull", "bolt_home", "handle", "case", "step_dirt0", "step_dirt1", "step_dirt2",
	"step_hard0", "step_hard1", "step_hard2", "hit_dirt", "hit_concrete", "hit_wood", "hit_metal", "hit_body", "armor", "clatter", "hurt",
	"fall", "heal", "search", "tick", "win", "lose", "blast"]

## Which recording each gun uses, and its pitch.
const VOICES := {
	pm9 = ["pistol", 1.06], sparrow = ["pistol", 1.14], rook = ["revolver", 1.0], kestrel = ["smg", 1.0],
	kr5 = ["rifle", 1.0], wisp = ["rifle", 1.1], dray = ["assault", 1.0], mauler = ["assault", 0.92],
	vk308 = ["battle", 1.0], harrow = ["battle", 0.95], lynx = ["battle", 1.06], longbow = ["heavy", 1.0],
	breaker = ["shotgun", 1.0], tusk = ["shotgun", 0.94], anvil = ["shotgun", 1.08],
}

var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
var _next := 0
var _rain := AudioStreamPlayer.new()
var _next_placed := 0

func _ready() -> void:
	for n: String in NAMES:
		_streams[n] = load("res://sounds/%s.wav" % n)
	for voice: Array in VOICES.values():
		for i in 3:
			_streams["%s%d" % [voice[0], i]] = load("res://sounds/%s%d.wav" % [voice[0], i])
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_flat.append(p)
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.max_distance = 120.0
		add_child(p)
		_placed.append(p)
	var wind := AudioStreamPlayer.new()
	var loop: AudioStreamWAV = load("res://sounds/wind.wav")
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	wind.stream = loop
	wind.volume_db = -27.0
	add_child(wind)
	wind.play()
	var drops: AudioStreamOggVorbis = load("res://sounds/rain.ogg")
	drops.loop = true
	_rain.stream = drops
	add_child(_rain)

## Rain is there to be noticed, not to be listened to. A roof takes the edge off it.
func rain(much: float) -> void:
	_rain.stream_paused = much <= 0.0
	_rain.volume_db = lerpf(-30.0, -24.0, much)
	if much > 0.0 and not _rain.playing:
		_rain.play()

## A gunshot, in your own hands or somewhere else.
func shot(gun: String, muffled: bool, where := Vector3.INF, far := 0.0) -> void:
	var voice: Array = VOICES[gun]
	if where == Vector3.INF:
		near("quiet%d" % (randi() % 2) if muffled else "%s%d" % [voice[0], randi() % 3], -6.0 if muffled else -6.5, 0.03, voice[1])
	elif muffled:
		at("quiet%d" % (randi() % 2), where, -4.0, 5.0, 0.05, voice[1])
	elif far < 28.0:
		at("%s%d" % [voice[0], randi() % 3], where, 1.0, 9.0, 0.05, voice[1])
	else:
		at("far_" + ("heavy" if voice[0] in ["shotgun", "heavy"] else "light"), where, 3.0, 13.0, 0.06, voice[1])

## A round going past your head. It moves, so you hear which side it came from and where it went.
func whiz(closest: Vector3, way: Vector3, share: float) -> void:
	var p := at("whiz%d" % (randi() % 3), closest - way * 2.5, lerpf(4.0, -9.0, share), 3.0, 0.1)
	var fly := create_tween()
	fly.tween_property(p, "global_position", closest + way * 7.0, 0.16)

## A sound in the player's own ears.
func near(sound: String, db := 0.0, wobble := 0.05, pitch := 1.0) -> void:
	var p := _flat[_next]
	_next = (_next + 1) % _flat.size()
	p.stream = _streams[sound]
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(1.0 - wobble, 1.0 + wobble)
	p.play()

## A sound somewhere in the world. `size` is how many metres away it is still at full strength.
func at(sound: String, where: Vector3, db := 0.0, size := 4.0, wobble := 0.07, pitch := 1.0) -> AudioStreamPlayer3D:
	var p := _placed[_next_placed]
	_next_placed = (_next_placed + 1) % _placed.size()
	p.stream = _streams[sound]
	p.global_position = where
	p.volume_db = db
	p.unit_size = size
	p.pitch_scale = pitch * randf_range(1.0 - wobble, 1.0 + wobble)
	p.play()
	return p
