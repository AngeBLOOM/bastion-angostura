extends Node
## Prueba automática: recorre todas las misiones teletransportando al jugador y guarda capturas.
## Uso: godot --path . -- --jugar --prueba

var carpeta := ""
var n := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.invulnerable = true
	carpeta = ProjectSettings.globalize_path("res://").path_join("capturas")
	DirAccess.make_dir_recursive_absolute(carpeta)
	_vigia()
	_correr()


## Cada minuto dice en qué está el juego (para ver dónde se queda trancada una prueba).
func _vigia() -> void:
	while true:
		await get_tree().create_timer(60.0).timeout
		var m = Game.missions
		print("VIGIA estado=%s pausa=%s mision=%s activa=%s obj='%s' jugador=%s bloqueado=%s" % [get_parent().estado, get_tree().paused,
			m.titulo_actual() if m else "-", m.activa if m else "-", m.texto_objetivo() if m else "-",
			Game.player.global_position.snapped(Vector3.ONE * 0.1) if Game.player else "-", Game.player.bloqueado if Game.player else "-"])


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _captura(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	n += 1
	var img := get_viewport().get_texture().get_image()
	img.save_png(carpeta.path_join("%02d_%s.png" % [n, nombre]))
	print("captura: %s  (%d fps, %d zombis)" % [nombre, Engine.get_frames_per_second(), Game.world.numero_zombis() if Game.world else 0])


func _ir(pos: Vector3, mirar = null) -> void:
	var j := Game.player
	j.global_position = Vector3(pos.x, maxf(pos.y, 0.0) + 0.2, pos.z)
	j.velocity = Vector3.ZERO
	if mirar != null:
		j.look_at(Vector3(mirar.x, j.global_position.y, mirar.z), Vector3.UP)
	j.vida = 100.0


func _zombi_de_cerca() -> void:
	var j := Game.player
	var cuenta := {}
	for k in 300:
		var zz: Node3D = Game.world.crear_zombi(j.global_position + Vector3(0, 0, 40), "normal")
		var clave := "%s (vida %d)" % [zz.modelo_nombre, zz.vida]
		cuenta[clave] = cuenta.get(clave, 0) + 1
		zz.free()
	print("Reparto de 300 zombis normales: ", cuenta)
	var frente := -j.global_basis.z
	for tipo in ["normal", "corredor", "bruto"]:
		var z: Node3D = Game.world.crear_zombi(j.global_position + frente * 2.8, tipo)
		z.set_physics_process(false)
		z.look_at(j.global_position, Vector3.UP)
		await _esperar(0.6)
		await _captura("zombi_" + tipo)
		z.queue_free()


func _armas_en_mano() -> void:
	var j := Game.player
	var antes: Array = j.armas.duplicate()
	for id in ["pistola", "escopeta", "rifle", "mac10"]:
		if not id in j.armas:
			j.armas.append(id)
			j.cargador[id] = 5
			j.reserva[id] = 5
		j.equipar(id)
		await _esperar(0.6)
		var brazo: Node3D = j.modelos[id].get_node_or_null("Brazo")
		if brazo != null:
			print("brazo de ", id, " en ", j.camara.global_transform.affine_inverse() * brazo.global_position)
		await _captura("arma_" + id)
		j._cd = 0.0
		j._disparar(j.ARMAS[id])
		j._t_fogonazo = 0.4
		await _captura("disparo_" + id)
		await _esperar(0.5)
	j.cuchillada()
	await _esperar(0.12)
	await _captura("arma_machete_golpe1")
	await _esperar(0.12)
	await _captura("arma_machete_golpe2")
	await _esperar(0.6)
	var arma_antes: String = j.actual
	j.actual = ""
	await _esperar(0.5)
	await _captura("arma_machete")
	j.actual = arma_antes
	j.armas = antes
	j.equipar("pistola")


## Vistas de los edificios importados.
## El bot camina (de verdad, con física) por la ruta del GPS hasta el objetivo. Si no avanza en 3 s,
## anota dónde y contra qué choca (ATASCO) y lo salta al siguiente punto de la ruta.
func _caminar_objetivo(m: Node, o: Dictionary) -> void:
	var j := Game.player
	var mapa := j.get_world_3d().navigation_map
	var t := 0.0
	var ruta := PackedVector3Array()
	var k := 0
	var t_ruta := 0.0
	var ultimo := j.global_position
	var t_prog := 0.0
	var atascos := 0
	while t < 120.0 and is_instance_valid(m) and m.obj == o and m.activa:
		if j.bloqueado or get_tree().paused:
			Input.action_release("adelante")
			if get_tree().paused and get_parent().estado == "pausa":
				get_parent()._reanudar()
			await _esperar(0.5)
			t += 0.5   # que cuente también (si no, una pausa lo deja aquí para siempre)
			continue
		var destino = m.punto_ruta()
		if destino == null:
			break
		var d_fin := Vector2(destino.x - j.global_position.x, destino.z - j.global_position.z).length()
		if d_fin < 1.6 and destino == o.get("pos", null):
			break
		if t_ruta <= 0.0:
			ruta = NavigationServer3D.map_get_path(mapa, j.global_position, destino, true)
			k = 1
			t_ruta = 3.0
		while k < ruta.size() and Vector2(ruta[k].x - j.global_position.x, ruta[k].z - j.global_position.z).length() < 1.0:
			k += 1
		var meta: Vector3 = ruta[k] if k < ruta.size() else destino
		var dir := meta - j.global_position
		j.rotation.y = atan2(-dir.x, -dir.z)
		j.resistencia = 100.0
		Input.action_press("adelante")
		Input.action_press("correr")
		await _esperar(0.1)
		t += 0.1
		t_ruta -= 0.1
		t_prog += 0.1
		if t_prog >= 3.0:
			if j.global_position.distance_to(ultimo) < 0.8:
				atascos += 1
				var choque: String = j._choques_recientes[0] if not j._choques_recientes.is_empty() else "(nada)"
				print("   ATASCO en %s yendo a %s: %s" % [j.global_position.snapped(Vector3.ONE * 0.1), meta.snapped(Vector3.ONE * 0.1), choque])
				j.global_position = meta + Vector3(0, 0.4, 0)
				t_ruta = 0.0
			ultimo = j.global_position
			t_prog = 0.0
	Input.action_release("adelante")
	Input.action_release("correr")
	if t >= 120.0:
		print("   NO LLEGÓ caminando en 2 minutos (queda en %s)" % j.global_position.snapped(Vector3.ONE * 0.1))
	elif atascos == 0:
		print("   llegó caminando en %.0f s" % t)


func _tour() -> void:
	var w := Game.world
	var pruebas := [
		["base", func(): pass],
		["sin world._process", func(): w.set_process(false)],
		["sin pickups", func():
			for o in w.objetos.get_children(): o.set_process(false)],
		["sin hud", func(): Game.hud.set_process(false)],
		["sin misiones", func(): Game.missions.set_process(false)],
		["sin jugador", func(): Game.player.set_process(false)],
		["sin particulas", func():
			for p in w.find_children("*", "CPUParticles3D", true, false): p.queue_free()],
		["sin colision lluvia", func():
			for p in w.find_children("*", "GPUParticlesCollisionHeightField3D", true, false): p.queue_free()],
		["sin lluvia", func():
			for p in w.find_children("*", "GPUParticles3D", true, false): p.queue_free()],
		["sin sombra luna", func(): w._luna.shadow_enabled = false],
		["escala 3D 0.5", func(): get_viewport().scaling_3d_scale = 0.5],
		["sin coches", func():
			for c in w.nav.get_children():
				if c.get_child_count() > 0 and c.find_children("*", "MeshInstance3D", true, false).size() > 3: c.visible = false],
	]
	if not "--perfil" in OS.get_cmdline_user_args():
		pruebas.clear()
	for pr in pruebas:
		pr[1].call()
		await _esperar(2.0)
		print("PERFIL %-20s ms proceso: %.1f  fps: %d" % [pr[0], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Engine.get_frames_per_second()])
	if not pruebas.is_empty():
		return
	var puntos := [
		[Vector3(-56, 0, -27.5), Vector3(-80, 5, -27.5), "poliedro", 0.15],
		[Vector3(27.5, 0, -57), Vector3(12.5, 1, -77), "bmp3m", -0.1],
		[Vector3(14, 0, -33), Vector3(14, 2.5, -40), "miranda", 0.1],
		[Vector3(-4, 0, 34), Vector3(15.5, 2.4, 40.5), "cotorra", 0.05],
	]
	for p in puntos:
		_ir(p[0], p[1])
		Game.player.cabeza.rotation.x = p[3] if p.size() > 3 else 0.18
		await _esperar(4.0)
		await _captura("tour_" + p[2])
		print("   llamadas de dibujo: %d  triángulos: %d  fps estable: %d" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			Engine.get_frames_per_second()])
		print("   ms proceso: %.1f  ms física: %.1f  ms navegación: %.1f  nodos: %d" % [
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])


func _vistas_angostura() -> void:
	var L: Dictionary = Game.world.locs
	for p in [[L.llegada, L.puente, "ang_llegada"], [Vector3(30, 0, 62), Vector3(0, 16, 0), "ang_paseo"],
			[Vector3(0, 16.2, 50), Vector3(0, 16, -40), "ang_puente"], [Vector3(-40, 0, 64), Vector3(0, 30, -10), "ang_torres"]]:
		_ir(p[0], p[1])
		Game.player.global_position.y = p[0].y + 0.2
		Game.player.cabeza.rotation.x = 0.12
		await _esperar(2.0)
		await _captura(p[2])


func _correr() -> void:
	while Game.missions == null or Game.player == null:
		await _esperar(0.5)
	await _esperar(2.0)
	await _captura("inicio")
	var mallas := Game.world.find_children("*", "MeshInstance3D", true, false)
	var luces := Game.world.find_children("*", "Light3D", true, false)
	print("Mallas en el mundo: %d  luces: %d" % [mallas.size(), luces.size()])
	if "--armas" in OS.get_cmdline_user_args():
		_ir(Game.world.locs.calle, Game.world.locs.get("plaza", Vector3(30, 0, 30)))
		await _esperar(1.0)
		await _armas_en_mano()
		get_tree().quit()
		return
	if "--vistas" in OS.get_cmdline_user_args():
		var L: Dictionary = Game.world.locs
		_ir(L.get("calle", Vector3.ZERO) + Vector3(0, 0, -3), L.get("plaza", Vector3(30, 0, 30)))
		await _esperar(1.0)
		for nombre in ["tercera", "dron"]:
			Game.player.cambiar_vista()
			Game.player.velocity = -Game.player.global_basis.z * 3.0
			await _esperar(1.5)
			await _captura("vista_" + nombre)
		Game.player.cambiar_vista()
		get_tree().quit()
		return
	if "--sangre" in OS.get_cmdline_user_args():
		Game.invulnerable = false
		var j := Game.player
		_ir(Game.world.locs.calle + Vector3(0, 0, -2), Game.world.locs.calle + Vector3(-10, 0, -2))
		j.armas = ["escopeta"]
		j.cargador = {"escopeta": 6}
		j.reserva = {"escopeta": 20}
		j.equipar("escopeta")
		await _esperar(1.0)
		var frente := -j.global_basis.z
		var tipos := ["normal", "normal", "bruto"]
		var zs: Array = []
		for k in 3:
			var z: Node3D = Game.world.crear_zombi(j.global_position + frente * (4.0 + k * 1.2) + j.global_basis.x * (k - 1) * 1.4, tipos[k])
			z.set_physics_process(false)
			z.look_at(j.global_position, Vector3.UP)
			zs.append(z)
		await _esperar(1.0)
		await _captura("estaturas")
		j.cabeza.rotation.x = 0.12
		j._cd = 0.0
		j._disparar(j.ARMAS["escopeta"])
		await _esperar(0.08)
		await _captura("sangre_impacto")
		for z in zs:
			if is_instance_valid(z) and not z.muerto:
				z.recibir_impacto(9999.0, true, z.global_position + Vector3.UP * 1.5, frente)
		await _esperar(3.5)
		j.cabeza.rotation.x = -0.5
		await _esperar(0.3)
		await _captura("charcos")
		j.cabeza.rotation.x = 0.0
		j.recibir_dano(35.0, j.global_position + frente)
		await _esperar(0.2)
		await _captura("sangre_pantalla")
		get_tree().quit()
		return
	if "--disparos" in OS.get_cmdline_user_args():
		_ir(Game.world.locs.calle, Game.world.locs.get("plaza", Vector3(30, 0, 30)))
		var j := Game.player
		j.armas = ["pistola", "escopeta"]
		j.cargador = {"pistola": 12, "escopeta": 6}
		j.reserva = {"pistola": 50, "escopeta": 20}
		j.equipar("pistola")
		await _esperar(1.5)
		for arma in ["pistola", "escopeta"]:
			j.equipar(arma)
			await _esperar(1.0)
			for k in 4:
				var t0 := Time.get_ticks_usec()
				j._cd = 0.0
				j._disparar(j.ARMAS[arma])
				var t1 := Time.get_ticks_usec()
				await get_tree().process_frame
				var t2 := Time.get_ticks_usec()
				await get_tree().process_frame
				var t3 := Time.get_ticks_usec()
				print("DISPARO %s #%d: código %.1f ms, fotograma 1: %.1f ms, fotograma 2: %.1f ms" % [arma, k, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0])
				await _esperar(0.6)
		get_tree().quit()
		return
	if "--sondeo" in OS.get_cmdline_user_args():
		_ir(Vector3(18, 0, 12), Vector3(27.5, 2, 27.5))
		var w := Game.world
		var grupos := [
			["base", func(): pass],
			["sin multimesh", func():
				for n in w.find_children("*", "MultiMeshInstance3D", true, false): n.visible = false],
			["sin particulas", func():
				for n in w.find_children("*", "CPUParticles3D", true, false): n.visible = false],
			["sin letreros", func():
				for n in w.find_children("*", "Label3D", true, false): n.visible = false],
			["sin omni", func():
				for n in w.find_children("*", "OmniLight3D", true, false): n.visible = false],
			["sin spot", func():
				for n in w.find_children("*", "SpotLight3D", true, false): n.visible = false],
			["sin sombras", func(): w._luna.shadow_enabled = false],
		]
		var t0 := Time.get_ticks_msec()
		var ultimo := t0
		var zombis_antes: int = w.numero_zombis()
		while Time.get_ticks_msec() - t0 < 15000:
			await get_tree().process_frame
			var ahora := Time.get_ticks_msec()
			if ahora - ultimo > 120:
				print("TIRÓN %d ms en t=%.1f s  zombis %d->%d" % [ahora - ultimo, (ahora - t0) / 1000.0, zombis_antes, w.numero_zombis()])
			zombis_antes = w.numero_zombis()
			ultimo = ahora
		grupos.clear()
		for g in grupos:
			g[1].call()
			await _esperar(3.0)
			print("SONDEO %-16s fps %d  dibujos %d" % [g[0], Engine.get_frames_per_second(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		print("Labels3D: ", w.find_children("*", "Label3D", true, false).size(), "  omni: ", w.find_children("*", "OmniLight3D", true, false).size())
		get_tree().quit()
		return
	if "--pies" in OS.get_cmdline_user_args():
		# Mide si los pies patinan: con el pie apoyado, su velocidad en el mundo debería ser casi 0.
		# También mide cuánto se separa la cadera visible del centro de la cápsula (donde pegan las balas).
		Game.invulnerable = true
		Game.missions.set_process(false)
		var j := Game.player
		for nombre in Game.zombi_nombres:
			for tipo in ["normal", "corredor"]:
				for z0 in Game.world.zombis.get_children():
					z0.queue_free()
				await _esperar(0.3)
				var clave: String = nombre.trim_prefix("zombie_").trim_prefix("zz_")
				var t: String = "bruto" if nombre.begins_with("zz_") else String(tipo)
				if nombre.begins_with("zz_") and tipo == "corredor":
					continue
				var z: Node3D = Game.world.crear_zombi(j.global_position - j.global_basis.z * 22.0, t, true, clave)
				await _esperar(0.6)
				var sk: Skeleton3D = z._esq
				if sk == null:
					continue
				var pies: Array = []
				var cadera := -1
				for i in sk.get_bone_count():
					var b := sk.get_bone_name(i).to_lower()
					if ("foot" in b or "ankle" in b) and not "toe" in b and not "end" in b and pies.size() < 2 and not "scalecomp" in b:
						pies.append(i)
					if cadera < 0 and ("hips" in b or "pelvis" in b or b.begins_with("hip")):
						cadera = i
				var prev: Array = []
				var vel_pies: Array = []
				var vel_cuerpo: Array = []
				var desvio := 0.0
				var n := 0
				var pos_prev: Vector3 = z.global_position
				var t_prev := Time.get_ticks_usec()
				for k in 70:
					await get_tree().process_frame
					if z.muerto or not is_instance_valid(z):
						break
					var ahora := Time.get_ticks_usec()
					var dt := maxf((ahora - t_prev) / 1000000.0, 0.001)
					t_prev = ahora
					var actual: Array = []
					for p in pies:
						actual.append(sk.global_transform * sk.get_bone_global_pose(p).origin)
					if prev.size() == actual.size() and k > 10:
						var m := INF
						for i in actual.size():
							m = minf(m, Vector2(actual[i].x - prev[i].x, actual[i].z - prev[i].z).length() / dt)
						vel_pies.append(m)
						vel_cuerpo.append(Vector2(z.global_position.x - pos_prev.x, z.global_position.z - pos_prev.z).length() / dt)
					if cadera >= 0:
						var hc: Vector3 = z.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(cadera).origin)
						desvio += Vector2(hc.x, hc.z).length()
						n += 1
					prev = actual
					pos_prev = z.global_position
				vel_pies.sort()
				vel_cuerpo.sort()
				var pie_apoyado: float = vel_pies[int(vel_pies.size() * 0.15)] if vel_pies.size() > 5 else -1.0
				var cuerpo_v: float = vel_cuerpo[vel_cuerpo.size() / 2] if vel_cuerpo.size() > 5 else -1.0
				print("PIES %-12s %-9s cuerpo %.2f m/s  pie apoyado %.2f m/s  (patina %d %%)  anim %s x%.2f  cadera corrida %.2f m" % [
					clave, t, cuerpo_v, pie_apoyado, int(100.0 * pie_apoyado / maxf(cuerpo_v, 0.01)),
					z._ap.current_animation if z._ap else "-", z._ap.speed_scale if z._ap else 0.0, desvio / maxf(n, 1)])
		get_tree().quit()
		return
	if "--mac" in OS.get_cmdline_user_args():
		var j := Game.player
		Game.missions.set_process(false)
		if not "mac10" in j.armas:
			j.armas.append("mac10")
			j.cargador["mac10"] = 64
			j.reserva["mac10"] = 64
		j.equipar("mac10")
		j.cabeza.rotation.x = 0.0
		await _esperar(1.0)
		await _captura("mac_reposo")
		get_tree().quit()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rutas="):
			# Ruta de navegación entre pares de puntos: --rutas=x,z,x2,z2;...
			await _esperar(2.0)
			var mapa := Game.player.get_world_3d().navigation_map
			for par in arg.get_slice("=", 1).split(";"):
				var c := par.split(",")
				var r := NavigationServer3D.map_get_path(mapa, Vector3(float(c[0]), 0, float(c[1])), Vector3(float(c[2]), 0, float(c[3])), true)
				var largo := 0.0
				for i in r.size() - 1:
					largo += r[i].distance_to(r[i + 1])
				print("RUTA %s: %d puntos, %.1f m: %s" % [par, r.size(), largo, Array(r).map(func(v): return Vector2(v.x, v.z).snapped(Vector2.ONE * 0.1))])
			get_tree().quit()
			return
		if arg.begins_with("--alturas="):
			# Altura del suelo (rayo hacia abajo) en cada punto: --alturas=x,z;x,z
			await _esperar(2.0)
			for punto in arg.get_slice("=", 1).split(";"):
				var c := punto.split(",")
				var q := PhysicsRayQueryParameters3D.create(Vector3(float(c[0]), 40, float(c[1])), Vector3(float(c[0]), -40, float(c[1])), 1)
				var r: Dictionary = Game.player.get_world_3d().direct_space_state.intersect_ray(q)
				print("ALTURA en (%s, %s): %s  %s" % [c[0], c[1], r.get("position", Vector3.ZERO).y, String(r.collider.get_parent().name) if r.has("collider") else ""])
			get_tree().quit()
			return
		if arg.begins_with("--que-hay="):
			# Qué cuerpos hay en esos puntos: --que-hay=x,y,z;x,y,z
			await _esperar(2.0)
			for punto in arg.get_slice("=", 1).split(";"):
				var c := punto.split(",")
				var p := Vector3(float(c[0]), float(c[1]), float(c[2]))
				var q := PhysicsShapeQueryParameters3D.new()
				var esfera := SphereShape3D.new()
				esfera.radius = 0.6
				q.shape = esfera
				q.transform = Transform3D(Basis(), p)
				for r in Game.player.get_world_3d().direct_space_state.intersect_shape(q, 8):
					var o: Node = r.collider
					var cadena := []
					var x: Node = o
					for k in 5:
						if x == null:
							break
						cadena.append(String(x.name))
						x = x.get_parent()
					var cs = o.shape_owner_get_owner(o.shape_find_owner(r.shape)) if o is CollisionObject3D else null
					var forma = cs.shape if cs is CollisionShape3D else null
					var tam := ""
					if forma is BoxShape3D:
						tam = str(forma.size)
					print("QUE-HAY %s: %s  forma=%s %s  escena=%s" % [p, " < ".join(cadena), forma.get_class() if forma else "?", tam, o.scene_file_path])
			get_tree().quit()
			return
	if "--tutorial" in OS.get_cmdline_user_args():
		# El cartel del tutorial junto con un aviso y un diálogo: no deben quedar encimados.
		await _esperar(3.0)
		Game.world.add_child(load("res://scripts/tutorial.gd").new())
		Game.hud.aviso("Recogiste: Pistola   (1 / rueda del mouse para cambiar de arma)")
		await _esperar(1.0)
		await _captura("tutorial")
		get_tree().quit()
		return
	if "--escalera" in OS.get_cmdline_user_args():
		# Subir la escalera de las oficinas del Hangar 2 hasta el escondite del segundo piso.
		var j := Game.player
		Game.invulnerable = true
		await _esperar(4.0)
		var bot_antes: int = j.botiquines
		j.global_position = Vector3(-58.3, 0.3, 54.0)
		for meta in [Vector3(-58.3, 0, 53.0), Vector3(-58.3, 0, 48.6), Vector3(-60.1, 0, 47.3), Vector3(-60.1, 0, 49.6), Vector3(-61.2, 0, 51.8), Vector3(-59.9, 0, 53.8)]:
			for paso in 16:
				var d: Vector3 = meta - j.global_position
				if Vector2(d.x, d.z).length() < 0.45:
					break
				j.rotation.y = atan2(-d.x, -d.z)
				Input.action_press("adelante")
				await _esperar(0.2)
			Input.action_release("adelante")
			print("ESCALERA meta %s: está en %s" % [Vector2(meta.x, meta.z), j.global_position.snapped(Vector3.ONE * 0.1)])
		print("ESCALERA botiquines %d -> %d" % [bot_antes, j.botiquines])
		print("ESCALERA estado bloqueado=%s muerto=%s vehiculo=%s fisica=%s pausa=%s estado=%s piso=%s" % [j.bloqueado, j.muerto, j.vehiculo, j.is_physics_processing(), get_tree().paused, get_parent().estado, j.is_on_floor()])
		_ir(Vector3(-56.0, 0, 44.0), Vector3(-58.5, 2.0, 50.0))
		await _esperar(1.0)
		await _captura("escalera")
		get_tree().quit()
		return
	if "--puerta-torre" in OS.get_cmdline_user_args():
		# Caminar desde afuera de la sala de operaciones hasta la radio, anotando los choques.
		var j := Game.player
		await _esperar(3.0)
		var r: Vector3 = Game.world.locs.registro
		var p := r - Vector3(7.2, 1.0, -2.6)
		j.global_position = p + Vector3(5.0, 0.2, -6.5)
		var metas := [p + Vector3(5.0, 0, -3.0), p + Vector3(5.5, 0, -1.2), r - Vector3(0, 1.0, -1.0)]
		for meta in metas:
			for paso in 12:
				var d: Vector3 = meta - j.global_position
				if Vector2(d.x, d.z).length() < 0.5:
					break
				j.rotation.y = atan2(-d.x, -d.z)
				Input.action_press("adelante")
				await _esperar(0.25)
			Input.action_release("adelante")
			var ch: String = j._choques_recientes[0] if not j._choques_recientes.is_empty() else "(nada)"
			print("TORRE meta %s: llegó a %s  choque: %s" % [meta.snapped(Vector3.ONE * 0.1), j.global_position.snapped(Vector3.ONE * 0.1), ch])
		await _captura("puerta_torre")
		get_tree().quit()
		return
	if "--zona-torre" in OS.get_cmdline_user_args():
		# La sala de operaciones amueblada y la marca de "Párate aquí" frente a la radio.
		Game.missions.set_process(false)
		await _esperar(3.0)
		var r: Vector3 = Game.world.locs.registro
		Game.missions._marca_zona(r)
		var p := r - Vector3(7.2, 1.0, -2.6)
		_ir(p + Vector3(5.0, 0, -2.8), p + Vector3(3.0, 1.0, 3.0))
		await _esperar(1.5)
		await _captura("torre_adentro")
		_ir(p + Vector3(3.2, 0, 1.0), r)
		await _esperar(1.0)
		await _captura("torre_radio")
		get_tree().quit()
		return
	if "--colgado" in OS.get_cmdline_user_args():
		# El caso de Ange (Hangar 2): caminar contra la base de la pared del fondo. No debe quedar colgado.
		var j := Game.player
		await _esperar(3.0)
		for intento in [Vector3(-59.9, 0.3, 45.8), Vector3(-50.0, 0.3, 45.8), Vector3(-66.0, 0.3, 45.8)]:
			j.global_position = intento
			j.rotation.y = PI   # mirando a +Z (la pared del fondo)
			Input.action_press("adelante")
			await _esperar(2.5)
			Input.action_release("adelante")
			await _esperar(1.0)
			print("COLGADO desde %s: queda en %s piso=%s" % [intento, j.global_position.snapped(Vector3.ONE * 0.01), j.is_on_floor()])
			j.rotation.y = 0.0
			Input.action_press("adelante")
			await _esperar(1.5)
			Input.action_release("adelante")
			print("   se aleja a %s piso=%s" % [j.global_position.snapped(Vector3.ONE * 0.01), j.is_on_floor()])
		await _captura("colgado")
		get_tree().quit()
		return
	if "--impacto" in OS.get_cmdline_user_args():
		# Golpes desde la izquierda y desde atrás: deben salir dos arcos rojos.
		var j := Game.player
		await _esperar(3.0)
		Game.hud.al_herir(j.global_position - j.global_basis.x * 3.0)
		Game.hud.al_herir(j.global_position + j.global_basis.z * 3.0)
		await _esperar(0.3)
		await _captura("impacto")
		get_tree().quit()
		return
	if "--reporte" in OS.get_cmdline_user_args():
		# Empuja al jugador contra la fachada de la farmacia y prueba el reporte de [F9].
		var j := Game.player
		await _esperar(2.0)
		j.global_position = Vector3(85.0, 0.4, -66.8)
		j.rotation.y = 0.0   # mirando a -Z: la pared
		Input.action_press("adelante")
		await _esperar(1.0)
		var ev := InputEventKey.new()
		ev.keycode = KEY_F9
		ev.pressed = true
		j._unhandled_input(ev)
		await _esperar(1.0)
		Input.action_release("adelante")
		print(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://capturas/reportes.txt")))
		get_tree().quit()
		return
	if "--muros-farmacia" in OS.get_cmdline_user_args():
		# Todas las colisiones del mundo cerca de la farmacia (para hallar paredes invisibles).
		await _esperar(2.0)
		var zona := AABB(Vector3(55, -1, -100), Vector3(55, 4, 45))
		for co in Game.world.find_children("*", "CollisionObject3D", true, false):
			if co is CharacterBody3D or co is Area3D or "Farmadetodo" in str(co.get_path()):
				continue
			for cs in co.find_children("*", "CollisionShape3D", false, false):
				if cs.shape == null or cs.disabled:
					continue
				var caja := AABB()
				var s = cs.shape
				if s is BoxShape3D:
					caja = AABB(-s.size / 2, s.size)
				elif s is ConcavePolygonShape3D or s is ConvexPolygonShape3D:
					var pts: PackedVector3Array = s.get_faces() if s is ConcavePolygonShape3D else s.points
					if pts.is_empty():
						continue
					caja = AABB(pts[0], Vector3.ZERO)
					for q in pts:
						caja = caja.expand(q)
				elif s is CylinderShape3D or s is CapsuleShape3D:
					caja = AABB(Vector3(-s.radius, -s.height / 2, -s.radius), Vector3(s.radius * 2, s.height, s.radius * 2))
				else:
					continue
				var g: AABB = cs.global_transform * caja
				if g.intersects(zona) and g.size.y > 0.25 and g.position.y < 1.6:
					# ¿Tiene algo visible encima?
					var visible := false
					for mi in co.get_parent().find_children("*", "MeshInstance3D", true, false) if co.get_parent() else []:
						if mi.is_visible_in_tree() and (mi.global_transform * mi.get_aabb()).intersects(g):
							visible = true
							break
					print("MURO %s desde=%s hasta=%s visible=%s" % [str(co.get_path()).right(55), g.position.snapped(Vector3.ONE * 0.1), g.end.snapped(Vector3.ONE * 0.1), visible])
		get_tree().quit()
		return
	if "--ruta-farmacia" in OS.get_cmdline_user_args():
		# ¿La ruta del GPS (malla de navegación) llega de verdad a la puerta de la farmacia?
		var j := Game.player
		await _esperar(3.0)
		var mapa := j.get_world_3d().navigation_map
		var puerta: Vector3 = Game.world.locs.farmacia
		print("RUTA puerta=", puerta, " punto de malla más cercano=", NavigationServer3D.map_get_closest_point(mapa, puerta))
		for desde in [Vector3(97, 0, -60), Vector3(60, 0, -60), Vector3(84, 0, -100), Vector3(110, 0, -80), Vector3(40, 0, -80), Vector3(84, 0, -40)]:
			var r := NavigationServer3D.map_get_path(mapa, desde, puerta, true)
			var fin: Vector3 = r[r.size() - 1] if r.size() > 0 else Vector3.ZERO
			print("RUTA desde %s: %d puntos, termina en %s (a %.1f m de la puerta)" % [desde, r.size(), fin.snapped(Vector3.ONE * 0.1), fin.distance_to(puerta)])
		var ins: Vector3 = Game.world.locs.insulina
		var r2 := NavigationServer3D.map_get_path(mapa, puerta, ins, true)
		var fin2: Vector3 = r2[r2.size() - 1] if r2.size() > 0 else Vector3.ZERO
		print("RUTA puerta->insulina termina en %s (a %.1f m)" % [fin2.snapped(Vector3.ONE * 0.1), fin2.distance_to(ins)])
		get_tree().quit()
		return
	if "--puerta-farmacia" in OS.get_cmdline_user_args():
		# Desde afuera: ¿el GPS manda a la puerta? Adentro: caminar al mostrador y agarrar la insulina.
		Game.invulnerable = true
		var j := Game.player
		await _esperar(3.0)
		j.global_position = Vector3(97.0, 0.4, -67.0)
		await _esperar(0.5)
		print("PUERTA ruta afuera -> ", Game.missions.punto_ruta())
		j.global_position = Vector3(63.77, 0.05, -65.65)   # donde Ange se trancó (en la calle, frente al borde de la plaza)
		await _esperar(0.5)
		var mostrador := Vector3(75.5, 0.0, -86.6)
		for paso in 30:
			var meta: Vector3 = Vector3(74.0, 0, -74.0) if j.global_position.z > -73.5 else (mostrador if j.global_position.z > -86.0 else Game.world.locs.insulina)
			var d := meta - j.global_position
			j.rotation.y = atan2(-d.x, -d.z)
			Input.action_press("adelante")
			await _esperar(0.35)
			print("PUERTA paso %d pos=%s objetivo='%s'" % [paso, j.global_position.snapped(Vector3.ONE * 0.1), Game.missions.texto_objetivo()])
			if "insulina" in j.objetos:
				print("PUERTA agarró la insulina")
				break
		Input.action_release("adelante")
		await _captura("puerta_farmacia")
		get_tree().quit()
		return
	if "--moto-farmacia" in OS.get_cmdline_user_args():
		# La moto de Yender: ¿está en el piso? ¿sube brocales? ¿los amigos van con el jugador?
		Game.invulnerable = true
		var j := Game.player
		var moto: Node3D = null
		for n in Game.world.objetos.get_children():
			if n.has_method("gasolina") and (moto == null or n.global_position.distance_to(Game.world.locs.farmacia) < moto.global_position.distance_to(Game.world.locs.farmacia)):
				moto = n
		await _esperar(1.0)
		var q := PhysicsRayQueryParameters3D.create(moto.global_position + Vector3(0, 3, 0), moto.global_position + Vector3(0, -3, 0), 1)
		q.exclude = [moto.get_rid()]
		var suelo: Dictionary = j.get_world_3d().direct_space_state.intersect_ray(q)
		print("MOTO en ", moto.global_position, " suelo debajo a y=", suelo.get("position", Vector3.ZERO).y)
		_ir(moto.global_position + moto.global_basis.x * 2.0, moto.global_position)
		await _esperar(0.5)
		moto.combustible = 999.0
		moto._montar()
		await _esperar(0.5)
		var vis := 0
		for a in get_tree().get_nodes_in_group("aliados"):
			vis += 1
		print("   montado: aliados a la vista=", vis)
		for giro in [0.0, PI / 2, PI, -PI / 2]:
			moto.rotation.y = giro
			var antes: Vector3 = moto.global_position
			Input.action_press("adelante")
			await _esperar(3.0)
			Input.action_release("adelante")
			await _esperar(0.8)
			print("   rumbo %.2f: avanzó %.1f m, altura %.2f -> %.2f" % [giro, antes.distance_to(moto.global_position), antes.y, moto.global_position.y])
			await _captura("moto_rumbo_%d" % int(giro * 100))
		moto.bajar()
		await _esperar(1.0)
		var cerca := 0
		for a in get_tree().get_nodes_in_group("aliados"):
			if a.visible and a.global_position.distance_to(j.global_position) < 8.0:
				cerca += 1
		print("   bajado: aliados cerca=", cerca)
		await _captura("moto_bajado")
		get_tree().quit()
		return
	if "--manejar" in OS.get_cmdline_user_args():
		Game.invulnerable = true
		Game.missions.set_process(false)
		var j := Game.player
		var vehiculos: Array = []
		for n in Game.world.objetos.get_children():
			if n.has_method("gasolina"):
				vehiculos.append(n)
		print("MANEJAR vehículos en el nivel: ", vehiculos.map(func(v): return v.modelo))
		for v in vehiculos.slice(0, 2):
			_ir(v.global_position + v.global_basis.x * 2.5, v.global_position)
			await _esperar(0.5)
			var antes: Vector3 = v.global_position
			v._montar()
			await _esperar(0.8)
			await _captura("manejar_%s_quieto" % v.modelo)
			Input.action_press("adelante")
			await _esperar(2.5)
			Input.action_press("izquierda")
			await _esperar(1.0)
			Input.action_release("izquierda")
			await _esperar(0.5)
			await _captura("manejar_%s_andando" % v.modelo)
			Input.action_release("adelante")
			await _esperar(1.5)
			print("MANEJAR %s avanzó %.1f m, gasolina %.0f %%, jugador en el vehículo: %s" % [v.modelo, antes.distance_to(v.global_position), v.gasolina() * 100.0, j.vehiculo == v])
			v.bajar()
			await _esperar(0.5)
			print("   se bajó: ", j.vehiculo == null, " a %.1f m del vehículo" % j.global_position.distance_to(v.global_position))
		get_tree().quit()
		return
	if "--choque" in OS.get_cmdline_user_args():
		Game.invulnerable = true
		Game.missions.set_process(false)
		var j := Game.player
		var v: Node3D = null
		for n in Game.world.objetos.get_children():
			if n.has_method("gasolina") and not n.moto:
				v = n
				break
		# Fuego de cerca.
		var f := j.global_position - j.global_basis.z * 4.0
		Game.world.fuego(f, 1.3)
		await _esperar(1.5)
		await _captura("fuego")
		# Choque contra una pared a toda velocidad, tres veces.
		_ir(v.global_position + v.global_basis.x * 2.5, v.global_position)
		await _esperar(0.3)
		v._montar()
		await _esperar(0.5)
		for k in 3:
			v.global_position = Game.world.locs.comisaria + Vector3(0, 0.3, 12)
			v.rotation.y = 0.0   # mirando a -Z: hacia la comisaría
			v._vel = 14.0
			Input.action_press("adelante")
			await _esperar(1.2)
			Input.action_release("adelante")
			print("CHOQUE %d salud %.0f roto %s" % [k, v.salud, v.roto])
		await _captura("choque_dentro")
		v.bajar()
		await _esperar(1.5)
		_ir(v.global_position + Vector3(5, 0, 5), v.global_position)
		await _esperar(1.0)
		await _captura("choque_fuera")
		get_tree().quit()
		return
	if "--mapa" in OS.get_cmdline_user_args():
		Game.missions.set_process(false)
		await _esperar(1.0)
		Game.set_meta("ver_mapa", true)
		await _esperar(0.5)
		await _captura("mapa_tab")
		get_tree().quit()
		return
	if "--cuerpo" in OS.get_cmdline_user_args():
		Game.invulnerable = true
		Game.missions.set_process(false)
		var j := Game.player
		for z in Game.world.zombis.get_children():
			z.queue_free()
		j.cabeza.rotation.x = -0.1
		var antes: String = j.actual
		for id in ["machete", "bate", "hacha", "palanca"]:
			j.cuerpo = id
			j._modelo_cuerpo()
			j.actual = ""
			await _esperar(0.8)
			await _captura("cuerpo_" + id)
			j.cuchillada()
			await _esperar(0.25)
			await _captura("cuerpo_%s_golpe" % id)
			await _esperar(0.8)
		j.actual = antes
		for id in j.armas:
			j.cargador[id] = 0
			j.reserva[id] = 0
		j.cargador["escopeta"] = 4
		j._sin_balas()
		await _esperar(0.6)
		print("SIN BALAS: ahora lleva ", j.actual)
		await _captura("sin_balas_cambia")
		j.cargador["escopeta"] = 0
		j._sin_balas()
		await _esperar(0.3)
		await _captura("sin_balas_cuerpo")
		print("SIN BALAS 2: ahora lleva ", j.actual, " golpe ", j._t_cuchillo)
		get_tree().quit()
		return
	if "--tiro" in OS.get_cmdline_user_args():
		Game.invulnerable = true
		Game.missions.set_process(false)
		var j := Game.player
		for z in Game.world.zombis.get_children():
			z.queue_free()
		await _esperar(0.5)
		var frente := -j.global_basis.z
		var z: Node3D = Game.world.crear_zombi(j.global_position + frente * 7.0, "normal", false)
		z.set_physics_process(false)
		await _esperar(1.0)
		j.cabeza.rotation.x = -0.12
		var cam: Camera3D = j.camara
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 50.0, 1 | 4)
		q.exclude = [j.get_rid()]
		var r := j.get_world_3d().direct_space_state.intersect_ray(q)
		print("TIRO rayo choca con: ", r.collider.name if r else "nada", " capa ", r.collider.get("collision_layer") if r else "", " en ", r.position if r else "", " zombi en ", z.global_position, " cam ", cam.global_position)
		for k in 3:
			var antes: float = z.vida
			j.cabeza.rotation.x = -0.12
			j._cd = 0.0
			j._disparar(j.ARMAS[j.actual])
			print("TIRO %d arma %s vida %.0f -> %.0f  balas %d" % [k, j.actual, antes, z.vida, j.cargador[j.actual]])
			await _esperar(0.4)
		get_tree().quit()
		return
	if "--interiores" in OS.get_cmdline_user_args():
		Game.invulnerable = true
		Game.missions.set_process(false)
		for z in Game.world.zombis.get_children():
			z.queue_free()
		var vistas := [
			["refugio", Vector3(-27.5, 0, 11.5), Vector3(-25, 0.8, 16.5)],
			["tienda", Vector3(90, 0, 89.0), Vector3(91, 0.8, 95)],
			["calle_3meses", Vector3(0, 0, 30), Vector3(-30, 3.0, 45)],
			["fachadas", Vector3(30, 0, -2), Vector3(55, 6.0, -30)],
			["fuente_luminosa", Game.world.locs.plaza + Vector3(-9, 0, -6), Game.world.locs.plaza + Vector3(0, 2.0, 0)],
			["buhoneros", Vector3(10, 0, -8), Vector3(16, 1.0, -14)],
			["refugio_fuera", Vector3(-27.5, 0, 3.5), Vector3(-28.5, 1.6, 10)],
			["comisaria_patrullas", Vector3(-27.5, 0, -3.0), Vector3(-27.5, 1.5, -15)],
			["refugio_2", Vector3(-25, 0, 16), Vector3(-30, 0.6, 12)],
			["comisaria", Vector3(-27.5, 0, -19.0), Vector3(-34, 0.8, -24)],
			["comisaria_2", Vector3(-30, 0, -21), Vector3(-21, 1.0, -28)],
			["comisaria_celdas", Vector3(-27.0, 0, -22.5), Vector3(-29.5, 1.2, -28.5)],
			["comisaria_fuera", Vector3(-27.5, 0, -9.0), Vector3(-27.5, 2.0, -18)],
			["hospital", Vector3(73, 0, -27.5), Vector3(85, 0.8, -30)],
			["hospital_espera", Vector3(80, 0, -24), Vector3(74, 0.8, -33)],
			["hospital_fuera", Vector3(60, 0, -27.5), Vector3(72, 2.0, -27.5)],
			["ambulancia", Vector3(62, 0, -35), Vector3(66.5, 1.0, -41.5)],
			["calle", Vector3(20, 0, 4), Vector3(12, 0.5, 11)],
		]
		if Game.world.fachadas.size() > 0:
			var f: Array = Game.world.fachadas[2]
			vistas.append(["fachada_2", f[0] + Vector3(0, 0, f[2] / 2 + 6), f[0] + Vector3(0, 1.8, f[2] / 2)])
			f = Game.world.fachadas[5]
			vistas.append(["fachada_3", f[0] + Vector3(0, 0, -f[2] / 2 - 6), f[0] + Vector3(0, 1.8, -f[2] / 2)])
		for v in vistas:
			_ir(v[1], v[2])
			Game.player.cabeza.rotation.x = -0.15
			await _esperar(1.5)
			await _captura("int_" + v[0])
		get_tree().quit()
		return
	if "--interiores" in OS.get_cmdline_user_args():
		Game.invulnerable = true
		Game.missions.set_process(false)
		for z in Game.world.zombis.get_children():
			z.queue_free()
		var vistas := [
			["refugio", Vector3(-27.5, 0, 11.5), Vector3(-25, 0.8, 16.5)],
			["refugio_2", Vector3(-25, 0, 16), Vector3(-30, 0.6, 12)],
			["comisaria", Vector3(-27.5, 0, -19.0), Vector3(-34, 0.8, -24)],
			["comisaria_2", Vector3(-30, 0, -21), Vector3(-21, 1.0, -28)],
			["hospital", Vector3(72, 0, -27.5), Vector3(85, 0.8, -30)],
			["ambulancia", Vector3(62, 0, -35), Vector3(66.5, 1.0, -41.5)],
			["calle", Vector3(-31, 0, 5), Vector3(-34, 0.3, 9)],
			["fachada_1", Vector3(-27.5, 0, 4), Vector3(-27.5, 2.0, 10)],
		]
		for v in vistas:
			_ir(v[1], v[2])
			Game.player.cabeza.rotation.x = -0.15
			await _esperar(1.5)
			await _captura("int_" + v[0])
		get_tree().quit()
		return
	for arg in OS.get_cmdline_user_args():
		if arg == "--molotov":
			Game.invulnerable = true
			Game.missions.set_process(false)
			await _esperar(3.0)
			for z in Game.world.zombis.get_children():
				z.queue_free()
			var j := Game.player
			_ir(Vector3(0, 0, 10), Vector3(0, 1.0, 0))
			var frente := -j.global_basis.z
			var zs := []
			for k in 5:
				var z: Node3D = Game.world.crear_zombi(j.global_position + frente * 11.0 + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5)), "normal", false)
				z.set_physics_process(false)
				zs.append(z)
			j.molotovs = 2
			j.cabeza.rotation.x = 0.05
			await _esperar(0.5)
			j.lanzar_molotov()
			await _esperar(1.4)
			await _captura("molotov_fuego")
			await _esperar(5.0)
			var muertos := 0
			for z in zs:
				if not is_instance_valid(z) or z.muerto:
					muertos += 1
			print("MOLOTOV quedan=", j.molotovs, " zombis quemados=", muertos, "/5")
			for m in Game.world.get_children():
				if m is RigidBody3D:
					print("   molotov en ", m.global_position, " roto=", m._roto)
			for z in zs:
				if is_instance_valid(z):
					print("   zombi en ", z.global_position, " vida=", z.vida)
			await _captura("molotov_despues")
			get_tree().quit()
			return
		if arg == "--defensa":
			# Salta al objetivo "sobrevivir" de la misión y cuenta cuántos zombis llegan cerca del jugador.
			Game.invulnerable = true
			await _esperar(3.0)
			var m: Node = Game.missions
			var tope := 0
			while m.obj.get("tipo", "") != "sobrevivir" and tope < 20:
				tope += 1
				m._completar()
				await _esperar(0.2)
			_ir(m.obj.centro + Vector3(0, 0, 8))
			for s in 6:
				await _esperar(5.0)
				var cerca := 0
				for z in Game.world.zombis.get_children():
					if z.is_in_group("zombis") and not z.muerto and z.global_position.distance_to(Game.player.global_position) < 20.0:
						cerca += 1
				print("DEFENSA t=%d zombis=%d cerca=%d  %s" % [(s + 1) * 5, Game.world.numero_zombis(), cerca, m.texto_progreso()])
				if s == 3:
					for z in Game.world.zombis.get_children():
						if z.is_in_group("zombis") and not z.muerto:
							print("   z ", z.tipo, " d=%.0f" % z.global_position.distance_to(Game.player.global_position), " estado=", z.estado, " mision=", z.de_mision, " presa=", z.presa.name if z.presa else "-", " vel=%.1f" % Vector2(z.velocity.x, z.velocity.z).length())
			await _captura("defensa")
			get_tree().quit()
			return
		if arg.begins_with("--mirar="):
			# Foto desde un punto mirando a otro: --mirar=x,z,mx,mz
			Game.invulnerable = true
			Game.missions.set_process(false)
			await _esperar(3.0)
			var v := arg.trim_prefix("--mirar=").split(",")
			_ir(Vector3(float(v[0]), 0, float(v[1])), Vector3(float(v[2]), 1.7, float(v[3])))
			Game.player.cabeza.rotation.x = 0.08
			await _esperar(1.5)
			print("FAR ", Game.player.camara.far)
			await _captura("mirar")
			get_tree().quit()
			return
		if arg.begins_with("--caida="):
			# ¿Se cae el jugador al pararse aquí? (--caida=x,z;x,z)
			Game.invulnerable = true
			Game.missions.set_process(false)
			await _esperar(3.0)
			for par in arg.trim_prefix("--caida=").split(";"):
				var xz := par.split(",")
				_ir(Vector3(float(xz[0]), 0, float(xz[1])))
				var ys := []
				for k in 6:
					await _esperar(0.4)
					ys.append(snappedf(Game.player.global_position.y, 0.01))
				var q := PhysicsRayQueryParameters3D.create(Vector3(float(xz[0]), 5, float(xz[1])), Vector3(float(xz[0]), -5, float(xz[1])))
				var hit := Game.world.get_world_3d().direct_space_state.intersect_ray(q)
				print("CAIDA ", par, " y=", ys, " suelo=", hit.get("position", "nada"), " ", hit.get("collider", null))
			get_tree().quit()
			return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ver="):
			# Foto de un lugar del nivel (--ver=bomba): desde 5 m, en cuatro direcciones.
			Game.invulnerable = true
			Game.missions.set_process(false)
			await _esperar(3.0)
			for clave in arg.trim_prefix("--ver=").split(","):
				var lugar: Vector3 = Game.world.locs[clave]
				for k in 4:
					var a := k * PI / 2
					_ir(lugar + Vector3(cos(a), 0, sin(a)) * 9.0, lugar + Vector3(0, 1.0, 0))
					await _esperar(1.5)
					await _captura("ver_%s_%d" % [clave, k])
			get_tree().quit()
			return
	if "--gente" in OS.get_cmdline_user_args():
		# Foto de cada sobreviviente del nivel, de frente y a 3 m.
		Game.invulnerable = true
		Game.missions.set_process(false)
		await _esperar(3.0)
		for c in get_tree().get_nodes_in_group("civiles"):
			for z in Game.world.zombis.get_children():
				z.queue_free()
			var frente: Vector3 = -c.global_basis.z
			_ir(c.global_position + frente * 3.0, c.global_position + Vector3(0, 1.2, 0))
			Game.player.cabeza.rotation.x = -0.05
			await _esperar(1.2)
			print("GENTE ", c.nombre, " ", c.modelo, " anim=", c._ap.current_animation if c._ap else "-", " en ", c.global_position)
			await _captura("gente_" + c.nombre.replace(" ", "_").replace(".", ""))
		get_tree().quit()
		return
	if "--escolta" in OS.get_cmdline_user_args():
		# Misión 5: personas animadas (sobrevivientes, amigos) y la escolta hasta el refugio.
		Game.invulnerable = true
		await _esperar(4.0)
		var m: Node = Game.missions
		var g: Node = get_parent().get_node("Partida/Grupo")
		for a in g.aliados:
			print("AMIGO ", a.nombre, " persona=", a._persona, " anim=", a._ap.current_animation if a._ap else "-")
		var j := Game.player
		_ir(Vector3(84.0, 0, -24.5), Vector3(86.6, 1.2, -24.5))
		await _esperar(2.5)
		await _captura("civil_jose")
		for c in get_tree().get_nodes_in_group("civiles"):
			print("CIVIL ", c.nombre, " anim=", c._ap.current_animation if c._ap else "-", " en ", c.global_position)
		while m.obj.get("tipo", "") != "escoltar":
			m._completar()
			await _esperar(0.3)
		await _esperar(1.0)
		for z in Game.world.zombis.get_children():
			z.queue_free()
		var esc: Array = m._escoltados
		print("ESCOLTA ", esc.map(func(c): return c.nombre), " ruta ", m.punto_ruta(), " ", m.texto_progreso())
		_ir(esc[0].global_position + Vector3(4, 0, 3), esc[0].global_position + Vector3(0, 1.2, 0))
		await _esperar(2.0)
		await _captura("escolta_inicio")
		print("   siguiendo ", esc.map(func(c): return c.siguiendo), " anims ", esc.map(func(c): return c._ap.current_animation))
		# El jugador camina hacia el refugio a paso de herido.
		var destino: Vector3 = m.obj.destino
		var t := 0
		while j.global_position.distance_to(destino) > 4.0 and t < 120 and m.activa:
			t += 1
			var paso := (destino - j.global_position)
			paso.y = 0
			var dpos := j.global_position + paso.normalized() * minf(0.9, paso.length())
			_ir(dpos, dpos + paso.normalized() * 5.0 + Vector3(0, 1.4, 0))
			await _esperar(0.5)
			if t == 20:
				j.rotate_y(PI)
				await _esperar(0.3)
				await _captura("escolta_caminando")
				print("   en camino: ", esc.map(func(c): return "%s %.1fm %s v=%.1f" % [c.nombre, c.global_position.distance_to(j.global_position), c._ap.current_animation, c._ap.speed_scale]))
				var lejos: Vector3 = (esc[1].global_position - j.global_position).normalized()
				var z: Node3D = Game.world.crear_zombi(esc[1].global_position + lejos * 4.0, "normal", true)
				await _esperar(4.0)
				print("   zombi presa=", z.presa.nombre if z.presa else "-", " vida andrés ", esc[1].vida)
				await _captura("escolta_ataque")
				z.recibir_impacto(9999.0, true, z.global_position + Vector3.UP, Vector3.FORWARD)
				j.rotate_y(PI)
		var espera := 0
		while m.obj.get("tipo", "") == "escoltar" and espera < 24:
			espera += 1
			await _esperar(0.5)
		print("   esperé %.1f s a que entraran" % (espera * 0.5))
		print("   llegó jugador ", j.global_position.distance_to(destino), " activa ", m.activa, " obj ", m.obj.get("tipo", ""), " ", m.texto_objetivo())
		for c in esc:
			if is_instance_valid(c):
				print("   ", c.nombre, " a ", c.global_position.distance_to(destino), " m del refugio, modo ", c.modo)
		await _captura("escolta_llegada")
		get_tree().quit()
		return
	if "--grupo" in OS.get_cmdline_user_args():
		Game.invulnerable = true
		await _esperar(5.0)
		var g: Node = get_parent().get_node("Partida/Grupo")
		print("AMIGOS ", g.aliados.map(func(a): return a.nombre))
		var j := Game.player
		for a in g.aliados:
			print("   ", a.nombre, " en ", a.global_position.distance_to(j.global_position), " m, anim ", a._ap.current_animation if a._ap else "-")
		j.rotate_y(PI)
		await _esperar(0.5)
		await _captura("grupo_amigos")
		j.rotate_y(PI)
		var muertes0 := Game.muertes_zombi
		Game.hordas._t = 1.0
		await _esperar(8.0)
		print("HORDA ", Game.hordas.texto())
		await _captura("horda_llega")
		await _esperar(10.0)
		print("   muertes de los amigos y mías en 18 s: ", Game.muertes_zombi - muertes0, "  ", Game.hordas.texto())
		await _captura("horda_pelea")
		var tope := 0
		while Game.hordas.activa and tope < 60:
			tope += 1
			for z in Game.world.zombis.get_children():
				if z.is_in_group("zombis") and not z.muerto and z.has_meta("horda"):
					z.recibir_impacto(99999.0, false, z.global_position + Vector3.UP, Vector3.FORWARD)
			await _esperar(0.5)
		print("   horda activa=", Game.hordas.activa, " numero=", Game.hordas.numero)
		await _esperar(1.0)
		await _captura("horda_fin")
		get_tree().quit()
		return
	if "--modelos" in OS.get_cmdline_user_args():
		var j := Game.player
		Game.invulnerable = true
		Game.missions.set_process(false)
		for z in Game.world.zombis.get_children():
			z.queue_free()
		for nombre in Game.zombi_nombres:
			if nombre.begins_with("zz_"):
				continue
			var clave: String = nombre.trim_prefix("zombie_")
			var frente := -j.global_basis.z
			var z: Node3D = Game.world.crear_zombi(j.global_position + frente * 5.0, "normal", true, clave)
			z.set_physics_process(false)
			z.look_at(j.global_position, Vector3.UP)
			await _esperar(1.2)
			await _captura("modelo_" + clave)
			print("MODELO %s anims=%s actual=%s vida=%d" % [clave, z._ap.get_animation_list() if z._ap else [], z._ap.current_animation if z._ap else "", z.vida])
			if z._esq != null:
				var sk: Skeleton3D = z._esq
				var mn := Vector3.INF
				var mx := -Vector3.INF
				for i in sk.get_bone_count():
					var q := sk.global_transform * sk.get_bone_global_pose(i).origin
					mn = mn.min(q)
					mx = mx.max(q)
				print("   cuerpo.scale ", z.cuerpo.scale, " huesos de ", mn, " a ", mx, " zombi en ", z.global_position)
			z.set_physics_process(true)
			if clave == "bombardero":
				await _esperar(6.0)
				await _captura("modelo_bombardero_boom")
				print("   bombardero muerto=", not is_instance_valid(z) or z.muerto)
			else:
				z._cortar("der", frente)
				await _esperar(0.7)
				await _captura("modelo_%s_corte" % clave)
				print("   brazo cortado: hueso ", z._hueso_brazo("der"), " cortados ", z.brazos_cortados.keys())
				z.recibir_impacto(99999.0, false, z.global_position + Vector3.UP, frente)
				await _esperar(0.8)
				await _captura("modelo_%s_muere" % clave)
			for x in Game.world.zombis.get_children():
				x.queue_free()
		get_tree().quit()
		return
	if "--encargos" in OS.get_cmdline_user_args():
		var e: Node = Game.encargos
		for vuelta in 3:
			e._espera = 0.0
			await _esperar(1.5)
			print("ENCARGO ", e.texto_progreso())
			await _esperar(2.0)
			await _captura("encargo_%d" % vuelta)
			var tope := 0
			while not e.actual.is_empty() and tope < 40:
				tope += 1
				for z in Game.world.zombis.get_children():
					if z.is_in_group("zombis") and not z.muerto:
						Game.arma_golpe = "machete" if e.actual.get("id", "") == "machete" else "pistola"
						z.recibir_impacto(9999.0, true, z.global_position + Vector3.UP, Vector3.FORWARD)
				if not e.actual.is_empty() and e.actual.has("manada") and tope % 5 == 0:
					e._nuevo_grupo()
				await _esperar(0.5)
			print("   cumplidos ", e.cumplidos, "  ", Game.hud.lbl_encargo.text)
			await _captura("encargo_fin_%d" % vuelta)
		get_tree().quit()
		return
	if "--sondeo-real" in OS.get_cmdline_user_args():
		await _esperar(8.0)
		var esc: Node = Game.world.get_node("Escenario")
		var capas := func(prefijo: String):
			for mi in esc.find_children(prefijo + "*", "MeshInstance3D", true, false): mi.visible = false
		var grupos := [
			["base", func(): pass],
			["sin zombis", func(): Game.world.zombis.visible = false],
			["sin fondo", func(): esc.get_node("Fondo").visible = false],
			["sin multimesh", func():
				for n in esc.find_children("*", "MultiMeshInstance3D", true, false): n.visible = false],
			["sin edificios", func(): capas.call("Edificios")],
			["sin detalles", func(): capas.call("Detalles")],
			["sin suelo", func():
				for p in ["Calles", "Aceras", "Areas", "Terreno", "Senderos", "Aviacion"]: capas.call(p)],
			["sin omni", func():
				for n in Game.world.find_children("*", "OmniLight3D", true, false): n.visible = false],
			["escala 0.5", func(): get_viewport().scaling_3d_scale = 0.5],
		]
		for g in grupos:
			g[1].call()
			await _esperar(3.0)
			print("SONDEO %-16s fps %d  dibujos %d  triángulos %d" % [g[0], Engine.get_frames_per_second(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		get_tree().quit()
		return
	if "--tour" in OS.get_cmdline_user_args():
		await _tour()
		get_tree().quit()
		return
	var paso := 0
	var vistas_angostura := false
	while get_parent().estado != "fin" and paso < 250:
		paso += 1
		var m = Game.missions
		if m == null or Game.player == null or m.terminada:
			await _esperar(1.0)
			continue
		if m.world.nivel == "maracay" and not has_meta("vista_maracay"):
			set_meta("vista_maracay", true)
			await _captura("maracay_llegada")
		if m.world.nivel == "angostura" and not vistas_angostura:
			vistas_angostura = true
			await _vistas_angostura()
		Game.player.vida = 100.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if get_tree().paused and get_parent().estado == "pausa":
			get_parent()._reanudar()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not m.activa:
			await _esperar(1.0)
			continue
		var o: Dictionary = m.obj
		print("mision %d objetivo %d: %s" % [m.mi + 1, m.oi + 1, o.texto])
		# --caminar: antes de resolverlo, el bot va CAMINANDO por la ruta del GPS (busca paredes invisibles).
		if "--caminar" in OS.get_cmdline_user_args() and o.tipo in ["ir", "recoger", "usar", "recolectar"] and not o.get("fin_nivel", false):
			await _caminar_objetivo(m, o)
			if not is_instance_valid(m) or m.obj != o or not m.activa:
				await _esperar(1.0)
				continue
		match o.tipo:
			"recoger":
				_ir(o.pos + Vector3(1.5, 0, 1.5), o.pos)
				await _esperar(1.0)
				await _captura("m%d_recoger" % (m.mi + 1))
				_ir(o.pos)
			"recolectar":
				for p in m._pickups.duplicate():
					if is_instance_valid(p):
						_ir(p.global_position)
						await _esperar(0.4)
			"ir":
				if o.get("fin_nivel", false) and m._helicoptero != null:
					_ir(m.world.locs.helipuerto + Vector3(-14, 0, 14), m.world.locs.helipuerto)
					var espera := 0
					while is_instance_valid(m) and not m._aterrizado and espera < 80:
						espera += 1
						if espera % 6 == 0:
							print("   helicóptero en ", m._helicoptero.global_position if m._helicoptero else "nada", " pausa=", get_tree().paused, " estado=", get_parent().estado)
						await _esperar(0.5)
					await _captura("helicoptero")
				var destino: Vector3 = o.pos
				_ir(destino - Vector3(8, 0, 8), destino)
				await _esperar(1.0)
				await _captura("m%d_ir" % (m.mi + 1))
				if m.mi == 0:
					await _zombi_de_cerca()
					await _armas_en_mano()
				_ir(destino)
			"matar":
				_ir(o.centro + Vector3(-12, 0, -12), o.centro)
				await _esperar(2.5)
				await _captura("plaza_horda")
				while m.activa and m.obj == o:
					for z in Game.world.zombis.get_children():
						if not z.muerto:
							z.recibir_impacto(9999.0, false, z.global_position + Vector3.UP, Vector3.FORWARD)
					await _esperar(0.5)
			"usar":
				var it = m._interactuable
				if o.requiere != "" and not o.requiere in Game.player.objetos:
					Game.player.objetos.append(o.requiere)
				_ir(o.pos + (Vector3(-signf(o.pos.x) * 2.5, 0, 0) if o.pos.y > 5.0 else Vector3(3, 0, 0)), o.pos)
				await _esperar(1.0)
				await _captura("m%d_usar" % (m.mi + 1))
				it.usar(Game.player)
				if o.get("final", false):
					await _esperar(1.5)
					await _captura("explosion_1")
					await _esperar(2.0)
					await _captura("explosion_2")
					await _esperar(3.0)
					await _captura("explosion_3")
			"escoltar":
				# Los escoltados y el jugador "llegan" al destino.
				await _esperar(1.0)
				for c in m._escoltados:
					if is_instance_valid(c):
						c.global_position = o.destino + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1))
				_ir(o.destino)
				await _esperar(2.0)
			"sobrevivir":
				_ir(o.centro, m.world.locs.torre)
				await _esperar(10.0)
				await _captura("oleadas")
				m.cronometro = 0.1
		await _esperar(1.5)
	await _esperar(4.0)
	await _captura("victoria")
	print("PRUEBA COMPLETA: zombis=%d" % Game.muertes_zombi)
	get_tree().quit()
