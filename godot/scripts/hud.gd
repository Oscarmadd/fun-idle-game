class_name Hud
extends Control
## What you see over the raid: health, rounds, where you were hit from, and the frame counter.

const INK := Color(0.95, 0.94, 0.88)
const DIM := Color(0.95, 0.94, 0.88, 0.7)
const BAD := Color(0.75, 0.24, 0.17)
const GOOD := Color(0.56, 0.68, 0.42)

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

func wound(from: Vector3) -> void:
	_wounds.append({ from = from, left = 1.4 })
	_red = 1.0

func mark(kill: bool, stopped := false) -> void:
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
	if game.menu.visible:
		return
	var area := size
	var mid := area * 0.5
	draw_texture_rect(_vignette, Rect2(Vector2.ZERO, area), false, Color(0, 0, 0, 0.22))
	# Frames
	var m: Meter = game.meter
	var fps := m.now
	var shade := GOOD if fps >= 60.0 else (Color(0.85, 0.7, 0.35) if fps >= 40.0 else BAD)
	if not game.bag_open:
		_text(Vector2(area.x - 24, 36), "%d FPS" % roundi(fps), 24, shade, 2)
		_text(Vector2(area.x - 24, 58), "lowest 1%%: %d" % roundi(m.low), 15, DIM, 2)
	if not game.running:
		return
	var p: Player = game.player
	var hurt := 1.0 - minf(p.health / 100.0, minf(p.body.hp.head / 35.0, p.body.hp.chest / 85.0))
	var red := clampf(_red * 0.5 + maxf(0.0, hurt - 0.5) * 0.9, 0.0, 0.85)
	if red > 0.01:
		draw_texture_rect(_vignette, Rect2(Vector2.ZERO, area), false, Color(0.45, 0.04, 0.02, red))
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
		draw_arc(mid, 120, a - 0.28, a + 0.28, 14, Color(0.8, 0.16, 0.1, minf(1.0, hit.left)), 6.0)
	# Bottom left: you, part by part. The bag pushes it over.
	var aside := 420.0 if game.bag_open else 0.0
	_figure(Vector2(34 + aside, area.y - 176), p.body)
	var low := Vector2(140 + aside, area.y - 40)
	_text(low + Vector2(0, -78), "Health %d" % ceili(p.health), 20, BAD if p.health < 40.0 else INK)
	if p.body.bleeding > 0:
		_text(low + Vector2(120, -78), "Bleeding, press X", 18, Color(BAD.lightened(0.25), 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)))
	_gear(low + Vector2(0, -54), Body.HELMETS, p.body.helmet, p.body.helmet_left)
	_gear(low + Vector2(0, -32), Body.ARMORS, p.body.armor, p.body.armor_left)
	_text(low + Vector2(0, -8), "[X] Bandages %d    [Q] Medkits %d    [G] Grenades %d" % [p.bandages, p.medkits, p.grenades], 16, INK if p.bandages + p.medkits > 0 else DIM)
	_bar(low + Vector2(0, 6), 230, 4, p.stamina / Tune.PLAYER.stamina, Color(0.45, 0.55, 0.42))
	# Bottom right: the gun
	var right := Vector2(area.x - 30, area.y - 30)
	if not p.gun.is_empty() and not game.bag_open:
		_text(right + Vector2(0, -26), "%d / %d" % [p.mag, p.spare], 34, BAD if p.mag <= p.stats.mag * 0.2 else INK, 2)
		_text(right, "%s, %s rounds" % [Data.name_of(p.gun.id), Data.all.ammo[p.gun.loaded.type].name.to_lower()], 16, DIM, 2)
		var other: Variant = p.bag.kit["second" if p.slot == "gun" else "gun"]
		if other != null:
			_text(right + Vector2(0, -66), "[%d] %s" % [2 if p.slot == "gun" else 1, Data.name_of(other.id)], 15, DIM, 2)
	if game.bag_open:
		return
	if p.reloading > 0.0:
		_text(mid + Vector2(0, 90), "Reloading", 17, DIM, 1)
	if p.healing > 0.0:
		_text(mid + Vector2(0, 90), "Using a %s" % p.using, 17, INK, 1)
		_bar(mid + Vector2(-80, 100), 160, 5, 1.0 - p.healing / p.heal_full, GOOD)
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
	var low_line := 74.0
	for e: Dictionary in game.exits:
		var out: Vector3 = e.at - p.global_position
		var way := clampf(wrapf(atan2(out.x, -out.z) + p.yaw, -PI, PI), -1.0, 1.0)
		var ex := mid.x + way * wide / 2
		draw_colored_polygon(PackedVector2Array([Vector2(ex - 6, 48), Vector2(ex + 6, 48), Vector2(ex, 57)]), GOOD)
		_text(Vector2(ex, low_line), "%s %dm" % [e.name, roundi(out.length())], 14, GOOD, 1)
		low_line += 18.0
	_text(Vector2(30, 36), "%d:%02d left" % [int(Data.all.limit - game.clock) / 60, int(Data.all.limit - game.clock) % 60], 17)
	for i in _notes.size():
		_text(Vector2(30, 66 + i * 22), _notes[i].text, 16, Color(INK, minf(1.0, _notes[i].left)))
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

func _gear(at: Vector2, table: Dictionary, id: String, left: float) -> void:
	if id == "":
		return
	var share: float = left / table[id].points
	_text(at, "%s (class %d)" % [table[id].name, table[id].grade], 15, INK if share > 0.0 else DIM)
	_bar(at + Vector2(180, -8), 50, 6, share, Color(0.45, 0.62, 0.78))

func _figure(at: Vector2, body: Body) -> void:
	for piece: Array in [["head", 30, 0, 24, 24], ["chest", 22, 27, 40, 36], ["stomach", 24, 66, 36, 24],
			["arm_l", 6, 28, 13, 58], ["arm_r", 65, 28, 13, 58], ["leg_l", 23, 93, 17, 56], ["leg_r", 44, 93, 17, 56]]:
		var share: float = body.hp[piece[0]] / Body.PARTS[piece[0]].hp
		var c := Color(0.06, 0.05, 0.05, 0.85) if share <= 0.0 else BAD.lerp(Color(0.72, 0.72, 0.64), share)
		var r := Rect2(at + Vector2(piece[1], piece[2]), Vector2(piece[3], piece[4]))
		draw_rect(r.grow(1.5), Color(0, 0, 0, 0.6))
		draw_rect(r, Color(c, 0.85))
		if share <= 0.0:
			draw_line(r.position, r.end, BAD, 2.0)
