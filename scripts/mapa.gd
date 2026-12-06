extends Control
## Mapa grande e inventario: se ve mientras se mantiene [Tab]. A la derecha el mapa del nivel con los
## lugares importantes, el objetivo, los amigos y los vehículos; a la izquierda lo que se lleva encima.

const NOMBRES := {
	"casa": "Refugio", "hospital": "Hospital", "comisaria": "Comisaría", "plaza": "Plaza Venezuela",
	"planta": "Planta Química", "gasolinera": "Estación de servicio", "torre": "Torre", "petare": "Petare",
	"helipuerto": "Helipuerto", "deposito": "Depósito", "hangar2": "Hangar 2", "puesto": "Puesto militar",
	"detonador": "Detonador", "obelisco": "Obelisco", "metro": "Metro", "plataforma": "Plataforma",
	"puente": "Puente", "llegada": "Llegada", "salida": "Avenida", "hangar": "Hangar", "farmacia": "Farmadetodo", "macarepa": "MacArepa",
}

var _fuente: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuente = ThemeDB.fallback_font
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _process(_delta: float) -> void:
	var j := Game.player
	var ver: bool = (Input.is_physical_key_pressed(KEY_TAB) or Game.has_meta("ver_mapa")) and j != null and not j.muerto and Game.world != null
	if ver != visible:
		visible = ver
		if ver:
			move_to_front()   # por encima del resto de la pantalla
	if visible:
		position = Vector2.ZERO
		size = get_viewport().get_visible_rect().size   # pantalla completa (el ancla no basta dentro del HUD)
		queue_redraw()


## Límites del mapa del nivel (x0, z0, x1, z1).
func _limites() -> Rect2:
	match Game.world.nivel:
		"caracas":
			return Rect2(-105, -105, 210, 210)
		"maracay":
			return Rect2(-115, -125, 230, 250)
		"angostura":
			return Rect2(-105, -145, 210, 290)
	# Escenarios reales: un cuadro que abarca todos los lugares de la misión.
	var r := Rect2(Vector2(Game.player.global_position.x, Game.player.global_position.z), Vector2.ZERO)
	for v in Game.world.locs.values():
		if v is Vector3:
			r = r.expand(Vector2(v.x, v.z))
	return r.grow(40.0)


func _draw() -> void:
	var tam := size
	draw_rect(Rect2(Vector2.ZERO, tam), Color(0, 0, 0, 0.72))
	var lado := minf(tam.y - 120.0, tam.x * 0.55)
	var area := Rect2(Vector2(tam.x - lado - 50.0, 70.0), Vector2(lado, lado))
	draw_rect(area, Color(0.08, 0.09, 0.08, 0.95))
	draw_rect(area, Color(0.7, 0.7, 0.65, 0.8), false, 2.0)
	var lim := _limites()
	var esc := minf(area.size.x / lim.size.x, area.size.y / lim.size.y)
	var a_mapa := func(p: Vector3) -> Vector2:
		return area.position + (Vector2(p.x, p.z) - lim.position) * esc
	# Calles y el Guaire en Caracas.
	if Game.world.nivel == "caracas":
		for k in Game.world.CALLES:
			var color := Color(0.25, 0.75, 0.3, 0.9) if is_equal_approx(k, Game.world.CANAL_Z) else Color(0.42, 0.42, 0.42)
			draw_line(a_mapa.call(Vector3(-100, 0, k)), a_mapa.call(Vector3(100, 0, k)), color, 8.0 * esc + 2.0)
			draw_line(a_mapa.call(Vector3(k, 0, -100)), a_mapa.call(Vector3(k, 0, 100)), Color(0.42, 0.42, 0.42), 8.0 * esc + 2.0)
	if Game.world.nivel == "maracay":
		var pista_a: Vector2 = a_mapa.call(Vector3(-110, 0, -75))
		var pista_b: Vector2 = a_mapa.call(Vector3(110, 0, -45))
		draw_rect(Rect2(pista_a, pista_b - pista_a), Color(0.35, 0.35, 0.36))
		var plat_a: Vector2 = a_mapa.call(Vector3(-95, 0, -35))
		var plat_b: Vector2 = a_mapa.call(Vector3(55, 0, 55))
		draw_rect(Rect2(plat_a, plat_b - plat_a), Color(0.25, 0.25, 0.24))
	elif Game.world.nivel == "angostura":
		var rio_a: Vector2 = a_mapa.call(Vector3(-105, 0, -55))
		var rio_b: Vector2 = a_mapa.call(Vector3(105, 0, 55))
		draw_rect(Rect2(rio_a, rio_b - rio_a), Color(0.35, 0.25, 0.12))
		draw_line(a_mapa.call(Vector3(0, 0, -105)), a_mapa.call(Vector3(0, 0, 105)), Color(0.9, 0.45, 0.15), 14.0 * esc + 2.0)
	# Lugares importantes.
	for clave in NOMBRES:
		var v = Game.world.locs.get(clave)
		if v is Vector3:
			var p: Vector2 = a_mapa.call(v)
			if area.has_point(p):
				draw_circle(p, 4.0, Color(0.9, 0.9, 0.85))
				draw_string(_fuente, p + Vector2(7, 5), NOMBRES[clave], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.9, 0.9, 0.85))
	# Vehículos (azul), amigos (verde), objetivo (amarillo).
	for n in Game.world.objetos.get_children():
		if n.has_method("gasolina") and not n.roto:
			draw_rect(Rect2(a_mapa.call(n.global_position) - Vector2(4, 4), Vector2(8, 8)), Color(0.35, 0.65, 1.0))
	for amigo in get_tree().get_nodes_in_group("aliados"):
		draw_circle(a_mapa.call(amigo.global_position), 5.0, Color(0.4, 1.0, 0.5))
	# Compañeros de la partida en red: punto grande con su nombre.
	for c in get_tree().get_nodes_in_group("companeros"):
		var pc: Vector2 = a_mapa.call(c.global_position)
		draw_circle(pc, 7.0, Color(0.3, 0.9, 1.0) if not c.muerto else Color(1.0, 0.35, 0.3))
		draw_string(_fuente, pc + Vector2(9, 5), c.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.6, 0.95, 1.0))
	if Game.missions != null:
		var destino = Game.missions.punto_ruta()
		if destino != null:
			var q: Vector2 = a_mapa.call(destino)
			var r := 9.0
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0)]), Color(1.0, 0.85, 0.2))
	# El jugador: flecha blanca hacia donde mira.
	var j := Game.player
	var c: Vector2 = a_mapa.call(j.global_position)
	var adelante := -j.global_basis.z
	var d := Vector2(adelante.x, adelante.z).normalized()
	var perp := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([c + d * 12.0, c - d * 7.0 + perp * 7.0, c - d * 3.0, c - d * 7.0 - perp * 7.0]), Color.WHITE)
	draw_string(_fuente, Vector2(area.position.x, area.position.y - 14), "MAPA — " + Game.missions.titulo_actual() if Game.missions else "MAPA",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.85, 0.35))
	# Inventario a la izquierda.
	var y := 90.0
	var x := 60.0
	draw_string(_fuente, Vector2(x, y), "LO QUE LLEVAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.85, 0.35))
	y += 36.0
	var n_arma := 1
	for id in j.ORDEN:
		if id in j.armas:
			var balas: int = j.cargador.get(id, 0) + j.reserva.get(id, 0)
			draw_string(_fuente, Vector2(x, y), "[%d] %s — %s" % [n_arma, j.ARMAS[id].nombre, ("%d balas" % balas) if balas > 0 else "sin balas"],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.95, 0.95) if balas > 0 else Color(0.9, 0.5, 0.45))
			y += 28.0
		n_arma += 1
	draw_string(_fuente, Vector2(x, y), "[V] %s" % j.CUERPO[j.cuerpo].nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.95, 0.95))
	y += 28.0
	draw_string(_fuente, Vector2(x, y), "[H] Botiquines: %d" % j.botiquines, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.6, 0.6))
	y += 28.0
	draw_string(_fuente, Vector2(x, y), "[G] Molotov: %d" % j.molotovs, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.7, 0.35))
	y += 44.0
	draw_string(_fuente, Vector2(x, y), "OBJETOS DE LA MISIÓN", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.85, 0.35))
	y += 32.0
	if j.objetos.is_empty():
		draw_string(_fuente, Vector2(x, y), "(nada por ahora)", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.7, 0.7))
	for o in j.objetos:
		draw_string(_fuente, Vector2(x, y), "• " + String(o).replace("_", " ").capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.9, 0.9, 0.9))
		y += 26.0
	draw_string(_fuente, Vector2(x, tam.y - 40.0), "Suelta [Tab] para volver", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 0.7, 0.7))
