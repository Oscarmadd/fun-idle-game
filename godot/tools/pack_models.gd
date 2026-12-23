extends SceneTree
## Packs what tools/make_models.py wrote into meshes with their own simpler versions for far away.
## godot --headless --path . --script res://tools/pack_models.gd -- <folder>

func _init() -> void:
	var from := OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at(from):
		if not file.ends_with(".json"):
			continue
		var made := ImporterMesh.new()
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + "/" + file))
		for s: Dictionary in all.surfaces:
			var t := SurfaceTool.new()
			t.begin(Mesh.PRIMITIVE_TRIANGLES)
			var stuff := Vector2(Looks.CLOTH if s.name == "glove" else Looks.GUNMETAL, 0)
			for i in int(s.pos.size() / 3.0):
				t.set_color(Color(0.33, 0.31, 0.27) if s.name == "glove" else Color.WHITE)
				t.set_normal(Vector3(s.nor[i * 3], s.nor[i * 3 + 1], s.nor[i * 3 + 2]))
				t.set_uv(Vector2(s.uv[i * 2], s.uv[i * 2 + 1]))
				t.set_uv2(stuff)
				t.add_vertex(Vector3(s.pos[i * 3], s.pos[i * 3 + 1], s.pos[i * 3 + 2]))
			for i: float in s.index:
				t.add_index(int(i))
			t.generate_tangents()
			made.add_surface(Mesh.PRIMITIVE_TRIANGLES, t.commit_to_arrays(), [], {}, null, s.name)
		made.generate_lods(60.0, 60.0, [])
		var mesh := made.get_mesh()
		mesh.set_meta("wrist", Vector3(all.wrist[0], all.wrist[1], all.wrist[2]))
		var err := ResourceSaver.save(mesh, "res://models/%s.res" % file.get_basename(), ResourceSaver.FLAG_COMPRESS)
		print(file, " ", error_string(err), " ", mesh.get_aabb())
	quit()
