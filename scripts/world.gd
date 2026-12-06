extends Node3D
## Construye la ciudad de San Aurelio (de noche) y hornea la navegación de los zombis.

signal listo

const ZombieScript := preload("res://scripts/zombie.gd")
const CaracasScript := preload("res://scripts/caracas.gd")
const PickupScript := preload("res://scripts/pickup.gd")

const MITAD := 100.0
const CALLES := [-55.0, 0.0, 55.0]
const BANDAS := [Vector2(-100, -60), Vector2(-50, -5), Vector2(5, 50), Vector2(60, 100)]

var rng := RandomNumberGenerator.new()
var nivel := "caracas"   # caracas | altamira | carlota | maracay | angostura
var muerte_agua := true     # en Caracas caer al Guaire (y < -2,5) mata
var limite_caida := -60.0   # por debajo de esta altura se cae del mundo
var niebla_baja := 0.02
var niebla_alta := 0.012
var _real: RefCounted       # escenarios reales (real.gd)
var _mar: RefCounted        # Maracay (maracay.gd)
var fachadas: Array = []    # [centro, ancho, fondo, alto] de cada edificio macizo (carteles y pintas)
const CANAL_Z := 55.0   # el Guaire ocupa la calle z = 55
var nav: NavigationRegion3D
var zombis: Node3D
var objetos: Node3D
var locs := {}
var ocupado: Array[Rect2] = []
var puntos_libres: Array[Vector3] = []
var parpadeos: Array = []   # [luz, energía base, velocidad]
var sirenas: Array = []     # [luz roja, luz azul]
var _t := 0.0
var _lluvia_p: GPUParticles3D
var _t_rayo := 12.0
var _env: Environment
var _luna: DirectionalLight3D
var M := {}
var _cc: RefCounted   # identidad de Caracas (caracas.gd)
var _instancias := {}   # clave -> Array[Transform3D], se dibujan con MultiMesh


func construir() -> void:
	rng.seed = 20261010
	_materiales()
	_ambiente()
	nav = NavigationRegion3D.new()
	nav.name = "Navegacion"
	add_child(nav)
	zombis = Node3D.new()
	zombis.name = "Zombis"
	add_child(zombis)
	objetos = Node3D.new()
	objetos.name = "Objetos"
	add_child(objetos)

	if nivel == "angostura":
		await _construir_angostura()
		return
	if nivel == "maracay":
		_mar = preload("res://scripts/maracay.gd").new()
		_mar.construir(self)
		preload("res://scripts/utileria.gd").new(self).maracay()
		aplicar_calidad()   # con la niebla suave de la mañana en Aragua (no la de la noche de Caracas)
		_objetos_sueltos()
		await _hornear()
		listo.emit()
		return
	if nivel == "altamira" or nivel == "carlota":
		await _construir_real()
		return
	_cc = CaracasScript.new()
	_cc.w = self
	_suelo_y_calles()
	_rio_guaire()
	_perimetro()
	_casa_refugio()
	_comisaria()
	_hospital()
	_plaza()
	_gasolinera()
	_torre_radio()
	_helipuerto()
	_parque()
	_estacionamiento()
	_farmadetodo()   # manzana (3, 0), al norte del hospital
	_macarepa()      # comida rápida junto al estacionamiento (manzana (1, 3))
	for b in [Vector2i(0, 3), Vector2i(3, 2)]:   # (0,1) es el Poliedro   # (2,3) Torre de David   # (0,2) Petare y (1,0) Parque Central
		_manzana_generica(b.x, b.y)
	_farolas()
	_mobiliario()
	_escombros_calle()
	_cc.construir(self)
	_volcar_instancias()
	_calcular_puntos_libres()
	preload("res://scripts/utileria.gd").new(self).caracas()   # usa los puntos libres para la basura
	_objetos_sueltos()
	await _hornear()
	listo.emit()


# --- Materiales y ambiente ----------------------------------------------------

func _materiales() -> void:
	M.asfalto = _pbr("asfalto", 0.18, Color(0.62, 0.62, 0.64), 0.55)   # asfalto mojado
	M.acera = _pbr("acera", 0.35, Color(0.8, 0.8, 0.8))
	M.plaza = _pbr("plaza", 0.4, Color(0.8, 0.78, 0.75))
	M.cesped = _pbr("cesped", 0.3, Color(0.55, 0.6, 0.5))
	M.tierra = _pbr("tierra", 0.3)
	M.hormigon = _pbr("hormigon", 0.3, Color(0.8, 0.8, 0.8))
	M.ladrillo = _pbr("ladrillo", 0.45, Color(0.85, 0.8, 0.8))
	M.blanco = _pbr("fachada1", 0.3, Color(0.95, 0.95, 0.92))
	M.madera = _pbr("madera", 0.6, Color(0.8, 0.75, 0.7))
	M.metal = _pbr("metal", 0.6, Color(0.7, 0.7, 0.7), 1.0, 0.6)
	M.chapa = _pbr("chapa", 0.4)
	M.oscuro = _mat(Color(0.03, 0.03, 0.03), 0.6)
	M.quemado = _pbr("metal", 0.5, Color(0.18, 0.15, 0.13), 1.0, 0.3)
	M.militar = _pbr("militar", 0.5, Color(0.75, 0.8, 0.7))
	M.arena = _pbr("tierra", 0.6, Color(1.0, 0.9, 0.7))
	M.tronco = _pbr("corteza", 0.9, Color(0.6, 0.55, 0.5))
	M.hoja = _pbr("cesped", 0.8, Color(0.35, 0.45, 0.3))
	M.techo = _pbr("hormigon", 0.3, Color(0.45, 0.45, 0.45))
	M.suelo_int = _pbr("suelo_int", 0.5, Color(0.8, 0.8, 0.8))
	M.raya = _emis(Color(0.8, 0.75, 0.5), 0.08)
	M.ventana = _emis(Color(1.0, 0.72, 0.38), 1.6)
	M.ventana_osc = _mat(Color(0.02, 0.025, 0.03), 0.08, 0.5)
	M.rojo_luz = _emis(Color(1, 0.1, 0.05), 3.0)
	M.azul_luz = _emis(Color(0.1, 0.3, 1.0), 3.0)
	M.blanco_luz = _emis(Color(1, 0.85, 0.6), 6.0)
	M.agua = _mat(Color(0.02, 0.04, 0.05), 0.02, 0.3)
	M.colores = [
		_pbr("fachada1", 0.3, Color(0.85, 0.82, 0.78)), _pbr("fachada2", 0.35),
		_pbr("fachada3", 0.3, Color(0.8, 0.8, 0.82)), _pbr("fachada4", 0.3, Color(0.75, 0.72, 0.68)),
		_pbr("ladrillo", 0.45, Color(0.7, 0.62, 0.6)), _pbr("hormigon", 0.3, Color(0.6, 0.62, 0.65)),
	]
	M.coches = []
	for c in [Color(0.45, 0.06, 0.05), Color(0.08, 0.14, 0.3), Color(0.55, 0.55, 0.55),
			Color(0.06, 0.06, 0.06), Color(0.5, 0.4, 0.12), Color(0.15, 0.25, 0.18)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = 0.55
		m.roughness = 0.38
		m.clearcoat_enabled = true
		m.clearcoat = 0.6
		M.coches.append(m)


## Material PBR con texturas de Poly Haven, proyección triplanar en coordenadas del mundo.
func _pbr(nombre: String, escala := 0.25, tinte := Color.WHITE, rugosidad := 1.0, metal := 0.0) -> StandardMaterial3D:
	var ruta := "res://assets/texturas/%s_%s.jpg"
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(ruta % [nombre, "col"])
	m.albedo_color = tinte
	m.normal_enabled = true
	m.normal_texture = load(ruta % [nombre, "nrm"])
	m.normal_scale = 1.2
	m.roughness_texture = load(ruta % [nombre, "rgh"])
	m.roughness = rugosidad
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * escala
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _mat(color: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _emis(color: Color, energia := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energia
	return m


func _ambiente() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var cielo := Sky.new()
	var pm := PanoramaSkyMaterial.new()
	pm.panorama = load("res://assets/texturas/cielo_noche.hdr")
	pm.energy_multiplier = 0.35
	cielo.sky_material = pm
	cielo.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = cielo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 2.0
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.35
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.06, 0.08)
	env.fog_density = 0.02
	env.fog_sky_affect = 0.85
	env.volumetric_fog_density = 0.025
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.7)
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_ambient_inject = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_strength = 1.1
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.8
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.5
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var luna := DirectionalLight3D.new()
	luna.light_color = Color(0.55, 0.65, 1.0)
	luna.light_energy = 0.45
	luna.shadow_enabled = true
	luna.shadow_blur = 1.5
	luna.directional_shadow_max_distance = 60.0
	luna.light_volumetric_fog_energy = 0.4
	luna.rotation = Vector3(deg_to_rad(-38), deg_to_rad(35), 0)
	add_child(luna)
	_luna = luna
	aplicar_calidad()


## Lluvia que sigue a la cámara; choca con los techos gracias al campo de alturas.
func _lluvia() -> void:
	var p := GPUParticles3D.new()
	p.amount = 2500
	p.lifetime = 0.9
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-20, -14, -20), Vector3(40, 30, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 0.5, 18)
	pm.direction = Vector3(0.08, -1, 0.04)
	pm.spread = 2.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	p.process_material = pm
	var gota := QuadMesh.new()
	gota.size = Vector2(0.012, 0.55)
	var mg := StandardMaterial3D.new()
	mg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mg.albedo_color = Color(0.7, 0.75, 0.85, 0.22)
	mg.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mg.disable_receive_shadows = true
	gota.material = mg
	p.draw_pass_1 = gota
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	_lluvia_p = p
	var col := GPUParticlesCollisionHeightField3D.new()
	col.size = Vector3(44, 40, 44)
	col.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256
	col.follow_camera_enabled = true
	col.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_ALWAYS
	add_child(col)


## Calidad baja: sin SSAO, niebla volumétrica ni MSAA, render 3D al 80 % (gráficas integradas).
func aplicar_calidad() -> void:
	var alta := Game.calidad_alta
	_env.ssao_enabled = alta
	_env.ssr_enabled = alta
	_env.volumetric_fog_enabled = alta and _real == null
	_env.fog_density = niebla_alta if alta else niebla_baja
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X if alta else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if alta else Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if alta else Viewport.SCALING_3D_MODE_FSR
	# En modo compatibilidad (tarjetas sin Vulkan) no hay FSR: escalar mucho deja todo borroso.
	var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	vp.scaling_3d_scale = 1.0 if alta else (0.85 if compat else 0.67)
	vp.fsr_sharpness = 0.3
	_luna.shadow_enabled = alta   # en BAJOS sin sombra de la luna: casi duplica los fps en tarjetas viejas
	_luna.directional_shadow_max_distance = 70.0 if alta else 30.0
	_luna.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if alta else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if _lluvia_p:
		_lluvia_p.amount = 2500 if alta else 1400
	if Game.player != null:
		Game.player.linterna.shadow_enabled = alta
	# ULTRA: para tarjetas potentes.
	var ultra := Game.calidad_ultra
	_env.ssil_enabled = ultra
	_env.volumetric_fog_density = 0.035 if ultra else 0.025
	if ultra:
		vp.msaa_3d = Viewport.MSAA_4X
		_luna.shadow_blur = 2.0
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
		if _lluvia_p:
			_lluvia_p.amount = 4000


# --- Ayudantes de construcción ---------------------------------------------

## Caja con o sin colisión. Devuelve el nodo raíz (StaticBody3D o MeshInstance3D).
func caja(pos: Vector3, tam: Vector3, mat: Material, padre: Node = null, colision := true, rot_y := 0.0) -> Node3D:
	if padre == null:
		padre = nav
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.material_override = mat
	if not colision:
		mi.position = pos
		mi.rotation.y = rot_y
		padre.add_child(mi)
		return mi
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation.y = rot_y
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = tam
	cs.shape = sh
	sb.add_child(cs)
	sb.add_child(mi)
	padre.add_child(sb)
	if tam.y > 0.4:
		_marcar(sb.global_transform, tam)
	return sb


func cilindro(pos: Vector3, radio: float, alto: float, mat: Material, padre: Node = null, colision := true) -> Node3D:
	if padre == null:
		padre = nav
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radio
	cm.bottom_radius = radio
	cm.height = alto
	cm.radial_segments = 16
	mi.mesh = cm
	mi.material_override = mat
	if not colision:
		mi.position = pos
		padre.add_child(mi)
		return mi
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radio
	sh.height = alto
	cs.shape = sh
	sb.add_child(cs)
	sb.add_child(mi)
	padre.add_child(sb)
	_marcar(sb.global_transform, Vector3(radio * 2, alto, radio * 2))
	return sb


func esfera(pos: Vector3, radio: float, mat: Material, padre: Node = null) -> MeshInstance3D:
	if padre == null:
		padre = nav
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radio
	s.height = radio * 2
	s.radial_segments = 12
	s.rings = 6
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	padre.add_child(mi)
	return mi


func _marcar(t: Transform3D, tam: Vector3) -> void:
	var b := t.basis
	var ex := absf(b.x.x) * tam.x + absf(b.y.x) * tam.y + absf(b.z.x) * tam.z
	var ez := absf(b.x.z) * tam.x + absf(b.y.z) * tam.y + absf(b.z.z) * tam.z
	if ex > 60.0 or ez > 60.0:
		return   # suelo y muros perimetrales
	var m := 0.7
	ocupado.append(Rect2(t.origin.x - ex / 2 - m, t.origin.z - ez / 2 - m, ex + m * 2, ez + m * 2))


func _instancia(clave: String, t: Transform3D) -> void:
	if not _instancias.has(clave):
		_instancias[clave] = []
	_instancias[clave].append(t)


## Agrupa las piezas repetidas (ventanas, ruedas) en MultiMesh para dibujarlas de una vez.
func _volcar_instancias() -> void:
	var ventana := BoxMesh.new()
	ventana.size = Vector3(1.2, 1.4, 0.05)
	var rama := CylinderMesh.new()
	rama.top_radius = 0.62
	rama.bottom_radius = 1.0
	rama.height = 1.0
	rama.radial_segments = 7
	rama.rings = 1
	var rueda := CylinderMesh.new()
	rueda.top_radius = 0.38
	rueda.bottom_radius = 0.38
	rueda.height = 0.3
	rueda.radial_segments = 12
	var defs := {
		"ventana": [ventana, M.ventana],
		"ventana_osc": [ventana, M.ventana_osc],
		"rueda": [rueda, M.oscuro],
		"rama": [rama, M.tronco],
	}
	for clave in _instancias:
		var lista: Array = _instancias[clave]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = defs[clave][0]
		mm.instance_count = lista.size()
		for i in lista.size():
			mm.set_instance_transform(i, lista[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = defs[clave][1]
		if clave != "rama":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	_instancias.clear()


func contenedor(pos: Vector3, rot_y := 0.0) -> Node3D:
	var n := Node3D.new()
	nav.add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	return n


## Solo se ven los letreros "físicos" (carteles de las tiendas, rutas pintadas en las camioneticas);
## los nombres flotantes de los lugares quedan ocultos: cada sitio se reconoce por lo que tiene.
func letrero(texto: String, pos: Vector3, rot_y: float, color: Color, padre: Node = null, tam := 96, fisico := false) -> Label3D:
	if padre == null:
		padre = self
	var l := Label3D.new()
	l.visible = fisico
	l.text = texto
	l.font_size = tam
	l.pixel_size = 0.012
	l.modulate = color
	l.outline_size = 14
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.shaded = false
	l.double_sided = false
	l.position = pos
	l.rotation.y = rot_y
	padre.add_child(l)
	return l


func luz(pos: Vector3, color: Color, energia: float, rango: float, padre: Node = null, parpadea := false) -> OmniLight3D:
	if padre == null:
		padre = self
	var o := OmniLight3D.new()
	o.light_color = color
	o.light_energy = energia
	o.omni_range = rango
	o.omni_attenuation = 1.2
	o.position = pos
	padre.add_child(o)
	if parpadea:
		parpadeos.append([o, energia, rng.randf_range(6.0, 14.0)])
	return o


func fuego(pos: Vector3, tam := 1.0) -> void:
	# Llamas: lenguas alargadas que suben, se afinan y pasan de amarillo a rojo.
	var llamas := _particulas(int(20 * tam) + 6, 0.65, Vector3(0.35, 0.05, 0.35) * tam, 1.1 * tam, 2.2 * tam, Vector3(0, 1.5, 0),
		Vector2(0.45, 0.8) * tam, _textura_llama(), true)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.92, 0.55, 0.95), Color(1.0, 0.5, 0.1, 0.85), Color(0.7, 0.12, 0.02, 0.0)])
	llamas.color_ramp = g
	var c := Curve.new()
	c.add_point(Vector2(0, 0.7))
	c.add_point(Vector2(0.3, 1.0))
	c.add_point(Vector2(1, 0.25))
	llamas.scale_amount_curve = c
	llamas.position = pos
	add_child(llamas)
	# Humo negro, ancho y lento.
	var humo := _particulas(int(8 * tam) + 3, 3.5, Vector3(0.3, 0.1, 0.3) * tam, 0.7, 1.3, Vector3(0.15, 0.35, 0.05),
		Vector2(1.0, 1.0) * tam, _textura_humo(), false)
	var gh := Gradient.new()
	gh.colors = PackedColorArray([Color(0.09, 0.08, 0.07, 0.5), Color(0.12, 0.11, 0.1, 0.0)])
	humo.color_ramp = gh
	var ch := Curve.new()
	ch.add_point(Vector2(0, 0.6))
	ch.add_point(Vector2(1, 3.0))
	humo.scale_amount_curve = ch
	humo.spread = 12.0
	humo.position = pos + Vector3(0, 0.9 * tam, 0)
	add_child(humo)
	# Chispas sueltas.
	var chispas := _particulas(int(6 * tam) + 2, 1.3, Vector3(0.3, 0.1, 0.3) * tam, 1.8, 3.2, Vector3(0, 0.6, 0),
		Vector2(0.035, 0.035), _textura_humo(), true)
	chispas.spread = 25.0
	var gc := Gradient.new()
	gc.colors = PackedColorArray([Color(1.0, 0.8, 0.3, 1.0), Color(1.0, 0.35, 0.05, 0.0)])
	chispas.color_ramp = gc
	chispas.position = pos + Vector3(0, 0.3, 0)
	add_child(chispas)
	luz(pos + Vector3(0, 1.0, 0), Color(1.0, 0.5, 0.15), 2.5 * tam, 6.5 * tam, null, true)


func _particulas(cantidad: int, vida: float, caja: Vector3, vel_min: float, vel_max: float, gravedad: Vector3,
		tam: Vector2, tex: Texture2D, aditivo: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = cantidad
	p.lifetime = vida
	p.preprocess = vida
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = caja
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.gravity = gravedad
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = tam
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if aditivo else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = tex
	m.disable_receive_shadows = true
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static var _tex_llama: Texture2D


## Lengua de fuego: ancha y brillante abajo, fina y tenue arriba (blanca: el color lo pone la rampa).
static func _textura_llama() -> Texture2D:
	if _tex_llama != null:
		return _tex_llama
	var w := 48
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py in h:
		var y := 1.0 - float(py) / (h - 1)          # 0 abajo, 1 arriba
		var ancho := 0.95 * pow(maxf(1.0 - y, 0.0), 0.75)
		for px in w:
			var x := (float(px) / (w - 1)) * 2.0 - 1.0
			var d := absf(x) / maxf(ancho, 0.001)
			var a := clampf(1.0 - d * d, 0.0, 1.0) * pow(maxf(1.0 - y, 0.0), 0.6) * smoothstep(0.0, 0.12, y)
			img.set_pixel(px, py, Color(1, 1, 1, a))
	_tex_llama = ImageTexture.create_from_image(img)
	return _tex_llama


## Edificio hueco con puerta. lado: dirección hacia la que mira la puerta.
func edificio_hueco(centro: Vector3, ancho: float, fondo: float, alto: float, lado: String,
		mat_pared: Material, texto := "", color_texto := Color.WHITE) -> Node3D:
	var rot: float = {"norte": 0.0, "sur": PI, "este": -PI / 2, "oeste": PI / 2}[lado]
	var c := contenedor(centro, rot)
	var g := 0.3
	var pa := 2.4   # ancho de la puerta
	var ph := 2.6   # alto de la puerta
	caja(Vector3(0, alto / 2, fondo / 2), Vector3(ancho, alto, g), mat_pared, c)
	caja(Vector3(ancho / 2, alto / 2, 0), Vector3(g, alto, fondo), mat_pared, c)
	caja(Vector3(-ancho / 2, alto / 2, 0), Vector3(g, alto, fondo), mat_pared, c)
	var tramo := ancho / 2 - pa / 2
	caja(Vector3(-(pa / 2 + tramo / 2), alto / 2, -fondo / 2), Vector3(tramo, alto, g), mat_pared, c)
	caja(Vector3(pa / 2 + tramo / 2, alto / 2, -fondo / 2), Vector3(tramo, alto, g), mat_pared, c)
	caja(Vector3(0, (alto + ph) / 2, -fondo / 2), Vector3(pa, alto - ph, g), mat_pared, c)
	caja(Vector3(0, alto + 0.15, 0), Vector3(ancho + 0.4, 0.3, fondo + 0.4), M.techo, c)
	caja(Vector3(0, 0.04, 0), Vector3(ancho - 0.2, 0.04, fondo - 0.2), M.suelo_int, c, false)
	# Ventanas tapiadas con tablas.
	for s in [-1, 1]:
		var vx: float = s * ancho / 3.5
		caja(Vector3(vx, 1.6, -fondo / 2 - 0.17), Vector3(1.4, 1.1, 0.04), M.ventana_osc, c, false)
		for k in 3:
			caja(Vector3(vx, 1.25 + k * 0.35, -fondo / 2 - 0.2), Vector3(1.6, 0.14, 0.04), M.madera, c, false, rng.randf_range(-0.3, 0.3))
	luz(Vector3(0, alto - 0.6, 0), Color(1.0, 0.8, 0.55), 1.4, maxf(ancho, fondo) * 0.8, c, rng.randf() < 0.5)
	if texto != "":
		letrero(texto, Vector3(0, ph + (alto - ph) / 2, -fondo / 2 - 0.2), PI, color_texto, c)
	return c


func edificio_solido(centro: Vector3, ancho: float, fondo: float, alto: float, mat: Material) -> void:
	fachadas.append([centro, ancho, fondo, alto])
	caja(centro + Vector3(0, alto / 2, 0), Vector3(ancho, alto, fondo), mat)
	caja(centro + Vector3(0, alto + 0.25, 0), Vector3(ancho + 0.3, 0.5, fondo + 0.3), M.techo, null, false)
	# Comercio en la planta baja.
	if _cc != null and rng.randf() < 0.6:
		_cc.cartel(_cc.siguiente_tienda(), centro + Vector3(0, 3.0, -fondo / 2 - 0.06), PI)
	# Ventanas: algunas encendidas, la mayoría oscuras.
	var pisos := int(alto / 3.2)
	for cara in 4:
		var largo: float = ancho if cara < 2 else fondo
		var n := int(largo / 3.0)
		for p in pisos:
			for k in n:
				if rng.randf() < 0.45:
					continue
				var u := -largo / 2 + (k + 0.5) * largo / n
				var y := 1.8 + p * 3.2
				var clave := "ventana" if rng.randf() < 0.12 else "ventana_osc"
				var pos: Vector3
				var giro := 0.0
				match cara:
					0:
						pos = Vector3(u, y, -fondo / 2 - 0.03)
					1:
						pos = Vector3(u, y, fondo / 2 + 0.03)
					2:
						pos = Vector3(-ancho / 2 - 0.03, y, u)
						giro = PI / 2
					_:
						pos = Vector3(ancho / 2 + 0.03, y, u)
						giro = PI / 2
				_instancia(clave, Transform3D(Basis(Vector3.UP, giro), centro + pos))


func coche(pos: Vector3, rot_y: float, quemado := false, mat: Material = null) -> Node3D:
	var real := coche_real(pos, rot_y, quemado, "patrulla" if mat == M.blanco else "")
	if real != null:
		return real
	if mat == null:
		mat = M.quemado if quemado else M.coches[rng.randi() % M.coches.size()]
	var c := contenedor(pos, rot_y)
	caja(Vector3(0, 0.75, 0), Vector3(1.9, 0.9, 4.3), mat, c)
	caja(Vector3(0, 1.45, -0.2), Vector3(1.7, 0.6, 2.2), M.ventana_osc if not quemado else M.quemado, c, false)
	for x in [-0.85, 0.85]:
		for z in [-1.4, 1.4]:
			_instancia("rueda", c.global_transform * Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x, 0.38, z)))
	if not quemado:
		caja(Vector3(0.6, 0.8, -2.16), Vector3(0.35, 0.15, 0.02), M.blanco_luz, c, false)
		caja(Vector3(-0.6, 0.8, -2.16), Vector3(0.35, 0.15, 0.02), M.blanco_luz, c, false)
	else:
		fuego(pos + Vector3(0, 1.4, 0), 1.0)
	return c


## Árbol seco y retorcido: ramas que se bifurcan, dibujadas con un MultiMesh compartido.
func arbol(pos: Vector3, _muerto := true) -> void:
	var grosor := rng.randf_range(0.18, 0.28)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = grosor
	sh.height = 3.0
	cs.shape = sh
	sb.add_child(cs)
	nav.add_child(sb)
	sb.global_position = pos + Vector3(0, 1.5, 0)
	_marcar(sb.global_transform, Vector3(grosor * 2, 3.0, grosor * 2))
	var inclinacion := Vector3(rng.randf_range(-0.15, 0.15), 1, rng.randf_range(-0.15, 0.15)).normalized()
	_rama(pos, inclinacion, rng.randf_range(3.0, 4.2), grosor, 3)


func _rama(origen: Vector3, dir: Vector3, largo: float, radio: float, nivel: int) -> void:
	var b := Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(radio, largo, radio))
	_instancia("rama", Transform3D(b, origen + dir * largo * 0.5))
	if nivel <= 0:
		return
	var fin := origen + dir * largo * 0.97
	var hijos := 2 + (1 if rng.randf() < 0.5 else 0)
	for k in hijos:
		var lateral := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.1, 0.5), rng.randf_range(-1, 1))
		var nd := (dir + lateral * rng.randf_range(0.6, 1.1)).normalized()
		_rama(fin, nd, largo * rng.randf_range(0.55, 0.75), radio * 0.6, nivel - 1)


func barrera(pos: Vector3, rot_y: float) -> void:
	solido(pos + Vector3(0, 0.55, 0), Vector3(3.1, 1.1, 0.5), rot_y)
	var dir := Vector3(cos(rot_y), 0, -sin(rot_y))
	for k in [-0.78, 0.78]:
		poner("concrete_road_barrier_02", pos + dir * k, rot_y + rng.randf_range(-0.05, 0.05))


func sacos(pos: Vector3, rot_y: float) -> void:
	caja(pos + Vector3(0, 0.5, 0), Vector3(3.0, 1.0, 0.8), M.arena, null, true, rot_y)


# --- Partes de la ciudad -----------------------------------------------------

func _suelo_y_calles() -> void:
	var lado := MITAD * 2 + 30
	# El suelo se parte en dos para dejar el cauce del Guaire (z 50..60).
	var norte_z := -lado / 2
	caja(Vector3(0, -0.5, (norte_z + CANAL_Z - 5) / 2), Vector3(lado, 1.0, CANAL_Z - 5 - norte_z), M.asfalto)
	caja(Vector3(0, -0.5, (CANAL_Z + 5 + lado / 2) / 2), Vector3(lado, 1.0, lado / 2 - CANAL_Z - 5), M.asfalto)
	# Las manzanas son placas de acera; lo que queda entre ellas es asfalto (las calles).
	for i in 4:
		for j in 4:
			var bx: Vector2 = BANDAS[i]
			var bz: Vector2 = BANDAS[j]
			var cx := (bx.x + bx.y) / 2
			var cz := (bz.x + bz.y) / 2
			var mat: Material = M.acera
			if Vector2i(i, j) in [Vector2i(2, 1)]:
				mat = M.cesped
			caja(Vector3(cx, 0.02, cz), Vector3(bx.y - bx.x, 0.04, bz.y - bz.x), mat, self, false)
	# Rayas discontinuas en el centro de las calles.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var raya := BoxMesh.new()
	raya.size = Vector3(0.18, 0.02, 2.5)
	mm.mesh = raya
	var trans: Array[Transform3D] = []
	for c in CALLES:
		var z := -MITAD
		while z < MITAD:
			var cerca := false
			for c2 in CALLES:
				if absf(z - c2) < 7.0:
					cerca = true
			if not cerca:
				trans.append(Transform3D(Basis(), Vector3(c, 0.015, z)))
				if c != CANAL_Z:
					trans.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(z, 0.015, c)))
			z += 6.0
	mm.instance_count = trans.size()
	for i in trans.size():
		mm.set_instance_transform(i, trans[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = M.raya
	add_child(mmi)


func _perimetro() -> void:
	var L := MITAD + 3
	var h := 5.0
	caja(Vector3(0, h / 2, -L), Vector3(L * 2 + 1, h, 1.0), M.hormigon)
	caja(Vector3(0, h / 2, L), Vector3(L * 2 + 1, h, 1.0), M.hormigon)
	caja(Vector3(-L, h / 2, 0), Vector3(1.0, h, L * 2 + 1), M.hormigon)
	caja(Vector3(L, h / 2, 0), Vector3(1.0, h, L * 2 + 1), M.hormigon)
	# Contenedores y barricadas al final de cada calle.
	for c in CALLES:
		for s in [-1.0, 1.0]:
			var fin: float = s * (MITAD + 1.0)
			caja(Vector3(c, 1.3, fin), Vector3(9.0, 2.6, 2.4), M.chapa)
			caja(Vector3(fin, 1.3, c), Vector3(2.4, 2.6, 9.0), M.chapa)
			letrero("ZONA EN CUARENTENA", Vector3(c, 3.4, fin - s * 1.25), PI if s > 0 else 0.0, Color(1, 0.3, 0.2), null, 64)
			letrero("ZONA EN CUARENTENA", Vector3(fin - s * 1.25, 3.4, c), -PI / 2 if s > 0 else PI / 2, Color(1, 0.3, 0.2), null, 64)


func _casa_refugio() -> void:
	var centro := Vector3(-27.5, 0, 14)
	edificio_hueco(centro, 10, 8, 3.2, "norte", M.ladrillo, "REFUGIO", Color(0.9, 0.85, 0.6))
	caja(Vector3(-25.0, 0.4, 16.5), Vector3(1.6, 0.8, 0.9), M.madera)     # mesa
	solido(Vector3(-31.0, 0.3, 16.0), Vector3(1.0, 0.6, 2.1))             # cama (modelo en utileria.gd)
	caja(Vector3(-23.6, 1.0, 17.4), Vector3(0.6, 2.0, 0.6), M.madera)     # armario
	locs.casa = Vector3(-27.5, 0.1, 15.5)
	locs.pistola = Vector3(-25.0, 1.0, 16.5)
	locs.calle = Vector3(-27.5, 0, 1.5)
	# Barricada improvisada frente a la puerta.
	sacos(Vector3(-32.5, 0, 8.0), 0.2)
	coche(Vector3(-20.0, 0, 7.5), PI / 2 + 0.2)
	edificio_solido(Vector3(-40, 0, 38), 14, 16, 9, M.colores[0])
	edificio_solido(Vector3(-16, 0, 38), 15, 14, 13, M.colores[3])
	arbol(Vector3(-44, 0, 16), true)
	arbol(Vector3(-12, 0, 18))


func _comisaria() -> void:
	edificio_hueco(Vector3(-27.5, 0, -24), 18, 12, 4.5, "sur", M.colores[3], "POLICÍA NACIONAL", Color(0.4, 0.6, 1.0))
	caja(Vector3(-22.5, 0.4, -27.0), Vector3(1.8, 0.8, 0.9), M.metal)     # mesa del armero
	solido(Vector3(-21.0, 1.1, -29.4), Vector3(3.0, 2.2, 0.6))            # taquillas (modelo en utileria.gd)
	caja(Vector3(-32.0, 0.5, -26.0), Vector3(3.0, 1.0, 1.0), M.madera)    # mostrador
	locs.comisaria = Vector3(-27.5, 0, -15)
	locs.escopeta = Vector3(-22.5, 1.0, -27.0)
	locs.expediente = Vector3(-32.0, 1.2, -26.0)
	for x in [-34.0, -21.0]:
		var c := coche(Vector3(x, 0, -11), 0.15 if x < -25 else -0.2, false, M.blanco)
		var r := luz(Vector3(-0.4, 1.9, -0.2), Color(1, 0.1, 0.05), 0.0, 10.0, c)
		var a := luz(Vector3(0.4, 1.9, -0.2), Color(0.1, 0.3, 1.0), 0.0, 10.0, c)
		caja(Vector3(-0.4, 1.8, -0.2), Vector3(0.4, 0.15, 0.25), M.rojo_luz, c, false)
		caja(Vector3(0.4, 1.8, -0.2), Vector3(0.4, 0.15, 0.25), M.azul_luz, c, false)
		sirenas.append([r, a])
	barrera(Vector3(-27.5, 0, -8.0), 0.0)
	edificio_solido(Vector3(-42, 0, -42), 12, 12, 11, M.colores[1])
	edificio_solido(Vector3(-12, 0, -43), 12, 10, 7, M.colores[2])


func _hospital() -> void:
	# Paredes blancas limpias: solo lleva dos semanas abandonado.
	var c := edificio_hueco(Vector3(80, 0, -27.5), 20, 16, 6.0, "oeste", _mat(Color(0.88, 0.88, 0.84), 0.85), "HOSPITAL UNIVERSITARIO", Color(1, 0.25, 0.2))
	# Cruz roja luminosa sobre la entrada.
	caja(Vector3(0, 5.2, -8.25), Vector3(1.6, 0.4, 0.1), M.rojo_luz, c, false)
	caja(Vector3(0, 5.2, -8.25), Vector3(0.4, 1.6, 0.1), M.rojo_luz, c, false)
	for k in 4:
		solido(Vector3(84.5, 0.35, -35.0 + k * 3.2), Vector3(2.0, 0.7, 1.0))   # camas (modelo en utileria.gd)
	caja(Vector3(87.2, 1.0, -21.0), Vector3(0.8, 2.0, 3.0), M.metal)                  # estantería
	poner("wheelchair_01", Vector3(80.5, 0, -24.0), 2.4)
	poner("WetFloorSign_01", Vector3(73.5, 0, -26.0), 0.5, 1.2)
	poner("medical_box", Vector3(86.6, 2.0, -22.2), 0.3)
	locs.hospital = Vector3(69, 0, -27.5)
	locs.suministros = [Vector3(86.6, 2.2, -21.0), Vector3(84.5, 1.0, -31.8), Vector3(66.5, 0.6, -45.5)]
	# Ambulancia abandonada.
	var ra := luz(Vector3(66.3, 2.9, -44.0), Color(1, 0.2, 0.1), 0.0, 9.0)   # sirena de la ambulancia
	sirenas.append([ra, ra])
	edificio_solido(Vector3(92, 0, -10), 12, 8, 8, M.colores[5])
	coche(Vector3(64, 0, -14), 0.3, true)


func _plaza() -> void:
	var cen := Vector3(27.5, 0, 27.5)
	caja(cen + Vector3(0, 0.03, 0), Vector3(44, 0.04, 44), M.plaza, self, false)
	cilindro(cen + Vector3(0, 0.4, 0), 4.0, 0.8, M.hormigon)
	cilindro(cen + Vector3(0, 0.78, 0), 3.6, 0.1, M.agua, self, false)
	caja(cen + Vector3(0, 1.6, 0), Vector3(1.2, 2.4, 1.2), M.hormigon)
	var estatua := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 2.0
	estatua.mesh = cap
	estatua.material_override = M.metal
	estatua.position = cen + Vector3(0, 3.8, 0)
	add_child(estatua)
	for k in 8:
		var a := k * TAU / 8
		arbol(cen + Vector3(cos(a), 0, sin(a)) * 14.0, k % 3 == 0)
	for k in 4:
		var a := k * TAU / 4 + PI / 4
		var pb := cen + Vector3(cos(a), 0, sin(a)) * 8.0
		solido(pb + Vector3(0, 0.45, 0), Vector3(1.7, 0.9, 0.7), -a + PI / 2)
		poner("painted_wooden_bench", pb, -a + PI / 2 + PI, 1.45)
	# Autobús volcado y coches quemados.
	caja(cen + Vector3(-12, 1.4, 13), Vector3(11, 2.8, 2.6), _pbr("chapa", 0.4, Color(0.9, 0.7, 0.2)), null, true, 0.4)
	coche(cen + Vector3(13, 0, -12), 1.2, true)
	coche(cen + Vector3(-15, 0, -14), 0.5, true)
	fuego(cen + Vector3(5, 0.3, 10), 0.8)
	letrero("PLAZA VENEZUELA", cen + Vector3(0, 6.0, 0), PI / 4, Color(0.9, 0.85, 0.7), null, 128)
	locs.plaza = cen


func _gasolinera() -> void:
	var cen := Vector3(76, 0, 76)
	for x in [-6.0, 6.0]:
		for z in [-4.0, 4.0]:
			caja(cen + Vector3(x, 2.5, z), Vector3(0.4, 5.0, 0.4), M.blanco)
	caja(cen + Vector3(0, 5.2, 0), Vector3(16, 0.5, 11), M.blanco)
	caja(cen + Vector3(0, 4.9, -5.5), Vector3(16, 0.4, 0.1), _emis(Color(0.1, 0.8, 0.3), 1.5), null, false)
	for x in [-3.0, 3.0]:
		caja(cen + Vector3(x, 0.8, 0), Vector3(0.8, 1.6, 0.6), M.coches[0])
		poner("propane_tank", cen + Vector3(x + 0.7, 0, 0.5), rng.randf() * TAU)
	luz(cen + Vector3(0, 4.5, 0), Color(0.85, 1.0, 0.9), 2.0, 16.0, null, true)
	letrero("ESTACIÓN DE SERVICIO", cen + Vector3(0, 6.2, -5.6), PI, Color(0.3, 1.0, 0.5), null, 110)
	edificio_hueco(Vector3(90, 0, 92), 10, 8, 3.5, "norte", M.colores[5], "TIENDA", Color(1, 0.8, 0.4))
	caja(Vector3(93.5, 0.6, 94.5), Vector3(2.5, 1.2, 0.6), M.metal)   # estantes
	caja(Vector3(86.5, 0.6, 94.5), Vector3(2.5, 1.2, 0.6), M.metal)
	locs.gasolinera = Vector3(84, 0, 84)
	locs.bidon = Vector3(90, 0.5, 94.0)
	locs.insulina = Vector3(86.5, 1.4, 94.5)
	coche(cen + Vector3(-3, 0, 2.5), 0.0)
	coche(cen + Vector3(14, 0, -10), 1.9, true)
	edificio_solido(Vector3(68, 0, 93), 12, 10, 6, M.colores[2])


func _torre_radio() -> void:
	# Valla del recinto con portón al este.
	var verja: Material = M.metal
	var a := -98.0
	var b := -62.0
	caja(Vector3((a + b) / 2, 1.25, a), Vector3(b - a, 2.5, 0.15), verja)
	caja(Vector3((a + b) / 2, 1.25, b), Vector3(b - a, 2.5, 0.15), verja)
	caja(Vector3(a, 1.25, (a + b) / 2), Vector3(0.15, 2.5, b - a), verja)
	caja(Vector3(b, 1.25, (a + (-83.0)) / 2), Vector3(0.15, 2.5, -83.0 - a), verja)
	caja(Vector3(b, 1.25, ((-76.0) + b) / 2), Vector3(0.15, 2.5, b - (-76.0)), verja)
	sacos(Vector3(-59.5, 0, -85.5), PI / 2)
	sacos(Vector3(-59.5, 0, -73.5), PI / 2)
	# La torre.
	var t := Vector3(-86, 0, -88)
	var h := 32.0
	for x in [-1.5, 1.5]:
		for z in [-1.5, 1.5]:
			caja(t + Vector3(x, h / 2, z), Vector3(0.3, h, 0.3), M.metal)
	var y := 2.0
	while y < h:
		caja(t + Vector3(0, y, -1.5), Vector3(3.2, 0.12, 0.12), M.metal, null, false)
		caja(t + Vector3(0, y, 1.5), Vector3(3.2, 0.12, 0.12), M.metal, null, false)
		caja(t + Vector3(-1.5, y, 0), Vector3(0.12, 0.12, 3.2), M.metal, null, false)
		caja(t + Vector3(1.5, y, 0), Vector3(0.12, 0.12, 3.2), M.metal, null, false)
		y += 3.0
	var baliza := esfera(t + Vector3(0, h + 0.4, 0), 0.4, M.rojo_luz, self)
	var lb := luz(t + Vector3(0, h + 0.4, 0), Color(1, 0.1, 0.05), 3.0, 20.0)
	set_meta("baliza", [baliza, lb])
	# Generador y caseta de radio.
	solido(Vector3(-74, 0.65, -86), Vector3(1.9, 1.3, 1.3))
	poner("portable_generator", Vector3(-74, 0, -86), 0.0, 2.3)
	poner("metal_jerrycan", Vector3(-72.4, 0, -86.9), 0.4, 1.3)
	edificio_hueco(Vector3(-86, 0, -70), 6, 5, 3.0, "este", M.militar, "RADIO", Color(0.6, 1.0, 0.6))
	caja(Vector3(-87.8, 0.5, -70), Vector3(0.9, 1.0, 2.4), M.metal)   # consola
	caja(Vector3(-87.8, 1.25, -70.8), Vector3(0.2, 0.3, 0.5), _emis(Color(0.2, 1.0, 0.4), 0.8), null, false)
	poner("vintage_radio_transceiver", Vector3(-87.8, 1.0, -69.8), -PI / 2, 1.3)
	locs.torre = Vector3(-60, 0, -79.5)
	locs.generador = Vector3(-74, 0, -86)
	locs.radio = Vector3(-87.2, 0, -70)
	# Puesto militar con el rifle.
	caja(Vector3(-70, 1.2, -66), Vector3(5.0, 2.4, 4.0), M.militar)
	solido(Vector3(-70, 0.4, -71.5), Vector3(1.4, 0.8, 0.9))
	poner("wooden_military_crate", Vector3(-70, 0, -71.5), 0.0, 1.15)
	poner("wooden_military_crate", Vector3(-70, 0.53, -71.5), 0.05, 1.15)
	for k in 4:
		poner("old_military_crate", Vector3(-76 + k * 2.0, 0, -96.6), rng.randf_range(-0.1, 0.1))
	poner("portable_searchlight", Vector3(-72, 4.05, -78), PI, 2.5)
	for p in [Vector3(-66, 0, -82), Vector3(-65.2, 0, -82.6), Vector3(-90, 0, -64)]:
		poner("Barrel_01", p, rng.randf() * TAU)
	locs.rifle = Vector3(-70, 1.0, -71.5)
	sacos(Vector3(-66, 0, -78), 0.0)
	caja(Vector3(-78, 1.2, -94), Vector3(6.0, 2.4, 2.4), M.militar)    # contenedor
	luz(Vector3(-72, 4.0, -78), Color(0.8, 0.9, 1.0), 2.2, 18.0)
	cilindro(Vector3(-72, 2.0, -78), 0.12, 4.0, M.metal)


func _helipuerto() -> void:
	var cen := Vector3(27.5, 0, -80)
	cilindro(cen + Vector3(0, 0.05, 0), 9.0, 0.1, M.hormigon, self, false)
	var blanco := _emis(Color(0.9, 0.9, 0.85), 0.25)
	caja(cen + Vector3(-1.8, 0.11, 0), Vector3(0.7, 0.02, 5.0), blanco, self, false)
	caja(cen + Vector3(1.8, 0.11, 0), Vector3(0.7, 0.02, 5.0), blanco, self, false)
	caja(cen + Vector3(0, 0.11, 0), Vector3(3.0, 0.02, 0.7), blanco, self, false)
	for k in 12:
		var a := k * TAU / 12
		esfera(cen + Vector3(cos(a) * 9.2, 0.15, sin(a) * 9.2), 0.15, _emis(Color(1, 0.7, 0.2), 4.0), self)
	luz(cen + Vector3(0, 6, 0), Color(1, 0.8, 0.5), 2.0, 22.0)
	for p in [Vector3(14, 0, -70), Vector3(41, 0, -70), Vector3(14, 0, -92), Vector3(41, 0, -92)]:
		var c := contenedor(p, rng.randf() * TAU)
		caja(Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 6.5), M.militar, c)
	for x in [10.0, 22.0, 33.0, 45.0]:
		barrera(Vector3(x, 0, -62), 0.0)
	letrero("BASE AÉREA LA CARLOTA", cen + Vector3(0, 4.0, 10.5), 0.0, Color(1, 0.75, 0.3), null, 80)
	locs.helipuerto = cen


func _parque() -> void:
	var cen := Vector3(27.5, 0, -27.5)
	_avion_estrellado(cen + Vector3(8, 0, -6))
	for i in 18:
		var p := cen + Vector3(rng.randf_range(-19, 19), 0, rng.randf_range(-19, 19))
		if p.distance_to(cen) < 5:
			continue
		arbol(p, rng.randf() < 0.3)
	caja(cen + Vector3(0, 0.5, -16), Vector3(14, 1.0, 1.0), M.hoja)   # setos
	caja(cen + Vector3(0, 0.5, 16), Vector3(14, 1.0, 1.0), M.hoja)
	caja(cen + Vector3(0, 1.6, 0), Vector3(3.0, 0.15, 3.0), M.madera)  # quiosco
	for x in [-1.4, 1.4]:
		for z in [-1.4, 1.4]:
			caja(cen + Vector3(x, 0.8, z), Vector3(0.15, 1.6, 0.15), M.madera)
	letrero("PARQUE LOS CAOBOS", cen + Vector3(0, 2.4, 0), 0.0, Color(0.7, 1.0, 0.6), null, 96)


func _estacionamiento() -> void:
	var cen := Vector3(-27.5, 0, 80)
	for fila in 3:
		for k in 4:   # la otra mitad la ocupa el MacArepa
			if rng.randf() < 0.55:
				continue
			coche(cen + Vector3(-15 + k * 5.0, 0, -12 + fila * 12.0), rng.randf_range(-0.15, 0.15), rng.randf() < 0.12)
	letrero("ESTACIONAMIENTO", cen + Vector3(-8, 3, -19), PI, Color(0.6, 0.8, 1.0))


func _manzana_generica(i: int, j: int) -> void:
	var bx: Vector2 = BANDAS[i]
	var bz: Vector2 = BANDAS[j]
	var w := (bx.y - bx.x) / 2
	var d := (bz.y - bz.x) / 2
	if Vector2i(i, j) == Vector2i(3, 2):
		_planta_quimica(Vector3((bx.x + bx.y) / 2, 0, (bz.x + bz.y) / 2))
		return
	var lotes := 0
	for a in 2:
		for b in 2:
			var cen := Vector3(bx.x + w * (a + 0.5), 0, bz.x + d * (b + 0.5))
			var r := rng.randf()
			# Fachada hacia la calle más cercana.
			var hacia := Vector3(signf(a - 0.5), 0, 0) if rng.randf() < 0.5 else Vector3(0, 0, signf(b - 0.5))
			var giro := atan2(hacia.x, hacia.z)
			lotes += 1
			if Vector2i(i, j) == Vector2i(0, 3) and a == 1 and b == 0:
				edificio_modelo("res://assets/lugares/casa_embrujada.glb", cen, w * 0.85, d * 0.85, 16, giro)
				continue
			if r < 0.75 and rng.randf() < 0.6:
				var opciones := ["edificio_realista", "edificio_apartamentos", "edificio_escaneado"]
				var nombre: String = opciones[rng.randi() % opciones.size()]
				edificio_modelo("res://assets/lugares/%s.glb" % nombre, cen, w * 0.82, d * 0.82, 24, giro)
				continue
			if r < 0.75:
				var ancho := rng.randf_range(w * 0.55, w * 0.8)
				var fondo := rng.randf_range(d * 0.55, d * 0.8)
				var alto := rng.randf_range(5.0, 22.0)
				edificio_solido(cen, ancho, fondo, alto, M.colores[rng.randi() % M.colores.size()])
			else:
				caja(cen + Vector3(0, 0.03, 0), Vector3(w * 0.8, 0.04, d * 0.8), M.tierra, self, false)
				coche(cen + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), rng.randf() * TAU, rng.randf() < 0.5)
				arbol(cen + Vector3(4, 0, -4), true)


func _farolas() -> void:
	for c in CALLES:
		var z := -MITAD + 8
		var lado := 1.0
		while z < MITAD - 5:
			var cerca := false
			for c2 in CALLES:
				if absf(z - c2) < 8.0:
					cerca = true
			if not cerca:
				_farola(Vector3(c + 5.6 * lado, 0, z))
				_farola(Vector3(z, 0, c + 5.6 * lado))
			lado = -lado
			z += 22.0


func _farola(pos: Vector3) -> void:
	solido(pos + Vector3(0, 2.7, 0), Vector3(0.3, 5.4, 0.3))
	poner("street_lamp_01", pos, rng.randf() * TAU, 1.4)
	var r := rng.randf()
	if r < 0.35:
		return   # farola rota (también aligera la tarjeta: menos luces)
	esfera(pos + Vector3(0, 5.05, 0), 0.1, M.blanco_luz, self)
	# Cono de luz hacia abajo: con niebla volumétrica se ve el haz.
	var f := SpotLight3D.new()
	f.light_color = Color(1.0, 0.72, 0.42)
	f.light_energy = 5.0
	f.spot_range = 12.0
	f.spot_angle = 58.0
	f.spot_attenuation = 0.7
	f.light_volumetric_fog_energy = 2.5
	f.light_specular = 0.8
	f.position = pos + Vector3(0, 5.4, 0)
	f.rotation.x = -PI / 2
	add_child(f)
	if r < 0.4:
		parpadeos.append([f, 5.0, rng.randf_range(6.0, 14.0)])


func _escombros_calle() -> void:
	for k in 22:
		var c: float = CALLES[rng.randi() % 3]
		var t := rng.randf_range(-92, 92)
		var vertical := rng.randf() < 0.5
		if c == CANAL_Z:
			vertical = true
		var lado := rng.randf_range(-3.2, 3.2)
		var p := Vector3(c + lado, 0, t) if vertical else Vector3(t, 0, c + lado)
		var cerca := false
		for c2 in CALLES:
			if absf(t - c2) < 7.0:
				cerca = true
		if cerca:
			continue
		var rot := (0.0 if vertical else PI / 2) + rng.randf_range(-0.6, 0.6)
		if rng.randf() < 0.7:
			coche(p, rot, rng.randf() < 0.25)
		else:
			barrera(p, rot)


func _calcular_puntos_libres() -> void:
	var x := -96.0
	while x <= 96.0:
		var z := -96.0
		while z <= 96.0:
			var pt := Vector2(x, z)
			var libre := true
			for r in ocupado:
				if r.has_point(pt):
					libre = false
					break
			if libre:
				puntos_libres.append(Vector3(x, 0.1, z))
			z += 4.0
		x += 4.0


func _objetos_sueltos() -> void:
	var lista := puntos_libres.duplicate()
	for k in 26:
		var p: Vector3 = lista[rng.randi() % lista.size()]
		crear_pickup("municion", "", p + Vector3(0, 0.3, 0))
	for k in 9:
		var p: Vector3 = lista[rng.randi() % lista.size()]
		crear_pickup("botiquin", "", p + Vector3(0, 0.3, 0))


func _hornear() -> void:
	if Game.nav_cache.has(nivel):
		nav.navigation_mesh = Game.nav_cache[nivel]
		await get_tree().process_frame
		return
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.25   # con 0.5 las puertas de 1 m quedaban cerradas para el GPS y los zombis
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.navigation_mesh = nm
	nav.bake_navigation_mesh(true)
	await nav.bake_finished
	Game.nav_cache[nivel] = nm


# --- API para la partida -----------------------------------------------------

## Carro o moto con poca gasolina que se puede manejar.
func vehiculo_conducible(modelo: String, pos: Vector3, rot_y: float, gasolina := 25.0) -> Node3D:
	var v: Node3D = preload("res://scripts/vehiculo.gd").new()
	v.modelo = modelo
	v.moto = modelo in ["moto", "siam_spirit"]
	v.largo = VEHICULOS.get(modelo, [4.5])[0]
	v.vel_max = 18.0 if v.moto else 15.0
	v.combustible = gasolina
	objetos.add_child(v)
	v.global_position = pos + Vector3(0, 0.3, 0)
	v.rotation.y = rot_y
	return v


func crear_pickup(tipo: String, id: String, pos: Vector3, texto := "") -> Node3D:
	var p := PickupScript.new()
	p.tipo = tipo
	p.id = id
	p.texto = texto
	objetos.add_child(p)
	p.global_position = pos
	return p


func crear_zombi(pos: Vector3, tipo := "normal", alertado := false, modelo := "") -> Node3D:
	var mapa := get_world_3d().navigation_map
	var p := NavigationServer3D.map_get_closest_point(mapa, pos)
	if p == Vector3.ZERO or absf(p.y - pos.y) > 1.0:
		p = pos
	var z := ZombieScript.new()
	z.tipo = tipo
	z.modelo_preferido = modelo
	Red.registrar_zombi(z)
	zombis.add_child(z)
	z.global_position = p + Vector3(0, 0.1, 0)
	z.rotation.y = rng.randf() * TAU
	if alertado:
		z.alertar()
	return z


func numero_zombis() -> int:
	var n := 0
	for z in zombis.get_children():
		if z.is_in_group("zombis") and not z.muerto:
			n += 1
	return n


## Punto libre a cierta distancia del jugador y, si es posible, fuera de su vista.
func punto_aparicion(centro: Vector3, dmin: float, dmax: float, evitar_vista := true) -> Vector3:
	if _real != null:
		return _real.punto_aparicion(centro, dmin, dmax, evitar_vista)
	var jugador := Game.player
	var mejor := Vector3.INF
	for intento in 30:
		var p: Vector3 = puntos_libres[rng.randi() % puntos_libres.size()]
		var d := Vector2(p.x - centro.x, p.z - centro.z).length()
		if d < dmin or d > dmax:
			continue
		if jugador != null:
			var dj := p.distance_to(jugador.global_position)
			if dj < 14.0:
				continue
			if evitar_vista and dj < 45.0 and jugador.ve_punto(p + Vector3(0, 1.2, 0)):
				mejor = p
				continue
		return p
	if mejor != Vector3.INF:
		return mejor
	# Último recurso: un punto en anillo alrededor del centro.
	var a := rng.randf() * TAU
	return centro + Vector3(cos(a), 0, sin(a)) * dmax


var _t_lejano := 15.0


## Cada tanto suena algo a lo lejos: una sirena, un grito, zombis comiendo. La ciudad no está en silencio.
func _sonido_lejano(delta: float) -> void:
	_t_lejano -= delta
	if _t_lejano > 0.0 or Game.player == null or nivel == "angostura":
		return
	_t_lejano = rng.randf_range(16.0, 38.0)
	var opciones := ["grito_lejano", "comiendo", "gruñido0"]
	if nivel == "caracas":
		opciones.append("sirena")
	var cual: String = opciones[rng.randi() % opciones.size()]
	var a := rng.randf() * TAU
	var lejos := Game.player.global_position + Vector3(cos(a), 0.5, sin(a)) * rng.randf_range(35.0, 70.0)
	Sfx.play_at(cual, lejos, -2.0 if cual != "sirena" else -8.0, rng.randf_range(0.85, 1.05), 140.0)


func _process(delta: float) -> void:
	_t += delta
	_sonido_lejano(delta)
	if _real != null and Game.player != null:
		_real.seguir(Game.player.global_position)
	for i in range(parpadeos.size() - 1, -1, -1):
		if not is_instance_valid(parpadeos[i][0]):
			parpadeos.remove_at(i)   # fuegos que se apagaron (molotov)
	for p in parpadeos:
		var l: Light3D = p[0]
		var base: float = p[1]
		var v: float = p[2]
		var n := sin(_t * v) * sin(_t * v * 2.3 + 1.0)
		l.light_energy = base * (0.55 + 0.45 * n) if n > -0.8 else 0.0
	var fase := int(_t * 4.0) % 2
	for s in sirenas:
		s[0].light_energy = 3.0 if fase == 0 else 0.0
		if s[1] != s[0]:
			s[1].light_energy = 3.0 if fase == 1 else 0.0
	_rayos(delta)
	if has_meta("baliza"):
		var bl: Array = get_meta("baliza")
		var on := fmod(_t, 1.5) < 0.3
		bl[0].visible = on
		bl[1].light_energy = 3.0 if on else 0.0


## Relámpagos ocasionales con trueno retardado.
func _rayos(delta: float) -> void:
	return   # noche seca: sin lluvia no hay truenos
	_t_rayo -= delta
	if _t_rayo > 0.0:
		return
	_t_rayo = rng.randf_range(18.0, 40.0)
	var base := _luna.light_energy
	var tw := create_tween()
	for k in 2 + rng.randi() % 2:
		tw.tween_property(_luna, "light_energy", rng.randf_range(2.5, 4.5), 0.04)
		tw.tween_property(_luna, "light_energy", base, rng.randf_range(0.06, 0.15))
		tw.tween_interval(rng.randf_range(0.05, 0.2))
	var demora := rng.randf_range(0.6, 2.5)
	get_tree().create_timer(demora).timeout.connect(func(): Sfx.play("trueno", -2.0, rng.randf_range(0.8, 1.1)))


# --- Modelos realistas (Poly Haven) ----------------------------------------------

## Coloca un modelo solo visual (sin colisión).
## Como poner(), pero escalado para que mida 'alto' metros (para modelos que vienen en otra escala).
func poner_alto(nombre: String, pos: Vector3, rot_y: float, alto: float) -> Node3D:
	var a := Game.aabb_de(Game.modelo(nombre))
	return poner(nombre, pos, rot_y, alto / maxf(a.size.y, 0.01))


func poner(nombre: String, pos: Vector3, rot_y := 0.0, esc := 1.0, padre: Node = null) -> Node3D:
	var n := Game.modelo(nombre)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		_lejania(mi, 55.0 if esc * Game.aabb_de(n).size.y < 3.0 else 120.0)
	(padre if padre != null else self).add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * esc
	if nombre in EXPLOSIVOS:
		hacer_explosivo(n, EXPLOSIVOS[nombre])
	return n


## Modelos que revientan a tiros: [vida, radio de la explosión, fuerza].
const EXPLOSIVOS := {
	"Barrel_01": [70.0, 6.0, 1.0], "barrel_03": [70.0, 6.0, 1.0],
	"propane_tank": [45.0, 5.0, 0.8], "metal_jerrycan": [35.0, 4.0, 0.6],
}


## Le pone a un modelo ya colocado un cuerpo que recibe los tiros y revienta.
func hacer_explosivo(n: Node3D, datos: Array) -> void:
	var a := Game.aabb_de(n)
	var e: StaticBody3D = preload("res://scripts/explosivo.gd").new()
	e.modelo = n
	e.vida = datos[0]
	e.radio = datos[1]
	e.fuerza = datos[2]
	e.add_to_group("explosivos")
	var cs := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = maxf(a.size.x, a.size.z) * n.scale.x * 0.5 + 0.05
	cil.height = a.size.y * n.scale.y + 0.05
	cs.shape = cil
	cs.position.y = cil.height / 2
	e.add_child(cs)
	add_child(e)
	e.global_position = Vector3(n.global_position.x, n.global_position.y + a.position.y * n.scale.y, n.global_position.z)


## Colisión invisible (caja) que también cuenta para la navegación de los zombis.
func solido(pos: Vector3, tam: Vector3, rot_y := 0.0) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = tam
	cs.shape = sh
	sb.add_child(cs)
	nav.add_child(sb)
	sb.position = pos
	sb.rotation.y = rot_y
	if tam.y > 0.4:
		_marcar(sb.global_transform, tam)


func _libre(p: Vector3, margen: float) -> bool:
	var r := Rect2(p.x - margen, p.z - margen, margen * 2, margen * 2)
	for o in ocupado:
		if o.intersects(r):
			return false
	return true


## Basura, hidrantes, barriles, cajas y alcantarillas repartidos por las aceras y calles.
func _mobiliario() -> void:
	# [modelo, peso, escala, colisión (tamaño) o ZERO]
	var tipos := [
		["trashbag", 4.0, 1.2, Vector3.ZERO], ["metal_trash_can", 2.0, 1.0, Vector3(1.85, 0.95, 0.6)],
		["fire_hydrant", 1.5, 1.0, Vector3.ZERO], ["old_tyre", 1.0, 1.0, Vector3.ZERO],
		["Barrel_01", 1.5, 1.1, Vector3.ZERO], ["barrel_03", 1.0, 1.0, Vector3.ZERO],
		["cardboard_box_01", 2.0, 1.3, Vector3.ZERO], ["utility_box_01", 1.0, 1.0, Vector3(0.55, 1.1, 0.45)],
		["exterior_aircon_unit", 0.6, 1.0, Vector3.ZERO],
	]
	var total := 0.0
	for t in tipos:
		total += t[1]
	for c in CALLES:
		for lado in [-1.0, 1.0]:
			for orient in 2:
				var t := -96.0
				while t < 95.0:
					t += rng.randf_range(4.0, 10.0)
					var cruce := false
					for c2 in CALLES:
						if absf(t - c2) < 8.0:
							cruce = true
					if cruce:
						continue
					var off: float = c + lado * rng.randf_range(6.3, 7.3)
					var p := Vector3(off, 0, t) if orient == 0 else Vector3(t, 0, off)
					if not _libre(p, 0.9):
						continue
					var r := rng.randf() * total
					var tipo: Array = tipos[0]
					for cand in tipos:
						r -= cand[1]
						if r <= 0.0:
							tipo = cand
							break
					var giro := rng.randf() * TAU
					if tipo[0] == "metal_trash_can":
						giro = (PI / 2 if orient == 0 else 0.0) + rng.randf_range(-0.2, 0.2)
					if tipo[3] != Vector3.ZERO:
						solido(p + Vector3(0, tipo[3].y / 2, 0), tipo[3], giro)
					poner(tipo[0], p, giro, tipo[2])
					if tipo[0] == "trashbag":
						for k in rng.randi_range(1, 3):
							poner("trashbag", p + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)), rng.randf() * TAU, rng.randf_range(0.9, 1.3))
			# Alcantarillas en la calzada.
			var z := -90.0
			while z < 90.0:
				z += rng.randf_range(18.0, 30.0)
				var m := Vector3(c + lado * 2.5, 0.0, z)
				poner("water_manhole_cover", m, rng.randf() * TAU, 1.2)
	# Troncos caídos en el parque y coches tapados en el aparcamiento.
	for k in 4:
		poner("dead_tree_trunk_02", Vector3(rng.randf_range(10, 45), 0.3, rng.randf_range(-45, -10)), rng.randf() * TAU, 1.3)
	for k in 3:
		var p := Vector3(-45 + k * 12.0, 0, 97.0)
		if _libre(p, 1.5):
			solido(p + Vector3(0, 0.7, 0), Vector3(1.8, 1.4, 4.4))
			poner("covered_car", p, rng.randf_range(-0.1, 0.1))



## Coloca un edificio importado ajustado a un solar, con colisión de caja.
func edificio_modelo(ruta: String, centro: Vector3, ancho: float, fondo: float, alto_max: float, rot_y := 0.0) -> Node3D:
	var n := Game.modelo(ruta)
	var a := Game.aabb_de(n)
	if a.size.x < 0.001:
		n.free()
		return null
	var girado := absf(sin(rot_y)) > 0.5
	var sx := a.size.z if girado else a.size.x
	var sz := a.size.x if girado else a.size.z
	var esc := minf(minf(ancho / sx, fondo / sz), alto_max / a.size.y)
	add_child(n)
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * esc
	var c := a.get_center()
	var desplaz := Basis(Vector3.UP, rot_y) * Vector3(c.x, 0, c.z) * esc
	n.position = Vector3(centro.x - desplaz.x, -a.position.y * esc, centro.z - desplaz.z)
	solido(Vector3(centro.x, a.size.y * esc / 2, centro.z), Vector3(sx * esc, a.size.y * esc, sz * esc))
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_lejania(mi, 160.0)
	return n



# --- Vehículos reales (Sketchfab, simplificados con gltfpack) ------------------------

## Largo real en metros de cada vehículo y lo frecuente que es en la calle.
const VEHICULOS := {
	"corolla_2005": [4.5, 0.0], "corolla_2020": [4.6, 2.0], "corolla_ke80": [4.2, 3.0], "corolla_ae92": [4.3, 2.0],
	"hilux_2016": [5.3, 0.0], "hilux_revo": [5.3, 0.0], "hilux_2022": [5.3, 2.0],
	"land_cruiser_100": [4.9, 2.0], "land_cruiser_76": [5.0, 1.5], "land_cruiser_fj40": [3.9, 1.5],
	"land_cruiser_machito": [4.7, 2.0], "chevrolet_spark": [3.6, 2.5], "fiat_uno": [3.7, 2.5],
	"minibus_peugeot": [5.0, 1.8], "minibus": [6.2, 1.8], "moto": [2.1, 0.0], "siam_spirit": [2.1, 0.0],
}
var _aabb_vehiculo := {}


## Coche abandonado con modelo real. tipo "patrulla" = coche de policía blanco.
func coche_real(pos: Vector3, rot_y: float, quemado: bool, tipo := "") -> Node3D:
	if "--sin-coches" in OS.get_cmdline_user_args():
		return null
	var nombre := ""
	if tipo == "patrulla":
		nombre = "land_cruiser_100"
	else:
		var total := 0.0
		for k in VEHICULOS:
			total += VEHICULOS[k][1]
		var r := rng.randf() * total
		for k in VEHICULOS:
			r -= VEHICULOS[k][1]
			if r <= 0.0:
				nombre = k
				break
	var c := contenedor(pos, rot_y)
	if _vehiculo(nombre, c, quemado) == null:
		c.queue_free()
		return null
	if nombre.begins_with("minibus") and not quemado and nivel == "caracas":
		# Camionetica con su ruta en el parabrisas y en el costado.
		var rutas := ["PETARE - CHACAÍTO", "CATIA - LA HOYADA", "PARQUE CENTRAL - EL VALLE", "ANTÍMANO - SILENCIO"]
		if nivel == "maracay":
			# Las camioneticas en la base son de los que llegaron de Maracay y Palo Negro buscando un vuelo.
			rutas = ["PALO NEGRO - MARACAY", "MARACAY - TURMERO", "CAGUA - MARACAY", "LA VICTORIA - MARACAY"]
		elif nivel == "angostura":
			rutas = ["CIUDAD BOLÍVAR - SOLEDAD", "MARHUANTA - CENTRO", "LA SABANITA - PASEO ORINOCO"]
		var ruta: String = rutas[rng.randi() % rutas.size()]
		var largo: float = VEHICULOS[nombre][0]
		letrero(ruta, Vector3(0, 1.9, largo / 2 + 0.05), 0.0, Color(1, 0.9, 0.2), c, 34, true)
		letrero(ruta, Vector3(1.25, 1.6, 0), PI / 2, Color(1, 1, 1), c, 40, true)
	if quemado:
		fuego(pos + Vector3(0, 1.2, 0), 1.0)
	elif tipo == "patrulla":
		pintar_policia(c)
	if nivel == "caracas" and not quemado:
		empolvar(c)
	return c


## Tres meses parado: la pintura se opaca con polvo y a veces un caucho está espichado.
func empolvar(n: Node3D) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if not mat is BaseMaterial3D or (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var copia: BaseMaterial3D = mat.duplicate()
			copia.albedo_color = copia.albedo_color.lerp(Color(0.55, 0.5, 0.42), 0.3)
			copia.roughness = minf(1.0, copia.roughness + 0.35)
			copia.metallic *= 0.5
			m.set_surface_override_material(s, copia)
	if rng.randf() < 0.35:
		n.rotation.z = rng.randf_range(-0.05, 0.05)   # caucho espichado: el carro queda ladeado


## Todo lo de policía va de azul marino: tiñe las partes claras de la carrocería.
func pintar_policia(n: Node) -> void:
	var marino := Color(0.08, 0.13, 0.32)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if not mat is BaseMaterial3D:
				continue
			var b := mat as BaseMaterial3D
			var c := b.albedo_color
			if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or (c.r + c.g + c.b) / 3.0 < 0.55:
				continue
			var nuevo: BaseMaterial3D = b.duplicate()
			nuevo.albedo_color = marino
			m.set_surface_override_material(s, nuevo)


## Pone el modelo dentro del contenedor (alineado a lo largo de Z) con su colisión.
func _vehiculo(nombre: String, c: Node3D, quemado: bool) -> Node3D:
	var ruta := "res://assets/vehiculos/%s.glb" % nombre
	if not ResourceLoader.exists(ruta):
		return null
	var n := Game.modelo(ruta)
	if not _aabb_vehiculo.has(nombre):
		_aabb_vehiculo[nombre] = Game.aabb_de(n)
	var a: AABB = _aabb_vehiculo[nombre]
	var de_lado := a.size.x > a.size.z
	var largo := a.size.x if de_lado else a.size.z
	var esc: float = VEHICULOS.get(nombre, [4.5])[0] / largo
	var giro := Node3D.new()
	giro.rotation.y = PI / 2 if de_lado else 0.0
	c.add_child(giro)
	giro.add_child(n)
	n.scale = Vector3.ONE * esc
	var centro := a.get_center()
	n.position = Vector3(-centro.x, -a.position.y, -centro.z) * esc
	var ancho := (a.size.z if de_lado else a.size.x) * esc
	var alto := a.size.y * esc
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(ancho * 0.95, alto * 0.9, largo * esc * 0.95)
	cs.shape = sh
	sb.add_child(cs)
	c.add_child(sb)
	sb.position.y = alto * 0.45
	_marcar(sb.global_transform, sh.size)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if quemado:
			mi.material_override = M.quemado
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lejania(mi, 55.0)
	return n


## Avioneta King Air estrellada en el parque, con fuego y restos.
func _avion_estrellado(pos: Vector3) -> void:
	var ruta := "res://assets/vehiculos/avion_king_air.glb"
	if not ResourceLoader.exists(ruta):
		return
	var n := Game.modelo(ruta)
	var a := Game.aabb_de(n)
	var esc := 17.6 / maxf(a.size.x, 0.01)   # envergadura real
	add_child(n)
	n.scale = Vector3.ONE * esc
	n.rotation = Vector3(0.12, 0.7, -0.22)   # morro clavado y un ala hundida
	n.position = pos + Vector3(0, -a.position.y * esc - 0.6, 0)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if rng.randf() < 0.5:
			mi.material_override = M.quemado
	var dir := Basis(Vector3.UP, 0.7)
	solido(pos + Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 13.0), 0.7)          # fuselaje
	solido(pos + Vector3(0, 0.6, 0), Vector3(16.0, 1.2, 2.2), 0.7)          # alas
	fuego(pos + dir * Vector3(3.5, 1.2, -1.0), 1.4)
	fuego(pos + dir * Vector3(-2.0, 0.8, 2.0), 1.0)
	for k in 6:
		poner("cardboard_box_01", pos + Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 9)), rng.randf() * TAU, 1.2)
	letrero("VUELO 117 — SIN SUPERVIVIENTES", pos + Vector3(0, 0.4, 10), 0.0, Color(1, 0.5, 0.3), null, 48)


## A partir de cierta distancia la niebla ya tapa el objeto: no se dibuja (ahorra mucho en gráficas integradas).
func _lejania(mi: GeometryInstance3D, distancia: float) -> void:
	mi.visibility_range_end = distancia
	mi.visibility_range_end_margin = 4.0



# --- El río Guaire ----------------------------------------------------------------

const SHADER_AGUA := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 color_a : source_color = vec3(0.08, 0.22, 0.04);
uniform vec3 color_b : source_color = vec3(0.35, 0.95, 0.12);
uniform float brillo = 1.0;
uniform float escala = 0.06;
uniform float velocidad = 1.0;
uniform sampler2D ruido : repeat_enable;
varying vec3 pos_mundo;
void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.3 + pos_mundo.x * 0.35) * 0.04;
}
void fragment() {
	vec2 uv = pos_mundo.xz * escala;
	float n = texture(ruido, uv + vec2(TIME * 0.025, TIME * 0.01) * velocidad).r;
	float n2 = texture(ruido, uv * 2.7 - vec2(TIME * 0.02, 0.0) * velocidad).r;
	float m = n * 0.6 + n2 * 0.4;
	ALBEDO = mix(color_a, color_b, m * m);
	ROUGHNESS = 0.12;
	METALLIC = 0.25;
	EMISSION = color_b * pow(m, 3.0) * brillo;
}
"""


func material_agua(a: Color, b: Color, brillo: float, escala := 0.06, velocidad := 1.0) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SHADER_AGUA
	var m := ShaderMaterial.new()
	m.shader = sh
	var t := NoiseTexture2D.new()
	t.seamless = true
	t.width = 256
	t.height = 256
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 4
	t.noise = fn
	m.set_shader_parameter("ruido", t)
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("brillo", brillo)
	m.set_shader_parameter("escala", escala)
	m.set_shader_parameter("velocidad", velocidad)
	return m


## Cauce de concreto con agua verde tóxica, vapor, barandas y puentes en las avenidas.
func _rio_guaire() -> void:
	var z0 := CANAL_Z - 5.0
	var z1 := CANAL_Z + 5.0
	var largo := MITAD * 2 + 30
	caja(Vector3(0, -3.5, CANAL_Z), Vector3(largo, 1.0, 10.0), M.hormigon)              # fondo
	caja(Vector3(0, -1.5, z0 + 0.2), Vector3(largo, 3.0, 0.4), M.hormigon, self, false)  # muros
	caja(Vector3(0, -1.5, z1 - 0.2), Vector3(largo, 3.0, 0.4), M.hormigon, self, false)
	var agua := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(largo, 9.6)
	plano.subdivide_width = 120
	agua.mesh = plano
	agua.material_override = material_agua(Color(0.08, 0.22, 0.04), Color(0.35, 0.95, 0.12), 1.2)
	agua.position = Vector3(0, -1.9, CANAL_Z)
	add_child(agua)
	# Puentes de las avenidas y barandas en las orillas.
	var puentes := [-55.0, 0.0, 55.0]
	for c in puentes:
		caja(Vector3(c, -0.5, CANAL_Z), Vector3(10.0, 1.0, 10.0), M.asfalto)
		caja(Vector3(c, -0.9, CANAL_Z), Vector3(10.4, 0.6, 10.0), M.hormigon, self, false)
		for lado in [-5.1, 5.1]:
			caja(Vector3(c + lado, 0.55, CANAL_Z), Vector3(0.25, 1.1, 10.0), M.hormigon)
		letrero("AUTOPISTA FRANCISCO FAJARDO", Vector3(c, 2.4, z0 - 0.3), PI, Color(0.95, 0.95, 0.85), null, 54)
	var x := -MITAD - 3.0
	var tramos: Array = []
	for c in puentes:
		tramos.append([x, c - 5.2])
		x = c + 5.2
	tramos.append([x, MITAD + 3.0])
	var baranda := _pbr("metal", 0.8, Color(0.55, 0.6, 0.55), 0.6, 0.6)
	for t in tramos:
		var cx: float = (t[0] + t[1]) / 2
		var ancho: float = t[1] - t[0]
		for zz in [z0 - 0.15, z1 + 0.15]:
			caja(Vector3(cx, 0.55, zz), Vector3(ancho, 1.1, 0.12), M.metal, null, true)
			caja(Vector3(cx, 1.05, zz), Vector3(ancho, 0.08, 0.16), baranda, self, false)
	ocupado.append(Rect2(-largo / 2, z0 - 1.0, largo, 12.0))
	# Vapor tóxico y luz verde sobre el agua.
	var px := -95.0
	while px <= 95.0:
		_vapor(Vector3(px, -1.6, CANAL_Z))
		luz(Vector3(px, -0.5, CANAL_Z), Color(0.4, 1.0, 0.2), 1.4, 9.0, null, false)
		px += 19.0
	for k in 6:
		var lx := -90.0 + k * 36.0
		letrero("RÍO GUAIRE — PELIGRO: AGUA CONTAMINADA", Vector3(lx, 1.6, z0 - 0.35), PI, Color(0.6, 1.0, 0.3), null, 40)
	locs.guaire = Vector3(0, 0, CANAL_Z)


func _vapor(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9.0, 0.1, 4.0)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.15, 0.25, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.scale_amount_min = 2.5
	p.scale_amount_max = 4.5
	var grad := Gradient.new()
	grad.set_color(0, Color(0.45, 1.0, 0.25, 0.0))
	grad.add_point(0.3, Color(0.45, 1.0, 0.25, 0.14))
	grad.set_color(grad.get_point_count() - 1, Color(0.4, 0.9, 0.2, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = _textura_humo()
	q.material = mat
	p.mesh = q
	p.position = pos
	add_child(p)


var _tex_humo: Texture2D


## Mancha redonda y difusa para el humo (se genera una sola vez).
func _textura_humo() -> Texture2D:
	if _tex_humo != null:
		return _tex_humo
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_tex_humo = ImageTexture.create_from_image(img)
	return _tex_humo


## La planta química que envenenó el río, con su tubería vertiendo al Guaire.
func _planta_quimica(cf: Vector3) -> void:
	edificio_modelo("res://assets/lugares/fabrica.glb", cf + Vector3(0, 0, -3), 36, 34, 26, PI / 2)
	letrero("PLANTA QUÍMICA GUAIRE", cf + Vector3(-19.5, 9, -3), -PI / 2, Color(0.8, 0.85, 0.7), null, 110)
	locs.planta = cf + Vector3(-22, 0, 8)
	locs.informes = locs.planta + Vector3(-5.0, 0.85, 6.0)
	# Tubería hasta el río y chorro tóxico.
	var tubo := cilindro(Vector3(cf.x + 6, 1.6, CANAL_Z - 9.5), 0.7, 9.0, M.metal, null, false)
	tubo.rotation.x = PI / 2
	cilindro(Vector3(cf.x + 6, 1.6, CANAL_Z - 5.6), 0.85, 0.6, M.metal, null, false).rotation.x = PI / 2
	var chorro := CPUParticles3D.new()
	chorro.amount = 60
	chorro.lifetime = 0.9
	chorro.direction = Vector3(0, -0.2, 1)
	chorro.spread = 8.0
	chorro.initial_velocity_min = 2.5
	chorro.initial_velocity_max = 3.5
	chorro.gravity = Vector3(0, -9.8, 0)
	var gota := SphereMesh.new()
	gota.radius = 0.12
	gota.height = 0.24
	gota.material = _emis(Color(0.4, 1.0, 0.15), 2.0)
	chorro.mesh = gota
	chorro.position = Vector3(cf.x + 6, 1.6, CANAL_Z - 5.2)
	add_child(chorro)
	luz(Vector3(cf.x + 6, 0.5, CANAL_Z - 3), Color(0.4, 1.0, 0.2), 3.0, 10.0, null, true)
	for k in 6:
		poner("Barrel_01" if k % 2 == 0 else "barrel_03", Vector3(cf.x - 10 + k * 2.5, 0, CANAL_Z - 7.5), rng.randf() * TAU)
	locs.muestras = [
		Vector3(cf.x + 2, 0.6, CANAL_Z - 6.2), Vector3(cf.x + 12, 0.6, CANAL_Z - 6.2), Vector3(cf.x - 12, 0.6, CANAL_Z - 6.2),
	]


# --- Nivel 2: Angostura -------------------------------------------------------------

var _ang: RefCounted


## Altamira y La Carlota: escenarios reales transmitidos por celdas (sin malla de navegación: los
## zombis van directo hacia su objetivo).
func _construir_real() -> void:
	_real = preload("res://scripts/real.gd").new()
	_real.construir(self)
	preload("res://scripts/utileria.gd").new(self).real()
	_volcar_instancias()
	_objetos_sueltos()
	aplicar_calidad()
	await get_tree().process_frame
	listo.emit()


func _construir_angostura() -> void:
	_ang = preload("res://scripts/angostura.gd").new()
	_ang.construir(self)
	preload("res://scripts/utileria.gd").new(self).angostura()
	_objetos_sueltos()
	await _hornear()
	listo.emit()


func volar_puente() -> void:
	if _ang == null:
		return
	await _ang.volar([locs.carga_sur, locs.carga_centro, locs.carga_norte])



# --- Farmadetodo (escenario de Dixondarioms/farmadetodo, en res://farmadetodo) ----------------
const FARMACIA_CENTRO := Vector3(84.0, 0.0, -80.0)
# Del escenario original solo se usa el edificio y su plaza: el estacionamiento grande, el césped de
# 260 m y los postes no caben en una manzana de Caracas.
const FARMACIA_FUERA := ["Suelo", "Pintura_Piso", "Flores", "Topes", "Postes",
	"Texto_Totem_0", "Texto_Totem_1", "Texto_Totem_2"]   # las letras del tótem quedaban flotando sin el tótem
const FARMACIA_RECORTAR := ["Jardineras", "Letreros"]   # tienen partes del estacionamiento: se recortan
const FARMACIA_SIN_COLISION := ["COL_Suelo", "COL_Acera_Calle_0", "COL_Acera_Calle_1", "COL_Acera_Calle_2",
	"COL_Isla_Totem", "COL_Totem", "COL_Poste_0", "COL_Poste_1", "COL_Poste_2", "COL_Poste_3", "COL_Poste_4", "COL_Poste_5"]


func _farmadetodo() -> void:
	var ruta := "res://farmadetodo/Farmadetodo.tscn"
	if not ResourceLoader.exists(ruta):
		_manzana_generica(3, 0)
		return
	var esc: Node3D = (load(ruta) as PackedScene).instantiate()
	# Fuera lo que es de su propio mundo: cielo, sol, luces (en Caracas ya no hay luz), carros y árboles.
	for n in ["WorldEnvironment", "Sol", "Luces_Interior", "Vehiculos", "Arboles", "Spawn_Jugador"]:
		var x := esc.get_node_or_null(n)
		if x != null:
			esc.remove_child(x)
			x.free()
	var ed: Node3D = esc.get_node("Edificio")
	for n in FARMACIA_FUERA + FARMACIA_SIN_COLISION:
		var x := ed.get_node_or_null(n)
		if x != null:
			ed.remove_child(x)
			x.free()
	for n in FARMACIA_RECORTAR:
		var mi := ed.get_node_or_null(n) as MeshInstance3D
		if mi != null:
			mi.mesh = _recortar_malla(mi.mesh, mi.transform, Rect2(-27.0, -14.0, 44.0, 36.0))
	esc.position = FARMACIA_CENTRO
	nav.add_child(esc)   # dentro de la navegación: el GPS y los zombis ven sus paredes y la puerta
	locs.farmacia = FARMACIA_CENTRO + Vector3(-13.0, 0, 9.0)            # la entrada (esquina de la plaza)
	locs.insulina = FARMACIA_CENTRO + Vector3(-12.5, 1.15, -8.2)        # en el borde de adelante del mostrador (se agarra sin pasar detrás)
	locs.farmacia_interior = Rect2(FARMACIA_CENTRO.x - 15.7, FARMACIA_CENTRO.z - 11.7, 31.4, 23.4)   # el piso de adentro (x, z)


## Deja solo los triángulos cuyo centro cae dentro del rectángulo (en x/z del padre).
static func _recortar_malla(m: Mesh, t: Transform3D, dentro: Rect2) -> ArrayMesh:
	var nueva := ArrayMesh.new()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var quedan := PackedInt32Array()
		for k in range(0, idx.size(), 3):
			var c := t * ((v[idx[k]] + v[idx[k + 1]] + v[idx[k + 2]]) / 3.0)
			if dentro.has_point(Vector2(c.x, c.z)):
				quedan.append_array([idx[k], idx[k + 1], idx[k + 2]])
		if quedan.is_empty():
			continue
		arr[Mesh.ARRAY_INDEX] = quedan
		nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		nueva.surface_set_material(nueva.get_surface_count() - 1, m.surface_get_material(s))
	return nueva



# --- MacArepa (local de comida rápida hecho en tools/blender_tiendas.py) -------------------------
const MACAREPA_CENTRO := Vector3(-15.5, 0.0, 80.0)


func _macarepa() -> void:
	var ruta := "res://assets/lugares/mcdonalds.glb"
	if not ResourceLoader.exists(ruta):
		return
	var m: Node3D = (load(ruta) as PackedScene).instantiate()
	m.position = MACAREPA_CENTRO
	m.rotation.y = PI / 2   # el frente (y la puerta) hacia la calle x = 0
	nav.add_child(m)   # dentro de la navegación (si no, la ruta del GPS atraviesa las paredes)
	# Colisión con la forma real: se puede entrar por la puerta y caminar entre las mesas.
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).create_trimesh_collision()
	locs.macarepa = MACAREPA_CENTRO + Vector3(7.5, 0, 1.0)   # la puerta
