extends RefCounted
## Efectos de sangre (chorros, niebla, manchas y charcos) y precarga de efectos para evitar tirones.

static var _tex_mancha: Texture2D
static var _mat_gota: StandardMaterial3D
static var _mat_niebla: StandardMaterial3D
static var _mat_charco: StandardMaterial3D
static var _manchas: Array = []
const MAX_MANCHAS := 70


## Mancha irregular con salpicaduras alrededor (blanca con alfa; el color lo pone el material).
static func textura_mancha() -> Texture2D:
	if _tex_mancha != null:
		return _tex_mancha
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var c := Vector2(128, 128)
	var gotas: Array = [[c, 60.0]]
	for k in 14:
		var ang := rng.randf() * TAU
		var d := rng.randf_range(20, 52)
		gotas.append([c + Vector2(cos(ang), sin(ang)) * d * 2.0, rng.randf_range(5.0, 18.0)])
	for k in 6:
		var ang := rng.randf() * TAU
		for t in 8:
			gotas.append([c + Vector2(cos(ang), sin(ang)) * (44 + t * 8), 12.0 - t * 1.2])
	for y in n:
		for x in n:
			var a := 0.0
			for g in gotas:
				var dist := Vector2(x, y).distance_to(g[0])
				a = maxf(a, clampf((g[1] - dist) / 3.0, 0.0, 1.0))
			if a > 0.0:
				var centro := clampf(1.0 - Vector2(x, y).distance_to(c) / 128.0, 0.0, 1.0)
				var tono := 0.75 + 0.25 * centro
				img.set_pixel(x, y, Color(tono, tono, tono, a))
	_tex_mancha = ImageTexture.create_from_image(img)
	return _tex_mancha


static func _materiales() -> void:
	if _mat_gota != null:
		return
	_mat_gota = StandardMaterial3D.new()
	_mat_gota.albedo_color = Color(0.55, 0.02, 0.02)
	_mat_gota.emission_enabled = true
	_mat_gota.emission = Color(0.4, 0.0, 0.0)
	_mat_gota.emission_energy_multiplier = 0.4
	_mat_gota.roughness = 0.2
	_mat_niebla = StandardMaterial3D.new()
	_mat_niebla.albedo_texture = textura_mancha()
	_mat_niebla.albedo_color = Color(0.6, 0.03, 0.03, 0.9)
	_mat_niebla.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_niebla.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mat_niebla.billboard_keep_scale = true
	_mat_niebla.vertex_color_use_as_albedo = true
	_mat_niebla.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_charco = StandardMaterial3D.new()
	_mat_charco.albedo_texture = textura_mancha()
	_mat_charco.albedo_color = Color(0.5, 0.02, 0.02, 1.0)
	_mat_charco.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_charco.roughness = 0.08
	_mat_charco.metallic = 0.3
	_mat_charco.emission_enabled = true
	_mat_charco.emission = Color(0.35, 0.0, 0.0)
	_mat_charco.emission_energy_multiplier = 0.25   # que se vea de noche


## Impacto: chorro de gotas, nube roja y mancha en el suelo o la pared de detrás.
static func sangre(mundo: Node3D, punto: Vector3, dir: Vector3, fuerte := false) -> void:
	_materiales()
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 40 if fuerte else 22
	p.lifetime = 0.9
	p.direction = dir
	p.spread = 35.0 if not fuerte else 60.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 7.0 if fuerte else 5.0
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var gota := SphereMesh.new()
	gota.radius = 0.035
	gota.height = 0.07
	gota.radial_segments = 4
	gota.rings = 2
	gota.material = _mat_gota
	p.mesh = gota
	mundo.add_child(p)
	p.global_position = punto
	p.emitting = true
	var niebla := CPUParticles3D.new()
	niebla.one_shot = true
	niebla.explosiveness = 1.0
	niebla.amount = 5 if not fuerte else 9
	niebla.lifetime = 0.45
	niebla.direction = dir
	niebla.spread = 40.0
	niebla.initial_velocity_min = 0.4
	niebla.initial_velocity_max = 1.6
	niebla.gravity = Vector3.ZERO
	niebla.scale_amount_min = 0.3
	niebla.scale_amount_max = 0.7 if not fuerte else 1.1
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.5))
	curva.add_point(Vector2(1, 1.4))
	niebla.scale_amount_curve = curva
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.9))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	niebla.color_ramp = grad
	var q := QuadMesh.new()
	q.material = _mat_niebla
	niebla.mesh = q
	mundo.add_child(niebla)
	niebla.global_position = punto
	niebla.emitting = true
	mundo.get_tree().create_timer(1.5).timeout.connect(p.queue_free)
	mundo.get_tree().create_timer(1.5).timeout.connect(niebla.queue_free)
	# Mancha donde cae (suelo) o en la pared que haya detrás.
	var espacio := mundo.get_world_3d().direct_space_state
	var q1 := PhysicsRayQueryParameters3D.create(punto, punto + dir * 2.5, 1)
	var r := espacio.intersect_ray(q1)
	if r.is_empty():
		q1 = PhysicsRayQueryParameters3D.create(punto, punto + Vector3(dir.x, 0, dir.z) * 1.2 - Vector3(0, 3.0, 0), 1)
		r = espacio.intersect_ray(q1)
	if not r.is_empty():
		mancha(mundo, r.position, r.normal, randf_range(0.5, 1.1) * (1.5 if fuerte else 1.0))


## Mancha plana pegada a una superficie.
static func mancha(mundo: Node3D, pos: Vector3, normal: Vector3, tam: float, crecer := 0.0, fija := false) -> MeshInstance3D:
	_materiales()
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	m.mesh = pm
	m.material_override = _mat_charco
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mundo.add_child(m)
	var arriba := normal.normalized()
	var lateral := arriba.cross(Vector3.FORWARD if absf(arriba.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var b := Basis(lateral, arriba, lateral.cross(arriba)).rotated(arriba, randf() * TAU)
	m.global_transform = Transform3D(b, pos + arriba * 0.012)
	if crecer > 0.0:
		m.scale = Vector3.ONE * tam * 0.15
		var tw := m.create_tween()
		tw.tween_property(m, "scale", Vector3.ONE * tam, crecer).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	else:
		m.scale = Vector3.ONE * tam
	if fija:
		return m
	_manchas.append(m)
	while _manchas.size() > MAX_MANCHAS:
		var vieja = _manchas.pop_front()
		if is_instance_valid(vieja):
			vieja.queue_free()
	return m


## Muestra un instante cada efecto delante de la cámara para que la tarjeta los prepare
## durante la pantalla de carga y no haya tirón en el primer disparo o la primera sangre.
static func precalentar(mundo: Node3D, camara: Camera3D) -> void:
	_materiales()
	var frente := camara.global_transform * Vector3(0, 0, -3)
	sangre(mundo, frente, -camara.global_basis.z, true)
	mancha(mundo, frente + Vector3(0, -1.5, 0), Vector3.UP, 0.5)



## Explosión: destello, bola de fuego que se abre, chispas, humo y estruendo.
static func explosion(mundo: Node3D, pos: Vector3, tam := 1.0) -> void:
	Sfx.play_at("explosion", pos, 6.0, randf_range(0.9, 1.1))
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.6, 0.25)
	luz.light_energy = 16.0 * tam
	luz.omni_range = 18.0 * tam
	mundo.add_child(luz)
	luz.global_position = pos + Vector3(0, 1.5, 0)
	var tw := luz.create_tween()
	tw.tween_property(luz, "light_energy", 0.0, 0.8)
	tw.tween_callback(luz.queue_free)
	var bola := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 16
	s.rings = 8
	bola.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.7, 0.25, 0.95)
	bola.material_override = m
	bola.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mundo.add_child(bola)
	bola.global_position = pos
	var tb := bola.create_tween().set_parallel(true)
	tb.tween_property(bola, "scale", Vector3.ONE * 7.0 * tam, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tb.tween_property(m, "albedo_color", Color(0.25, 0.08, 0.03, 0.0), 0.7)
	tb.chain().tween_callback(bola.queue_free)
	for k in 2:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = 40 if k == 0 else 18
		p.lifetime = 0.9 if k == 0 else 2.6
		p.local_coords = false
		p.direction = Vector3.UP
		p.spread = 180.0 if k == 0 else 40.0
		p.initial_velocity_min = 6.0 if k == 0 else 1.0
		p.initial_velocity_max = 14.0 if k == 0 else 3.0
		p.gravity = Vector3(0, -9.8, 0) if k == 0 else Vector3(0, 1.2, 0)
		p.scale_amount_min = 0.06 if k == 0 else 1.5
		p.scale_amount_max = 0.14 if k == 0 else 3.0
		var q := QuadMesh.new()
		var mq := StandardMaterial3D.new()
		mq.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mq.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mq.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mq.albedo_color = Color(1.0, 0.75, 0.3) if k == 0 else Color(0.12, 0.11, 0.1, 0.55)
		q.material = mq
		p.mesh = q
		mundo.add_child(p)
		p.global_position = pos
		p.emitting = true
		var tp := p.create_tween()
		tp.tween_interval(3.0)
		tp.tween_callback(p.queue_free)



static var _brazo: PackedScene
static var _brazos: Array = []
const MAX_BRAZOS := 14


## Brazo cortado: sale volando con física, chorrea sangre y queda en el suelo un rato.
static func brazo_cortado(mundo: Node3D, pos: Vector3, dir: Vector3, largo := 0.62) -> void:
	if _brazo == null:
		var ruta := "res://assets/utileria/mano_zombi.glb"
		if not ResourceLoader.exists(ruta):
			return
		_brazo = load(ruta)
	var cuerpo := RigidBody3D.new()
	cuerpo.mass = 3.0
	cuerpo.collision_layer = 0
	cuerpo.collision_mask = 1
	var forma := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.06
	cap.height = largo
	forma.shape = cap
	cuerpo.add_child(forma)
	var m: Node3D = _brazo.instantiate()
	var esc := largo / 0.114   # el modelo mide 0,114 de alto
	m.scale = Vector3.ONE * esc
	m.position = Vector3(0.0, -(0.114 / 2.0 - 0.026) * esc, 0.0)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cuerpo.add_child(m)
	mundo.add_child(cuerpo)
	cuerpo.global_position = pos
	cuerpo.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	cuerpo.linear_velocity = dir * randf_range(2.5, 4.5) + Vector3.UP * randf_range(2.0, 3.5)
	cuerpo.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	# Chorro de sangre que lo sigue mientras vuela.
	_materiales()
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.6
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.02
	p.scale_amount_max = 0.05
	var q := QuadMesh.new()
	q.material = _mat_gota
	p.mesh = q
	p.position = Vector3(0, -largo / 2.0, 0)
	cuerpo.add_child(p)
	var tw := cuerpo.create_tween()
	tw.tween_interval(1.4)
	tw.tween_callback(func():
		p.emitting = false
		mancha(mundo, cuerpo.global_position - Vector3(0, 0.05, 0), Vector3.UP, 0.8))
	tw.tween_interval(30.0)
	tw.tween_callback(cuerpo.queue_free)
	_brazos.append(cuerpo)
	while _brazos.size() > MAX_BRAZOS:
		var viejo = _brazos.pop_front()
		if is_instance_valid(viejo):
			viejo.queue_free()
