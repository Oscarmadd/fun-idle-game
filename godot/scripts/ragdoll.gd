class_name Ragdoll
## A falling body: thirteen points joined by stiff links, so every death lands differently.

enum { HIP_L, HIP_R, SHOULDER_L, SHOULDER_R, HEAD, KNEE_L, KNEE_R, FOOT_L, FOOT_R, ELBOW_L, ELBOW_R, HAND_L, HAND_R }

const FAT := [0.13, 0.13, 0.13, 0.13, 0.12, 0.08, 0.08, 0.06, 0.06, 0.07, 0.07, 0.05, 0.05]
const TICK := 1.0 / 60.0

var points := PackedVector3Array()
var before := PackedVector3Array()
var done := false
var _links: Array[Array] = []
var _age := 0.0
var _limp := 0.0

## `moving` is the speed they had, and `limp` how suddenly the strength goes: 1 is at once.
func _init(from: PackedVector3Array, moving: Vector3, limp: float) -> void:
	points = from.duplicate()
	before = from.duplicate()
	_limp = limp
	for i in points.size():
		before[i] -= moving * TICK
	for pair: Array in [[HIP_L, HIP_R], [SHOULDER_L, SHOULDER_R], [HIP_L, SHOULDER_L], [HIP_R, SHOULDER_R], [HIP_L, SHOULDER_R], [HIP_R, SHOULDER_L],
			[HEAD, SHOULDER_L], [HEAD, SHOULDER_R], [HIP_L, KNEE_L], [HIP_R, KNEE_R], [KNEE_L, FOOT_L], [KNEE_R, FOOT_R],
			[SHOULDER_L, ELBOW_L], [SHOULDER_R, ELBOW_R], [ELBOW_L, HAND_L], [ELBOW_R, HAND_R]]:
		_links.append([pair[0], pair[1], points[pair[0]].distance_to(points[pair[1]]), false])
	# These only push apart, so necks, knees and legs don't fold through each other.
	for pair: Array in [[HEAD, HIP_L, 0.62], [HEAD, HIP_R, 0.62], [HIP_L, FOOT_L, 0.74], [HIP_R, FOOT_R, 0.66], [KNEE_L, KNEE_R, 0.17], [FOOT_L, FOOT_R, 0.16],
			[SHOULDER_L, HAND_L, 0.42], [SHOULDER_R, HAND_R, 0.36], [HAND_L, HIP_L, 0.3], [HAND_R, HIP_R, 0.3], [KNEE_L, SHOULDER_L, 0.76], [KNEE_R, SHOULDER_R, 0.72], [HAND_L, HAND_R, 0.3]]:
		_links.append([pair[0], pair[1], pair[2], true])

func push(point: int, by: Vector3) -> void:
	before[point] -= by * TICK

func forward() -> Vector3:
	var up := points[SHOULDER_L] + points[SHOULDER_R] - points[HIP_L] - points[HIP_R]
	return up.cross(points[SHOULDER_R] - points[SHOULDER_L]).normalized()

func step(space: PhysicsDirectSpaceState3D) -> void:
	_age += TICK
	# Someone hit in the body sags before they drop.
	var strength := clampf(1.0 - _age / 0.45, 0.0, 1.0) * (1.0 - _limp)
	var fall := Vector3.DOWN * 9.8 * (1.0 - strength * 0.75) * TICK * TICK
	var fastest := 0.0
	var start := points.duplicate()
	for i in points.size():
		var going := (points[i] - before[i]) * 0.988
		before[i] = points[i]
		points[i] += going.limit_length(0.25) + fall
	for round in 7:
		for link in _links:
			var a: int = link[0]
			var b: int = link[1]
			var d := points[b] - points[a]
			var far := maxf(0.001, d.length())
			if link[3] and far >= link[2]:
				continue
			# Joints that only push do it softly, so bodies settle instead of springing open.
			var give := 0.12 if link[3] else 0.5
			var fix: Vector3 = d * ((far - float(link[2])) / far * give)
			points[a] += fix
			points[b] -= fix
		# Knees only bend forward.
		var ahead := forward()
		for side in 2:
			var middle := (points[HIP_L + side] + points[FOOT_L + side]) * 0.5
			var bend := (points[KNEE_L + side] - middle).dot(ahead)
			if bend < 0.02:
				points[KNEE_L + side] += ahead * (0.02 - bend) * 0.5
		for i in points.size():
			var low: float = FAT[i] + 0.05
			if points[i].y < low:
				points[i].y = low
				# Grip on the ground
				before[i].x = lerpf(before[i].x, points[i].x, 0.1)
				before[i].z = lerpf(before[i].z, points[i].z, 0.1)
	for i in points.size():
		var way := points[i] - start[i]
		if way.length() > 0.002:
			var to := start[i] + way + way.normalized() * float(FAT[i])
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start[i], to, 1))
			if hit and hit.normal.y < 0.9:
				points[i] = hit.position + hit.normal * float(FAT[i])
				before[i] = points[i].lerp(before[i], 0.2)
		fastest = maxf(fastest, points[i].distance_to(start[i]))
	done = _age > 5.0 or (_age > 1.2 and fastest < 0.0012)
