extends Control
## Indicador de dónde viene el daño: un arco rojo alrededor del centro de la pantalla que apunta hacia
## lo que te pegó (aunque esté detrás) y se apaga en un segundo. Si el atacante se mueve, el arco lo sigue.

const DURA := 1.2
const RADIO := 150.0
const ABRE := 0.42   # media apertura del arco (rad)

var _golpes: Array = []   # [posición del atacante, tiempo restante]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func golpe(desde: Vector3) -> void:
	# Si ya hay uno casi en la misma dirección, se reaviva en vez de apilar arcos.
	for g in _golpes:
		if (g[0] as Vector3).distance_to(desde) < 1.5:
			g[0] = desde
			g[1] = DURA
			return
	_golpes.append([desde, DURA])
	if _golpes.size() > 6:
		_golpes.pop_front()


func _process(delta: float) -> void:
	if _golpes.is_empty():
		return
	for g in _golpes:
		g[1] -= delta
	_golpes = _golpes.filter(func(g): return g[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	var j := Game.player
	if j == null or j.muerto:
		return
	var c := get_viewport_rect().size / 2.0
	for g in _golpes:
		var local: Vector3 = j.global_basis.inverse() * ((g[0] as Vector3) - j.global_position)
		var ang := atan2(local.x, -local.z) - PI / 2.0   # 0 = adelante (arriba en la pantalla)
		var a: float = clampf(g[1] / DURA, 0.0, 1.0)
		# Arco grueso con borde brillante por dentro.
		draw_arc(c, RADIO, ang - ABRE, ang + ABRE, 24, Color(0.6, 0.0, 0.0, 0.45 * a), 16.0, true)
		draw_arc(c, RADIO - 7.0, ang - ABRE * 0.8, ang + ABRE * 0.8, 24, Color(1.0, 0.15, 0.1, 0.85 * a), 4.0, true)
		# Punta hacia afuera, en el centro del arco.
		var d := Vector2(cos(ang), sin(ang))
		var lado := Vector2(-d.y, d.x)
		var p := c + d * (RADIO + 12.0)
		draw_colored_polygon(PackedVector2Array([p + d * 10.0, p + lado * 8.0, p - lado * 8.0]), Color(1.0, 0.15, 0.1, 0.8 * a))
