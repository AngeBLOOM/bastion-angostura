extends SceneTree
## Captura la pantalla de elegir héroe (para revisar la vista 3D de cada uno).
var n := 0
func _initialize() -> void:
	var main: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(main)
	for i in 2:
		for k in 30: await process_frame
		if i == 0: main._elegir_heroe(2)
		else: main._elegir_heroe(0)
		for k in 90: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("res://capturas/menu_heroe_%d.png" % i)
	quit()
