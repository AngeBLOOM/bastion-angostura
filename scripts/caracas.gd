extends RefCounted
## Identidad de Caracas: el Ávila, los cerros con barrios iluminados, Petare, Parque Central,
## banderas, comercios, metro, buhoneros y grafitis. Usa los ayudantes de world.gd.

const NOMBRES_TIENDAS := [
	"AREPERA LA CARAQUEÑA", "PANADERÍA EL ÁVILA", "ABASTO LOS PANAS", "LICORERÍA EL GOCHO",
	"FARMACIA SAN JOSÉ", "PELUQUERÍA YOLY", "FERRETERÍA EL MAESTRO", "CHARCUTERÍA LA ESQUINA",
	"CYBER EL CHAMO", "MERCERÍA DOÑA CARMEN", "EMPANADAS LA GUAIRA", "TALLER MECÁNICO PANCHO",
]
const GRAFITIS := [
	"¡FUERZA VENEZUELA!", "AQUÍ NADIE SE RINDE", "EL GUAIRE NOS MATÓ", "PETARE PRESENTE",
	"NO RESPIREN EL VAPOR", "CARACAS NO SE ENTREGA", "BUSCAMOS A LA SEÑORA ROSA — 0412", "SALVEN A LOS NIÑOS",
]

var w: Node3D
var _mm_casas: Array[Transform3D] = []
var _mm_ventanas: Array[Transform3D] = []
var _tienda := 0


func construir(mundo: Node3D) -> void:
	w = mundo
	_avila()
	_cerros_con_barrios()
	_barrio_petare(Vector3(-80, 0, 27.5))
	_parque_central(Vector3(-27.5, 0, -80))
	_banderas()
	_metro()
	_buhoneros(w.locs.plaza + Vector3(-17, 0, 18))
	_grafitis()
	detalles()
	_volcar()


# --- Montañas de fondo -------------------------------------------------------------

func _sin_niebla(color: Color, emision := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	m.disable_fog = true
	if emision > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emision
	return m


## El Ávila al norte: una cordillera oscura con el Hotel Humboldt iluminado en la cima.
func _avila() -> void:
	var verde := _sin_niebla(Color(0.035, 0.05, 0.04))
	var picos := [[-260.0, 150.0], [-140.0, 190.0], [-20.0, 230.0], [110.0, 205.0], [230.0, 170.0], [340.0, 140.0]]
	for p in picos:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 24
		s.rings = 12
		m.mesh = s
		m.material_override = verde
		m.scale = Vector3(170, p[1], 110)
		m.position = Vector3(p[0], -20, -330)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(m)
	# Hotel Humboldt: la torre redonda de la cumbre.
	var hotel := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 9.0
	c.bottom_radius = 9.0
	c.height = 34.0
	hotel.mesh = c
	hotel.material_override = _sin_niebla(Color(0.85, 0.8, 0.6), 0.6)
	hotel.position = Vector3(-20, 220, -300)
	w.add_child(hotel)


## Cerros llenos de ranchos con ventanas encendidas alrededor de la ciudad.
func _cerros_con_barrios() -> void:
	var tierra := _sin_niebla(Color(0.05, 0.04, 0.035))
	# Laderas al sur, este y oeste, fuera de la zona jugable.
	var laderas := [
		[Vector3(0, 0, 210), Vector3(520, 1, 200), Vector3(-0.42, 0, 0)],
		[Vector3(215, 0, 0), Vector3(200, 1, 480), Vector3(0, 0, 0.42)],
		[Vector3(-215, 0, 0), Vector3(200, 1, 480), Vector3(0, 0, -0.42)],
	]
	for l in laderas:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = l[1]
		m.mesh = b
		m.material_override = tierra
		m.position = l[0] + Vector3(0, 35, 0)
		m.rotation = l[2]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(m)
	var rng: RandomNumberGenerator = w.rng
	for k in 2600:
		var p: Vector3
		var lado := rng.randi() % 3
		match lado:
			0:
				p = Vector3(rng.randf_range(-250, 250), 0, rng.randf_range(118, 300))
				p.y = (p.z - 118.0) * tan(0.42) - 2.0
			1:
				p = Vector3(rng.randf_range(118, 300), 0, rng.randf_range(-230, 230))
				p.y = (p.x - 118.0) * tan(0.42) - 2.0
			_:
				p = Vector3(rng.randf_range(-300, -118), 0, rng.randf_range(-230, 230))
				p.y = (-p.x - 118.0) * tan(0.42) - 2.0
		var tam := Vector3(rng.randf_range(4, 8), rng.randf_range(3, 7), rng.randf_range(4, 7))
		_mm_casas.append(Transform3D(Basis(Vector3.UP, rng.randf() * 0.4) * Basis.from_scale(tam), p + Vector3(0, tam.y / 2, 0)))
		if rng.randf() < 0.45:
			var hacia := -p.normalized()
			_mm_ventanas.append(Transform3D(Basis(Vector3.UP, atan2(hacia.x, hacia.z)) * Basis.from_scale(Vector3(1.4, 1.2, 0.2)),
				p + Vector3(0, tam.y * 0.55, 0) + hacia * (tam.z / 2 + 0.2)))


func _volcar() -> void:
	var caja := BoxMesh.new()
	caja.size = Vector3.ONE
	var ladrillo := _sin_niebla(Color(0.16, 0.08, 0.05))
	var luz := _sin_niebla(Color(1.0, 0.72, 0.38), 2.2)
	for par in [[_mm_casas, ladrillo], [_mm_ventanas, luz]]:
		var lista: Array = par[0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = caja
		mm.instance_count = lista.size()
		for i in lista.size():
			mm.set_instance_transform(i, lista[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = par[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(mmi)


# --- Petare ---------------------------------------------------------------------------

## Barrio jugable: ranchos de ladrillo, techos de zinc, tanques de agua y cables.
func _barrio_petare(cen: Vector3) -> void:
	var M: Dictionary = w.M
	var rng: RandomNumberGenerator = w.rng
	var ladrillo = w._pbr("ladrillo", 0.6, Color(0.9, 0.62, 0.48))
	var pintadas := [w._pbr("fachada1", 0.4, Color(0.95, 0.75, 0.3)), w._pbr("fachada1", 0.4, Color(0.4, 0.7, 0.85)),
		w._pbr("fachada1", 0.4, Color(0.85, 0.4, 0.45)), w._pbr("fachada1", 0.4, Color(0.6, 0.85, 0.5))]
	var zinc = w._pbr("chapa", 0.5, Color(0.7, 0.68, 0.62))
	var tanque_mat = w._mat(Color(0.1, 0.25, 0.6), 0.5)
	w.caja(cen + Vector3(0, 0.03, 0), Vector3(40, 0.04, 45), M.tierra, w, false)
	var x := -17.0
	var techos: Array[Vector3] = []
	while x < 17.0:
		var z := -20.0
		while z < 20.0:
			if absf(z) < 2.5 or rng.randf() < 0.12:   # callejón central y algún hueco
				z += 6.0
				continue
			var ancho := rng.randf_range(4.0, 5.5)
			var fondo := rng.randf_range(4.0, 5.5)
			var pisos := 1 + rng.randi() % 3
			var alto := pisos * 2.8
			var p := cen + Vector3(x + ancho / 2, 0, z + fondo / 2)
			var mat: Material = ladrillo if rng.randf() < 0.6 else pintadas[rng.randi() % pintadas.size()]
			w.caja(p + Vector3(0, alto / 2, 0), Vector3(ancho, alto, fondo), mat)
			w.caja(p + Vector3(0, alto + 0.08, 0), Vector3(ancho + 0.5, 0.12, fondo + 0.5), zinc, null, false, rng.randf_range(-0.05, 0.05))
			for k in pisos:
				var lit: Material = M.ventana if rng.randf() < 0.3 else M.ventana_osc
				w.caja(p + Vector3(0, 1.5 + k * 2.8, -fondo / 2 - 0.03), Vector3(1.0, 0.9, 0.05), lit, w, false)
			if rng.randf() < 0.55:
				var t = w.cilindro(p + Vector3(rng.randf_range(-1, 1), alto + 0.75, rng.randf_range(-1, 1)), 0.55, 1.2, tanque_mat, null, false)
				t.name = "tanque"
			techos.append(p + Vector3(0, alto, 0))
			z += fondo + rng.randf_range(1.2, 2.0)
		x += 6.0
	# Cables enredados entre casas.
	for k in 26:
		if techos.size() < 2:
			break
		var a: Vector3 = techos[rng.randi() % techos.size()]
		var b: Vector3 = techos[rng.randi() % techos.size()]
		if a.distance_to(b) > 14.0 or a.distance_to(b) < 3.0:
			continue
		var d := b - a
		var cable := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 0.03, d.length())
		cable.mesh = bm
		cable.material_override = M.oscuro
		cable.transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), (a + b) / 2 + Vector3(0, 0.6, 0))
		w.add_child(cable)
	w.letrero("PETARE", cen + Vector3(21, 6, -2), -PI / 2, Color(1.0, 0.85, 0.3), null, 160)
	w.locs.petare = cen
	w.locs.petare_entrada = cen + Vector3(19.0, 0, 0)
	w.locs.rangel = cen + Vector3(-13.5, 0, 0)
	w.locs.nota = cen + Vector3(-15.5, 0.85, 1.6)
	w.crear_pickup("arma", "mac10", cen + Vector3(0, 0.6, 0), "MAC-10 dobles")
	w.letrero("BARRIO JOSÉ FÉLIX RIBAS", cen + Vector3(21, 4.6, -2), -PI / 2, Color(0.9, 0.9, 0.85), null, 60)
	w.luz(cen + Vector3(0, 6, 0), Color(1.0, 0.7, 0.4), 2.0, 22.0)


# --- Parque Central -------------------------------------------------------------------

func _parque_central(cen: Vector3) -> void:
	var M: Dictionary = w.M
	var mat = w._pbr("hormigon", 0.25, Color(0.75, 0.75, 0.72))
	for dx in [-10.0, 10.0]:
		var p := cen + Vector3(dx, 0, 0)
		var alto := 78.0
		w.caja(p + Vector3(0, alto / 2, 0), Vector3(13, alto, 13), mat)
		w.caja(p + Vector3(0, alto + 2, 0), Vector3(4, 4, 4), mat, null, false)
		w.esfera(p + Vector3(0, alto + 4.5, 0), 0.5, M.rojo_luz, w)
		# Ventanas encendidas al azar en las cuatro caras.
		var piso := 2.0
		while piso < alto - 2.0:
			for cara in 4:
				for k in 4:
					if w.rng.randf() > 0.22:
						continue
					var u := -4.5 + k * 3.0
					var pos: Vector3
					var giro := 0.0
					match cara:
						0: pos = Vector3(u, piso, -6.53)
						1: pos = Vector3(u, piso, 6.53)
						2:
							pos = Vector3(-6.53, piso, u)
							giro = PI / 2
						_:
							pos = Vector3(6.53, piso, u)
							giro = PI / 2
					w._instancia("ventana", Transform3D(Basis(Vector3.UP, giro), p + pos))
			piso += 3.2
	w.letrero("PARQUE CENTRAL", cen + Vector3(0, 12, 7), 0.0, Color(0.9, 0.9, 0.85), null, 110)


# --- Banderas -------------------------------------------------------------------------

const SHADER_BANDERA := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D textura : source_color;
void vertex() {
	float ola = sin(TIME * 3.0 + VERTEX.x * 2.5) * 0.12 * (VERTEX.x + 0.9);
	VERTEX.z += ola;
}
void fragment() {
	vec4 c = texture(textura, UV);
	ALBEDO = c.rgb;
	ROUGHNESS = 0.9;
}
"""
var _tex_bandera: Texture2D


## Tricolor con las ocho estrellas en arco.
func _textura_bandera() -> Texture2D:
	if _tex_bandera != null:
		return _tex_bandera
	var ancho := 240
	var alto := 160
	var img := Image.create(ancho, alto, false, Image.FORMAT_RGBA8)
	for y in alto:
		var col := Color(1.0, 0.8, 0.0) if y < alto / 3 else (Color(0.0, 0.2, 0.55) if y < 2 * alto / 3 else Color(0.8, 0.07, 0.15))
		for x in ancho:
			img.set_pixel(x, y, col)
	for i in 8:
		var ang := deg_to_rad(160.0 - i * (140.0 / 7.0))
		var cx := ancho / 2.0 + cos(ang) * 38.0
		var cy := alto / 2.0 + 14.0 - sin(ang) * 26.0
		for y in range(int(cy) - 4, int(cy) + 5):
			for x in range(int(cx) - 4, int(cx) + 5):
				if Vector2(x - cx, y - cy).length() < 3.8 and x >= 0 and x < ancho and y >= 0 and y < alto:
					img.set_pixel(x, y, Color.WHITE)
	_tex_bandera = ImageTexture.create_from_image(img)
	return _tex_bandera


func bandera(base: Vector3, altura := 8.0, tam := 1.0) -> void:
	w.cilindro(base + Vector3(0, altura / 2, 0), 0.07, altura, w.M.metal)
	var tela := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.8, 1.2) * tam
	pm.subdivide_width = 12
	pm.subdivide_depth = 6
	pm.orientation = PlaneMesh.FACE_Z
	tela.mesh = pm
	var sh := Shader.new()
	sh.code = SHADER_BANDERA
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("textura", _textura_bandera())
	tela.material_override = m
	tela.position = base + Vector3(0.9 * tam + 0.07, altura - 0.6 * tam - 0.1, 0)
	w.add_child(tela)


func _banderas() -> void:
	var L: Dictionary = w.locs
	bandera(L.plaza + Vector3(5, 0.8, 0), 11.0, 1.8)
	bandera(Vector3(-20.5, 0, -8.5), 8.0)              # comisaría
	bandera(Vector3(70.5, 0, -21.0), 8.0)              # hospital
	bandera(L.helipuerto + Vector3(-11, 0, 9), 10.0, 1.4)
	bandera(Vector3(-64.5, 0, -90), 9.0)               # torre de radio


# --- Calle: comercios, metro, buhoneros, grafitis ------------------------------------

## Cartel de comercio con fondo de color sobre la fachada.
func cartel(texto: String, pos: Vector3, rot_y: float) -> void:
	var colores := [Color(0.75, 0.1, 0.1), Color(0.1, 0.35, 0.7), Color(0.95, 0.75, 0.1), Color(0.1, 0.55, 0.3)]
	var fondo: Color = colores[w.rng.randi() % colores.size()]
	var largo := 0.22 * texto.length() + 0.6
	w.caja(pos, Vector3(largo, 0.75, 0.08), w._emis(fondo, 0.35), w, false, rot_y)
	var frente := Basis(Vector3.UP, rot_y) * Vector3(0, 0, 0.06)
	w.letrero(texto, pos + frente, rot_y, Color(1, 1, 0.95), null, 44, true)
	# Santamaría (puerta metálica enrollable) bajo el cartel.
	var lateral := Basis(Vector3.UP, rot_y) * Vector3(1, 0, 0)
	var abajo := Vector3(pos.x, 0, pos.z) + Basis(Vector3.UP, rot_y) * Vector3(0, 0, -0.1)
	w.poner("rollershutter_door", abajo - lateral * 1.0, rot_y)
	if w.rng.randf() < 0.5:
		w.poner("plastic_monobloc_chair_01", abajo + Basis(Vector3.UP, rot_y) * Vector3(2.2, 0, 1.0), rot_y + w.rng.randf_range(-0.6, 0.6))
		w.poner("plastic_crate_01", abajo + Basis(Vector3.UP, rot_y) * Vector3(-2.0, 0, 0.8), w.rng.randf() * TAU)
	elif w.rng.randf() < 0.5:
		nevera(abajo + Basis(Vector3.UP, rot_y) * Vector3(2.4, 0, 0.6), rot_y)


func siguiente_tienda() -> String:
	_tienda += 1
	return NOMBRES_TIENDAS[_tienda % NOMBRES_TIENDAS.size()]


func _metro() -> void:
	for p in [Vector3(6.5, 0, 6.5), Vector3(-48.5, 0, -6.5), Vector3(48.5, 0, 48.0)]:
		w.caja(p + Vector3(0, 1.4, 0), Vector3(0.15, 2.8, 0.15), w.M.metal)
		w.caja(p + Vector3(0, 2.9, 0), Vector3(0.9, 0.9, 0.15), w._emis(Color(1.0, 0.45, 0.05), 0.8), null, false)
		w.letrero("M", p + Vector3(0, 2.9, 0.09), 0.0, Color(1, 1, 1), null, 90)
		w.letrero("M", p + Vector3(0, 2.9, -0.09), PI, Color(1, 1, 1), null, 90)
		w.letrero("METRO DE CARACAS", p + Vector3(0, 2.2, 0.09), 0.0, Color(1, 0.9, 0.6), null, 30)
		w.caja(p + Vector3(2.2, 0.5, 0), Vector3(3.0, 1.0, 2.2), w.M.hormigon)
		w.caja(p + Vector3(2.2, 0.06, 0), Vector3(2.8, 0.05, 2.0), w.M.oscuro, w, false)
	w.letrero("ESTACIÓN PLAZA VENEZUELA", Vector3(6.5, 3.6, 6.5), PI / 4, Color(1, 0.75, 0.3), null, 40)


func _buhoneros(cen: Vector3) -> void:
	var colores := [Color(0.55, 0.2, 0.18), Color(0.2, 0.32, 0.5), Color(0.6, 0.52, 0.2), Color(0.22, 0.4, 0.26)]
	# Mangos, cambures y aguacates de hace dos semanas: pochos y oscuros.
	var fruta := [w._mat(Color(0.32, 0.18, 0.06), 0.95), w._mat(Color(0.22, 0.17, 0.07), 0.95), w._mat(Color(0.14, 0.15, 0.06), 0.95)]
	for k in 5:
		var p := cen + Vector3(k * 4.2, 0, 0)
		w.solido(p + Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 0.9))
		w.caja(p + Vector3(0, 0.85, 0), Vector3(1.8, 0.08, 0.9), w.M.madera, w, false)
		for j in 3:
			w.caja(p + Vector3(-0.6 + j * 0.6, 0.45, 0), Vector3(0.06, 0.8, 0.06), w.M.metal, w, false)
		var sombrilla := MeshInstance3D.new()
		var cono := CylinderMesh.new()
		cono.top_radius = 0.05
		cono.bottom_radius = 1.4
		cono.height = 0.5
		sombrilla.mesh = cono
		sombrilla.material_override = w._mat(colores[k % colores.size()], 0.8)
		sombrilla.position = p + Vector3(0, 2.3, 0)
		w.add_child(sombrilla)
		w.caja(p + Vector3(0, 1.1, 0), Vector3(0.05, 2.4, 0.05), w.M.metal, w, false)
		for f in 7:
			w.esfera(p + Vector3(w.rng.randf_range(-0.7, 0.7), 0.94, w.rng.randf_range(-0.3, 0.3)), 0.07, fruta[f % fruta.size()], w)
		for f in 3:   # la que se cayó y se pudrió en el piso
			var e = w.esfera(p + Vector3(w.rng.randf_range(-1.2, 1.2), 0.04, w.rng.randf_range(0.5, 1.0)), 0.07, fruta[f % fruta.size()], w)
			e.scale = Vector3(1.2, 0.45, 1.1)
		_moscas(p + Vector3(0, 1.1, 0))
	w.letrero("¡LLEVE SU MANGO, SU CAMBUR!", cen + Vector3(8, 2.9, 0.5), 0.0, Color(1, 0.95, 0.6), null, 40)


func _grafitis() -> void:
	var puntos := [
		[Vector3(-32.6, 2.0, 14.0), -PI / 2], [Vector3(-22.4, 2.2, 15.0), PI / 2], [Vector3(-36.6, 2.0, -24.0), -PI / 2],
		[Vector3(71.8, 2.0, -31.0), -PI / 2], [Vector3(84.8, 2.0, 92.0), -PI / 2],
	]
	var colores := [Color(1, 0.3, 0.2), Color(0.3, 0.9, 1), Color(1, 0.9, 0.2), Color(0.5, 1, 0.4), Color(1, 0.4, 0.9)]
	for i in puntos.size():
		var p: Array = puntos[i]
		var l = w.letrero(GRAFITIS[i % GRAFITIS.size()], p[0], p[1], colores[i % colores.size()], null, 56)
		l.rotation.z = w.rng.randf_range(-0.08, 0.08)
		l.outline_size = 4


# --- Más Caracas: chaguaramos, motorizados, postes, Fuente Luminosa, murales -----------

var _mm := {}   # clave -> [malla, material, transforms]


func _instancia(clave: String, malla: Mesh, mat: Material, t: Transform3D) -> void:
	if not _mm.has(clave):
		_mm[clave] = [malla, mat, []]
	_mm[clave][2].append(t)


func _volcar_mm() -> void:
	for clave in _mm:
		var d: Array = _mm[clave]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = d[0]
		mm.instance_count = d[2].size()
		for i in d[2].size():
			mm.set_instance_transform(i, d[2][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = d[1]
		mmi.visibility_range_end = 140.0
		w.add_child(mmi)
	_mm.clear()


func _segmento_t(a: Vector3, b: Vector3, grosor: float) -> Transform3D:
	var d := b - a
	var base := Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(grosor, d.length(), grosor))
	return Transform3D(base, (a + b) / 2)


func detalles() -> void:
	_chaguaramos()
	_postes_y_cables()
	_motorizados()
	_fuente_luminosa(w.locs.plaza)
	_abra_solar(w.locs.plaza + Vector3(17, 0, -17))
	_murales_guaire()
	detalles_2()
	modelos_venezolanos()
	_volcar_mm()


## Palma real (chaguaramo): tronco gris liso, capitel verde y penacho de hojas arqueadas.
func chaguaramo(base: Vector3) -> void:
	var rng: RandomNumberGenerator = w.rng
	var alto := rng.randf_range(10.0, 14.0)
	var tronco := CylinderMesh.new()
	tronco.top_radius = 0.75
	tronco.bottom_radius = 1.0
	tronco.height = 1.0
	tronco.radial_segments = 8
	tronco.rings = 1
	var gris = w._pbr("hormigon", 0.6, Color(0.7, 0.68, 0.62))
	var verde = w._mat(Color(0.12, 0.3, 0.1), 0.8)
	_instancia("tronco_palma", tronco, gris, Transform3D(Basis.from_scale(Vector3(0.28, alto, 0.28)), base + Vector3(0, alto / 2, 0)))
	_instancia("capitel", tronco, verde, Transform3D(Basis.from_scale(Vector3(0.24, 1.6, 0.24)), base + Vector3(0, alto + 0.8, 0)))
	w.solido(base + Vector3(0, 1.5, 0), Vector3(0.5, 3.0, 0.5))
	var hoja := BoxMesh.new()
	hoja.size = Vector3(1, 1, 1)
	var cima := base + Vector3(0, alto + 1.6, 0)
	for k in 11:
		var ang := k * TAU / 11 + rng.randf() * 0.3
		var dir := Vector3(cos(ang), 0, sin(ang))
		var p1 := cima + dir * 1.6 + Vector3(0, 0.9, 0)
		var p2 := cima + dir * 3.6 + Vector3(0, -0.6 - rng.randf() * 0.8, 0)
		for par in [[cima, p1], [p1, p2]]:
			var t := _segmento_t(par[0], par[1], 1.0)
			# Hoja plana: ancha de lado, fina de espesor.
			t.basis = t.basis * Basis.from_scale(Vector3(0.75, 1.0, 0.06))
			_instancia("hoja_palma", hoja, verde, t)


func _chaguaramos() -> void:
	# A lo largo del Guaire, en ambas orillas.
	var x := -95.0
	while x < 95.0:
		var cerca_puente := false
		for c in [-55.0, 0.0, 55.0]:
			if absf(x - c) < 9.0:
				cerca_puente = true
		if not cerca_puente:
			for zz in [w.CANAL_Z - 6.6, w.CANAL_Z + 6.6]:
				if w._libre(Vector3(x, 0, zz), 0.6):
					chaguaramo(Vector3(x, 0, zz))
		x += 13.0
	# Avenida Bolívar (z = 0).
	x = -95.0
	while x < 95.0:
		var cruce := false
		for c in [-55.0, 0.0, 55.0]:
			if absf(x - c) < 9.0:
				cruce = true
		if not cruce:
			for zz in [-7.0, 7.0]:
				if w._libre(Vector3(x, 0, zz), 0.6):
					chaguaramo(Vector3(x, 0, zz))
		x += 17.0


## Postes de concreto con cables colgando entre ellos (y alguno suelto).
func _postes_y_cables() -> void:
	var rng: RandomNumberGenerator = w.rng
	var poste := CylinderMesh.new()
	poste.top_radius = 0.6
	poste.bottom_radius = 1.0
	poste.height = 1.0
	poste.radial_segments = 6
	poste.rings = 1
	var cable := CylinderMesh.new()
	cable.top_radius = 1.0
	cable.bottom_radius = 1.0
	cable.height = 1.0
	cable.radial_segments = 4
	cable.rings = 1
	var hormigon = w._pbr("hormigon", 0.5, Color(0.6, 0.6, 0.58))
	var negro = w._mat(Color(0.02, 0.02, 0.02), 0.6)
	for c in [-55.0, 55.0]:
		for lado in [-1.0, 1.0]:
			var anterior := Vector3.INF
			var z := -98.0
			while z < 98.0:
				var p := Vector3(c + lado * 7.3, 0, z)
				var cruce := false
				for c2 in [-55.0, 0.0, 55.0]:
					if absf(z - c2) < 8.0:
						cruce = true
				if cruce or not w._libre(p, 0.5):
					anterior = Vector3.INF
					z += 24.0
					continue
				_instancia("poste", poste, hormigon, Transform3D(Basis.from_scale(Vector3(0.16, 9.0, 0.16)), p + Vector3(0, 4.5, 0)))
				_instancia("cruceta", BoxMesh.new(), hormigon, Transform3D(Basis.from_scale(Vector3(1.6, 0.12, 0.12)), p + Vector3(0, 8.4, 0)))
				w.solido(p + Vector3(0, 1.5, 0), Vector3(0.35, 3.0, 0.35))
				if anterior != Vector3.INF:
					for k in 3:
						var off := Vector3((k - 1) * 0.7, 8.5, 0)
						var a := anterior + off
						var b := p + off
						var comba := rng.randf_range(0.6, 1.4)
						var tramos := 6
						for t in tramos:
							var u0 := float(t) / tramos
							var u1 := float(t + 1) / tramos
							var pa := a.lerp(b, u0) - Vector3(0, comba * 4.0 * u0 * (1.0 - u0), 0)
							var pb := a.lerp(b, u1) - Vector3(0, comba * 4.0 * u1 * (1.0 - u1), 0)
							_instancia("cable", cable, negro, _segmento_t(pa, pb, 0.02))
					# Algún cable caído hasta la acera.
					if rng.randf() < 0.25:
						var suelto := p + Vector3(0, 8.4, 0)
						_instancia("cable", cable, negro, _segmento_t(suelto, suelto + Vector3(lado * 1.5, -8.3, rng.randf_range(-3, 3)), 0.02))
				anterior = p
				z += 24.0


## Motorizados estacionados en las aceras.
func _motorizados() -> void:
	var rng: RandomNumberGenerator = w.rng
	var n := 0
	var intentos := 0
	while n < 14 and intentos < 200:
		intentos += 1
		var c: float = [-55.0, 0.0, 55.0][rng.randi() % 3]
		var t := rng.randf_range(-92, 92)
		var lado := -1.0 if rng.randf() < 0.5 else 1.0
		var vertical := rng.randf() < 0.5
		if c == w.CANAL_Z:
			continue
		var p := Vector3(c + lado * 5.9, 0, t) if vertical else Vector3(t, 0, c + lado * 5.9)
		if not w._libre(p, 0.9):
			continue
		var cont: Node3D = w.contenedor(p, (0.0 if vertical else PI / 2) + rng.randf_range(-0.3, 0.3))
		var m = w._vehiculo("moto" if rng.randf() < 0.6 else "siam_spirit", cont, rng.randf() < 0.15)
		if m == null:
			cont.queue_free()
			return
		cont.rotation.z = 0.12   # apoyada en la pata
		n += 1


## Fuente Luminosa de Plaza Venezuela: chorros de agua y luces de colores que cambian.
func _fuente_luminosa(cen: Vector3) -> void:
	var colores := [Color(0.2, 0.4, 1.0), Color(0.9, 0.2, 0.9), Color(0.2, 1.0, 0.5), Color(1.0, 0.8, 0.2)]
	for k in 4:
		var a := k * TAU / 4
		var l := OmniLight3D.new()
		l.light_color = colores[k]
		l.light_energy = 2.5
		l.omni_range = 7.0
		w.add_child(l)
		l.position = cen + Vector3(cos(a) * 2.5, 1.2, sin(a) * 2.5)
		var tw := l.create_tween().set_loops()
		for j in 4:
			tw.tween_property(l, "light_color", colores[(k + j + 1) % 4], 2.5)
	var chorro := CPUParticles3D.new()
	chorro.amount = 260
	chorro.lifetime = 1.4
	chorro.particle_flag_align_y = true   # cada gota se estira en la dirección en que va
	chorro.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	chorro.emission_ring_radius = 2.2
	chorro.emission_ring_inner_radius = 2.0
	chorro.emission_ring_height = 0.1
	chorro.emission_ring_axis = Vector3.UP
	chorro.direction = Vector3.UP
	chorro.spread = 3.0
	chorro.initial_velocity_min = 6.0
	chorro.initial_velocity_max = 7.5
	chorro.gravity = Vector3(0, -9.8, 0)
	var gota := CylinderMesh.new()
	gota.top_radius = 0.012
	gota.bottom_radius = 0.02
	gota.height = 0.38
	gota.radial_segments = 4
	gota.rings = 1
	var mat := StandardMaterial3D.new()
	# Se le filtró agua del Guaire: sale entre transparente y verde.
	mat.albedo_color = Color(0.62, 0.8, 0.55, 0.32)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = 0.2
	mat.roughness = 0.05
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.55, 0.25)
	mat.emission_energy_multiplier = 0.35
	gota.material = mat
	chorro.mesh = gota
	chorro.position = cen + Vector3(0, 0.85, 0)
	w.add_child(chorro)
	# El agua del estanque, verdosa, y un vapor suave encima como el del río.
	var agua := MeshInstance3D.new()
	var disco := CylinderMesh.new()
	disco.top_radius = 3.55
	disco.bottom_radius = 3.55
	disco.height = 0.02
	agua.mesh = disco
	agua.material_override = w.material_agua(Color(0.1, 0.22, 0.08), Color(0.3, 0.5, 0.18), 0.4, 0.2, 0.6)
	agua.position = cen + Vector3(0, 0.85, 0)
	w.add_child(agua)
	w._vapor(cen + Vector3(0, 0.9, 0))


## Abra Solar (Alejandro Otero): torre metálica con aspas que brillan.
func _abra_solar(base: Vector3) -> void:
	var metal = w._pbr("metal", 0.5, Color(0.85, 0.85, 0.9), 0.4, 0.9)
	w.caja(base + Vector3(0, 0.4, 0), Vector3(4.0, 0.8, 4.0), w.M.hormigon)
	for x in [-0.9, 0.9]:
		w.caja(base + Vector3(x, 10.5, 0), Vector3(0.25, 20.0, 0.25), metal)
	var y := 4.0
	var k := 0
	while y < 20.0:
		var aspa = w.caja(base + Vector3(0, y, 0), Vector3(2.6, 0.06, 1.3), metal, null, false, k * 0.45)
		aspa.rotation.x = 0.5
		y += 1.4
		k += 1
	w.letrero("ABRA SOLAR", base + Vector3(0, 1.4, 2.05), 0.0, Color(0.9, 0.9, 0.9), null, 40)


## Murales de colores en los muros del Guaire.
func _murales_guaire() -> void:
	var rng: RandomNumberGenerator = w.rng
	var textos := ["CARACAS RESISTE", "AGUA LIMPIA YA", "PAZ", "GUAIRE VIVO", "LOS CHAMOS DEL 23", "♥ VENEZUELA"]
	var colores := [Color(0.95, 0.3, 0.2), Color(0.2, 0.6, 0.95), Color(1.0, 0.85, 0.15), Color(0.3, 0.85, 0.4), Color(0.85, 0.3, 0.8)]
	var z0: float = w.CANAL_Z - 4.75
	var z1: float = w.CANAL_Z + 4.75
	for k in 12:
		var x := -95.0 + k * 16.5 + rng.randf_range(-3, 3)
		var norte := k % 2 == 0
		var z := z0 if norte else z1
		var rot := 0.0 if norte else PI
		var largo := rng.randf_range(5.0, 9.0)
		for j in 3:
			var col: Color = colores[(k + j) % colores.size()]
			w.caja(Vector3(x + (j - 1) * largo / 3.0, -1.2 + rng.randf_range(-0.3, 0.3), z + (0.02 if norte else -0.02)),
				Vector3(largo / 3.0 + 0.2, rng.randf_range(1.0, 2.0), 0.02), w._mat(col, 0.7), w, false)
		w.letrero(textos[k % textos.size()], Vector3(x, -1.0, z + (0.06 if norte else -0.06)), rot,
			Color(1, 1, 1) if k % 3 else Color(0.05, 0.05, 0.05), null, 64)


# --- Más Caracas (2): Torre de David, Reloj UCV, Teleférico, Cruz-Diez, PARE, CANTV ---------

func detalles_2() -> void:
	_torre_de_david(Vector3(27.5, 0, 80))
	_reloj_ucv(Vector3(42, 0, -14))
	_teleferico()
	_cruz_diez(w.locs.helipuerto + Vector3(0, 0, 13))
	_senales_pare()
	_cabinas_cantv()
	_cola_en_puentes()


## El rascacielos inacabado: losas al aire, columnas, fachada a medias y luces de quienes viven ahí.
func _torre_de_david(cen: Vector3) -> void:
	var rng: RandomNumberGenerator = w.rng
	var hormigon = w._pbr("hormigon", 0.25, Color(0.62, 0.6, 0.56))
	var vidrio = w._mat(Color(0.05, 0.08, 0.12), 0.08, 0.7)
	var ladrillo = w._pbr("ladrillo", 0.5, Color(0.85, 0.6, 0.45))
	var lado := 20.0
	var pisos := 30
	var alto_piso := 3.2
	w.solido(cen + Vector3(0, 2.0, 0), Vector3(lado, 4.0, lado))
	var losa := BoxMesh.new()
	losa.size = Vector3(lado, 0.35, lado)
	var columna := BoxMesh.new()
	columna.size = Vector3(0.7, alto_piso, 0.7)
	var panel := BoxMesh.new()
	panel.size = Vector3(1.0, 1.0, 1.0)
	for p in pisos:
		var y := p * alto_piso
		_instancia("td_losa", losa, hormigon, Transform3D(Basis(), cen + Vector3(0, y + alto_piso, 0)))
		for cx in [-1.0, -0.33, 0.33, 1.0]:
			for cz in [-1.0, 1.0]:
				_instancia("td_col", columna, hormigon, Transform3D(Basis(), cen + Vector3(cx * (lado / 2 - 0.4), y + alto_piso / 2, cz * (lado / 2 - 0.4))))
				_instancia("td_col", columna, hormigon, Transform3D(Basis(), cen + Vector3(cz * (lado / 2 - 0.4), y + alto_piso / 2, cx * (lado / 2 - 0.4))))
		# Fachada de vidrio sólo en los pisos bajos; arriba, paredes de bloque a medio hacer.
		for cara in 4:
			var giro := cara * PI / 2
			var b := Basis(Vector3.UP, giro)
			for k in 5:
				var u := -lado / 2 + 2.0 + k * 4.0
				var pos := cen + b * Vector3(u, y + alto_piso / 2, lado / 2 - 0.1)
				if p < 9:
					_instancia("td_vidrio", panel, vidrio, Transform3D(b * Basis.from_scale(Vector3(3.8, alto_piso - 0.4, 0.08)), pos))
				elif rng.randf() < 0.35:
					_instancia("td_bloque", panel, ladrillo, Transform3D(b * Basis.from_scale(Vector3(3.8, alto_piso * rng.randf_range(0.4, 0.9), 0.15)), pos - Vector3(0, 0.4, 0)))
				if p >= 9 and rng.randf() < 0.12:
					w._instancia("ventana", Transform3D(b, pos + b * Vector3(0, 0, -0.4)))
	# Corona con el helipuerto que nunca se usó.
	w.caja(cen + Vector3(0, pisos * alto_piso + 2.5, 0), Vector3(12, 4, 12), hormigon, null, false)
	w.esfera(cen + Vector3(0, pisos * alto_piso + 5.0, 0), 0.6, w.M.rojo_luz, w)
	w.letrero("TORRE DE DAVID", cen + Vector3(0, 6, -lado / 2 - 0.4), PI, Color(0.95, 0.9, 0.8), null, 120)
	w.ocupado.append(Rect2(cen.x - lado / 2 - 1, cen.z - lado / 2 - 1, lado + 2, lado + 2))


## El Reloj de la Ciudad Universitaria (UCV).
func _reloj_ucv(base: Vector3) -> void:
	var hormigon = w._pbr("hormigon", 0.3, Color(0.85, 0.85, 0.82))
	w.caja(base + Vector3(0, 11, 0), Vector3(1.6, 22, 1.6), hormigon)
	for k in 6:
		w.caja(base + Vector3(0, 3 + k * 3, 0.81), Vector3(0.25, 2.0, 0.02), w.M.oscuro, w, false)
	var esfera_mat = w._emis(Color(0.95, 0.95, 0.85), 0.8)
	for cara in 4:
		var b := Basis(Vector3.UP, cara * PI / 2)
		var cara_reloj := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 0.75
		cil.bottom_radius = 0.75
		cil.height = 0.05
		cara_reloj.mesh = cil
		cara_reloj.material_override = esfera_mat
		cara_reloj.transform = Transform3D(b * Basis(Vector3.RIGHT, PI / 2), base + b * Vector3(0, 20.5, 0.83))
		w.add_child(cara_reloj)
		for aguja in [[0.5, 0.06, 0.6], [0.65, 0.04, 2.4]]:
			var a := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(aguja[1], aguja[0], 0.02)
			a.mesh = bm
			a.material_override = w.M.oscuro
			a.transform = Transform3D(b * Basis(Vector3.BACK, aguja[2]), base + b * Vector3(0, 20.5, 0.87) + b * (Basis(Vector3.BACK, aguja[2]) * Vector3(0, aguja[0] / 2, 0)))
			w.add_child(a)
	w.letrero("UCV", base + Vector3(0, 18.6, 0.83), 0.0, Color(0.2, 0.2, 0.25), null, 70)
	w.letrero("RELOJ DE LA UCV", base + Vector3(0, 1.2, 0.85), 0.0, Color(0.9, 0.9, 0.85), null, 40)


## Teleférico del Ávila: cable hasta la cumbre y cabinas rojas que suben y bajan.
func _teleferico() -> void:
	var abajo := Vector3(-70, 8, -112)
	var arriba := Vector3(-30, 205, -300)
	var cable := CylinderMesh.new()
	cable.top_radius = 1.0
	cable.bottom_radius = 1.0
	cable.height = 1.0
	cable.radial_segments = 4
	var negro := _sin_niebla(Color(0.02, 0.02, 0.02))
	for lado in [-1.5, 1.5]:
		var a := abajo + Vector3(lado, 0, 0)
		var b := arriba + Vector3(lado, 0, 0)
		var t := _segmento_t(a, b, 0.06)
		_instancia("tele_cable", cable, negro, t)
	# Torres intermedias.
	for k in [0.25, 0.5, 0.75]:
		var p := abajo.lerp(arriba, k)
		_instancia("tele_torre", cable, negro, _segmento_t(p - Vector3(0, 25, 0), p - Vector3(0, 0.5, 0), 0.4))
	var cabina_mat := _sin_niebla(Color(0.75, 0.08, 0.06), 0.15)
	var luz_mat := _sin_niebla(Color(1.0, 0.85, 0.5), 2.0)
	for k in 6:
		var cab := Node3D.new()
		w.add_child(cab)
		var caja := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.4, 2.0, 2.4)
		caja.mesh = bm
		caja.material_override = cabina_mat
		caja.position.y = -1.6
		cab.add_child(caja)
		var ventana := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(2.45, 0.6, 2.45)
		ventana.mesh = vm
		ventana.material_override = luz_mat
		ventana.position.y = -1.2
		cab.add_child(ventana)
		var lado := -1.5 if k % 2 == 0 else 1.5
		var desde := abajo + Vector3(lado, 0, 0)
		var hasta := arriba + Vector3(lado, 0, 0)
		var inicio := float(k) / 6.0
		var tw := cab.create_tween().set_loops()
		var ida := k % 2 == 0
		tw.tween_method(func(u: float): cab.position = desde.lerp(hasta, fmod(u + inicio, 1.0) if ida else 1.0 - fmod(u + inicio, 1.0)), 0.0, 1.0, 160.0)
	w.letrero("TELEFÉRICO WARAIRARREPANO", abajo + Vector3(0, 6, 10), 0.0, Color(1, 0.8, 0.4), null, 70)


## Piso de franjas de colores de Carlos Cruz-Diez frente a La Carlota.
func _cruz_diez(cen: Vector3) -> void:
	var colores := [Color(0.05, 0.05, 0.05), Color(0.95, 0.85, 0.15), Color(0.85, 0.15, 0.15), Color(0.1, 0.35, 0.8), Color(0.95, 0.95, 0.95)]
	var franja := BoxMesh.new()
	franja.size = Vector3(1, 1, 1)
	var x := -12.0
	var i := 0
	while x < 12.0:
		var col: Color = colores[i % colores.size()]
		_instancia("cruz_diez_%d" % (i % colores.size()), franja, w._mat(col, 0.6), Transform3D(Basis.from_scale(Vector3(0.28, 0.02, 7.0)), cen + Vector3(x, 0.06, 0)))
		x += 0.3
		i += 1 if w.rng.randf() < 0.8 else 2
	w.letrero("CROMOINTERFERENCIA — C. CRUZ-DIEZ", cen + Vector3(0, 0.5, 3.8), 0.0, Color(0.9, 0.9, 0.9), null, 34)


func _senales_pare() -> void:
	var rojo = w._emis(Color(0.75, 0.05, 0.05), 0.2)
	for cx in [-55.0, 0.0, 55.0]:
		for cz in [-55.0, 0.0]:
			for esquina in [Vector2(1, 1), Vector2(-1, -1)]:
				var p := Vector3(cx + esquina.x * 6.0, 0, cz + esquina.y * 6.0)
				if not w._libre(p, 0.4):
					continue
				w.caja(p + Vector3(0, 1.2, 0), Vector3(0.07, 2.4, 0.07), w.M.metal, w, false)
				var oct := MeshInstance3D.new()
				var cil := CylinderMesh.new()
				cil.top_radius = 0.38
				cil.bottom_radius = 0.38
				cil.height = 0.03
				cil.radial_segments = 8
				oct.mesh = cil
				oct.material_override = rojo
				var giro := 0.0 if esquina.y < 0 else PI
				oct.transform = Transform3D(Basis(Vector3.UP, giro) * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI / 8), p + Vector3(0, 2.45, 0))
				w.add_child(oct)
				var frente := Basis(Vector3.UP, giro) * Vector3(0, 0, 0.03)
				w.letrero("PARE", p + Vector3(0, 2.45, 0) + frente, giro, Color(1, 1, 1), null, 44)


func _cabinas_cantv() -> void:
	var azul = w._mat(Color(0.1, 0.3, 0.75), 0.4)
	for p in [Vector3(-7, 0, 9), Vector3(48, 0, -8), Vector3(-48, 0, 47), Vector3(8, 0, -48)]:
		if not w._libre(p, 0.6):
			continue
		w.caja(p + Vector3(0, 1.1, 0), Vector3(0.9, 2.2, 0.7), azul)
		w.caja(p + Vector3(0, 1.3, -0.36), Vector3(0.6, 0.9, 0.04), w.M.ventana_osc, w, false)
		w.letrero("CANTV", p + Vector3(0, 2.0, -0.37), PI, Color(1, 1, 1), null, 40)


## Carros abandonados en los puentes de la Fajardo, como en una cola que nunca avanzó.
func _cola_en_puentes() -> void:
	for c in [-55.0, 55.0]:
		for k in 2:
			var z: float = w.CANAL_Z - 3.0 + k * 5.5
			var x: float = c + (-2.2 if k == 0 else 2.0)
			w.coche(Vector3(x, 0, z), w.rng.randf_range(-0.2, 0.2) + (0.0 if k == 0 else PI), w.rng.randf() < 0.3)


# --- Modelos venezolanos de Sketchfab: Poliedro, BMP-3M, Miranda, cotorras, neveras -------

## Coloca un modelo escalado a una altura (o largo) concreta, apoyado en el suelo.
func modelo_a_medida(ruta: String, pos: Vector3, rot_y: float, medida: float, por_largo := false, colision := false) -> Node3D:
	if not ResourceLoader.exists(ruta):
		return null
	var n := Game.modelo(ruta)
	var a := Game.aabb_de(n)
	var ref := maxf(a.size.x, a.size.z) if por_largo else a.size.y
	var esc := medida / maxf(ref, 0.001)
	w.add_child(n)
	n.scale = Vector3.ONE * esc
	n.rotation.y = rot_y
	var c := Basis(Vector3.UP, rot_y) * Vector3(a.get_center().x, 0, a.get_center().z) * esc
	n.position = Vector3(pos.x - c.x, pos.y - a.position.y * esc, pos.z - c.z)
	if colision:
		if "avion" in ruta or "helicoptero" in ruta:
			# Aviones y helicópteros: colisión con su forma real. Una caja del tamaño de las alas dejaba
			# paredes invisibles donde se pegaba la sangre y rebotaban las balas, en el aire.
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).create_trimesh_collision()
		else:
			var girado := absf(sin(rot_y)) > 0.5
			var sx := (a.size.z if girado else a.size.x) * esc
			var sz := (a.size.x if girado else a.size.z) * esc
			w.solido(Vector3(pos.x, pos.y + a.size.y * esc / 2, pos.z), Vector3(sx, a.size.y * esc, sz))
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		w._lejania(mi, 140.0)
	return n


func modelos_venezolanos() -> void:
	var L: Dictionary = w.locs
	# El Poliedro de Caracas en su propia manzana.
	var pol := Vector3(-80, 0, -27.5)
	w.edificio_modelo("res://assets/caracas/poliedro.glb", pol, 36, 36, 16)
	w.letrero("EL POLIEDRO DE CARACAS", pol + Vector3(19, 4, 0), PI / 2, Color(0.9, 0.9, 0.85), null, 90)
	# Blindado BMP-3M de la FANB en La Carlota.
	modelo_a_medida("res://assets/caracas/bmp3m.glb", L.helipuerto + Vector3(-15, 0, 3), 0.4, 7.2, true, true)
	# Busto de Francisco de Miranda en Los Caobos.
	modelo_a_medida("res://assets/caracas/miranda.glb", Vector3(14, 0, -40), PI, 4.5, false, true)
	w.letrero("GENERALÍSIMO FRANCISCO DE MIRANDA", Vector3(14, 0.6, -38.4), 0.0, Color(0.9, 0.85, 0.6), null, 36)
	# Cotorras posadas en la plaza y en el parque.
	for p in [L.plaza + Vector3(-12, 2.4, 13), L.plaza + Vector3(6, 3.6, 2), Vector3(30, 1.6, -27.5), Vector3(-27.5, 4.6, 18.4)]:
		var ave := modelo_a_medida("res://assets/caracas/ave.glb", p, w.rng.randf() * TAU, 0.9)
		if ave != null:
			for ap in ave.find_children("*", "AnimationPlayer", true, false):
				var lista: PackedStringArray = ap.get_animation_list()
				if not lista.is_empty():
					ap.get_animation(lista[0]).loop_mode = Animation.LOOP_LINEAR
					ap.play(lista[0])
					ap.seek(w.rng.randf() * 2.0, true)


## Nevera de cervezas frente a algunos comercios.
func nevera(pos: Vector3, rot_y: float) -> void:
	modelo_a_medida("res://assets/caracas/nevera.glb", pos, rot_y, 1.9, false, true)



## Nube de moscas sobre la fruta podrida.
func _moscas(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 1.2
	p.preprocess = 1.2
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	p.gravity = Vector3.ZERO
	p.orbit_velocity_min = 0.5
	p.orbit_velocity_max = 1.2
	p.scale_amount_min = 0.012
	p.scale_amount_max = 0.02
	var q := SphereMesh.new()
	q.radius = 0.5
	q.height = 1.0
	q.radial_segments = 4
	q.rings = 2
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.02, 0.02)
	q.material = m
	p.mesh = q
	p.position = pos
	w.add_child(p)
