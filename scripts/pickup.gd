extends Area3D
## Objeto que se recoge al tocarlo: armas, munición, botiquines y objetos de misión.

signal recogido(pickup: Node3D)

var tipo := "municion"   # arma | cuerpo | municion | botiquin | objeto
var id := ""             # arma: pistola/escopeta/rifle — objeto: suministro/bidon
var texto := ""

var _visual: Node3D
var _t := 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.1
	cs.shape = sh
	add_child(cs)
	_visual = Node3D.new()
	add_child(_visual)
	_construir()
	body_entered.connect(_al_entrar)
	_apoyar.call_deferred()
	_t = randf() * TAU


func _caja(pos: Vector3, tam: Vector3, color: Color, brillo := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	if brillo > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = brillo
	mi.material_override = m
	mi.position = pos
	_visual.add_child(mi)
	return mi


func _construir() -> void:
	var color_luz := Color(1, 0.9, 0.5)
	if _modelo_real():
		match tipo:
			"municion":
				color_luz = Color(1, 0.8, 0.3)
			"botiquin":
				color_luz = Color(1, 0.35, 0.35)
			"arma", "cuerpo":
				color_luz = Color(0.5, 0.8, 1.0)
				_halo(color_luz)
			"objeto":
				color_luz = Color(1.0, 0.85, 0.2)
				_halo(color_luz)
		_luz_latido = OmniLight3D.new()
		_luz_latido.light_color = color_luz
		_luz_latido.light_energy = 1.1
		_luz_latido.omni_range = 1.8
		_luz_latido.position = Vector3(0, 0.12, 0)   # por debajo: ilumina el piso alrededor de la caja
		add_child(_luz_latido)
		_resplandor(color_luz)
		return
	match tipo:
		"municion":
			_caja(Vector3.ZERO, Vector3(0.45, 0.25, 0.3), Color(0.25, 0.3, 0.15))
			_caja(Vector3(0, 0.0, 0.151), Vector3(0.3, 0.08, 0.01), Color(1.0, 0.8, 0.1), 1.5)
			color_luz = Color(1, 0.8, 0.3)
		"botiquin":
			_caja(Vector3.ZERO, Vector3(0.4, 0.28, 0.2), Color(0.9, 0.9, 0.9))
			_caja(Vector3(0, 0, 0.101), Vector3(0.2, 0.06, 0.01), Color(1, 0.1, 0.1), 2.0)
			_caja(Vector3(0, 0, 0.101), Vector3(0.06, 0.2, 0.01), Color(1, 0.1, 0.1), 2.0)
			color_luz = Color(1, 0.4, 0.4)
		"arma":
			match id:
				"pistola":
					_caja(Vector3(0, 0.03, -0.05), Vector3(0.05, 0.06, 0.24), Color(0.15, 0.15, 0.16))
					_caja(Vector3(0, -0.06, 0.04), Vector3(0.045, 0.14, 0.06), Color(0.1, 0.1, 0.1))
				"escopeta":
					_caja(Vector3(0, 0.02, -0.3), Vector3(0.05, 0.05, 0.8), Color(0.2, 0.2, 0.22))
					_caja(Vector3(0, -0.03, 0.3), Vector3(0.06, 0.12, 0.35), Color(0.35, 0.2, 0.1))
				_:
					_caja(Vector3(0, 0, -0.1), Vector3(0.07, 0.1, 0.55), Color(0.08, 0.08, 0.08))
					_caja(Vector3(0, -0.12, -0.1), Vector3(0.05, 0.16, 0.08), Color(0.1, 0.1, 0.1))
					_caja(Vector3(0, 0, -0.55), Vector3(0.03, 0.03, 0.35), Color(0.1, 0.1, 0.1))
			color_luz = Color(0.5, 0.8, 1.0)
			_halo(color_luz)
		"objeto":
			if id == "bidon":
				_caja(Vector3.ZERO, Vector3(0.35, 0.45, 0.18), Color(0.75, 0.1, 0.05))
				_caja(Vector3(0.1, 0.27, 0), Vector3(0.06, 0.1, 0.06), Color(0.2, 0.2, 0.2))
			else:
				_caja(Vector3.ZERO, Vector3(0.45, 0.3, 0.25), Color(0.85, 0.85, 0.85))
				_caja(Vector3(0, 0, 0.126), Vector3(0.22, 0.07, 0.01), Color(0.1, 0.6, 1.0), 2.0)
				_caja(Vector3(0, 0, 0.126), Vector3(0.07, 0.22, 0.01), Color(0.1, 0.6, 1.0), 2.0)
			color_luz = Color(1.0, 0.85, 0.2)
			_halo(color_luz)
	var luz := OmniLight3D.new()
	luz.light_color = color_luz
	luz.light_energy = 0.9
	luz.omni_range = 2.5
	add_child(luz)


## Columna de luz para los objetos importantes.
func _halo(color: Color) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.25
	c.bottom_radius = 0.35
	c.height = 1.4
	mi.mesh = c
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(color.r, color.g, color.b, 0.07)   # tenue: con neblina parecía una lámpara
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = Vector3(0, 0.55, 0)
	add_child(mi)


var _luz_latido: OmniLight3D
var _t_latido := randf() * TAU


## La luz late suave: así la munición y los botiquines se notan de lejos.
func _process(delta: float) -> void:
	if _luz_latido == null:
		return
	_t_latido += delta * 3.0
	_luz_latido.light_energy = 1.0 + sin(_t_latido) * 0.3


func _al_entrar(cuerpo: Node3D) -> void:
	if cuerpo != Game.player or Game.player.muerto:
		return
	if not Game.player.recoger(self):
		return
	Sfx.play("recoger")
	recogido.emit(self)
	queue_free()



## Usa un modelo realista si existe para este objeto. Devuelve false si no.
func _modelo_real() -> bool:
	var def := {
		"municion": ["ammo_box", 2.0, Vector3(0, -0.15, 0), Vector3.ZERO],
		"botiquin": ["medical_box", 0.8, Vector3(0, -0.05, 0), Vector3(-0.5, 0, 0)],
		"objeto:suministro": ["medical_box", 0.8, Vector3(0, -0.05, 0), Vector3(-0.5, 0, 0)],
		"objeto:bidon": ["metal_jerrycan", 1.2, Vector3(0, -0.25, 0), Vector3.ZERO],
		# Medida negativa = tamaño en metros del lado más largo (modelos de assets/utileria).
		"objeto:radio_policia": ["res://assets/utileria/radio_portatil.glb", -0.22, Vector3.ZERO, Vector3(0, 0.5, 0)],
		"objeto:muestra": ["res://assets/utileria/termo.glb", -0.3, Vector3.ZERO, Vector3.ZERO],
		"cuerpo:bate": ["baseball_bat", -0.85, Vector3.ZERO, Vector3.ZERO],
		"cuerpo:hacha": ["hatchet", -0.45, Vector3.ZERO, Vector3.ZERO],
		"cuerpo:palanca": ["crowbar_01", -0.6, Vector3.ZERO, Vector3.ZERO],
		"cuerpo:machete": ["machete", -0.6, Vector3.ZERO, Vector3.ZERO],
		"arma:pistola": ["service_pistol", 1.0, Vector3.ZERO, Vector3(PI / 2, 0.4, 0)],
		"arma:rifle": ["res://assets/armas/rifle_ak47.glb", 0.85, Vector3.ZERO, Vector3(PI / 2, 0.2, 0)],
		"arma:mac10": ["res://assets/brazos/mac10_fps.glb", 1.0, Vector3.ZERO, Vector3(0, 0.6, 0)],
		"arma:escopeta": ["res://assets/armas/escopeta_benelli.glb", 0.8, Vector3.ZERO, Vector3(0, PI / 2 + 0.2, PI / 2)],
	}
	var clave := tipo if def.has(tipo) else tipo + ":" + id
	if not def.has(clave):
		return false
	var d: Array = def[clave]
	var n := Game.modelo(d[0])
	if not ResourceLoader.exists(d[0]) and String(d[0]).begins_with("res://"):
		return false
	var esc: float = d[1]
	if esc < 0.0:
		var a := Game.aabb_de(n)
		esc = -esc / maxf(maxf(a.size.x, a.size.y), maxf(a.size.z, 0.0001))
	n.scale = Vector3.ONE * esc
	n.position = d[2]
	n.rotation = d[3]
	_visual.add_child(n)
	if id == "mac10":
		for sk in n.find_children("*", "Skeleton3D", true, false):
			sk.visible = false   # sólo las armas, sin los brazos
	return true



## Deja el objeto apoyado sobre la mesa o el suelo que tenga debajo (nada de objetos flotando).
func _apoyar() -> void:
	if not is_inside_tree():
		return
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position - Vector3(0, 3.0, 0), 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	var a := Game.aabb_de(_visual)
	_visual.position.y = (r.position.y - global_position.y) - a.position.y + 0.004



## Un círculo de luz suave en el piso, bajo el objeto.
func _resplandor(color: Color) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _textura_circulo()
	m.albedo_color = Color(color.r, color.g, color.b, 0.45)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, -0.18, 0)
	add_child(mi)


static var _circulo: Texture2D


static func _textura_circulo() -> Texture2D:
	if _circulo != null:
		return _circulo
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_circulo = t
	return t
