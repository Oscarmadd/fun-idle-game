class_name Outfit
extends Control
## What you wear, laid out around the outline of a body. During a raid the outline also shows how each part of you is doing.

const WIDE := 356.0
## The outline, in a space 100 wide and 250 tall. Corners are rounded off when it is drawn. The right side mirrors the left.
const OUTLINE := {
	leg_l = [30, 112, 50, 119, 49, 150, 47, 172, 46, 200, 44, 226, 46, 237, 35, 239, 34, 226, 31, 200, 29, 174, 27, 144],
	arm_l = [31, 40, 24, 46, 20, 66, 16, 86, 11, 110, 8, 124, 12, 131, 17, 127, 21, 111, 27, 90, 32, 64],
	stomach = [33, 80, 67, 80, 67, 98, 70, 115, 50, 124, 30, 115, 33, 98],
	chest = [44, 33, 56, 33, 65, 38, 73, 45, 71, 62, 67, 85, 33, 85, 29, 62, 27, 45, 35, 38],
	head = [50, 2, 58, 6, 60, 16, 57, 27, 55, 38, 45, 38, 43, 27, 40, 16, 42, 6],
}
const ORDER := ["leg_l", "leg_r", "arm_l", "arm_r", "stomach", "chest", "head"]
const NAMES := { head = "Head", chest = "Chest", stomach = "Stomach", arm_l = "Left arm", arm_r = "Right arm", leg_l = "Left leg", leg_r = "Right leg" }
const TAGS := { head = Vector2(50, 8), chest = Vector2(50, 54), stomach = Vector2(50, 92), arm_l = Vector2(6, 73), arm_r = Vector2(94, 73), leg_l = Vector2(20, 170), leg_r = Vector2(80, 170) }

static var _smooth := {}

var body: Body
var _told := ""

## `of` is the body to report on, or null where nobody is hurt.
func _init(board: Board, tall: float, of: Body = null) -> void:
	body = of
	custom_minimum_size = Vector2(WIDE, tall)
	mouse_filter = MOUSE_FILTER_IGNORE
	for spot: Array in [["helmet", "Helmet", 0, 0], ["armor", "Armor", 0, 1], ["eyes", "Night gear", 1, 0], ["pack", "Backpack", 1, 1]]:
		var v := board.slot_view(self, spot[0], Vector2(88, 88))
		v.caption = spot[1]
		v.position = Vector2(spot[2] * (WIDE - 88), spot[3] * (tall - 88) * (1.0 if of == null else 0.64))
		v.size = Vector2(88, 88)

func _process(_dt: float) -> void:
	if body == null:
		return
	var now := str(body.hp.values().map(func(n: float) -> int: return ceili(n)))
	if now != _told:
		_told = now
		queue_redraw()

func _draw() -> void:
	var k := (size.y - 6) / 242.0
	var at := Vector2(size.x / 2 - 50 * k, 0)
	paint(self, at, k, body, 1.0, Color(0.27, 0.28, 0.255))
	if body == null:
		return
	var font := Ui.font(true)
	for part: String in ORDER:
		var share: float = body.hp[part] / body.full(part)
		var r := Rect2(at + TAGS[part] * k - Vector2(38, 17), Vector2(76, 35))
		draw_rect(r, Color(0.02, 0.022, 0.02, 0.8))
		draw_string(Ui.font(), r.position + Vector2(5, 13), NAMES[part], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Ui.DIM)
		var c := health_ink(share)
		draw_string(font, r.position + Vector2(5, 27), "%d / %d" % [ceili(body.hp[part]), roundi(body.full(part))], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Ui.INK if share > 0.0 else Ui.BAD)
		draw_rect(Rect2(r.position + Vector2(0, 32), Vector2(76, 3)), Color(1, 1, 1, 0.09))
		draw_rect(Rect2(r.position + Vector2(0, 32), Vector2(76 * share, 3)), c)

static func health_ink(share: float) -> Color:
	return Ui.BAD.lerp(Color(0.8, 0.7, 0.4), share * 2.0) if share < 0.5 else Color(0.8, 0.7, 0.4).lerp(Color(0.5, 0.64, 0.4), share * 2.0 - 1.0)

## Draws the outline of a person, each part redder the worse it is. `well` is the color of an unhurt one.
static func paint(on: CanvasItem, at: Vector2, k: float, body: Body, alpha := 1.0, well := Color(0.62, 0.62, 0.56)) -> void:
	for part: String in ORDER:
		var share: float = body.hp[part] / body.full(part) if body != null else 1.0
		var c := Color(0.09, 0.05, 0.045) if share <= 0.0 else Color(0.5, 0.13, 0.09).lerp(well, share)
		on.draw_set_transform(at, 0.0, Vector2.ONE * k)
		on.draw_colored_polygon(_shape(part), Color(c, alpha))
		if share <= 0.0:
			on.draw_polyline(_shape(part), Color(Ui.BAD, alpha), 1.5 / k)
	on.draw_set_transform(Vector2.ZERO)

## The corners joined by curves.
static func _shape(part: String) -> PackedVector2Array:
	if _smooth.has(part):
		return _smooth[part]
	var from: Array = OUTLINE[part.replace("_r", "_l")]
	var flip := part.ends_with("_r")
	var corners: Array[Vector2] = []
	for i in range(0, from.size(), 2):
		corners.append(Vector2(100.0 - from[i] if flip else float(from[i]), from[i + 1]))
	var line := PackedVector2Array()
	var n := corners.size()
	for i in n:
		for step in 5:
			line.append(corners[i].cubic_interpolate(corners[(i + 1) % n], corners[(i - 1 + n) % n], corners[(i + 2) % n], step / 5.0))
	_smooth[part] = line
	return line
