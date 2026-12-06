extends Node
## Gente que huye por la base de Maracay: cada tanto alguien sale corriendo, gritando, con zombis
## corredores detrás. Unos llegan a la cerca o al helipuerto; a otros los alcanzan.

const CivilScript := preload("res://scripts/civil.gd")
const ROPA := ["casual_hoodie", "beach", "casual_2", "farmer", "suit", "worker", "tricolor", "motorizado",
	"vecina", "estudiante", "enfermera", "mujer_casual", "mujer_formal", "mujer_worker"]
const GRITOS := ["¡Corran, ya están adentro!", "¡Ayúdenme, por favor!", "¡Al helicóptero, al helicóptero!",
	"¡Me vienen siguiendo!", "¡Mi hija está en el hangar!"]

var salidas: Array = []   # de dónde salen corriendo
var metas: Array = []     # hacia dónde corren
var _t := 8.0


func _process(delta: float) -> void:
	var j := Game.player
	if Red.activa and not Red.es_host:
		return
	if j == null or j.muerto or Game.world == null or salidas.is_empty():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = randf_range(18.0, 32.0)
	if get_tree().get_nodes_in_group("huyendo").size() >= 2:
		return
	# Que pase a la vista: sale de un punto entre 20 y 50 m del jugador.
	var opciones := salidas.filter(func(p): return p.distance_to(j.global_position) > 20.0 and p.distance_to(j.global_position) < 55.0)
	if opciones.is_empty():
		return
	var desde: Vector3 = opciones[randi() % opciones.size()]
	var hacia: Vector3 = metas[randi() % metas.size()]
	var c: CharacterBody3D = CivilScript.new()
	c.nombre = ""
	c.modelo = ROPA[randi() % ROPA.size()]
	c.modo = "huir"
	c.meta = hacia
	c.vida = 45.0
	c.add_to_group("huyendo")
	Game.world.add_child(c)
	c.global_position = desde + Vector3(0, 0.2, 0)
	# Los que lo persiguen.
	var atras := (desde - hacia).normalized()
	for k in randi_range(1, 2):
		if Game.world.numero_zombis() >= Game.max_zombis():
			break
		var z: Node3D = Game.world.crear_zombi(desde + atras * randf_range(5.0, 9.0) + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), "corredor", true)
		if z != null and "presa" in z:
			z.presa = c
	var linea: String = "CIVIL: " + GRITOS[randi() % GRITOS.size()]
	Sfx.play_at("grito_lejano", desde + Vector3(0, 1.6, 0), 2.0, randf_range(0.95, 1.15), 80.0)
	if not Sfx.hablando() and desde.distance_to(j.global_position) < 40.0:
		Game.hud.aviso(linea)
		Sfx.voz(linea)
