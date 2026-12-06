extends CharacterBody3D
## Amigo del grupo: sigue al jugador en formación, busca zombis con línea de vista y les dispara.
## No muere (los zombis van por el jugador), pero si lo rodean se queda un rato aturdido.

const Escalones := preload("res://scripts/escalones.gd")
const ZombieScript := preload("res://scripts/zombie.gd")
const Persona := preload("res://scripts/persona.gd")

var nombre := "Amigo"
var ruta_modelo := ""
var lado := 1.0            # 1 = a la derecha del jugador, -1 = a la izquierda
var color_nombre := Color(0.5, 1.0, 0.6)
var dano := 24.0

var _ap: AnimationPlayer
var _anim_propia := ""
var _persona := false   # modelo de assets/personas: animaciones de pistola propias
var _objetivo: Node3D
var _t_buscar := 0.0
var _t_disparo := 1.0
var _t_charla := 12.0
var _destello: OmniLight3D
var _t_destello := 0.0
var _apuntando := 0.0
var _montado := false       # el jugador va en carro o moto: el amigo va con él (o lo alcanza al bajarse)
var _avisado_sigilo := false

const FRASES_BAJA := ["¡Le di!", "¡Uno menos!", "¡Cayó!", "¡Pa' que respete!", "¡Ese no se para más!"]
const FRASES_SIGILO := ["Callados. Aquí nada de tiros: si disparamos, se nos vienen todos encima."]
const FRASES_PELIGRO := ["¡Cuidado, vienen por la derecha!", "¡Pendiente atrás!", "¡Son demasiados, chamo!", "¡No te separes del grupo!"]


func _ready() -> void:
	add_to_group("aliados")
	collision_layer = 16
	collision_mask = 1
	var forma := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	forma.shape = cap
	forma.position.y = 0.9
	add_child(forma)
	_construir_modelo()
	var etiqueta := Label3D.new()
	etiqueta.text = nombre
	etiqueta.font_size = 40
	etiqueta.pixel_size = 0.004
	etiqueta.modulate = color_nombre
	etiqueta.outline_size = 8
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.no_depth_test = true
	etiqueta.position = Vector3(0, 2.15, 0)
	add_child(etiqueta)
	_destello = OmniLight3D.new()
	_destello.light_color = Color(1.0, 0.75, 0.4)
	_destello.omni_range = 6.0
	_destello.light_energy = 0.0
	_destello.position = Vector3(0.25, 1.4, -0.6)
	add_child(_destello)
	_t_disparo = randf_range(0.5, 1.5)


func _construir_modelo() -> void:
	Game.cargar_animaciones_heroe()
	var ruta := ruta_modelo
	if Persona.es_persona(ruta) and ResourceLoader.exists(ruta):
		var c := Node3D.new()
		add_child(c)
		_ap = Persona.montar(c, ruta, true, randf_range(1.74, 1.84))
		_persona = true
		return
	if ruta == "" or not ResourceLoader.exists(ruta):
		ruta = "res://assets/heroes/maniqui.fbx"
	var m := Game.modelo(ruta)
	var cuerpo := Node3D.new()
	add_child(cuerpo)
	cuerpo.add_child(m)
	m.rotation.y = PI   # los personajes miran a +Z; aquí el frente es -Z
	Game.ajustar_altura(m, cuerpo, randf_range(1.72, 1.84))
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	var esq: Array = m.find_children("*", "Skeleton3D", true, false)
	var mixamo := false
	if not esq.is_empty():
		for i in (esq[0] as Skeleton3D).get_bone_count():
			if "hips" in (esq[0] as Skeleton3D).get_bone_name(i).to_lower():
				mixamo = true
				break
	if mixamo and Game.heroe_anims != null and (aps.is_empty() or ruta.ends_with("maniqui.fbx")):
		for vieja in aps:
			vieja.queue_free()
		_ap = AnimationPlayer.new()
		m.add_child(_ap)
		_ap.root_node = _ap.get_path_to(m)
		_ap.add_animation_library("", ZombieScript._adaptar_libreria(Game.heroe_anims, esq[0], str(m.get_path_to(esq[0]))))
	elif not aps.is_empty():
		_ap = aps[0]
		var lista: PackedStringArray = _ap.get_animation_list()
		if not lista.is_empty():
			_anim_propia = lista[0]
			_ap.get_animation(_anim_propia).loop_mode = Animation.LOOP_LINEAR
	# El maniquí gris lleva ropa de color para distinguirlo.
	if ruta.ends_with("maniqui.fbx"):
		var ropa := StandardMaterial3D.new()
		ropa.albedo_color = color_nombre.darkened(0.55)
		ropa.roughness = 0.8
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = ropa


func _physics_process(delta: float) -> void:
	var j := Game.player
	if j == null:
		return
	# Con el jugador manejando, el amigo "va con él": no se queda atrás corriendo detrás de una moto.
	if j.vehiculo != null and is_instance_valid(j.vehiculo):
		if not _montado:
			_montado = true
			visible = false
			collision_layer = 0
			remove_from_group("aliados")
		global_position = j.vehiculo.global_position
		velocity = Vector3.ZERO
		return
	if _montado:
		# Se bajó: el amigo aparece a su lado, en la formación.
		_montado = false
		visible = true
		collision_layer = 16
		add_to_group("aliados")
		global_position = j.global_position + j.global_basis.z * 2.2 + j.global_basis.x * lado * 2.0 + Vector3(0, 0.6, 0)
		velocity = Vector3.ZERO
		return
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	# Lugar en la formación: detrás y a un lado del jugador.
	var atras := j.global_basis.z
	var der := j.global_basis.x
	var puesto := j.global_position + atras * 2.2 + der * lado * 2.0
	var d := Vector2(puesto.x - global_position.x, puesto.z - global_position.z)
	if d.length() > 45.0 or global_position.y < Game.world.limite_caida + 5.0:
		global_position = puesto + Vector3(0, 0.5, 0)   # se quedó atrás (cambio de zona, caída)
		velocity = Vector3.ZERO
		return
	var vel := 0.0
	if d.length() > 1.2:
		vel = clampf(d.length() * 1.6, 1.5, 7.5)
	var dir := Vector3(d.x, 0, d.y).normalized() if d.length() > 0.01 else Vector3.ZERO
	velocity.x = move_toward(velocity.x, dir.x * vel, 18.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * vel, 18.0 * delta)
	move_and_slide()
	Escalones.subir(self, dir * vel)
	# Mira al zombi que ataca o hacia donde camina.
	var mirar := Vector3.ZERO
	if _objetivo != null and is_instance_valid(_objetivo) and not _objetivo.muerto:
		mirar = _objetivo.global_position - global_position
	elif Vector2(velocity.x, velocity.z).length() > 0.5:
		mirar = Vector3(velocity.x, 0, velocity.z)
	if Vector2(mirar.x, mirar.z).length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-mirar.x, -mirar.z), clampf(delta * 8.0, 0.0, 1.0))


func _process(delta: float) -> void:
	if Game.player == null or Game.player.muerto or _montado:
		return
	_t_buscar -= delta
	if _t_buscar <= 0.0:
		_t_buscar = 0.3
		_objetivo = _buscar()
	_t_disparo -= delta
	# Misión en silencio: nadie dispara (un tiro de un amigo también los delata).
	var sigilo: bool = Game.missions != null and Game.missions.activa and Game.missions.obj.get("sigilo", false)
	if sigilo and not _avisado_sigilo and lado > 0.0:
		_avisado_sigilo = true
		_t_charla = 0.0
		_charla(FRASES_SIGILO)
	if not sigilo:
		_avisado_sigilo = false
	if _objetivo != null and _t_disparo <= 0.0 and not sigilo:
		_t_disparo = randf_range(0.65, 1.1)
		_disparar()
	_t_destello -= delta
	_destello.light_energy = 3.0 if _t_destello > 0.0 else 0.0
	_apuntando -= delta
	_t_charla -= delta
	_animar()


## El zombi vivo más cercano a menos de 24 m que se pueda ver.
func _buscar() -> Node3D:
	var mejor: Node3D = null
	var dmin := 24.0
	var ojo := global_position + Vector3(0, 1.5, 0)
	for z in Game.world.zombis.get_children():
		if not z.is_in_group("zombis") or z.muerto:
			continue
		var dd: float = z.global_position.distance_to(global_position)
		if dd >= dmin:
			continue
		var q := PhysicsRayQueryParameters3D.create(ojo, z.global_position + Vector3(0, 1.2, 0), 1)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		dmin = dd
		mejor = z
	if mejor != null and _t_charla <= 0.0 and dmin < 6.0:
		_charla(FRASES_PELIGRO)
	return mejor


func _disparar() -> void:
	if _objetivo == null or not is_instance_valid(_objetivo) or _objetivo.muerto:
		return
	var origen := global_position + Vector3(0, 1.45, 0)
	var cabeza := randf() < 0.22
	var blanco := _objetivo.global_position + Vector3(0, 1.65 if cabeza else 1.15, 0)
	var dir := (blanco - origen).normalized()
	_t_destello = 0.06
	_apuntando = 1.2
	if _persona and _ap != null and _ap.current_animation == "Idle_Gun_Shoot":
		_ap.seek(0.0, true)   # que el retroceso coincida con el disparo
	Sfx.play_at("pistola", origen, -4.0, randf_range(0.95, 1.1))
	# Fallan un poco más de lejos.
	var dist := origen.distance_to(blanco)
	if randf() < clampf(dist / 40.0, 0.05, 0.45):
		return
	Game.arma_golpe = "aliado"
	if _objetivo.recibir_impacto(dano, cabeza, blanco, dir):
		if _t_charla <= 0.0 and randf() < 0.35:
			_charla(FRASES_BAJA)


func _charla(frases: Array) -> void:
	_t_charla = randf_range(14.0, 26.0)
	var linea := "%s: %s" % [nombre.to_upper(), frases[randi() % frases.size()]]
	Game.hud.aviso(linea)
	if not Sfx.hablando():
		Sfx.voz(linea)


func _animar() -> void:
	if _ap == null:
		return
	var v := Vector2(velocity.x, velocity.z).length()
	if _persona:
		if _apuntando > 0.0:
			if v > 0.6:
				Persona.animar(_ap, "correr_disparando", v, 0.15)
			else:
				Persona.animar(_ap, "disparar", 0.0, 0.1)
		elif _objetivo != null and v < 0.6:
			Persona.animar(_ap, "apuntar")
		else:
			Persona.moverse(_ap, v, "reposo_arma")
		return
	if _anim_propia != "":
		if not _ap.is_playing():
			_ap.play(_anim_propia)
		_ap.speed_scale = clampf(v / 3.0, 0.0, 2.0)
		return
	var anim := "reposo"
	if v > 5.0 and _ap.has_animation("correr"):
		anim = "correr"
	elif v > 0.4:
		anim = "caminar"
	elif _apuntando > 0.0 and _ap.has_animation("disparar"):
		anim = "disparar"
	if not _ap.has_animation(anim):
		anim = "caminar" if _ap.has_animation("caminar") else ""
		if anim == "":
			return
		if _ap.current_animation != anim:
			_ap.play(anim)
		if v < 0.4:
			_ap.seek(0.1, true)
			_ap.speed_scale = 0.0
		else:
			_ap.speed_scale = clampf(v / 1.6, 0.4, 2.2)
		return
	if _ap.current_animation != anim:
		_ap.play(anim, 0.25)
	_ap.speed_scale = clampf(v / (5.0 if anim == "correr" else 1.6), 0.6, 2.0) if anim in ["correr", "caminar"] else 1.0
