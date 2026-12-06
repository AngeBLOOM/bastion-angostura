extends CharacterBody3D
## Alguien que defiende su posición a tiros (soldados en los sacos de arena, policías en una barricada).
## No sigue al jugador: se queda donde está, gira hacia el zombi más cercano que vea y le dispara.
## Los zombis que pasan cerca van por él; si lo alcanzan, muere y queda tirado.

const Persona := preload("res://scripts/persona.gd")
const Efectos := preload("res://scripts/efectos.gd")

const GRITOS := ["¡Vienen más por el hangar!", "¡Me quedan dos cargadores!", "¡Al helicóptero, corran!",
	"¡No dejen que crucen la pista!", "¡Recargando, cúbranme!", "¡Le di y se volvió a parar!"]

var modelo := "soldado"
var quien := "SOLDADO"       # para los gritos (y su voz)
var vida := 140.0
var dano := 30.0
var alcance := 32.0
var sonido := "rifle"
var muerto := false
var titere := false
var _red_pos := Vector3.ZERO
var _red_rot := 0.0

var _ap: AnimationPlayer
var _objetivo: Node3D
var _t_buscar := 0.0
var _t_disparo := 0.0
var _t_grito := 0.0
var _t_presa := 0.0
var _apuntando := 0.0
var _destello: OmniLight3D
var _t_destello := 0.0


func _ready() -> void:
	add_to_group("tiradores")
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
	_ap = Persona.montar(cuerpo, modelo, true, randf_range(1.72, 1.84))
	Persona.animar(_ap, "reposo_arma")
	_destello = OmniLight3D.new()
	_destello.light_color = Color(1.0, 0.75, 0.4)
	_destello.omni_range = 7.0
	_destello.light_energy = 0.0
	_destello.position = Vector3(0.2, 1.4, -0.7)
	add_child(_destello)
	_t_disparo = randf_range(0.3, 1.2)
	_t_grito = randf_range(4.0, 12.0)
	Red.registrar_entidad(self)


func recibir_dano(cantidad: float, desde: Vector3) -> void:
	if muerto:
		return
	vida -= cantidad
	Sfx.play_at("carne", global_position + Vector3.UP * 1.2, -4.0, randf_range(0.9, 1.1))
	if Game.world != null:
		Efectos.sangre(Game.world, global_position + Vector3.UP * 1.1, (global_position - desde).normalized())
	if vida <= 0.0:
		muerto = true
		remove_from_group("tiradores")
		collision_layer = 0
		_destello.light_energy = 0.0
		Persona.animar(_ap, "morir", 0.0, 0.1)
		Sfx.play_at("herido", global_position + Vector3.UP, -2.0, 0.8)
		if Game.world != null:
			Efectos.mancha(Game.world, global_position + Vector3(0, 0.05, 0), Vector3.UP, 1.6, 0.6)
		set_physics_process(false)
		return
	Persona.animar(_ap, "golpe", 0.0, 0.08)
	if _ap != null:
		_ap.seek(0.0, true)


func _physics_process(delta: float) -> void:
	if titere:
		_t_destello -= delta
		_destello.light_energy = 3.0 if _t_destello > 0.0 else 0.0
		if _red_pos != Vector3.ZERO:
			global_position = global_position.lerp(_red_pos, clampf(delta * 8.0, 0.0, 1.0))
			rotation.y = lerp_angle(rotation.y, _red_rot, clampf(delta * 8.0, 0.0, 1.0))
		return
	if not is_on_floor():
		velocity.y -= 22.0 * delta
		move_and_slide()
	if Game.world == null or Game.player == null:
		return
	_t_destello -= delta
	_destello.light_energy = 3.0 if _t_destello > 0.0 else 0.0
	_apuntando -= delta
	_t_buscar -= delta
	if _t_buscar <= 0.0:
		_t_buscar = 0.35
		_objetivo = _buscar()
	_t_presa -= delta
	if _t_presa <= 0.0:
		_t_presa = 1.0
		_atraer_zombis()
	if _objetivo != null and is_instance_valid(_objetivo) and not _objetivo.muerto:
		var d := _objetivo.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), clampf(delta * 6.0, 0.0, 1.0))
		_t_disparo -= delta
		if _t_disparo <= 0.0:
			_t_disparo = randf_range(0.55, 1.1)
			_disparar()
		if _apuntando > 0.0:
			Persona.animar(_ap, "disparar", 0.0, 0.1)
		else:
			Persona.animar(_ap, "apuntar")
	elif _ap != null and _ap.current_animation != "HitRecieve":
		Persona.animar(_ap, "reposo_arma")
	# Grita de vez en cuando si el jugador está cerca.
	_t_grito -= delta
	if _t_grito <= 0.0:
		_t_grito = randf_range(10.0, 22.0)
		if _objetivo != null and global_position.distance_to(Game.player.global_position) < 28.0:
			var linea := "%s: %s" % [quien, GRITOS[randi() % GRITOS.size()]]
			Game.hud.aviso(linea)
			if not Sfx.hablando():
				Sfx.voz(linea)


func _buscar() -> Node3D:
	var mejor: Node3D = null
	var dmin := alcance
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
	return mejor


func _disparar() -> void:
	if _objetivo == null or not is_instance_valid(_objetivo) or _objetivo.muerto:
		return
	var origen := global_position + Vector3(0, 1.45, 0)
	var cabeza := randf() < 0.15
	var blanco := _objetivo.global_position + Vector3(0, 1.65 if cabeza else 1.15, 0)
	_t_destello = 0.06
	_apuntando = 0.9
	if _ap != null and _ap.current_animation == "Idle_Gun_Shoot":
		_ap.seek(0.0, true)
	Sfx.play_at(sonido, origen, -3.0, randf_range(0.92, 1.08), 90.0)
	# Nerviosos: fallan bastante, más de lejos.
	if randf() < clampf(origen.distance_to(blanco) / 30.0, 0.15, 0.6):
		return
	if Red.activa and not Red.es_host:
		return   # en los compañeros solo se ve y se oye: el daño lo hace el del anfitrión
	Game.arma_golpe = "aliado"
	_objetivo.recibir_impacto(dano, cabeza, blanco, (blanco - origen).normalized())


## Los zombis que pasan cerca van por él (le quitan presión al jugador, pero lo pueden matar).
func _atraer_zombis() -> void:
	for z in Game.world.zombis.get_children():
		if not z.is_in_group("zombis") or z.muerto or not ("presa" in z):
			continue
		var dz: float = z.global_position.distance_to(global_position)
		if dz < 10.0 and dz < z.global_position.distance_to(Game.player.global_position) - 2.0:
			z.presa = self



func recibir_red(pos: Vector3, rot_y: float, anim: String, v: float, esta_muerto: bool) -> void:
	if _red_pos == Vector3.ZERO:
		global_position = pos
	_red_pos = pos
	_red_rot = rot_y
	vida = v
	if esta_muerto and not muerto:
		recibir_dano(99999.0, global_position)
		return
	if _ap != null and anim != "" and _ap.has_animation(anim) and _ap.current_animation != anim:
		_ap.play(anim, 0.15)
	# Disparando en el anfitrión: aquí también suena y se ve el fogonazo.
	if anim == "Idle_Gun_Shoot" and _t_destello < -0.4:
		_t_destello = 0.06
		Sfx.play_at(sonido, global_position + Vector3(0, 1.45, 0), -3.0, randf_range(0.92, 1.08), 90.0)
