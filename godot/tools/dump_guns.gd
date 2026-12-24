extends SceneTree
## Writes the shape of every gun, for tools/make_models.py to fit hands to:
## godot --headless --path . --script res://tools/dump_guns.gd -- <folder>

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var to := OS.get_cmdline_user_args()[0]
	Looks.setup()
	DirAccess.make_dir_recursive_absolute(to)
	for id: String in Guns.SPEC:
		var hold: Vector3 = Guns.spec(id).hold
		_write(to, id, Guns.build(id), hold)
	for grip: String in ["vgrip", "agrip"]:
		_write(to, grip, Guns.loose(grip), Vector3.ZERO)
	quit()

func _write(to: String, name: String, shape: Node3D, hold: Vector3) -> void:
	root.add_child(shape)
	var out := []
	var parts := shape.find_children("*", "MeshInstance3D", true, false)
	if shape is MeshInstance3D:
		parts.append(shape)
	for part: MeshInstance3D in parts:
		if part.mesh == null:
			continue
		var at := shape.global_transform.affine_inverse() * part.global_transform
		for p in part.mesh.get_faces():
			var q := at * p
			out.append_array([snappedf(q.x, 0.00001), snappedf(q.y, 0.00001), snappedf(q.z, 0.00001)])
	FileAccess.open(to + "/" + name + ".json", FileAccess.WRITE).store_string(JSON.stringify({ hold = [hold.x, hold.y, hold.z], faces = out }))
	print("DUMPED ", name, " ", out.size() / 9.0)
	shape.queue_free()
