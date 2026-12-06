extends SceneTree
## Vista en primera persona del brazo con el arma cuerpo a cuerpo (para ajustar la mano).
## Uso: godot --path . --script res://tools/ver_mano.gd -- [armas|machete|bate|hacha|palanca] [salida]

const Mano := preload("res://scripts/mano_cc.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var que: String = args[0] if args.size() > 0 else "machete"
	var salida: String = args[1] if args.size() > 1 else "res://capturas/mano.png"
	root.size = Vector2i(1280, 720)
	var raiz := Node3D.new()
	root.add_child(raiz)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.58, 0.5)
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	raiz.add_child(env)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.9, 0.5, 0)
	raiz.add_child(luz)
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.03
	raiz.add_child(cam)
	cam.make_current()
	var vista := Node3D.new()
	cam.add_child(vista)
	if que == "armas":
		var m: Node3D = load("res://assets/brazos/mac10_fps.glb").instantiate()
		m.position = Vector3(0, -0.19, -0.7)
		vista.add_child(m)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			mi.extra_cull_margin = 16384.0
		var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		ap.play(ap.get_animation_list()[0])
		ap.seek(0.2, true)
		ap.pause()
	else:
		var n: Node3D = Mano.crear(que, "")
		if args.size() > 2:
			n.ready.connect(func(): Mano.aplicar_golpe(n, float(args[2])), CONNECT_DEFERRED)
		vista.add_child(n)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(salida))
	quit()
