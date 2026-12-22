class_name GunView
extends TextureRect
## A picture of a gun exactly as it is fitted out, taken once from the real model.

const SIZE := Vector2i(1120, 420)

static var _done := {}

func _init(item: Dictionary, size := Vector2(400, 150)) -> void:
	custom_minimum_size = size
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = MOUSE_FILTER_IGNORE
	var key := "%s%s" % [item.id, item.mods]
	if _done.has(key):
		texture = _done[key]
	else:
		ready.connect(_take.bind(item.id, item.mods.duplicate(), key))

func _take(id: String, mods: Dictionary, key: String) -> void:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.near = -5.0
	view.add_child(eye)
	eye.look_at_from_position(Vector3(2, 0.35, 0.25), Vector3.ZERO)
	for pair: Array in [[Vector3(-0.9, -0.8, -0.5), 4.2], [Vector3(-0.5, 0.6, 0.8), 2.2]]:
		var sun := DirectionalLight3D.new()
		sun.light_energy = pair[1]
		view.add_child(sun)
		sun.look_at_from_position(Vector3.ZERO, pair[0])
	var gun := Guns.build(id, mods)
	view.add_child(gun)
	var low := Vector2.INF
	var high := -Vector2.INF
	for part: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false) + ([gun] if gun is MeshInstance3D else []):
		var box := part.get_aabb()
		for k in 8:
			var p := eye.global_transform.affine_inverse() * (part.global_transform * box.get_endpoint(k))
			low = low.min(Vector2(p.x, p.y))
			high = high.max(Vector2(p.x, p.y))
	var wide := (high - low) * 1.06
	eye.size = maxf(wide.y, wide.x * SIZE.y / SIZE.x)
	eye.h_offset = (low.x + high.x) * 0.5
	eye.v_offset = (low.y + high.y) * 0.5
	texture = view.get_texture()
	if DisplayServer.get_name() == "headless":
		return
	for i in 2:
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
	var shot := ImageTexture.create_from_image(view.get_texture().get_image())
	_done[key] = shot
	texture = shot
	view.queue_free()
