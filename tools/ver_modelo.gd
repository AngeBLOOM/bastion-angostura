extends SceneTree
## Foto de frente y de lado de un modelo (personajes). Uso: godot --path . --script res://tools/ver_modelo.gd -- ruta salida.png
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(1000, 700)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.55, 0.58)
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	root.add_child(env)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.6, 0.4, 0)
	root.add_child(luz)
	for i in 2:
		var n: Node3D = load(a[0]).instantiate()
		root.add_child(n)
		n.position = Vector3(-0.6 + i * 1.2, 0, 0) * (float(a[2]) if a.size() > 2 else 1.0)
		n.rotation.y = 0.0 if i == 0 else PI / 2
		var alto := 0.0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = mi.global_transform * mi.get_aabb()
			alto = maxf(alto, bb.end.y)
		if alto > 2.5:
			n.scale = Vector3.ONE * (1.8 / alto)
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	var lejos := float(a[2]) if a.size() > 2 else 1.0
	cam.look_at_from_position(Vector3(0, 1.0, 4.2) * lejos, Vector3(0, 0.9, 0) * lejos)
	cam.make_current()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(a[1]))
	quit()
