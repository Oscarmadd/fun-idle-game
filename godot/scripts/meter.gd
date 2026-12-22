class_name Meter
## Measures real frame times, because an average alone hides stutter.

const RECENT := 600

var now := 0.0
var low := 0.0
var frames: Array[float] = []
## The longest single frames, as [milliseconds, seconds into the raid].
var slowest: Array = []
var _recent: Array[float] = []
var _last := 0
var _sum := 0.0
var _count := 0

func start() -> void:
	frames.clear()
	slowest.clear()
	_recent.clear()
	_last = 0

func tick(keep: bool, clock := 0.0) -> void:
	var t := Time.get_ticks_usec()
	if _last > 0:
		var ms := (t - _last) / 1000.0
		_recent.append(ms)
		if _recent.size() > RECENT:
			_recent.pop_front()
		if keep:
			frames.append(ms)
			if ms > 25.0 and (slowest.size() < 6 or ms > slowest[-1][0]):
				slowest.append([ms, clock])
				slowest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
				slowest.resize(mini(slowest.size(), 6))
		_sum += ms
		_count += 1
		if _sum > 250.0:
			now = 1000.0 * _count / _sum
			low = worst(_recent)
			_sum = 0.0
			_count = 0
	_last = t

## Frame rate over the slowest 1% of frames.
static func worst(list: Array[float]) -> float:
	if list.is_empty():
		return 0.0
	var sorted := list.duplicate()
	sorted.sort()
	var n := maxi(1, sorted.size() / 100)
	var sum := 0.0
	for i in n:
		sum += sorted[sorted.size() - 1 - i]
	return 1000.0 * n / sum

func average() -> float:
	var sum := 0.0
	for ms in frames:
		sum += ms
	return 1000.0 * frames.size() / sum if sum > 0.0 else 0.0
