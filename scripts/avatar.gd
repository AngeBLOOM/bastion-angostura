extends CharacterBody3D
## Un compañero de la partida en red, visto en esta PC: su personaje animado sigue la posición que manda
## su dueño. Para los zombis del anfitrión es un jugador más (lo persiguen y lo muerden; el daño le llega
## al dueño por la red).

const Persona := preload("res://scripts/persona.gd")
# César Augusto (id "joluin") usa un modelo con otra animación: en la red se le ve con su versión de personajes animados.
const MODELO_RED := {"alex": "adventurer", "aj": "aj", "joluin": "joluin"}

var peer := 0
var nombre := "Compañero"
var heroe := "alex"
var muerto := false
var agachado := false
var _linterna := false

var _ap: AnimationPlayer
var _etiqueta: Label3D
var _destino := Vector3.ZERO
var _rot := 0.0
var _vel := 0.0
var _arma := ""
var _t_disparo := 0.0
var _destello: OmniLight3D
var _luz: SpotLight3D
var _primera := true


func _ready() -> void:
	add_to_group("companeros")
	collision_layer = 16   # no la tocan las balas (sin fuego amigo)
	collision_mask = 0
	var cuerpo := Node3D.new()
	add_child(cuerpo)
	_ap = Persona.montar(cuerpo, MODELO_RED.get(heroe, "adventurer"), true)
	_etiqueta = Label3D.new()
	_etiqueta.text = nombre
	_etiqueta.font_size = 34
	_etiqueta.pixel_size = 0.0035
	_etiqueta.modulate = Color(0.45, 1.0, 0.55)
	_etiqueta.outline_size = 8
	_etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiqueta.no_depth_test = true   # al compañero se le ve el nombre aunque esté detrás de una pared
	_etiqueta.position = Vector3(0, 2.1, 0)
	add_child(_etiqueta)
	_destello = OmniLight3D.new()
	_destello.light_color = Color(1.0, 0.75, 0.4)
	_destello.omni_range = 6.0
	_destello.light_energy = 0.0
	_destello.position = Vector3(0.2, 1.4, -0.7)
	add_child(_destello)
	_luz = SpotLight3D.new()
	_luz.spot_range = 22.0
	_luz.spot_angle = 26.0
	_luz.light_energy = 2.0
	_luz.position = Vector3(0, 1.5, -0.3)
	_luz.visible = false
	add_child(_luz)


func recibir_estado(pos: Vector3, rot_y: float, mirada: float, vel: float, agacha: bool, arma: String, muere: bool, linterna: bool) -> void:
	_destino = pos
	_rot = rot_y
	_vel = vel
	agachado = agacha
	_arma = arma
	_linterna = linterna
	_luz.rotation.x = mirada
	if _primera:
		_primera = false
		global_position = pos
	if muere and not muerto:
		muerto = true
		Persona.animar(_ap, "morir", 0.0, 0.1)
		_etiqueta.modulate = Color(1.0, 0.4, 0.35)
		_etiqueta.text = nombre + "  (caído)"
	elif not muere and muerto:
		muerto = false   # reapareció
		_etiqueta.modulate = Color(0.45, 1.0, 0.55)
		_etiqueta.text = nombre
		global_position = pos


func _physics_process(delta: float) -> void:
	_t_disparo -= delta
	_destello.light_energy = 3.0 if _t_disparo > 0.35 else 0.0
	_luz.visible = _linterna and not muerto
	if muerto:
		return
	# Se desliza suave hacia donde dice su dueño (15 veces por segundo llega su estado).
	global_position = global_position.lerp(_destino, clampf(delta * 12.0, 0.0, 1.0))
	if global_position.distance_to(_destino) > 8.0:
		global_position = _destino
	rotation.y = lerp_angle(rotation.y, _rot, clampf(delta * 12.0, 0.0, 1.0))
	if _t_disparo > 0.0:
		Persona.animar(_ap, "correr_disparando" if _vel > 0.8 else "disparar", _vel, 0.1)
	elif _arma != "" and _vel < 0.4:
		Persona.animar(_ap, "reposo_arma")
	else:
		Persona.moverse(_ap, _vel, "reposo_arma" if _arma != "" else "reposo")


## Disparó en su PC: aquí suena y se ve el fogonazo.
func disparar(arma: String) -> void:
	_t_disparo = 0.45
	if _ap != null and _ap.current_animation == "Idle_Gun_Shoot":
		_ap.seek(0.0, true)
	Sfx.play_at(arma if Sfx.streams.has(arma) else "pistola", global_position + Vector3(0, 1.4, 0), -2.0, randf_range(0.95, 1.05), 90.0)


func linterna_encendida() -> bool:
	return _linterna


## Lo mordió un zombi (en el anfitrión): el daño le llega a su dueño por la red.
func recibir_dano(cantidad: float, desde: Vector3) -> void:
	if not muerto:
		Red.dano_a(peer, cantidad, desde)
