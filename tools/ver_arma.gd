extends SceneTree
## Vista en primera persona de un arma de fuego con los brazos (para ajustar las manos sin abrir el juego).
## Uso: godot --path . --script res://tools/ver_arma.gd -- pistola|rifle|escopeta salida.png
const Mano := preload("res://scripts/mano_cc.gd")
const DEFS := {
	"pistola": ["res://assets/modelos/service_pistol/service_pistol.gltf", 1.0, Vector3(-0.02, 0.03, 0), Vector3(0.15, -0.2, -0.34)],
	"rifle": ["res://assets/armas/rifle_ak47.glb", 0.8, Vector3(0.05, -0.02, 0), Vector3(0.17, -0.2, -0.36)],
	"escopeta": ["res://assets/armas/escopeta_benelli.glb", 0.75, Vector3(0, -0.02, -0.18), Vector3(0.17, -0.21, -0.55)],
}
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var id: String = a[0]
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
	var vista := Node3D.new()
	cam.add_child(vista)
	var d: Array = DEFS[id]
	vista.position = d[3]
	if a.size() > 2 and a[2] == "apuntar":
		vista.position = Vector3(0.0, -0.062 if id == "rifle" else -0.04, -0.3)
	var raiz := Node3D.new()
	var giro := Node3D.new()
	giro.rotation.y = PI if id == "escopeta" else PI / 2
	raiz.add_child(giro)
	var m: Node3D = load(d[0]).instantiate()
	m.scale = Vector3.ONE * d[1]
	m.position = d[2]
	giro.add_child(m)
	Mano.armar(raiz, id)
	vista.add_child(raiz)
	if a.size() > 2 and a[2] in ["lado", "abajo"]:
		var c2 := Camera3D.new()
		c2.fov = 50.0
		c2.near = 0.01
		root.add_child(c2)
		var desde := Vector3(1.2, -0.1, -0.35) if a[2] == "lado" else Vector3(0.2, -1.3, -0.4)
		c2.look_at_from_position(desde, Vector3(0.15, -0.2, -0.35), Vector3.UP if a[2] == "lado" else Vector3.FORWARD)
		c2.make_current()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(a[1]))
	quit()
