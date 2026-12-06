extends SceneTree
## Prueba varias posiciones de cámara FPS sobre un rig de brazos (instante t fijo).
## Uso: godot --path . --resolution 400x300 --script res://tools/ojos.gd -- res://rig.glb t "x,y,z" "x,y,z" ...

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.5, 0.55)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.8
	root.add_child(env)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.8, 0.5, 0)
	root.add_child(luz)
	var n: Node3D = load(args[0]).instantiate()
	root.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 16384.0   # la caja de los brazos animados viene mal y se recortan
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	ap.play(ap.get_animation_list()[0])
	ap.seek(float(args[1]), true)
	ap.pause()
	var cam := Camera3D.new()
	cam.fov = 65
	cam.near = 0.01
	root.add_child(cam)
	cam.make_current()
	var ojos := args.slice(2)
	var hoja := Image.create(400 * ojos.size(), 300, false, Image.FORMAT_RGBA8)
	for i in ojos.size():
		var v: PackedStringArray = ojos[i].split(",")
		cam.global_transform = Transform3D(Basis(), Vector3(float(v[0]), float(v[1]), float(v[2])))
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(400, 300)
		hoja.blit_rect(img, Rect2i(0, 0, 400, 300), Vector2i(i * 400, 0))
	hoja.save_png(ProjectSettings.globalize_path("res://capturas/ojos.png"))
	quit()
