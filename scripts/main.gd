extends Node
## Escena principal: menús, carga de la partida, pausa, muerte y victoria.

const WorldScript := preload("res://scripts/world.gd")
const Persona := preload("res://scripts/persona.gd")
const PlayerScript := preload("res://scripts/player.gd")
const HudScript := preload("res://scripts/hud.gd")
const MissionsScript := preload("res://scripts/missions.gd")
const CinematicaScript := preload("res://scripts/cinematica.gd")
const EfectosScript := preload("res://scripts/efectos.gd")

var partida: Node3D
var ui: CanvasLayer
var pantalla: Control
var estado := "menu"   # menu | cargando | jugando | pausa | fin


## Nombre de la saga y de esta entrega.
const SAGA := "BASTIÓN"
const TITULO_VENTANA := "Bastión: Angostura – El último puente"


func _ready() -> void:
	get_window().title = TITULO_VENTANA   # (config/name sigue igual para no mover las partidas guardadas)
	Red.lista_cambiada.connect(_al_cambiar_sala)
	Red.empezar.connect(_empezar_red)
	Red.evento_red.connect(_evento_red)
	Red.conexion_fallida.connect(_multijugador)
	Red.desconectado.connect(_al_perder_anfitrion)
	if OS.get_name() == "Windows" and AudioServer.get_driver_name() != "WASAPI" \
			and not "--reintento-audio" in OS.get_cmdline_user_args() and not "--prueba" in OS.get_cmdline_user_args() 			and not "--prueba-red" in OS.get_cmdline_user_args():
		var argumentos := OS.get_cmdline_args()
		argumentos.append("--")
		argumentos.append_array(OS.get_cmdline_user_args())
		argumentos.append("--reintento-audio")
		OS.set_restart_on_exit(true, argumentos)
		get_tree().quit.call_deferred()
		return
	ui = CanvasLayer.new()
	ui.layer = 20
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--heroe="):
			Game.heroe = Game.heroe_por_id(a.get_slice("=", 1))
	var unir_a := ""
	for a in args:
		if a.begins_with("--red-unir="):
			unir_a = a.get_slice("=", 1)
	if "--red-host" in args or unir_a != "":
		# Prueba de red automática: --red-host --mision=N  /  --red-unir=127.0.0.1
		var mision := 3
		for a in args:
			if a.begins_with("--mision="):
				mision = int(a.get_slice("=", 1)) - 1
		if "--red-host" in args:
			Red.crear("Anfitrión")
			var espera := 0
			while Red.jugadores.size() < 2 and espera < 60:
				espera += 1
				await get_tree().create_timer(0.5).timeout
			await get_tree().create_timer(1.0).timeout
			Red.arrancar(mision)
		else:
			Red.unirse("Compañera", unir_a)
		return
	if "--jugar" in args:
		var cp := Game.nuevo_checkpoint()
		for a in args:
			if a.begins_with("--heroe="):   # para probar con otro héroe: --heroe=aj
				Game.heroe = Game.heroe_por_id(a.get_slice("=", 1))
			if a.begins_with("--mision="):
				cp.mision = int(a.get_slice("=", 1)) - 1
				var n := int(cp.mision >= 1) + int(cp.mision >= 7) + int(cp.mision >= 11)
				cp.armas = ["pistola", "escopeta", "rifle"].slice(0, n)
				for w in cp.armas:
					cp.cargador[w] = PlayerScript.ARMAS[w].cargador
					cp.reserva[w] = PlayerScript.ARMAS[w].cargador * 3
		Game.checkpoint = cp
		Game.reiniciar_estadisticas()
		_cargar_partida()
	elif "--heroes" in args:
		# Captura de prueba de la pantalla de héroes.
		for i in Game.HEROES.size():
			_elegir_heroe(i)
			await get_tree().create_timer(1.5).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://capturas/heroe_%d.png" % i))
		get_tree().quit()
	else:
		_menu_principal()


func _process(delta: float) -> void:
	if Red.activa and Red.es_host and estado == "jugando" and Game.player != null and Red.jugadores_vivos().is_empty():
		_al_fallar("Cayó todo el equipo.")
	if estado == "jugando":
		Game.tiempo += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa"):
		if estado == "jugando":
			_pausar()
		elif estado == "pausa":
			_reanudar()
		get_viewport().set_input_as_handled()


# --- Utilidades de interfaz -------------------------------------------------

func _nueva_pantalla(oscuridad := 0.85) -> VBoxContainer:
	if pantalla != null:
		pantalla.queue_free()
	var fondo := ColorRect.new()
	fondo.color = Color(0.02, 0.02, 0.03, oscuridad)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(fondo)
	pantalla = fondo
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.custom_minimum_size = Vector2(420, 0)
	centro.add_child(caja)
	return caja


func _texto(caja: Control, t: String, tam: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	caja.add_child(l)
	return l


func _boton(caja: Control, t: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(320, 48)
	b.add_theme_font_size_override("font_size", 22)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.05, 0.05, 0.9)
	normal.border_color = Color(0.6, 0.12, 0.08)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(4)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(0.4, 0.06, 0.04, 0.95)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.pressed.connect(func():
		Sfx.play("vacio", -4.0, 1.2)
		accion.call())
	var fila := CenterContainer.new()
	fila.add_child(b)
	caja.add_child(fila)
	return b


func _cerrar_pantalla() -> void:
	if pantalla != null:
		pantalla.queue_free()
		pantalla = null


# --- Menús ------------------------------------------------------------------

func _menu_principal() -> void:
	if Red.activa and estado != "sala":
		Red.salir()
	estado = "menu"
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_limpiar_partida()
	Sfx.ambiente(true)
	var pant := _nueva_pantalla(1.0)
	# Dos columnas: el título a la izquierda y los botones a la derecha (así cabe en pantallas bajas).
	var columnas := HBoxContainer.new()
	columnas.add_theme_constant_override("separation", 70)
	pant.add_child(columnas)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 12)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.custom_minimum_size = Vector2(470, 0)
	columnas.add_child(c)
	var botones := VBoxContainer.new()
	botones.add_theme_constant_override("separation", 12)
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	columnas.add_child(botones)
	var saga := _texto(c, " ".join(SAGA.split("")), 34, Color(0.95, 0.8, 0.45))   # B A S T I Ó N, espaciado
	saga.autowrap_mode = TextServer.AUTOWRAP_OFF
	saga.add_theme_constant_override("outline_size", 8)
	var titulo := _texto(c, "ANGOSTURA", 76, Color(0.85, 0.12, 0.08))
	titulo.autowrap_mode = TextServer.AUTOWRAP_OFF   # que no se parta en "ANGOSTUR / A" en ventanas angostas
	_texto(c, "EL ÚLTIMO PUENTE", 30, Color(0.95, 0.75, 0.3)).autowrap_mode = TextServer.AUTOWRAP_OFF
	_texto(c, "Noventa días después del Guaire, solo queda Guayana. Detén la plaga antes de que cruce el Orinoco.", 20, Color(0.75, 0.75, 0.7))
	# Si Windows no dejó abrir la salida de sonido (audífonos Bluetooth apagados o cambiando), el juego
	# queda mudo toda la partida: mejor avisarlo aquí.
	if AudioServer.get_driver_name() != "WASAPI" and OS.get_name() == "Windows":
		_texto(c, "SIN SONIDO: enciende o conecta tus audífonos/parlantes y vuelve a abrir el juego.", 18, Color(1.0, 0.45, 0.35))
	var guardada := Game.cargar()
	var primero: Button
	if not guardada.is_empty():
		primero = _boton(botones, "Continuar  (misión %d)" % (int(guardada.mision) + 1), _continuar)
	var b := _boton(botones, "Nueva partida", _nueva_partida)
	if primero == null:
		primero = b
	_boton(botones, "Capítulos", _capitulos)
	_boton(botones, "Multijugador (hasta 4)", _multijugador)
	_boton(botones, "Controles", _controles)
	_boton(botones, "Créditos", _creditos)
	_boton(botones, _texto_calidad(), func():
		_cambiar_calidad()
		_menu_principal())
	_boton(botones, "Salir", get_tree().quit)
	primero.grab_focus()


func _controles() -> void:
	var c := _nueva_pantalla(1.0)
	_texto(c, "CONTROLES", 44, Color(1, 0.8, 0.3))
	_texto(c, "WASD — moverse        Ratón — mirar\n"
		+ "Shift — correr        Ctrl / C — agacharse        Espacio — saltar\n"
		+ "Clic izquierdo — disparar        Clic derecho — apuntar\n"
		+ "Tab — mapa y lo que llevas        R — recargar        V — machete        1 / 2 / 3 / 4 o rueda — cambiar arma\n"
		+ "E (mantener) — usar        F — linterna        H — botiquín        G — lanzar molotov\n"
		+ "T — cambiar vista (primera persona / tercera persona / dron)\n"
		+ "Esc / P — pausa", 18)
	_texto(c, "Consejos: los disparos y correr hacen ruido y atraen zombis.\n"
		+ "Agachado te ven desde menos distancia. Los tiros a la cabeza hacen mucho más daño.\n"
		+ "Sigue el rombo amarillo ◆ para llegar al objetivo.", 16, Color(0.7, 0.85, 1.0))
	_boton(c, "Volver", _menu_principal)


func _nueva_partida() -> void:
	_elegir_heroe()


func _empezar_con(h: Dictionary) -> void:
	Game.heroe = h
	Game.borrar_partida()
	Game.checkpoint = Game.nuevo_checkpoint()
	Game.reiniciar_estadisticas()
	_cargar_partida()


func _continuar() -> void:
	Game.checkpoint = Game.cargar()
	Game.heroe = Game.heroe_por_id(Game.checkpoint.get("heroe", "alex"))
	_restaurar_estadisticas()
	_cargar_partida()


func _restaurar_estadisticas() -> void:
	var st: Array = Game.checkpoint.get("stats", [0, 0, 0, 0.0])
	Game.muertes_zombi = st[0]
	Game.disparos = st[1]
	Game.aciertos = st[2]
	Game.tiempo = st[3]


func _pausar() -> void:
	estado = "pausa"
	get_tree().paused = not Red.activa
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var c := _nueva_pantalla(0.7)
	_texto(c, "PAUSA", 52, Color(1, 0.8, 0.3))
	if Game.missions:
		_texto(c, Game.missions.titulo_actual() + "\n" + Game.missions.texto_objetivo(), 18, Color(0.8, 0.8, 0.8))
	var b := _boton(c, "Continuar", _reanudar)
	_texto(c, "Sensibilidad del ratón", 16)
	var s := HSlider.new()
	s.min_value = 0.0005
	s.max_value = 0.006
	s.step = 0.0001
	s.value = Game.sensibilidad
	s.custom_minimum_size = Vector2(320, 24)
	s.value_changed.connect(func(v): Game.sensibilidad = v)
	var fila := CenterContainer.new()
	fila.add_child(s)
	c.add_child(fila)
	_boton(c, _texto_calidad(), func():
		_cambiar_calidad()
		_pausar())
	_boton(c, "Reiniciar misión", _reintentar)
	_boton(c, "Menú principal", _menu_principal)
	b.grab_focus()


func _texto_calidad() -> String:
	if Game.calidad_ultra:
		return "Gráficos: ULTRA"
	return "Gráficos: " + ("ALTOS" if Game.calidad_alta else "BAJOS (más rápido)")


func _cambiar_calidad() -> void:
	# BAJOS -> ALTOS -> ULTRA -> BAJOS
	if Game.calidad_ultra:
		Game.calidad_ultra = false
		Game.calidad_alta = false
	elif Game.calidad_alta:
		Game.calidad_ultra = true
	else:
		Game.calidad_alta = true
	Game.guardar_ajustes()
	if Game.world != null:
		Game.world.aplicar_calidad()


func _reanudar() -> void:
	Game.guardar_ajustes()
	_cerrar_pantalla()
	get_tree().paused = false
	estado = "jugando"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _reintentar() -> void:
	Red.evento("reintentar")
	_restaurar_estadisticas()
	_cargar_partida()


# --- Partida ------------------------------------------------------------------

func _limpiar_partida() -> void:
	if partida != null:
		partida.queue_free()
		partida = null
	Game.player = null
	Game.world = null
	Game.missions = null
	Game.encargos = null
	Game.hordas = null
	Game.hud = null


func _cargar_partida() -> void:
	estado = "cargando"
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_limpiar_partida()
	var c := _nueva_pantalla(1.0)
	var nivel := Game.nivel_de(int(Game.checkpoint.get("mision", 0)))
	var textos := {"caracas": "Cargando Caracas...", "altamira": "Cargando Altamira...",
		"carlota": "Cargando la Base Aérea La Carlota...", "maracay": "Cargando Maracay...",
		"angostura": "Cargando Ciudad Bolívar..."}
	_texto(c, textos.get(nivel, "Cargando..."), 32, Color(0.8, 0.8, 0.8))
	await get_tree().process_frame
	await get_tree().process_frame

	Red.entidades.clear()
	Red.vehiculos.clear()
	partida = Node3D.new()
	partida.name = "Partida"
	partida.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(partida)
	Game.cargar_zombis()
	var w := WorldScript.new()
	w.nivel = nivel
	partida.add_child(w)
	Game.world = w
	await w.construir()

	var j := PlayerScript.new()
	partida.add_child(j)
	Game.player = j
	var h := HudScript.new()
	partida.add_child(h)
	Game.hud = h
	var m := MissionsScript.new()
	m.world = w
	partida.add_child(m)
	Game.missions = m
	if not Red.activa:
		var enc: Node = preload("res://scripts/encargos.gd").new()
		enc.name = "Encargos"
		partida.add_child(enc)
		Game.encargos = enc
		var grupo: Node = preload("res://scripts/grupo.gd").new()
		grupo.name = "Grupo"
		partida.add_child(grupo)
	var hordas: Node = preload("res://scripts/hordas.gd").new()
	hordas.name = "Hordas"
	partida.add_child(hordas)
	Game.hordas = hordas

	j.aplicar(Game.checkpoint)
	# Prepara efectos (fogonazo, humo, sangre) mientras sigue la pantalla de carga.
	EfectosScript.precalentar(w, j.camara)
	j.precalentar()
	# Cada modelo de zombi se dibuja una vez frente a la cámara durante la carga: así sus
	# sombreadores se compilan ahora y no traban el juego cuando aparece el primero (hordas).
	var muestras: Array = []
	for ps in Game.zombi_modelos:
		var mz: Node3D = ps.instantiate()
		w.add_child(mz)
		mz.global_position = j.camara.global_position - j.camara.global_basis.z * 4.0 - Vector3(0, 1, 0)
		muestras.append(mz)
	for k in 4:
		await get_tree().process_frame
	for mz in muestras:
		mz.queue_free()
	j.murio.connect(_al_morir)
	j.acierto.connect(h.al_acertar)
	j.herido.connect(h.al_herir)
	m.mision_iniciada.connect(_al_iniciar_mision)
	m.mision_fallida.connect(_al_fallar)
	m.partida_ganada.connect(_victoria)
	m.fin_de_nivel.connect(_cambiar_nivel)
	var mision := int(Game.checkpoint.get("mision", 0))
	_cerrar_pantalla()
	# Introducción de película al empezar una partida nueva.
	if mision == 0 and Game.tiempo < 1.0 and not "--prueba" in OS.get_cmdline_user_args():
		estado = "cine"
		j.bloqueado = true
		h.visible = false
		var cine := CinematicaScript.new()
		add_child(cine)
		await cine.intro(w)
		cine.queue_free()
		h.visible = true
		j.bloqueado = false
		j.camara.make_current()
	m.iniciar(mision)
	if Red.activa:
		Red.al_cargar_nivel()

	Sfx.ambiente(true)
	estado = "jugando"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if "--prueba-red" in OS.get_cmdline_user_args() and not has_node("PruebaRed"):
		var pr: Node = load("res://tools/prueba_red.gd").new()
		pr.name = "PruebaRed"
		add_child(pr)
	if "--prueba" in OS.get_cmdline_user_args() and not has_node("Prueba"):
		var p: Node = load("res://tools/prueba.gd").new()
		p.name = "Prueba"
		add_child(p)


func _al_iniciar_mision(indice: int) -> void:
	var cp: Dictionary = Game.player.estado()
	cp.mision = indice
	cp.heroe = Game.heroe.get("id", "alex")
	cp.stats = [Game.muertes_zombi, Game.disparos, Game.aciertos, Game.tiempo]
	Game.guardar(cp)


func _al_morir() -> void:
	if Red.activa:
		Game.hud.aviso("Caíste. Reapareces en 8 segundos junto a un compañero...")
		await get_tree().create_timer(8.0).timeout
		if Game.player != null and Game.player.muerto and estado == "jugando":
			var vivos := Red.jugadores_vivos()
			var donde_v: Vector3 = vivos[0].global_position + Vector3(1.5, 0.3, 1.5) if not vivos.is_empty() \
				else Game.player.global_position
			Game.player.revivir(donde_v)
			Game.hud.limpiar_sangre()
		return
	var donde := "El Orinoco" if Game.world != null and Game.world.nivel == "angostura" else "Caracas"
	if Game.world != null and Game.world.nivel == "carlota":
		donde = "La Carlota"
	elif Game.world != null and Game.world.nivel == "altamira":
		donde = "Altamira"
	elif Game.world != null and Game.world.nivel == "maracay":
		donde = "Maracay"
	_pantalla_fin("HAS MUERTO", donde + " se ha cobrado otra víctima.")


func _al_fallar(motivo: String) -> void:
	Red.evento("fallo")
	_pantalla_fin("MISIÓN FALLIDA", motivo)


func _pantalla_fin(titulo: String, texto: String) -> void:
	if estado == "fin":
		return
	estado = "fin"
	get_tree().paused = not Red.activa
	Sfx.ambiente(false)   # sin el viento de fondo: solo, sonaba como un escape de gas
	Sfx.horda(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var c := _nueva_pantalla(0.75)
	_texto(c, titulo, 64, Color(0.85, 0.1, 0.05))
	_texto(c, texto, 20, Color(0.85, 0.85, 0.85))
	var b: Button
	if not Red.activa or Red.es_host:
		b = _boton(c, "Reintentar misión", _reintentar)
	else:
		_texto(c, "Esperando a que el anfitrión reintente...", 18, Color(0.8, 0.8, 0.8))
	var m := _boton(c, "Menú principal", _menu_principal)
	(b if b != null else m).grab_focus()


func _victoria() -> void:
	estado = "fin"
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.borrar_partida()
	var c := _nueva_pantalla(0.9)
	_texto(c, "¡LO LOGRASTE!", 64, Color(1, 0.8, 0.3))
	_texto(c, "El Puente de Angostura cayó al Orinoco.\nEl sur de Venezuela está a salvo... por ahora.", 22)
	var precision := 0.0
	if Game.disparos > 0:
		precision = 100.0 * Game.aciertos / Game.disparos
	_texto(c, "Tiempo: %d min %02d s\nZombis eliminados: %d\nDisparos: %d   ·   Precisión: %d%%" % [
		int(Game.tiempo) / 60, int(Game.tiempo) % 60, Game.muertes_zombi, Game.disparos, int(precision)], 20,
		Color(0.8, 0.9, 1.0))
	var b := _boton(c, "Menú principal", _menu_principal)
	b.grab_focus()



# --- Elección de héroe y créditos -----------------------------------------------

func _elegir_heroe(indice := 0) -> void:
	var lista: Array = Game.HEROES
	indice = posmod(indice, lista.size())
	var h: Dictionary = lista[indice]
	var c := _nueva_pantalla(1.0)
	_texto(c, "ELIGE TU HÉROE", 44, Color(1, 0.8, 0.3))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 30)
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(fila)
	fila.add_child(_vista_heroe(h))
	var ficha := VBoxContainer.new()
	ficha.custom_minimum_size = Vector2(380, 0)
	ficha.add_theme_constant_override("separation", 10)
	fila.add_child(ficha)
	_texto(ficha, h.nombre, 34, Color(1, 1, 1))
	_texto(ficha, h.historia, 18, Color(0.8, 0.8, 0.8))
	_texto(ficha, "Ventaja: " + h.ventaja, 18, Color(0.5, 1.0, 0.6))
	_texto(ficha, "%d / %d" % [indice + 1, lista.size()], 16, Color(0.6, 0.6, 0.6))
	var nav_fila := HBoxContainer.new()
	nav_fila.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_fila.add_theme_constant_override("separation", 12)
	c.add_child(nav_fila)
	var ant := _boton(nav_fila, "◀  Anterior", func(): _elegir_heroe(indice - 1))
	ant.custom_minimum_size = Vector2(200, 44)
	var sig := _boton(nav_fila, "Siguiente  ▶", func(): _elegir_heroe(indice + 1))
	sig.custom_minimum_size = Vector2(200, 44)
	var jugar := _boton(c, "Jugar con " + h.nombre, func(): _empezar_con(h))
	_boton(c, "Volver", _menu_principal)
	jugar.grab_focus()


## Vista 3D giratoria del héroe dentro del menú.
func _vista_heroe(h: Dictionary) -> Control:
	var cont := SubViewportContainer.new()
	cont.custom_minimum_size = Vector2(300, 370)
	cont.stretch = true
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	cont.add_child(vp)
	var raiz := Node3D.new()
	vp.add_child(raiz)
	var cam := Camera3D.new()
	cam.fov = 35
	raiz.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.1, 4.2), Vector3(0, 0.95, 0))
	var sol := DirectionalLight3D.new()
	sol.rotation = Vector3(-0.6, 0.5, 0)
	sol.light_energy = 1.2
	raiz.add_child(sol)
	var contra := OmniLight3D.new()
	contra.position = Vector3(-1.5, 2.0, -1.5)
	contra.light_color = Color(1.0, 0.3, 0.2)
	contra.light_energy = 3.0
	contra.omni_range = 5.0
	raiz.add_child(contra)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.55, 0.7)
	env.environment.ambient_light_energy = 0.6
	raiz.add_child(env)
	var pivote := Node3D.new()
	raiz.add_child(pivote)
	if Persona.es_persona(h.modelo) and ResourceLoader.exists(h.modelo):
		# Personaje animado de assets/personas: de frente, con la pistola en la mano.
		var ap := Persona.montar(pivote, h.modelo, true)
		(pivote.get_child(pivote.get_child_count() - 1) as Node3D).rotation.y = 0.0
		Persona.animar(ap, "reposo_arma")
	elif h.modelo != "" and ResourceLoader.exists(h.modelo):
		var m := Game.modelo(h.modelo)
		pivote.add_child(m)
		for ap in m.find_children("*", "AnimationPlayer", true, false):
			var lista: PackedStringArray = ap.get_animation_list()
			if not lista.is_empty():
				ap.get_animation(lista[0]).loop_mode = Animation.LOOP_LINEAR
				ap.play(lista[0])
		m.visible = false
		_ajustar_heroe.call_deferred(m, pivote)
	else:
		# Silueta para el héroe sin modelo.
		var cap := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.3
		cm.height = 1.8
		cap.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.1, 0.1, 0.12)
		mat.rim_enabled = true
		mat.rim = 1.0
		cap.material_override = mat
		cap.position.y = 0.9
		pivote.add_child(cap)
	var tw := pivote.create_tween().set_loops()
	tw.tween_property(pivote, "rotation:y", TAU, 12.0).from(0.0)
	return cont


func _creditos() -> void:
	var c := _nueva_pantalla(1.0)
	_texto(c, "CRÉDITOS", 44, Color(1, 0.8, 0.3))
	var texto := "Hecho con Godot Engine."
	if FileAccess.file_exists("res://assets/creditos.txt"):
		texto = FileAccess.get_file_as_string("res://assets/creditos.txt")
	var l := _texto(c, texto, 15, Color(0.85, 0.85, 0.85))
	l.custom_minimum_size = Vector2(900, 0)
	_boton(c, "Volver", _menu_principal)


## Escala y centra el héroe usando sus huesos (la caja de una malla animada no es fiable).
func _ajustar_heroe(m: Node3D, pivote: Node3D) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(m):
		return
	var esqueletos := m.find_children("*", "Skeleton3D", true, false)
	var mini := Vector3.INF
	var maxi := -Vector3.INF
	if esqueletos.is_empty():
		var a := Game.aabb_de(m)
		mini = a.position
		maxi = a.end
	else:
		var sk: Skeleton3D = esqueletos[0]
		var inv := pivote.global_transform.affine_inverse() * sk.global_transform
		for i in sk.get_bone_count():
			var p := inv * sk.get_bone_global_pose(i).origin
			mini = mini.min(p)
			maxi = maxi.max(p)
		maxi.y += (maxi.y - mini.y) * 0.07   # el último hueso de la cabeza no llega a la coronilla
	var alto := maxf(maxi.y - mini.y, 0.001)
	var esc := 1.8 / alto
	m.scale = Vector3.ONE * esc
	var centro := (mini + maxi) / 2
	m.position = Vector3(-centro.x, -mini.y, -centro.z) * esc
	m.visible = true


## Fin de Caracas: se guarda, vuela a Ciudad Bolívar y carga el nivel siguiente.
func _cambiar_nivel(siguiente: int) -> void:
	var cp: Dictionary = Game.player.estado()
	cp.mision = siguiente
	cp.heroe = Game.heroe.get("id", "alex")
	cp.stats = [Game.muertes_zombi, Game.disparos, Game.aciertos, Game.tiempo]
	Game.guardar(cp)
	estado = "cine"
	_limpiar_partida()
	await get_tree().process_frame
	var cine := CinematicaScript.new()
	add_child(cine)
	# Solo el viaje a Ciudad Bolívar lleva la película del vuelo; en Caracas se pasa directo.
	var destino := Game.nivel_de(siguiente)
	if destino in ["caracas", "angostura"] and not "--prueba" in OS.get_cmdline_user_args():
		await cine.vuelo(self, destino)
	cine.queue_free()
	_cargar_partida()



const CAPITULOS := [
	"1. Maracay — Día noventa", "2. Lo justo para Caracas",
	"3. Petare — Tres meses después", "4. La casa de los Rangel", "5. Hospital Universitario", "6. Contrarreloj",
	"7. La comisaría", "8. Plaza Venezuela", "9. Los informes del origen", "10. Gasolina para la torre",
	"11. Señal a La Carlota", "12. Plaza Altamira", "13. Base Aérea La Carlota",
	"14. Angostura", "15. Las cargas", "16. ¡Vuela el puente!",
]


func _capitulos() -> void:
	var c := _nueva_pantalla(1.0)
	_texto(c, "CAPÍTULOS", 44, Color(1, 0.8, 0.3))
	_texto(c, "CARACAS", 20, Color(0.7, 0.9, 0.6))
	for i in CAPITULOS.size():
		if i == Game.PRIMERA.altamira:
			_texto(c, "ALTAMIRA Y LA CARLOTA", 20, Color(0.6, 0.85, 1.0))
		if i == Game.PRIMERA.maracay:
			_texto(c, "MARACAY — DÍA NOVENTA", 20, Color(0.7, 0.95, 0.6))
		if i == Game.PRIMERA.caracas:
			_texto(c, "CARACAS — TRES MESES PERDIDA", 20, Color(0.7, 0.9, 0.6))
		if i == Game.PRIMERA_ANGOSTURA:
			_texto(c, "ANGOSTURA — CIUDAD BOLÍVAR", 20, Color(0.95, 0.75, 0.4))
		var b := _boton(c, CAPITULOS[i], _empezar_capitulo.bind(i))
		b.custom_minimum_size = Vector2(420, 34)
		b.add_theme_font_size_override("font_size", 17)
	_boton(c, "Volver", _menu_principal)


func _empezar_capitulo(i: int) -> void:
	if Game.heroe.is_empty():
		Game.heroe = Game.HEROES[0]
	var cp := Game.nuevo_checkpoint()
	cp.mision = i
	cp.heroe = Game.heroe.id
	var armas: Array = []
	if i >= 1: armas.append("pistola")
	if i >= 7: armas.append("escopeta")
	if i >= 11: armas.append("rifle")
	if i >= Game.PRIMERA_ANGOSTURA: armas.append("mac10")
	cp.armas = armas
	for a in armas:
		cp.cargador[a] = PlayerScript.ARMAS[a].cargador
		cp.reserva[a] = PlayerScript.ARMAS[a].cargador * 3
	cp.botiquines = 2
	Game.checkpoint = cp
	Game.reiniciar_estadisticas()
	Game.tiempo = 1.0   # sin la introducción
	_cargar_partida()



# --- Multijugador: crear o unirse, sala de espera de 4 ----------------------------------------

var _nombre_red := "Jugador"
var _ip_red := ""
var _cap_red := 0


func _multijugador(error := "") -> void:
	estado = "menu"
	if Red.activa:
		Red.salir()
	if Game.heroe.is_empty():
		Game.heroe = Game.HEROES[0]
	var c := _nueva_pantalla(1.0)
	_texto(c, "MULTIJUGADOR", 44, Color(1, 0.8, 0.3))
	_texto(c, "Hasta 4 jugadores, cada uno en su PC. Uno crea la partida (anfitrión) y los demás se unen.", 17, Color(0.8, 0.8, 0.8))
	if error != "":
		_texto(c, error, 17, Color(1.0, 0.45, 0.35))
	var nombre := LineEdit.new()
	nombre.text = _nombre_red
	nombre.placeholder_text = "Tu nombre"
	nombre.custom_minimum_size = Vector2(320, 40)
	nombre.max_length = 16
	nombre.text_changed.connect(func(t): _nombre_red = t if t.strip_edges() != "" else "Jugador")
	c.add_child(nombre)
	var heroe := OptionButton.new()
	for h in Game.HEROES:
		heroe.add_item("Héroe: " + h.nombre)
	heroe.selected = maxi(0, Game.HEROES.find(Game.heroe))
	heroe.custom_minimum_size = Vector2(320, 40)
	heroe.item_selected.connect(func(i): Game.heroe = Game.HEROES[i])
	c.add_child(heroe)
	_boton(c, "Crear partida (anfitrión)", func():
		var e: String = Red.crear(_nombre_red)
		if e != "":
			_multijugador(e)
		else:
			_sala())
	var ip := LineEdit.new()
	ip.text = _ip_red
	ip.placeholder_text = "IP del anfitrión (ej. 192.168.1.20)"
	ip.custom_minimum_size = Vector2(320, 40)
	ip.text_changed.connect(func(t): _ip_red = t)
	c.add_child(ip)
	_boton(c, "Unirse", func():
		var e: String = Red.unirse(_nombre_red, _ip_red)
		if e != "":
			_multijugador(e)
		else:
			estado = "sala"
			var cc := _nueva_pantalla(1.0)
			_texto(cc, "Conectando con %s..." % _ip_red, 24)
			_boton(cc, "Cancelar", _multijugador))
	_texto(c, "En la misma casa: usa la IP que muestra el anfitrión.\nPor internet: el anfitrión abre el puerto %d en su router, o todos entran\na una red virtual gratis (Radmin VPN, ZeroTier o Tailscale) y usan esa IP." % Red.PUERTO,
		15, Color(0.65, 0.75, 0.85))
	_boton(c, "Volver", _menu_principal)


func _sala() -> void:
	estado = "sala"
	var c := _nueva_pantalla(1.0)
	_texto(c, "SALA DE ESPERA", 40, Color(1, 0.8, 0.3))
	if Red.es_host:
		_texto(c, "Tus amigos se unen con esta IP:  " + "   ·   ".join(Red.mis_ips()), 18, Color(0.6, 1.0, 0.65))
	var ids: Array = Red.jugadores.keys()
	ids.sort()
	for k in Red.MAXIMO:
		var t := "%d.   — libre —" % (k + 1)
		var col := Color(0.5, 0.5, 0.5)
		if k < ids.size():
			var j: Dictionary = Red.jugadores[ids[k]]
			t = "%d.   %s   ·   %s%s" % [k + 1, j.nombre, Game.heroe_por_id(j.heroe).nombre, "   (anfitrión)" if ids[k] == 1 else ""]
			col = Color(0.95, 0.95, 0.95) if ids[k] != Red.mi_id() else Color(0.55, 1.0, 0.6)
		_texto(c, t, 22, col)
	if Red.es_host:
		var cap := OptionButton.new()
		for t in CAPITULOS:
			cap.add_item(t)
		cap.selected = _cap_red
		cap.custom_minimum_size = Vector2(420, 40)
		cap.item_selected.connect(func(i): _cap_red = i)
		c.add_child(cap)
		var b := _boton(c, "¡Empezar la misión!", func(): Red.arrancar(_cap_red))
		b.grab_focus()
	else:
		_texto(c, "Esperando a que el anfitrión empiece...", 18, Color(0.8, 0.8, 0.8))
	_boton(c, "Salir", func(): Red.salir(); _multijugador())


func _empezar_red(mision: int) -> void:
	estado = "cargando"
	_empezar_capitulo(mision)


func _evento_red(nombre: String, dato: int) -> void:
	match nombre:
		"quitar":
			if Game.missions != null:
				Game.missions.quitar_pickup(dato)
		"completada":
			if Game.missions != null and dato < Game.missions.misiones.size():
				Sfx.play("mision")
				Game.hud.titulo("MISIÓN COMPLETADA", Game.missions.misiones[dato].titulo, 2.5)
		"nivel":
			_cambiar_nivel(dato)
		"ganada":
			_victoria()
		"fallo":
			_pantalla_fin("MISIÓN FALLIDA", "Cayó todo el equipo o falló el objetivo.")
		"reintentar":
			_restaurar_estadisticas()
			_cargar_partida()


func _al_cambiar_sala() -> void:
	if estado == "sala":
		_sala()


func _al_perder_anfitrion() -> void:
	_limpiar_partida()
	_multijugador("Se cerró la partida del anfitrión.")
