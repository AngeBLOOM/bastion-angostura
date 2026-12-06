extends CharacterBody3D
const ManoCC := preload("res://scripts/mano_cc.gd")
const Escalones := preload("res://scripts/escalones.gd")
## Jugador en primera persona: movimiento, armas, linterna, botiquines e interacción.

signal murio
signal acierto(mortal: bool)
signal herido(desde: Vector3)

const ARMAS := {
	"pistola": {"nombre": "Pistola", "dano": 34.0, "cadencia": 0.2, "cargador": 12, "max_reserva": 120,
		"dispersion": 0.012, "perdigones": 1, "alcance": 90.0, "recarga": 1.2, "auto": false,
		"retroceso": 0.022, "ruido": 30.0, "caja": 24},
	"escopeta": {"nombre": "Escopeta", "dano": 17.0, "cadencia": 0.8, "cargador": 6, "max_reserva": 42,
		"dispersion": 0.075, "perdigones": 9, "alcance": 35.0, "recarga": 2.0, "auto": false,
		"retroceso": 0.065, "ruido": 45.0, "caja": 8},
	"rifle": {"nombre": "Rifle", "dano": 27.0, "cadencia": 0.095, "cargador": 30, "max_reserva": 210,
		"dispersion": 0.018, "perdigones": 1, "alcance": 110.0, "recarga": 1.8, "auto": true,
		"retroceso": 0.016, "ruido": 40.0, "caja": 30},
	"mac10": {"nombre": "MAC-10 dobles", "dano": 15.0, "cadencia": 0.055, "cargador": 64, "max_reserva": 320,
		"dispersion": 0.04, "perdigones": 1, "alcance": 60.0, "recarga": 1.6, "auto": true,
		"retroceso": 0.01, "ruido": 30.0, "caja": 48},
}
const ORDEN := ["pistola", "escopeta", "rifle", "mac10"]
const VIDA_MAX := 100.0
const CAMINAR := 4.6
const CORRER := 8.4
const AGACHADO := 2.3
const SALTO := 4.8
const GRAVEDAD := 15.0
const FOV := 75.0

var vida := VIDA_MAX
var vida_max := VIDA_MAX
var mult_velocidad := 1.0
var resistencia := 100.0
var _agotado := false
var botiquines := 1
var molotovs := 0
var armas: Array = []
var cargador := {}
var reserva := {}
var actual := ""
var objetos: Array = []
var muerto := false
var bloqueado := false
var agachado := false
var apuntando := false

var cabeza: Node3D
var camara: Camera3D
var linterna: SpotLight3D
var vista: Node3D
var modelos := {}
var fogonazo: Node3D
var _humo_tex: Texture2D
var luz_fogonazo: OmniLight3D
var forma: CollisionShape3D
var vehiculo: Node3D = null   # carro o moto que se está manejando

var interactuable: Node = null
var modo_camara := "primera"   # primera | tercera | dron
var _cuerpo3p: Node3D
var _ap3p: AnimationPlayer
var _anim_propia := ""
var uso_progreso := 0.0

var _cd := 0.0
var _recargando := 0.0
var _t_cuchillo := 0.0
var cuerpo := "machete"   # arma cuerpo a cuerpo que se lleva (machete, bate, hacha, palanca)
var _t_golpe_cc := 0.5    # cuánto dura el golpe del arma cuerpo a cuerpo actual
var _avisado_sin_balas := false
var _t_fogonazo := 0.0
var _patada := 0.0
var _bob := 0.0
var _paso_previo := 0.0
var _sacudida := 0.0
var _t_sin_dano := 10.0
var _t_resist := 0.0
var _t_latido := 0.0
var _cambio := 0.0


func _ready() -> void:
	add_to_group("jugador")
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.3
	forma = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.9
	forma.shape = cap
	forma.position.y = 0.95
	add_child(forma)

	cabeza = Node3D.new()
	cabeza.position.y = 1.74
	add_child(cabeza)
	camara = Camera3D.new()
	camara.fov = FOV
	camara.near = 0.03
	camara.far = 260.0
	if Game.world != null and Game.world.nivel == "maracay":
		camara.far = 1300.0   # para ver la cordillera del Henri Pittier al norte
	cabeza.add_child(camara)
	camara.make_current()

	linterna = SpotLight3D.new()
	linterna.light_color = Color(1.0, 0.95, 0.85)
	linterna.light_energy = 4.0
	linterna.spot_range = 32.0
	linterna.spot_angle = 26.0
	linterna.spot_attenuation = 0.9
	linterna.shadow_enabled = Game.calidad_alta
	linterna.light_cull_mask = 0xFFFFF & ~2   # no ilumina el arma en primera persona
	linterna.position = Vector3(0.15, -0.1, 0)
	camara.add_child(linterna)

	vista = Node3D.new()
	camara.add_child(vista)
	var relleno := OmniLight3D.new()
	relleno.light_cull_mask = 2
	relleno.light_energy = 1.1
	relleno.omni_range = 2.2
	relleno.position = Vector3(-0.2, 0.45, 0.25)
	camara.add_child(relleno)
	_crear_modelos()


# --- Modelos en primera persona ---------------------------------------------

func _pieza(padre: Node3D, pos: Vector3, tam: Vector3, color: Color, metal := 0.3, rot_x := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = 0.45
	mi.material_override = m
	mi.position = pos
	mi.rotation.x = rot_x
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(mi)
	return mi


func _crear_modelos() -> void:
	var negro := Color(0.09, 0.09, 0.1)
	var acero := Color(0.3, 0.31, 0.33)
	var madera := Color(0.35, 0.2, 0.1)
	var piel := Color(0.75, 0.58, 0.45)

	var p := Node3D.new()
	_pieza(p, Vector3(0, 0, -0.06), Vector3(0.045, 0.05, 0.21), acero, 0.7)
	_pieza(p, Vector3(0, -0.07, 0.03), Vector3(0.04, 0.12, 0.055), negro, 0.1, 0.25)
	_pieza(p, Vector3(0, -0.12, 0.07), Vector3(0.09, 0.08, 0.12), piel, 0.0)
	p.set_meta("boca", Vector3(0, 0.0, -0.18))
	modelos["pistola"] = p

	var e := Node3D.new()
	_pieza(e, Vector3(0, 0.015, -0.32), Vector3(0.04, 0.04, 0.62), acero, 0.7)
	_pieza(e, Vector3(0, -0.03, -0.3), Vector3(0.06, 0.05, 0.2), madera, 0.0)
	_pieza(e, Vector3(0, 0, 0.0), Vector3(0.06, 0.085, 0.22), negro, 0.4)
	_pieza(e, Vector3(0, -0.05, 0.22), Vector3(0.05, 0.1, 0.26), madera, 0.0, -0.15)
	_pieza(e, Vector3(-0.03, -0.07, -0.3), Vector3(0.08, 0.07, 0.1), piel, 0.0)
	e.set_meta("boca", Vector3(0, 0.015, -0.64))
	modelos["escopeta"] = e

	var r := Node3D.new()
	_pieza(r, Vector3(0, 0, -0.1), Vector3(0.06, 0.09, 0.42), negro, 0.4)
	_pieza(r, Vector3(0, 0.01, -0.46), Vector3(0.03, 0.03, 0.3), negro, 0.6)
	_pieza(r, Vector3(0, -0.11, -0.12), Vector3(0.04, 0.15, 0.07), negro, 0.3, -0.25)
	_pieza(r, Vector3(0, -0.02, 0.2), Vector3(0.05, 0.08, 0.24), negro, 0.2)
	_pieza(r, Vector3(0, 0.065, -0.06), Vector3(0.025, 0.04, 0.09), acero, 0.6)
	_pieza(r, Vector3(-0.03, -0.06, -0.3), Vector3(0.08, 0.07, 0.1), piel, 0.0)
	r.set_meta("boca", Vector3(0, 0.01, -0.62))
	modelos["rifle"] = r

	var c := Node3D.new()
	_pieza(c, Vector3(0, 0, 0), Vector3(0.03, 0.03, 0.11), negro, 0.1)
	_pieza(c, Vector3(0, 0.005, -0.14), Vector3(0.008, 0.035, 0.18), Color(0.8, 0.82, 0.85), 0.9)
	_pieza(c, Vector3(0, -0.01, 0.02), Vector3(0.07, 0.07, 0.09), piel, 0.0)
	modelos["cuchillo"] = c

	_modelos_reales(piel)
	_crear_mac10()
	for k in modelos:
		vista.add_child(modelos[k])
		modelos[k].visible = false

	_crear_fogonazo()


func _modelo_visible() -> String:
	if _t_cuchillo > 0.0 or actual == "":
		return "cuchillo"
	return actual


# --- Estado para el punto de control -----------------------------------------

func estado() -> Dictionary:
	return {
		"armas": armas.duplicate(),
		"cargador": cargador.duplicate(),
		"reserva": reserva.duplicate(),
		"botiquines": botiquines,
		"molotovs": molotovs,
		"actual": actual,
		"cuerpo": cuerpo,
	}


func aplicar(cp: Dictionary) -> void:
	armas = cp.get("armas", []).duplicate()
	cargador = cp.get("cargador", {}).duplicate()
	reserva = cp.get("reserva", {}).duplicate()
	botiquines = cp.get("botiquines", 1)
	molotovs = cp.get("molotovs", 0)
	cuerpo = cp.get("cuerpo", "machete")
	if cuerpo != "machete" and is_inside_tree():
		_modelo_cuerpo()
	var h: Dictionary = Game.heroe if not Game.heroe.is_empty() else Game.HEROES[0]
	vida_max = VIDA_MAX + h.vida
	mult_velocidad = h.velocidad
	var a: String = cp.get("actual", "")
	actual = ""
	if a in armas:
		equipar(a)
	elif armas.size() > 0:
		equipar(armas[0])
	vida = vida_max


# --- Entrada ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		_reporte()
		return
	if muerto or bloqueado:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := Game.sensibilidad * (0.6 if apuntando else 1.0)
		rotate_y(-event.relative.x * sens)
		cabeza.rotation.x = clampf(cabeza.rotation.x - event.relative.y * sens, -1.5, 1.5)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("vista"):
		cambiar_vista()
	elif event.is_action_pressed("linterna"):
		linterna.visible = not linterna.visible
		Sfx.play("vacio", -8.0, 1.6)
	elif event.is_action_pressed("curar"):
		usar_botiquin()
	elif event.is_action_pressed("lanzar"):
		lanzar_molotov()
	elif event.is_action_pressed("recargar"):
		recargar()
	elif event.is_action_pressed("cuchillo"):
		cuchillada()
	elif event.is_action_pressed("arma_1"):
		equipar("pistola")
	elif event.is_action_pressed("arma_2"):
		equipar("escopeta")
	elif event.is_action_pressed("arma_3"):
		equipar("rifle")
	elif event.is_action_pressed("arma_4"):
		equipar("mac10")
	elif event.is_action_pressed("arma_sig"):
		_ciclar(1)
	elif event.is_action_pressed("arma_ant"):
		_ciclar(-1)


func linterna_encendida() -> bool:
	return linterna.visible


func _ciclar(paso: int) -> void:
	if armas.size() < 2:
		return
	var orden: Array = []
	for a in ORDEN:
		if a in armas:
			orden.append(a)
	var i := orden.find(actual)
	equipar(orden[(i + paso + orden.size()) % orden.size()])


func equipar(id: String) -> void:
	if not id in armas or id == actual:
		return
	actual = id
	_recargando = 0.0
	_cambio = 0.35
	_cd = maxf(_cd, 0.3)
	Sfx.play("vacio", -6.0, 0.8)


# --- Bucle --------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if vehiculo != null:
		# Manejando: el cuerpo va con el vehículo (los zombis lo siguen ahí) y no se camina ni dispara.
		global_position = vehiculo.global_position + Vector3(0, 0.4, 0)
		velocity = Vector3.ZERO
		return
	if not is_on_floor():
		velocity.y -= GRAVEDAD * delta
	if muerto or bloqueado:
		velocity.x = move_toward(velocity.x, 0, 20 * delta)
		velocity.z = move_toward(velocity.z, 0, 20 * delta)
		move_and_slide()
		return

	var entrada := Input.get_vector("izquierda", "derecha", "adelante", "atras")
	var dir := (transform.basis * Vector3(entrada.x, 0, entrada.y)).normalized()
	agachado = Input.is_action_pressed("agacharse")
	apuntando = Input.is_action_pressed("apuntar") and actual != "" and _recargando <= 0.0
	# Agotado: al vaciarse la resistencia hay que recuperar un poco antes de volver a correr (sin tirones).
	if resistencia <= 0.5:
		_agotado = true
	elif resistencia > 30.0:
		_agotado = false
	var corriendo := Input.is_action_pressed("correr") and entrada.y < -0.1 and not _agotado \
		and not agachado and not apuntando and is_on_floor()

	var vel := CAMINAR * mult_velocidad
	if corriendo:
		vel = CORRER * mult_velocidad
	elif agachado:
		vel = AGACHADO
	elif apuntando:
		vel = CAMINAR * 0.6

	if corriendo and entrada.length() > 0.1:
		resistencia = maxf(0.0, resistencia - 11.0 * delta / mult_velocidad)   # unos 9 s corriendo
		_t_resist = 0.7
	else:
		_t_resist -= delta
		if _t_resist <= 0.0:
			resistencia = minf(100.0, resistencia + 22.0 * delta)

	var acel := 40.0 if is_on_floor() else 8.0
	velocity.x = move_toward(velocity.x, dir.x * vel, acel * delta)
	velocity.z = move_toward(velocity.z, dir.z * vel, acel * delta)
	# Colgado: sin piso pero sin caer (trabado en un borde inclinado). Puede saltar igual y además se
	# despega solo de la pared, para no quedar atrapado.
	if not is_on_floor() and absf(get_real_velocity().y) < 0.3:
		_t_colgado += delta
	else:
		_t_colgado = 0.0
	if _t_colgado > 0.8 and get_slide_collision_count() > 0:
		var n := get_slide_collision(0).get_normal()
		global_position += Vector3(n.x, 0, n.z).normalized() * 0.25 + Vector3(0, 0.05, 0)
		_t_colgado = 0.0
	if Input.is_action_just_pressed("saltar") and (is_on_floor() or _t_colgado > 0.25) and not agachado:
		velocity.y = SALTO
	move_and_slide()
	Escalones.subir(self, Vector3(dir.x, 0, dir.z) * vel)
	_anotar_choques()

	# Agacharse: baja la cabeza y la cápsula.
	var alto_obj := 1.1 if agachado else 1.74
	cabeza.position.y = lerpf(cabeza.position.y, alto_obj, delta * 10.0)
	var cap: CapsuleShape3D = forma.shape
	cap.height = lerpf(cap.height, 1.25 if agachado else 1.9, delta * 10.0)
	forma.position.y = cap.height / 2

	_armas(delta)
	_interaccion(delta)
	if not muerto and Game.world.muerte_agua and global_position.y < -2.5:
		Game.hud.aviso("Te arrastró el río...")
		recibir_dano_forzado(9999.0)
	elif not muerto and global_position.y < Game.world.limite_caida:
		recibir_dano_forzado(9999.0)

	_t_sin_dano += delta
	if _t_sin_dano > 6.0 and vida < 35.0:
		vida = minf(35.0, vida + 2.5 * delta)

	# Pasos y balanceo de cámara.
	var v := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and v > 0.5:
		_bob += delta * v * 1.8
		var s := sin(_bob)
		if s < -0.95 and _paso_previo >= -0.95:
			Sfx.paso(-20.0 if agachado else -12.0)
			if corriendo:
				Game.hacer_ruido(global_position, 12.0)
		_paso_previo = s
	else:
		_bob = lerpf(_bob, roundf(_bob / PI) * PI, delta * 5.0)


func _process(delta: float) -> void:
	# Cámara: balanceo, sacudida y zoom al apuntar.
	var bob_y := sin(_bob) * 0.045
	var bob_x := cos(_bob * 0.5) * 0.03
	_sacudida = maxf(0.0, _sacudida - delta)
	var sh := _sacudida * 0.25
	camara.position = Vector3(bob_x + randf_range(-sh, sh), bob_y + randf_range(-sh, sh), 0)
	camara.rotation = Vector3.ZERO
	_camara_especial(delta)

	# Arma en pantalla.
	var visible_id := _modelo_visible()
	for k in modelos:
		modelos[k].visible = (k == visible_id) and not muerto and modo_camara == "primera"
	var base := Vector3(0.2, -0.19, -0.36)
	match visible_id:
		"pistola":
			base = Vector3(0.15, -0.2, -0.34)   # más arriba que antes: ahora se ve la mano en la empuñadura
		"rifle":
			base = Vector3(0.17, -0.2, -0.36)
		"escopeta":
			base = Vector3(0.17, -0.21, -0.55)   # más adelante: la escopeta es corta y las manos quedaban detrás de la cámara
		"cuchillo":
			base = Vector3(0.2, -0.26, -0.34)
	var brazo_cc: bool = visible_id == "cuchillo" and modelos["cuchillo"].has_meta("brazo")
	if visible_id == "mac10" or brazo_cc:
		base = Vector3.ZERO   # el rig de brazos ya trae su encuadre
	elif apuntando:
		base = Vector3(0.0, -0.062 if actual == "rifle" else -0.04, -0.3)
	_patada = maxf(0.0, _patada - delta * 6.0)
	var ofs := Vector3(bob_x * 0.4, bob_y * 0.4, _patada * 0.09)
	var rot := Vector3(_patada * 0.35, 0, 0)
	if _recargando > 0.0 and actual != "mac10":
		var f := sin(clampf(1.0 - _recargando / ARMAS[actual].recarga, 0.0, 1.0) * PI)
		ofs.y -= f * 0.12
		rot.x -= f * 0.6
		rot.z = f * 0.4
	if _cambio > 0.0:
		_cambio = maxf(0.0, _cambio - delta)
		ofs.y -= _cambio * 0.5
	if brazo_cc:
		# El brazo hace el golpe él solo (desde el hombro y la muñeca).
		ManoCC.aplicar_golpe(modelos["cuchillo"], (1.0 - _t_cuchillo / _t_golpe_cc) if _t_cuchillo > 0.0 else 0.0)
	elif _t_cuchillo > 0.0:
		var f := sin((1.0 - _t_cuchillo / _t_golpe_cc) * PI)
		ofs += Vector3(-f * 0.15, f * 0.05, -f * 0.2)
		rot.y = f * 0.9
		rot.x = -f * 0.3
	if corriendo_visual():
		rot.y += 0.5
		ofs += Vector3(0.05, -0.04, 0)
	vista.position = vista.position.lerp(base + ofs, minf(1.0, delta * 18.0))
	vista.rotation = vista.rotation.lerp(rot, minf(1.0, delta * 18.0))
	var m: Node3D = modelos[visible_id]
	if m.has_meta("boca"):
		fogonazo.position = m.position + m.get_meta("boca")
		luz_fogonazo.position = fogonazo.position
	_t_fogonazo -= delta
	fogonazo.visible = _t_fogonazo > 0.0 and modo_camara == "primera"
	luz_fogonazo.light_energy = 4.0 if _t_fogonazo > 0.0 else 0.0

	_mac_fin_recarga()
	# Latido con poca vida.
	if vida < 30.0 and not muerto:
		_t_latido -= delta
		if _t_latido <= 0.0:
			_t_latido = 0.9
			Sfx.play("latido", -4.0)


func corriendo_visual() -> bool:
	return Input.is_action_pressed("correr") and resistencia > 1.0 and Vector2(velocity.x, velocity.z).length() > 6.0


# --- Armas --------------------------------------------------------------------

func _armas(delta: float) -> void:
	_cd -= delta
	_t_cuchillo = maxf(0.0, _t_cuchillo - delta)
	if _recargando > 0.0:
		_recargando -= delta
		if _recargando <= 0.0:
			var cap: int = ARMAS[actual].cargador
			var toma: int = mini(cap - cargador[actual], reserva[actual])
			cargador[actual] += toma
			reserva[actual] -= toma
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if actual == "":
		if Input.is_action_just_pressed("disparar"):
			cuchillada()
		return
	var a: Dictionary = ARMAS[actual]
	var quiere: bool = Input.is_action_pressed("disparar") if a.auto else Input.is_action_just_pressed("disparar")
	if quiere and cargador[actual] <= 0 and reserva.get(actual, 0) <= 0 and _recargando <= 0.0:
		if Input.is_action_just_pressed("disparar"):
			_sin_balas()
		return
	if quiere and _cd <= 0.0 and _recargando <= 0.0 and _t_cuchillo <= 0.0 and _cambio <= 0.0:
		_disparar(a)


func _disparar(a: Dictionary) -> void:
	if cargador[actual] <= 0:
		Sfx.play("vacio")
		_cd = 0.3
		recargar()
		return
	cargador[actual] -= 1
	_cd = a.cadencia
	Game.disparos += 1
	Sfx.play(actual, -3.0, randf_range(0.95, 1.05))
	Red.disparo(actual)   # en red: el disparo suena en las PCs de los compañeros
	if actual == "escopeta" and Sfx.streams.has("bombeo") and cargador[actual] > 0:
		# Escopeta de bombeo: clac-clac después de cada tiro.
		get_tree().create_timer(0.38).timeout.connect(func(): Sfx.play("bombeo", -5.0, randf_range(0.97, 1.03)))
	Game.hacer_ruido(global_position, a.ruido)
	_t_fogonazo = 0.045
	var tam: float = {"pistola": 0.9, "rifle": 1.15, "escopeta": 1.7}.get(actual, 1.0)
	fogonazo.scale = Vector3.ONE * tam * randf_range(0.8, 1.2)
	fogonazo.rotation.z = randf() * TAU
	if actual == "mac10" and not _mac_bocas.is_empty():
		_mac_lado = (_mac_lado + 1) % _mac_bocas.size()
		fogonazo.global_position = _punta_mac(_mac_bocas[_mac_lado])
		fogonazo.scale *= 0.6
	_humo_disparo()
	_patada = 1.0
	# La bala sale hacia donde estaba la mira AL APRETAR; el retroceso levanta la cámara después.
	var espacio := get_world_3d().direct_space_state
	var origen := camara.global_position
	var base := camara.global_basis
	cabeza.rotation.x = clampf(cabeza.rotation.x + a.retroceso * randf_range(0.8, 1.2), -1.5, 1.5)
	rotate_y(randf_range(-0.3, 0.3) * a.retroceso)
	var disp: float = a.dispersion
	if apuntando:
		disp *= 0.35
	if Vector2(velocity.x, velocity.z).length() > 1.0:
		disp *= 1.6
	var hubo_acierto := false
	var mortal := false
	for i in int(a.perdigones):
		var d := (-base.z + base.x * randf_range(-disp, disp) + base.y * randf_range(-disp, disp)).normalized()
		var q := PhysicsRayQueryParameters3D.create(origen, origen + d * a.alcance, 1 | 4)
		q.exclude = [get_rid()]
		var r := espacio.intersect_ray(q)
		if r.is_empty():
			continue
		var col: Object = r.collider
		if col.has_method("recibir_impacto"):
			var en_cabeza: bool = col.es_forma_cabeza(r.shape)
			Game.arma_golpe = actual
			if col.recibir_impacto(a.dano, en_cabeza, r.position, d):
				mortal = true
			hubo_acierto = true
		else:
			_chispa(r.position, r.normal)
	if hubo_acierto:
		Game.aciertos += 1
		acierto.emit(mortal)
	if cargador[actual] == 0 and reserva[actual] > 0:
		recargar()


func _chispa(pos: Vector3, normal: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 8
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = normal
	p.spread = 35.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9.8, 0)
	var m := BoxMesh.new()
	m.size = Vector3(0.025, 0.025, 0.025)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.8, 0.4)
	m.material = mat
	p.mesh = m
	get_parent().add_child(p)
	p.global_position = pos + normal * 0.03
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)
	Sfx.play_at("impacto", pos, -8.0, randf_range(1.2, 1.6), 25.0)


func recargar() -> void:
	if actual == "" or _recargando > 0.0:
		return
	var a: Dictionary = ARMAS[actual]
	if cargador[actual] >= a.cargador or reserva[actual] <= 0:
		return
	_recargando = a.recarga * float(Game.heroe.get("recarga", 1.0))   # AJ recarga más rápido
	Sfx.play("recarga", -2.0)
	if actual == "mac10" and _mac_ap != null:
		_mac_ap.play(_mac_anim)
		_mac_ap.seek(0.9, true)


func cuchillada() -> void:
	if _t_cuchillo > 0.0:
		return
	var cc: Dictionary = CUERPO[cuerpo]
	_t_golpe_cc = cc.tiempo
	_t_cuchillo = cc.tiempo
	_recargando = 0.0
	Sfx.play("cuchillo", -2.0, 0.8 if cuerpo in ["bate", "palanca"] else 1.0)
	var origen := camara.global_position
	var d := -camara.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(origen, origen + d * float(cc.alcance), 1 | 4)
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	var col: Object = r.collider
	if col.has_method("recibir_impacto"):
		var en_cabeza: bool = col.es_forma_cabeza(r.shape)
		Game.arma_golpe = cuerpo
		var mortal: bool = col.recibir_impacto(float(cc.dano), en_cabeza, r.position, d)
		acierto.emit(mortal)
	else:
		Sfx.play_at("impacto", r.position, -4.0, 1.8)


func usar_botiquin() -> void:
	if botiquines <= 0 or vida >= vida_max:
		return
	botiquines -= 1
	vida = minf(vida_max, vida + 50.0)
	Sfx.play("recoger", 0.0, 0.7)
	if Game.hud:
		Game.hud.aviso("+50 de salud")


# --- Interacción ------------------------------------------------------------

func _interaccion(delta: float) -> void:
	var origen := camara.global_position
	var q := PhysicsRayQueryParameters3D.create(origen, origen - camara.global_basis.z * 3.0, 1 | 16)
	q.collide_with_areas = true
	q.exclude = [get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var nuevo: Node = null
	if not r.is_empty() and r.collider.has_method("puede_usar") and r.collider.activo:
		nuevo = r.collider
	if nuevo != interactuable:
		uso_progreso = 0.0
	interactuable = nuevo
	if nuevo != null and Input.is_action_pressed("usar") and nuevo.puede_usar(self):
		uso_progreso += delta / float(Game.heroe.get("uso", 1.0))   # AJ (ingeniera) usa todo el doble de rápido
		if uso_progreso >= nuevo.duracion:
			uso_progreso = 0.0
			nuevo.usar(self)
			Sfx.play("recoger", 0.0, 0.8)
	else:
		uso_progreso = 0.0


func ve_punto(p: Vector3) -> bool:
	var origen := camara.global_position
	var hacia := p - origen
	if (-camara.global_basis.z).dot(hacia.normalized()) < 0.4:
		return false
	var q := PhysicsRayQueryParameters3D.create(origen, p, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# --- Objetos y daño ---------------------------------------------------------

func recoger(p: Node) -> bool:
	match p.tipo:
		"arma":
			var id: String = p.id
			var a: Dictionary = ARMAS[id]
			if id in armas:
				reserva[id] = mini(reserva[id] + a.cargador, a.max_reserva)
			else:
				armas.append(id)
				cargador[id] = a.cargador
				reserva[id] = reserva.get(id, 0) + a.cargador * 2
				equipar(id)
				var tecla: int = ORDEN.find(id) + 1
				_aviso("%s: pulsa [%d] o gira la rueda del ratón para cambiar de arma. [V] machete." % [a.nombre, tecla])
			_aviso("Has conseguido: " + a.nombre)
		"municion":
			var algo := false
			for id in armas:
				var a: Dictionary = ARMAS[id]
				if reserva[id] < a.max_reserva:
					reserva[id] = mini(reserva[id] + a.caja, a.max_reserva)
					algo = true
			if armas.is_empty():
				reserva["pistola"] = reserva.get("pistola", 0) + 12
				algo = true
			if not algo:
				return false
			_aviso("+ Munición")
			_avisado_sin_balas = false
		"cuerpo":
			cuerpo = p.id
			_modelo_cuerpo()
			_aviso("Ahora llevas: %s  [V, o clic cuando no tengas balas]" % CUERPO[cuerpo].nombre)
		"botiquin":
			if botiquines >= 5:
				return false
			botiquines += 1
			_aviso("+ Botiquín  [H para usar]")
		"objeto":
			objetos.append(p.id)
			_aviso("Recogido: " + p.texto)
	return true


## [G] Lanza una molotov hacia donde mira: sale en arco desde la mano, gira y se rompe al caer.
func lanzar_molotov() -> void:
	if molotovs <= 0:
		_aviso("No tienes molotov. Se arman con botella, trapo y gasolina.")
		return
	molotovs -= 1
	var m: RigidBody3D = preload("res://scripts/molotov.gd").new()
	Game.world.add_child(m)
	var dir := -camara.global_basis.z
	m.global_position = camara.global_position + dir * 0.6 + camara.global_basis.x * 0.25
	m.linear_velocity = dir * 15.0 + Vector3.UP * 4.0 + velocity * 0.5
	m.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-3, 3), randf_range(-8, 8))
	Red.molotov(m.global_position, m.linear_velocity)   # los compañeros también la ven
	Sfx.play("cuchillo", -6.0, 0.7)   # el silbido del lanzamiento
	_aviso("Molotov lanzada (te quedan %d)" % molotovs)


func _aviso(t: String) -> void:
	if Game.hud:
		Game.hud.aviso(t)


func recibir_dano(cantidad: float, desde: Vector3) -> void:
	if muerto or bloqueado or Game.invulnerable:
		return
	vida -= cantidad
	_t_sin_dano = 0.0
	_sacudida = 0.3
	Sfx.play("herido", 0.0, randf_range(0.9, 1.1))
	herido.emit(desde)
	if Game.hud:
		Game.hud.sangre_pantalla(clampf(cantidad / 25.0, 0.4, 1.5))
	var empuje := (global_position - desde)
	empuje.y = 0
	velocity += empuje.normalized() * 3.0
	if vida <= 0.0:
		vida = 0.0
		_morir()


func _morir() -> void:
	muerto = true
	if Sfx.streams.has("muerte"):
		Sfx.play("muerte", -1.0)
	if Game.hud:
		Game.hud.sangre_muerte()
	linterna.light_energy = 1.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(cabeza, "position:y", 0.35, 0.8).set_ease(Tween.EASE_IN)
	tw.tween_property(cabeza, "rotation:z", 1.2, 0.8)
	tw.chain().tween_interval(1.0)
	tw.chain().tween_callback(murio.emit)



## Sustituye pistola, rifle y cuchillo por modelos realistas (el cañón del modelo mira a +X).
func _modelos_reales(piel: Color) -> void:
	var defs := {
		# id: [modelo, escala, desplazamiento del modelo, boca del cañón]
		"pistola": ["service_pistol", 1.0, Vector3(-0.02, 0.03, 0), Vector3(0, 0.095, -0.2)],
		"rifle": ["res://assets/armas/rifle_ak47.glb", 0.8, Vector3(0.05, -0.02, 0), Vector3(0, 0.04, -0.47)],
		# La Benelli tiene el cañón hacia +Z: se gira 180° en vez de 90°.
		"escopeta": ["res://assets/armas/escopeta_benelli.glb", 0.75, Vector3(0, -0.02, -0.18), Vector3(0, 0.035, -0.6)],
	}
	if Game.modelo(defs.rifle[0]).get_child_count() == 0:
		defs.rifle = ["bolt_action_rifle_7_62", 0.85, Vector3(0.26, -0.03, 0), Vector3(0, 0.02, -0.75)]
	for id in defs:
		var d: Array = defs[id]
		var raiz := Node3D.new()
		var giro := Node3D.new()
		giro.rotation.y = PI if id == "escopeta" else PI / 2   # el cañón pasa a -Z (hacia delante)
		raiz.add_child(giro)
		var m := Game.modelo(d[0])
		m.scale = Vector3.ONE * d[1]
		m.position = d[2]
		giro.add_child(m)
		raiz.set_meta("boca", _punta_canon(raiz))
		_brazos(raiz, id)
		_capa_vista(raiz)
		modelos[id] = raiz
	# Arma cuerpo a cuerpo: un brazo de verdad con el machete en el puño (sin el rig, el machete solo).
	var c: Node3D
	if ResourceLoader.exists(ManoCC.RIG):
		c = ManoCC.crear(cuerpo, String(Game.heroe.get("id", "")))
		c.set_meta("brazo", true)
	else:
		c = Node3D.new()
		var mach := Game.modelo("machete")
		mach.rotation.x = -PI / 2 + 0.35
		mach.position = Vector3(0, 0, 0.05)
		c.add_child(mach)
	_capa_vista(c)
	modelos["cuchillo"] = c


func _capa_vista(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Daño que ignora la invulnerabilidad de pruebas (caerse al río).
func recibir_dano_forzado(cantidad: float) -> void:
	var inv := Game.invulnerable
	Game.invulnerable = false
	recibir_dano(cantidad, global_position)
	Game.invulnerable = inv



# --- Tercera persona y dron ----------------------------------------------------------

func cambiar_vista() -> void:
	var orden := ["primera", "tercera", "dron"]
	modo_camara = orden[(orden.find(modo_camara) + 1) % orden.size()]
	if modo_camara != "primera" and _cuerpo3p == null:
		_crear_cuerpo3p()
	if _cuerpo3p != null:
		_cuerpo3p.visible = modo_camara != "primera"
	if Game.hud:
		Game.hud.aviso({"primera": "Vista: primera persona", "tercera": "Vista: tercera persona", "dron": "Vista: dron"}[modo_camara])


func _camara_especial(delta: float) -> void:
	if modo_camara == "primera":
		camara.fov = lerpf(camara.fov, FOV - 18.0 if apuntando else FOV, delta * 10.0)
		return
	if modo_camara == "tercera":
		# Cámara al hombro; se acerca si una pared se mete en medio.
		var origen := cabeza.global_position
		var deseada := cabeza.global_transform * Vector3(0.6, 0.35, 3.2 if not apuntando else 1.6)
		var q := PhysicsRayQueryParameters3D.create(origen, deseada, 1)
		q.exclude = [get_rid()]
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		var destino: Vector3 = deseada if r.is_empty() else (r.position as Vector3).lerp(origen, 0.15)
		camara.global_position = destino
	else:
		var arriba := global_position + Vector3(0, 40, 16).rotated(Vector3.UP, rotation.y)
		camara.global_position = arriba
		camara.look_at(global_position + Vector3(0, 1, 0), Vector3.UP)
		camara.fov = lerpf(camara.fov, 60.0, delta * 5.0)
	_animar_cuerpo3p()


func _crear_cuerpo3p() -> void:
	var h: Dictionary = Game.heroe if not Game.heroe.is_empty() else Game.HEROES[0]
	Game.cargar_animaciones_heroe()
	var ruta: String = h.get("modelo", "")
	var mixamo := false
	if ruta == "" or not ResourceLoader.exists(ruta):
		ruta = "res://assets/heroes/maniqui.fbx"
		mixamo = true
	if not ResourceLoader.exists(ruta):
		return
	_cuerpo3p = Node3D.new()
	add_child(_cuerpo3p)
	var m := Game.modelo(ruta)
	_cuerpo3p.add_child(m)
	m.rotation.y = PI   # los personajes miran a +Z; el jugador mira a -Z
	Game.ajustar_altura(m, _cuerpo3p, 1.86)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if mixamo and Game.heroe_anims != null:
		for vieja in aps:
			vieja.queue_free()
		_ap3p = AnimationPlayer.new()
		m.add_child(_ap3p)
		_ap3p.root_node = _ap3p.get_path_to(m)
		var esq: Array = m.find_children("*", "Skeleton3D", true, false)
		if not esq.is_empty():
			var ZombieScript = load("res://scripts/zombie.gd")
			_ap3p.add_animation_library("", ZombieScript._adaptar_libreria(Game.heroe_anims, esq[0], str(m.get_path_to(esq[0]))))
	elif not aps.is_empty():
		_ap3p = aps[0]
		var lista: PackedStringArray = _ap3p.get_animation_list()
		if not lista.is_empty():
			_anim_propia = lista[0]
			_ap3p.get_animation(_anim_propia).loop_mode = Animation.LOOP_LINEAR


func _animar_cuerpo3p() -> void:
	if _ap3p == null:
		return
	var v := Vector2(velocity.x, velocity.z).length()
	if _anim_propia != "":
		# Modelo con una sola animación propia: corre al moverse y se congela quieto.
		if not _ap3p.is_playing():
			_ap3p.play(_anim_propia)
		_ap3p.speed_scale = clampf(v / 3.0, 0.0, 2.0)
		return
	var nombre := "reposo"
	if muerto and _ap3p.has_animation("morir"):
		nombre = "morir"
	elif v > 5.5 and _ap3p.has_animation("correr"):
		nombre = "correr"
	elif v > 0.4:
		nombre = "caminar"
	if not _ap3p.has_animation(nombre):
		if _ap3p.has_animation("caminar"):
			if _ap3p.current_animation != "caminar":
				_ap3p.play("caminar")
			if v < 0.4:
				# Sin animación de reposo: se queda en una pose de paso natural.
				_ap3p.seek(0.1, true)
				_ap3p.speed_scale = 0.0
			else:
				_ap3p.speed_scale = clampf(v / 1.6, 0.4, 2.2)
		return
	if _ap3p.current_animation != nombre:
		_ap3p.play(nombre, 0.25)
	_ap3p.speed_scale = clampf(v / (5.5 if nombre == "correr" else 1.6), 0.6, 2.0) if nombre != "reposo" else 1.0



# --- Fogonazo -------------------------------------------------------------------------

## Destello en estrella: una cara hacia la cámara y dos llamas a lo largo del cañón.
func _crear_fogonazo() -> void:
	fogonazo = Node3D.new()
	var tex := _textura_fogonazo()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = tex
	mat.albedo_color = Color(1.0, 0.78, 0.45)
	var frente := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.15, 0.15)
	frente.mesh = q
	frente.material_override = mat
	fogonazo.add_child(frente)
	var lat := QuadMesh.new()
	lat.size = Vector2(0.24, 0.1)
	for b in [Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)),
			Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0))]:
		var l := MeshInstance3D.new()
		l.mesh = lat
		l.material_override = mat
		l.transform = Transform3D(b, Vector3(0, 0, -0.1))
		fogonazo.add_child(l)
	for mi in fogonazo.get_children():
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fogonazo.visible = false
	vista.add_child(fogonazo)
	luz_fogonazo = OmniLight3D.new()
	luz_fogonazo.light_color = Color(1.0, 0.72, 0.38)
	luz_fogonazo.light_energy = 0.0
	luz_fogonazo.omni_range = 10.0
	vista.add_child(luz_fogonazo)


func _textura_fogonazo() -> Texture2D:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := (n - 1) / 2.0
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c)
			var r := d.length() / c
			var ang := d.angle()
			var nucleo := clampf(1.0 - r * 2.2, 0.0, 1.0)
			var puntas := pow(absf(cos(ang * 3.0)), 14.0) * clampf(1.0 - r, 0.0, 1.0)
			var halo := clampf(1.0 - r, 0.0, 1.0) * 0.35
			var a := clampf(nucleo + puntas * 0.9 + halo, 0.0, 1.0)
			var blanco := clampf(nucleo * 1.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.75 + 0.25 * blanco, 0.45 + 0.55 * blanco, a))
	return ImageTexture.create_from_image(img)


## Voluta de humo que sale de la boca del cañón.
func _humo_disparo() -> void:
	if Game.world == null or modo_camara != "primera":
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = 5
	p.lifetime = 0.9
	p.local_coords = false
	p.direction = Vector3(0, 0.3, -1)
	p.spread = 15.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, 0.5, 0)
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.18
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.4))
	curva.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = curva
	var grad := Gradient.new()
	grad.set_color(0, Color(0.75, 0.75, 0.75, 0.35))
	grad.set_color(1, Color(0.6, 0.6, 0.6, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = Game.world._textura_humo()
	q.material = m
	p.mesh = q
	Game.world.add_child(p)
	p.global_position = fogonazo.global_position
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


## Punta del cañón: el extremo delantero real del modelo (centro de sus vértices más adelantados).
func _punta_canon(raiz: Node3D) -> Vector3:
	var puntos: Array[Vector3] = []
	var zmin := INF
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var t := Transform3D()
		var x: Node = mi
		while x != raiz and x != null:
			if x is Node3D:
				t = (x as Node3D).transform * t
			x = x.get_parent()
		for s in m.get_surface_count():
			var vs: PackedVector3Array = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v in vs:
				var p := t * v
				puntos.append(p)
				zmin = minf(zmin, p.z)
	var suma := Vector3.ZERO
	var n := 0
	for p in puntos:
		if p.z < zmin + 0.012:
			suma += p
			n += 1
	if n == 0:
		return Vector3(0, 0.03, -0.3)
	var punta := suma / n
	return Vector3(punta.x, punta.y, zmin - 0.015)


# --- Brazos en primera persona ---------------------------------------------------------

static var _mat_manga: StandardMaterial3D
static var _mat_guante: StandardMaterial3D


func _brazos(raiz: Node3D, id: String) -> void:
	# Brazo de verdad (el mismo rig de las MAC-10) con el puño cerrado en la empuñadura.
	if raiz != null and id in ["pistola", "rifle", "escopeta"] and ResourceLoader.exists(ManoCC.RIG):
		ManoCC.armar(raiz, id)
		return
	# Los guantes hechos con cápsulas se veían mal: el arma se encuadra para que la
	# empuñadura quede cortada por el borde de la pantalla (ver base en _process).
	if raiz != null:
		return
	if _mat_manga == null:
		_mat_manga = StandardMaterial3D.new()
		_mat_manga.roughness = 0.95
		_mat_guante = StandardMaterial3D.new()
		_mat_guante.albedo_color = Color(0.05, 0.05, 0.05)
		_mat_guante.roughness = 0.45
	var h: Dictionary = Game.heroe if not Game.heroe.is_empty() else Game.HEROES[0]
	_mat_manga.albedo_color = Color(0.3, 0.05, 0.05) if h.get("id", "") == "joluin" else Color(0.1, 0.11, 0.08)
	var a := Game.aabb_de(raiz)
	var largo := a.size.z
	var y_abajo := a.position.y
	var y_arriba := a.end.y
	var x := a.get_center().x
	var mano_d: Vector3
	var mano_i := Vector3.INF
	match id:
		"pistola":
			mano_d = Vector3(x, lerpf(y_abajo, y_arriba, 0.3), a.end.z - largo * 0.25)
			mano_i = Vector3.INF   # con la pistola, una sola mano (la segunda tapaba la vista)
		"rifle":
			mano_d = Vector3(x, lerpf(y_abajo, y_arriba, 0.38), a.position.z + largo * 0.64)
			mano_i = Vector3(x, lerpf(y_abajo, y_arriba, 0.5), a.position.z + largo * 0.36)
		"escopeta":
			mano_d = Vector3(x, lerpf(y_abajo, y_arriba, 0.35), a.position.z + largo * 0.68)
			mano_i = Vector3(x, lerpf(y_abajo, y_arriba, 0.42), a.position.z + largo * 0.33)
		_:
			mano_d = Vector3(0, -0.01, 0.06)
	# Brazos provisionales: sólo guantes finos en la empuñadura. Si hay un modelo de brazos
	# en assets/brazos se usará ése (ver _brazos_reales).
	if _brazos_reales(raiz, id):
		return
	_mano(raiz, mano_d, 1.0)
	if mano_i != Vector3.INF:
		_mano(raiz, mano_i, -1.0)


## Mano enguantada cerrada sobre la empuñadura.
func _mano(raiz: Node3D, c: Vector3, lado: float) -> void:
	_segmento(raiz, c + Vector3(0.012 * lado, -0.04, 0.02), c + Vector3(0.012 * lado, 0.015, 0.0), 0.019, _mat_guante)   # palma
	for k in 4:
		var y := -0.03 + k * 0.014
		_segmento(raiz, c + Vector3(-0.02 * lado, y, -0.004), c + Vector3(-0.03 * lado, y, -0.02), 0.0075, _mat_guante)   # dedos
	_segmento(raiz, c + Vector3(0.022 * lado, 0.0, 0.01), c + Vector3(0.0, 0.016, -0.02), 0.008, _mat_guante)   # pulgar


func _segmento(raiz: Node3D, a: Vector3, b: Vector3, radio: float, mat: Material) -> void:
	var d := b - a
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = radio
	cap.height = d.length() + radio * 2
	cap.radial_segments = 10
	cap.rings = 4
	mi.mesh = cap
	mi.material_override = mat
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (a + b) / 2)
	raiz.add_child(mi)



## Dispara una vez "en falso" los efectos para que la tarjeta los prepare durante la carga.
func precalentar() -> void:
	var frente := camara.global_transform * Vector3(0, 0, -2)
	_t_fogonazo = 0.3
	fogonazo.scale = Vector3.ONE
	_humo_disparo()
	_chispa(frente, Vector3.UP)



## Brazos de verdad: si existe assets/brazos/brazos.glb (brazos de FPS de Sketchfab) se cargan aquí.
func _brazos_reales(_raiz: Node3D, _id: String) -> bool:
	return false



# --- MAC-10 dobles: brazos de verdad (rig de Sketchfab con animación) ----------------------

var _mac_ap: AnimationPlayer
var _mac_anim := ""
var _mac_bocas: Array = []
var _mac_lado := 0


func _crear_mac10() -> void:
	var ruta := "res://assets/brazos/mac10_fps.glb"
	if not ResourceLoader.exists(ruta):
		return
	var raiz := Node3D.new()
	var m := Game.modelo(ruta)
	raiz.add_child(m)
	m.position = Vector3(0, -0.19, -0.7)   # cámara más alta que la del rig: los brazos suben en diagonal desde abajo
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 16384.0       # su caja viene mal y si no se recortan los brazos
	ManoCC._manga(m, String(Game.heroe.get("id", "alex")))   # manga del color del héroe
	_capa_vista(raiz)
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_mac_ap = aps[0]
		_mac_anim = _mac_ap.get_animation_list()[0]
		_mac_ap.get_animation(_mac_anim).loop_mode = Animation.LOOP_NONE
		_mac_ap.play(_mac_anim)
		_mac_ap.seek(0.2, true)
		_mac_ap.pause()
	_mac_bocas = m.find_children("*uppressor*", "MeshInstance3D", true, false)
	modelos["mac10"] = raiz


## Punta del silenciador: el extremo de su caja más adelantado según la cámara.
func _punta_mac(mi: MeshInstance3D) -> Vector3:
	var a: AABB = mi.global_transform * mi.get_aabb()
	var adelante := -camara.global_basis.z
	return a.get_center() + adelante * (a.size.length() * 0.5)


func _mac_fin_recarga() -> void:
	if _mac_ap != null and _mac_ap.current_animation_position > 1.7:
		_mac_ap.seek(0.2, true)
		_mac_ap.pause()



# --- Armas cuerpo a cuerpo ---------------------------------------------------------------

## nombre, modelo (Poly Haven), daño, segundos por golpe, alcance (m) y largo del modelo en mano.
const CUERPO := {
	"machete": {"nombre": "Machete", "modelo": "machete", "dano": 60.0, "tiempo": 0.5, "alcance": 2.4, "largo": 0.0},
	"bate": {"nombre": "Bate", "modelo": "baseball_bat", "dano": 75.0, "tiempo": 0.62, "alcance": 2.7, "largo": 0.85},
	"hacha": {"nombre": "Hacha", "modelo": "hatchet", "dano": 110.0, "tiempo": 0.72, "alcance": 2.4, "largo": 0.45},
	"palanca": {"nombre": "Palanca", "modelo": "crowbar_01", "dano": 65.0, "tiempo": 0.48, "alcance": 2.5, "largo": 0.6},
}


## Cambia el modelo en mano del arma cuerpo a cuerpo.
func _modelo_cuerpo() -> void:
	if not modelos.has("cuchillo"):
		return
	var c: Node3D = modelos["cuchillo"]
	if c.has_meta("brazo"):
		ManoCC.poner_arma(c, cuerpo)
		return
	for h in c.get_children():
		h.queue_free()
	var cc: Dictionary = CUERPO[cuerpo]
	var m := Game.modelo(cc.modelo)
	if cuerpo == "machete":
		m.rotation.x = -PI / 2 + 0.35
		m.position = Vector3(0, 0, 0.05)
		c.add_child(m)
	else:
		# El lado más largo del modelo pasa a ser el "mango hacia arriba", inclinado como el machete.
		var a := Game.aabb_de(m)
		var giro := Node3D.new()
		c.add_child(giro)
		giro.add_child(m)
		if a.size.x >= a.size.y and a.size.x >= a.size.z:
			m.rotation.z = PI / 2
		elif a.size.z >= a.size.y:
			m.rotation.x = PI / 2
		var largo := maxf(a.size.x, maxf(a.size.y, a.size.z))
		giro.scale = Vector3.ONE * (float(cc.largo) / maxf(largo, 0.001))
		m.position = -a.get_center()
		giro.rotation.x = -0.55
		giro.position = Vector3(0, 0.12, -0.05)
	_capa_vista(c)


## Sin balas en el arma: pasa a otra que tenga, y si no queda ninguna, golpea cuerpo a cuerpo.
func _sin_balas() -> void:
	var mejor := ""
	for id in ORDEN:
		if id in armas and id != actual and cargador.get(id, 0) + reserva.get(id, 0) > 0:
			mejor = id
			break
	Game.hud.mostrar_armas(self)
	if mejor != "":
		equipar(mejor)
		_aviso("Sin balas: cambias a %s" % ARMAS[mejor].nombre)
		return
	if not _avisado_sin_balas:
		_avisado_sin_balas = true
		_aviso("¡Sin balas! Pelea con el %s (clic o V) y busca munición" % CUERPO[cuerpo].nombre.to_lower())
	cuchillada()



# --- Vehículos ---------------------------------------------------------------------------

func subir_a(v: Node3D) -> void:
	vehiculo = v
	forma.disabled = true
	vista.visible = false
	interactuable = null
	uso_progreso = 0.0


func bajar_de(_v: Node3D, punto: Vector3) -> void:
	vehiculo = null
	global_position = punto
	velocity = Vector3.ZERO
	forma.disabled = false
	vista.visible = true
	camara.make_current()



## En red: reaparece junto a un compañero con la vida llena.
func revivir(pos: Vector3) -> void:
	muerto = false
	vida = vida_max
	bloqueado = false
	cabeza.position.y = 1.74
	cabeza.rotation.z = 0.0
	global_position = pos
	velocity = Vector3.ZERO
	set_physics_process(true)



# --- [F9] Reporte para arreglar fallas -----------------------------------------------------------

var _t_colgado := 0.0               # segundos sin piso y sin caer (trabado en un borde)
var _choques_recientes: Array = []   # [texto, normal] de lo último contra lo que chocó


func _anotar_choques() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.7:
			continue   # el piso no cuenta
		var o := c.get_collider()
		var texto := str((o as Node).get_path()) if o is Node else str(o)
		var forma := ""
		var cs = c.get_collider_shape()
		if cs is Node:
			forma = String(cs.name)
		_choques_recientes.push_front("%s (forma %s) normal=%s en %s" % [texto, forma, c.get_normal().snapped(Vector3.ONE * 0.01),
			c.get_position().snapped(Vector3.ONE * 0.01)])
	if _choques_recientes.size() > 12:
		_choques_recientes.resize(12)


## Guarda una foto y un texto con dónde está el jugador y contra qué choca (capturas/reportes.txt).
func _reporte() -> void:
	# En el editor van a capturas/ del proyecto; en el juego compilado (solo lectura) a la carpeta del usuario.
	var carpeta := ProjectSettings.globalize_path("res://capturas") if OS.has_feature("editor") 		else OS.get_user_data_dir().path_join("reportes")
	DirAccess.make_dir_recursive_absolute(carpeta)
	var hora := Time.get_datetime_string_from_system().replace(":", "-")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta.path_join("reporte_%s.png" % hora))
	var f := FileAccess.open(carpeta.path_join("reportes.txt"), FileAccess.READ_WRITE if FileAccess.file_exists(carpeta.path_join("reportes.txt")) else FileAccess.WRITE)
	f.seek_end()
	f.store_line("=== Reporte %s ===" % hora)
	f.store_line("posición %s  mirando %.0f°  en el piso %s  vehículo %s" % [global_position, rad_to_deg(rotation.y), is_on_floor(), vehiculo])
	if Game.missions != null:
		f.store_line("misión '%s'  objetivo '%s'  ruta a %s" % [Game.missions.titulo_actual(), Game.missions.texto_objetivo(), Game.missions.punto_ruta()])
	f.store_line("choques recientes:")
	for c in _choques_recientes:
		f.store_line("   " + c)
	f.close()
	Game.hud.aviso("Reporte guardado (F9) en " + carpeta)
