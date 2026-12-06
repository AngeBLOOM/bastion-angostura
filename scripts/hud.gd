extends CanvasLayer
## Interfaz en partida: vida, munición, misión, marcador de objetivo, diálogos y avisos.

const PlayerScript := preload("res://scripts/player.gd")

const SHADER_VINETA := """
shader_type canvas_item;
uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float fuerza = 0.5;
uniform float radio = 0.35;
void fragment() {
	float d = length(UV - vec2(0.5)) * 1.41;
	float v = smoothstep(radio, 1.0, d);
	COLOR = vec4(color.rgb, v * fuerza);
}
"""


const SHADER_POST := """
shader_type canvas_item;
uniform sampler2D pantalla : hint_screen_texture, filter_linear_mipmap;
uniform float grano = 0.05;
uniform float aberracion = 0.012;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - vec2(0.5);
	float k = dot(d, d);
	vec3 c;
	c.r = texture(pantalla, uv + d * aberracion * k).r;
	c.g = texture(pantalla, uv).g;
	c.b = texture(pantalla, uv - d * aberracion * k).b;
	float n = fract(sin(dot(uv * (1.0 + fract(TIME)), vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * grano;
	COLOR = vec4(c, 1.0);
}
"""


class Mira extends Control:
	var acierto := 0.0
	var mortal := false
	var abierta := 1.0

	func _draw() -> void:
		var c := Vector2.ZERO
		var g := 6.0 + abierta * 8.0
		var col := Color(1, 1, 1, 0.85)
		for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * g, c + d * (g + 8.0), Color(0, 0, 0, 0.6), 3.0)
			draw_line(c + d * g, c + d * (g + 8.0), col, 1.5)
		draw_circle(c, 1.5, col)
		if acierto > 0.0:
			var k := Color(1, 0.2, 0.15, acierto * 4.0) if mortal else Color(1, 1, 1, acierto * 4.0)
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(c + d * 7.0, c + d * 14.0, k, 2.5)


class Flecha extends Control:
	var angulo := 0.0

	func _draw() -> void:
		var puntos := PackedVector2Array([Vector2(14, 0), Vector2(-8, -9), Vector2(-4, 0), Vector2(-8, 9)])
		var t := Transform2D(angulo, Vector2.ZERO)
		var rot := PackedVector2Array()
		for p in puntos:
			rot.append(t * p)
		draw_colored_polygon(rot, Color(1, 0.85, 0.2, 0.95))


var raiz: Control
var vineta: ColorRect
var dano_rect: ColorRect
var mira: Mira
var impacto: Control   # arcos rojos de dónde viene el daño (scripts/hud_impacto.gd)
var lbl_mision: Label
var lbl_objetivo: Label
var lbl_progreso: Label
var lbl_encargo: Label
var lbl_horda: Label
var lbl_armas: Label
var _t_armas := 0.0
var barra_vida: ProgressBar
var barra_res: ProgressBar
var lbl_vida: Label
var lbl_arma: Label
var lbl_municion: Label
var lbl_botiquines: Label
var lbl_uso: Label
var barra_uso: ProgressBar
var marcador: Control
var lbl_marcador: Label
var flecha: Flecha
var lbl_aviso: Label
var lbl_titulo: Label
var lbl_subtitulo: Label
var panel_dialogo: PanelContainer
var lbl_dialogo: Label
var lbl_hora: Label

var caja_m: VBoxContainer
var caja_v: VBoxContainer
var caja_a: VBoxContainer
var _dano := 0.0
var _avisos: Array = []
var _t_aviso := 0.0
var _dialogos: Array = []
var _t_dialogo := 0.0
var _tw_titulo: Tween


func _ready() -> void:
	layer = 5
	raiz = Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)

	if Game.calidad_alta:
		_postproceso()
	vineta = _rect_shader(Color(0, 0, 0), 0.75, 0.3)
	dano_rect = _rect_shader(Color(0.6, 0.0, 0.0), 0.0, 0.15)

	impacto = preload("res://scripts/hud_impacto.gd").new()
	raiz.add_child(impacto)
	mira = Mira.new()
	_anclar(mira, 0.5, 0.5, Rect2(0, 0, 0, 0))
	mira.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(mira)

	# Misión (arriba a la izquierda).
	caja_m = VBoxContainer.new()
	caja_m.position = Vector2(24, 20)
	caja_m.add_theme_constant_override("separation", 2)
	raiz.add_child(caja_m)
	lbl_mision = _label(22, Color(1, 0.8, 0.3))
	lbl_objetivo = _label(18, Color(0.95, 0.95, 0.95))
	lbl_progreso = _label(16, Color(0.7, 0.9, 1.0))
	caja_m.add_child(lbl_mision)
	caja_m.add_child(lbl_objetivo)
	caja_m.add_child(lbl_progreso)
	lbl_encargo = _label(16, Color(1.0, 0.75, 0.35))
	caja_m.add_child(lbl_encargo)
	lbl_horda = _label(18, Color(1.0, 0.35, 0.3))
	caja_m.add_child(lbl_horda)

	# Inventario de armas (aparece unos segundos al quedarse sin balas o al cambiar).
	lbl_armas = _label(17, Color(1, 1, 1))
	lbl_armas.add_theme_color_override("font_shadow_color", Color.BLACK)
	lbl_armas.add_theme_constant_override("shadow_offset_x", 2)
	lbl_armas.add_theme_constant_override("shadow_offset_y", 2)
	_anclar(lbl_armas, 1, 1, Rect2(-330, -280, 300, 170))
	lbl_armas.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_armas.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lbl_armas.visible = false
	raiz.add_child(lbl_armas)

	# Mapa grande e inventario: mientras se mantiene [Tab].
	var mapa: Control = preload("res://scripts/mapa.gd").new()
	raiz.add_child(mapa)

	# GPS (arriba a la derecha, bajo el reloj).
	var gps: Control = preload("res://scripts/gps.gd").new()
	_anclar(gps, 1, 0, Rect2(-260, 40, 236, 196))
	raiz.add_child(gps)

	# Vida, energía, botiquines y molotov (abajo a la izquierda): panel dibujado en scripts/hud_estado.gd.
	caja_v = VBoxContainer.new()
	_anclar(caja_v, 0, 1, Rect2(20, -126, 340, 106))
	raiz.add_child(caja_v)
	caja_v.add_child(preload("res://scripts/hud_estado.gd").new())
	# (Las barras viejas siguen existiendo fuera de pantalla: otras partes del HUD las actualizan.)
	lbl_vida = _label(16, Color(1, 1, 1))
	barra_vida = _barra(Color(0.8, 0.12, 0.1), Vector2(280, 16))
	barra_res = _barra(Color(0.9, 0.8, 0.3), Vector2(280, 6))
	lbl_botiquines = _label(16, Color(0.95, 0.6, 0.6))

	# Arma (abajo a la derecha).
	caja_a = VBoxContainer.new()
	_anclar(caja_a, 1, 1, Rect2(-330, -120, 306, 100))
	raiz.add_child(caja_a)
	caja_a.add_child(preload("res://scripts/hud_arma.gd").new())   # dibujo en scripts/hud_arma.gd
	lbl_arma = _label(18, Color(0.85, 0.85, 0.85))
	lbl_municion = _label(36, Color(1, 1, 1))

	# Interacción (centro abajo).
	lbl_uso = _label(20, Color(1, 1, 1))
	lbl_uso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anclar(lbl_uso, 0.5, 0.5, Rect2(-300, 90, 600, 30))
	raiz.add_child(lbl_uso)
	barra_uso = _barra(Color(0.3, 0.9, 0.4), Vector2(220, 8))
	_anclar(barra_uso, 0.5, 0.5, Rect2(-110, 126, 220, 8))
	raiz.add_child(barra_uso)

	# Marcador del objetivo.
	marcador = Control.new()
	marcador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(marcador)
	var rombo := Label.new()
	rombo.text = "◆"
	rombo.add_theme_font_size_override("font_size", 22)
	rombo.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	rombo.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	rombo.add_theme_constant_override("outline_size", 6)
	rombo.position = Vector2(-8, -30)
	marcador.add_child(rombo)
	lbl_marcador = _label(15, Color(1, 0.9, 0.5))
	lbl_marcador.position = Vector2(-40, -6)
	lbl_marcador.size = Vector2(80, 20)
	lbl_marcador.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marcador.add_child(lbl_marcador)
	flecha = Flecha.new()
	flecha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(flecha)

	# Avisos y títulos.
	lbl_aviso = _label(20, Color(1, 1, 0.85))
	lbl_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anclar(lbl_aviso, 0.5, 0, Rect2(-300, 120, 600, 30))
	raiz.add_child(lbl_aviso)
	lbl_titulo = _label(44, Color(1, 0.85, 0.3))
	lbl_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anclar(lbl_titulo, 0.5, 0.5, Rect2(-500, -170, 1000, 60))
	lbl_titulo.modulate.a = 0.0
	raiz.add_child(lbl_titulo)
	lbl_subtitulo = _label(22, Color(0.9, 0.9, 0.9))
	lbl_subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anclar(lbl_subtitulo, 0.5, 0.5, Rect2(-500, -110, 1000, 30))
	lbl_subtitulo.modulate.a = 0.0
	raiz.add_child(lbl_subtitulo)

	# Diálogos por radio.
	panel_dialogo = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.6)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	sb.border_color = Color(0.4, 0.8, 0.5, 0.6)
	sb.border_width_left = 3
	panel_dialogo.add_theme_stylebox_override("panel", sb)
	_anclar(panel_dialogo, 0.5, 1, Rect2(-330, -200, 660, 50))
	panel_dialogo.visible = false
	raiz.add_child(panel_dialogo)
	lbl_dialogo = _label(18, Color(0.85, 1.0, 0.85))
	lbl_dialogo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_dialogo.custom_minimum_size = Vector2(636, 0)
	panel_dialogo.add_child(lbl_dialogo)

	lbl_hora = _label(14, Color(0.7, 0.7, 0.75))
	_anclar(lbl_hora, 1, 0, Rect2(-300, 20, 276, 20))
	lbl_hora.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	raiz.add_child(lbl_hora)


func _anclar(c: Control, ax: float, ay: float, r: Rect2) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.end.x
	c.offset_bottom = r.end.y


func _label(tam: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _barra(color: Color, tam: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = tam
	b.size = tam
	b.show_percentage = false
	b.max_value = 100
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0, 0, 0, 0.55)
	fondo.set_corner_radius_all(3)
	var lleno := StyleBoxFlat.new()
	lleno.bg_color = color
	lleno.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", fondo)
	b.add_theme_stylebox_override("fill", lleno)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## Grano de película y aberración cromática en los bordes, sobre la imagen 3D.
func _postproceso() -> void:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER_POST
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	raiz.add_child(r)


func _rect_shader(color: Color, fuerza: float, radio: float) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER_VINETA
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("fuerza", fuerza)
	m.set_shader_parameter("radio", radio)
	r.material = m
	raiz.add_child(r)
	return r


# --- API --------------------------------------------------------------------

func aviso(texto: String) -> void:
	_avisos.append(Game.texto_heroe(texto))
	if _avisos.size() == 1:
		_t_aviso = 2.2


func titulo(texto: String, sub := "", dur := 3.5) -> void:
	lbl_titulo.text = texto
	lbl_subtitulo.text = sub
	if _tw_titulo:
		_tw_titulo.kill()
	_tw_titulo = create_tween()
	_tw_titulo.tween_property(lbl_titulo, "modulate:a", 1.0, 0.4)
	_tw_titulo.parallel().tween_property(lbl_subtitulo, "modulate:a", 1.0, 0.4)
	_tw_titulo.tween_interval(dur)
	_tw_titulo.tween_property(lbl_titulo, "modulate:a", 0.0, 0.8)
	_tw_titulo.parallel().tween_property(lbl_subtitulo, "modulate:a", 0.0, 0.8)


func dialogo(lineas: Array, reemplazar := false) -> void:
	if reemplazar:
		_dialogos.clear()
		panel_dialogo.visible = false
		Sfx.callar()
	for l in lineas:
		_dialogos.append(Game.texto_heroe(l))
	if not panel_dialogo.visible:
		_siguiente_dialogo()


func _siguiente_dialogo() -> void:
	if _dialogos.is_empty():
		panel_dialogo.visible = false
		return
	var linea: String = _dialogos.pop_front()
	lbl_dialogo.text = linea
	panel_dialogo.visible = true
	_t_dialogo = clampf(linea.length() * 0.06, 3.0, 7.0)
	var dur := Sfx.voz(linea)
	if dur > 0.0:
		_t_dialogo = dur + 0.6   # el cuadro se queda mientras habla
	else:
		Sfx.play("vacio", -10.0, 2.5)


func al_acertar(mortal: bool) -> void:
	mira.acierto = 0.25
	mira.mortal = mortal


func al_herir(desde: Vector3) -> void:
	_dano = 1.0
	if impacto != null:
		impacto.golpe(desde)


# --- Actualización ----------------------------------------------------------

func _process(delta: float) -> void:
	var j := Game.player
	if j == null:
		return
	var cine: bool = j.bloqueado
	for c in [caja_m, caja_v, caja_a, lbl_hora, lbl_uso]:
		c.visible = not cine
	barra_vida.max_value = j.vida_max
	barra_vida.value = j.vida
	barra_res.value = j.resistencia
	lbl_vida.text = "SALUD  %d" % ceili(j.vida)
	lbl_botiquines.text = "Botiquines: %d   [H]" % j.botiquines + ("      Molotov: %d   [G]" % j.molotovs if j.molotovs > 0 else "")
	if j.vehiculo != null:
		var g: float = j.vehiculo.gasolina()
		lbl_arma.text = ("Moto" if j.vehiculo.moto else "Carro") + " · gasolina   [E] bajarte"
		lbl_municion.text = "%d %%" % ceili(g * 100.0)
	elif j.actual == "":
		lbl_arma.text = j.CUERPO[j.cuerpo].nombre
		lbl_municion.text = "—"
	else:
		lbl_arma.text = PlayerScript.ARMAS[j.actual].nombre + ("   RECARGANDO..." if j._recargando > 0.0 else "")
		lbl_municion.text = "%d / %d" % [j.cargador[j.actual], j.reserva[j.actual]]
	lbl_hora.text = "%02d:%02d  ·  Zombis: %d" % [int(Game.tiempo) / 60, int(Game.tiempo) % 60, Game.muertes_zombi]

	# Mira: se abre al moverse y se cierra al apuntar.
	var mov: float = Vector2(j.velocity.x, j.velocity.z).length() / 7.0
	var objetivo := 0.15 if j.apuntando else clampf(0.4 + mov, 0.0, 1.4)
	mira.abierta = lerpf(mira.abierta, objetivo, delta * 10.0)
	mira.acierto = maxf(0.0, mira.acierto - delta)
	mira.visible = not j.muerto and not cine
	mira.queue_redraw()

	# Vida baja y daño.
	_dano = maxf(0.0, _dano - delta * 1.8)
	var poca := clampf((40.0 - j.vida) / 40.0, 0.0, 1.0)
	var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	dano_rect.material.set_shader_parameter("fuerza", clampf(_dano * 0.45 + poca * (0.3 + 0.2 * pulso), 0.0, 1.0))

	# Interacción.
	var it = j.interactuable
	if it != null and is_instance_valid(it):
		lbl_uso.text = it.indicacion(j)
		barra_uso.visible = j.uso_progreso > 0.0
		barra_uso.value = j.uso_progreso / it.duracion * 100.0
	else:
		lbl_uso.text = ""
		barra_uso.visible = false

	# Misión.
	var m := Game.missions
	if m != null:
		lbl_mision.text = m.titulo_actual()
		lbl_objetivo.text = "▸ " + m.texto_objetivo() if m.texto_objetivo() != "" else ""
		lbl_progreso.text = m.texto_progreso()
		lbl_encargo.text = Game.encargos.texto_progreso() if Game.encargos != null else ""
		lbl_horda.text = Game.hordas.texto() if Game.hordas != null else ""
	if _t_armas > 0.0:
		_t_armas -= delta
		lbl_armas.visible = _t_armas > 0.0
		_marcador(j, m.punto_ruta())

	# Avisos encadenados.
	if not _avisos.is_empty():
		_t_aviso -= delta
		lbl_aviso.text = _avisos[0]
		lbl_aviso.modulate.a = clampf(_t_aviso * 2.0, 0.0, 1.0)
		if _t_aviso <= 0.0:
			_avisos.pop_front()
			_t_aviso = 2.2
	else:
		lbl_aviso.text = ""

	if panel_dialogo.visible:
		_t_dialogo -= delta
		if _t_dialogo <= 0.0:
			_siguiente_dialogo()


func _marcador(j: Node3D, punto: Variant) -> void:
	if punto == null or j.muerto or j.bloqueado:
		marcador.visible = false
		flecha.visible = false
		return
	var cam: Camera3D = j.camara
	var p: Vector3 = punto + Vector3(0, 1.2, 0)
	var dist := j.global_position.distance_to(punto)
	var tam := raiz.size
	var centro := tam / 2
	var delante := (-cam.global_basis.z).dot((p - cam.global_position).normalized()) > 0.0
	var pantalla := cam.unproject_position(p) if delante else Vector2(-1, -1)
	var margen := 40.0
	var dentro := delante and pantalla.x > margen and pantalla.x < tam.x - margen \
		and pantalla.y > margen and pantalla.y < tam.y - margen
	if dentro:
		marcador.visible = true
		flecha.visible = false
		marcador.position = pantalla
		lbl_marcador.text = "%d m" % int(dist)
	else:
		marcador.visible = false
		flecha.visible = true
		# Dirección del objetivo relativa a la cámara, proyectada al borde de la pantalla.
		var local := cam.global_transform.affine_inverse() * p
		var d := Vector2(local.x, -local.y)
		if local.z > 0.0:
			d = Vector2(local.x, 0.0)
			if absf(d.x) < 0.01:
				d.x = 1.0
		d = d.normalized()
		var radio := minf(centro.x, centro.y) - 50.0
		flecha.position = centro + d * radio
		flecha.angulo = d.angle()
		flecha.queue_redraw()



# --- Sangre en la pantalla -----------------------------------------------------------

const EfectosScript := preload("res://scripts/efectos.gd")


func sangre_pantalla(fuerza := 1.0) -> void:
	var tam := raiz.size
	for k in int(1 + fuerza * 2):
		var t := TextureRect.new()
		t.texture = EfectosScript.textura_mancha()
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var lado := randf_range(180, 380) * fuerza
		t.size = Vector2(lado, lado)
		t.pivot_offset = t.size / 2
		t.rotation = randf() * TAU
		# Hacia los bordes, donde no tapa el centro de la mira.
		var borde := Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))
		borde = borde.normalized() * randf_range(0.28, 0.5)
		t.position = tam * (Vector2(0.5, 0.5) + borde) - t.size / 2
		t.modulate = Color(0.55, 0.0, 0.0, 0.85)
		raiz.add_child(t)
		raiz.move_child(t, 2)
		var tw := t.create_tween()
		tw.set_parallel(true)
		tw.tween_property(t, "position:y", t.position.y + randf_range(30, 90), 3.0)
		tw.tween_property(t, "modulate:a", 0.0, 3.0).set_delay(1.0)
		tw.chain().tween_callback(t.queue_free)


func sangre_muerte() -> void:
	sangre_pantalla(1.6)
	sangre_pantalla(1.6)
	var velo := ColorRect.new()
	velo.color = Color(0.35, 0.0, 0.0, 0.0)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(velo)
	velo.create_tween().tween_property(velo, "color:a", 0.6, 1.4)



## Lista lo que se lleva: armas con sus balas y el arma cuerpo a cuerpo.
func mostrar_armas(j: Node) -> void:
	var lineas := ["LO QUE LLEVAS:"]
	var n := 1
	for id in j.ORDEN:
		if id in j.armas:
			var balas: int = j.cargador.get(id, 0) + j.reserva.get(id, 0)
			lineas.append("[%d] %s   %s" % [n, j.ARMAS[id].nombre, ("%d balas" % balas) if balas > 0 else "SIN BALAS"])
		n += 1
	lineas.append("[V] %s" % j.CUERPO[j.cuerpo].nombre)
	lbl_armas.text = "\n".join(lineas)
	lbl_armas.visible = true
	_t_armas = 4.0



## Quita el velo rojo de la muerte (al reaparecer en red).
func limpiar_sangre() -> void:
	for n in raiz.get_children():
		if n is ColorRect and n.color.r > 0.3 and n.color.g < 0.05:
			n.queue_free()


func _exit_tree() -> void:
	# Las barras viejas no están en el árbol: hay que soltarlas a mano.
	for n in [lbl_vida, barra_vida, barra_res, lbl_botiquines, lbl_arma, lbl_municion]:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
