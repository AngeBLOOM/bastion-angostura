extends SceneTree
## Vista cenital de una zona real con cuadrícula cada 50 m (líneas gruesas cada 100 m), para ubicar misiones.
## Uso: godot --path . --resolution 1024x1024 --script res://tools/mapa_real.gd -- zona cx cz radio salida.png

const MundoScript := preload("res://scripts/escenarios/mundo.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var zona := a[0]
	var cx := float(a[1])
	var cz := float(a[2])
	var r := float(a[3])
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.1, 0.1, 0.1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	root.add_child(env)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-1.1, 0.4, 0)
	root.add_child(luz)
	var m: Node3D = MundoScript.new()
	m.densidad_pasto = 0.0
	m.radio_carga = r + 300.0
	root.add_child(m)
	m.cargar_zona(zona)
	if m.has_node("Fondo"):
		m.get_node("Fondo").visible = false
	m.cargar_alrededor(Vector3(cx, 0, cz), r + 260.0)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = r * 2.0
	cam.far = 2000.0
	root.add_child(cam)
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(-PI / 2, 0, 0)), Vector3(cx, 800, cz))
	cam.make_current()
	for k in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	# alturas del suelo en los puntos pedidos (después del argumento 5: "x,z" ...)
	var espacio := m.get_world_3d().direct_space_state
	for p in a.slice(5):
		var v: PackedStringArray = p.split(",")
		var q := PhysicsRayQueryParameters3D.create(Vector3(float(v[0]), 500, float(v[1])), Vector3(float(v[0]), -500, float(v[1])))
		var hit := espacio.intersect_ray(q)
		print("SUELO ", p, " -> ", hit.position.y if hit else "nada", " ", hit.collider.get_parent().name if hit else "")
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var px := w / (r * 2.0)   # píxeles por metro
	var x0 := cx - r
	var z0 := cz - r
	var g := ceilf(x0 / 50.0) * 50.0
	while g < cx + r:
		var col := int((g - x0) * px)
		var grueso := int(g) % 100 == 0
		for y in h:
			img.set_pixel(col, y, Color(1, 1, 0) if grueso else Color(1, 1, 1, 0.5))
		g += 50.0
	g = ceilf(z0 / 50.0) * 50.0
	while g < cz + r:
		var fila := int((g - z0) * px)
		var grueso := int(g) % 100 == 0
		for x in w:
			img.set_pixel(x, fila, Color(1, 1, 0) if grueso else Color(1, 1, 1, 0.5))
		g += 50.0
	img.save_png(a[4])
	print("MAPA ", a[4], " x ", x0, "..", cx + r, " z ", z0, "..", cz + r)
	quit()
