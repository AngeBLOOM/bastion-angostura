extends SceneTree
## Renderiza las armas vistas desde arriba (Y) con marcadores: rojo = +X, azul = -Z.
## Uso: godot --path . --script res://tools/ver_armas.gd

const ARMAS := ["service_pistol", "bolt_action_rifle_7_62", "machete", "hatchet", "crowbar_01"]


func _init() -> void:
	var raiz := Node3D.new()
	root.add_child(raiz)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.9
	cam.position = Vector3(0.65, 0.1, 5)
	cam.rotation = Vector3.ZERO
	raiz.add_child(cam)
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-1.0, 0.4, 0)
	raiz.add_child(luz)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.5, 0.5)
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	raiz.add_child(env)
	for i in ARMAS.size():
		var ps: PackedScene = load("res://assets/modelos/%s/%s.gltf" % [ARMAS[i], ARMAS[i]])
		var n: Node3D = ps.instantiate()
		var x := 0.2 + i * 0.35
		n.position = Vector3(x, 0, 0)
		if ARMAS[i] == "bolt_action_rifle_7_62":
			n.position = Vector3(1.6, 0, 1.0)
		raiz.add_child(n)
	for m in [[Vector3(3.0, 0, 0), Color.RED], [Vector3(1.6, 0, -1.4), Color.BLUE]]:
		var c := MeshInstance3D.new()
		c.mesh = BoxMesh.new()
		c.mesh.size = Vector3.ONE * 0.12
		var mat := StandardMaterial3D.new()
		mat.albedo_color = m[1]
		c.material_override = mat
		c.position = m[0]
		raiz.add_child(c)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://capturas/armas_lado.png"))
	quit()
