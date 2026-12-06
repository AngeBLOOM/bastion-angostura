extends CharacterBody3D
## Una persona viva con modelo animado (assets/personas). Dos modos:
##  - "quieto": sobreviviente en su sitio; si se le acerca el jugador lo mira y saluda; algunos hacen ronda.
##  - "huir": corre hacia 'meta' perseguido (ver huidas.gd); al llegar desaparece, si lo alcanzan queda muerto.
##  - "escolta": espera a que el jugador llegue y luego lo sigue. Los zombis cercanos lo atacan; si muere,
##    la misión falla. Al llegar al destino se queda ahí ("quieto").

const Escalones := preload("res://scripts/escalones.gd")
const Persona := preload("res://scripts/persona.gd")
const Efectos := preload("res://scripts/efectos.gd")

signal murio(civil: Node3D)

var nombre := "Sobreviviente"
var modelo := "casual_2"
var modo := "quieto"
var ronda := Vector3.ZERO   # "quieto": si no es cero, camina de ida y vuelta hasta origen + ronda
var herido := false          # escolta: camina, no corre
var puesto := 0              # escolta: lugar en la fila detrás del jugador
var vida := 100.0
var muerto := false
var siguiendo := false
var refugio := Vector3.INF   # escolta: el jugador ya llegó; entra hasta aquí
var meta := Vector3.ZERO     # huir: hacia dónde corre
var titere := false          # en red, en la PC de un compañero: copia lo que hace en el anfitrión
var _red_pos := Vector3.ZERO
var _red_rot := 0.0

var _ap: AnimationPlayer
var _etiqueta: Label3D
var _agente: NavigationAgent3D
var _origen := Vector3.ZERO
var _rot0 := 0.0
var _saludo := false
var _t_golpe := 0.0
var _t_queja := 0.0
var _t_presa := 0.0
var _t_ruta := 0.0
var _t_trabado := 0.0
var _t_esquivar := 0.0
var _lado := 1.0
var _hacia_ronda := true
var _t_espera := 0.0
var _iniciado := false       # el origen se toma en el primer cuadro: en _ready aún no tiene su posición
var _t_accion := 0.0         # saludo / "usar" en curso: no se interrumpe con la de moverse
var _rastro: Array[Vector3] = []   # escolta: por dónde pasó el jugador (para no perderse ni atravesar paredes)
var _t_rastro := 0.0
var _t_seguir := 0.0
var _punto_seguir := Vector3.ZERO

const QUEJAS := ["¡Ayúdame!", "¡Me agarró uno!", "¡Quítamelo de encima!", "¡No me dejes!"]


func _ready() -> void:
	add_to_group("civiles")
	collision_layer = 16
	collision_mask = 1
	var forma := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	forma.shape = cap
	forma.position.y = 0.9
	add_child(forma)
	var cuerpo := Node3D.new()
	add_child(cuerpo)
	_ap = Persona.montar(cuerpo, modelo, false, randf_range(1.68, 1.84))
	_etiqueta = Label3D.new()
	_etiqueta.font_size = 30
	_etiqueta.pixel_size = 0.0032
	_etiqueta.modulate = Color(0.85, 0.95, 1.0)
	_etiqueta.outline_size = 8
	_etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiqueta.position = Vector3(0, 2.05, 0)
	add_child(_etiqueta)
	_actualizar_etiqueta()
	_agente = NavigationAgent3D.new()
	_agente.path_desired_distance = 0.8
	_agente.target_desired_distance = 0.9
	_agente.radius = 0.35
	_agente.height = 1.8
	add_child(_agente)
	_t_espera = randf_range(1.0, 4.0)
	Persona.animar(_ap, "reposo" if modo == "escolta" else ("neutral" if randf() < 0.5 else "reposo"))
	if _ap != null:
		_ap.seek(randf() * 1.5, true)   # que no respiren todos al mismo tiempo
	if not is_in_group("huyendo"):   # los que huyen solo existen en el anfitrión
		Red.registrar_entidad(self)


func _actualizar_etiqueta() -> void:
	if modo == "escolta" and not muerto:
		_etiqueta.text = "%s  %d%%" % [nombre, ceili(vida)]
		_etiqueta.modulate = Color(0.85, 0.95, 1.0).lerp(Color(1.0, 0.35, 0.3), 1.0 - vida / 100.0)
	else:
		_etiqueta.text = nombre


## Los zombis llaman a esto al morder (igual que al jugador).
func recibir_dano(cantidad: float, desde: Vector3) -> void:
	if muerto:
		return
	vida -= cantidad
	_actualizar_etiqueta()
	Sfx.play_at("carne", global_position + Vector3.UP * 1.2, -4.0, randf_range(0.9, 1.1))
	if Game.world != null:
		Efectos.sangre(Game.world, global_position + Vector3.UP * 1.1, (global_position - desde).normalized())
	if vida <= 0.0:
		_morir()
		return
	_t_accion = 0.5
	Persona.animar(_ap, "golpe", 0.0, 0.08)
	if _ap != null:
		_ap.seek(0.0, true)
	if _t_queja <= 0.0:
		_t_queja = 6.0
		var linea := "%s: %s" % [nombre.to_upper(), QUEJAS[randi() % QUEJAS.size()]]
		Game.hud.aviso(linea)
		if not Sfx.hablando():
			Sfx.voz(linea)


func _morir() -> void:
	muerto = true
	vida = 0.0
	remove_from_group("civiles")
	collision_layer = 0
	_etiqueta.text = nombre + " ✝"
	_etiqueta.modulate = Color(0.6, 0.6, 0.6)
	Persona.animar(_ap, "morir", 0.0, 0.1)
	Sfx.play_at("herido", global_position + Vector3.UP, -2.0, 0.85)
	if modo == "huir":
		_etiqueta.text = ""
		set_physics_process(false)
		# Queda tirado: se congela en una malla fija para no pesar.
		get_tree().create_timer(2.5).timeout.connect(func():
			if is_instance_valid(self):
				for h in get_children():
					if h is Node3D and h.get_child_count() > 0 and h != _etiqueta:
						Persona.congelar(h))
	murio.emit(self)


## Ya llegó: se queda ahí como sobreviviente.
func quedarse(rot_y := INF) -> void:
	modo = "quieto"
	siguiendo = false
	ronda = Vector3.ZERO
	_origen = global_position
	_rot0 = rotation.y if rot_y == INF else rot_y
	_actualizar_etiqueta()


func _physics_process(delta: float) -> void:
	if muerto:
		return
	if titere:
		_seguir_red(delta)
		return
	if not _iniciado:
		_iniciado = true
		_origen = global_position
		_rot0 = rotation.y
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	_t_queja -= delta
	_t_accion -= delta
	var j: Node3D = Game.player
	if Red.activa:
		# Sigue (o mira) al jugador del equipo que tenga más cerca.
		var dmin := INF
		for p in Red.jugadores_vivos():
			var d: float = p.global_position.distance_to(global_position)
			if d < dmin:
				dmin = d
				j = p
	if j == null:
		return
	var destino := global_position
	var vel_max := 0.0
	var dist_j := global_position.distance_to(j.global_position)
	if modo == "huir":
		destino = meta
		vel_max = 5.2
		_saludo = true   # no se para a saludar
		if Vector2(meta.x - global_position.x, meta.z - global_position.z).length() < 2.0:
			queue_free()   # se salvó (o eso cree)
			return
		_t_presa -= delta
		if _t_presa <= 0.0:
			_t_presa = 0.8
			_atraer_zombis()
	elif modo == "escolta":
		if not siguiendo and dist_j < 6.0:
			siguiendo = true
		if siguiendo:
			_t_rastro -= delta
			if _t_rastro <= 0.0 and j.is_on_floor():
				_t_rastro = 0.3
				if _rastro.is_empty() or _rastro[-1].distance_to(j.global_position) > 0.8:
					_rastro.append(j.global_position)
					if _rastro.size() > 60:
						_rastro.pop_front()
			# Lo sigue por donde pasó, guardando distancia (los que van más atrás, un poco más lejos).
			var cerca := 2.4 + puesto * 1.4
			_t_seguir -= delta
			if _t_seguir <= 0.0:
				_t_seguir = 0.3
				_punto_seguir = j.global_position
				if not _visible(j.global_position):
					# No lo ve (dobló una esquina): va al punto más reciente de su rastro que sí ve.
					for k in range(_rastro.size() - 1, -1, -1):
						if _visible(_rastro[k]):
							_punto_seguir = _rastro[k]
							break
			destino = _punto_seguir
			if dist_j < cerca:
				destino = global_position
			if refugio != Vector3.INF:
				destino = refugio + Vector3(puesto * 1.2 - 0.6, 0, 0)
			vel_max = 2.1 if herido else 5.0
			if dist_j > 32.0:
				# Se quedó muy atrás (o el jugador subió a un carro): aparece en el rastro, detrás de él.
				var atras := j.global_position
				for k in range(_rastro.size() - 1, -1, -1):
					atras = _rastro[k]
					if atras.distance_to(j.global_position) > cerca + 1.0:
						break
				global_position = atras + Vector3(0, 0.3, 0)
				velocity = Vector3.ZERO
				return
		_t_presa -= delta
		if _t_presa <= 0.0:
			_t_presa = 0.8
			_atraer_zombis()
	elif ronda != Vector3.ZERO and dist_j > 4.0:
		_t_espera -= delta
		if _t_espera <= 0.0:
			destino = _origen + ronda if _hacia_ronda else _origen
			vel_max = 1.3
			if Vector2(destino.x - global_position.x, destino.z - global_position.z).length() < 0.6:
				_hacia_ronda = not _hacia_ronda
				_t_espera = randf_range(2.5, 6.0)
	var d := Vector3(destino.x - global_position.x, 0, destino.z - global_position.z)
	var dir := Vector3.ZERO
	var vel := 0.0
	if vel_max > 0.0 and d.length() > (0.6 if modo == "escolta" else 0.4):
		dir = _direccion_hacia(destino, delta)
		vel = clampf(d.length() * 1.3, 1.0, vel_max)
		if _t_esquivar > 0.0:
			_t_esquivar -= delta
			dir = (dir * 0.35 + Vector3(-dir.z, 0, dir.x) * _lado).normalized()
	if _t_accion > 0.0:
		vel *= 0.2
	velocity.x = move_toward(velocity.x, dir.x * vel, 12.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * vel, 12.0 * delta)
	move_and_slide()
	Escalones.subir(self, dir * vel)
	var real := get_real_velocity()
	var v := Vector2(real.x, real.z).length()
	if vel > 0.6 and v < vel * 0.25:
		_t_trabado += delta
		if _t_trabado > 0.6:
			_t_trabado = 0.0
			_t_esquivar = randf_range(0.5, 1.0)
			_lado = 1.0 if randf() < 0.5 else -1.0
	else:
		_t_trabado = 0.0
	# A dónde mira: hacia donde camina; quieto, al jugador si está cerca; si no, a su lado de siempre.
	var ang := rotation.y
	if v > 0.4:
		ang = atan2(-real.x, -real.z)
	elif dist_j < 7.0:
		var a := j.global_position - global_position
		ang = atan2(-a.x, -a.z)
	elif modo == "quieto":
		ang = _rot0
	rotation.y = lerp_angle(rotation.y, ang, clampf(delta * 5.0, 0.0, 1.0))
	_animar(v, dist_j)


func _animar(v: float, dist_j: float) -> void:
	if _t_accion > 0.0:
		return
	# Saluda la primera vez que el jugador se acerca... salvo que haya zombis cerca: ahí nadie saluda.
	if not _saludo and dist_j < 9.0 and v < 0.3 and not _zombis_cerca(18.0):
		_saludo = true
		_t_accion = 1.6
		Persona.animar(_ap, "saludar", 0.0, 0.25)
		if _ap != null:
			_ap.seek(0.0, true)
		return
	Persona.moverse(_ap, v, "reposo")


## Los zombis que pasan cerca de esta persona van por ella en vez de por el jugador.
func _atraer_zombis() -> void:
	if Game.world == null:
		return
	for z in Game.world.zombis.get_children():
		if not z.is_in_group("zombis") or z.muerto or not ("presa" in z):
			continue
		var dz: float = z.global_position.distance_to(global_position)
		if dz < 9.0 and dz < z.global_position.distance_to(Game.player.global_position) - 1.0:
			z.presa = self


## Hablar con [E]: se gira, hace un gesto y cuenta lo suyo.
func gesto() -> void:
	_t_accion = 1.4
	Persona.animar(_ap, "usar", 0.0, 0.2)
	if _ap != null:
		_ap.seek(0.0, true)


func _direccion_hacia(destino: Vector3, delta: float) -> Vector3:
	_t_ruta -= delta
	if _t_ruta <= 0.0:
		_t_ruta = 0.35
		_agente.target_position = destino
	var sig := _agente.get_next_path_position()
	var d := sig - global_position
	d.y = 0.0
	if d.length() < 0.1:
		d = destino - global_position
		d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO


## ¿Hay línea recta despejada (sin paredes) hasta ese punto?
func _visible(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0), 1)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _zombis_cerca(radio: float) -> bool:
	if Game.world == null:
		return false
	for z in Game.world.zombis.get_children():
		if z.is_in_group("zombis") and not z.muerto and z.global_position.distance_to(global_position) < radio:
			return true
	return false



# --- En red ----------------------------------------------------------------------------------------

func recibir_red(pos: Vector3, rot_y: float, anim: String, v: float, esta_muerto: bool) -> void:
	if _red_pos == Vector3.ZERO:
		global_position = pos
	_red_pos = pos
	_red_rot = rot_y
	if v != vida and not muerto:
		vida = v
		_actualizar_etiqueta()
	if esta_muerto and not muerto:
		_morir()
		return
	if _ap != null and anim != "" and _ap.has_animation(anim) and _ap.current_animation != anim:
		_ap.play(anim, 0.2)


func _seguir_red(delta: float) -> void:
	if muerto or _red_pos == Vector3.ZERO:
		return
	global_position = global_position.lerp(_red_pos, clampf(delta * 8.0, 0.0, 1.0))
	if global_position.distance_to(_red_pos) > 6.0:
		global_position = _red_pos
	rotation.y = lerp_angle(rotation.y, _red_rot, clampf(delta * 8.0, 0.0, 1.0))
