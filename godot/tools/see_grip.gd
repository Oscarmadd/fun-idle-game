extends SceneTree
## Photographs how the hands sit on a gun, right hand above, left hand below: see_grip.gd -- <gun> <out.jpg> [vgrip or agrip]

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	Looks.setup()
	var id := args[0]
	var sheet := Image.create(1800, 900, false, Image.FORMAT_RGB8)
	root.size = Vector2i(600, 450)
	var stage := Node3D.new()
	root.add_child(stage)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.45, 0.47, 0.48)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.6, 0.66, 0.72)
	air.environment.ambient_light_energy = 0.78
	air.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.environment.tonemap_exposure = 1.3
	stage.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.9
	sun.basis = Basis.looking_at(Vector3(0.4, -0.8, -0.5))
	stage.add_child(sun)
	var mods := { grip = args[2] } if args.size() > 2 else {}
	stage.add_child(Guns.build(id, mods))
	stage.add_child(Player.hands_on(id, mods))
	var lamp := DirectionalLight3D.new()
	lamp.light_energy = 1.2
	stage.add_child(lamp)
	var cam := Camera3D.new()
	cam.fov = 30
	stage.add_child(cam)
	cam.make_current()
	var i := 0
	for at: Vector3 in [Vector3(0.01, -0.06, 0.01), Player.rest_on(id, mods)[1].origin + Vector3(0, 0, 0.01)]:
		for way: Vector3 in [Vector3(-1, 0.1, 0.1), Vector3(1, 0.1, 0.1), Vector3(-0.4, 0.8, 1)] if i == 0 else [Vector3(-1, 0.1, 0.1), Vector3(1, 0.1, 0.1), Vector3(-0.3, -1, -0.4)]:
			cam.look_at_from_position(at + way.normalized() * 0.45, at)
			lamp.basis = Basis.looking_at(-way.normalized() + Vector3(0.3, -0.5, 0.1))
			for n in 4:
				await process_frame
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(0, 0, 600, 450), Vector2i(i % 3 * 600, i / 3 * 450))
			i += 1
	sheet.save_jpg(args[1], 0.9)
	quit()
