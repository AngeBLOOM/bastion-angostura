extends RigidBody3D
## Bomba molotov lanzada: botella con trapo encendido que gira en el aire. Al chocar se rompe y deja un
## charco de fuego unos segundos que quema a los zombis que lo pisan (y asusta a los que ven el fuego).

const DURACION := 7.0
const RADIO := 3.2
const DANO_SEG := 40.0   # un zombi normal (100) cae en unos 2,5 s dentro del fuego

var _roto := false
var solo_ver := false   # copia de la molotov de un compañero: arde aquí, pero el daño lo hace la suya
var _t := 0.0
var _t_quema := 0.0
var _llama: OmniLight3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 4   # mundo y zombis
	contact_monitor = true
	max_contacts_reported = 2
	continuous_cd = true
	mass = 0.6
	var forma := CollisionShape3D.new()
	var esf := SphereShape3D.new()
	esf.radius = 0.08
	forma.shape = esf
	add_child(forma)
	# Botella verde oscuro y trapo.
	var botella := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 0.025
	cil.bottom_radius = 0.045
	cil.height = 0.26
	botella.mesh = cil
	var vidrio := StandardMaterial3D.new()
	vidrio.albedo_color = Color(0.1, 0.25, 0.12, 0.8)
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidrio.roughness = 0.1
	botella.material_override = vidrio
	add_child(botella)
	var trapo := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.05, 0.1, 0.05)
	trapo.mesh = bx
	trapo.position.y = 0.16
	var tela := StandardMaterial3D.new()
	tela.albedo_color = Color(0.7, 0.6, 0.45)
	trapo.material_override = tela
	add_child(trapo)
	_llama = OmniLight3D.new()
	_llama.light_color = Color(1.0, 0.6, 0.25)
	_llama.light_energy = 1.4
	_llama.omni_range = 3.0
	_llama.position.y = 0.2
	add_child(_llama)
	body_entered.connect(func(_b): _romper())
	get_tree().create_timer(5.0).timeout.connect(_romper)   # por si cae en algo raro


func _physics_process(delta: float) -> void:
	if not _roto:
		_llama.light_energy = randf_range(1.0, 1.8)
		return
	_t += delta
	_t_quema -= delta
	if Game.world == null:
		return
	# Cada medio segundo quema a los zombis dentro del charco.
	if _t_quema <= 0.0 and not solo_ver:
		_t_quema = 0.5
		for z in Game.world.zombis.get_children():
			if not z.is_in_group("zombis") or z.muerto:
				continue
			var d: float = Vector2(z.global_position.x - global_position.x, z.global_position.z - global_position.z).length()
			if d < RADIO:
				Game.arma_golpe = "molotov"
				z.recibir_impacto(DANO_SEG * 0.5, false, z.global_position + Vector3.UP * 0.6, Vector3.UP)
	if _t >= DURACION:
		queue_free()


func _romper() -> void:
	if _roto or not is_inside_tree():
		return
	_roto = true
	freeze = true
	linear_velocity = Vector3.ZERO
	for h in get_children():
		if h is MeshInstance3D:
			h.queue_free()
	# Que el fuego quede en el piso, aunque haya pegado en una pared.
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 6.0, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		global_position = r.position
	Sfx.play_at("explosion", global_position, -10.0, 1.7, 60.0)   # vidrio y el "fuuum" de la gasolina
	Game.hacer_ruido(global_position, 25.0)
	if Game.world != null:
		# Varias llamas repartidas en el charco; se apagan solas al terminar.
		var antes := Game.world.get_child_count()
		for k in 4:
			var a := k * TAU / 4 + randf() * 0.6
			Game.world.fuego(global_position + Vector3(cos(a), 0.05, sin(a)) * (0.4 + k * 0.45), 0.8)
		var nuevos := []
		for i in range(antes, Game.world.get_child_count()):
			nuevos.append(Game.world.get_child(i))
		get_tree().create_timer(DURACION).timeout.connect(func():
			for n in nuevos:
				if is_instance_valid(n):
					n.queue_free())
