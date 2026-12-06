extends SceneTree
## Renderiza un rig de brazos FPS en un instante de su animación.
## Uso: godot --path . --script res://tools/ver_rig.gd -- ruta.glb segundos salida.png [x y z]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.58, 0.5)
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	root.add_child(env)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.9, 0.5, 0)
	root.add_child(luz)
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.03
	root.add_child(cam)
	var m: Node3D = load(a[0]).instantiate()
	if a.size() > 5:
		m.position = Vector3(float(a[3]), float(a[4]), float(a[5]))
	if a.size() > 6:
		m.scale = Vector3.ONE * float(a[6])
	cam.add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 16384.0
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	var an := ap.get_animation_list()[0]
	print("duracion ", ap.get_animation(an).length)
	ap.play(an)
	ap.seek(float(a[1]), true)
	ap.pause()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(a[2]))
	quit()
