extends RefCounted
## Parada de emergencia: Base Aérea El Libertador (Palo Negro, Maracay). Halcón Uno se quedó sin combustible
## y hay que conseguir Jet A-1: torre de control, hangares, depósito de combustible y el camión cisterna.
## Usa los ayudantes de construcción de world.gd (caja, cilindro, poner, coche_real...).

const ANCHO := 110.0    # el mapa va de -ANCHO a ANCHO en x
const FONDO := 120.0    # y de -FONDO a FONDO en z

var w: Node3D


func construir(mundo: Node3D) -> void:
	w = mundo
	var M: Dictionary = w.M
	_cielo()
	_terreno(M)
	_pista(M)
	_hangares(M)
	_torre(M)
	_deposito(M)
	_aviones()
	_ciudad_al_fondo(M)
	_utileria(M)
	w._volcar_instancias()
	_puntos_libres()


# --- Mañana nublada en Aragua ------------------------------------------------------

func _cielo() -> void:
	var env: Environment = w._env
	var cielo := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.42, 0.52)
	sm.sky_horizon_color = Color(0.72, 0.7, 0.66)
	sm.ground_horizon_color = Color(0.55, 0.52, 0.48)
	sm.ground_bottom_color = Color(0.18, 0.17, 0.15)
	sm.sun_angle_max = 30.0
	cielo.sky_material = sm
	cielo.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = cielo
	env.ambient_light_energy = 0.85
	env.fog_light_color = Color(0.62, 0.62, 0.6)
	env.tonemap_exposure = 1.0
	env.adjustment_saturation = 0.85
	env.volumetric_fog_enabled = false
	w.niebla_baja = 0.0022
	w.niebla_alta = 0.0018
	var sol: DirectionalLight3D = w._luna
	sol.light_color = Color(1.0, 0.92, 0.82)
	sol.light_energy = 1.1
	sol.rotation = Vector3(deg_to_rad(-38), deg_to_rad(60), 0)
	sol.directional_shadow_max_distance = 70.0
	w._t_rayo = 1e9
	for c in w.find_children("*", "GPUParticlesCollisionHeightField3D", true, false):
		c.queue_free()


func _terreno(M: Dictionary) -> void:
	var grama = w._pbr("cesped", 0.25, Color(0.55, 0.6, 0.42))
	w.caja(Vector3(0, -0.5, 0), Vector3(ANCHO * 2 + 40, 1.0, FONDO * 2 + 40), grama)
	# Plataforma de concreto frente a los hangares y la torre.
	w.caja(Vector3(-20, 0.02, 10), Vector3(150, 0.06, 90), M.hormigon, w, false)
	# Cerca perimetral con alambre de púas (tramos de 20 m hechos en Blender) y la garita de la entrada.
	var tramo := "res://assets/lugares/base_cerca.glb"
	if ResourceLoader.exists(tramo):
		for x in [-ANCHO, ANCHO]:
			w.solido(Vector3(x, 1.4, 0), Vector3(0.3, 2.8, FONDO * 2))
			var z := -FONDO + 10.0
			while z < FONDO:
				_pieza(tramo, Vector3(x, 0, z), PI / 2, false)
				z += 20.0
		for z in [-FONDO, FONDO]:
			w.solido(Vector3(0, 1.4, z), Vector3(ANCHO * 2, 2.8, 0.3))
			var x := -ANCHO + 10.0
			while x < ANCHO:
				_pieza(tramo, Vector3(x, 0, z), 0.0, false)
				x += 20.0
		_pieza("res://assets/lugares/base_garita.glb", Vector3(96, 0, -112), PI)
	else:
		for x in [-ANCHO, ANCHO]:
			w.caja(Vector3(x, 1.4, 0), Vector3(0.3, 2.8, FONDO * 2), M.metal)
		for z in [-FONDO, FONDO]:
			w.caja(Vector3(0, 1.4, z), Vector3(ANCHO * 2, 2.8, 0.3), M.metal)
	w.ocupado.append(Rect2(-ANCHO - 30, -FONDO - 30, 30, FONDO * 2 + 60))
	w.ocupado.append(Rect2(ANCHO, -FONDO - 30, 30, FONDO * 2 + 60))


## Pista 09-27 al norte de la plataforma, con marcas y luces de borde.
func _pista(M: Dictionary) -> void:
	var z := -60.0
	w.caja(Vector3(0, 0.03, z), Vector3(ANCHO * 2, 0.06, 30), M.asfalto, w, false)
	var x := -ANCHO + 8.0
	while x < ANCHO - 8.0:
		w.caja(Vector3(x, 0.07, z), Vector3(6.0, 0.02, 0.5), M.raya, w, false)
		x += 14.0
	for k in 8:
		w.caja(Vector3(-ANCHO + 14, 0.07, z - 12 + k * 3.4), Vector3(9, 0.02, 1.4), M.raya, w, false)
	var bx := -ANCHO + 4.0
	while bx < ANCHO:
		for lado in [-1.0, 1.0]:
			var l = w.esfera(Vector3(bx, 0.3, z + lado * 15.5), 0.15, M.blanco_luz, w)
			l.name = "luz_pista"
		bx += 20.0
	# Calle de rodaje hacia la plataforma.
	w.caja(Vector3(40, 0.03, -32), Vector3(14, 0.06, 26), M.asfalto, w, false)


## Tres hangares abovedados (techo de lámina) con la boca hacia la plataforma.
func _hangares(M: Dictionary) -> void:
	var lamina = w._pbr("chapa", 0.3, Color(0.62, 0.66, 0.6), 0.7, 0.4)
	var n := 0
	for cx in [-85.0, -55.0, -25.0]:
		n += 1
		var c := Vector3(cx, 0, 40)
		var largo := 30.0
		var ancho := 24.0
		var alto := 11.0
		if _pieza("res://assets/lugares/base_hangar_%d.glb" % n, c):
			w.luz(c + Vector3(0, alto - 2, 0), Color(1.0, 0.85, 0.6), 2.0, 22.0, null, n == 2)
			w.locs["hangar%d" % n] = c + Vector3(4, 0, 0)
			continue
		# Paredes laterales y fondo (la boca queda abierta hacia -z).
		for lado in [-1.0, 1.0]:
			w.caja(c + Vector3(lado * ancho / 2, alto / 2, 0), Vector3(0.4, alto, largo), lamina)
		w.caja(c + Vector3(0, alto / 2, largo / 2), Vector3(ancho, alto, 0.4), lamina)
		# Techo curvo hecho de tramos.
		for k in 7:
			var a := -PI / 2 + PI * (k + 0.5) / 7.0
			var r := ancho / 2
			var tramo = w.caja(c + Vector3(sin(a) * r, alto + cos(a) * 3.5, 0), Vector3(r * PI / 7.0 + 0.3, 0.25, largo), lamina, null, false)
			tramo.rotation.z = -a * 0.45
		# Portón a medio abrir.
		w.caja(c + Vector3(-ancho / 4 - 2, 4.0, -largo / 2), Vector3(ancho / 2 - 4, 8.0, 0.3), lamina)
		w.letrero("HANGAR %d" % n, c + Vector3(0, alto - 1.0, -largo / 2 - 0.3), PI, Color(0.95, 0.9, 0.6), null, 110)
		w.luz(c + Vector3(0, alto - 2, 0), Color(1.0, 0.85, 0.6), 2.0, 22.0, null, n == 2)
		w.locs["hangar%d" % n] = c + Vector3(4, 0, 0)
	# El hangar 2 tiene el banco de baterías del taller.
	var taller: Vector3 = w.locs.hangar2 + Vector3(6, 0, 8)
	w.poner_alto("steel_frame_shelves_01", taller + Vector3(2.5, 0, 2), PI / 2, 2.0)
	w.poner("portable_generator", taller + Vector3(-3, 0, 1), 0.4)
	w.solido(taller + Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 1.0))
	w.caja(taller + Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 1.0), M.metal, w, false)
	w.locs.bateria = taller + Vector3(0, 1.0, 0)
	w.locs.armeria = taller + Vector3(0.8, 1.0, 0)


## Torre de control: fuste de concreto y cabina de vidrio.
func _torre(M: Dictionary) -> void:
	var p := Vector3(15, 0, 50)
	if _pieza("res://assets/lugares/base_torre.glb", p):
		var b = w.esfera(p + Vector3(0, 22.8, 0), 0.3, M.rojo_luz, w)
		b.name = "baliza"
		w.locs.torre = p + Vector3(5, 0, -6)
		w.locs.registro = p + Vector3(7.2, 1.0, -2.6)   # la radio sobre el mesón, junto a la puerta
		return
	w.cilindro(p + Vector3(0, 9, 0), 2.8, 18.0, M.hormigon)
	w.caja(p + Vector3(0, 19.5, 0), Vector3(8, 3.0, 8), M.ventana_osc, null, false)
	w.caja(p + Vector3(0, 21.2, 0), Vector3(8.6, 0.4, 8.6), M.hormigon, null, false)
	w.caja(p + Vector3(5, 2, 0), Vector3(8, 4, 7), M.blanco)   # edificio de operaciones al pie
	var baliza = w.esfera(p + Vector3(0, 22, 0), 0.35, M.rojo_luz, w)
	baliza.name = "baliza"
	w.letrero("BASE AÉREA EL LIBERTADOR", p + Vector3(5, 4.6, -3.55), PI, Color(0.95, 0.95, 0.9), null, 72)
	w.letrero("AVIACIÓN MILITAR", p + Vector3(5, 3.6, -3.55), PI, Color(0.95, 0.85, 0.4), null, 46)
	w.locs.torre = p + Vector3(5, 0, -6)
	w.locs.registro = p + Vector3(5, 1.0, -3.0)


## Depósito de combustible: tanques, bomba y el camión cisterna sin batería.
func _deposito(M: Dictionary) -> void:
	var d := Vector3(75, 0, 70)
	var blanco_tanque = w._pbr("metal", 0.4, Color(0.92, 0.92, 0.9), 0.6, 0.5)
	for k in 3:
		var t := d + Vector3(-14 + k * 14, 0, 12)
		w.cilindro(t + Vector3(0, 4.5, 0), 5.0, 9.0, blanco_tanque)
		w.letrero("JET A-1", t + Vector3(0, 5, -5.05), PI, Color(0.85, 0.15, 0.1), null, 90)
	# Muro de contención y entrada.
	w.caja(d + Vector3(0, 0.6, -3), Vector3(30, 1.2, 0.4), M.hormigon)
	w.letrero("DEPÓSITO DE COMBUSTIBLE — PELIGRO", d + Vector3(0, 2.0, -3.3), PI, Color(1.0, 0.85, 0.2), null, 70)
	for k in 10:
		w.poner("Barrel_01" if k % 2 == 0 else "barrel_03", d + Vector3(-22 + (k % 5) * 1.0, 0, -6 + (k / 5) * 1.0), w.rng.randf() * TAU)
	# Bomba de despacho.
	var bomba := d + Vector3(8, 0, -8)
	# (antes era una caja roja que brillaba tanto que parecía una luz para agarrar)
	var rojo_pintura = w._pbr("metal", 0.5, Color(0.55, 0.06, 0.05), 0.3, 0.55)
	w.solido(bomba + Vector3(0, 1.0, 0), Vector3(1.6, 2.0, 1.2))
	w.caja(bomba + Vector3(0, 0.95, 0), Vector3(1.5, 1.9, 1.1), rojo_pintura, w, false)
	w.caja(bomba + Vector3(0, 0.08, 0), Vector3(1.8, 0.16, 1.4), M.hormigon, w, false)          # base
	w.caja(bomba + Vector3(0, 1.95, 0), Vector3(1.6, 0.12, 1.2), M.oscuro, w, false)           # tapa
	w.caja(bomba + Vector3(0, 1.4, -0.56), Vector3(0.9, 0.5, 0.02), M.oscuro, w, false)        # panel
	var pantalla := StandardMaterial3D.new()
	pantalla.albedo_color = Color(0.1, 0.3, 0.12)
	pantalla.emission_enabled = true
	pantalla.emission = Color(0.2, 0.9, 0.3)
	pantalla.emission_energy_multiplier = 0.35                                                   # apenas encendida
	w.caja(bomba + Vector3(0, 1.45, -0.575), Vector3(0.5, 0.2, 0.01), pantalla, w, false)
	var manguera = w.cilindro(bomba + Vector3(0.62, 0.9, -0.62), 0.05, 1.3, M.oscuro, w, false)  # manguera colgando
	manguera.rotation.z = 0.15
	w.caja(bomba + Vector3(0.62, 1.55, -0.6), Vector3(0.12, 0.3, 0.12), M.oscuro, w, false)     # pistola de despacho
	w.locs.bomba = bomba + Vector3(0, 0, -1.6)
	# Camión cisterna (cabina + tanque) frente a la bomba.
	var camion := d + Vector3(-4, 0, -12)
	if _pieza("res://assets/lugares/base_cisterna.glb", camion):
		w.locs.camion = camion + Vector3(-4.2, 0, -2.5)
		w.locs.deposito = d + Vector3(0, 0, -16)
		return
	var verde = w._pbr("militar", 0.5, Color(0.45, 0.5, 0.38))
	w.caja(camion + Vector3(-4.2, 1.6, 0), Vector3(2.4, 2.4, 2.5), verde)
	w.cilindro(camion + Vector3(1.2, 1.9, 0), 1.3, 7.0, blanco_tanque, null, true).rotation.z = PI / 2
	w.caja(camion + Vector3(0, 0.6, 0), Vector3(10, 0.4, 2.2), M.oscuro, null, false)
	for x in [-4.0, 0.0, 3.5]:
		for lado in [-1.0, 1.0]:
			var r = w.cilindro(camion + Vector3(x, 0.55, lado * 1.15), 0.55, 0.4, M.oscuro, null, false)
			r.rotation.x = PI / 2
	w.letrero("INFLAMABLE", camion + Vector3(1.2, 2.0, -1.35), PI, Color(1, 0.4, 0.1), null, 60)
	w.locs.camion = camion + Vector3(-4.2, 0, -2.5)
	w.locs.deposito = d + Vector3(0, 0, -16)


func _aviones() -> void:
	var cc = preload("res://scripts/caracas.gd").new()
	cc.w = w
	cc.modelo_a_medida("res://assets/vehiculos/helicoptero_puma.glb", Vector3(-60, 0, 0), 0.4, 18.0, true, true)
	cc.modelo_a_medida("res://assets/vehiculos/avion_citation.glb", Vector3(-15, 0, -10), -0.5, 15.0, true, true)
	cc.modelo_a_medida("res://assets/vehiculos/avion_king_air.glb", Vector3(60, 0, -25), 2.6, 14.0, true, true)
	# Guardados en los hangares: el King Air en el 1 y un Puma en el 3 (el 2 es el taller).
	cc.modelo_a_medida("res://assets/vehiculos/avion_king_air.glb", Vector3(-83, 0, 35), PI + 0.08, 12.5, true, true)
	cc.modelo_a_medida("res://assets/vehiculos/helicoptero_puma.glb", Vector3(-22, 0, 36), PI - 0.1, 15.0, true, true)
	# Helipuerto donde aterrizó Halcón Uno.
	var h := Vector3(40, 0, 5)
	w.caja(h + Vector3(0, 0.05, 0), Vector3(20, 0.04, 20), M_helipuerto(), w, false)
	w.locs.helipuerto = h
	w.locs.llegada = h + Vector3(-12, 0.1, -4)


func M_helipuerto() -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.26, 0.24)
	m.roughness = 0.9
	return m


## Maracay de fondo: edificios bajos detrás de la cerca sur y el Henri Pittier al norte.
func _ciudad_al_fondo(M: Dictionary) -> void:
	# Edificios de verdad (los mismos de Caracas) en vez de cajas: casas y bloques de Palo Negro.
	var tipos := ["edificio_apartamentos", "edificio_realista"]   # (el escaneado pesa mucho para la GT 610)
	# La base está apartada: solo de un lado (al sur, hacia Palo Negro) hay casas y algún bloque, separados.
	var lotes := []   # [centro, giro hacia la base]
	for k in 7:
		lotes.append([Vector3(-ANCHO + 15 + k * 33.0 + w.rng.randf_range(-6, 6), 0, FONDO + 20 + w.rng.randf_range(0, 25)), PI])
	for l in lotes:
		var n = w.edificio_modelo("res://assets/lugares/%s.glb" % tipos[w.rng.randi() % tipos.size()], l[0], 14, 12,
			w.rng.randf_range(8, 16), l[1] + w.rng.randf_range(-0.2, 0.2))
		if n != null:
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				mi.visibility_range_end = 380.0   # se ven desde toda la base
	_cordillera()
	w.letrero("MARACAY — CIUDAD JARDÍN", Vector3(0, 6, FONDO - 0.3), PI, Color(0.6, 0.9, 0.6), null, 120)


## Barricadas de la evacuación, carros y fogatas.
func _utileria(M: Dictionary) -> void:
	for b in [[Vector3(20, 0, -5), 0.3], [Vector3(-40, 0, 25), 1.2], [Vector3(70, 0, 40), 0.0]]:
		w.barrera(b[0], b[1])
	for s in [[Vector3(30, 0, 18), 0.0], [Vector3(55, 0, 15), 1.5], [Vector3(-5, 0, 30), 0.4]]:
		w.sacos(s[0], s[1])
	for k in 9:
		var p := Vector3(w.rng.randf_range(-90, 90), 0, w.rng.randf_range(-35, 85))
		if Vector2(p.x - 40, p.z - 5).length() < 16.0 or Vector2(p.x - 75, p.z - 70).length() < 24.0:
			continue
		w.coche_real(p, w.rng.randf() * TAU, w.rng.randf() < 0.35)
	for f in [Vector3(-10, 0, 20), Vector3(50, 0, 50), Vector3(-70, 0, -15)]:
		w.fuego(f + Vector3(0, 0.3, 0), 1.4)
		w.luz(f + Vector3(0, 1.5, 0), Color(1.0, 0.55, 0.2), 2.5, 14.0, null, true)
	w.poner("portable_searchlight", Vector3(36, 0, 14), PI)
	w.poner("metal_jerrycan", Vector3(34, 0, 13), 0.3)
	if w._cc == null:
		w._cc = preload("res://scripts/caracas.gd").new()
		w._cc.w = w
	w._cc.modelo_a_medida("res://assets/caracas/bmp3m.glb", Vector3(-5, 0, 60), 0.3, 7.2, true, true)


func _puntos_libres() -> void:
	w.puntos_libres.clear()
	var x := -ANCHO + 6
	while x <= ANCHO - 6:
		var z := -FONDO + 6
		while z <= FONDO - 6:
			var pt := Vector2(x, z)
			var libre := true
			for r in w.ocupado:
				if r.size.x < 60 and r.has_point(pt):
					libre = false
					break
			if libre:
				w.puntos_libres.append(Vector3(x, 0.1, z))
			z += 5.0
		x += 5.0



## Pone una pieza de la base hecha en Blender (tools/blender_base_maracay.py) con colisión de su forma
## real. Devuelve false si el modelo no existe (entonces se usa la versión de cajas).
func _pieza(ruta: String, pos: Vector3, rot_y := 0.0, colision := true) -> bool:
	if not ResourceLoader.exists(ruta):
		return false
	var m: Node3D = Game.modelo(ruta)
	w.nav.add_child(m)   # dentro de la malla de navegación: los zombis rodean paredes y portones
	m.position = pos
	m.rotation.y = rot_y
	if colision:
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			if "marcas" in String(mi.name):
				continue   # sangre y balazos: solo se ven (antes tapaban puertas como paredes invisibles)
			(mi as MeshInstance3D).create_trimesh_collision()
	return true


## El Henri Pittier al norte: una cordillera lejana con picos y laderas (no cúpulas), verde azulada por la
## distancia. Es una franja de terreno con ruido: alta en el medio, baja hacia los lados.
func _cordillera() -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = 7
	ruido.frequency = 0.003
	ruido.fractal_octaves = 3   # lomas de selva, redondeadas (no picos de nieve)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 120
	var filas := 14
	var x0 := -1100.0
	var x1 := 1100.0
	var z_cerca := -FONDO - 420.0   # pie de la montaña
	var z_lejos := -FONDO - 900.0
	var puntos := []
	for f in filas + 1:
		var fila := []
		var t := float(f) / filas                      # 0 = pie, 1 = fondo
		for c in cols + 1:
			var x := lerpf(x0, x1, float(c) / cols)
			var z := lerpf(z_cerca, z_lejos, t)
			var forma := sin(t * PI * 0.85)             # sube desde el pie y baja un poco detrás de la cresta
			var lados := 1.0 - pow(absf(x) / x1, 3.0)   # más baja hacia los extremos
			var h := (80.0 + 170.0 * clampf(ruido.get_noise_2d(x, z) * 0.5 + 0.6, 0.0, 1.2)) * forma * lados
			fila.append(Vector3(x, h - 4.0, z))
		puntos.append(fila)
	for f in filas:
		for c in cols:
			var a: Vector3 = puntos[f][c]
			var b: Vector3 = puntos[f][c + 1]
			var cc: Vector3 = puntos[f + 1][c]
			var d: Vector3 = puntos[f + 1][c + 1]
			for v in [a, cc, b, b, cc, d]:
				var alto: float = clampf(v.y / 240.0, 0.0, 1.0)
				# Selva: verde oscuro abajo y verde azulado (por la distancia) arriba; nunca blanco.
				st.set_color(Color(0.22, 0.3, 0.2).lerp(Color(0.33, 0.4, 0.38), alto))
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.disable_fog = true   # la neblina la volvía blanca como nieve: el tono de lejanía ya va en el color
	m.rim_enabled = true   # un velo claro en los bordes, como la bruma del valle de Aragua
	m.rim = 0.35
	m.rim_tint = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(mi)
