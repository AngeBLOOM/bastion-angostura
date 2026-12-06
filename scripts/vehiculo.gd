extends CharacterBody3D
## Carro o moto que se puede manejar en tramos cortos: casi no queda gasolina en la ciudad.
## [E] para montarse y bajarse, W/S acelerar y frenar (o retroceder), A/D girar. Atropella zombis.

const EntradaScript := preload("res://scripts/interactable.gd")

const HOLGURA := 0.15          # la caja de choque no toca el piso (pasa sobre piedritas y bordes chicos)

var modelo := "corolla_ae92"   # clave de world.VEHICULOS
var largo := 4.3
var moto := false
var combustible := 25.0        # segundos acelerando que le quedan
var combustible_max := 25.0
var vel_max := 15.0

var conductor: Node3D = null
var _vel := 0.0                # velocidad hacia adelante (m/s; negativa = reversa)
var _camara: Camera3D
var _entrada: Area3D
var _motor: AudioStreamPlayer3D
var _t_golpe := 0.0
var _t_bajar := 0.0
var salud := 100.0
var roto := false
var _visual: Node3D
var _humo: CPUParticles3D
var _abollado := false
var _t_sacudida := 0.0


func _ready() -> void:
	Red.registrar_vehiculo(self)   # en red: el que maneja manda dónde va
	collision_layer = 1
	collision_mask = 1 | 4   # choca con el mundo y con los zombis (para atropellarlos)
	floor_snap_length = 0.6
	var visual := _cargar_modelo()
	_visual = visual
	var a := Game.aabb_de(visual)
	var cs := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(maxf(a.size.x * 0.9, 0.5), maxf(a.size.y * 0.8, 0.8), largo * 0.92)
	cs.shape = caja
	cs.position.y = caja.size.y / 2 + HOLGURA
	add_child(cs)
	# Zona para montarse: se mira y se mantiene [E] (como el resto de cosas que se usan).
	_entrada = EntradaScript.new()
	_entrada.texto = "montarte en la moto" if moto else "montarte en el carro"
	_entrada.duracion = 0.4
	_entrada.tam = Vector3(caja.size.x + 1.2, 2.0, largo + 0.6)
	_entrada.activado.connect(_montar)
	add_child(_entrada)
	_entrada.position = Vector3(0, 0, 0)
	_camara = Camera3D.new()
	_camara.fov = 72.0
	_camara.near = 0.05
	_camara.position = (Vector3(0, 1.45, -0.05) if moto else Vector3(-0.35, 1.55, 0.25)) + Vector3(0, HOLGURA, 0)
	_camara.rotation.x = -0.08
	add_child(_camara)
	_motor = AudioStreamPlayer3D.new()
	_motor.stream = Sfx.streams.get("helicoptero")   # ronroneo grave mientras no haya sonido de motor propio
	_motor.volume_db = -14.0
	_motor.max_distance = 40.0
	add_child(_motor)
	combustible_max = combustible


func _cargar_modelo() -> Node3D:
	var ruta := "res://assets/vehiculos/%s.glb" % modelo
	var n: Node3D = Game.modelo(ruta) if ResourceLoader.exists(ruta) else Node3D.new()
	var a := Game.aabb_de(n)
	var de_lado := a.size.x > a.size.z
	var l := a.size.x if de_lado else a.size.z
	var esc := largo / maxf(l, 0.01)
	var giro := Node3D.new()
	giro.rotation.y = PI / 2 if de_lado else 0.0
	giro.position.y = HOLGURA   # la caja de choque va 15 cm arriba del piso: el modelo sube igual (si no, las ruedas se hunden)
	add_child(giro)
	giro.add_child(n)
	n.scale = Vector3.ONE * esc
	var c := a.get_center()
	n.position = Vector3(-c.x, -a.position.y, -c.z) * esc
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Una luz suave encima para que se vea que se puede usar.
	var l2 := OmniLight3D.new()
	l2.light_color = Color(0.5, 0.85, 1.0)
	l2.light_energy = 1.4
	l2.omni_range = 4.0
	l2.position = Vector3(0, 2.2, 0)
	l2.name = "Aviso"
	add_child(l2)
	return giro


func _montar() -> void:
	var j := Game.player
	if j == null or j.muerto or conductor != null:
		_entrada.activo = true
		return
	conductor = j
	j.subir_a(self)
	_camara.make_current()
	_motor.play()
	_t_bajar = 0.6
	get_node("Aviso").visible = false
	Game.hud.aviso("[W/S] acelerar · [A/D] girar · [E] bajarte. Queda poca gasolina.")


func bajar() -> void:
	if conductor == null:
		return
	var j := conductor
	conductor = null
	_motor.stop()
	_vel = 0.0
	# Se baja por el lado del conductor (si hay pared, por el otro).
	var lado := -global_basis.x
	var punto := global_position + lado * 1.8 + Vector3(0, 0.3, 0)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1, 0), punto + Vector3(0, 0.7, 0), 1)
	q.exclude = [get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		punto = global_position - lado * 1.8 + Vector3(0, 0.3, 0)
	j.bajar_de(self, punto)
	_entrada.activo = true
	get_node("Aviso").visible = combustible > 0.0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	var acel := 0.0
	var giro := 0.0
	if conductor != null:
		if conductor.muerto:
			bajar()
			return
		_t_bajar -= delta
		if _t_bajar <= 0.0 and Input.is_action_just_pressed("usar"):
			bajar()
			return
		if Input.is_action_pressed("adelante"):
			acel = 1.0
		elif Input.is_action_pressed("atras"):
			acel = -1.0
		if Input.is_action_pressed("izquierda"):
			giro = 1.0
		elif Input.is_action_pressed("derecha"):
			giro = -1.0
		if combustible <= 0.0 or roto:
			acel = 0.0
		elif acel != 0.0:
			combustible = maxf(0.0, combustible - delta)
			if combustible <= 0.0:
				Game.hud.aviso("Se acabó la gasolina. [E] para bajarte.")
	# Acelera, frena y se va deteniendo solo.
	if acel > 0.0:
		_vel = move_toward(_vel, vel_max, (9.0 if moto else 7.0) * delta)
	elif acel < 0.0:
		_vel = move_toward(_vel, -4.0, 12.0 * delta)
	else:
		_vel = move_toward(_vel, 0.0, 3.5 * delta)
	# Gira más cuanto más rápido va (y al revés en reversa).
	var factor := clampf(absf(_vel) / 6.0, 0.0, 1.0) * signf(_vel)
	rotation.y += giro * (1.9 if moto else 1.4) * factor * delta
	var adelante := -global_basis.z
	velocity.x = adelante.x * _vel
	velocity.z = adelante.z * _vel
	move_and_slide()
	_subir_escalon(adelante)
	# Atropellos y choques.
	_t_golpe -= delta
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var otro := col.get_collider()
		if otro != null and otro.has_method("recibir_impacto") and absf(_vel) > 3.0 and _t_golpe <= 0.0:
			Game.arma_golpe = "atropello"
			otro.recibir_impacto(absf(_vel) * 14.0, false, otro.global_position + Vector3.UP, adelante)
			_vel *= 0.75
			_t_golpe = 0.15
			Sfx.play_at("carne", global_position, 2.0, 0.8)
			_danar(2.5, false)
		elif otro != null and not otro.has_method("recibir_impacto") and absf(_vel) > 4.0 and col.get_normal().dot(adelante) < -0.5 and _t_golpe <= 0.0:
			var golpe := absf(_vel)
			_vel *= -0.25   # choque contra una pared: rebota y frena
			_t_golpe = 0.3
			_danar((golpe - 3.0) * 3.8, true)
	if conductor != null:
		_motor.pitch_scale = 0.6 + absf(_vel) / vel_max * 0.9
	# Sacudida de la cámara después de un golpe.
	if _t_sacudida > 0.0:
		_t_sacudida -= delta
		var f := _t_sacudida * 0.25
		_camara.h_offset = randf_range(-f, f)
		_camara.v_offset = randf_range(-f, f)
	else:
		_camara.h_offset = 0.0
		_camara.v_offset = 0.0


## Brocales, aceras y bordes bajos: si choca de frente contra algo de menos de 45 cm y por encima
## hay espacio, lo sube (antes la caja se trancaba contra cualquier escalón como si fuera una pared).
func _subir_escalon(adelante: Vector3) -> void:
	if absf(_vel) < 0.5 or not is_on_wall():
		return
	var sentido := adelante * signf(_vel)
	var subir := Vector3(0, 0.45, 0)
	var t := global_transform
	if test_move(t, subir):
		return   # techo o algo encima
	if test_move(t.translated(subir), sentido * 0.35):
		return   # es una pared de verdad: sigue tapando más arriba
	global_position += subir * 0.9 + sentido * 0.12
	velocity.y = 0.0


## Daño del vehículo: se abolla, echa humo, se prende y al final el motor muere.
func _danar(cantidad: float, choque: bool) -> void:
	if cantidad <= 0.0:
		return
	salud -= cantidad
	if choque:
		Sfx.play_at("impacto", global_position, 6.0, randf_range(0.45, 0.6))
		Sfx.play_at("carne", global_position, -4.0, 0.5)
		_t_sacudida = clampf(cantidad / 30.0, 0.25, 1.0)
		_vidrios()
		if conductor != null and cantidad > 25.0:
			conductor.recibir_dano(cantidad * 0.3, global_position + (-global_basis.z) * 2.0)
	if salud < 65.0 and not _abollado:
		_abollado = true
		_oscurecer()
		_visual.rotation.z = randf_range(-0.03, 0.03)   # chasis torcido
	if salud < 45.0 and _humo == null:
		_humo = _humo_capo()
	if salud < 25.0 and _humo != null:
		_humo.color_ramp.set_color(0, Color(0.05, 0.05, 0.05, 0.75))   # humo negro
	if salud <= 0.0 and not roto:
		roto = true
		Game.world.fuego(global_position + (-global_basis.z) * largo * 0.3 + Vector3(0, 0.9, 0), 0.6)
		if conductor != null:
			Game.hud.aviso("¡El motor murió! [E] para bajarte.")


func _oscurecer() -> void:
	for mi in _visual.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i)
			if mat is BaseMaterial3D:
				var copia: BaseMaterial3D = mat.duplicate()
				copia.albedo_color = copia.albedo_color.darkened(0.3)
				copia.roughness = minf(1.0, copia.roughness + 0.3)
				m.set_surface_override_material(i, copia)


func _humo_capo() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 2.5
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.3, 0.05, 0.3)
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0, 0.4, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 2.5))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.6, 0.6, 0.6, 0.5), Color(0.5, 0.5, 0.5, 0.0)])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = Game.world._textura_humo()
	q.material = m
	p.mesh = q
	add_child(p)
	p.position = Vector3(0, 1.0, -largo * 0.32)
	return p


## Vidrios que saltan en el choque.
func _vidrios() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 24
	p.lifetime = 1.0
	p.local_coords = false
	p.direction = Vector3(0, 0.6, -1)
	p.spread = 50.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var q := BoxMesh.new()
	q.size = Vector3(0.05, 0.01, 0.04)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.88, 0.9, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.5
	m.roughness = 0.05
	q.material = m
	p.mesh = q
	add_child(p)
	p.position = Vector3(0, 1.0, -largo * 0.35)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func gasolina() -> float:
	return combustible / maxf(combustible_max, 0.01)
