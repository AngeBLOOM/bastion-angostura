extends SceneTree
## Mide y renderiza modelos .glb desde el frente (+Z), un lado (+X) y arriba.
## Uso: godot --path . --resolution 960x320 --script res://tools/vista.gd -- res://assets/armas/x.glb ...

func _init() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.5, 0.55)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.9, 0.6, 0)
	root.add_child(luz)
	for ruta in OS.get_cmdline_user_args():
		var ps = load(ruta)
		if not ps is PackedScene:
			print("NO CARGA ", ruta)
			continue
		var n: Node3D = ps.instantiate()
		root.add_child(n)
		await process_frame
		var caja := AABB()
		var primero := true
		var tris := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = mi.global_transform * mi.get_aabb()
			caja = a if primero else caja.merge(a)
			primero = false
		var anims := []
		for ap in n.find_children("*", "AnimationPlayer", true, false):
			anims.append_array(ap.get_animation_list())
		print("%s  tam=%s  min=%s  anims=%s" % [ruta.get_file(), caja.size, caja.position, anims])
		var centro := caja.get_center()
		var r := caja.size.length() * 0.75
		var img_total := Image.create(960, 320, false, Image.FORMAT_RGBA8)
		var vistas := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0.001)]
		for i in 3:
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = r * 1.6
			root.add_child(cam)
			cam.look_at_from_position(centro + vistas[i] * r * 3.0, centro, Vector3.UP if i < 2 else Vector3.FORWARD)
			cam.make_current()
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(320, 320)
			img_total.blit_rect(img, Rect2i(0, 0, 320, 320), Vector2i(i * 320, 0))
			cam.queue_free()
		img_total.save_png(ProjectSettings.globalize_path("res://capturas/vista_%s.png" % ruta.get_file().get_basename()))
		n.queue_free()
		await process_frame
	quit()
