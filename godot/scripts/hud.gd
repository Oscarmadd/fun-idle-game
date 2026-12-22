class_name Hud
extends Control
## What you see over the raid: health, rounds, where you were hit from, and the frame counter.

const INK := Color(0.95, 0.94, 0.88)
const DIM := Color(0.95, 0.94, 0.88, 0.7)
const BAD := Color(0.75, 0.24, 0.17)
const GOOD := Color(0.56, 0.68, 0.42)

var game: Node
var _font := ThemeDB.fallback_font
var _wounds: Array[Dictionary] = []
var _marker := 0.0
var _marker_kill := false
var _notes: Array[Dictionary] = []
var _red := 0.0
var _vignette: GradientTexture2D

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_vignette = GradientTexture2D.new()
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = Vector2(0.5, 0.5)
	_vignette.fill_to = Vector2(1.05, 1.05)
	_vignette.gradient = Gradient.new()
	_vignette.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
	_vignette.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])

func reset() -> void:
	_wounds.clear()
	_notes.clear()
	_red = 0.0
	_marker = 0.0

func wound(from: Vector3) -> void:
	_wounds.append({ from = from, left = 1.4 })
	_red = 1.0

func mark(kill: bool) -> void:
	_marker = 0.35 if kill else 0.16
	_marker_kill = kill

func note(text: String) -> void:
	_notes.append({ text = text, left = 3.5 })
	if _notes.size() > 4:
		_notes.pop_front()

func _process(dt: float) -> void:
	_marker -= dt
	_red = maxf(0.0, _red - dt * 1.3)
	for list: Array in [_wounds, _notes]:
		for i in range(list.size() - 1, -1, -1):
			list[i].left -= dt
			if list[i].left <= 0.0:
				list.remove_at(i)
	queue_redraw()

func _text(at: Vector2, text: String, height := 18, color := INK, align := 0) -> void:
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	var x := at.x - wide * align * 0.5
	draw_string_outline(_font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 5, Color(0, 0, 0, color.a * 0.7))
	draw_string(_font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)

func _bar(at: Vector2, wide: float, tall: float, full: float, color: Color) -> void:
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(wide + 2, tall + 2)), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(at, Vector2(wide * clampf(full, 0.0, 1.0), tall)), color)

func _draw() -> void:
	var area := size
	var mid := area * 0.5
	draw_texture_rect(_vignette, Rect2(Vector2.ZERO, area), false, Color(0, 0, 0, 0.22))
	# Frames
	var m: Meter = game.meter
	var fps := m.now
	var shade := GOOD if fps >= 60.0 else (Color(0.85, 0.7, 0.35) if fps >= 40.0 else BAD)
	_text(Vector2(area.x - 24, 36), "%d FPS" % roundi(fps), 24, shade, 2)
	_text(Vector2(area.x - 24, 58), "lowest 1%%: %d" % roundi(m.low), 15, DIM, 2)
	if not game.running:
		return
	var p: Player = game.player
	var hurt := 1.0 - p.health / Tune.PLAYER.health
	var red := clampf(_red * 0.5 + maxf(0.0, hurt - 0.5) * 0.9, 0.0, 0.85)
	if red > 0.01:
		draw_texture_rect(_vignette, Rect2(Vector2.ZERO, area), false, Color(0.45, 0.04, 0.02, red))
	if game.dying > 0.0:
		draw_rect(Rect2(Vector2.ZERO, area), Color(0, 0, 0, smoothstep(1.2, 0.0, game.dying) * 0.75))
		return
	# Crosshair, which opens up with your real spread
	var open := 1.0 - smoothstep(0.1, 0.6, p.aim)
	if open > 0.0 and not p.running and p.reloading <= 0.0 and p.healing <= 0.0:
		var gap := area.y * tan(deg_to_rad(Tune.GUN.hip_spread + p.velocity.length() * 0.3 + p._bloom)) / (2.0 * tan(deg_to_rad(p.camera.fov * 0.5)))
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(mid + d * gap, mid + d * (gap + 7), Color(INK, 0.6 * open), 2.0)
	if _marker > 0.0:
		var c := BAD if _marker_kill else INK
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(mid + d * 7, mid + d * 14, c, 2.0)
	for hit in _wounds:
		var to: Vector3 = hit.from - p.global_position
		var a := -(atan2(-to.x, -to.z) - p.yaw) - PI / 2
		draw_arc(mid, 120, a - 0.28, a + 0.28, 14, Color(0.8, 0.16, 0.1, minf(1.0, hit.left)), 6.0)
	# Bottom left: you
	var low := Vector2(30, area.y - 40)
	_bar(low, 230, 12, p.health / Tune.PLAYER.health, BAD if p.health < 35 else Color(0.66, 0.63, 0.54))
	_text(low + Vector2(0, -8), "Health %d" % ceili(p.health), 17)
	_bar(low + Vector2(0, 18), 230, 4, p.stamina / Tune.PLAYER.stamina, Color(0.45, 0.55, 0.42))
	_text(low + Vector2(250, 12), "Medkits %d  [Q]" % p.medkits, 17, INK if p.medkits > 0 else DIM)
	# Bottom right: the gun
	var right := Vector2(area.x - 30, area.y - 30)
	_text(right + Vector2(0, -26), "%d / %d" % [p.mag, p.spare], 34, BAD if p.mag <= 6 else INK, 2)
	_text(right, "KR-5 carbine", 16, DIM, 2)
	if p.reloading > 0.0:
		_text(mid + Vector2(0, 90), "Reloading", 17, DIM, 1)
	if p.healing > 0.0:
		_text(mid + Vector2(0, 90), "Using a medkit", 17, INK, 1)
		_bar(mid + Vector2(-80, 100), 160, 5, 1.0 - p.healing / Tune.PLAYER.heal_time, GOOD)
	# Top: compass with the way out
	var wide := 420.0
	draw_rect(Rect2(mid.x - wide / 2, 20, wide, 24), Color(0, 0, 0, 0.35))
	for i in 24:
		var turn := wrapf(deg_to_rad(i * 15.0) + p.yaw, -PI, PI)
		if absf(turn) < 1.0:
			var x := mid.x + turn / 1.0 * wide / 2
			if i % 6 == 0:
				_text(Vector2(x, 38), ["N", "E", "S", "W"][i / 6], 17, INK, 1)
			elif i % 3 == 0:
				_text(Vector2(x, 37), ["NE", "SE", "SW", "NW"][i / 6], 13, DIM, 1)
			else:
				draw_line(Vector2(x, 32), Vector2(x, 40), DIM, 1.0)
	var out := World.EXIT - p.global_position
	var way := clampf(wrapf(atan2(out.x, -out.z) + p.yaw, -PI, PI), -1.0, 1.0)
	var ex := mid.x + way * wide / 2
	draw_colored_polygon(PackedVector2Array([Vector2(ex - 6, 48), Vector2(ex + 6, 48), Vector2(ex, 57)]), GOOD)
	_text(Vector2(ex, 74), "Exit %dm" % roundi(out.length()), 14, GOOD, 1)
	_text(Vector2(30, 36), "Hostiles left: %d" % game.alive(), 17)
	for i in _notes.size():
		_text(Vector2(30, 66 + i * 22), _notes[i].text, 16, Color(INK, minf(1.0, _notes[i].left)))
	if game.leaving > 0.0:
		_text(mid + Vector2(0, 150), "Leaving in %.1f" % maxf(0.0, Tune.EXTRACT_TIME - game.leaving), 24, GOOD, 1)
		_bar(mid + Vector2(-110, 162), 220, 6, game.leaving / Tune.EXTRACT_TIME, GOOD)
	elif game.near_body != null:
		_text(mid + Vector2(0, 150), "Hold E to search", 18, INK, 1)
		if game.near_body.searched > 0.0:
			_bar(mid + Vector2(-80, 162), 160, 5, game.near_body.searched / 1.2, INK)
