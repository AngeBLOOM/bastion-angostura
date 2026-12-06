extends Node
## Prueba de la partida en red (dos copias del juego en la misma PC): imprime lo que ve cada una y saca fotos.

var carpeta := "res://capturas"


func _ready() -> void:
	_correr()


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	var quien := "host" if Red.es_host else "cliente"
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/red_%s_%s.png" % [carpeta, quien, nombre]))


func _correr() -> void:
	Game.invulnerable = true
	print("PRUEBA-RED empieza en '%s'" % Game.missions.titulo_actual())
	if "Hospital" in Game.missions.titulo_actual():
		await _escolta()
		get_tree().quit()
		return
	var quien := "HOST" if Red.es_host else "CLIENTE"
	await get_tree().create_timer(6.0).timeout
	var j := Game.player
	print("%s jugadores=%s avatares=%d mision='%s' obj='%s'" % [quien, Red.jugadores, Red.avatares.size(),
		Game.missions.titulo_actual(), Game.missions.texto_objetivo()])
	var con_id := 0
	for z in Game.world.zombis.get_children():
		if z.has_meta("red_id"):
			con_id += 1
	print("   %s zombis=%d con id de red=%d paquetes=%d" % [quien, Game.world.zombis.get_child_count(), con_id, Red.paquetes_zombis])
	for id in Red.avatares:
		var a = Red.avatares[id]
		print("   %s ve al compañero %s (%s) en %s; yo estoy en %s" % [quien, a.nombre, a.heroe, a.global_position, j.global_position])
	if Red.es_host:
		# Zombis delante de los dos para que el compañero los vea y les dispare.
		for k in 4:
			var z: Node3D = Game.world.crear_zombi(j.global_position - j.global_basis.z * (7.0 + k), "normal", false)
			z.set_physics_process(false)
	else:
		# El compañero camina un poco: el anfitrión debe verlo moverse.
		j.global_position += Vector3(3, 0.3, 0)
	await get_tree().create_timer(3.0).timeout
	if not Red.es_host:
		print("   CLIENTE ve %d zombis títere (paquetes recibidos %d)" % [Red._titeres.size(), Red.paquetes_zombis])
		var vivos := 0
		for z in Red._titeres.values():
			if is_instance_valid(z) and not z.muerto:
				vivos += 1
		# Le dispara a uno: el daño se aplica en el anfitrión y vuelve muerto.
		var blanco: Node3D = null
		for z in Red._titeres.values():
			if is_instance_valid(z) and not z.muerto:
				blanco = z
				break
		if blanco != null:
			Game.arma_golpe = "pistola"
			var id_blanco: int = blanco.get_meta("red_id")
			blanco.recibir_impacto(500.0, false, blanco.global_position + Vector3.UP, Vector3.FORWARD)
			await get_tree().create_timer(1.5).timeout
			var muerto: bool = not is_instance_valid(blanco) or blanco.muerto   # muerto y ya retirado también vale
			print("   CLIENTE le disparó al zombi %d: muerto=%s" % [id_blanco, muerto])
	else:
		await get_tree().create_timer(1.5).timeout
	await _foto("juntos")
	# El anfitrión completa el objetivo actual: el compañero debe pasar al siguiente.
	if Red.es_host:
		Game.missions._completar()
	await get_tree().create_timer(2.5).timeout
	if Game.missions != null:
		print("%s objetivo ahora: '%s'" % [quien, Game.missions.texto_objetivo()])
	await _foto("objetivo")
	# El anfitrión espera más: si se va primero, el compañero pierde la partida a medio probar.
	await get_tree().create_timer(40.0 if Red.es_host else 2.0).timeout
	get_tree().quit()


## Escolta en red: el anfitrión llega a la escolta y camina; en el compañero los escoltados deben seguirlo.
func _escolta() -> void:
	await get_tree().create_timer(5.0).timeout
	var m := Game.missions
	var j := Game.player
	if Red.es_host:
		var vueltas := 0
		while m.obj.get("tipo", "") != "escoltar" and vueltas < 15:
			vueltas += 1
			print("HOST completando '%s' (activa=%s)" % [m.obj.get("texto", ""), m.activa])
			m._completar()
			await get_tree().create_timer(0.4).timeout
		var c0: Node3D = m._escoltados[0]
		j.global_position = c0.global_position + Vector3(3, 0.3, 0)
		await get_tree().create_timer(2.0).timeout
		for k in 10:
			j.global_position += Vector3(-1.5, 0, 0.8)
			await get_tree().create_timer(0.5).timeout
		await get_tree().create_timer(2.0).timeout
		for c in m._escoltados:
			print("HOST escoltado %s en %s" % [c.nombre, c.global_position.snapped(Vector3.ONE * 0.1)])
		await get_tree().create_timer(90.0).timeout   # que el compañero alcance a mirar antes de cerrar
	else:
		await get_tree().create_timer(22.0).timeout
		print("CLIENTE objetivo='%s' oi=%d civiles=%d entidades=%d" % [Game.missions.texto_objetivo(), Game.missions.oi,
			get_tree().get_nodes_in_group("civiles").size(), Red.entidades.size()])
		for c in get_tree().get_nodes_in_group("civiles"):
			if c.modo == "escolta":
				print("CLIENTE escoltado %s en %s (títere=%s)" % [c.nombre, c.global_position.snapped(Vector3.ONE * 0.1), c.titere])
		await _foto("escolta")
