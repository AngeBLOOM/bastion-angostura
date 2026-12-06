extends RefCounted
## Utilería descargada (Sketchfab): muebles, objetos y animales que hacen reconocible cada lugar sin
## necesidad de letreros: el refugio de Petare, la comisaría, el hospital, la calle, la planta química,
## la Troncal 16 de Angostura y la base de Maracay. Todo se escala a su medida real (en metros).

const EfectosScript := preload("res://scripts/efectos.gd")
const Persona := preload("res://scripts/persona.gd")
const DIR := "res://assets/utileria/"
const OFICINA := "res://assets/utileria/oficina_90.glb"

var w: Node3D
var _paquetes := {}   # ruta -> nodo instanciado del paquete (para sacar piezas sueltas)


func _init(mundo: Node3D) -> void:
	w = mundo


func _existe(nombre: String) -> bool:
	return ResourceLoader.exists(DIR + nombre + ".glb")


## Pone un modelo de assets/utileria a su medida: alto en metros, o largo si por_largo.
func poner(nombre: String, pos: Vector3, rot_y := 0.0, medida := 1.0, por_largo := false, colision := false, padre: Node = null) -> Node3D:
	if not _existe(nombre):
		return null
	return colocar(Game.modelo(DIR + nombre + ".glb"), pos, rot_y, medida, por_largo, colision, padre)


## Para los animados (ventilador, gato, rata): la medida es la del lado más largo, sea cual sea.
func poner_max(nombre: String, pos: Vector3, rot_y: float, medida: float) -> Node3D:
	if not _existe(nombre):
		return null
	var n := Game.modelo(DIR + nombre + ".glb")
	var a := Game.aabb_de(n)
	return colocar(n, pos, rot_y, medida * a.size.y / maxf(maxf(a.size.x, a.size.y), a.size.z), false, false)


## Una pieza suelta de un paquete (p. ej. "Chair 1" del paquete de oficina).
func pieza(paquete: String, prefijo: String, pos: Vector3, rot_y := 0.0, medida := 1.0, por_largo := false, colision := false) -> Node3D:
	if not ResourceLoader.exists(paquete):
		return null
	if not _paquetes.has(paquete):
		var raiz: Node3D = load(paquete).instantiate()
		w.add_child(raiz)   # en el árbol para leer las transformaciones globales
		raiz.visible = false
		_paquetes[paquete] = raiz
	var raiz2: Node3D = _paquetes[paquete]
	for n in raiz2.find_children(prefijo + "*", "Node3D", true, false):
		if n.find_children("*", "MeshInstance3D", true, false).is_empty() and not n is MeshInstance3D:
			continue
		var rel: Transform3D = raiz2.global_transform.affine_inverse() * (n as Node3D).global_transform
		var copia: Node3D = n.duplicate()
		copia.transform = Transform3D(rel.basis, Vector3.ZERO)
		var envoltura := Node3D.new()
		envoltura.add_child(copia)
		return colocar(envoltura, pos, rot_y, medida, por_largo, colision)
	return null


func colocar(n: Node3D, pos: Vector3, rot_y: float, medida: float, por_largo: bool, colision: bool, padre: Node = null) -> Node3D:
	var a := Game.aabb_de(n)
	var ref := maxf(a.size.x, a.size.z) if por_largo else a.size.y
	var esc := medida / maxf(ref, 0.0001)
	(padre if padre != null else w).add_child(n)
	n.scale = Vector3.ONE * esc
	n.rotation.y = rot_y
	var c := Basis(Vector3.UP, rot_y) * Vector3(a.get_center().x, 0, a.get_center().z) * esc
	n.position = Vector3(pos.x - c.x, pos.y - a.position.y * esc, pos.z - c.z)
	if colision:
		var girado := absf(sin(rot_y)) > 0.5
		var sx := (a.size.z if girado else a.size.x) * esc
		var sz := (a.size.x if girado else a.size.z) * esc
		w.solido(Vector3(pos.x, pos.y + a.size.y * esc / 2, pos.z), Vector3(sx, a.size.y * esc, sz))
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		w._lejania(mi, 90.0)
		if a.size.y * esc < 0.6:
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Los que traen animación (vela, ventilador, gato, rata) la repiten sin parar.
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		var lista: PackedStringArray = (ap as AnimationPlayer).get_animation_list()
		if not lista.is_empty():
			var anim := lista[0]
			for l in lista:
				if "idle" in l.to_lower():
					anim = l
					break
			(ap as AnimationPlayer).get_animation(anim).loop_mode = Animation.LOOP_LINEAR
			(ap as AnimationPlayer).play(anim)
			(ap as AnimationPlayer).seek(randf() * 2.0, true)
	return n


## Escritorio de oficina pública: tablero de madera, patas de metal, cajonera y papeles encima.
## (El modelo descargado venía deformado: salía como una tabla de 4 m.)
func escritorio(pos: Vector3, rot_y: float) -> void:
	var c: Node3D = w.contenedor(pos, rot_y)
	var madera := StandardMaterial3D.new()
	madera.albedo_color = Color(0.42, 0.3, 0.2)
	madera.roughness = 0.7
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.25, 0.26, 0.27)
	metal.metallic = 0.6
	metal.roughness = 0.5
	w.caja(Vector3(0, 0.74, 0), Vector3(0.75, 0.04, 1.4), madera, c, false)
	for x in [-0.33, 0.33]:
		for z in [-0.65, 0.65]:
			w.caja(Vector3(x, 0.36, z), Vector3(0.04, 0.72, 0.04), metal, c, false)
	w.caja(Vector3(0, 0.38, 0.45), Vector3(0.65, 0.66, 0.42), metal, c, false)   # cajonera
	for k in 3:
		w.caja(Vector3(-0.33, 0.6 - k * 0.2, 0.45), Vector3(0.02, 0.02, 0.15), madera, c, false)   # tiradores
	var papel := StandardMaterial3D.new()
	papel.albedo_color = Color(0.9, 0.88, 0.82)
	for k in w.rng.randi_range(1, 3):
		w.caja(Vector3(w.rng.randf_range(-0.2, 0.2), 0.765 + k * 0.004, w.rng.randf_range(-0.5, 0.3)), Vector3(0.22, 0.004, 0.3), papel, c, false, w.rng.randf_range(-0.4, 0.4))
	w.solido(pos + Vector3(0, 0.38, 0), Vector3(0.75, 0.76, 1.4) if absf(sin(rot_y)) < 0.5 else Vector3(1.4, 0.76, 0.75))


func limpiar() -> void:
	for p in _paquetes.values():
		p.queue_free()
	_paquetes.clear()


# --- Caracas ------------------------------------------------------------------------

func caracas() -> void:
	_refugio()
	_refugio_color()
	_tienda()
	_comisaria()
	_hospital()
	_calle()
	_planta()
	_paredes_que_hablan()
	_tres_meses()
	_fachadas_vivas()
	_sobrevivientes_caracas()
	w.crear_pickup("cuerpo", "bate", Vector3(-22.6, 0.4, 10.6), "Bate")                 # a la salida del refugio
	w.crear_pickup("cuerpo", "palanca", Vector3(-19.5, 0.4, -19.5), "Palanca")          # en la comisaría
	w.crear_pickup("cuerpo", "hacha", Vector3(87.4, 0.4, -36.6), "Hacha de incendios")  # en el hospital
	w.crear_pickup("cuerpo", "bate", Vector3(30.0, 0.4, 12.0), "Bate")
	# La mesa de la casa de los Rangel, al fondo del callejón de Petare.
	if w.locs.has("nota"):
		escritorio(w.locs.nota - Vector3(0, 0.85, 0), 0.0)
		poner("vela", w.locs.nota + Vector3(0.2, 0.0, -0.4), 0.0, 0.16)
	w.vehiculo_conducible("moto", Vector3(80.0, 0, 84.0), PI, 25.0)
	# Una moto frente al refugio y un carro en la avenida: poca gasolina, solo para tramos cortos.
	w.vehiculo_conducible("moto", Vector3(-21.0, 0, 3.0), PI / 2, 30.0)
	w.vehiculo_conducible("corolla_ae92", Vector3(-8.0, 0, -2.5), -PI / 2, 25.0)
	w.vehiculo_conducible("hilux_2022", Vector3(62.0, 0, 2.5), PI / 2, 20.0)
	limpiar()


## El rancho de Petare donde empieza todo: sofá viejo, vela, ventilador, cama deshecha y el gato.
func _refugio() -> void:
	poner("sillon_viejo", Vector3(-28.8, 0, 11.4), PI, 2.0, true, true)
	poner("cama_desordenada", Vector3(-31.0, 0, 16.2), PI / 2, 2.1, true)
	poner("vela", Vector3(-25.45, 0.8, 16.25), 0.0, 0.16)
	poner("taza", Vector3(-24.6, 0.8, 16.7), 0.6, 0.1)
	poner("cigarro", Vector3(-25.0, 0.81, 16.85), 1.1, 0.09, true)
	poner("linterna", Vector3(-24.4, 0.8, 16.3), 2.0, 0.22, true)
	poner_max("ventilador", Vector3(-23.3, 0, 11.2), -0.7, 1.25)
	poner("lampara_colgante", Vector3(-27.5, 2.1, 14.0), 0.0, 1.0)
	poner_max("gato", Vector3(-23.6, 0, 13.5), 2.2, 0.45)
	w.luz(Vector3(-25.45, 1.2, 16.25), Color(1.0, 0.65, 0.3), 1.2, 6.0, null, true)   # la vela


## La comisaría: puertas reventadas, franja azul, ventanas con rejas, calabozos al fondo y la oficina.
## Edificio: centro (-27.5, 0, -24), 18 x 12 m, 4,5 m de alto; la puerta da al sur (z = -18).
func _comisaria() -> void:
	var M: Dictionary = w.M
	var azul := StandardMaterial3D.new()
	azul.albedo_color = Color(0.95, 0.95, 0.95)   # franja blanca sobre el azul marino
	azul.roughness = 0.6
	var reja := StandardMaterial3D.new()
	reja.albedo_color = Color(0.12, 0.12, 0.13)
	reja.metallic = 0.7
	reja.roughness = 0.45
	var vidrio := StandardMaterial3D.new()
	vidrio.albedo_color = Color(0.1, 0.13, 0.15, 0.55)
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidrio.metallic = 0.4
	vidrio.roughness = 0.1
	# Franja azul alrededor de la fachada y marco de la puerta.
	w.caja(Vector3(-27.5, 3.55, -17.83), Vector3(18.3, 0.45, 0.06), azul, w, false)
	for x in [-28.8, -26.2]:
		w.caja(Vector3(x, 1.3, -17.82), Vector3(0.2, 2.6, 0.12), reja, w, false)
	w.caja(Vector3(-27.5, 2.68, -17.82), Vector3(2.8, 0.18, 0.12), reja, w, false)
	# Dos hojas de puerta de vidrio y aluminio: una abierta hacia afuera, la otra arrancada y tirada.
	var hoja: Node3D = w.contenedor(Vector3(-28.7, 0, -17.85), -1.25)
	w.caja(Vector3(0.6, 1.28, 0), Vector3(1.15, 2.5, 0.05), vidrio, hoja, false)
	w.caja(Vector3(0.6, 1.28, 0), Vector3(1.2, 2.56, 0.04), reja, hoja, false).scale = Vector3(1, 1, 0.5)
	var tirada: Node3D = w.contenedor(Vector3(-25.4, 0.04, -15.6), 0.35)
	w.caja(Vector3(0, 0.03, 0), Vector3(1.2, 0.05, 2.5), vidrio, tirada, false)
	# Ventanas con rejas en las paredes laterales.
	for z in [-27.0, -21.0]:
		for x in [-36.67, -18.33]:
			w.caja(Vector3(x, 1.8, z), Vector3(0.05, 1.1, 1.6), M.ventana_osc, w, false)
			for k in 7:
				w.cilindro(Vector3(x, 1.8, z - 0.72 + k * 0.24), 0.025, 1.2, reja, w, false)
	# Calabozos al fondo: dos celdas con barrotes, banco y poceta.
	var z_reja := -27.3
	for celda in 2:
		var x0 := -31.6 + celda * 3.6
		for k in 15:
			var x := x0 + 0.12 + k * 0.24
			if k >= 11 and celda == 0:
				continue   # la puerta de la primera celda quedó abierta
			w.cilindro(Vector3(x, 1.3, z_reja), 0.03, 2.6, reja, w, false)
		w.caja(Vector3(x0 + 1.8, 2.62, z_reja), Vector3(3.6, 0.08, 0.08), reja, w, false)
		w.caja(Vector3(x0 + 1.8, 0.08, z_reja), Vector3(3.6, 0.08, 0.08), reja, w, false)
		w.solido(Vector3(x0 + (1.3 if celda == 0 else 1.8), 1.3, z_reja), Vector3(2.6 if celda == 0 else 3.6, 2.6, 0.12))
		w.caja(Vector3(x0 + 3.6, 1.3, -28.65), Vector3(0.15, 2.6, 2.7), M.hormigon)   # pared entre celdas
		w.caja(Vector3(x0 + 1.0, 0.25, -29.5), Vector3(1.8, 0.5, 0.6), M.hormigon)     # banco
		poner("poceta", Vector3(x0 + 2.9, 0, -29.4), PI, 0.75)
	# La reja abierta de la primera celda.
	w.caja(Vector3(-31.6, 1.3, -28.65), Vector3(0.15, 2.6, 2.7), M.hormigon)   # pared del primer calabozo
	var puerta: Node3D = w.contenedor(Vector3(-28.0, 0, z_reja), PI + 0.9)
	for k in 4:
		w.cilindro(Vector3(0.12 + k * 0.24, 1.3, 0), 0.03, 2.6, reja, puerta, false)
	w.caja(Vector3(0.48, 2.3, 0), Vector3(0.96, 0.06, 0.06), reja, puerta, false)
	w.caja(Vector3(0.48, 0.3, 0), Vector3(0.96, 0.06, 0.06), reja, puerta, false)
	# La oficina: escritorios con computadora y sillas, archivo, radio y basura.
	for d in [Vector3(-34.5, 0, -20.8), Vector3(-34.5, 0, -23.6), Vector3(-20.6, 0, -21.0)]:
		var r := PI / 2 if d.x < -30 else -PI / 2
		escritorio(d, r)
		w.poner("plastic_monobloc_chair_01", d + Vector3(0.9 if d.x < -30 else -0.9, 0, 0), r + PI)
	w.poner("vintage_radio_transceiver", Vector3(-34.6, 0.78, -23.0), PI / 2)
	poner("estante_acero", Vector3(-36.1, 0, -26.2), PI / 2, 1.8, false, true)
	poner("estante_acero", Vector3(-19.0, 0, -25.6), -PI / 2, 1.8, false, true)
	for p in [Vector3(-35.8, 0, -19.0), Vector3(-35.2, 0, -19.1), Vector3(-35.5, 0.42, -19.05), Vector3(-36.0, 0, -27.6)]:
		w.poner("cardboard_box_01", p, w.rng.randf_range(-0.3, 0.3))
	poner("impresora", Vector3(-23.4, 0, -29.3), PI, 1.2, false, true)
	w.poner("metal_trash_can", Vector3(-33.0, 0, -19.0), 0.0)
	for k in 2:
		poner("taquilla", Vector3(-21.8 + k * 1.55, 0, -29.6), PI, 2.0)
	for x in [-33.0, -27.5, -22.0]:
		poner("lampara_colgante", Vector3(x, 3.4, -24.0), 0.0, 1.0)
	w.luz(Vector3(-27.5, 3.6, -24.0), Color(0.9, 0.95, 1.0), 1.4, 14.0)
	_comisaria_color()


## Sala de operaciones al pie de la torre (8 x 7 m; p = esquina de la torre): escritorios con
## computadoras, sillas (una tirada), estantes, casilleros, pizarra de evacuación, mesa con el mapa de
## la base, la consola de radio sobre el mesón, lámpara, ventilador, cajas y papeles regados.
## Adentro (relativo a p): x 1..9, z -3.5 (frente, puerta en x 4.1..5.9) .. 3.5 (fondo).
func _oficina_torre(p: Vector3) -> void:
	var negro := _color(Color(0.06, 0.06, 0.07), 0.4)
	var pantalla := _color(Color(0.08, 0.16, 0.22), 0.2)
	pantalla.emission_enabled = true
	pantalla.emission = Color(0.1, 0.35, 0.5)
	pantalla.emission_energy_multiplier = 0.6
	var papel := _color(Color(0.9, 0.88, 0.82), 0.9)
	var blanco := _color(Color(0.93, 0.93, 0.9), 0.5)
	var rojo := _color(Color(0.75, 0.08, 0.06), 0.6)
	var mapa := _color(Color(0.78, 0.72, 0.55), 0.9)
	var metal := _color(Color(0.3, 0.31, 0.33), 0.5)
	# Dos escritorios contra la pared oeste, con computadora, y sus sillas.
	for z in [-0.6, 1.8]:
		var d := p + Vector3(1.6, 0, z)
		escritorio(d, 0.0)
		w.caja(d + Vector3(-0.15, 0.95, 0), Vector3(0.05, 0.32, 0.52), pantalla, null, false)       # monitor
		w.caja(d + Vector3(-0.2, 0.95, 0), Vector3(0.04, 0.36, 0.56), negro, null, false)           # marco
		w.caja(d + Vector3(-0.2, 0.8, 0), Vector3(0.12, 0.06, 0.12), negro, null, false)            # base
		w.caja(d + Vector3(0.15, 0.775, 0), Vector3(0.16, 0.02, 0.44), negro, null, false)          # teclado
		w.caja(d + Vector3(-0.25, 0.4, -0.45), Vector3(0.4, 0.45, 0.2), negro, null, false)         # CPU
	w.poner("plastic_monobloc_chair_01", p + Vector3(2.5, 0, -0.6), -PI / 2)
	var tirada: Node3D = w.poner("plastic_monobloc_chair_01", p + Vector3(2.9, 0.25, 2.3), 0.4)
	if tirada != null:
		tirada.rotation.z = PI / 2   # la tumbaron al salir corriendo
	poner_max("ventilador", p + Vector3(1.5, 0.76, 2.35), PI / 2, 0.4)
	# Estantes y casilleros.
	poner("estante_acero", p + Vector3(4.4, 0, 3.1), PI, 1.8, false, true)
	poner("estante_acero", p + Vector3(6.4, 0, 3.1), PI, 1.8, false, true)
	for k in 2:
		poner("taquilla", p + Vector3(8.5, 0, 0.2 + k * 0.8), -PI / 2, 2.0)
	# Pizarra de evacuación en la pared del fondo.
	w.caja(p + Vector3(2.4, 1.7, 3.36), Vector3(1.8, 1.0, 0.04), blanco, null, false)
	for k in 4:
		w.caja(p + Vector3(1.8 + k * 0.35, 1.55 + (k % 2) * 0.25, 3.33), Vector3(0.3, 0.025, 0.01), rojo, null, false, 0.0)
	var t: Label3D = w.letrero("EVACUACIÓN → HELIPUERTO", p + Vector3(2.4, 2.05, 3.32), PI, Color(0.1, 0.1, 0.15), null, 28, true)
	t.pixel_size = 0.0035
	# Mesa del centro con el mapa de la base.
	var mesa := p + Vector3(5.0, 0, 0.6)
	w.caja(mesa + Vector3(0, 0.74, 0), Vector3(1.8, 0.05, 1.0), _color(Color(0.4, 0.29, 0.19), 0.7))
	for x in [-0.8, 0.8]:
		for z in [-0.42, 0.42]:
			w.caja(mesa + Vector3(x, 0.36, z), Vector3(0.05, 0.72, 0.05), metal, null, false)
	w.caja(mesa + Vector3(0, 0.77, 0), Vector3(1.2, 0.005, 0.8), mapa, null, false, 0.15)
	w.caja(mesa + Vector3(0.2, 0.775, 0.1), Vector3(0.25, 0.006, 0.08), rojo, null, false, 0.6)   # marca en el mapa
	poner("taza", mesa + Vector3(-0.6, 0.77, 0.3), 0.0, 0.1)
	# La consola de radio sobre el mesón (la que hay que sintonizar), con micrófono.
	var meson := p + Vector3(7.2, 1.0, -2.6)
	w.poner("vintage_radio_transceiver", meson + Vector3(-0.6, 0, 0), PI)
	w.caja(meson + Vector3(0.6, 0.12, 0.05), Vector3(0.06, 0.24, 0.06), negro, null, false)
	w.caja(meson + Vector3(0.6, 0.02, 0.05), Vector3(0.14, 0.04, 0.14), negro, null, false)
	# Cajas, basura, papeles regados y la lámpara (con la luz que falla).
	for q in [Vector3(8.3, 0, 2.9), Vector3(7.7, 0, 3.0), Vector3(8.1, 0.42, 2.95)]:
		w.poner("cardboard_box_01", p + q, w.rng.randf_range(-0.3, 0.3))
	w.poner("metal_trash_can", p + Vector3(3.6, 0, -3.0), 0.0)
	for k in 14:
		var pq := p + Vector3(w.rng.randf_range(1.6, 8.4), 0.012 + k * 0.0005, w.rng.randf_range(-2.8, 2.8))
		w.caja(pq, Vector3(0.22, 0.003, 0.3), papel, null, false, w.rng.randf_range(0, PI))
	poner("lampara_colgante", p + Vector3(5.0, 3.6, 0.0), 0.0, 0.9)
	w.luz(p + Vector3(5.0, 3.4, 0.0), Color(1.0, 0.92, 0.8), 1.2, 9.0, null, true)


## Hospital: camas de verdad, estantería de acero y la ambulancia en la entrada.
func _hospital() -> void:
	# Edificio: x 72..88 (la puerta da al oeste, en x = 72), z -37.5..-17.5, 6 m de alto.
	# Dos semanas de caos: desordenado (sillas tiradas, papeles, sangre), pero limpio de color y con luz.
	var M: Dictionary = w.M
	var crema := _color(Color(0.93, 0.92, 0.87), 0.8)
	var verde := _color(Color(0.55, 0.78, 0.68), 0.7)
	var turquesa := _color(Color(0.1, 0.55, 0.6), 0.5)
	var azul := _color(Color(0.15, 0.35, 0.7), 0.5)
	var vidrio := _color(Color(0.55, 0.75, 0.8, 0.35), 0.05)
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidrio.metallic = 0.3
	var aluminio := _color(Color(0.72, 0.74, 0.76), 0.35)
	aluminio.metallic = 0.8
	var cortina := _color(Color(0.62, 0.8, 0.78), 0.9)
	cortina.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rojo := _color(Color(0.8, 0.1, 0.08), 0.5)
	var verde_guia := _color(Color(0.2, 0.7, 0.35), 0.6)
	# --- Fachada: franja azul, ventanas en fila y marquesina sobre la entrada.
	for z in [-37.66, -17.34]:
		w.caja(Vector3(80, 3.2, z), Vector3(16.3, 0.35, 0.04), azul, w, false)
		for x in [75.0, 79.0, 83.0, 86.5]:
			for y in [1.7, 4.4]:
				w.caja(Vector3(x, y, z), Vector3(1.8, 1.1, 0.05), M.ventana if w.rng.randf() < 0.3 else M.ventana_osc, w, false)
				w.caja(Vector3(x, y - 0.6, z), Vector3(1.9, 0.08, 0.1), aluminio, w, false)
	w.caja(Vector3(71.84, 3.2, -32.5), Vector3(0.04, 0.35, 7.5), azul, w, false)
	w.caja(Vector3(71.84, 3.2, -22.5), Vector3(0.04, 0.35, 7.5), azul, w, false)
	w.caja(Vector3(70.0, 3.3, -27.5), Vector3(3.6, 0.25, 6.0), crema, w, false)
	w.caja(Vector3(68.25, 3.1, -27.5), Vector3(0.1, 0.3, 6.0), rojo, w, false)
	for z in [-30.3, -24.7]:
		w.cilindro(Vector3(68.5, 1.6, z), 0.1, 3.2, aluminio, w)
	# --- Entrada: puertas corredizas de vidrio (una quedó abierta, la otra a medio cerrar).
	w.caja(Vector3(72.0, 1.3, -28.85), Vector3(0.05, 2.5, 1.2), vidrio, w, false)
	w.caja(Vector3(71.95, 1.3, -26.0), Vector3(0.05, 2.5, 1.2), vidrio, w, false)
	for z in [-29.45, -28.25, -26.6, -25.4]:
		w.caja(Vector3(71.97, 1.3, z), Vector3(0.07, 2.5, 0.06), aluminio, w, false)
	w.caja(Vector3(72.0, 2.62, -27.5), Vector3(0.12, 0.1, 2.6), aluminio, w, false)
	# --- Por dentro: zócalo verde con línea turquesa y la línea guía verde en el piso.
	var paredes := [[Vector3(80, 0.6, -37.33), Vector3(15.6, 1.2, 0.02)], [Vector3(80, 0.6, -17.67), Vector3(15.6, 1.2, 0.02)],
		[Vector3(87.83, 0.6, -27.5), Vector3(0.02, 1.2, 19.6)], [Vector3(72.17, 0.6, -33.2), Vector3(0.02, 1.2, 8.4)],
		[Vector3(72.17, 0.6, -21.8), Vector3(0.02, 1.2, 8.4)]]
	for pared in paredes:
		w.caja(pared[0], pared[1], verde, w, false)
		w.caja(pared[0] + Vector3(0, 0.65, 0), Vector3(pared[1].x, 0.08, pared[1].z), turquesa, w, false)
	w.caja(Vector3(80, 0.066, -27.5), Vector3(15.6, 0.01, 19.6), _color(Color(0.74, 0.76, 0.74), 0.35), w, false)   # piso de granito claro
	w.caja(Vector3(78.5, 0.075, -27.5), Vector3(11.0, 0.01, 0.12), verde_guia, w, false)
	w.caja(Vector3(84.0, 0.075, -24.0), Vector3(0.12, 0.01, 7.0), verde_guia, w, false)
	# --- Recepción: mostrador azul con tope blanco; sala de espera con sillas azules.
	w.caja(Vector3(76.5, 0.55, -20.4), Vector3(1.0, 1.1, 4.0), azul)
	w.caja(Vector3(76.4, 1.13, -20.4), Vector3(1.25, 0.06, 4.2), crema, w, false)
	w.poner("vintage_radio_transceiver", Vector3(76.5, 1.16, -19.4), 0.3)
	w.poner("metal_trash_can", Vector3(75.4, 0, -18.4), 0.0)
	for fila in 2:
		for k in 5:
			var p := Vector3(74.0 + fila * 1.6, 0, -35.8 + k * 0.62)
			if w.rng.randf() < 0.15:
				w.poner("plastic_monobloc_chair_01", p + Vector3(0.4, 0, 0.3), w.rng.randf() * TAU)   # silla tirada
				continue
			w.caja(p + Vector3(0, 0.45, 0), Vector3(0.5, 0.06, 0.5), azul, w, false)
			w.caja(p + Vector3(-0.24, 0.75, 0), Vector3(0.05, 0.6, 0.5), azul, w, false)
			w.caja(p + Vector3(0, 0.22, 0), Vector3(0.06, 0.44, 0.06), aluminio, w, false)
		w.solido(Vector3(74.0 + fila * 1.6, 0.45, -34.6), Vector3(0.6, 0.9, 3.1))
	# --- Sala de camas: cortinas en rieles, portasueros y monitores (algunos todavía encendidos).
	for k in 4:
		var z := -35.0 + k * 3.2
		poner("cama_hospital", Vector3(84.5, 0, z), PI / 2 + w.rng.randf_range(-0.08, 0.08), 2.1, true)
		if k < 3:
			var abierta: bool = w.rng.randf() < 0.5
			w.caja(Vector3(83.6 if abierta else 84.5, 1.25, z + 1.6), Vector3(0.6 if abierta else 2.2, 2.1, 0.02), cortina, w, false)
			w.caja(Vector3(84.5, 2.33, z + 1.6), Vector3(2.4, 0.04, 0.04), aluminio, w, false)
		w.cilindro(Vector3(86.0, 0.9, z - 0.6), 0.02, 1.8, aluminio, w, false)
		w.esfera(Vector3(86.0, 1.75, z - 0.6), 0.07, vidrio, w)
		if k % 2 == 0:
			w.caja(Vector3(86.1, 0.45, z + 0.6), Vector3(0.4, 0.9, 0.4), aluminio, w, false)
			w.caja(Vector3(86.1, 1.05, z + 0.6), Vector3(0.35, 0.28, 0.06), M.oscuro, w, false)
			w.caja(Vector3(86.06, 1.05, z + 0.6), Vector3(0.3, 0.22, 0.01), _emision(Color(0.1, 0.9, 0.4)), w, false)
	poner("estante_acero", Vector3(87.3, 0, -30.0), -PI / 2, 1.8, false, true)
	poner("termo", Vector3(87.0, 0.9, -19.9), 0.0, 0.25)
	# El desorden de la huida: papeles por el piso y una mancha de sangre junto a una cama.
	var papel := _color(Color(0.92, 0.9, 0.85), 0.9)
	for k in 12:
		w.caja(Vector3(w.rng.randf_range(73, 87), 0.074, w.rng.randf_range(-37, -18)), Vector3(0.21, 0.003, 0.3), papel, w, false, w.rng.randf() * TAU)
	_hospital_caos()
	w.caja(Vector3(80, 5.92, -27.5), Vector3(15.6, 0.02, 19.6), _color(Color(0.9, 0.9, 0.88), 0.9), w, false)   # plafón
	# Luces: el generador todavía alimenta casi todas las lámparas del techo.
	for z in [-34.0, -27.5, -21.0]:
		for x in [76.0, 84.0]:
			w.caja(Vector3(x, 5.85, z), Vector3(1.2, 0.06, 0.4), _emision(Color(0.95, 0.97, 1.0)) if w.rng.randf() < 0.8 else aluminio, w, false)
	w.luz(Vector3(84, 5.0, -27.5), Color(0.95, 0.98, 1.0), 2.2, 18.0)
	w.luz(Vector3(76, 5.0, -24.0), Color(0.95, 0.98, 1.0), 1.6, 14.0, null, true)
	poner("ambulancia", Vector3(66.5, 0, -41.5), 0.1, 5.8, true, true)


func _color(c: Color, rugosidad: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rugosidad
	return m


func _emision(c: Color) -> StandardMaterial3D:
	var m := _color(c, 0.5)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.6
	return m


## Basura, ratas y mesitas de cafetín en la calle.
func _calle() -> void:
	var bolsas := [Vector3(-34, 0, 9), Vector3(-21, 0, 9.5), Vector3(-36, 0, -17), Vector3(-19, 0, -17.5),
		Vector3(71, 0, -18), Vector3(66, 0, -36), Vector3(14, 0, 8), Vector3(41, 0, 8), Vector3(9, 0, 47),
		Vector3(46, 0, 47), Vector3(64, 0, 64), Vector3(-9, 0, -9), Vector3(-46, 0, -9)]
	for p in bolsas:
		for k in w.rng.randi_range(1, 3):
			poner("bolsa_basura", p + Vector3(w.rng.randf_range(-0.8, 0.8), 0, w.rng.randf_range(-0.8, 0.8)), w.rng.randf() * TAU, w.rng.randf_range(0.45, 0.65))
	for k in 5:
		var p: Vector3 = bolsas[k * 2]
		poner_max("rata", p + Vector3(w.rng.randf_range(1.0, 1.6), 0, w.rng.randf_range(-0.5, 0.5)), w.rng.randf() * TAU, 0.25)
	for p in [Vector3(12, 0, 11), Vector3(43, 0, 11)]:
		poner("mesas_cafe", p, w.rng.randf() * TAU, 1.7, true)
	poner_max("gato", Vector3(30, 0, 9), 0.8, 0.45)
	# Dos semanas de abandono: basura regada y manchas de sangre ya secas en las aceras.
	var libres: Array = w.puntos_libres
	if not libres.is_empty():
		for k in 22:
			var p: Vector3 = libres[w.rng.randi() % libres.size()]
			poner("bolsa_basura", p, w.rng.randf() * TAU, w.rng.randf_range(0.4, 0.6))
		for k in 14:
			var p: Vector3 = libres[w.rng.randi() % libres.size()]
			var m = EfectosScript.mancha(w, Vector3(p.x, 0.03, p.z), Vector3.UP, w.rng.randf_range(1.0, 2.2))
			if m != null and m.material_override is StandardMaterial3D:
				var seca: StandardMaterial3D = m.material_override.duplicate()
				seca.albedo_color = Color(0.22, 0.07, 0.04, 0.85)   # sangre vieja, casi marrón
				m.material_override = seca
	# Árboles grandes del parque Los Caobos.
	poner("arboles_parque", Vector3(20, 0, -40), 0.4, 12.0)


## Planta Química Guaire: barriles de colores y equipos industriales.
func _planta() -> void:
	if not w.locs.has("planta"):
		return
	var p: Vector3 = w.locs.planta
	# Puesto de seguridad de la planta: escritorio con lámpara donde quedaron los informes.
	var puesto: Vector3 = w.locs.informes - Vector3(0, 0.85, 0)
	escritorio(puesto, 0.0)
	w.caja(puesto + Vector3(0, 1.4, 1.2), Vector3(2.6, 2.8, 0.15), _color(Color(0.75, 0.75, 0.7), 0.8))
	w.caja(puesto + Vector3(1.3, 1.4, 0.3), Vector3(0.15, 2.8, 1.9), _color(Color(0.75, 0.75, 0.7), 0.8))
	w.caja(puesto + Vector3(0.1, 2.85, 0.4), Vector3(2.8, 0.1, 2.1), _color(Color(0.3, 0.32, 0.3), 0.6), null, false)
	w.luz(puesto + Vector3(0, 2.4, 0.2), Color(1.0, 0.9, 0.7), 1.2, 6.0, null, true)
	var b1 := poner("barriles", p + Vector3(6, 0, -6), 0.3, 6.0, true)
	if b1 != null:
		w.hacer_explosivo(b1, [90.0, 9.0, 1.6])
	poner("fabrica_utileria", p + Vector3(-6, 0, -8), 0.0, 6.0, true, true)


# --- Angostura: estación de servicio y abasto en la Troncal 16 --------------------------

func angostura() -> void:
	poner("gasolinera", Vector3(55, 0, -112), PI, 30.0, true, true)
	poner("abasto", Vector3(-55, 0, -110), PI, 18.0, true, true)
	for p in [Vector3(-40, 0, -95), Vector3(40, 0, -92)]:
		poner("bolsa_basura", p, w.rng.randf() * TAU, 0.55)
	poner_max("rata", Vector3(-39, 0, -94), 1.0, 0.25)
	if w.locs.has("puesto"):
		w.crear_pickup("cuerpo", "hacha", w.locs.puesto + Vector3(2.5, 0.4, 1.5), "Hacha")
		sobreviviente(w.locs.puesto + Vector3(-4.0, 0, 2.0), PI / 2, "Sargento Paz", [
			"SARGENTO PAZ: Este puesto es lo último que queda entre la plaga y Ciudad Bolívar.",
			"SARGENTO PAZ: Las cargas están listas. Cuando vuele ese puente, que Dios nos agarre confesados.",
		], "municion", "soldado")
		sobreviviente(w.locs.puesto + Vector3(-7.0, 0, -3.0), PI * 0.3, "Don Eusebio", [
			"DON EUSEBIO: Vengo de Apure arreando lo poquito que quedó del ganado. En el llano ya no queda nadie.",
			"DON EUSEBIO: Del otro lado del río todavía hay gente sana, mijo. Que no se le olvide por quién lo hace.",
		], "botiquin", "llanero")
	if w.locs.has("llegada"):
		w.vehiculo_conducible("moto", w.locs.llegada + Vector3(6, 0, 4), 0.0, 25.0)
	limpiar()


# --- Maracay: taller del Hangar 2 y depósito ------------------------------------------

func maracay() -> void:
	if w.locs.has("hangar2"):
		var h: Vector3 = w.locs.hangar2
		w.poner_alto("steel_frame_shelves_01", h + Vector3(8, 0, 13.4), 0.0, 2.0)   # contra el fondo (al pie de la escalera la tapaba)
		var b2 := poner("barriles", h + Vector3(-7, 0, -4), 0.0, 5.0, true)
		if b2 != null:
			w.hacer_explosivo(b2, [90.0, 9.0, 1.6])
		escritorio(h + Vector3(5, 0, 12), 0.0)
		w.poner("plastic_monobloc_chair_01", h + Vector3(5, 0, 10.9), PI)
	if w.locs.has("deposito"):
		var b3 := poner("barriles", w.locs.deposito + Vector3(15, 0, 4), 0.6, 5.0, true)
		if b3 != null:
			w.hacer_explosivo(b3, [90.0, 9.0, 1.6])
	if w.locs.has("helipuerto"):
		w.vehiculo_conducible("land_cruiser_76", w.locs.helipuerto + Vector3(-18, 0, 12), 0.3, 20.0)
	if w.locs.has("torre"):
		sobreviviente(w.locs.torre + Vector3(3.5, 0, 1.5), PI * 0.8, "Cabo Pérez", [
			"CABO PÉREZ: Me quedé para cubrir la retirada. Ya no queda nadie más en la base.",
			"CABO PÉREZ: Llévense estas balas. Y si llegan a Guayana, díganle a mi mamá que aguanté.",
		], "municion", "cabo_perez", Vector3.ZERO, true)
	if w.locs.has("registro"):
		_oficina_torre(w.locs.registro - Vector3(7.2, 1.0, -2.6))
	# Segundo piso de las oficinas de cada hangar ("MANTENIMIENTO", se sube por la escalera de afuera):
	# alguien guardó suministros ahí arriba. En el del Hangar 2 quedó el mecánico que los escondió (no es Wilmer).
	for cx in [-85.0, -55.0, -25.0]:
		var c := Vector3(cx, 0, 40)
		w.crear_pickup("municion", "", c + Vector3(-6.2, 3.5, 11.8), "Munición escondida")
		w.crear_pickup("botiquin", "", c + Vector3(-5.0, 3.5, 10.0), "Botiquín")
		poner("taquilla", c + Vector3(-7.6, 3.1, 13.6), PI / 2, 2.0)
	cadaver(Vector3(-55.0 - 7.3, 3.12, 40.0 + 10.3), 2.2, "worker", true)
	_base_tomada()
	if w.locs.has("hangar1"):
		w.crear_pickup("cuerpo", "palanca", w.locs.hangar1 + Vector3(0, 0.4, 6), "Palanca")
	if w.locs.has("torre"):
		w.crear_pickup("cuerpo", "hacha", w.locs.torre + Vector3(-2, 0.4, -1), "Hacha")
	limpiar()


# --- Escenarios reales: basura y ambulancia en Altamira ---------------------------------

func real() -> void:
	if w.locs.has("avenida"):
		poner("ambulancia", w.locs.avenida + Vector3(0, 0.05, 0), 2.9, 5.8, true, true)
	if w.locs.has("metro"):
		w.vehiculo_conducible("moto", w.locs.metro + Vector3(4, 0.2, -4), PI, 25.0)
	if w.locs.has("entrada"):
		w.vehiculo_conducible("siam_spirit", w.locs.entrada + Vector3(-4, 0.2, -3), PI / 2, 30.0)
	for clave in ["obelisco", "plataforma"]:
		if w.locs.has(clave):
			w.crear_pickup("cuerpo", "bate" if clave == "obelisco" else "palanca", w.locs[clave] + Vector3(2.0, 0.5, 2.0), "Arma cuerpo a cuerpo")
	# La Carlota: el Tte. Marcano espera en los helipuertos, junto a Halcón Uno.
	if w.nivel == "carlota" and w.locs.has("oeste"):
		sobreviviente(w.locs.oeste + Vector3(-4.0, 0, 3.0), PI / 2, "Tte. Marcano", [
			"TTE. MARCANO: Tráeme esa cisterna y nos vamos de aquí. Halcón Uno no vuela con el tanque vacío.",
		], "municion", "marcano")
	limpiar()



# --- Dos semanas de plaga: carteles de desaparecidos y pintas -------------------------

const DESAPARECIDOS := ["María José Pérez, 9 años", "Luis Alberto Rangel", "Carmen Rosa Díaz", "Yorgelis Méndez",
	"José Gregorio Blanco", "Daniela Contreras, 16 años", "Pedro Pablo Ochoa", "Ana Karina Salas",
	"Wilmer Aponte", "Génesis Rodríguez, 7 años", "Héctor Lugo", "Rosa Elena Pacheco"]
const VISTO := ["Visto en Petare, día 2", "Última vez en el Metro de La California", "Salió a buscar agua, día 5",
	"Trabajaba en el Hospital Universitario", "Vivía en Catia, cerca del Guaire", "Se perdió en Plaza Venezuela"]
const PINTAS := ["DÍA 14", "NO ENTREN — INFECTADOS", "AQUÍ HAY VIVOS", "EL GUAIRE NOS MATÓ", "NO TOMEN EL AGUA",
	"¿Y LA AYUDA?", "MAMÁ TE BUSCO — LUISA", "4 VIVOS  2 MORDIDOS", "DIOS NOS AGARRE CONFESADOS",
	"VAMOS AL SUR", "NO HAGAN RUIDO", "X", "AQUÍ NO HAY COMIDA", "SE LOS LLEVÓ EL VAPOR", "DÍA 9 — SEGUIMOS AQUÍ"]
const COLORES_PINTA := [Color(0.75, 0.05, 0.03), Color(0.05, 0.05, 0.05), Color(0.92, 0.92, 0.88), Color(0.95, 0.75, 0.1)]


func _paredes_que_hablan() -> void:
	var fachadas: Array = w.fachadas
	if fachadas.is_empty():
		return
	for k in 16:
		var f: Array = fachadas[w.rng.randi() % fachadas.size()]
		for n in w.rng.randi_range(1, 3):   # a veces varios juntos, como en los postes de verdad
			_cartel_desaparecido(_punto_en_fachada(f, w.rng.randf_range(1.3, 2.0)))
	var usadas := {}   # una pinta por pared (no se montan unas sobre otras)
	for k in 40:
		if usadas.size() >= 22:
			break
		var i: int = w.rng.randi() % fachadas.size()
		var lugar: Array = _punto_en_fachada(fachadas[i], w.rng.randf_range(0.9, 1.6))
		var clave: String = "%d|%.2f" % [i, lugar[1]]
		if usadas.has(clave):
			continue
		usadas[clave] = true
		_pinta(lugar)
	# El refugio y la comisaría también tienen lo suyo.
	_pinta([Vector3(-30.7, 1.75, 9.82), PI], "AQUÍ HAY VIVOS", Color(0.95, 0.95, 0.92), 0.0045)
	_pinta([Vector3(-32.6, 1.8, -17.8), 0.0], "NO HAY ARMAS", Color(0.95, 0.95, 0.92), 0.0045)


## Un punto sobre una de las 4 caras del edificio, pegado a la pared: [posición, giro].
func _punto_en_fachada(f: Array, altura: float) -> Array:
	var c: Vector3 = f[0]
	var ancho: float = f[1]
	var fondo: float = f[2]
	match w.rng.randi() % 4:
		0:
			return [c + Vector3(w.rng.randf_range(-ancho, ancho) * 0.4, altura, fondo / 2 + 0.03), 0.0]
		1:
			return [c + Vector3(w.rng.randf_range(-ancho, ancho) * 0.4, altura, -fondo / 2 - 0.03), PI]
		2:
			return [c + Vector3(ancho / 2 + 0.03, altura, w.rng.randf_range(-fondo, fondo) * 0.4), PI / 2]
	return [c + Vector3(-ancho / 2 - 0.03, altura, w.rng.randf_range(-fondo, fondo) * 0.4), -PI / 2]


## Hoja blanca con "SE BUSCA", la foto (un rectángulo oscuro), el nombre y dónde lo vieron.
func _cartel_desaparecido(lugar: Array) -> void:
	var raiz := Node3D.new()
	w.add_child(raiz)
	raiz.position = lugar[0] + Basis(Vector3.UP, lugar[1]) * Vector3(w.rng.randf_range(-0.4, 0.4), w.rng.randf_range(-0.2, 0.2), 0)
	raiz.rotation = Vector3(0, lugar[1], w.rng.randf_range(-0.12, 0.12))
	var hoja := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.6)
	hoja.mesh = q
	var papel := StandardMaterial3D.new()
	papel.albedo_color = Color(0.86, 0.84, 0.76) if w.rng.randf() < 0.7 else Color(0.95, 0.85, 0.5)
	papel.roughness = 0.95
	hoja.material_override = papel
	hoja.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(hoja)
	var foto := MeshInstance3D.new()
	var qf := QuadMesh.new()
	qf.size = Vector2(0.24, 0.22)
	foto.mesh = qf
	var gris := StandardMaterial3D.new()
	gris.albedo_color = Color(0.25, 0.24, 0.23)
	foto.material_override = gris
	foto.position = Vector3(0, 0.06, 0.002)
	raiz.add_child(foto)
	_texto_en(raiz, "SE BUSCA", Vector3(0, 0.24, 0.003), 0.0028, Color(0.6, 0.02, 0.02))
	_texto_en(raiz, DESAPARECIDOS[w.rng.randi() % DESAPARECIDOS.size()], Vector3(0, -0.1, 0.003), 0.0012, Color(0.05, 0.05, 0.05))
	_texto_en(raiz, VISTO[w.rng.randi() % VISTO.size()], Vector3(0, -0.17, 0.003), 0.0009, Color(0.15, 0.15, 0.15))
	_texto_en(raiz, "Llamar al 0412-...", Vector3(0, -0.24, 0.003), 0.0009, Color(0.15, 0.15, 0.15))


func _texto_en(padre: Node3D, texto: String, pos: Vector3, tam: float, color: Color) -> void:
	var l := Label3D.new()
	l.text = texto
	l.font_size = 64
	l.pixel_size = tam
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = pos
	padre.add_child(l)


## Pinta de spray: letras grandes, algo torcidas y medio corridas.
func _pinta(lugar: Array, texto := "", color := Color.BLACK, tam := 0.0) -> void:
	if texto == "":
		texto = PINTAS[w.rng.randi() % PINTAS.size()]
		color = COLORES_PINTA[w.rng.randi() % COLORES_PINTA.size()]
	var l := Label3D.new()
	l.text = texto
	l.font_size = 120
	l.pixel_size = tam if tam > 0.0 else w.rng.randf_range(0.0045, 0.0065)
	l.modulate = Color(color.r, color.g, color.b, 0.88)
	l.outline_size = 6
	l.outline_modulate = Color(color.r * 0.6, color.g * 0.6, color.b * 0.6, 0.5)
	l.shaded = true
	l.double_sided = false
	l.uppercase = true
	w.add_child(l)
	l.position = lugar[0]
	l.rotation = Vector3(0, lugar[1], w.rng.randf_range(-0.1, 0.1))



# --- Color de vida normal (solo van dos semanas de plaga) -----------------------------

## Pinta las paredes interiores de un cuarto rectangular: color de abajo hasta 1,1 m, franja y color de arriba.
## La pared con la puerta deja el hueco de 2,4 m en el centro.
func _pintar(x0: float, x1: float, z0: float, z1: float, alto: float, abajo: Color, franja: Color, arriba: Color,
		puerta: String, fuera := false) -> void:
	var m_abajo := _color(abajo, 0.75)
	var m_franja := _color(franja, 0.6)
	var m_arriba := _color(arriba, 0.85)
	var e := -0.165 if fuera else 0.17   # separación del eje de la pared (las paredes miden 0,3 m)
	var tramos := []   # [centro, tamaño] por pared
	for lado in ["n", "s", "e", "o"]:
		var largo := ((x1 - x0) if lado in ["n", "s"] else (z1 - z0)) + (0.33 if fuera else 0.0)
		var piezas := [[0.0, largo]]
		if lado == puerta:
			var resto := (largo - 2.4) / 2.0
			piezas = [[-(1.2 + resto / 2.0), resto], [1.2 + resto / 2.0, resto]]
		for p in piezas:
			var c: Vector3
			var t: Vector3
			match lado:
				"n":
					c = Vector3((x0 + x1) / 2 + p[0], 0, z0 + e)
					t = Vector3(p[1], 1, 0.02)
				"s":
					c = Vector3((x0 + x1) / 2 + p[0], 0, z1 - e)
					t = Vector3(p[1], 1, 0.02)
				"e":
					c = Vector3(x1 - e, 0, (z0 + z1) / 2 + p[0])
					t = Vector3(0.02, 1, p[1])
				_:
					c = Vector3(x0 + e, 0, (z0 + z1) / 2 + p[0])
					t = Vector3(0.02, 1, p[1])
			tramos.append([c, t])
	for tr in tramos:
		var c: Vector3 = tr[0]
		var t: Vector3 = tr[1]
		w.caja(c + Vector3(0, 0.55, 0), Vector3(t.x, 1.1, t.z), m_abajo, w, false)
		w.caja(c + Vector3(0, 1.14, 0), Vector3(t.x, 0.08, t.z), m_franja, w, false)
		w.caja(c + Vector3(0, 1.18 + (alto - 1.18) / 2, 0), Vector3(t.x, alto - 1.18 - 0.05, t.z), m_arriba, w, false)


## Piso de cerámica de un cuarto (un poco por encima del piso gris del edificio).
func _piso(x0: float, x1: float, z0: float, z1: float, color: Color) -> void:
	w.caja(Vector3((x0 + x1) / 2, 0.066, (z0 + z1) / 2), Vector3(x1 - x0 - 0.35, 0.01, z1 - z0 - 0.35), _color(color, 0.4), w, false)


## Cuadrito en la pared: marco y "foto" de un color.
func _cuadro(pos: Vector3, rot_y: float, tam: Vector2, color: Color) -> void:
	var c: Node3D = w.contenedor(pos, rot_y)
	w.caja(Vector3.ZERO, Vector3(tam.x + 0.06, tam.y + 0.06, 0.03), _color(Color(0.3, 0.2, 0.12), 0.6), c, false)
	w.caja(Vector3(0, 0, 0.017), Vector3(tam.x, tam.y, 0.005), _color(color, 0.5), c, false)


## El rancho de Petare por dentro: paredes pintadas, cerámica, nevera, cocina, TV, cuadros y la bandera.
## Cuarto: x -32.5..-22.5, z 10..18 (puerta al norte, z = 10), 3,2 m de alto.
func _refugio_color() -> void:
	_pintar(-32.5, -22.5, 10.0, 18.0, 3.2, Color(0.95, 0.6, 0.55), Color(0.95, 0.85, 0.3), Color(0.55, 0.82, 0.75), "n")
	_pintar(-32.5, -22.5, 10.0, 18.0, 3.2, Color(0.15, 0.4, 0.75), Color(0.95, 0.95, 0.92), Color(0.97, 0.78, 0.3), "n", true)
	_piso(-32.5, -22.5, 10.0, 18.0, Color(0.78, 0.55, 0.42))
	if w._cc != null:
		w._cc.nevera(Vector3(-22.95, 0, 14.6), -PI / 2)
	# Cocinita de dos hornillas con su bombona.
	w.caja(Vector3(-23.05, 0.45, 12.6), Vector3(0.6, 0.9, 0.6), _color(Color(0.92, 0.92, 0.9), 0.4))
	for z in [12.45, 12.75]:
		w.cilindro(Vector3(-23.05, 0.92, z), 0.09, 0.03, _color(Color(0.1, 0.1, 0.1), 0.6), w, false)
	w.poner("propane_tank", Vector3(-23.1, 0, 11.9), 0.4, 0.8)
	# TV vieja sobre un mueble, cuadros, calendario y la bandera.
	w.caja(Vector3(-32.05, 0.35, 13.2), Vector3(0.5, 0.7, 1.2), _color(Color(0.45, 0.3, 0.18), 0.6))
	w.caja(Vector3(-32.0, 0.95, 13.2), Vector3(0.45, 0.5, 0.65), _color(Color(0.08, 0.08, 0.09), 0.4), w, false)
	w.caja(Vector3(-31.76, 0.95, 13.2), Vector3(0.01, 0.38, 0.52), _color(Color(0.12, 0.16, 0.2), 0.1), w, false)
	_cuadro(Vector3(-27.0, 1.9, 17.8), PI, Vector2(0.35, 0.45), Color(0.6, 0.45, 0.35))
	_cuadro(Vector3(-26.2, 2.0, 17.8), PI, Vector2(0.3, 0.3), Color(0.35, 0.5, 0.65))
	_cuadro(Vector3(-24.0, 1.7, 17.8), PI, Vector2(0.3, 0.42), Color(0.95, 0.95, 0.9))   # calendario
	var bandera: Node3D = w.contenedor(Vector3(-29.5, 2.0, 17.8), PI)
	for f in 3:
		w.caja(Vector3(0, 0.2 - f * 0.2, 0), Vector3(0.9, 0.2, 0.01),
			_color([Color(0.95, 0.8, 0.1), Color(0.1, 0.25, 0.65), Color(0.8, 0.1, 0.1)][f], 0.7), bandera, false)
	# Mantel de flores en la mesa y una cortina en la puerta.
	w.caja(Vector3(-25.0, 0.815, 16.5), Vector3(1.7, 0.01, 1.0), _color(Color(0.9, 0.4, 0.5), 0.8), w, false)
	var tela := _color(Color(0.95, 0.75, 0.3), 0.9)
	tela.cull_mode = BaseMaterial3D.CULL_DISABLED
	w.caja(Vector3(-28.3, 1.4, 10.2), Vector3(0.8, 2.2, 0.01), tela, w, false)


## La tienda de la estación de servicio: abasto con estantes llenos (a medio saquear), nevera de refrescos y caja.
## Cuarto: x 85..95, z 88..96 (puerta al norte, z = 88), 3,5 m de alto.
func _tienda() -> void:
	_pintar(85.0, 95.0, 88.0, 96.0, 3.5, Color(0.85, 0.15, 0.12), Color(0.98, 0.85, 0.2), Color(0.96, 0.95, 0.92), "n")
	_piso(85.0, 95.0, 88.0, 96.0, Color(0.85, 0.85, 0.82))
	var colores := [Color(0.9, 0.2, 0.15), Color(0.15, 0.4, 0.85), Color(0.95, 0.8, 0.15), Color(0.2, 0.7, 0.3),
		Color(0.95, 0.5, 0.1), Color(0.9, 0.9, 0.9), Color(0.55, 0.25, 0.6)]
	var mats: Array = []
	for c in colores:
		mats.append(_color(c, 0.5))
	# Productos en los dos estantes que ya había (frente al fondo) y en una góndola al centro.
	for e in [[Vector3(93.5, 0, 94.5), 2.5], [Vector3(86.5, 0, 94.5), 2.5], [Vector3(90.0, 0, 92.0), 3.0]]:
		var p: Vector3 = e[0]
		var largo: float = e[1]
		if p.z < 94.0:
			w.caja(p + Vector3(0, 0.6, 0), Vector3(largo, 1.2, 0.6), _color(Color(0.75, 0.75, 0.78), 0.5))
		for nivel in 3:
			var x := -largo / 2 + 0.15
			while x < largo / 2 - 0.1:
				if w.rng.randf() < 0.65:   # huecos: la gente se llevó lo que pudo
					var alto: float = w.rng.randf_range(0.15, 0.32)
					w.caja(p + Vector3(x, 0.42 + nivel * 0.4 + alto / 2, w.rng.randf_range(-0.12, 0.12)),
						Vector3(0.16, alto, 0.12), mats[w.rng.randi() % mats.size()], w, false)
				x += 0.2
	# Nevera de refrescos con luz.
	w.caja(Vector3(94.55, 1.0, 90.5), Vector3(0.7, 2.0, 1.6), _color(Color(0.1, 0.3, 0.75), 0.4))
	w.caja(Vector3(94.18, 1.05, 90.5), Vector3(0.02, 1.7, 1.4), _emision(Color(0.75, 0.9, 1.0)), w, false)
	for k in 12:
		w.cilindro(Vector3(94.25, 0.45 + (k / 4) * 0.5, 89.95 + (k % 4) * 0.36), 0.04, 0.13, mats[k % mats.size()], w, false)
	# Caja registradora en el mostrador y cosas tiradas en el piso.
	w.caja(Vector3(86.0, 0.5, 89.5), Vector3(1.2, 1.0, 0.6), _color(Color(0.85, 0.15, 0.12), 0.5))
	w.caja(Vector3(86.0, 1.1, 89.5), Vector3(0.35, 0.2, 0.3), _color(Color(0.15, 0.15, 0.15), 0.4), w, false)
	for k in 10:
		w.caja(Vector3(w.rng.randf_range(86, 94), 0.13, w.rng.randf_range(89, 95)), Vector3(0.16, 0.12, 0.25),
			mats[w.rng.randi() % mats.size()], w, false, w.rng.randf() * TAU)
	w.luz(Vector3(90, 3.1, 92), Color(1.0, 0.98, 0.92), 1.6, 9.0, null, true)


## Comisaría con su color: blanco arriba, azul abajo, piso claro, y el armero con su estante de fusiles.
func _comisaria_color() -> void:
	var marino := Color(0.06, 0.1, 0.26)
	_pintar(-36.5, -18.5, -30.0, -18.0, 4.5, marino, Color(0.95, 0.95, 0.95), marino, "s", true)
	_pintar(-36.5, -18.5, -30.0, -18.0, 4.5, Color(0.12, 0.25, 0.55), Color(0.95, 0.8, 0.15), Color(0.92, 0.92, 0.9), "s")
	_piso(-36.5, -18.5, -30.0, -18.0, Color(0.72, 0.72, 0.7))
	w.caja(Vector3(-27.5, 4.42, -24.0), Vector3(17.6, 0.02, 11.6), _color(Color(0.9, 0.9, 0.88), 0.9), w, false)   # plafón
	# Armero: tablero verde con fusiles colgados, cajas de munición y caja militar.
	var verde := _color(Color(0.2, 0.32, 0.2), 0.7)
	var negro := _color(Color(0.08, 0.08, 0.08), 0.45)
	var madera := _color(Color(0.4, 0.25, 0.12), 0.6)
	w.caja(Vector3(-18.8, 1.6, -28.3), Vector3(0.05, 1.6, 2.4), verde, w, false)
	for k in 5:
		var z := -29.3 + k * 0.5
		if k == 2:
			continue   # el fusil que falta es el que te toca agarrar
		var fusil: Node3D = w.contenedor(Vector3(-18.86, 1.6, z), 0.0)
		w.caja(Vector3(0, 0.25, 0), Vector3(0.04, 0.75, 0.06), negro, fusil, false)
		w.caja(Vector3(0, -0.28, 0), Vector3(0.05, 0.3, 0.09), madera, fusil, false)
		w.caja(Vector3(0, 0.0, 0.04), Vector3(0.04, 0.14, 0.05), negro, fusil, false)
	for k in 3:
		w.poner("ammo_box", Vector3(-22.6 + k * 0.32, 0.8, -27.1), w.rng.randf_range(-0.3, 0.3))
	w.poner("wooden_military_crate", Vector3(-19.6, 0, -22.8), PI / 2)



## El hospital después de la huida: sangre en el piso, las camas y las paredes, un rastro hasta la puerta,
## camillas movidas, portasueros y sillas tiradas, vidrios rotos y cajas de medicinas regadas.
func _hospital_caos() -> void:
	# Charcos grandes junto a las camas y en la sala de espera.
	for p in [Vector3(83.0, 0.08, -28.6), Vector3(82.4, 0.08, -34.2), Vector3(77.5, 0.08, -31.0), Vector3(74.8, 0.08, -22.5)]:
		EfectosScript.mancha(w, p, Vector3.UP, w.rng.randf_range(1.2, 2.0), 0.0, true)
	# Rastro de alguien arrastrado desde una cama hasta la puerta.
	var desde := Vector3(83.2, 0.08, -31.8)
	var hasta := Vector3(72.6, 0.08, -27.8)
	for k in 9:
		var p := desde.lerp(hasta, k / 8.0) + Vector3(w.rng.randf_range(-0.2, 0.2), 0, w.rng.randf_range(-0.2, 0.2))
		EfectosScript.mancha(w, p, Vector3.UP, w.rng.randf_range(0.5, 0.8), 0.0, true)
	# Sangre sobre las camas y salpicada en las paredes.
	for z in [-35.0, -28.6]:
		EfectosScript.mancha(w, Vector3(84.5, 0.75, z), Vector3.UP, 0.7, 0.0, true)
	for p in [[Vector3(87.82, 1.2, -33.5), Vector3.LEFT], [Vector3(87.82, 1.6, -26.0), Vector3.LEFT],
			[Vector3(80.0, 1.1, -37.32), Vector3.BACK], [Vector3(76.0, 1.4, -17.68), Vector3.FORWARD],
			[Vector3(72.18, 1.0, -31.5), Vector3.RIGHT]]:
		EfectosScript.mancha(w, p[0], p[1], w.rng.randf_range(0.6, 1.1), 0.0, true)
	# Manos ensangrentadas en la puerta de vidrio y junto a ella.
	for k in 3:
		EfectosScript.mancha(w, Vector3(72.25, 1.1 + k * 0.25, -29.4 + k * 0.15), Vector3.RIGHT, 0.22, 0.0, true)
	# Portasueros y sillas de ruedas volcadas, una camilla atravesada.
	var aluminio := _color(Color(0.72, 0.74, 0.76), 0.35)
	aluminio.metallic = 0.8
	for p in [Vector3(80.5, 0.06, -33.0), Vector3(78.0, 0.06, -26.0)]:
		var c: Node3D = w.contenedor(p, w.rng.randf() * TAU)
		var palo = w.cilindro(Vector3(0, 0, 0), 0.02, 1.8, aluminio, c, false)
		palo.rotation.z = PI / 2
	var silla: Node3D = w.poner("wheelchair_01", Vector3(79.0, 0.0, -35.5), 1.2)
	if silla != null:
		silla.rotation.z = PI / 2.2
		silla.position.y += 0.35
	poner("cama_hospital", Vector3(79.2, 0, -29.0), 0.9, 2.1, true)
	# Cajas de medicinas y botiquines vacíos regados, y vidrios rotos en la entrada.
	for k in 6:
		var m: Node3D = w.poner("medical_box", Vector3(w.rng.randf_range(80, 87), 0.07, w.rng.randf_range(-37, -19)), w.rng.randf() * TAU, 0.8)
		if m != null and k % 2 == 0:
			m.rotation.z = PI / 2
	var vidrio := _color(Color(0.7, 0.85, 0.9, 0.5), 0.05)
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 14:
		w.caja(Vector3(w.rng.randf_range(70.5, 73.5), 0.075, w.rng.randf_range(-29.5, -25.5)), Vector3(w.rng.randf_range(0.08, 0.25), 0.01, w.rng.randf_range(0.06, 0.2)),
			vidrio, w, false, w.rng.randf() * TAU)
	# Una cortina arrancada en el piso y un par de sillas de espera tiradas.
	var cortina := _color(Color(0.62, 0.8, 0.78), 0.9)
	cortina.cull_mode = BaseMaterial3D.CULL_DISABLED
	w.caja(Vector3(82.2, 0.08, -24.8), Vector3(1.6, 0.02, 1.1), cortina, w, false, 0.4)
	for p in [Vector3(76.4, 0, -29.2), Vector3(75.2, 0, -27.0)]:
		var s: Node3D = w.poner("plastic_monobloc_chair_01", p, w.rng.randf() * TAU)
		if s != null:
			s.rotation.x = PI / 2
			s.position.y += 0.25



# --- Tres meses de abandono: monte, humedad en las fachadas, hojas secas y polvo -------

func _tres_meses() -> void:
	var libres: Array = w.puntos_libres
	if libres.is_empty():
		return
	# Monte: matas de hierba en las aceras y al pie de las paredes (un solo MultiMesh: no pesa).
	var matas: Array[Transform3D] = []
	for k in 520:
		var p: Vector3 = libres[w.rng.randi() % libres.size()]
		p += Vector3(w.rng.randf_range(-1.5, 1.5), 0, w.rng.randf_range(-1.5, 1.5))
		if _bajo_techo(p):
			continue
		var esc: float = w.rng.randf_range(0.6, 1.5)
		matas.append(Transform3D(Basis(Vector3.UP, w.rng.randf() * TAU).scaled(Vector3(esc, esc * w.rng.randf_range(0.8, 1.4), esc)), p))
	for f in w.fachadas:   # y pegadas a las paredes, donde se junta la tierra
		for k in 3:
			var lugar := _punto_en_fachada(f, 0.0)
			var esc2: float = w.rng.randf_range(0.8, 1.6)
			matas.append(Transform3D(Basis(Vector3.UP, w.rng.randf() * TAU).scaled(Vector3.ONE * esc2), lugar[0]))
	_multimesh(_malla_mata(), matas, 70.0)
	# Hojas secas y papeles en el piso.
	var hojas: Array[Transform3D] = []
	for k in 650:
		var p: Vector3 = libres[w.rng.randi() % libres.size()]
		p += Vector3(w.rng.randf_range(-2, 2), 0.06, w.rng.randf_range(-2, 2))
		if _bajo_techo(p):
			continue
		hojas.append(Transform3D(Basis(Vector3.UP, w.rng.randf() * TAU).scaled(Vector3.ONE * w.rng.randf_range(0.7, 1.4)), p))
	_multimesh(_malla_hojas(), hojas, 45.0)
	# Humedad y mugre chorreando por las fachadas.
	for k in 45:
		var f: Array = w.fachadas[w.rng.randi() % w.fachadas.size()]
		var alto: float = f[3]
		var lugar := _punto_en_fachada(f, 0.0)
		var largo: float = w.rng.randf_range(alto * 0.4, alto * 0.9)
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(w.rng.randf_range(1.2, 3.5), largo)
		q.mesh = qm
		q.material_override = _material_chorreado()
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.add_child(q)
		var dentro := Basis(Vector3.UP, lugar[1]) * Vector3(0, 0, 0.012)
		q.position = lugar[0] + Vector3(0, alto - largo / 2.0, 0) + dentro
		q.rotation.y = lugar[1]
		w._lejania(q, 90.0)


## Dentro de los edificios por los que se entra (refugio, comisaría, hospital, tienda) no crece monte.
const INTERIORES := [Rect2(-33.0, 9.5, 11.0, 9.0), Rect2(-37.0, -30.5, 19.0, 13.0), Rect2(71.5, -38.0, 17.0, 21.0),
	Rect2(84.5, 87.5, 11.0, 9.0), Rect2(67.5, -92.5, 33.0, 25.0), Rect2(-25.0, 67.0, 19.0, 26.0)]   # Farmadetodo y MacArepa


func _bajo_techo(p: Vector3) -> bool:
	for r in INTERIORES:
		if r.has_point(Vector2(p.x, p.z)):
			return true
	return false


func _multimesh(malla: Mesh, lista: Array[Transform3D], distancia: float) -> void:
	# En trozos de ~60 m para que la distancia de dibujo funcione por zonas.
	var grupos := {}
	for t in lista:
		var k := Vector2i(floori(t.origin.x / 60.0), floori(t.origin.z / 60.0))
		if not grupos.has(k):
			grupos[k] = []
		grupos[k].append(t)
	for k in grupos:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malla
		var arr: Array = grupos[k]
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = distancia
		w.add_child(mmi)


## Mata de hierba: tres láminas cruzadas con hojitas recortadas (verde que se va secando).
func _malla_mata() -> Mesh:
	var img := Image.create(32, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for b in 9:
		var x0 := rng.randf_range(3, 29)
		var alto := rng.randi_range(18, 46)
		var curva := rng.randf_range(-6, 6)
		var tono := Color(0.25, 0.38, 0.12).lerp(Color(0.55, 0.5, 0.22), rng.randf())
		for py in alto:
			var t := float(py) / alto
			var x := int(x0 + curva * t * t)
			var ancho := int(lerpf(2.0, 0.0, t))
			for dx in range(-ancho, ancho + 1):
				var px := clampi(x + dx, 0, 31)
				img.set_pixel(px, 47 - py, tono.darkened(0.25 * (1.0 - t)))
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	for k in 3:
		var a := k * PI / 3.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.22
		var arriba := Vector3(0, 0.4, 0)
		var v := [-d, d, d + arriba, -d + arriba]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.add_vertex(v[i])
	return st.commit()


## Hojas secas y papelitos: cuadritos planos de colores marrones y blancos.
func _malla_hojas() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for k in 6:
		var c := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		var tam := rng.randf_range(0.05, 0.12)
		var col: Color = [Color(0.35, 0.22, 0.1), Color(0.45, 0.32, 0.12), Color(0.25, 0.2, 0.12), Color(0.85, 0.83, 0.78)][k % 4]
		var a := rng.randf() * TAU
		var x := Vector3(cos(a), 0, sin(a)) * tam
		var z := Vector3(-sin(a), 0, cos(a)) * tam * 0.6
		var v := [c - x - z, c + x - z, c + x + z, c - x + z]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.set_normal(Vector3.UP)
			st.add_vertex(v[i])
	return st.commit()


static var _mat_chorreado: StandardMaterial3D


## Mancha de humedad: oscura arriba y que se desvanece hacia abajo en chorretones.
func _material_chorreado() -> StandardMaterial3D:
	if _mat_chorreado != null:
		return _mat_chorreado
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var largos: Array = []
	for x in 64:
		largos.append(rng.randf_range(0.35, 1.0))
	for py in 128:
		var t := float(py) / 127.0   # 0 arriba, 1 abajo
		for px in 64:
			var borde := clampf(minf(px, 63 - px) / 14.0, 0.0, 1.0)
			var a := clampf(1.0 - t / largos[px], 0.0, 1.0) * borde * 0.55
			img.set_pixel(px, py, Color(0.12, 0.1, 0.07, a))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	_mat_chorreado = m
	return m



# --- Fachadas caraqueñas: aires acondicionados, tanques en el techo, parabólicas y rejas ---

func _fachadas_vivas() -> void:
	var tanques: Array[Transform3D] = []
	var parabolicas: Array[Transform3D] = []
	var rejas: Array[Transform3D] = []
	for f in w.fachadas:
		var c: Vector3 = f[0]
		var ancho: float = f[1]
		var fondo: float = f[2]
		var alto: float = f[3]
		# Tanque de agua azul en la azotea (casi todos los edificios tienen uno).
		if w.rng.randf() < 0.75:
			var t := c + Vector3(w.rng.randf_range(-ancho, ancho) * 0.3, alto + 0.5, w.rng.randf_range(-fondo, fondo) * 0.3)
			tanques.append(Transform3D(Basis.IDENTITY, t + Vector3(0, 0.6, 0)))
		# Parabólicas en la azotea, apuntando al cielo del sur.
		for k in w.rng.randi_range(0, 3):
			var p := c + Vector3(w.rng.randf_range(-ancho, ancho) * 0.4, alto + 0.55, w.rng.randf_range(-fondo, fondo) * 0.4)
			parabolicas.append(Transform3D(Basis(Vector3.RIGHT, -0.9).rotated(Vector3.UP, w.rng.randf_range(2.6, 3.6)), p))
		# Aires acondicionados colgando de las ventanas, uno por piso más o menos.
		var pisos := int(alto / 2.8)
		for k in mini(pisos, 5):
			if w.rng.randf() < 0.55:
				var lugar := _punto_en_fachada(f, 1.9 + k * 2.8)
				var afuera := Basis(Vector3.UP, lugar[1]) * Vector3(0, 0, 0.32)
				w.poner("exterior_aircon_unit", lugar[0] + afuera - Vector3(0, 0.3, 0), lugar[1], 0.75)
		# Rejas en las ventanas de planta baja.
		for k in 2:
			var lugar := _punto_en_fachada(f, 1.5)
			var b := Basis(Vector3.UP, lugar[1])
			for i in 7:
				var x := -0.6 + i * 0.2
				rejas.append(Transform3D(b, lugar[0] + b * Vector3(x, 0, 0.07)))
	var tanque := CylinderMesh.new()
	tanque.top_radius = 0.55
	tanque.bottom_radius = 0.6
	tanque.height = 1.2
	tanque.radial_segments = 10
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.12, 0.3, 0.62)
	mt.roughness = 0.6
	tanque.material = mt
	_multimesh(tanque, tanques, 140.0)
	var plato := CylinderMesh.new()
	plato.top_radius = 0.35
	plato.bottom_radius = 0.05
	plato.height = 0.12
	plato.radial_segments = 10
	var mp := StandardMaterial3D.new()
	mp.albedo_color = Color(0.82, 0.82, 0.8)
	mp.roughness = 0.5
	plato.material = mp
	_multimesh(plato, parabolicas, 90.0)
	var barra := BoxMesh.new()
	barra.size = Vector3(0.025, 1.2, 0.025)
	var mr := StandardMaterial3D.new()
	mr.albedo_color = Color(0.12, 0.12, 0.12)
	mr.metallic = 0.6
	mr.roughness = 0.5
	barra.material = mr
	_multimesh(barra, rejas, 60.0)



## Una persona que sigue viva (modelo animado de assets/personas): mira al jugador, saluda, algunas
## caminan de un lado a otro. Se le habla con [E], cuenta algo y deja munición o un botiquín.
func sobreviviente(pos: Vector3, rot_y: float, nombre: String, lineas: Array, premio: String,
		modelo := "casual_2", ronda := Vector3.ZERO, armado := false) -> void:
	var c: CharacterBody3D
	if armado and ResourceLoader.exists(Persona.ruta(modelo)):
		# Rodeado de zombis no saluda: defiende su puesto a tiros (tirador.gd) y se le puede hablar igual.
		c = preload("res://scripts/tirador.gd").new()
		c.modelo = modelo
		c.vida = 450.0   # aguanta: es quien te da las balas
		c.rotation.y = rot_y
		w.add_child(c)
		c.global_position = pos + Vector3(0, 0.15, 0)
	elif ResourceLoader.exists(Persona.ruta(modelo)):
		c = preload("res://scripts/civil.gd").new()
		c.nombre = nombre
		c.modelo = modelo
		c.ronda = ronda
		c.rotation.y = rot_y
		w.add_child(c)
		c.global_position = pos + Vector3(0, 0.15, 0)
	elif poner("sobreviviente", pos, rot_y, 1.75, false, true) == null:
		return
	var it: Area3D = preload("res://scripts/interactable.gd").new()
	it.texto = "hablar con " + nombre
	it.duracion = 0.3
	it.tam = Vector3(1.6, 2.0, 1.6)
	if c != null:
		c.add_child(it)   # se mueve con la persona
	else:
		w.add_child(it)
		it.global_position = pos
	# Lo que ofrece queda a la vista y ordenado: cajas de munición o botiquines apilados sobre una caja militar.
	var pila := _pila_premio(pos + Basis(Vector3.UP, rot_y) * Vector3(1.1, 0, 0.35), rot_y, premio) if ronda == Vector3.ZERO else null
	var dado := [false]
	it.activado.connect(func():
		if c != null and c.has_method("gesto"):
			c.gesto()
		if not (c != null and "muerto" in c and c.muerto):   # si lo mataron, solo quedan sus cosas
			Game.hud.dialogo(lineas)
		if dado[0]:
			return   # ya te dio lo que tenía
		dado[0] = true
		if pila != null and is_instance_valid(pila):
			pila.queue_free()
		Sfx.play("recoger", 0.0, 0.8)
		var j := Game.player
		if premio == "municion":
			for id in j.armas:
				var a: Dictionary = j.ARMAS[id]
				j.reserva[id] = mini(j.reserva[id] + a.caja, a.max_reserva)
			j._aviso("+ Munición")
		elif premio == "botiquin":
			j.botiquines = mini(j.botiquines + 1, 5)
			j._aviso("+ Botiquín  [H para usar]"))


func _sobrevivientes_caracas() -> void:
	sobreviviente(Vector3(-31.3, 0, 13.0), PI / 2, "Sr. Ramón", [
		"SR. RAMÓN: Tres meses aquí metido... Rivas me trae comida cuando puede.",
		"SR. RAMÓN: Toma, son las últimas balas de mi hijo. A él ya no le sirven.",
	], "municion", "sr_ramon")
	sobreviviente(Vector3(86.6, 0, -24.5), -PI / 2, "Camillero José", [
		"CAMILLERO JOSÉ: La doctora Salas no ha dormido en tres meses. Yo tampoco.",
		"CAMILLERO JOSÉ: Llévate este botiquín. Aquí ya casi no llega nadie vivo.",
	], "botiquin", "camillero", Vector3(0, 0, 3.5))
	sobreviviente(Vector3(-30.0, 0, -28.9), 0.0, "Agente Morillo", [
		"AGENTE MORILLO: Me encerré en el calabozo cuando entraron... Llevo días sin salir.",
		"AGENTE MORILLO: Lo que queda del armero es tuyo. Yo me quedo a cuidar el expediente.",
	], "municion", "policia")
	# Yender, el delivery: se quedó varado frente al Farmadetodo.
	var yender: Vector3 = w.locs.farmacia + Vector3(-4.8, 0, 6.6) if w.locs.has("farmacia") else Vector3(78.3, 0, 82.2)
	sobreviviente(yender, PI * 0.85, "Yender", [
		"YENDER: Iba con tres pedidos de la farmacia cuando cerraron la autopista. Nadie vino a buscarlos.",
		"YENDER: La entrada es por la esquina, donde están las palmeras. Llévate estas balas: a mí ya no me sirven de nada.",
	], "municion", "delivery")
	# Jhonny cuida la entrada del refugio de Petare.
	sobreviviente(Vector3(-23.5, 0, 4.0), PI, "Jhonny", [
		"JHONNY: Yo cuido la entrada del refugio. Si viene algo, pego el grito y Rivas sale con la escopeta.",
		"JHONNY: Toma, esto lo conseguí en un abasto saqueado. Tú lo necesitas más que yo.",
	], "botiquin", "tricolor", Vector3(-3.0, 0, 0))
	# La capitana Rivas, de Protección Civil, en su refugio de Petare.
	sobreviviente(Vector3(-29.5, 0, 17.5), PI * 0.6, "Cap. Rivas", [
		"CAP. RIVAS: Noventa días aguantando con lo que hay. No me pregunten cómo, porque no sé.",
		"CAP. RIVAS: Llévense estas balas. Y vuelvan vivos, que aquí todavía hacen falta.",
	], "municion", "rivas")
	# La doctora Salas no se mueve del hospital.
	sobreviviente(Vector3(81.5, 0, -33.0), PI / 2, "Dra. Salas", [
		"DRA. SALAS: Llevo tres meses sin dormir una noche entera. Ya ni lo noto.",
		"DRA. SALAS: Tome este botiquín. Y lávese las heridas, que aquí todo se infecta.",
	], "botiquin", "dra_salas")
	# El doctor Herrera sigue en el hospital con la doctora Salas.
	sobreviviente(Vector3(76.0, 0, -21.5), PI / 2, "Dr. Herrera", [
		"DR. HERRERA: Treinta años de médico y nunca vi nada igual. Bajan la fiebre y a las dos horas se levantan.",
		"DR. HERRERA: Llévate esto. Y no dejes que te muerdan: no hay nada que yo pueda hacer después.",
	], "botiquin", "medico")
	_macarepa_caos()
	# El farmacéutico se quedó encerrado detrás del mostrador del Farmadetodo.
	if w.locs.has("insulina"):
		sobreviviente(w.locs.insulina + Vector3(-1.2, -1.15, -1.5), PI, "Farmacéutico Omar", [
			"FARMACÉUTICO OMAR: Llevo semanas escondido aquí atrás. Saquearon el agua, la comida y los calmantes, pero la insulina la guardé yo.",
			"FARMACÉUTICO OMAR: Está en el mostrador, detrás de la caja. Llévate esto también: a mí ya no me alcanzan las fuerzas.",
		], "botiquin", "farmaceuta")



# --- Maracay: la base cayó esta madrugada -----------------------------------------------------

## Un muerto: persona con la animación de morir detenida al final y su charco de sangre.
func cadaver(pos: Vector3, rot_y: float, modelo: String, charco := true) -> void:
	if OS.get_environment("SIN_CADAVERES") != "" or not ResourceLoader.exists(Persona.ruta(modelo)):
		return
	var c := Node3D.new()
	w.add_child(c)
	c.global_position = pos
	c.rotation.y = rot_y
	var ap := Persona.montar(c, modelo, w.rng.randf() < 0.3, w.rng.randf_range(1.68, 1.84))
	if ap != null and ap.has_animation("Death"):
		ap.play("Death")
		ap.seek(ap.get_animation("Death").length - 0.02, true)
		ap.pause()
		# Cuando el esqueleto ya tomó la pose, se congela en una malla fija (mucho más liviana).
		w.get_tree().create_timer(0.5).timeout.connect(Persona.congelar.bind(c))
	if charco:
		EfectosScript.mancha(w, pos + Vector3(0, 0.06, 0) + Basis(Vector3.UP, rot_y) * Vector3(0, 0, 0.6), Vector3.UP,
			w.rng.randf_range(1.3, 2.2), 0.0, true)


## Quien todavía resiste a tiros (ver tirador.gd).
func tirador(pos: Vector3, rot_y: float, modelo := "soldado", quien := "SOLDADO", sonido := "rifle") -> void:
	if OS.get_environment("SIN_TIRADORES") != "":
		return
	var t: CharacterBody3D = preload("res://scripts/tirador.gd").new()
	t.modelo = modelo
	t.quien = quien
	t.sonido = sonido
	if sonido == "pistola":
		t.dano = 20.0
		t.alcance = 24.0
	t.rotation.y = rot_y
	w.add_child(t)
	t.global_position = pos + Vector3(0, 0.15, 0)


func _base_tomada() -> void:
	var civiles := ["casual_hoodie", "beach", "casual_2", "farmer", "suit", "punk", "vecina", "estudiante", "mujer_casual", "mujer_formal"]
	# Frente a los hangares: soldados y mecánicos que no llegaron a cerrar los portones.
	for cx in [-85.0, -55.0, -25.0]:
		for k in 2:
			var p := Vector3(cx + w.rng.randf_range(-9, 9), 0, 22.0 - w.rng.randf_range(0, 9))
			cadaver(p, w.rng.randf() * TAU, "soldado" if w.rng.randf() < 0.6 else "worker")
		# Rastro de alguien que se arrastró hacia adentro.
		var desde := Vector3(cx + 3.0, 0.06, 16.0)
		var hasta := Vector3(cx + 1.0, 0.06, 30.0)
		for k in 8:
			EfectosScript.mancha(w, desde.lerp(hasta, k / 7.0) + Vector3(w.rng.randf_range(-0.3, 0.3), 0, 0), Vector3.UP,
				w.rng.randf_range(0.45, 0.8), 0.0, true)
		# Salpicaduras en el portón.
		for k in 3:
			EfectosScript.mancha(w, Vector3(cx - 8 + w.rng.randf_range(-3, 3), w.rng.randf_range(0.8, 2.2), 24.8), Vector3.FORWARD,
				w.rng.randf_range(0.6, 1.2), 0.0, true)
	# En la plataforma: la gente que llegó a la base buscando un vuelo, con sus maletas.
	for k in 7:
		var p := Vector3(w.rng.randf_range(-20, 60), 0, w.rng.randf_range(-12, 20))
		if Vector2(p.x - 40, p.z - 5).length() < 9.0:
			continue   # el helipuerto queda despejado
		cadaver(p, w.rng.randf() * TAU, civiles[w.rng.randi() % civiles.size()])
		for j in w.rng.randi_range(1, 3):
			var q := p + Vector3(w.rng.randf_range(-2.5, 2.5), 0, w.rng.randf_range(-2.5, 2.5))
			var cual: String = ["cardboard_box_01", "trashbag", "plastic_crate_01", "medical_box"][w.rng.randi() % 4]
			var o: Node3D = w.poner(cual, q, w.rng.randf() * TAU, 0.8 if cual != "trashbag" else 0.5)
			if o != null and w.rng.randf() < 0.4:
				o.rotation.z = PI / 2
	# Charcos sueltos y más rastros en la pista.
	for k in 14:
		EfectosScript.mancha(w, Vector3(w.rng.randf_range(-90, 70), 0.06, w.rng.randf_range(-40, 30)), Vector3.UP,
			w.rng.randf_range(0.8, 1.8), 0.0, true)
	# Junto a la torre cayó la guardia.
	if w.locs.has("torre"):
		for k in 2:
			cadaver(w.locs.torre + Vector3(w.rng.randf_range(-7, 7), 0, w.rng.randf_range(-9, -4)), w.rng.randf() * TAU, "soldado")
	# Dos carros más quemados, de los que intentaron salir por la pista.
	for p in [Vector3(-40, 0, 5), Vector3(5, 0, -20)]:
		w.coche_real(p, w.rng.randf() * TAU, true)
	# Gente que sale corriendo de los hangares hacia el helipuerto o la cerca, con zombis detrás.
	var h := preload("res://scripts/huidas.gd").new()
	for cx in [-85.0, -55.0, -25.0]:
		h.salidas.append(Vector3(cx, 0, 26.0))
	h.salidas.append_array([Vector3(15, 0, 40), Vector3(60, 0, 55), Vector3(-60, 0, -5)])
	h.metas = [w.locs.get("helipuerto", Vector3(40, 0, 5)), Vector3(100, 0, -30), Vector3(-100, 0, 60), Vector3(0, 0, -110)]
	w.add_child(h)
	# Los que todavía aguantan: soldados en los sacos de arena y un civil con una pistola.
	tirador(Vector3(30, 0, 16.6), PI, "soldado")
	tirador(Vector3(55, 0, 13.6), PI * 0.9, "soldado")
	tirador(Vector3(-5, 0, 28.6), PI * 1.1, "soldado")
	tirador(Vector3(-30, 0, 20.0), PI * 0.8, "motorizado", "CIVIL", "pistola")



## El MacArepa: un carro se metió por la vidriera huyendo; vidrios, sangre y los que no salieron.
func _macarepa_caos() -> void:
	if not w.locs.has("macarepa"):
		return
	var puerta: Vector3 = w.locs.macarepa
	# El carro empotrado en la vidriera, todavía humeando.
	w.coche_real(puerta + Vector3(-1.0, 0, -5.0), PI / 2 + 0.35, true)
	var vidrio := _color(Color(0.7, 0.85, 0.9, 0.5), 0.05)
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 24:
		w.caja(puerta + Vector3(w.rng.randf_range(-3.0, 2.5), 0.17, w.rng.randf_range(-8.0, 6.0)),
			Vector3(w.rng.randf_range(0.08, 0.3), 0.01, w.rng.randf_range(0.06, 0.25)), vidrio, w, false, w.rng.randf() * TAU)
	# Adentro: charcos, un rastro hacia el mostrador y los que se escondieron detrás.
	for p in [Vector3(-4, 0.18, 2), Vector3(-9, 0.18, -3), Vector3(-6, 0.18, 6), Vector3(-12, 0.18, 0)]:
		EfectosScript.mancha(w, puerta + p, Vector3.UP, w.rng.randf_range(1.0, 1.8), 0.0, true)
	for k in 7:
		EfectosScript.mancha(w, puerta + Vector3(-2.0 - k * 1.3, 0.18, w.rng.randf_range(-0.4, 0.4)), Vector3.UP, 0.55, 0.0, true)
	cadaver(puerta + Vector3(-5.5, 0.17, 3.5), 1.2, "casual_hoodie")
	cadaver(puerta + Vector3(-11.0, 0.17, -4.0), 2.6, "beach")
	cadaver(puerta + Vector3(3.0, 0.0, 6.0), 0.4, "suit")
	# Bandejas, vasos y bolsas regadas afuera.
	for k in 8:
		var cual: String = ["cardboard_box_01", "trashbag", "plastic_crate_01"][w.rng.randi() % 3]
		w.poner(cual, puerta + Vector3(w.rng.randf_range(1.0, 4.5), 0, w.rng.randf_range(-10, 10)), w.rng.randf() * TAU,
			0.6 if cual != "trashbag" else 0.45)



## Caja militar con lo que regala un sobreviviente apilado encima (se la lleva el jugador al hablarle).
func _pila_premio(pos: Vector3, rot_y: float, premio: String) -> Node3D:
	var raiz := Node3D.new()
	w.add_child(raiz)
	raiz.global_position = pos
	raiz.rotation.y = rot_y
	var base: Node3D = w.poner_alto("wooden_military_crate", Vector3.ZERO, 0.0, 0.5)
	if base != null:
		base.reparent(raiz, false)
		base.position = Vector3.ZERO
	var cual := "ammo_box" if premio == "municion" else "medical_box"
	for k in 3:
		var caja: Node3D = w.poner_alto(cual, Vector3.ZERO, 0.0, 0.2)
		if caja != null:
			caja.reparent(raiz, false)
			caja.position = Vector3(-0.15 + (k % 2) * 0.3, 0.5 + (k / 2) * 0.2, 0.0)
			caja.rotation.y = randf_range(-0.15, 0.15)
	return raiz
