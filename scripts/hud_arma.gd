extends Control
## Panel del arma (abajo a la derecha), con el mismo estilo que el de salud: placa inclinada, nombre del
## arma, balas en el cargador en grande, reserva, una fila de "balas" del cargador y aviso de recarga.
## Manejando muestra la gasolina; sin arma de fuego, el arma cuerpo a cuerpo.

const PlayerScript := preload("res://scripts/player.gd")
const ANCHO := 300.0
const ALTO := 96.0

var _fuente: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ANCHO, ALTO)
	_fuente = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var j := Game.player
	if j == null:
		return
	var placa := _paralelo(Rect2(0, 6, ANCHO, ALTO - 12), 10.0)
	draw_colored_polygon(_desplazar(placa, Vector2(3, 4)), Color(0, 0, 0, 0.35))
	draw_colored_polygon(placa, Color(0.05, 0.06, 0.08, 0.72))
	draw_line(placa[0], placa[1], Color(1, 1, 1, 0.22), 1.5)
	var der := ANCHO - 18.0
	if j.vehiculo != null and is_instance_valid(j.vehiculo):
		var g: float = clampf(j.vehiculo.gasolina(), 0.0, 1.0)
		_titulo(("MOTO" if j.vehiculo.moto else "CARRO") + "  ·  [E] bajarte", der)
		draw_string(_fuente, Vector2(der - 150, 58), "%d%%" % ceili(g * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 150, 34, Color(1, 1, 1))
		_barra(Rect2(26, 66, ANCHO - 60, 9), g, Color(1.0, 0.6, 0.2) if g < 0.25 else Color(0.35, 0.8, 1.0))
		draw_string(_fuente, Vector2(26, 60), "GASOLINA", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.72, 0.75))
		return
	if j.actual == "":
		_titulo(String(j.CUERPO[j.cuerpo].nombre).to_upper() + "  ·  [V] golpear", der)
		draw_string(_fuente, Vector2(26, 64), "Sin arma de fuego", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.82, 0.85))
		return
	var a: Dictionary = PlayerScript.ARMAS[j.actual]
	var en_cargador: int = j.cargador[j.actual]
	var reserva: int = j.reserva[j.actual]
	_titulo(String(a.nombre).to_upper(), der)
	var poco := en_cargador <= maxi(int(a.cargador * 0.25), 1)
	var col := Color(1.0, 0.4, 0.3) if poco else Color(1, 1, 1)
	draw_string(_fuente, Vector2(der - 190, 62), "%d" % en_cargador, HORIZONTAL_ALIGNMENT_RIGHT, 130, 40, col)
	draw_string(_fuente, Vector2(der - 58, 60), "/ %d" % reserva, HORIZONTAL_ALIGNMENT_LEFT, 60, 18, Color(0.75, 0.78, 0.82))
	# Balas del cargador: rayitas (hasta 30; las MAC-10 en grupos).
	var n: int = a.cargador
	var cada := 1 if n <= 30 else int(ceil(n / 30.0))
	var cuantas := int(ceil(float(n) / cada))
	var llenas := int(ceil(float(en_cargador) / cada))
	var ancho := minf(7.0, (ANCHO - 70.0) / cuantas)
	for i in cuantas:
		var x := 30.0 + i * ancho
		var r := Rect2(x, 70, maxf(ancho - 2.0, 1.5), 12)
		var c := Color(0.95, 0.8, 0.35) if i < llenas else Color(1, 1, 1, 0.12)
		draw_colored_polygon(_paralelo(r, 2.0), c)
	if j._recargando > 0.0:
		var f: float = 1.0 - j._recargando / float(a.recarga)
		var pulso := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.012)
		draw_string(_fuente, Vector2(26, 60), "RECARGANDO", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.85, 0.3, pulso))
		_barra(Rect2(26, 86, ANCHO - 60, 4), clampf(f, 0.0, 1.0), Color(1, 0.85, 0.3))
	elif en_cargador == 0 and reserva > 0:
		draw_string(_fuente, Vector2(26, 60), "[R] RECARGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.45, 0.35))


func _titulo(texto: String, der: float) -> void:
	draw_string(_fuente, Vector2(der - 260, 28), texto, HORIZONTAL_ALIGNMENT_RIGHT, 260, 14, Color(0.78, 0.8, 0.84))


func _barra(r: Rect2, f: float, col: Color) -> void:
	draw_colored_polygon(_paralelo(r, 4.0), Color(0, 0, 0, 0.55))
	f = clampf(f, 0.0, 1.0)
	if f > 0.0:
		var p := _paralelo(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), 4.0)
		draw_polygon(p, PackedColorArray([col.lightened(0.3), col.lightened(0.3), col.darkened(0.25), col.darkened(0.25)]))


func _paralelo(r: Rect2, inc: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(inc, 0), Vector2(r.end.x + inc, r.position.y),
		r.end, Vector2(r.position.x, r.end.y)])


func _desplazar(poly: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var r := PackedVector2Array()
	for p in poly:
		r.append(p + d)
	return r
