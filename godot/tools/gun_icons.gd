extends SceneTree
## Photographs every gun for the stash. Run it after changing a gun's shape:
##   godot --path . --script res://tools/gun_icons.gd

func _initialize() -> void:
	Looks.setup()
	await process_frame
	var ids: Array = Data.modelled()
	var sheet := Image.create_empty(640, ids.size() * 256, false, Image.FORMAT_RGBA8)
	var view := SubViewport.new()
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.near = 0.01
	view.add_child(eye)
	eye.look_at_from_position(Vector3(2, 0.35, 0.25), Vector3.ZERO)
	for pair: Array in [[Vector3(-0.9, -0.8, -0.5), 4.2], [Vector3(-0.5, 0.6, 0.8), 2.2]]:
		var sun := DirectionalLight3D.new()
		sun.light_energy = pair[1]
		view.add_child(sun)
		sun.look_at_from_position(Vector3.ZERO, pair[0])
	for i in ids.size():
		var id: String = ids[i]
		var cells: Array = Data.items[id].size
		view.size = Vector2i(cells[0] * 128, cells[1] * 128)
		var gun := Guns.build(id) if Data.all.guns.has(id) else Guns.loose(id)
		view.add_child(gun)
		# Fit it to the squares it takes up.
		eye.near = -5.0
		var low := Vector2.INF
		var high := -Vector2.INF
		for part: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false) + ([gun] if gun is MeshInstance3D else []):
			var box := part.get_aabb()
			for k in 8:
				var p := eye.global_transform.affine_inverse() * (part.global_transform * box.get_endpoint(k))
				low = low.min(Vector2(p.x, p.y))
				high = high.max(Vector2(p.x, p.y))
		var wide := (high - low) * 1.08
		eye.size = maxf(wide.y, wide.x * cells[1] / cells[0])
		var mid := (low + high) * 0.5
		eye.h_offset = mid.x
		eye.v_offset = mid.y
		await process_frame
		await process_frame
		var shot := view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, view.size), Vector2i(0, i * 256))
		gun.free()
	sheet.save_png("res://data/guns.png")
	quit()
