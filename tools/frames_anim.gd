extends SceneTree
## Hoja de fotogramas de una animación (para ver qué tramos son reposo, disparo, recarga...).
## Uso: godot --path . --resolution 400x300 --script res://tools/frames_anim.gd -- res://ruta.glb

func _init() -> void:
	var ruta: String = OS.get_cmdline_user_args()[0]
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
	var n: Node3D = load(ruta).instantiate()
	root.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 16384.0
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	var nombre: String = ap.get_animation_list()[0]
	var anim := ap.get_animation(nombre)
	print("Animación '%s' dura %.2f s" % [nombre, anim.length])
	ap.play(nombre)
	ap.pause()
	await process_frame
	var caja := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mi.global_transform * mi.get_aabb()
		caja = a if primero else caja.merge(a)
		primero = false
	print("Caja: ", caja)
	var cams := n.find_children("*", "Camera3D", true, false)
	print("Cámaras en el modelo: ", cams.size())
	var cam: Camera3D
	if not cams.is_empty():
		cam = cams[0]
		print("Cámara del modelo en ", cam.global_position, " fov ", cam.fov)
	else:
		cam = Camera3D.new()
		root.add_child(cam)
		# Encuadre por los huesos (la caja de una malla animada no sirve).
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var mini := Vector3.INF
		var maxi := -Vector3.INF
		for i in sk.get_bone_count():
			var p := sk.global_transform * sk.get_bone_global_pose(i).origin
			mini = mini.min(p)
			maxi = maxi.max(p)
		print("Huesos entre ", mini, " y ", maxi)
		var centro := (mini + maxi) / 2
		var r := (maxi - mini).length()
		cam.look_at_from_position(centro + Vector3(r * 0.8, r * 0.3, r * 0.8), centro)
		if "--origen" in OS.get_cmdline_user_args():
			# Como lo vería un FPS: cámara en el origen del modelo.
			cam.position = Vector3.ZERO
			cam.fov = 60
			cam.near = 0.01
			cam.rotation = Vector3(0, PI if "--mas_z" in OS.get_cmdline_user_args() else 0.0, 0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ojo="):
			# Cámara de FPS del rig: adelante +Z, arriba +X, derecha +Y.
			var v := a.get_slice("=", 1).split(",")
			cam.global_transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(float(v[0]), float(v[1]), float(v[2])))
			cam.fov = 65
			cam.near = 0.01
	cam.make_current()
	var cols := 6
	var filas := 4
	var hoja := Image.create(400 * cols, 300 * filas, false, Image.FORMAT_RGBA8)
	for i in cols * filas:
		var t := anim.length * i / float(cols * filas)
		ap.seek(t, true)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(400, 300)
		hoja.blit_rect(img, Rect2i(0, 0, 400, 300), Vector2i((i % cols) * 400, (i / cols) * 300))
		print("cuadro %d = %.2f s" % [i, t])
	hoja.save_png(ProjectSettings.globalize_path("res://capturas/frames_%s.png" % ruta.get_file().get_basename()))
	quit()
