extends RefCounted
## Niveles en escenarios reales de Caracas (OpenStreetMap + relieve y foto satelital): Altamira (Plaza Francia)
## y la Base Aérea La Carlota. La geometría la transmite por celdas scripts/escenarios/mundo.gd; aquí se
## ajustan la luz del amanecer, la calidad, los puntos de la misión y la utilería del apocalipsis.

const MundoScript := preload("res://scripts/escenarios/mundo.gd")
const ZONA := {"altamira": "altamira", "carlota": "lacarlota"}
## Capas de la geometría real sobre las que se puede pisar (las demás son edificios y detalles).
const SUELOS := ["Calles", "Aceras", "Areas", "Senderos", "Terreno", "Aviacion"]

var w: Node3D
var mundo: Node3D
var _espacio: PhysicsDirectSpaceState3D


func construir(world: Node3D) -> void:
	w = world
	var q := 2 if Game.calidad_ultra else (1 if Game.calidad_alta else 0)
	mundo = MundoScript.new()
	mundo.name = "Escenario"
	mundo.calidad = q
	mundo.radio_carga = [380.0, 650.0, 1000.0][q]
	mundo.radio_colision = 300.0
	mundo.radio_pasto = [0.0, 40.0, 80.0][q]
	mundo.densidad_pasto = [0.0, 0.45, 1.0][q]
	w.add_child(mundo)
	mundo.cargar_zona(ZONA[w.nivel])
	_espacio = w.get_world_3d().direct_space_state
	w.muerte_agua = false
	w.limite_caida = -150.0
	_amanecer()
	if w.nivel == "altamira":
		_altamira()
	else:
		_carlota()
	_puntos_libres()


## La cámara del jugador manda: alrededor de ella se cargan las celdas y sus colisiones.
func seguir(p: Vector3) -> void:
	mundo.foco = p


# --- Luz del amanecer --------------------------------------------------------------

func _amanecer() -> void:
	var env: Environment = w._env
	var cielo := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.28, 0.4, 0.62)
	sm.sky_horizon_color = Color(0.92, 0.7, 0.55)
	sm.ground_horizon_color = Color(0.62, 0.55, 0.5)
	sm.ground_bottom_color = Color(0.2, 0.19, 0.17)
	sm.sun_angle_max = 20.0
	sm.sun_curve = 0.12
	cielo.sky_material = sm
	cielo.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = cielo
	env.ambient_light_energy = 0.75
	env.tonemap_exposure = 1.0
	env.fog_light_color = Color(0.7, 0.66, 0.66)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.25
	env.adjustment_saturation = 0.9
	env.volumetric_fog_enabled = false
	var sol: DirectionalLight3D = w._luna
	sol.light_color = Color(1.0, 0.82, 0.62)
	sol.light_energy = 1.35
	# Amanecer en el valle: el sol sale por Petare (este) y entra bajo entre los edificios.
	sol.rotation = Vector3(deg_to_rad(-22), deg_to_rad(80), 0)
	sol.directional_shadow_max_distance = 90.0
	w.niebla_baja = 0.0012
	w.niebla_alta = 0.0009


# --- Altamira: Plaza Francia --------------------------------------------------------
# En el mapa (x = Este, -z = Norte): la plaza va de z = -90 a z = 100 sobre x = 0, con la fuente en el
# centro (0, 0) y el Obelisco en (4, 78); la avenida Francisco de Miranda cruza en diagonal por z ≈ 120.

func _altamira() -> void:
	var L: Dictionary = w.locs
	L.metro = _suelo(-6, 168)
	L.obelisco = _suelo(-14, 88)
	L.plaza = _suelo(0, 18)
	L.patrulla = _suelo(-42, -58)
	L.radio_pol = L.patrulla + Vector3(1.8, 0.0, 2.6)
	L.salida = _suelo(-118, 150)
	L.avenida = _suelo(-60, 128)
	# El apocalipsis en la plaza: carros chocados en la avenida, barricadas y fogatas.
	for c in [[Vector2(-30, 122), 0.3, true], [Vector2(-75, 133), 2.9, false], [Vector2(25, 113), 0.4, false],
			[Vector2(-100, 140), 2.6, true], [Vector2(55, 106), 3.4, true]]:
		var p: Vector3 = _suelo(c[0].x, c[0].y)
		w.coche_real(p, c[1], c[2])
	w.coche_real(L.patrulla, 1.4, false, "patrulla")
	_sirena(L.patrulla + Vector3(0, 1.9, 0))
	for b in [[Vector2(10, 60), 0.0], [Vector2(-12, 60), 0.2], [Vector2(-50, 145), 1.3]]:
		w.barrera(_suelo(b[0].x, b[0].y), b[1])
	for f in [Vector2(-22, 40), Vector2(30, 95), Vector2(-40, 120)]:
		w.fuego(_suelo(f.x, f.y) + Vector3(0, 0.3, 0), 1.3)
		w.luz(_suelo(f.x, f.y) + Vector3(0, 1.5, 0), Color(1.0, 0.55, 0.2), 2.5, 14.0, null, true)
	w.letrero("METRO ALTAMIRA", L.metro + Vector3(0, 3.2, 0), 0.0, Color(1, 1, 1), null, 64)


# --- La Carlota: base aérea Generalísimo Francisco de Miranda ------------------------
# La pista cruza en diagonal; la plataforma con los hangares queda al sur, entre la pista y el Guaire
# (z ≈ 75-100). Los helipuertos están al oeste, junto a los Mi-17 de la FANB.

func _carlota() -> void:
	var L: Dictionary = w.locs
	L.entrada = _suelo(-150, 40)
	L.plataforma = _suelo(-330, 18)
	L.hangar = _suelo(-386, 8)
	L.oeste = _suelo(-600, -40)
	L.bengala = _suelo(-700, -48)
	L.helipuerto = _suelo(-744, -69)
	L.torre = _suelo(-640, 60)
	# El Guaire pasa al sur de la base: el agua sale verde y echa vapor.
	var agua: Material = mundo.materiales.material("M_Agua")
	if agua is ShaderMaterial:
		agua.set_shader_parameter("color", Vector3(0.06, 0.16, 0.03))
	for x in [-180.0, -260.0, -340.0, -420.0, -500.0]:
		w._vapor(Vector3(x, _suelo(x, 87).y + 0.4, 87.0))
	# Restos de la evacuación: carros, barricadas y fogatas en la plataforma.
	for c in [[Vector2(-210, 32), 1.6, true], [Vector2(-300, 30), 0.2, false], [Vector2(-455, 2), 1.8, true],
			[Vector2(-560, -30), 0.5, false], [Vector2(-640, -40), 2.0, true]]:
		w.coche_real(_suelo(c[0].x, c[0].y), c[1], c[2])
	for b in [[Vector2(-170, 30), 1.3], [Vector2(-520, -22), 0.2], [Vector2(-530, -12), 0.3]]:
		w.barrera(_suelo(b[0].x, b[0].y), b[1])
	for s in [[Vector2(-690, -60), 0.3], [Vector2(-700, -40), 1.7]]:
		w.sacos(_suelo(s[0].x, s[0].y), s[1])
	for f in [Vector2(-250, 25), Vector2(-470, 10), Vector2(-620, -35)]:
		w.fuego(_suelo(f.x, f.y) + Vector3(0, 0.3, 0), 1.6)
		w.luz(_suelo(f.x, f.y) + Vector3(0, 1.5, 0), Color(1.0, 0.55, 0.2), 3.0, 16.0, null, true)


func _sirena(pos: Vector3) -> void:
	var roja = w.luz(pos + Vector3(-0.4, 0, 0), Color(1, 0.1, 0.05), 3.0, 9.0)
	var azul = w.luz(pos + Vector3(0.4, 0, 0), Color(0.1, 0.3, 1.0), 3.0, 9.0)
	w.sirenas.append([roja, azul])


# --- Suelo y apariciones ---------------------------------------------------------

## Punto del suelo bajo (x, z). Carga las celdas de alrededor si hace falta (solo durante la construcción).
func _suelo(x: float, z: float) -> Vector3:
	var hit := _rayo(x, z)
	if hit.is_empty():
		mundo.cargar_alrededor(Vector3(x, 0, z), 260.0)
		hit = _rayo(x, z)
	return hit.position if not hit.is_empty() else Vector3(x, 0, z)


func _rayo(x: float, z: float, solo_suelo := false) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -300, z), 1)
	var hit := _espacio.intersect_ray(q)
	if hit.is_empty():
		return {}
	if solo_suelo:
		var capa := String(hit.collider.get_parent().name).get_slice("_", 0)
		if not capa in SUELOS or hit.normal.y < 0.85:
			return {}
	return hit


## Puntos para munición y botiquines: alrededor de cada lugar de la misión, sobre suelo pisable.
func _puntos_libres() -> void:
	w.puntos_libres.clear()
	for l in w.locs.values():
		var c: Vector3 = l
		for k in 14:
			var a: float = w.rng.randf() * TAU
			var r: float = w.rng.randf_range(4.0, 30.0)
			var hit := _rayo(c.x + cos(a) * r, c.z + sin(a) * r, true)
			if not hit.is_empty():
				w.puntos_libres.append(hit.position + Vector3(0, 0.1, 0))


## Donde haya colisión cargada (cerca del jugador) busca suelo pisable al azar; si no, usa los puntos fijos.
func punto_aparicion(centro: Vector3, dmin: float, dmax: float, evitar_vista: bool) -> Vector3:
	var j := Game.player
	var mejor := Vector3.INF
	for intento in 24:
		var a: float = w.rng.randf() * TAU
		var r: float = w.rng.randf_range(dmin, dmax)
		var hit := _rayo(centro.x + cos(a) * r, centro.z + sin(a) * r, true)
		if hit.is_empty():
			continue
		var p: Vector3 = hit.position
		if absf(p.y - centro.y) > 12.0:
			continue   # azoteas y pasarelas: lejos del nivel de la calle
		if j != null:
			var dj := p.distance_to(j.global_position)
			if dj < 12.0:
				continue
			if evitar_vista and dj < 45.0 and j.ve_punto(p + Vector3(0, 1.2, 0)):
				mejor = p
				continue
		return p
	if mejor != Vector3.INF:
		return mejor
	var cerca: Vector3 = centro
	var dc := INF
	for p in w.puntos_libres:
		var d := Vector2(p.x - centro.x, p.z - centro.z).length()
		if d >= dmin * 0.5 and d < dc:
			dc = d
			cerca = p
	return cerca
