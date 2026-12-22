class_name Sfx
extends Node3D
## Plays sounds from a small pool of players, so nothing is created mid-fight.

const NAMES := ["shot0", "shot1", "shot2", "shot_far", "dry", "mag_out", "mag_in", "bolt_pull", "bolt_home", "handle", "case", "step_dirt0", "step_dirt1", "step_dirt2",
	"step_hard0", "step_hard1", "step_hard2", "hit_dirt", "hit_concrete", "hit_wood", "hit_metal", "hit_body", "armor", "clatter", "hurt", "whiz",
	"fall", "heal", "search", "tick", "win", "lose"]

var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
var _next := 0
var _next_placed := 0

func _ready() -> void:
	for n: String in NAMES:
		_streams[n] = load("res://sounds/%s.wav" % n)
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

## A sound in the player's own ears.
func near(sound: String, db := 0.0, wobble := 0.05) -> void:
	var p := _flat[_next]
	_next = (_next + 1) % _flat.size()
	p.stream = _streams[sound]
	p.volume_db = db
	p.pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
	p.play()

## A sound somewhere in the world. `size` is how many metres away it is still at full strength.
func at(sound: String, where: Vector3, db := 0.0, size := 4.0, wobble := 0.07) -> void:
	var p := _placed[_next_placed]
	_next_placed = (_next_placed + 1) % _placed.size()
	p.stream = _streams[sound]
	p.global_position = where
	p.volume_db = db
	p.unit_size = size
	p.pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
	p.play()
