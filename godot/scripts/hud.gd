class_name Hud
extends Control
## What you see over the raid. Most of it stays out of the way until it changes, or until you check yourself over.

const INK := Color(0.84, 0.83, 0.77)
const DIM := Color(0.84, 0.83, 0.77, 0.6)
const BAD := Color(0.72, 0.25, 0.18)
const GOOD := Color(0.68, 0.74, 0.55)
## Seconds that something stays up after it changes.
const LINGER := 4.0

var game: Node
var _font := Ui.font(true)
var _wounds: Array[Dictionary] = []
var _marker := 0.0
var _marker_kill := false
var _marker_stopped := false
var _notes: Array[Dictionary] = []
var _red := 0.0
var _vignette: GradientTexture2D
var _scope: GradientTexture2D
## Night gear in front of your eyes: "", "nvg" or "thermal".
var gear := "":
	set(to):
		gear = to
		_tint.visible = to != ""
		_tint.material.set_shader_parameter("ink", Color(0.45, 1.0, 0.5) if to == "nvg" else Color(0.85, 0.92, 1.0))
var _tint := ColorRect.new()

## Seconds since this raid began, for the opening.
var _open := 99.0
## What the opening says: where, and under what sky.
var opening := ["", ""]

## Seconds left to show each part of the display.
var _up := { body = 0.0, gun = 0.0, way = 0.0 }
var _shown := { body = 0.0, gun = 0.0, way = 0.0 }
var _last := {}
## How faint the part being drawn is.
var _fade := 1.0

## Looks yourself, your gun and your bearings over.
func check() -> void:
	for part: String in _up:
		_up[part] = LINGER

## Notices what changed since the last frame.
func _watch(dt: float) -> void:
	var p: Player = game.player
	var now := {
		body = [ceili(p.health), p.body.armor, p.body.helmet, p.bandages, p.medkits, p.grenades],
		gun = [p.gun.get("id", ""), p.reloading > 0.0, p.gun.loaded.type if not p.gun.is_empty() else ""],
	}
	for part: String in now:
		if _last.get(part) != now[part]:
			_last[part] = now[part]
			_up[part] = LINGER
	var always: bool = game.settings.display == 1
	var hurt := p.body.bleeding > 0 or p.health < 40.0 or p.healing > 0.0
	var low: bool = not p.gun.is_empty() and p.mag <= p.stats.mag * 0.2
	var wanted := { body = hurt or game.bag_open, gun = low, way = game.leaving > 0.0 }
	for part: String in _up:
		_up[part] -= dt
		_shown[part] = move_toward(_shown[part], 1.0 if always or wanted[part] or _up[part] > 0.0 else 0.0, dt * 3.0)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	# One color, like looking down a tube. It sits behind everything written here.
	_tint.set_anchors_preset(PRESET_FULL_RECT)
	_tint.mouse_filter = MOUSE_FILTER_IGNORE
	_tint.show_behind_parent = true
	_tint.visible = false
	_tint.material = Looks.from_code("
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec4 ink : source_color = vec4(0.45, 1.0, 0.5, 1.0);
void fragment() {
	float light = dot(texture(screen, SCREEN_UV).rgb, vec3(0.35, 0.5, 0.15));
	float grain = fract(sin(dot(floor(FRAGCOORD.xy / 2.0) + floor(TIME * 24.0), vec2(12.99, 78.23))) * 43758.5) - 0.5;
	COLOR = vec4(ink.rgb * (pow(light, 0.7) * 1.25 + 0.02 + grain * 0.035), 1.0);
}")
	add_child(_tint)
	_vignette = GradientTexture2D.new()
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = Vector2(0.5, 0.5)
	_vignette.fill_to = Vector2(1.05, 1.05)
	_vignette.gradient = Gradient.new()
	_vignette.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
	_vignette.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])

	_scope = GradientTexture2D.new()
	_scope.width = 512
	_scope.height = 512
	_scope.fill = GradientTexture2D.FILL_RADIAL
	_scope.fill_from = Vector2(0.5, 0.5)
	_scope.fill_to = Vector2(1.0, 0.5)
	_scope.gradient = Gradient.new()
	_scope.gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 1)])
	_scope.gradient.offsets = PackedFloat32Array([0.0, 0.86, 0.97])

func reset() -> void:
	_wounds.clear()
	_notes.clear()
	_red = 0.0
	_marker = 0.0
	_last.clear()
	_open = 0.0
	check()
	_up.way = 12.0

func wound(from: Vector3) -> void:
	_wounds.append({ from = from, left = 1.4 })
	_red = 1.0

## What your round did. Only told if you asked for everything to be shown.
func mark(kill: bool, stopped := false) -> void:
	if game.settings.display == 0:
		return
	_marker_stopped = stopped
	_marker = 0.35 if kill else 0.16
	_marker_kill = kill

func _glass(area: Vector2) -> void:
	var mid := area * 0.5
	var r := area.y * 0.47
	draw_texture_rect(_scope, Rect2(mid - Vector2(r, r), Vector2(r, r) * 2.0), false)
	for side: Rect2 in [Rect2(0, 0, mid.x - r + 1, area.y), Rect2(mid.x + r - 1, 0, area.x, area.y), Rect2(0, 0, area.x, mid.y - r + 1), Rect2(0, mid.y + r - 1, area.x, area.y)]:
		draw_rect(side, Color.BLACK)
	var line := Color(0.02, 0.02, 0.02, 0.9)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN]:
		draw_line(mid + d * r * 0.3, mid + d * r, line, 5.0)
		draw_line(mid + d * 6, mid + d * r * 0.3, line, 1.5)
		for i in 4:
			var at := mid + d * r * (0.06 + i * 0.06)
			var across := Vector2(d.y, d.x) * 5
			draw_line(at - across, at + across, line, 1.5)
	draw_circle(mid, 2.0, Color(0.85, 0.12, 0.08))

func note(text: String) -> void:
	_notes.append({ text = text, left = 3.5 })
	if _notes.size() > 4:
		_notes.pop_front()

func _process(dt: float) -> void:
	_marker -= dt
	_open += minf(dt, 0.05)
	_red = maxf(0.0, _red - dt * 1.3)
	for list: Array in [_wounds, _notes]:
		for i in range(list.size() - 1, -1, -1):
			list[i].left -= dt
			if list[i].left <= 0.0:
				list.remove_at(i)
	if game.running:
		_watch(dt)
	queue_redraw()

func _text(at: Vector2, text: String, height := 18, color := INK, align := 0) -> void:
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	color.a *= _fade
	var x := roundf(at.x - wide * align * 0.5)
	at.y = roundf(at.y)
	draw_string_outline(_font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 4, Color(0, 0, 0, color.a * 0.5))
	draw_string(_font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)

func _bar(at: Vector2, wide: float, tall: float, full: float, color: Color) -> void:
	draw_rect(Rect2(at - Vector2(1, 1), Vector2(wide + 2, tall + 2)), Color(0, 0, 0, 0.55 * _fade))
	draw_rect(Rect2(at, Vector2(wide * clampf(full, 0.0, 1.0), tall)), Color(color, color.a * _fade))

func _draw() -> void:
	if game.menu.visible:
		return
	var area := size
	var mid := area * 0.5
	draw_texture_rect(_vignette, Rect2(Vector2.ZERO, area), false, Color(0, 0, 0, 0.42))
	# Frames
	var m: Meter = game.meter
	var fps := m.now
	_fade = 1.0
	if not game.bag_open and game.settings.frames == 0:
		_text(Vector2(area.x - 20, 26), "%d fps, lowest %d" % [roundi(fps), roundi(m.low)], 13, Color(INK, 0.45), 2)
	if not game.running:
		return
	var p: Player = game.player
	var hurt := 1.0 - minf(p.health / 100.0, minf(p.body.hp.head / 35.0, p.body.hp.chest / 85.0))
	var red := clampf(_red * 0.5 + maxf(0.0, hurt - 0.5) * 0.9, 0.0, 0.85)
	if red > 0.01:
		draw_texture_rect(_vignette, Rect2(Vector2.ZERO, area), false, Color(0.45, 0.04, 0.02, red))
	if _open < 6.0 and game.dying <= 0.0:
		# Your eyes open, and you are told where you are.
		draw_rect(Rect2(Vector2.ZERO, area), Color(0.015, 0.017, 0.015, 1.0 - smoothstep(0.35, 1.7, _open)))
		_fade = smoothstep(0.3, 1.0, _open) * (1.0 - smoothstep(4.4, 5.8, _open))
		var spot := Vector2(72, area.y * 0.62)
		var big := Ui.title_font()
		draw_string_outline(big, spot, opening[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 4, Color(0, 0, 0, 0.45 * _fade))
		draw_string(big, spot, opening[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(INK, _fade))
		_text(spot + Vector2(1, 30), opening[1], 17, Color(INK, 0.8))
		_fade = 1.0
	if game.dying > 0.0:
		draw_rect(Rect2(Vector2.ZERO, area), Color(0, 0, 0, smoothstep(1.2, 0.0, game.dying) * 0.75))
		return
	if p.scoped():
		_glass(area)
	if _marker > 0.0:
		var c := BAD if _marker_kill else (Color(0.45, 0.66, 0.85) if _marker_stopped else INK)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(mid + d * 7, mid + d * 14, c, 2.0)
	if game.fellow != null and not game.bag_open:
		_name_tag(game.fellow, p.camera)
	for hit in _wounds:
		var to: Vector3 = hit.from - p.global_position
		var a := -(atan2(-to.x, -to.z) - p.yaw) - PI / 2
		# A soft smear on the side it came from.
		for i in 6:
			draw_arc(mid, 168 + i * 3, a - 0.3 + i * 0.035, a + 0.3 - i * 0.035, 18, Color(0.62, 0.09, 0.05, 0.2 * minf(1.0, hit.left)), 14.0 - i * 2.0)
	if game.bag_open:
		return
	# Bottom left: you, part by part.
	var low := Vector2(80, area.y - 34)
	_fade = _shown.body
	if _fade > 0.01:
		Outfit.paint(self, Vector2(24, area.y - 134), 0.42, p.body, 0.72 * _fade)
		_text(low + Vector2(0, -36), "%d" % ceili(p.health), 20, BAD if p.health < 40.0 else INK)
		_gear(low + Vector2(0, -18), Body.HELMETS, p.body.helmet, p.body.helmet_left)
		_gear(low, Body.ARMORS, p.body.armor, p.body.armor_left)
		_quick(Vector2(mid.x, area.y - 70), p)
	_fade = 1.0
	if p.body.bleeding > 0:
		_text(low + Vector2(44, -36), "Bleeding  [X]", 16, Color(BAD.lightened(0.25), 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)))
	var breath: float = p.stamina / Tune.PLAYER.stamina
	if breath < 0.98:
		_fade = clampf((0.98 - breath) * 8.0, 0.0, 1.0)
		_bar(Vector2(28, area.y - 18), 150, 2, breath, Color(0.7, 0.7, 0.62))
	# Bottom right: the gun
	var right := Vector2(area.x - 28, area.y - 26)
	_fade = _shown.gun
	if not p.gun.is_empty() and _fade > 0.01:
		_text(right + Vector2(0, -22), "%d / %d" % [p.mag, p.spare], 26, BAD.lightened(0.15) if p.mag <= p.stats.mag * 0.2 else INK, 2)
		_text(right, "%s, %s rounds" % [Data.name_of(p.gun.id), Data.all.ammo[p.gun.loaded.type].name.to_lower()], 14, DIM, 2)
		var other: Variant = p.bag.kit["second" if p.slot == "gun" else "gun"]
		if other != null:
			_text(right + Vector2(0, -54), "[%d] %s" % [2 if p.slot == "gun" else 1, Data.name_of(other.id)], 14, DIM, 2)
	_fade = 1.0
	if p.healing > 0.0:
		_text(mid + Vector2(0, 90), "Using a %s" % p.using, 15, INK, 1)
		_bar(mid + Vector2(-70, 100), 140, 2, 1.0 - p.healing / p.heal_full, INK)
	# Top: compass with the way out
	_fade = _shown.way
	if _fade > 0.01:
		var wide := 420.0
		for i in 24:
			var turn := wrapf(deg_to_rad(i * 15.0) + p.yaw, -PI, PI)
			if absf(turn) < 1.0:
				var x := mid.x + turn / 1.0 * wide / 2
				if i % 6 == 0:
					_text(Vector2(x, 38), ["N", "E", "S", "W"][i / 6], 16, INK, 1)
				elif i % 3 == 0:
					_text(Vector2(x, 37), ["NE", "SE", "SW", "NW"][i / 6], 12, DIM, 1)
				else:
					draw_line(Vector2(x, 30), Vector2(x, 36), Color(DIM, DIM.a * _fade), 1.0)
		var low_line := 70.0
		for e: Dictionary in game.exits:
			var out: Vector3 = e.at - p.global_position
			var way := clampf(wrapf(atan2(out.x, -out.z) + p.yaw, -PI, PI), -1.0, 1.0)
			var ex := mid.x + way * wide / 2
			draw_line(Vector2(ex, 44), Vector2(ex, 54), Color(GOOD, _fade), 2.0)
			_text(Vector2(ex, low_line), "%s %dm" % [e.name, roundi(out.length())], 13, GOOD, 1)
			low_line += 16.0
	var rest := int(Data.all.limit - game.clock)
	_fade = maxf(_shown.way, 1.0 if rest < 300 else 0.0)
	_text(Vector2(28, 34), "%d:%02d left" % [rest / 60, rest % 60], 15, INK if rest >= 300 else BAD.lightened(0.15))
	_fade = 1.0
	for i in _notes.size():
		_text(Vector2(28, 60 + i * 20), _notes[i].text, 14, Color(INK, minf(1.0, _notes[i].left)))
	if game.leaving > 0.0:
		_text(mid + Vector2(0, 150), "Leaving in %.1f" % maxf(0.0, Tune.EXTRACT_TIME - game.leaving), 24, GOOD, 1)
		_bar(mid + Vector2(-110, 162), 220, 6, game.leaving / Tune.EXTRACT_TIME, GOOD)
	elif game.near != null:
		_text(mid + Vector2(0, 150), "[E]  %s" % Bag.title(game.near), 18, INK, 1)
		if game.near is Door:
			_text(mid + Vector2(0, 172), "Locked. Opens with the %s" % Data.name_of(game.near.key()).to_lower(), 14, DIM, 1)

## Says over a scavenger's head whether they still take you for one of their own.
func _name_tag(who: Enemy, eye: Camera3D) -> void:
	var over := who.eyes() + Vector3.UP * 0.42
	if eye.is_position_behind(over):
		return
	var at := eye.unproject_position(over) * size / Vector2(get_viewport().get_visible_rect().size)
	at.y = maxf(at.y, 120.0)
	var c := Color(0.62, 0.9, 0.42) if who.calm else BAD.lightened(0.3)
	var text := "SCAV, FRIENDLY" if who.calm else "SCAV, HOSTILE"
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_rect(Rect2(at + Vector2(-wide / 2 - 9, -31), Vector2(wide + 18, 23)), Color(0.03, 0.035, 0.03, 0.72))
	draw_rect(Rect2(at + Vector2(-wide / 2 - 9, -10), Vector2(wide + 18, 2)), c)
	draw_string(_font, at + Vector2(-wide / 2, -14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -6), at + Vector2(5, -6), at]), c)

## What is one key press away, along the bottom.
func _quick(at: Vector2, p: Player) -> void:
	var row := [["1", p.bag.kit.gun, 1, 104.0], ["2", p.bag.kit.second, 1, 104.0], ["X", "bandage", p.bandages, 48.0], ["Q", "medkit", p.medkits, 48.0], ["G", "grenade", p.grenades, 48.0]]
	var x := at.x - 186.0
	for one: Array in row:
		var r := Rect2(x, at.y, one[3], 48)
		x += one[3] + 5
		var id: String = one[1] if one[1] is String else (one[1].id if one[1] != null else "")
		var have: bool = id != "" and one[2] > 0
		draw_rect(r, Color(0.02, 0.022, 0.02, 0.5 * _fade))
		draw_rect(r, Color(1, 1, 1, (0.4 if one[0] == ("1" if p.slot == "gun" else "2") else 0.12) * _fade), false, 1.0)
		if id != "":
			var icon := Data.icon(id)
			var k := minf((r.size.x - 12) / icon.get_width(), (r.size.y - 18) / icon.get_height())
			draw_texture_rect(icon, Rect2(r.get_center() - icon.get_size() * k / 2, icon.get_size() * k), false, Color(1, 1, 1, (0.9 if have else 0.2) * _fade))
		_text(r.position + Vector2(4, 13), one[0], 11, DIM)
		if one[1] is String:
			_text(Vector2(r.end.x - 4, r.end.y - 5), str(one[2]), 13, INK if have else DIM, 2)

func _gear(at: Vector2, table: Dictionary, id: String, left: float) -> void:
	if id == "":
		return
	var share: float = left / table[id].points
	_text(at, "%s (class %d)" % [table[id].name, table[id].grade], 13, INK if share > 0.0 else DIM)
	_bar(at + Vector2(170, -6), 44, 3, share, Color(0.6, 0.62, 0.6))
