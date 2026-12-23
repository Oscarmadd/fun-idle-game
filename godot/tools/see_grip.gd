extends SceneTree
## Photographs how the hands sit on a gun, from four sides: see_grip.gd -- <gun> <out.jpg>

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	Looks.setup()
	var id := args[0]
	var s := Guns.spec(id)
	var sheet := Image.create(1600, 900, false, Image.FORMAT_RGB8)
	root.size = Vector2i(800, 450)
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
	stage.add_child(Guns.build(id))
	var right := Models.found("hand_r")
	right.position = s.get("fist", Vector3.ZERO)
	stage.add_child(right)
	stage.add_child(Player.left_on(id, {}))
	var cam := Camera3D.new()
	cam.fov = 30
	stage.add_child(cam)
	cam.make_current()
	var middle := Vector3(0, -0.02, s.hold.z * 0.5)
	var far := 0.75 if id in Guns.SMALL else 1.0
	var i := 0
	for way: Vector3 in [Vector3(-1, 0.1, 0.15), Vector3(1, 0.1, 0.15), Vector3(-0.25, 0.7, 1), Vector3(-0.5, -0.8, -0.6)]:
		cam.look_at_from_position(middle + way.normalized() * far, middle)
		for n in 4:
			await process_frame
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, i / 2 * 450))
		i += 1
	sheet.save_jpg(args[1], 0.9)
	quit()
