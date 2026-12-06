extends SceneTree
## Fotos del menú de multijugador y de la sala de espera (como anfitrión, con un amigo de prueba).
func _initialize() -> void:
	var main: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(main)
	for k in 30: await process_frame
	main._multijugador()
	for k in 40: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://capturas/menu_multijugador.png")
	var game = root.get_node("Game")
	var red = root.get_node("Red")
	game.heroe = game.heroe_por_id("aj")
	main._nombre_red = "Ange"
	red.crear("Ange")
	red.jugadores[2] = {"nombre": "Dixon", "heroe": "alex"}
	red.jugadores[3] = {"nombre": "Wilmer", "heroe": "joluin"}
	main._sala()
	for k in 40: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://capturas/menu_sala.png")
	red.salir()
	quit()
