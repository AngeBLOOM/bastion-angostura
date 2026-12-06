extends Node
## Escenas cinemáticas: franjas negras, textos y cámaras de película. Se saltan con Espacio, Esc o clic.

signal terminada

var capa: CanvasLayer
var texto: Label
var _saltar := false
var _vuelo_activo := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	capa = CanvasLayer.new()
	capa.layer = 30
	add_child(capa)
	for arriba in [true, false]:
		var franja := ColorRect.new()
		franja.color = Color.BLACK
		franja.anchor_right = 1.0
		if arriba:
			franja.offset_bottom = 90
		else:
			franja.anchor_top = 1.0
			franja.anchor_bottom = 1.0
			franja.offset_top = -90
		capa.add_child(franja)
	texto = Label.new()
	texto.anchor_left = 0.1
	texto.anchor_right = 0.9
	texto.anchor_top = 1.0
	texto.anchor_bottom = 1.0
	texto.offset_top = -86
	texto.offset_bottom = -6
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.add_theme_font_size_override("font_size", 22)
	texto.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	capa.add_child(texto)
	var aviso := Label.new()
	aviso.text = "Espacio: saltar"
	aviso.anchor_left = 1.0
	aviso.anchor_right = 1.0
	aviso.offset_left = -160
	aviso.offset_top = 30
	aviso.add_theme_font_size_override("font_size", 14)
	aviso.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	capa.add_child(aviso)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("saltar") or event.is_action_pressed("pausa") \
			or (event is InputEventMouseButton and event.pressed):
		_saltar = true
		Sfx.callar()
		get_viewport().set_input_as_handled()


## Muestra las líneas de texto una tras otra mientras corre la escena.
func _lineas(lineas: Array, seg: float) -> void:
	for l in lineas:
		if _saltar:
			return
		texto.text = l
		texto.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(texto, "modulate:a", 1.0, 0.5)
		var dura := maxf(seg, Sfx.voz(l) + 0.6)
		var t := 0.0
		while t < dura and not _saltar:
			await get_tree().process_frame
			t += get_process_delta_time()


# --- Introducción: sobrevuelo del Guaire -------------------------------------------

func intro(mundo: Node3D) -> void:
	var cam := Camera3D.new()
	cam.fov = 55
	mundo.add_child(cam)
	cam.make_current()
	var guaire: Vector3 = mundo.locs.get("guaire", Vector3(0, 0, 55))
	var desde := Vector3(-100, 24, guaire.z - 22)
	var hasta := Vector3(70, 16, guaire.z - 14)
	var mira := Vector3(22, -14, 22)
	if mundo.nivel == "maracay":
		# Sobrevuelo de la Base Aérea El Libertador mientras los infectados cruzan la cerca.
		desde = Vector3(-105, 34, 95)
		hasta = Vector3(70, 22, 80)
		mira = Vector3(-10, -16, -40)
	cam.position = desde
	var tw := create_tween()
	tw.tween_method(func(t: float):
		cam.position = desde.lerp(hasta, t)
		cam.look_at(cam.position + mira, Vector3.UP), 0.0, 1.0, 22.0)
	await _lineas([
		"Venezuela. Día noventa.",
		"Hace tres meses, el río Guaire, en Caracas, empezó a echar vapor verde. Quien lo respiró dejó de ser humano.",
		"Caracas cayó en una semana. Después, el resto del país.",
		"Hoy, la plaga llega a Maracay.",
	], 5.0)
	tw.kill()
	cam.queue_free()
	terminada.emit()


# --- Vuelo de Caracas a Ciudad Bolívar ------------------------------------------------

func vuelo(padre: Node, destino := "angostura") -> void:
	var escena := Node3D.new()
	padre.add_child(escena)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var cielo := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.2, 0.3, 0.55)
	sm.sky_horizon_color = Color(0.95, 0.6, 0.35)
	sm.ground_horizon_color = Color(0.5, 0.45, 0.3)
	cielo.sky_material = sm
	env.sky = cielo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_light_color = Color(0.8, 0.6, 0.45)
	env.fog_density = 0.0015
	var we := WorldEnvironment.new()
	we.environment = env
	escena.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(1.0, 0.75, 0.5)
	sol.light_energy = 1.3
	sol.rotation = Vector3(deg_to_rad(-12), deg_to_rad(-100), 0)
	escena.add_child(sol)
	# Llanos verdes, el río y tepuyes en el horizonte.
	var suelo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6000, 6000)
	suelo.mesh = pm
	var ms := StandardMaterial3D.new()
	ms.albedo_texture = load("res://assets/texturas/cesped_col.jpg")
	ms.albedo_color = Color(0.6, 0.7, 0.45)
	ms.uv1_scale = Vector3(300, 300, 1)
	suelo.material_override = ms
	escena.add_child(suelo)
	var rio := MeshInstance3D.new()
	var rm := PlaneMesh.new()
	rm.size = Vector2(90, 6000)
	rio.mesh = rm
	var mr := StandardMaterial3D.new()
	mr.albedo_color = Color(0.4, 0.3, 0.18)
	mr.roughness = 0.1
	mr.metallic = 0.3
	rio.material_override = mr
	rio.position = Vector3(160, 0.3, 0)
	rio.rotation.y = 0.15
	escena.add_child(rio)
	var roca := StandardMaterial3D.new()
	roca.albedo_color = Color(0.45, 0.32, 0.25)   # tepuyes de Guayana
	if destino == "caracas":
		roca.albedo_color = Color(0.22, 0.36, 0.18)   # la cordillera de la Costa, verde
	for k in 9:
		var t := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(250, 500), randf_range(120, 260), randf_range(250, 450))
		t.mesh = bm
		t.material_override = roca
		t.position = Vector3(randf_range(-1500, 1500), bm.size.y / 2, -1400 - k * 350)
		t.rotation.y = randf() * TAU
		escena.add_child(t)
	# El Mi-17.
	var heli := Node3D.new()
	escena.add_child(heli)
	var ruta := "res://assets/vehiculos/helicoptero_mi17.glb"
	if ResourceLoader.exists(ruta):
		var m := Game.modelo(ruta)
		var a := Game.aabb_de(m)
		var esc := 25.3 / maxf(a.size.z, 0.01)
		m.scale = Vector3.ONE * esc
		m.position = -a.get_center() * esc
		heli.add_child(m)
	heli.position = Vector3(0, 120, 0)
	var audio := AudioStreamPlayer.new()
	audio.stream = Sfx.streams["helicoptero"]
	audio.volume_db = -6.0
	escena.add_child(audio)
	audio.play()
	var cam := Camera3D.new()
	cam.fov = 50
	cam.far = 5000
	escena.add_child(cam)
	cam.make_current()
	_vuelo_activo = true
	_mover_vuelo(heli, cam)
	var lineas := [
		"Halcón Uno vuela hacia el sur, sobre los llanos, rumbo a Ciudad Bolívar.",
		"TTE. MARCANO: Con los tanques llenos llegamos a Angostura. Descansa si puedes.",
		"DRA. SALAS (radio): La columna de infectados ya va por la troncal 16. Llegarán al puente al amanecer.",
		"RIVAS (radio): Entonces llegamos antes. Ese puente tiene que caer.",
	]
	if destino == "caracas":
		lineas = [
			"Halcón Uno deja atrás Maracay y cruza las montañas, rumbo a Caracas.",
			"TTE. MARCANO: Los dejo en Petare y sigo a La Carlota a cuidar el Jet A-1. Con lo que queda no puedo aterrizar dos veces.",
			"TTE. MARCANO: Miren eso... Caracas está oscura. Tres meses sin luz.",
			"RIVAS (radio): ...si alguien me oye: tengo un refugio en Petare. Todavía hay vivos.",
		]
	await _lineas(lineas, 5.0)
	_vuelo_activo = false
	escena.queue_free()
	terminada.emit()


func _mover_vuelo(heli: Node3D, cam: Camera3D) -> void:
	var t0 := 0.0
	while _vuelo_activo and is_instance_valid(heli):
		var d := get_process_delta_time()
		t0 += d
		heli.position += Vector3(0, sin(t0 * 0.7) * 0.1, -50.0 * d)
		heli.rotation.z = sin(t0 * 0.5) * 0.06
		var ang := 2.2 + t0 * 0.12
		cam.position = heli.position + Vector3(cos(ang) * 38, 9 + sin(t0 * 0.3) * 4, sin(ang) * 38)
		cam.look_at(heli.position, Vector3.UP)
		await get_tree().process_frame
