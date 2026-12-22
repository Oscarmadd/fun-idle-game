class_name Chart
extends Control
## The paper map: places, roads, the river, the ways out, and where your jobs send you.

const PAPER := Color(0.71, 0.67, 0.56)
const LINE := Color(0.24, 0.21, 0.17)

var game: Node
## Without this it only shows the ground, for the menu.
var live := true
var _font := Ui.font(true)

func _process(_dt: float) -> void:
	if live and visible:
		queue_redraw()

func _scale() -> float:
	var h: Vector2 = game.world.half
	return minf((size.x - 30) / (h.x * 2), (size.y - 30) / (h.y * 2))

func _spot(at: Vector3) -> Vector2:
	return size * 0.5 + Vector2(at.x, at.z) * _scale()

func _word(at: Vector2, text: String, height: int, color := LINE) -> void:
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	draw_string_outline(_font, at - Vector2(wide / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 5, Color(PAPER, 0.85))
	draw_string(_font, at - Vector2(wide / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)

func _draw() -> void:
	var map: World = game.world
	var k := _scale()
	var h := map.half
	draw_rect(Rect2(size * 0.5 - h * k - Vector2(10, 10), h * k * 2 + Vector2(20, 20)), PAPER)
	draw_rect(Rect2(size * 0.5 - h * k, h * k * 2), LINE, false, 1.5)
	if map.river_wide > 0.0:
		var bank := PackedVector2Array()
		for i in 41:
			var z := lerpf(-h.y, h.y, i / 40.0)
			bank.append(_spot(Vector3(map.river_x(z), 0, z)))
		draw_polyline(bank, Color(0.44, 0.49, 0.48), map.river_wide * k)
	if map.shore < INF:
		var sea := _spot(Vector3(-h.x, 0, map.shore - 1.5))
		draw_rect(Rect2(sea, size * 0.5 + h * k + Vector2(10, 10) - sea), Color(0.44, 0.49, 0.48))
	for track: Array in map.tracks:
		var line := PackedVector2Array()
		for p: Vector2 in track[0]:
			line.append(_spot(Vector3(p.x, 0, p.y)))
		draw_polyline(line, Color(0.52, 0.43, 0.31), maxf(1.5, track[1] * k * 0.8))
	for road: Rect2 in map.roads:
		draw_rect(Rect2(_spot(Vector3(road.position.x, 0, road.position.y)), road.size * k), Color(0.44, 0.42, 0.38))
	for r: Array in map.rails:
		draw_line(_spot(r[0]), _spot(r[1]), Color(0.4, 0.34, 0.28), 1.5)
		draw_dashed_line(_spot(r[0]), _spot(r[1]), Color(0.4, 0.34, 0.28), 5.0, 4.0)
	for r in map.yards:
		draw_rect(Rect2(_spot(Vector3(r.position.x, 0, r.position.y)), r.size * k), Color(0.53, 0.41, 0.3))
	for r in map.roofs:
		draw_rect(Rect2(_spot(Vector3(r.position.x, 0, r.position.y)), r.size * k), Color(0.37, 0.32, 0.26))
	for v in map.vaults:
		draw_rect(Rect2(_spot(v.at) - Vector2(3, 3), Vector2(6, 6)), Color(0.55, 0.42, 0.12))
	var wanted: Dictionary = {} if live and game.raid.scav else game.profile.job_places()
	for p in map.places:
		var at := _spot(p.at - Vector3(0, 0, p.size.y / 2)) + Vector2(0, -4)
		at.y = maxf(at.y, size.y * 0.5 - h.y * k + 18)
		if wanted.has(p.id):
			var box := Rect2(_spot(p.at) - p.size * k / 2, p.size * k)
			draw_rect(box, Color(Ui.JOB, 0.2))
			draw_rect(box, Color(0.75, 0.16, 0.42), false, 2.0)
		_word(at, p.name, 15, Color(0.66, 0.1, 0.35) if wanted.has(p.id) else LINE)
	if not live:
		return
	for e: Dictionary in game.exits:
		var at := _spot(e.at)
		draw_circle(at, 6, Color(0.16, 0.42, 0.14))
		_word(at + Vector2(clampf(size.x / 2 - at.x, -34, 34), 20 if at.y < size.y / 2 else -12), e.name, 14, Color(0.12, 0.34, 0.1))
	var p: Player = game.player
	var me := _spot(p.global_position)
	var ahead := Vector2(-sin(p.yaw), -cos(p.yaw))
	var side := ahead.orthogonal()
	draw_colored_polygon(PackedVector2Array([me + ahead * 11, me - ahead * 6 + side * 6, me - ahead * 6 - side * 6]), Color(0.62, 0.12, 0.08))
