extends RefCounted
## Nivel 2: Angostura (Ciudad Bolívar). El Orinoco, el puente colgante y el casco histórico.
## Usa los ayudantes de construcción de world.gd (caja, poner, solido, coche_real...).

const RIO := 55.0          # el agua ocupa |z| < RIO
const ALTO_TABLERO := 16.0
const RAMPA := 105.0       # las rampas bajan hasta |z| = RAMPA
const TORRE_Z := 40.0
const TORRE_ALTO := 60.0
const ANCHO := 14.0

var w: Node3D
var segmentos: Array[Node3D] = []    # tramos del tablero (para la explosión)
var cables_centro: Array = []        # tirantes y cables del vano central
var _mm_cable: Array[Transform3D] = []
var _mm_tirantes: Array[Transform3D] = []


func construir(mundo: Node3D) -> void:
	w = mundo
	var M: Dictionary = w.M
	_amanecer()
	_terreno(M)
	_puente(M)
	_casco_historico(M)
	_orilla_norte(M)
	_puesto_militar(M)
	_cables(M)
	w.locs.puente = Vector3(0, ALTO_TABLERO, 0)
	w.locs.carga_sur = Vector3(5.5, ALTO_TABLERO, TORRE_Z - 2)
	w.locs.carga_centro = Vector3(-5.5, ALTO_TABLERO, 0)
	w.locs.carga_norte = Vector3(5.5, ALTO_TABLERO, -TORRE_Z + 2)
	w.locs.norte = Vector3(0, 0, -122)
	w._volcar_instancias()
	_puntos_libres()


# --- Cielo de amanecer ------------------------------------------------------------

func _amanecer() -> void:
	var env: Environment = w._env
	var cielo := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.16, 0.25, 0.45)
	sm.sky_horizon_color = Color(0.95, 0.58, 0.35)
	sm.ground_horizon_color = Color(0.6, 0.45, 0.35)
	sm.ground_bottom_color = Color(0.12, 0.1, 0.08)
	sm.sun_angle_max = 18.0
	sm.sun_curve = 0.1
	cielo.sky_material = sm
	env.sky = cielo
	env.ambient_light_energy = 0.9
	env.fog_light_color = Color(0.75, 0.55, 0.42)
	env.fog_density = 0.0028
	env.tonemap_exposure = 1.0
	var sol: DirectionalLight3D = w._luna
	sol.light_color = Color(1.0, 0.72, 0.48)
	sol.light_energy = 1.4
	sol.rotation = Vector3(deg_to_rad(-14), deg_to_rad(-115), 0)
	sol.directional_shadow_max_distance = 80.0
	w._t_rayo = 1e9   # sin tormenta
	if w._lluvia_p:
		w._lluvia_p.queue_free()
		w._lluvia_p = null
	for c in w.find_children("*", "GPUParticlesCollisionHeightField3D", true, false):
		c.queue_free()


# --- Terreno y río ----------------------------------------------------------------

func _terreno(M: Dictionary) -> void:
	var largo_x := 200.0
	# Orillas (sur: ciudad; norte: monte) y lecho del río.
	w.caja(Vector3(0, -0.5, (RIO + 140.0) / 2), Vector3(largo_x, 1.0, 140.0 - RIO), M.asfalto)
	w.caja(Vector3(0, -0.5, -(RIO + 140.0) / 2), Vector3(largo_x, 1.0, 140.0 - RIO), M.tierra)
	w.caja(Vector3(0, -8.5, 0), Vector3(largo_x, 1.0, RIO * 2), M.tierra)
	# Muros del malecón.
	w.caja(Vector3(0, -3.5, RIO - 0.3), Vector3(largo_x, 7.0, 0.6), M.hormigon, w, false)
	w.caja(Vector3(0, -3.5, -RIO + 0.3), Vector3(largo_x, 7.0, 0.6), _roca(M), w, false)
	var agua := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(largo_x + 400, RIO * 2)
	plano.subdivide_width = 80
	agua.mesh = plano
	# El Orinoco: agua marrón, ancha y rápida.
	agua.material_override = w.material_agua(Color(0.2, 0.13, 0.06), Color(0.45, 0.32, 0.16), 0.0, 0.02, 2.5)
	agua.position = Vector3(0, -3.0, 0)
	w.add_child(agua)
	# Barandas del malecón (Paseo Orinoco) salvo donde entra el puente.
	for tramo in [[-100.0, -ANCHO / 2 - 0.5], [ANCHO / 2 + 0.5, 100.0]]:
		var cx: float = (tramo[0] + tramo[1]) / 2
		var ancho: float = tramo[1] - tramo[0]
		w.caja(Vector3(cx, 0.55, RIO + 0.3), Vector3(ancho, 1.1, 0.15), M.metal)
		w.caja(Vector3(cx, 0.55, -RIO - 0.3), Vector3(ancho, 1.1, 0.15), M.metal)
	# Límites del mapa.
	for x in [-100.0, 100.0]:
		w.caja(Vector3(x, 3, 95), Vector3(1, 6, 90), M.hormigon)
		w.caja(Vector3(x, 3, -95), Vector3(1, 6, 90), _roca(M))
	w.caja(Vector3(0, 3, 140), Vector3(200, 6, 1), M.hormigon)
	w.caja(Vector3(0, 6, -140), Vector3(200, 12, 1), _roca(M))
	w.ocupado.append(Rect2(-110, -RIO - 2, 220, RIO * 2 + 4))
	# Cerros al norte.
	for k in 7:
		var p := Vector3(-90 + k * 30 + w.rng.randf_range(-6, 6), 0, -128 + w.rng.randf_range(-4, 4))
		w.caja(p + Vector3(0, 6, 0), Vector3(w.rng.randf_range(18, 30), w.rng.randf_range(12, 22), 14), _roca(M), null, true, w.rng.randf_range(-0.3, 0.3))


func _roca(M: Dictionary) -> Material:
	if not M.has("roca"):
		M.roca = w._pbr("tierra", 0.15, Color(0.55, 0.45, 0.38), 1.0)
	return M.roca


# --- El puente colgante -----------------------------------------------------------

func _puente(M: Dictionary) -> void:
	var tablero = w._pbr("asfalto", 0.18, Color(0.5, 0.5, 0.52), 0.8)
	var naranja = w._pbr("metal", 0.5, Color(0.95, 0.45, 0.15), 0.6, 0.5)
	# Tablero en tramos de 10 m sobre el río.
	var z := -RIO
	while z < RIO - 0.01:
		var seg := Node3D.new()
		w.nav.add_child(seg)
		seg.position = Vector3(0, ALTO_TABLERO, z + 5.0)
		w.caja(Vector3(0, -0.5, 0), Vector3(ANCHO, 1.0, 10.02), tablero, seg)
		w.caja(Vector3(0, -1.3, 0), Vector3(ANCHO - 1, 0.6, 10.0), naranja, seg, false)   # viga
		for lado in [-1.0, 1.0]:
			w.caja(Vector3(lado * (ANCHO / 2 - 0.1), 0.55, 0), Vector3(0.2, 1.1, 10.0), naranja, seg)
		w.caja(Vector3(0, 0.015, 0), Vector3(0.18, 0.02, 4.0), M.raya, seg, false)
		segmentos.append(seg)
		z += 10.0
	# Rampas de acceso en las dos orillas.
	for s in [1.0, -1.0]:
		_rampa(Vector3(0, 0, s * RAMPA), Vector3(0, ALTO_TABLERO, s * RIO), tablero, naranja)
		var zz := RIO + 8.0
		while zz < RAMPA - 6.0:
			var h := ALTO_TABLERO * (RAMPA - zz) / (RAMPA - RIO)
			w.caja(Vector3(0, h / 2 - 0.6, s * zz), Vector3(3.0, h, 2.0), M.hormigon)
			zz += 12.0
	# Torres (dos patas, vigas y base en el agua).
	for s in [1.0, -1.0]:
		var tz: float = s * TORRE_Z
		for lado in [-1.0, 1.0]:
			w.caja(Vector3(lado * 8.6, (TORRE_ALTO - 8.0) / 2, tz), Vector3(2.4, TORRE_ALTO + 8.0, 2.4), M.hormigon)
		w.caja(Vector3(0, ALTO_TABLERO - 2.2, tz), Vector3(19.6, 1.6, 2.2), M.hormigon, null, false)
		w.caja(Vector3(0, TORRE_ALTO - 1.0, tz), Vector3(19.6, 2.0, 2.2), M.hormigon, null, false)
		w.caja(Vector3(0, TORRE_ALTO * 0.65, tz), Vector3(19.6, 1.4, 2.0), M.hormigon, null, false)
		w.caja(Vector3(0, -5.0, tz), Vector3(24, 4, 8), M.hormigon, null, false)
		var baliza = w.esfera(Vector3(0, TORRE_ALTO + 0.4, tz), 0.4, M.rojo_luz, w)
		baliza.name = "baliza"
	# Farolas del puente.
	var fz := -RIO + 5.0
	while fz < RIO:
		for lado in [-1.0, 1.0]:
			var p := Vector3(lado * (ANCHO / 2 - 0.4), ALTO_TABLERO, fz)
			var seg := _segmento_en(fz)
			var poste = w.poner("street_lamp_01", seg.to_local(p), 0.0, 1.2, seg)
			poste.name = "farola"
			var f := SpotLight3D.new()
			f.light_color = Color(1.0, 0.75, 0.45)
			f.light_energy = 3.0
			f.spot_range = 10.0
			f.spot_angle = 55.0
			f.rotation.x = -PI / 2
			seg.add_child(f)
			f.position = seg.to_local(p + Vector3(0, 4.4, 0))
		fz += 20.0
	# Coches abandonados en el puente (caerán con él).
	for k in 6:
		var cz = w.rng.randf_range(-RIO + 6, RIO - 6)
		var cx = w.rng.randf_range(-3.5, 3.5)
		var seg := _segmento_en(cz)
		var c: Node3D = w.coche_real(Vector3(cx, ALTO_TABLERO, cz), w.rng.randf_range(-0.4, 0.4) + (PI if w.rng.randf() < 0.5 else 0.0), w.rng.randf() < 0.3)
		if c != null:
			c.reparent(seg)
	w.letrero("PUENTE DE ANGOSTURA", Vector3(0, ALTO_TABLERO + 6, RIO + 1), 0.0, Color(1, 0.85, 0.5), null, 96)


func _segmento_en(z: float) -> Node3D:
	var i := clampi(int((z + RIO) / 10.0), 0, segmentos.size() - 1)
	return segmentos[i]


## Rampa inclinada con colisión y barandas, del punto bajo al alto.
func _rampa(bajo: Vector3, alto: Vector3, mat: Material, mat_baranda: Material) -> void:
	var d := alto - bajo
	var largo := d.length()
	var dir := d / largo
	var base := Basis.looking_at(dir, Vector3.UP)
	var normal := base.y
	var centro := (bajo + alto) / 2 - normal * 0.5
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(ANCHO, 1.0, largo + 0.6)
	cs.shape = sh
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sh.size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	w.nav.add_child(sb)
	sb.global_transform = Transform3D(base, centro)
	for lado in [-1.0, 1.0]:
		var b := StaticBody3D.new()
		var cs2 := CollisionShape3D.new()
		var sh2 := BoxShape3D.new()
		sh2.size = Vector3(0.2, 1.1, largo)
		cs2.shape = sh2
		b.add_child(cs2)
		var mi2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = sh2.size
		mi2.mesh = bm2
		mi2.material_override = mat_baranda
		b.add_child(mi2)
		w.nav.add_child(b)
		b.global_transform = Transform3D(base, (bajo + alto) / 2 + base.x * lado * (ANCHO / 2 - 0.1) + normal * 0.55)


## Cables principales (parábola entre torres) y tirantes verticales hasta el tablero.
func _cables(M: Dictionary) -> void:
	var naranja = w._pbr("metal", 0.5, Color(0.95, 0.45, 0.15), 0.6, 0.5)
	for lado in [-1.0, 1.0]:
		var x: float = lado * 8.6
		var puntos: Array[Vector3] = []
		puntos.append(Vector3(x, 1.0, RAMPA + 4))
		var zz := TORRE_Z
		while zz >= -TORRE_Z - 0.01:
			var y := 20.0 + (TORRE_ALTO - 20.0) * pow(zz / TORRE_Z, 2)
			puntos.append(Vector3(x, y, zz))
			zz -= 5.0
		puntos.append(Vector3(x, 1.0, -RAMPA - 4))
		for i in puntos.size() - 1:
			var t := _tramo(puntos[i], puntos[i + 1], 0.35)
			if absf(puntos[i].z) < TORRE_Z - 1 and absf(puntos[i + 1].z) < TORRE_Z - 1:
				cables_centro.append(t)
			else:
				_mm_cable.append(t)
		# Tirantes.
		zz = -TORRE_Z + 5.0
		while zz < TORRE_Z:
			var y := 20.0 + (TORRE_ALTO - 20.0) * pow(zz / TORRE_Z, 2)
			var t := _tramo(Vector3(lado * (ANCHO / 2), ALTO_TABLERO, zz), Vector3(x, y, zz), 0.08)
			cables_centro.append(t)
			zz += 5.0
	_multimesh(_mm_cable, naranja)
	# Los del vano central van en su propio MultiMesh para ocultarlo al volar el puente.
	var mmi := _multimesh(cables_centro, naranja)
	mmi.name = "cables_centro"
	cables_centro = [mmi]


func _tramo(a: Vector3, b: Vector3, radio: float) -> Transform3D:
	var d := b - a
	var base := Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(radio, d.length(), radio))
	return Transform3D(base, (a + b) / 2)


func _multimesh(lista: Array, mat: Material) -> MultiMeshInstance3D:
	var cil := CylinderMesh.new()
	cil.top_radius = 1.0
	cil.bottom_radius = 1.0
	cil.height = 1.0
	cil.radial_segments = 6
	cil.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cil
	mm.instance_count = lista.size()
	for i in lista.size():
		mm.set_instance_transform(i, lista[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	w.add_child(mmi)
	return mmi


# --- Ciudad Bolívar -----------------------------------------------------------------

## Casas coloniales de colores frente al Paseo Orinoco.
func _casco_historico(M: Dictionary) -> void:
	var colores := [Color(0.95, 0.85, 0.45), Color(0.45, 0.65, 0.85), Color(0.9, 0.55, 0.35), Color(0.95, 0.95, 0.9),
		Color(0.85, 0.5, 0.6), Color(0.55, 0.8, 0.55)]
	var mats: Array = []
	for c in colores:
		mats.append(w._pbr("fachada1", 0.35, c))
	var teja = w._pbr("ladrillo", 0.6, Color(0.75, 0.35, 0.2))
	for lado in [-1.0, 1.0]:
		var x := 12.0
		while x < 88.0:
			var ancho = w.rng.randf_range(8.0, 12.0)
			var alto = w.rng.randf_range(6.5, 9.5)
			var cx: float = lado * (x + ancho / 2)
			var cen := Vector3(cx, 0, 81)
			w.caja(cen + Vector3(0, alto / 2, 0), Vector3(ancho - 0.3, alto, 14), mats[w.rng.randi() % mats.size()])
			var techo = w.caja(cen + Vector3(0, alto + 0.6, 0), Vector3(ancho, 1.2, 15), teja, null, false)
			techo.rotation.x = 0.0
			# Puertas y ventanas con arco (rectángulos oscuros) hacia el río.
			for k in int(ancho / 3.2):
				var u: float = -ancho / 2 + 1.6 + k * 3.2
				w.caja(cen + Vector3(u, 1.3, -7.03), Vector3(1.3, 2.6, 0.06), M.ventana_osc, w, false)
				w.caja(cen + Vector3(u, alto - 2.2, -7.03), Vector3(1.1, 1.6, 0.06),
					M.ventana if w.rng.randf() < 0.15 else M.ventana_osc, w, false)
			x += ancho
	w.letrero("PASEO ORINOCO", Vector3(-30, 4.5, 73.8), PI, Color(1, 0.9, 0.6), null, 110)
	w.letrero("CIUDAD BOLÍVAR", Vector3(30, 4.5, 73.8), PI, Color(1, 0.9, 0.6), null, 110)
	# Calle del Paseo, farolas y coches.
	var fx := -90.0
	while fx < 90.0:
		if absf(fx) > 10.0:
			w._farola(Vector3(fx, 0, 60.5))
		fx += 18.0
	for k in 7:
		var px = w.rng.randf_range(-85, 85)
		if absf(px) < 12.0:
			continue
		w.coche(Vector3(px, 0, 66 + w.rng.randf_range(-1.5, 1.5)), PI / 2 + w.rng.randf_range(-0.3, 0.3), w.rng.randf() < 0.3)
	# Plaza con estatua y el helipuerto improvisado.
	var plaza := Vector3(-50, 0, 112)
	w.caja(plaza + Vector3(0, 0.03, 0), Vector3(36, 0.04, 30), M.plaza, w, false)
	w.caja(plaza + Vector3(0, 1.2, 0), Vector3(2.2, 2.4, 2.2), M.hormigon)
	var estatua := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.5
	cap.height = 2.4
	estatua.mesh = cap
	estatua.material_override = M.metal
	estatua.position = plaza + Vector3(0, 3.6, 0)
	w.add_child(estatua)
	w.letrero("PLAZA BOLÍVAR", plaza + Vector3(0, 6.2, 0), PI, Color(1, 0.9, 0.6), null, 90)
	for k in 6:
		var a := k * TAU / 6
		w.arbol(plaza + Vector3(cos(a) * 13, 0, sin(a) * 10))
	w.locs.llegada = plaza + Vector3(8, 0.1, -6)
	# Calles traseras con algunos edificios.
	for k in 6:
		var px := -85.0 + k * 34.0
		if absf(px) < 15.0 or (px > -70 and px < -30):
			continue
		w.edificio_solido(Vector3(px, 0, 124), 14, 10, w.rng.randf_range(8, 14), M.colores[w.rng.randi() % M.colores.size()])


func _orilla_norte(M: Dictionary) -> void:
	# Carretera troncal hacia el puente y coches de los que huían.
	w.caja(Vector3(0, 0.02, -122), Vector3(14, 0.04, 34), M.asfalto, w, false)
	for k in 8:
		var p := Vector3(w.rng.randf_range(-60, 60), 0, w.rng.randf_range(-128, -62))
		if absf(p.x) < 9.0:
			p.x += 14.0
		w.coche(p, w.rng.randf() * TAU, w.rng.randf() < 0.4)
	for k in 10:
		w.arbol(Vector3(w.rng.randf_range(-90, 90), 0, w.rng.randf_range(-125, -62)))
	w.letrero("TRONCAL 16 — HACIA EL SUR", Vector3(0, 4, -68), 0.0, Color(0.9, 0.9, 0.8), null, 70)


func _puesto_militar(M: Dictionary) -> void:
	var p := Vector3(13, 0, 104)
	w.caja(p + Vector3(3, 1.3, 2), Vector3(5, 2.6, 4), M.militar)                       # caseta
	for k in 3:
		w.sacos(p + Vector3(-1.5 + k * 3.1, 0, -3), 0.0)
	w.solido(p + Vector3(0, 0.4, 4.0), Vector3(1.4, 0.8, 0.9))
	w.poner("wooden_military_crate", p + Vector3(0, 0, 4.0), 0.0, 1.15)
	w.poner("old_military_crate", p + Vector3(-3, 0, 5.0), 0.3)
	w.crear_pickup("arma", "mac10", p + Vector3(-3, 0.8, 5.0), "MAC-10 dobles")
	if w._cc == null:
		w._cc = preload("res://scripts/caracas.gd").new()
		w._cc.w = w
	w._cc.modelo_a_medida("res://assets/caracas/bmp3m.glb", p + Vector3(9, 0, 6), PI / 2 + 0.2, 7.2, true, true)
	w.letrero("PUESTO DE CONTROL — FANB", p + Vector3(3, 3.4, -0.05), PI, Color(0.9, 0.9, 0.7), null, 60)
	w.locs.puesto = p + Vector3(0, 0, -2)
	w.locs.cargas = p + Vector3(0, 1.0, 4.0)
	# Detonador al otro lado de la rampa, tras sacos terreros.
	var d := Vector3(-13, 0, 110)
	w.sacos(d + Vector3(0, 0, -2.5), 0.0)
	w.solido(d + Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.6))
	w.caja(d + Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.6), M.militar, w, false)
	w.caja(d + Vector3(0, 1.05, 0), Vector3(0.3, 0.1, 0.3), M.rojo_luz, w, false)
	w.locs.detonador = d + Vector3(0, 0, -1.2)
	w.luz(d + Vector3(0, 3, 0), Color(1, 0.3, 0.2), 1.5, 8.0, null, true)


func _puntos_libres() -> void:
	w.puntos_libres.clear()
	var x := -88.0
	while x <= 88.0:
		var z := -132.0
		while z <= 132.0:
			if absf(z) > RIO + 4:
				var pt := Vector2(x, z)
				var libre := true
				for r in w.ocupado:
					if r.has_point(pt):
						libre = false
						break
				if libre:
					w.puntos_libres.append(Vector3(x, 0.1, z))
			z += 4.0
		x += 4.0


# --- ¡Boom! -----------------------------------------------------------------------

func volar(cargas: Array) -> void:
	var tree = w.get_tree()
	if Game.hud:
		Game.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 60
	w.add_child(cam)
	cam.look_at_from_position(Vector3(95, 38, 70), Vector3(0, 14, 0))
	cam.make_current()
	await tree.create_timer(1.2).timeout
	for c in cargas:
		_explosion(c)
		_temblor(cam)
		await tree.create_timer(0.7).timeout
	# El vano central se parte y cae al Orinoco.
	for n in cables_centro:
		n.visible = false
	for seg in segmentos:
		var z := seg.position.z
		if absf(z) > TORRE_Z - 3:
			continue
		var tw := seg.create_tween()
		tw.set_parallel(true)
		var retraso := absf(z) / 40.0 * 0.6
		tw.tween_property(seg, "position:y", -12.0, 2.6).set_delay(retraso).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(seg, "rotation", Vector3(w.rng.randf_range(-0.6, 0.6), w.rng.randf_range(-0.3, 0.3), w.rng.randf_range(-0.5, 0.5)), 2.6).set_delay(retraso)
		tw.chain().tween_callback(_salpicadura.bind(Vector3(seg.position.x, -3, z)))
	for c in cargas:
		_humo(c)
	await tree.create_timer(1.5).timeout
	if Game.hud:
		Game.hud.visible = true
		Game.hud.titulo("EL PUENTE DE ANGOSTURA HA CAÍDO", "La plaga no cruzará el Orinoco... por ahora.", 6.0)
	# Travelling lento mientras se hunden los restos.
	var tw2 := cam.create_tween()
	tw2.tween_property(cam, "position", cam.position + Vector3(-25, 6, 10), 6.0).set_trans(Tween.TRANS_SINE)
	await tree.create_timer(6.5).timeout


func _explosion(pos: Vector3) -> void:
	Sfx.play("explosion", 4.0, w.rng.randf_range(0.85, 1.05))
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.6, 0.25)
	luz.light_energy = 40.0
	luz.omni_range = 70.0
	w.add_child(luz)
	luz.global_position = pos + Vector3(0, 3, 0)
	var tw := luz.create_tween()
	tw.tween_property(luz, "light_energy", 0.0, 1.6)
	tw.tween_callback(luz.queue_free)
	var bola := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	bola.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.65, 0.2, 0.95)
	bola.material_override = m
	w.add_child(bola)
	bola.global_position = pos + Vector3(0, 2, 0)
	var tb := bola.create_tween().set_parallel(true)
	tb.tween_property(bola, "scale", Vector3.ONE * 16.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tb.tween_property(m, "albedo_color", Color(0.3, 0.1, 0.05, 0.0), 1.2)
	tb.chain().tween_callback(bola.queue_free)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 60
	p.lifetime = 3.0
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 28.0
	p.gravity = Vector3(0, -15, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.4
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.5
	bm.material = w.M.hormigon
	p.mesh = bm
	w.add_child(p)
	p.global_position = pos + Vector3(0, 1, 0)
	p.emitting = true
	w.get_tree().create_timer(4.0).timeout.connect(p.queue_free)


func _humo(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 7.0
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(1.5, 0.4, 0)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 9.0
	var grad := Gradient.new()
	grad.set_color(0, Color(0.15, 0.13, 0.12, 0.7))
	grad.set_color(1, Color(0.3, 0.3, 0.3, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = w._textura_humo()
	q.material = m
	p.mesh = q
	w.add_child(p)
	p.global_position = pos + Vector3(0, 2, 0)


func _salpicadura(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 50
	p.lifetime = 2.0
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 14.0
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var s := SphereMesh.new()
	s.radius = 0.3
	s.height = 0.6
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.5, 0.4)
	s.material = m
	p.mesh = s
	w.add_child(p)
	p.global_position = pos
	p.emitting = true
	Sfx.play_at("impacto", pos, 10.0, 0.4, 200.0)
	w.get_tree().create_timer(3.0).timeout.connect(p.queue_free)


func _temblor(cam: Camera3D) -> void:
	var tw := cam.create_tween()
	for k in 6:
		tw.tween_property(cam, "h_offset", w.rng.randf_range(-0.6, 0.6), 0.05)
		tw.tween_property(cam, "v_offset", w.rng.randf_range(-0.6, 0.6), 0.05)
	tw.tween_property(cam, "h_offset", 0.0, 0.1)
	tw.tween_property(cam, "v_offset", 0.0, 0.1)
