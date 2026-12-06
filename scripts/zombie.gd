extends CharacterBody3D
## Zombi: deambula, ve y oye al jugador, lo persigue por la malla de navegación y ataca.

const Escalones := preload("res://scripts/escalones.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const EfectosScript := preload("res://scripts/efectos.gd")

enum Estado { VAGAR, PERSEGUIR, BUSCAR, ATACAR, MUERTO }

## Rareza por modelo (según el nombre del archivo): cuanto más raro, menos aparece
## y más cuesta matarlo. [peso de aparición, vida x, daño x, velocidad x, tamaño x]
const RAREZA := {
	"chica": [5.0, 1.0, 1.0, 1.0, 1.0],
	"guerra": [5.0, 1.0, 1.0, 1.0, 1.0],
	"exploradora": [3.0, 1.6, 1.1, 1.05, 1.0],
	"esqueleto": [1.5, 2.6, 1.3, 1.15, 1.05],
	"calabaza": [0.7, 4.5, 1.8, 0.9, 1.15],
	"obrero": [4.0, 1.2, 1.0, 1.0, 1.0],
	"rastrero": [3.0, 0.8, 0.9, 1.25, 1.0],
	"bombardero": [1.0, 2.0, 1.0, 0.7, 1.0],   # explota al llegar a ti o al morir
}

## Modelos cuyo esqueleto viene girado o en otras unidades: siempre con sus propias animaciones.
const PROPIAS_SIEMPRE := ["obrero", "bombardero", "rastrero"]
## Huesos del brazo (de hombro para abajo) según el esqueleto: Mixamo, el rastrero y el bombardero.
const BRAZO := {
	"izq": ["leftarm", "upper_arm_l", "j_shoulder_le_0"],
	"der": ["rightarm", "upper_arm_r", "j_shoulder_ri_0"],
}

## Nombres de las animaciones propias de los modelos que no usan el esqueleto de Mixamo.
const ANIMS_PROPIAS := {
	"reposo": ["idle01", "idle", "Idle"],
	"caminar": ["walk01", "walk", "Walk"],
	"correr": ["run", "Run", "walk02"],
	"atacar": ["attack01", "attack", "Attack"],
	"morir": ["death", "die", "Death"],
	"gritar": ["caution", "scream"],
}

const TIPOS := {
	"normal": {"vida": 100.0, "vel": 2.1, "dano": 12.0, "escala": 1.0, "vista": 18.0, "tono": 1.0},
	"corredor": {"vida": 55.0, "vel": 5.6, "dano": 8.0, "escala": 0.95, "vista": 24.0, "tono": 1.35},
	"bruto": {"vida": 450.0, "vel": 1.8, "dano": 30.0, "escala": 1.45, "vista": 16.0, "tono": 0.7},
}

static var _mats := {}
static var _libs := {}   # librería de animaciones adaptada a cada esqueleto
static var _mallas := {}

var tipo := "normal"
var de_mision := false
var modelo_nombre := ""
var modelo_preferido := ""   # p. ej. "chica": las mini misiones piden un modelo
var raro := false   # modelo poco común: más vida y daño
var bomba := false  # el bombardero: lleva explosivos
var _esq: Skeleton3D
var _alto_cadera := 0.95
var _t_trabado := 0.0
var _t_esquivar := 0.0
var _lado_esquive := 1.0
var _vida_max := 0.0
var _barra: Node3D
var _relleno: MeshInstance3D
var _t_barra := 0.0
var _corte: Node
var brazos_cortados := {}   # "izq" / "der"
var muerto := false
var presa: Node3D   # una persona escoltada que tiene más cerca que al jugador (ver civil.gd)
var titere := false   # en red, en la PC de un compañero: copia lo que hace el zombi del anfitrión
var _red_pos := Vector3.ZERO
var _red_rot := 0.0
var _red_vel := 0.0
var vida := 100.0
var velocidad := 2.0
var dano := 12.0
var escala := 1.0
var rango_vista := 18.0

var estado := Estado.VAGAR
var agente: NavigationAgent3D
var cabeza_forma: CollisionShape3D
var cuerpo: Node3D
var brazo_i: Node3D
var brazo_d: Node3D
var pierna_i: Node3D
var pierna_d: Node3D
var voz: AudioStreamPlayer3D
var _ap: AnimationPlayer
var _t_grito := 0.0

var _destino := Vector3.ZERO
var _ultima_pos := Vector3.ZERO
var _t_ruta := 0.0
var _t_vista := 0.0
var _t_vagar := 0.0
var _t_ataque := 0.0
var _t_golpe := 0.0
var _t_perdido := 0.0
var _t_voz := 0.0
var _t_aturdido := 0.0
var _anim := 0.0
var _tono := 1.0


func _ready() -> void:
	add_to_group("zombis")
	var d: Dictionary = TIPOS.get(tipo, TIPOS.normal)
	vida = d.vida
	velocidad = d.vel * randf_range(0.85, 1.15)
	# Al principio de la historia son más lentos (los corredores sobre todo); luego van apretando.
	var t := Game.intensidad()
	velocidad *= lerpf(0.6, 1.0, t) if tipo == "corredor" else lerpf(0.85, 1.0, t)
	dano = d.dano
	escala = d.escala
	rango_vista = d.vista
	_tono = d.tono * randf_range(0.9, 1.1)
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.4

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35 * escala
	cap.height = 1.6 * escala
	cs.shape = cap
	cs.position.y = 0.8 * escala
	add_child(cs)
	cabeza_forma = CollisionShape3D.new()
	var esf := SphereShape3D.new()
	esf.radius = 0.21 * escala
	cabeza_forma.shape = esf
	cabeza_forma.position = Vector3(0, 1.66 * escala, -0.2 * escala)
	add_child(cabeza_forma)

	if not _construir_modelo():
		_construir_cuerpo()
	_vida_max = vida   # ya con la rareza aplicada: es la barra llena

	agente = NavigationAgent3D.new()
	agente.path_desired_distance = 0.8
	agente.target_desired_distance = 0.9
	agente.radius = 0.4
	agente.height = 1.8
	agente.path_max_distance = 4.0
	add_child(agente)

	voz = AudioStreamPlayer3D.new()
	voz.max_distance = 45.0
	voz.unit_size = 10.0
	voz.volume_db = 12.0 if tipo == "bruto" else 8.0
	add_child(voz)

	Game.noise.connect(_oir)
	_t_voz = randf_range(1.0, 8.0)
	_t_vagar = randf_range(0.0, 3.0)
	_destino = global_position


# --- Aspecto ----------------------------------------------------------------

## Textura de ruido para piel podrida y ropa sucia (se crea una vez y se comparte).
static func _ruido(clave: String, colores: Array, frecuencia: float, normal := false) -> NoiseTexture2D:
	if _mats.has(clave):
		return _mats[clave]
	var t := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR if normal else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frecuencia
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 5
	t.noise = n
	t.width = 256
	t.height = 256
	t.seamless = true
	if normal:
		t.as_normal_map = true
		t.bump_strength = 6.0
	else:
		var g := Gradient.new()
		var offs := PackedFloat32Array()
		for i in colores.size():
			offs.append(float(i) / (colores.size() - 1))
		g.offsets = offs
		g.colors = PackedColorArray(colores)
		t.color_ramp = g
	_mats[clave] = t
	return t


static func _mat(nombre: String, color: Color, brillo := 0.0) -> StandardMaterial3D:
	if _mats.has(nombre):
		return _mats[nombre]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if brillo > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = brillo
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[nombre] = m
	return m


## Piel: manchas amoratadas, tono grisáceo, sangre seca, relieve irregular y un brillo húmedo.
static func _piel(nombre: String, base: Color) -> StandardMaterial3D:
	var clave := "piel_" + nombre
	if _mats.has(clave):
		return _mats[clave]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _ruido("tex_" + clave, [
		Color(0.16, 0.08, 0.1), base.darkened(0.45), base.darkened(0.15), base, Color(0.25, 0.02, 0.02),
	], 0.09)
	m.normal_enabled = true
	m.normal_texture = _ruido("nrm_piel", [], 0.12, true)
	m.normal_scale = 1.4
	m.roughness = 0.45
	m.rim_enabled = true
	m.rim = 0.12
	m.rim_tint = 0.8
	m.uv1_scale = Vector3(2, 2, 2)
	_mats[clave] = m
	return m


static func _tela(nombre: String, base: Color) -> StandardMaterial3D:
	var clave := "tela_" + nombre
	if _mats.has(clave):
		return _mats[clave]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _ruido("tex_" + clave, [
		Color(0.22, 0.01, 0.01), base.darkened(0.5), base, base.darkened(0.2), Color(0.12, 0.08, 0.06),
	], 0.05)
	m.normal_enabled = true
	m.normal_texture = _ruido("nrm_tela", [], 0.2, true)
	m.normal_scale = 0.6
	m.roughness = 0.95
	m.uv1_scale = Vector3(2, 2, 2)
	_mats[clave] = m
	return m


static func _capsula(radio: float, alto: float) -> CapsuleMesh:
	var k := "cap%.3f_%.3f" % [radio, alto]
	if not _mallas.has(k):
		var c := CapsuleMesh.new()
		c.radius = radio
		c.height = maxf(alto, radio * 2.0)
		c.radial_segments = 12
		c.rings = 6
		_mallas[k] = c
	return _mallas[k]


static func _esfera(radio: float) -> SphereMesh:
	var k := "esf%.3f" % radio
	if not _mallas.has(k):
		var s := SphereMesh.new()
		s.radius = radio
		s.height = radio * 2.0
		s.radial_segments = 16
		s.rings = 10
		_mallas[k] = s
	return _mallas[k]


func _pieza(padre: Node3D, pos: Vector3, malla: Mesh, mat: Material, esc := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	mi.position = pos
	mi.scale = esc
	mi.rotation = rot
	padre.add_child(mi)
	return mi


func _pivote(padre: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	padre.add_child(n)
	return n


var torso: Node3D
var cuello: Node3D
var codo_i: Node3D
var codo_d: Node3D
var rodilla_i: Node3D
var rodilla_d: Node3D
var mandibula: Node3D
var _tic := 0.0
var _tic_rot := Vector3.ZERO
var _asimetria := 0.0


func _construir_cuerpo() -> void:
	cuerpo = Node3D.new()
	cuerpo.scale = Vector3.ONE * escala
	add_child(cuerpo)
	var ropas := [Color(0.22, 0.24, 0.3), Color(0.35, 0.12, 0.1), Color(0.42, 0.4, 0.34), Color(0.16, 0.22, 0.17), Color(0.3, 0.26, 0.18), Color(0.5, 0.5, 0.5)]
	var ic := randi() % ropas.size()
	var piel := _piel("normal", Color(0.29, 0.3, 0.25))
	var camisa := _tela("c%d" % ic, ropas[ic])
	var pantalon := _tela("pantalon", Color(0.13, 0.14, 0.2))
	var carne := _piel("carne", Color(0.3, 0.03, 0.03))
	var cuenca := _mat("cuenca", Color(0.02, 0.0, 0.0))
	var ojo := _mat("ojo", Color(1.0, 0.85, 0.6), 2.5)
	var diente := _mat("diente", Color(0.4, 0.36, 0.25))
	if tipo == "bruto":
		piel = _piel("bruto", Color(0.38, 0.4, 0.33))
		camisa = _tela("bruto", Color(0.2, 0.18, 0.16))
	elif tipo == "corredor":
		piel = _piel("corredor", Color(0.42, 0.4, 0.36))
		ojo = _mat("ojo_corredor", Color(1.0, 0.25, 0.1), 4.0)
	_asimetria = randf_range(-1.0, 1.0)
	var flaco := 0.8 if tipo == "corredor" else (1.35 if tipo == "bruto" else 1.0)

	# Piernas con rodilla.
	for lado in [-1, 1]:
		var cadera := _pivote(cuerpo, Vector3(0.1 * lado * flaco, 0.95, 0))
		_pieza(cadera, Vector3(0, -0.23, 0), _capsula(0.075 * flaco, 0.5), pantalon)
		var rodilla := _pivote(cadera, Vector3(0, -0.46, 0))
		_pieza(rodilla, Vector3(0, -0.22, 0), _capsula(0.06 * flaco, 0.48), pantalon)
		_pieza(rodilla, Vector3(0, -0.45, -0.06), _capsula(0.045, 0.22), piel, Vector3(1.1, 1, 1), Vector3(PI / 2, 0, 0))
		if lado < 0:
			pierna_i = cadera
			rodilla_i = rodilla
		else:
			pierna_d = cadera
			rodilla_d = rodilla
	_pieza(cuerpo, Vector3(0, 0.98, 0), _capsula(0.14 * flaco, 0.36), pantalon, Vector3(1.3, 1, 0.85), Vector3(0, 0, PI / 2))

	# Torso encorvado.
	torso = _pivote(cuerpo, Vector3(0, 1.0, 0))
	torso.rotation.x = -0.28
	_pieza(torso, Vector3(0, 0.3, 0), _capsula(0.17 * flaco, 0.66), camisa, Vector3(1.25, 1, 0.78))
	# Herida abierta con costillas a la vista.
	_pieza(torso, Vector3(0.07 * _asimetria, 0.27, -0.115), _esfera(0.07), carne, Vector3(0.9, 1.4, 0.4))
	for k in 3:
		_pieza(torso, Vector3(0.07 * _asimetria, 0.2 + k * 0.06, -0.15), _capsula(0.012, 0.15), diente, Vector3.ONE, Vector3(0, 0, PI / 2))

	# Cuello, cabeza ladeada, mandíbula colgando.
	cuello = _pivote(torso, Vector3(0, 0.6, 0))
	cuello.rotation = Vector3(0.45, 0, 0.35 * _asimetria)
	_pieza(cuello, Vector3(0, 0.05, 0), _capsula(0.05, 0.16), piel)
	var cabeza := _pivote(cuello, Vector3(0, 0.17, -0.02))
	_pieza(cabeza, Vector3.ZERO, _esfera(0.12), piel, Vector3(0.9, 1.1, 1.0))
	for lado in [-1, 1]:
		_pieza(cabeza, Vector3(0.042 * lado, 0.015, -0.098), _esfera(0.022), cuenca)
		_pieza(cabeza, Vector3(0.042 * lado, 0.015, -0.112), _esfera(0.008), ojo)
	mandibula = _pivote(cabeza, Vector3(0, -0.06, -0.03))
	mandibula.rotation.x = 0.45
	_pieza(mandibula, Vector3(0, -0.03, -0.06), _capsula(0.04, 0.1), piel, Vector3(1.3, 0.6, 1.0), Vector3(0, 0, PI / 2))
	_pieza(mandibula, Vector3(0, -0.005, -0.09), _capsula(0.008, 0.07), diente, Vector3.ONE, Vector3(0, 0, PI / 2))
	_pieza(cabeza, Vector3(0, -0.045, -0.1), _capsula(0.008, 0.07), diente, Vector3.ONE, Vector3(0, 0, PI / 2))
	_pieza(cabeza, Vector3(0, -0.07, -0.085), _esfera(0.03), cuenca, Vector3(1.0, 0.9, 0.5))      # boca abierta

	# Brazos largos y flacos con codo y garras.
	for lado in [-1, 1]:
		var hombro := _pivote(torso, Vector3(0.21 * lado * flaco, 0.53, 0))
		_pieza(hombro, Vector3(0, -0.15, 0), _capsula(0.052 * flaco, 0.32), camisa)
		var codo := _pivote(hombro, Vector3(0, -0.3, 0))
		_pieza(codo, Vector3(0, -0.15, 0), _capsula(0.04 * flaco, 0.32), piel)
		for d in 3:
			_pieza(codo, Vector3((d - 1) * 0.022, -0.36, 0), _capsula(0.011, 0.11), piel, Vector3.ONE, Vector3(0.3, 0, (d - 1) * 0.2))
		if lado < 0:
			brazo_i = hombro
			codo_i = codo
		else:
			brazo_d = hombro
			codo_d = codo


# --- Comportamiento ---------------------------------------------------------

## El jugador más cercano y vivo (en red, también los compañeros).
func _objetivo() -> Node3D:
	if not Red.activa:
		return Game.player
	var mejor: Node3D = null
	var dmin := INF
	for p in Red.jugadores_vivos():
		var d: float = p.global_position.distance_to(global_position)
		if d < dmin:
			dmin = d
			mejor = p
	return mejor if mejor != null else Game.player


func alertar() -> void:
	if muerto or Game.player == null:
		return
	estado = Estado.PERSEGUIR
	_ultima_pos = _objetivo().global_position
	_t_perdido = 0.0


func _oir(pos: Vector3, radio: float) -> void:
	if muerto:
		return
	if global_position.distance_to(pos) > radio:
		return
	if estado == Estado.VAGAR or estado == Estado.BUSCAR:
		estado = Estado.BUSCAR
		_ultima_pos = pos
		_t_perdido = 0.0


func _percibir() -> void:
	var j: Node3D = _objetivo()
	if j == null or j.muerto:
		if estado == Estado.PERSEGUIR or estado == Estado.ATACAR:
			estado = Estado.VAGAR
		return
	var hacia := j.global_position - global_position
	var dist := hacia.length()
	var rango := rango_vista * (0.55 if j.agachado else 1.0)
	if j.linterna_encendida():
		rango *= 1.3
	var ve := false
	if dist < 2.5:
		ve = true
	elif dist < rango:
		var frente := -global_transform.basis.z
		var persiguiendo := estado == Estado.PERSEGUIR or estado == Estado.ATACAR
		if persiguiendo or frente.dot(hacia.normalized()) > 0.1:
			ve = _linea_de_vista(j)
	if ve:
		if estado == Estado.VAGAR or estado == Estado.BUSCAR:
			estado = Estado.PERSEGUIR
			_t_voz = 0.0
			if _ap != null and _ap.has_animation("gritar") and dist > 6.0 and randf() < 0.6:
				_t_grito = 1.4
		_ultima_pos = j.global_position
		_t_perdido = 0.0
	elif estado == Estado.PERSEGUIR:
		_t_perdido += 0.3
		if _t_perdido > 7.0:
			estado = Estado.BUSCAR


func _linea_de_vista(j: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.7 * escala, 0), j.global_position + Vector3(0, 1.4, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _physics_process(delta: float) -> void:
	if muerto:
		return
	if global_position.y < Game.world.limite_caida:
		queue_free()   # cayó fuera del mundo (celda sin colisión todavía)
		return
	if titere:
		_seguir_red(delta)
		return
	var j: Node3D = _objetivo()
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5

	_t_vista -= delta
	if _t_vista <= 0.0:
		_t_vista = randf_range(0.25, 0.35)
		_percibir()
	# Va por la persona escoltada mientras el jugador no se le ponga encima.
	if presa != null and (not is_instance_valid(presa) or presa.muerto 			or (j != null and global_position.distance_to(j.global_position) < 2.0)):
		presa = null
	if presa != null:
		j = presa
		_ultima_pos = presa.global_position
		if estado == Estado.VAGAR or estado == Estado.BUSCAR:
			estado = Estado.PERSEGUIR

	var dir := Vector3.ZERO
	var vel := 0.0
	var dist_j := 999.0
	if j != null:
		dist_j = global_position.distance_to(j.global_position)
	var alcance := 1.45 * escala

	match estado:
		Estado.VAGAR:
			_t_vagar -= delta
			if _t_vagar <= 0.0:
				_t_vagar = randf_range(4.0, 9.0)
				var a := randf() * TAU
				_destino = global_position + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 10.0)
			if Vector2(_destino.x - global_position.x, _destino.z - global_position.z).length() > 1.0:
				dir = _direccion_hacia(_destino, delta)
				# Deambula al paso natural de su animación de caminar (así no patina).
				vel = clampf(_natural("caminar", 0.8) * 1.1, 0.3, minf(velocidad, 2.0) * 0.4)
		Estado.PERSEGUIR:
			if dist_j < alcance:
				estado = Estado.ATACAR
				_t_ataque = minf(_t_ataque, 0.15)
			else:
				dir = _direccion_hacia(_ultima_pos, delta)
				vel = velocidad
		Estado.BUSCAR:
			if Vector2(_ultima_pos.x - global_position.x, _ultima_pos.z - global_position.z).length() < 1.5:
				_t_perdido += delta
				if _t_perdido > 3.0:
					estado = Estado.VAGAR
			else:
				dir = _direccion_hacia(_ultima_pos, delta)
				vel = velocidad * 0.7
		Estado.ATACAR:
			if j != null:
				_mirar_a(j.global_position, delta * 3.0)
			if _t_golpe > 0.0:
				_t_golpe -= delta
				if _t_golpe <= 0.0:
					if j != null and not j.muerto and dist_j < alcance + 0.5:
						j.recibir_dano(dano, global_position)
					_t_ataque = 1.0 if tipo != "bruto" else 1.6
			else:
				_t_ataque -= delta
				if dist_j > alcance + 0.35:
					estado = Estado.PERSEGUIR
				elif _t_ataque <= 0.0 and bomba:
					_detonar()
					return
				elif _t_ataque <= 0.0:
					_t_golpe = 0.45 if tipo != "bruto" else 0.7
					if _ap != null and _ap.has_animation("atacar"):
						_ap.play("atacar", 0.15)
						_ap.seek(0.0, true)
					Sfx.play_at("ataque_zombi", global_position + Vector3.UP * 1.6, 0.0, _tono)

	if _t_aturdido > 0.0:
		_t_aturdido -= delta
		vel *= 0.15
	if _t_grito > 0.0:
		_t_grito -= delta
		vel = 0.0
		if j != null:
			_mirar_a(j.global_position, delta * 5.0)

	# Trabado contra una pared, un carro u otro zombi: rodea por un costado un momento.
	if _t_esquivar > 0.0 and dir.length() > 0.1:
		_t_esquivar -= delta
		var lateral := Vector3(-dir.z, 0, dir.x) * _lado_esquive
		dir = (dir * 0.35 + lateral).normalized()
	var objetivo := dir * vel
	velocity.x = move_toward(velocity.x, objetivo.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, objetivo.z, 14.0 * delta)
	if dir.length() > 0.1:
		_mirar_a(global_position + dir, delta * 6.0)
	move_and_slide()
	Escalones.subir(self, dir * vel)   # brocales y bordes de acera
	var real := get_real_velocity()
	if vel > 0.6 and Vector2(real.x, real.z).length() < vel * 0.25 and estado != Estado.ATACAR:
		_t_trabado += delta
		if _t_trabado > 0.7:
			_t_trabado = 0.0
			_t_esquivar = randf_range(0.6, 1.2)
			_lado_esquive = 1.0 if randf() < 0.5 else -1.0
	else:
		_t_trabado = 0.0
	if _ap != null:
		_animar_modelo(delta)
	else:
		_animar(delta)
	_sonidos(delta, dist_j)


func _direccion_hacia(destino: Vector3, delta: float) -> Vector3:
	_t_ruta -= delta
	if _t_ruta <= 0.0:
		_t_ruta = randf_range(0.25, 0.4)
		agente.target_position = destino
	var sig := agente.get_next_path_position()
	var d := sig - global_position
	d.y = 0.0
	if d.length() < 0.1:
		d = destino - global_position
		d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO


## Velocidad de la animación para que los pies acompañen lo que el zombi avanza (sin patinar).
func _ritmo(anim: String, v: float, referencia: float) -> float:
	return clampf(v / maxf(_natural(anim, referencia), 0.1), 0.35, 2.8)


## Metros por segundo que avanza la animación a velocidad normal (o la referencia si no se sabe).
func _natural(anim: String, referencia: float) -> float:
	if _ap == null or not _ap.has_animation(anim):
		return referencia
	var rel: float = _ap.get_animation(anim).get_meta("vel_rel", 0.0)
	return rel * _alto_cadera if rel > 0.05 else referencia


func _mirar_a(p: Vector3, peso: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	var ang := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, ang, clampf(peso, 0.0, 1.0))


func _animar(delta: float) -> void:
	var v := Vector2(velocity.x, velocity.z).length()
	_anim += delta * (1.6 + v * 2.0)
	var paso := clampf(v / 2.0, 0.0, 1.0)
	var corre := clampf((v - 2.5) / 3.0, 0.0, 1.0)
	var amp := 0.45 + corre * 0.4
	# Paso arrastrado: una pierna cojea más que la otra.
	pierna_i.rotation.x = sin(_anim) * amp * paso
	pierna_d.rotation.x = -sin(_anim) * amp * paso * (0.7 + 0.3 * absf(_asimetria))
	rodilla_i.rotation.x = maxf(0.0, -cos(_anim)) * 0.8 * paso + 0.1
	rodilla_d.rotation.x = maxf(0.0, cos(_anim)) * 0.8 * paso + 0.1
	torso.rotation.x = lerpf(torso.rotation.x, -0.28 - corre * 0.35 + sin(_anim * 2.0) * 0.04 * paso, delta * 6.0)
	torso.rotation.z = sin(_anim) * 0.07 + _asimetria * 0.08

	# Brazos: estirados hacia la presa, golpe en el ataque.
	var brazos := 1.25 + sin(_anim * 0.5) * 0.12
	var codos := -0.35
	var balanceo := 0.0
	if corre > 0.3:
		brazos = 0.4
		codos = -1.0
		balanceo = sin(_anim) * 0.9
	if _t_golpe > 0.0:
		brazos = 2.6
		codos = -0.1
		balanceo = 0.0
	elif estado == Estado.ATACAR and _t_ataque > 0.6:
		brazos = 0.6
		codos = -0.6
	brazo_i.rotation.x = lerpf(brazo_i.rotation.x, brazos + balanceo + sin(_anim * 0.7) * 0.12, delta * 9.0)
	brazo_d.rotation.x = lerpf(brazo_d.rotation.x, brazos - balanceo - sin(_anim * 0.6) * 0.12, delta * 9.0)
	brazo_i.rotation.z = -0.15
	brazo_d.rotation.z = 0.15
	codo_i.rotation.x = lerpf(codo_i.rotation.x, codos, delta * 8.0)
	codo_d.rotation.x = lerpf(codo_d.rotation.x, codos * 0.7, delta * 8.0)

	# Tics espasmódicos de la cabeza y mandíbula que chasquea.
	_tic -= delta
	if _tic <= 0.0:
		_tic = randf_range(0.4, 2.5)
		_tic_rot = Vector3(randf_range(-0.3, 0.5), randf_range(-0.5, 0.5), randf_range(-0.6, 0.6))
	cuello.rotation = cuello.rotation.lerp(Vector3(0.45, 0, 0.35 * _asimetria) + _tic_rot, delta * 14.0)
	_tic_rot = _tic_rot.lerp(Vector3.ZERO, delta * 3.0)
	mandibula.rotation.x = 0.35 + absf(sin(_anim * 3.1)) * 0.25 + (0.4 if _t_golpe > 0.0 else 0.0)
	cuerpo.position.y = absf(sin(_anim)) * 0.035 * paso


func _sonidos(delta: float, dist_j: float) -> void:
	_t_voz -= delta
	if _t_voz > 0.0:
		return
	_t_voz = randf_range(1.5, 4.0) if estado != Estado.VAGAR else randf_range(3.0, 8.0)
	if dist_j < 45.0:
		voz.pitch_scale = _tono * randf_range(0.9, 1.1)
		if not Sfx.trozos_zombi.is_empty() and randf() < 0.6:
			var t: Array = Sfx.trozos_zombi[randi() % Sfx.trozos_zombi.size()]
			voz.stream = t[0]
			voz.play(t[1])
			get_tree().create_timer(t[2]).timeout.connect(voz.stop)
		else:
			voz.stream = Sfx.streams["gruñido%d" % (randi() % 3)]
			voz.play()


# --- Daño y muerte ------------------------------------------------------------

func es_forma_cabeza(indice: int) -> bool:
	var dueno := shape_find_owner(indice)
	return shape_owner_get_owner(dueno) == cabeza_forma


## Devuelve true si el impacto lo mató.
func recibir_impacto(cantidad: float, en_cabeza: bool, punto: Vector3, dir: Vector3) -> bool:
	if muerto:
		return false
	if titere:
		Red.impacto_zombi(self, cantidad, en_cabeza, punto, dir)
		_sangre(punto, dir, en_cabeza)
		Sfx.play_at("carne", punto, -2.0, randf_range(0.9, 1.1))
		return false
	if en_cabeza and tipo != "bruto":
		cantidad = maxf(cantidad, vida + 1.0)   # en la cabeza: muere de una
	vida -= cantidad * (4.0 if en_cabeza and tipo == "bruto" else 1.0)
	_intentar_corte(punto, dir)
	_sangre(punto, dir, en_cabeza or vida - cantidad * 2.5 <= 0.0)
	Sfx.play_at("carne", punto, -2.0, randf_range(0.9, 1.1))
	var empuje := 1.0 if tipo != "bruto" else 0.3   # empujón corto: más fuerte parecía que patinaban
	velocity += Vector3(dir.x, 0, dir.z).normalized() * empuje
	_t_aturdido = 0.18 if tipo != "bruto" else 0.05
	if estado != Estado.ATACAR:
		alertar()
	if vida <= 0.0:
		_morir(dir, en_cabeza)
		return true
	_mostrar_vida()
	return false


func _sangre(punto: Vector3, dir: Vector3, fuerte := false) -> void:
	if Game.world != null:
		EfectosScript.sangre(Game.world, punto, dir, fuerte)


func _morir(dir: Vector3, en_cabeza: bool) -> void:
	muerto = true
	estado = Estado.MUERTO
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	voz.stop()
	Game.muertes_zombi += 1
	# Charco de sangre que se extiende bajo el cuerpo.
	if Game.world != null:
		EfectosScript.mancha(Game.world, Vector3(global_position.x, global_position.y + 0.02, global_position.z) + Vector3(dir.x, 0, dir.z).normalized() * 0.7,
			Vector3.UP, randf_range(1.4, 2.0) * escala, 3.5)
		if en_cabeza:
			EfectosScript.sangre(Game.world, global_position + Vector3(0, 1.6 * escala, 0), dir + Vector3(0, 0.4, 0), true)
	Game.zombie_killed.emit(global_position, tipo)
	Game.zombi_muerto.emit({"pos": global_position, "tipo": tipo, "modelo": modelo_nombre, "cabeza": en_cabeza, "arma": Game.arma_golpe})
	if bomba:
		bomba = false
		_explotar.call_deferred()
	if en_cabeza:
		Sfx.play_at("impacto", global_position + Vector3.UP * 1.8, 0.0, 0.6)
	# Botín. Los que matan los amigos o los soldados casi no sueltan nada (si no, se amontonan cajas donde
	# ellos disparan), y si ya hay dos cosas tiradas cerca no aparece otra.
	var r := randf()
	var botin := 0.6 if tipo == "bruto" or raro else 0.22   # los raros sueltan más botín
	if Game.arma_golpe == "aliado":
		botin *= 0.15
	var cerca := 0
	for p in get_tree().get_nodes_in_group("botin"):
		if is_instance_valid(p) and p.global_position.distance_to(global_position) < 10.0:
			cerca += 1
	if cerca >= 2:
		r = 1.0
	if titere:
		r = 1.0
	if r < botin and Game.world != null:
		Game.world.crear_pickup("municion", "", global_position + Vector3(0, 0.4, 0)).add_to_group("botin")
		Red.botin("municion", global_position + Vector3(0, 0.4, 0))
	elif r < botin + 0.05 and Game.world != null:
		Game.world.crear_pickup("botiquin", "", global_position + Vector3(0, 0.4, 0)).add_to_group("botin")
		Red.botin("botiquin", global_position + Vector3(0, 0.4, 0))
	if _barra != null:
		_barra.visible = false
	if _ap != null:
		if _ap.has_animation("morir"):
			_ap.play("morir", 0.1)
		else:
			# No trae animación de muerte: el cuerpo se congela y cae de espaldas.
			_ap.pause()
			var caida := create_tween()
			var signo := -1.0 if dir.dot(global_basis.z) > 0.0 else 1.0
			caida.tween_property(cuerpo, "rotation:x", signo * PI / 2 * 0.95, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			caida.parallel().tween_property(cuerpo, "position:y", cuerpo.position.y + 0.15, 0.6)
		var tm := create_tween()
		tm.tween_interval(12.0)
		tm.tween_property(cuerpo, "position:y", -1.2, 3.0)
		tm.tween_callback(queue_free)
		return
	# Caída hacia atrás respecto al disparo.
	var local_dir := global_transform.basis.inverse() * dir
	var signo := 1.0 if local_dir.z >= 0.0 else -1.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(cuerpo, "rotation:x", signo * PI / 2 * 0.95, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(brazo_i, "rotation:x", 0.3, 0.4)
	tw.tween_property(brazo_d, "rotation:x", 2.8, 0.4)
	tw.chain().tween_interval(12.0)
	tw.chain().tween_property(cuerpo, "position:y", -1.2, 3.0)
	tw.chain().tween_callback(queue_free)


# --- Modelos importados (Mixamo) ------------------------------------------------

func _construir_modelo() -> bool:
	if Game.zombi_modelos.is_empty() or Game.zombi_anims == null:
		return false
	var idx := _elegir_modelo()
	_aplicar_rareza(Game.zombi_nombres[idx])
	var modelo: Node3D = Game.zombi_modelos[idx].instantiate()
	cuerpo = Node3D.new()
	add_child(cuerpo)
	cuerpo.add_child(modelo)
	modelo.rotation.y = PI   # Mixamo mira hacia +Z; aquí el frente es -Z
	var esqueletos := modelo.find_children("*", "Skeleton3D", true, false)
	if esqueletos.is_empty():
		cuerpo.queue_free()
		return false
	var esq: Skeleton3D = esqueletos[0]
	_esq = esq
	# Escala para que mida lo que debe, mida lo que mida el archivo.
	var alto := _altura(modelo)
	# Algunos GLB de Sketchfab traen la caja de la malla en otra escala que el esqueleto: si no
	# cuadran, manda la altura de los huesos (la cabeza queda un poco por debajo de la coronilla).
	var alto_h := _altura_huesos(modelo, esq)
	if alto_h > 0.01 and (alto / alto_h > 1.6 or alto / alto_h < 0.6):
		alto = alto_h * 1.06
	var estatura := _estatura(Game.zombi_nombres[idx]) * escala
	if alto > 0.01:
		cuerpo.scale = Vector3.ONE * (estatura / alto)
	cabeza_forma.position = Vector3(0, estatura * 0.92, -0.05)
	_alto_cadera = estatura * 0.53
	var propio: AnimationPlayer = null
	for vieja in modelo.find_children("*", "AnimationPlayer", true, false):
		if propio == null:
			propio = vieja
		vieja.queue_free()
	_ap = AnimationPlayer.new()
	modelo.add_child(_ap)
	_ap.root_node = _ap.get_path_to(modelo)
	var ruta := str(modelo.get_path_to(esq))
	var clave := "%d|%s" % [idx, ruta]
	if not _libs.has(clave):
		var lib: AnimationLibrary = _adaptar_libreria(Game.zombi_anims, esq, ruta)
		# Esqueleto que no es de Mixamo (rastrero, bombardero): usa sus propias animaciones.
		var siempre := false
		for p in PROPIAS_SIEMPRE:
			siempre = siempre or p in Game.zombi_nombres[idx]
		if (_pistas(lib) < 8 or siempre) and propio != null:
			lib = _libreria_propia(propio, modelo)
		_libs[clave] = lib
	_ap.add_animation_library("", _libs[clave])
	_ap.play("reposo" if _ap.has_animation("reposo") else "caminar")
	_ap.seek(randf() * 2.0, true)
	return true


func _altura_huesos(n: Node3D, sk: Skeleton3D) -> float:
	var t := n.global_transform.affine_inverse() * sk.global_transform
	var mn := INF
	var mx := -INF
	for i in sk.get_bone_count():
		var y := (t * sk.get_bone_global_rest(i).origin).y
		mn = minf(mn, y)
		mx = maxf(mx, y)
	return mx - mn


func _altura(n: Node3D) -> float:
	var caja := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var t := n.global_transform.affine_inverse() * m.global_transform
		var a := t * m.get_aabb()
		caja = a if primero else caja.merge(a)
		primero = false
	return caja.size.y


## Reescribe las pistas para que apunten a este esqueleto aunque el prefijo de huesos cambie
## (mixamorig:, mixamorig1:, mixamorig_...).
static func _adaptar_libreria(origen: AnimationLibrary, esq: Skeleton3D, ruta: String) -> AnimationLibrary:
	var re := RegEx.new()
	re.compile("^mixamorig\\d*[:_]")
	var sufijo := RegEx.new()
	sufijo.compile("_\\d+$")   # Sketchfab numera los huesos: mixamorig:Hips_65
	var huesos := {}
	for i in esq.get_bone_count():
		var b := esq.get_bone_name(i)
		huesos[sufijo.sub(re.sub(b, ""), "").to_lower()] = b
	var lib := AnimationLibrary.new()
	for nombre in origen.get_animation_list():
		var anim: Animation = origen.get_animation(nombre).duplicate(true)
		for t in range(anim.get_track_count() - 1, -1, -1):
			var sub := str(anim.track_get_path(t).get_concatenated_subnames())
			var clave := re.sub(sub, "").to_lower()
			if sub == "" or not huesos.has(clave):
				anim.remove_track(t)
				continue
			anim.track_set_path(t, NodePath(ruta + ":" + huesos[clave]))
		_igualar_unidades(anim, esq)
		lib.add_animation(nombre, anim)
	return lib


## Si el esqueleto viene en otras unidades (centímetros en vez de metros), escala las pistas de
## posición según la altura de la cadera en reposo; si no, el modelo se deforma o se agiganta.
static func _igualar_unidades(anim: Animation, esq: Skeleton3D) -> void:
	var factor := 0.0
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D or anim.track_get_key_count(t) == 0:
			continue
		var hueso := str(anim.track_get_path(t).get_concatenated_subnames())
		if not hueso.to_lower().contains("hips"):
			continue
		var i := esq.find_bone(hueso)
		var y0: float = (anim.track_get_key_value(t, 0) as Vector3).y
		if i >= 0 and absf(y0) > 0.001:
			factor = esq.get_bone_rest(i).origin.y / y0
		break
	if factor <= 0.0 or absf(factor - 1.0) < 0.25:
		return
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		for k in anim.track_get_key_count(t):
			anim.track_set_key_value(t, k, (anim.track_get_key_value(t, k) as Vector3) * factor)


func _animar_modelo(_delta: float) -> void:
	var real := velocity if titere else get_real_velocity()   # lo que avanza de verdad (si choca, no camina en el sitio)
	var v := Vector2(real.x, real.z).length()
	var nombre := "reposo"
	var velocidad_anim := 1.0
	if _t_grito > 0.0 and _ap.has_animation("gritar"):
		nombre = "gritar"
	elif _t_golpe > 0.0 or (estado == Estado.ATACAR and _t_ataque > 0.5):
		nombre = "atacar"
	elif v > 0.25:
		# Caminar arrastra los pies (unos 0,3 m/s): si va más rápido que ~2x su paso, trota con la de
		# correr a menor velocidad. Así los pies siempre acompañan lo que avanza.
		nombre = "caminar"
		velocidad_anim = _ritmo("caminar", v, 1.1)
		if _ap.has_animation("correr") and (v > 3.2 or v > _natural("caminar", 1.1) * 2.2):
			nombre = "correr"
			velocidad_anim = _ritmo("correr", v, 5.0)
	if not _ap.has_animation(nombre):
		nombre = "caminar" if _ap.has_animation("caminar") else String(_ap.get_animation_list()[0])
	if _ap.current_animation != nombre and not (nombre == "atacar" and _ap.current_animation == "atacar"):
		_ap.play(nombre, 0.3)
	_ap.speed_scale = velocidad_anim


## Elige el modelo: el último (zz_bruto_*) es para el bruto; el resto según su rareza.
func _elegir_modelo() -> int:
	var n := Game.zombi_modelos.size()
	if tipo == "bruto" or n == 1:
		return n - 1
	if modelo_preferido != "":
		for i in n - 1:
			if modelo_preferido in Game.zombi_nombres[i]:
				return i
	var total := 0.0
	for i in n - 1:
		total += _peso(Game.zombi_nombres[i])
	var r := randf() * total
	for i in n - 1:
		r -= _peso(Game.zombi_nombres[i])
		if r <= 0.0:
			return i
	return 0


## Peso de aparición: 0 si ese zombi todavía no toca en esta parte de la historia.
func _peso(nombre: String) -> float:
	return _rareza(nombre)[0] if Game.desbloqueado(nombre) else 0.0


func _rareza(nombre: String) -> Array:
	for clave in RAREZA:
		if clave in nombre:
			return RAREZA[clave]
	return [3.0, 1.0, 1.0, 1.0, 1.0]


func _aplicar_rareza(nombre: String) -> void:
	modelo_nombre = nombre
	if tipo == "bruto":
		return
	var r := _rareza(nombre)
	vida *= r[1]
	dano *= r[2]
	velocidad *= r[3]
	escala *= r[4]
	raro = r[1] >= 2.0
	bomba = "bombardero" in nombre
	if raro:
		_tono *= 0.8   # gruñido más grave



## Estatura de cada modelo (m): la niña es bajita, el bruto y la calabaza, enormes.
func _estatura(nombre: String) -> float:
	if tipo == "bruto":
		return 1.85
	for par in [["chica", 1.6], ["exploradora", 1.55], ["guerra", 1.76], ["esqueleto", 1.78], ["calabaza", 1.85],
			["obrero", 1.78], ["rastrero", 1.7], ["bombardero", 1.85]]:
		if par[0] in nombre:
			return par[1]
	return 1.72



# --- Animaciones propias y bombardero ---------------------------------------------

static func _pistas(lib: AnimationLibrary) -> int:
	var n := 0
	for a in lib.get_animation_list():
		n = maxi(n, lib.get_animation(a).get_track_count())
	return n


## Librería con las animaciones que trae el propio modelo, renombradas a reposo/caminar/correr...
## Si no trae ninguna con esos nombres (el bombardero solo tiene "Motion"), esa sirve para todo.
static func _libreria_propia(ap: AnimationPlayer, modelo: Node) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var lista := ap.get_animation_list()
	var prefijo := str(modelo.get_path_to(ap.get_node(ap.root_node))) if ap.root_node != NodePath("") else "."
	for nombre in ANIMS_PROPIAS:
		var elegida := ""
		for cand in ANIMS_PROPIAS[nombre]:
			if cand in lista:
				elegida = cand
				break
		if elegida == "" and nombre in ["reposo", "caminar", "correr", "atacar"]:
			for a in lista:
				if a != "RESET" and a != "Default Take":
					elegida = a
					break
		if elegida == "":
			continue
		var anim: Animation = ap.get_animation(elegida).duplicate(true)
		anim.loop_mode = Animation.LOOP_LINEAR if nombre in ["reposo", "caminar", "correr"] else Animation.LOOP_NONE
		if prefijo != ".":
			for t in anim.get_track_count():
				anim.track_set_path(t, NodePath(prefijo + "/" + str(anim.track_get_path(t))))
		# Sin desplazamiento de raíz: el zombi se mueve con su velocidad, no con la animación.
		Game.medir_avance(anim)
		for t in anim.get_track_count():
			if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
				continue
			var hueso := str(anim.track_get_path(t).get_concatenated_subnames()).to_lower()
			if not ("hip" in hueso or "pelvis" in hueso or "root" in hueso) or anim.track_get_key_count(t) == 0:
				continue
			var p0: Vector3 = anim.track_get_key_value(t, 0)
			for k in anim.track_get_key_count(t):
				var p: Vector3 = anim.track_get_key_value(t, k)
				anim.track_set_key_value(t, k, Vector3(p0.x, p.y, p0.z))
		lib.add_animation(nombre, anim)
	return lib


## El bombardero llega hasta ti y revienta.
func _detonar() -> void:
	if muerto:
		return
	bomba = false
	_explotar()
	Game.arma_golpe = "kamikaze"
	recibir_impacto(99999.0, false, global_position + Vector3.UP, -global_basis.z)


func _explotar() -> void:
	var pos := global_position
	if Game.world == null:
		return
	EfectosScript.explosion(Game.world, pos + Vector3(0, 1.0, 0))
	for j in (Red.jugadores_vivos() if Red.activa else [Game.player]):
		if j != null and not j.muerto:
			var d: float = j.global_position.distance_to(pos)
			if d < 7.0:
				j.recibir_dano(lerpf(55.0, 12.0, d / 7.0), pos)
	for z in Game.world.zombis.get_children():
		if z == self or not z.is_in_group("zombis") or z.muerto:
			continue
		var dz: float = z.global_position.distance_to(pos)
		if dz < 6.0:
			Game.arma_golpe = "explosion"
			z.recibir_impacto(lerpf(400.0, 60.0, dz / 6.0), false, z.global_position + Vector3.UP, z.global_position - pos)



# --- Brazos que se desprenden ------------------------------------------------------

func _hueso_brazo(lado: String) -> int:
	if _esq == null:
		return -1
	for i in _esq.get_bone_count():
		var b := _esq.get_bone_name(i).to_lower()
		for patron in BRAZO[lado]:
			if b.begins_with(patron) or b.contains("_" + patron) or b.contains(":" + patron):
				if not "twist" in b and not "fore" in b and not "scalecomp" in b:
					return i
	return -1


## El machete corta brazos; la escopeta de cerca y las explosiones a veces también.
func _intentar_corte(punto: Vector3, dir: Vector3) -> void:
	if _esq == null or brazos_cortados.size() >= 2:
		return
	var prob := 0.0
	match Game.arma_golpe:
		"machete":
			prob = 0.7
		"hacha":
			prob = 0.9
		"escopeta":
			if Game.player != null and global_position.distance_to(Game.player.global_position) < 7.0:
				prob = 0.35
		"explosion":
			prob = 0.5
	if randf() > prob:
		return
	var mejor := ""
	var dmin := INF
	for lado in ["izq", "der"]:
		if brazos_cortados.has(lado):
			continue
		var b := _hueso_brazo(lado)
		if b < 0:
			continue
		var p := _esq.global_transform * _esq.get_bone_global_pose(b).origin
		var d := p.distance_to(punto)
		if d < dmin:
			dmin = d
			mejor = lado
	if mejor != "":
		_cortar(mejor, dir)


func _cortar(lado: String, dir: Vector3) -> void:
	var b := _hueso_brazo(lado)
	brazos_cortados[lado] = true
	if _corte == null:
		_corte = preload("res://scripts/corte.gd").new()
		_esq.add_child(_corte)
	_corte.huesos.append(b)
	var hombro := _esq.global_transform * _esq.get_bone_global_pose(b).origin
	var lateral := global_basis.x * (-1.0 if lado == "izq" else 1.0)
	EfectosScript.brazo_cortado(Game.world, hombro, (dir.normalized() + lateral * 0.8).normalized(), 0.62 * escala)
	EfectosScript.sangre(Game.world, hombro, lateral + Vector3.UP * 0.3, true)
	Sfx.play_at("carne", hombro, 2.0, 0.7)
	dano *= 0.7   # con un brazo menos pega más flojo
	Game.brazo_cortado.emit()



# --- Barra de vida sobre la cabeza (aparece unos segundos al recibir un tiro) ------------

func _mostrar_vida() -> void:
	if _vida_max <= 0.0:
		_vida_max = maxf(vida, 1.0)
	if _barra == null:
		_barra = Node3D.new()
		add_child(_barra)
		var alto := cabeza_forma.position.y + 0.45
		_barra.position = Vector3(0, alto, 0)
		var fondo := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.62, 0.08)
		fondo.mesh = q
		var mf := StandardMaterial3D.new()
		mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mf.albedo_color = Color(0, 0, 0, 0.7)
		mf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mf.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mf.no_depth_test = true
		fondo.material_override = mf
		fondo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_barra.add_child(fondo)
		_relleno = MeshInstance3D.new()
		var q2 := QuadMesh.new()
		q2.size = Vector2(0.58, 0.05)
		_relleno.mesh = q2
		var mr := StandardMaterial3D.new()
		mr.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mr.albedo_color = Color(0.9, 0.1, 0.08)
		mr.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mr.no_depth_test = true
		mr.render_priority = 1
		_relleno.material_override = mr
		_relleno.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_barra.add_child(_relleno)
	var f := clampf(vida / _vida_max, 0.0, 1.0)
	# El relleno se encoge hacia la izquierda (en espacio de pantalla, por eso se escala la malla).
	(_relleno.mesh as QuadMesh).size = Vector2(0.58 * f, 0.05)
	(_relleno.mesh as QuadMesh).center_offset = Vector3(-0.29 * (1.0 - f), 0, 0)
	_barra.visible = true
	_t_barra = 3.0


func _process(delta: float) -> void:
	if _t_barra > 0.0:
		_t_barra -= delta
		if _t_barra <= 0.0 and _barra != null:
			_barra.visible = false



# --- En red: el títere copia al zombi del anfitrión ---------------------------------------------

func recibir_red(pos: Vector3, rot_y: float, est: int, esta_muerto: bool, v: float, vel: float) -> void:
	if muerto:
		return
	if _red_pos == Vector3.ZERO:
		global_position = pos
	_red_pos = pos
	_red_rot = rot_y
	_red_vel = vel
	estado = est
	if v < vida:
		vida = v
		_mostrar_vida()
	if esta_muerto:
		_morir((global_position - Game.player.global_position).normalized() if Game.player else Vector3.FORWARD, false)


func _seguir_red(delta: float) -> void:
	if muerto:
		return
	global_position = global_position.lerp(_red_pos, clampf(delta * 10.0, 0.0, 1.0))
	if global_position.distance_to(_red_pos) > 6.0:
		global_position = _red_pos
	rotation.y = lerp_angle(rotation.y, _red_rot, clampf(delta * 10.0, 0.0, 1.0))
	velocity = -global_basis.z * _red_vel   # solo para que la animación camine/corra al ritmo
	if _ap != null:
		_animar_modelo(delta)
	else:
		_animar(delta)
