extends Control
## Panel de estado (abajo a la izquierda): insignia del héroe, barra de salud por segmentos con relieve,
## estela blanca del último golpe, barra de energía y fichas de botiquines y molotov.

const ANCHO := 340.0
const ALTO := 104.0
const INCLINA := 10.0          # px que se corre la barra arriba (barras "en cursiva")
const SEGMENTOS := 10

var _estela := 1.0             # fracción de vida que se ve en blanco tras un golpe
var _vida_antes := -1.0
var _t_estela := 0.0
var _fuente: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ANCHO, ALTO)
	_fuente = ThemeDB.fallback_font


func _process(delta: float) -> void:
	var j := Game.player
	if j == null:
		return
	var f: float = clampf(j.vida / maxf(j.vida_max, 1.0), 0.0, 1.0)
	if _vida_antes < 0.0:
		_vida_antes = f
		_estela = f
	if f < _vida_antes:
		_t_estela = 0.6            # espera un momento y luego la estela baja
	if f > _estela:
		_estela = f
	_vida_antes = f
	_t_estela -= delta
	if _t_estela <= 0.0:
		_estela = move_toward(_estela, f, delta * 0.6)
	queue_redraw()


## Color de la salud: verde sano, amarillo herido, rojo grave.
func _color_vida(f: float) -> Color:
	if f > 0.6:
		return Color(0.35, 0.9, 0.45).lerp(Color(0.95, 0.85, 0.25), (1.0 - f) / 0.4)
	return Color(0.95, 0.85, 0.25).lerp(Color(0.95, 0.18, 0.12), clampf((0.6 - f) / 0.45, 0.0, 1.0))


func _draw() -> void:
	var j := Game.player
	if j == null:
		return
	var f: float = clampf(j.vida / maxf(j.vida_max, 1.0), 0.0, 1.0)
	var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	# Placa de fondo: vidrio oscuro inclinado con borde claro arriba (como una placa con relieve).
	var placa := _paralelo(Rect2(0, 6, ANCHO, ALTO - 12), INCLINA)
	draw_colored_polygon(_desplazar(placa, Vector2(3, 4)), Color(0, 0, 0, 0.35))   # sombra
	draw_colored_polygon(placa, Color(0.05, 0.06, 0.08, 0.72))
	draw_polyline(_cerrar(placa), Color(1, 1, 1, 0.08), 1.5)
	draw_line(placa[0], placa[1], Color(1, 1, 1, 0.22), 1.5)

	# Insignia del héroe: círculo con iniciales y aro del color de la salud.
	var c := Vector2(48, ALTO / 2.0)
	var col := _color_vida(f)
	draw_circle(c + Vector2(2, 3), 34, Color(0, 0, 0, 0.45))
	draw_circle(c, 34, Color(0.09, 0.1, 0.12))
	draw_circle(c, 30, Color(0.14, 0.15, 0.18))
	draw_circle(c + Vector2(0, -8), 22, Color(1, 1, 1, 0.05))                    # brillo de cristal
	draw_arc(c, 32, -PI / 2, -PI / 2 + TAU * f, 48, col, 4.0, true)              # aro de salud
	draw_arc(c, 32, -PI / 2 + TAU * f, -PI / 2 + TAU, 48, Color(1, 1, 1, 0.08), 4.0, true)
	var h: Dictionary = Game.heroe if not Game.heroe.is_empty() else Game.HEROES[0]
	var ini := _iniciales(String(h.get("nombre", "?")))
	draw_string(_fuente, c + Vector2(-30, 9), ini, HORIZONTAL_ALIGNMENT_CENTER, 60, 24, Color(0.95, 0.95, 0.95))

	# Salud: número grande y barra por segmentos.
	var x0 := 96.0
	draw_string(_fuente, Vector2(x0 + 4, 32), "%d" % ceili(j.vida), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1))
	draw_string(_fuente, Vector2(x0 + 52, 31), "SALUD", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.78, 0.82))
	var barra := Rect2(x0, 40, ANCHO - x0 - 22, 20)
	_barra_segmentos(barra, f, _estela, col, f < 0.3, pulso)

	# Energía (correr): barra fina celeste.
	var e: float = clampf(j.resistencia / 100.0, 0.0, 1.0)
	var barra_e := Rect2(x0, 66, ANCHO - x0 - 30, 7)
	var fondo_e := _paralelo(barra_e, 4.0)
	draw_colored_polygon(fondo_e, Color(0, 0, 0, 0.55))
	if e > 0.0:
		var lleno_e := _paralelo(Rect2(barra_e.position, Vector2(barra_e.size.x * e, barra_e.size.y)), 4.0)
		var ce := Color(0.35, 0.8, 1.0) if not j._agotado else Color(0.9, 0.45, 0.3)
		_degradado(lleno_e, ce.lightened(0.3), ce.darkened(0.25))

	# Fichas: botiquines [H] y molotov [G].
	var y := 80.0
	_ficha(Vector2(x0, y), "botiquin", j.botiquines, "H", Color(0.95, 0.3, 0.3))
	if j.molotovs > 0:
		_ficha(Vector2(x0 + 92, y), "molotov", j.molotovs, "G", Color(1.0, 0.6, 0.2))


## Barra de salud: segmentos inclinados con degradado (luz arriba, sombra abajo), brillo y estela.
func _barra_segmentos(r: Rect2, f: float, estela: float, col: Color, grave: bool, pulso: float) -> void:
	var hueco := 3.0
	var ancho_seg := (r.size.x - hueco * (SEGMENTOS - 1)) / SEGMENTOS
	for i in SEGMENTOS:
		var x := r.position.x + i * (ancho_seg + hueco)
		var seg := Rect2(x, r.position.y, ancho_seg, r.size.y)
		var desde := float(i) / SEGMENTOS
		var hasta := float(i + 1) / SEGMENTOS
		var poly := _paralelo(seg, 6.0)
		draw_colored_polygon(_desplazar(poly, Vector2(1.5, 2.5)), Color(0, 0, 0, 0.4))
		draw_colored_polygon(poly, Color(0.12, 0.12, 0.14, 0.9))
		# Estela blanca del golpe (se ve detrás de lo que queda).
		var lleno_estela := clampf((estela - desde) / (hasta - desde), 0.0, 1.0)
		if lleno_estela > 0.0:
			var pe := _paralelo(Rect2(seg.position, Vector2(seg.size.x * lleno_estela, seg.size.y)), 6.0 * lleno_estela)
			draw_colored_polygon(pe, Color(1, 1, 1, 0.75))
		var lleno := clampf((f - desde) / (hasta - desde), 0.0, 1.0)
		if lleno > 0.0:
			var pl := _paralelo(Rect2(seg.position, Vector2(seg.size.x * lleno, seg.size.y)), 6.0 * lleno)
			var c := col.lightened(0.25 * pulso) if grave else col
			_degradado(pl, c.lightened(0.35), c.darkened(0.35))
			# Brillo de plástico en la parte de arriba.
			var brillo := _paralelo(Rect2(seg.position + Vector2(0, 2), Vector2(seg.size.x * lleno, 4)), 1.2 * lleno)
			draw_colored_polygon(brillo, Color(1, 1, 1, 0.28))
		draw_polyline(_cerrar(poly), Color(0, 0, 0, 0.7), 1.0)
	# Resplandor rojo cuando queda poca vida.
	if grave:
		var g := _paralelo(r.grow(3.0), 6.0)
		draw_polyline(_cerrar(g), Color(1, 0.15, 0.1, 0.35 + 0.4 * pulso), 2.0)


func _ficha(p: Vector2, tipo: String, n: int, tecla: String, col: Color) -> void:
	var r := Rect2(p, Vector2(84, 20))
	var poly := _paralelo(r, 5.0)
	draw_colored_polygon(poly, Color(0, 0, 0, 0.5))
	draw_polyline(_cerrar(poly), Color(col.r, col.g, col.b, 0.5), 1.2)
	var ic := p + Vector2(15, 10)
	if tipo == "botiquin":
		draw_rect(Rect2(ic - Vector2(7, 6), Vector2(14, 12)), col)
		draw_rect(Rect2(ic - Vector2(1.5, 4.5), Vector2(3, 9)), Color.WHITE)
		draw_rect(Rect2(ic - Vector2(4.5, 1.5), Vector2(9, 3)), Color.WHITE)
	else:
		draw_rect(Rect2(ic + Vector2(-3.5, -2), Vector2(7, 9)), Color(0.35, 0.6, 0.3))      # botella
		draw_rect(Rect2(ic + Vector2(-1.5, -6), Vector2(3, 4)), Color(0.35, 0.6, 0.3))
		draw_circle(ic + Vector2(0, -8), 3.0, col)                                           # trapo encendido
	draw_string(_fuente, p + Vector2(28, 15), "x%d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1))
	draw_string(_fuente, p + Vector2(58, 15), "[%s]" % tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.72, 0.75))


# --- Utilidades de dibujo -----------------------------------------------------------------------

## Rectángulo "en cursiva": la parte de arriba corrida a la derecha.
func _paralelo(r: Rect2, inc: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(inc, 0), Vector2(r.end.x + inc, r.position.y),
		r.end, Vector2(r.position.x, r.end.y)])


func _desplazar(poly: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var r := PackedVector2Array()
	for p in poly:
		r.append(p + d)
	return r


func _cerrar(poly: PackedVector2Array) -> PackedVector2Array:
	var r := poly.duplicate()
	r.append(poly[0])
	return r


## Relleno con degradado vertical (arriba claro, abajo oscuro): da volumen.
func _degradado(poly: PackedVector2Array, arriba: Color, abajo: Color) -> void:
	draw_polygon(poly, PackedColorArray([arriba, arriba, abajo, abajo]))


func _iniciales(nombre: String) -> String:
	var partes := nombre.split(" ", false)
	if partes.size() == 1:
		return nombre.left(2).to_upper()
	return (partes[0].left(1) + partes[1].left(1)).to_upper()
