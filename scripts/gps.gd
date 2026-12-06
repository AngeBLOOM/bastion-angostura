extends Control
## GPS en 3D (arriba a la derecha), como un navegador de carro: el mapa se ve inclinado en perspectiva
## hacia donde mira el jugador, con las calles, la ruta brillante hasta el objetivo (por la malla de
## navegación), un pin parado en el destino, los zombis y los amigos, y una brújula arriba.

const ANCHO := 236.0
const ALTO := 196.0
const ALCANCE := 70.0      # metros hacia adelante que se ven hasta el horizonte
const INCLINACION := 0.95  # rad: cuánto se acuesta el mapa (0 = visto desde arriba)
const CAMARA := 2.4        # distancia de la cámara (más chica = más perspectiva)
const ESCALA := 220.0      # px por "unidad" de mapa en el plano del jugador

var _ruta: PackedVector3Array = []
var _t_ruta := 0.0
var _t_dibujo := 0.0
var _fuente: Font
var _pantalla := Rect2(8, 30, ANCHO - 16, ALTO - 64)   # la "pantalla" del GPS dentro del marco
var _centro := Vector2.ZERO                              # dónde queda el jugador
var _lienzo: Control          # la pantalla del mapa: recorta lo que se sale del borde
var _c: CanvasItem            # dónde se está dibujando el mapa ahora mismo
var _edificios: Array = []    # [Rect2 (x, z), alto] de los edificios del nivel, para dibujarlos en 3D
var _nivel_edificios := 0     # id del mundo del que se sacaron


## La pantalla del GPS: un Control que recorta, y que le pide al GPS que dibuje el mapa en él.
class Lienzo extends Control:
	var gps: Node

	func _draw() -> void:
		gps._dibujar_mapa(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuente = ThemeDB.fallback_font
	_centro = Vector2(_pantalla.get_center().x, _pantalla.end.y - 26)
	_lienzo = Lienzo.new()
	_lienzo.gps = self
	_lienzo.position = _pantalla.position
	_lienzo.size = _pantalla.size
	_lienzo.clip_contents = true
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lienzo)


func _process(delta: float) -> void:
	var j := Game.player
	visible = j != null and not j.muerto and not j.bloqueado and Game.missions != null
	if not visible:
		return
	_t_ruta -= delta
	if _t_ruta <= 0.0:
		_t_ruta = 0.5
		_calcular_ruta()
	_t_dibujo -= delta
	if _t_dibujo <= 0.0:
		_t_dibujo = 0.05
		queue_redraw()
		_lienzo.queue_redraw()


func _calcular_ruta() -> void:
	_ruta.clear()
	var destino = Game.missions.punto_ruta()
	if destino == null:
		return
	var j := Game.player
	var mapa := j.get_world_3d().navigation_map
	if Game.world.nav != null and Game.world.nav.navigation_mesh != null and NavigationServer3D.map_get_iteration_id(mapa) > 0:
		_ruta = NavigationServer3D.map_get_path(mapa, j.global_position, destino, true)
	if _ruta.size() < 2:
		_ruta = PackedVector3Array([j.global_position, destino])   # sin calles conocidas: en línea recta


## Del mundo al plano del jugador (metros): x a la derecha, y negativo = adelante.
func _plano(p: Vector3) -> Vector2:
	var j := Game.player
	var local: Vector3 = j.global_basis.inverse() * (p - j.global_position)
	return Vector2(local.x, local.z)


## Del plano a la pantalla con perspectiva: lo de adelante se achica y sube hacia el horizonte.
## Devuelve en z la escala de ese punto (para dibujar más chico lo lejano).
func _proyectar(m: Vector2) -> Vector3:
	var u := m / ALCANCE                       # 1 = horizonte
	var y_rot := u.y * cos(INCLINACION)
	var z_rot := u.y * sin(INCLINACION)        # adelante (u.y < 0) se aleja de la cámara
	var s := CAMARA / maxf(CAMARA - z_rot, 0.2)
	var p := _centro + Vector2(u.x * s, y_rot * s) * ESCALA
	return Vector3(p.x, p.y, s)


func _a_pantalla(p: Vector3) -> Vector3:
	return _proyectar(_plano(p))


func _dentro(p: Vector2) -> bool:
	return _pantalla.grow(-2).has_point(p)


func _draw() -> void:
	var j := Game.player
	if j == null or Game.missions == null:
		return
	# Marco: carcasa oscura con bisel (luz arriba, sombra abajo) y la pantalla de vidrio.
	var marco := Rect2(0, 0, ANCHO, ALTO)
	_caja_redondeada(Rect2(marco.position + Vector2(3, 5), marco.size), 14, Color(0, 0, 0, 0.45))
	_caja_redondeada(marco, 14, Color(0.07, 0.08, 0.1, 0.92))
	_caja_redondeada(marco.grow(-2), 12, Color(0.12, 0.13, 0.16, 0.9))
	draw_line(Vector2(14, 2), Vector2(ANCHO - 14, 2), Color(1, 1, 1, 0.18), 1.5)
	var destino = Game.missions.punto_ruta()
	var dist := 0.0
	if destino != null:
		dist = Vector2(destino.x - j.global_position.x, destino.z - j.global_position.z).length()
	_brujula(j)
	# Abajo: distancia grande y lo que hay que hacer.
	var barra := Rect2(8, ALTO - 30, ANCHO - 16, 24)
	_caja_redondeada(barra, 8, Color(0, 0, 0, 0.45))
	if destino != null:
		var texto := ("%d m" % int(dist)) if dist < 1000.0 else ("%.1f km" % (dist / 1000.0))
		draw_string(_fuente, Vector2(barra.position.x + 10, barra.position.y + 18), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.88, 0.4))
		var obj: String = Game.missions.texto_objetivo()
		if obj.length() > 26:
			obj = obj.left(25) + "…"
		draw_string(_fuente, Vector2(barra.position.x + 78, barra.position.y + 17), obj, HORIZONTAL_ALIGNMENT_LEFT, barra.size.x - 84, 12, Color(0.85, 0.88, 0.92))


## Dibuja el mapa en perspectiva dentro de la pantalla (lo llama el Lienzo).
func _dibujar_mapa(lienzo: Control) -> void:
	var j := Game.player
	if j == null or Game.world == null or Game.missions == null:
		return
	_c = lienzo
	_c.draw_set_transform(-_pantalla.position)   # mismas coordenadas que el marco
	var t := Time.get_ticks_msec() / 1000.0
	# Pantalla: degradado de noche (horizonte más claro).
	_c.draw_polygon(PackedVector2Array([_pantalla.position, Vector2(_pantalla.end.x, _pantalla.position.y), _pantalla.end,
		Vector2(_pantalla.position.x, _pantalla.end.y)]),
		PackedColorArray([Color(0.1, 0.16, 0.24), Color(0.1, 0.16, 0.24), Color(0.03, 0.05, 0.08), Color(0.03, 0.05, 0.08)]))
	_cuadricula()
	# Calles de Caracas y el Guaire (en los otros niveles basta la ruta).
	if Game.world.nivel == "caracas":
		var calles: Array = Game.world.CALLES
		var mitad: float = Game.world.MITAD
		for k in calles:
			var guaire := is_equal_approx(k, Game.world.CANAL_Z)
			_via(Vector3(-mitad, 0, k), Vector3(mitad, 0, k), Color(0.15, 0.55, 0.3) if guaire else Color(0.32, 0.35, 0.4), 9.0)
			_via(Vector3(k, 0, -mitad), Vector3(k, 0, mitad), Color(0.32, 0.35, 0.4), 9.0)
	# Edificios en 3D (bloques con techo y paredes sombreadas), de lejos a cerca.
	_dibujar_edificios()
	# Ruta: halo ancho + línea brillante + flechitas que avanzan hacia el destino.
	if _ruta.size() >= 2:
		for i in _ruta.size() - 1:
			_tramo(_ruta[i], _ruta[i + 1], Color(1.0, 0.75, 0.1, 0.25), 9.0)
		for i in _ruta.size() - 1:
			_tramo(_ruta[i], _ruta[i + 1], Color(1.0, 0.85, 0.25, 0.95), 3.5)
		_flechas_ruta(t)
	# Zombis (rojo) y amigos (verde): puntos con sombra, más chicos a lo lejos.
	for z in Game.world.zombis.get_children():
		if z.is_in_group("zombis") and not z.muerto:
			_punto(z.global_position, Color(1, 0.22, 0.15), 3.2)
	for a in get_tree().get_nodes_in_group("aliados") + get_tree().get_nodes_in_group("companeros"):
		_punto(a.global_position, Color(0.4, 1.0, 0.55), 3.6)
	# Niebla hacia el horizonte (da profundidad).
	var arriba := _pantalla.position
	var h := 34.0
	_c.draw_polygon(PackedVector2Array([arriba, Vector2(_pantalla.end.x, arriba.y), Vector2(_pantalla.end.x, arriba.y + h), arriba + Vector2(0, h)]),
		PackedColorArray([Color(0.1, 0.16, 0.24, 1), Color(0.1, 0.16, 0.24, 1), Color(0.1, 0.16, 0.24, 0), Color(0.1, 0.16, 0.24, 0)]))
	# Destino: pin parado con sombra; si no se ve, flecha en el borde de la pantalla.
	var destino = Game.missions.punto_ruta()
	if destino != null:
		var q := _a_pantalla(destino)
		var pq := Vector2(q.x, q.y)
		var m_dest := _plano(destino)
		if m_dest.y < 18.0 and m_dest.y > -ALCANCE * 1.05 and _dentro(pq) and _dentro(pq - Vector2(0, 26 * q.z)):
			_pin(pq, q.z, t)
		else:
			_flecha_borde(m_dest)
	# El jugador: flecha 3D (dos caras) con sombra, siempre mirando hacia adelante.
	var c := _centro
	_c.draw_colored_polygon(PackedVector2Array([c + Vector2(2, -10), c + Vector2(10, 9), c + Vector2(2, 5), c + Vector2(-6, 9)]), Color(0, 0, 0, 0.5))
	_c.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(0, 3), c + Vector2(-9, 8)]), Color(0.75, 0.88, 1.0))
	_c.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(9, 8), c + Vector2(0, 3)]), Color(0.35, 0.6, 0.95))
	_c.draw_arc(c + Vector2(0, 2), 16, 0, TAU, 32, Color(0.4, 0.7, 1.0, 0.25 + 0.15 * sin(t * 3.0)), 2.0)


## Líneas de una cuadrícula en el piso (cada 10 m), para que se note la perspectiva.
func _cuadricula() -> void:
	var j := Game.player
	var base := Vector2(snappedf(j.global_position.x, 10.0), snappedf(j.global_position.z, 10.0))
	var col := Color(0.4, 0.6, 0.9, 0.07)
	for k in range(-9, 10):
		var x := base.x + k * 10.0
		var z := base.y + k * 10.0
		_tramo(Vector3(x, 0, base.y - 90), Vector3(x, 0, base.y + 90), col, 1.0)
		_tramo(Vector3(base.x - 90, 0, z), Vector3(base.x + 90, 0, z), col, 1.0)


## Una calle: borde oscuro y asfalto más claro (con ancho según la perspectiva).
func _via(a: Vector3, b: Vector3, color: Color, ancho: float) -> void:
	_tramo(a, b, Color(0.02, 0.03, 0.05, 0.9), ancho + 3.0, true)
	_tramo(a, b, color, ancho, true)


## Tramo a-b del mundo dibujado en perspectiva, cortado a la pantalla del GPS.
func _tramo(a: Vector3, b: Vector3, color: Color, ancho: float, por_profundidad := false) -> void:
	var p := _plano(a)
	var q := _plano(b)
	var pasos := maxi(int(p.distance_to(q) / 4.0), 1)
	var prev := _proyectar(p)
	var prev_ok := p.y < 18.0 and p.y > -ALCANCE * 1.05 and _dentro(Vector2(prev.x, prev.y))
	for i in range(1, pasos + 1):
		var m := p.lerp(q, float(i) / pasos)
		var s := _proyectar(m)
		var ok := m.y < 18.0 and m.y > -ALCANCE * 1.05 and _dentro(Vector2(s.x, s.y))
		if ok and prev_ok:
			var w := ancho * (s.z if por_profundidad else 1.0)
			_c.draw_line(Vector2(prev.x, prev.y), Vector2(s.x, s.y), color, maxf(w, 1.0))
		prev = s
		prev_ok = ok


## Flechitas que corren sobre la ruta hacia el destino.
func _flechas_ruta(t: float) -> void:
	var largo_total := 0.0
	var acum: Array[float] = [0.0]
	for i in _ruta.size() - 1:
		largo_total += _ruta[i].distance_to(_ruta[i + 1])
		acum.append(largo_total)
	var paso := 9.0
	var d := fmod(t * 8.0, paso)
	while d < minf(largo_total, ALCANCE * 1.3):
		var k := 0
		while k < acum.size() - 2 and acum[k + 1] < d:
			k += 1
		var tramo: float = maxf(acum[k + 1] - acum[k], 0.001)
		var pos: Vector3 = _ruta[k].lerp(_ruta[k + 1], (d - acum[k]) / tramo)
		var sig: Vector3 = _ruta[k].lerp(_ruta[k + 1], minf((d - acum[k] + 1.0) / tramo, 1.0))
		var a := _a_pantalla(pos)
		var b := _a_pantalla(sig)
		var pa := Vector2(a.x, a.y)
		var dir := Vector2(b.x, b.y) - pa
		if dir.length() > 0.01 and _dentro(pa) and _plano(pos).y < 18.0:
			dir = dir.normalized()
			var lado := Vector2(-dir.y, dir.x)
			var r := 4.0 * a.z
			_c.draw_colored_polygon(PackedVector2Array([pa + dir * r, pa - dir * r * 0.6 + lado * r, pa - dir * r * 0.2, pa - dir * r * 0.6 - lado * r]),
				Color(0.2, 0.12, 0.0, 0.9))
		d += paso


func _punto(p: Vector3, color: Color, r: float) -> void:
	var s := _a_pantalla(p)
	var m := _plano(p)
	if m.y > 18.0 or m.y < -ALCANCE * 1.05 or not _dentro(Vector2(s.x, s.y)):
		return
	var c := Vector2(s.x, s.y)
	var rr := r * clampf(s.z, 0.5, 1.4)
	_c.draw_circle(c + Vector2(1, 1.5), rr, Color(0, 0, 0, 0.5))
	_c.draw_circle(c, rr * 1.9, Color(color.r, color.g, color.b, 0.18))
	_c.draw_circle(c, rr, color)
	_c.draw_circle(c - Vector2(rr * 0.3, rr * 0.35), rr * 0.35, Color(1, 1, 1, 0.5))


## Pin del destino: sombra en el piso, palito y rombo que flota arriba y abajo.
func _pin(base: Vector2, s: float, t: float) -> void:
	var k := clampf(s, 0.6, 1.4)
	var alto := 24.0 * k + sin(t * 3.0) * 2.0
	var onda := fmod(t * 10.0, 8.0)
	_c.draw_set_transform(base - _pantalla.position, 0.0, Vector2(1.0, 0.4))
	_c.draw_circle(Vector2.ZERO, 7.0 * k, Color(0, 0, 0, 0.55))
	_c.draw_arc(Vector2.ZERO, 9.0 * k + onda, 0, TAU, 24, Color(1, 0.85, 0.2, 0.6 - onda / 14.0), 2.0)
	_c.draw_set_transform(-_pantalla.position)
	_c.draw_line(base, base - Vector2(0, alto), Color(1, 0.85, 0.2), 2.0)
	var top := base - Vector2(0, alto)
	var r := 7.0 * k
	_c.draw_colored_polygon(PackedVector2Array([top + Vector2(0, -r), top + Vector2(r, 0), top + Vector2(0, r)]), Color(1.0, 0.92, 0.4))
	_c.draw_colored_polygon(PackedVector2Array([top + Vector2(0, -r), top + Vector2(0, r), top + Vector2(-r, 0)]), Color(0.85, 0.6, 0.05))


## Destino fuera de la pantalla: flecha pegada al borde, en su dirección.
func _flecha_borde(m: Vector2) -> void:
	var dir := m.normalized()
	if dir == Vector2.ZERO:
		return
	var c := _centro + Vector2(0, -40)
	var r := _pantalla.grow(-12)
	var k := INF
	if absf(dir.x) > 0.001:
		k = minf(k, ((r.end.x if dir.x > 0 else r.position.x) - c.x) / dir.x)
	if absf(dir.y) > 0.001:
		k = minf(k, ((r.end.y if dir.y > 0 else r.position.y) - c.y) / dir.y)
	var p := c + dir * k
	var lado := Vector2(-dir.y, dir.x)
	_c.draw_colored_polygon(PackedVector2Array([p + dir * 9, p - dir * 6 + lado * 7, p - dir * 2, p - dir * 6 - lado * 7]), Color(1, 0.85, 0.2))


## Brújula de cinta arriba: los rumbos se corren al girar.
func _brujula(j: Node3D) -> void:
	var cinta := Rect2(8, 6, ANCHO - 16, 20)
	_caja_redondeada(cinta, 6, Color(0, 0, 0, 0.5))
	var fwd: Vector3 = -j.global_basis.z
	var rumbo := fposmod(rad_to_deg(atan2(fwd.x, -fwd.z)), 360.0)   # 0 = norte (-Z)
	var marcas := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SO", 270: "O", 315: "NO"}
	var px_grado := 1.6
	var cx := cinta.get_center().x
	for g in range(0, 360, 15):
		var dg := fposmod(g - rumbo + 180.0, 360.0) - 180.0
		var x := cx + dg * px_grado
		if x < cinta.position.x + 6 or x > cinta.end.x - 6:
			continue
		if marcas.has(g):
			var col := Color(1, 0.4, 0.3) if g == 0 else Color(0.92, 0.92, 0.95)
			draw_string(_fuente, Vector2(x - 12, cinta.position.y + 15), marcas[g], HORIZONTAL_ALIGNMENT_CENTER, 24, 12, col)
		else:
			draw_line(Vector2(x, cinta.end.y - 6), Vector2(x, cinta.end.y - 2), Color(1, 1, 1, 0.4), 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 4, cinta.end.y), Vector2(cx + 4, cinta.end.y), Vector2(cx, cinta.end.y - 5)]),
		Color(1, 0.85, 0.2))


func _caja_redondeada(r: Rect2, radio: float, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radio))
	draw_style_box(sb, r)



# --- Edificios en 3D -----------------------------------------------------------------------------

## Junta una vez por nivel las cajas de los edificios (lo que tiene más de 2,5 m de alto y planta de
## edificio, no muros largos ni el suelo).
func _recolectar_edificios() -> void:
	_edificios.clear()
	_nivel_edificios = Game.world.get_instance_id()
	for cs in Game.world.find_children("*", "CollisionShape3D", true, false):
		if cs.disabled or cs.shape == null:
			continue
		var cuerpo: Node = cs.get_parent()
		if not cuerpo is StaticBody3D:
			continue
		var caja := AABB()
		var sh = cs.shape
		if sh is BoxShape3D:
			caja = cs.global_transform * AABB(-sh.size / 2.0, sh.size)
		elif cuerpo.get_parent() is MeshInstance3D:
			var mi: MeshInstance3D = cuerpo.get_parent()
			caja = mi.global_transform * mi.get_aabb()
		elif sh is ConvexPolygonShape3D and not sh.points.is_empty():
			caja = AABB(sh.points[0], Vector3.ZERO)
			for q in sh.points:
				caja = caja.expand(q)
			caja = cs.global_transform * caja
		else:
			continue
		# Techos (casas por dentro hechas de paredes finas): el bloque va del piso al techo.
		var techo: bool = caja.position.y > 2.0 and caja.position.y < 12.0 and caja.size.y < 1.0 			and caja.size.x >= 4.0 and caja.size.z >= 4.0
		if not techo and (caja.end.y < 2.5 or caja.position.y > 1.5):
			continue
		if caja.size.x < 1.5 or caja.size.z < 1.5 or caja.size.x > 60.0 or caja.size.z > 60.0:
			continue
		_edificios.append([Rect2(caja.position.x, caja.position.z, caja.size.x, caja.size.z), minf(caja.end.y, 40.0)])


func _dibujar_edificios() -> void:
	if _nivel_edificios != Game.world.get_instance_id():
		_recolectar_edificios()
	var j := Game.player
	var lista := []
	for e in _edificios:
		var r: Rect2 = e[0]
		var m := _plano(Vector3(r.get_center().x, 0, r.get_center().y))
		if m.y > 25.0 or m.y < -ALCANCE * 1.2 or absf(m.x) > 70.0:
			continue
		lista.append([m.length_squared(), e])
	lista.sort_custom(func(a, b): return a[0] > b[0])   # de lejos a cerca
	var sube := sin(INCLINACION) * ESCALA / ALCANCE
	var luz := Vector2(0.6, -0.8).normalized()
	for item in lista:
		var r: Rect2 = item[1][0]
		var alto: float = item[1][1]
		var esquinas := [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y),
			Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)]
		var base := PackedVector2Array()
		var techo := PackedVector2Array()
		for e in esquinas:
			var q := _a_pantalla(e)
			base.append(Vector2(q.x, q.y))
			techo.append(Vector2(q.x, q.y - alto * sube * q.z))
		# Paredes: más claras las que dan a la luz (en el mundo), más oscuras las otras.
		# (las de atrás primero, para que las de adelante las tapen)
		var normales := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
		var paredes := []
		for k in 4:
			var k2 := (k + 1) % 4
			var medio: Vector3 = (esquinas[k] + esquinas[k2]) / 2.0
			paredes.append([_plano(medio).y, k, k2])
		paredes.sort_custom(func(a, b): return a[0] < b[0])
		for w in paredes:
			var k: int = w[1]
			var k2: int = w[2]
			var n: Vector2 = normales[k].rotated(-j.global_rotation.y)
			var claridad := 0.5 + 0.5 * maxf(n.dot(luz), 0.0)
			var col := Color(0.2, 0.26, 0.36).lerp(Color(0.38, 0.47, 0.6), claridad)
			col.a = 0.92
			_c.draw_colored_polygon(PackedVector2Array([base[k], base[k2], techo[k2], techo[k]]), col)
		_c.draw_colored_polygon(techo, Color(0.5, 0.6, 0.74, 0.95))
		var borde := techo.duplicate()
		borde.append(techo[0])
		_c.draw_polyline(borde, Color(0.75, 0.85, 1.0, 0.5), 1.0)
