extends "res://tests/raids.gd"
## Plays one raid and prints the slowest moments of the game's own thinking, without any drawing:
## godot --headless --fixed-fps 60 --path . res://tests/speed.tscn

var _t := 0
var _all: Array[float] = []
var _slow: Array = []

func _process(_dt: float) -> void:
	var t := Time.get_ticks_usec()
	if _t > 0 and main.running:
		var ms := (t - _t) / 1000.0
		_all.append(ms)
		_slow.append([ms, "%.2fs, %s, %s" % [main.clock, main.enemies.map(func(e: Enemy) -> int: return e.state), "searching" if main.searching != null else ("fire" if p.bot.get("fire", false) else "")]])
	_t = t

func _exit_tree() -> void:
	_slow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_all.sort()
	print("middle %.2f ms, 99th %.2f ms, worst %.1f ms" % [_all[_all.size() / 2], _all[_all.size() * 99 / 100], _all[-1]])
	for i in 25:
		print("%.1f ms at %s" % _slow[i])
