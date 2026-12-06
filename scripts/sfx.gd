extends Node
## Sonidos sintetizados al arrancar (el juego no necesita archivos de audio).

const RATE := 22050

var streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _ambiente: AudioStreamPlayer
var _lluvia_p: AudioStreamPlayer
var _terror: AudioStreamPlayer   # ambiente de terror de fondo (si hay sonido real)
var _horda: AudioStreamPlayer
var trozos_zombi: Array = []
var pasos: Array = []          # pasos reales sueltos (paso_N.wav)
var _paso_previo := -1
var _voz: AudioStreamPlayer      # voces de los diálogos (assets/voces, ver tools/gen_voces.ps1)   # [stream, inicio, duración] de las grabaciones largas
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 1234
	streams["pistola"] = _disparo(0.35, 0.55, 70.0, 1.0)
	streams["escopeta"] = _disparo(0.6, 0.35, 55.0, 1.3)
	streams["rifle"] = _disparo(0.25, 0.7, 90.0, 0.9)
	streams["vacio"] = _clic([0.0], 1800.0)
	streams["recarga"] = _clic([0.0, 0.35, 0.8], 1200.0)
	streams["cuchillo"] = _silbido(0.25)
	streams["impacto"] = _golpe(0.12, 0.2)
	streams["carne"] = _golpe(0.18, 0.08)
	streams["paso"] = _golpe(0.09, 0.05)
	streams["herido"] = _herido()
	streams["recoger"] = _tonos([880.0, 1320.0], 0.09)
	streams["mision"] = _tonos([523.0, 659.0, 784.0, 1046.0], 0.14)
	streams["fallo"] = _tonos([392.0, 330.0, 262.0], 0.2)
	streams["latido"] = _latido()
	for i in 3:
		streams["gruñido%d" % i] = _gruñido(70.0 + i * 18.0, 1.1 + i * 0.3)
	streams["ataque_zombi"] = _gruñido(120.0, 0.5)
	streams["helicoptero"] = _helicoptero()
	streams["viento"] = _viento()
	streams["lluvia"] = _lluvia()
	streams["trueno"] = _trueno()
	streams["explosion"] = _explosion()
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	streams["mac10"] = _disparo(0.2, 0.75, 110.0, 0.7)
	cargar_sonidos_reales()
	_ambiente = AudioStreamPlayer.new()
	_ambiente.stream = streams["viento"]
	_ambiente.volume_db = -14.0
	add_child(_ambiente)
	_crear_bus_radio()
	_voz = AudioStreamPlayer.new()
	_voz.volume_db = 3.0
	add_child(_voz)
	_terror = AudioStreamPlayer.new()
	_terror.volume_db = -13.0
	add_child(_terror)
	_horda = AudioStreamPlayer.new()
	_horda.volume_db = -4.0
	add_child(_horda)
	_lluvia_p = AudioStreamPlayer.new()
	_lluvia_p.stream = streams["lluvia"]
	_lluvia_p.volume_db = -12.0
	add_child(_lluvia_p)


func ambiente(activo: bool) -> void:
	if activo and not _ambiente.playing:
		_ambiente.play()
		if streams.has("ambiente_terror"):
			_terror.stream = streams["ambiente_terror"]
			_terror.play()
	elif not activo:
		_ambiente.stop()
		_terror.stop()
		_horda.stop()
		_lluvia_p.stop()


## Sonido no posicional (interfaz, jugador).
func play(nombre: String, vol_db := 0.0, tono := 1.0) -> void:
	if not streams.has(nombre):
		return
	var elegido: AudioStreamPlayer = _pool[0]
	for p in _pool:
		if not p.playing:
			elegido = p
			break
	elegido.stream = streams[nombre]
	elegido.volume_db = vol_db
	elegido.pitch_scale = tono
	elegido.play()


## Sonido 3D en una posición del mundo.
func play_at(nombre: String, pos: Vector3, vol_db := 0.0, tono := 1.0, distancia := 40.0) -> void:
	if not streams.has(nombre):
		return
	var escena := get_tree().current_scene
	if escena == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[nombre]
	p.volume_db = vol_db
	p.pitch_scale = tono
	p.max_distance = distancia
	p.unit_size = 6.0
	escena.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


# --- Síntesis -----------------------------------------------------------------

func _wav(muestras: PackedFloat32Array, bucle := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(muestras.size() * 2)
	for i in muestras.size():
		data.encode_s16(i * 2, int(clampf(muestras[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	if bucle:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = muestras.size()
	return s


func _disparo(dur: float, brillo: float, grave: float, fuerza: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var ruido := _rng.randf_range(-1.0, 1.0)
		lp += (ruido - lp) * brillo * exp(-t * 6.0)
		var cuerpo := lp * exp(-t * 14.0) * 1.6
		var bum := sin(TAU * grave * t * (1.0 - t)) * exp(-t * 18.0)
		out[i] = (cuerpo + bum * 0.9) * fuerza
	return _wav(out)


func _clic(tiempos: Array, frec: float) -> AudioStreamWAV:
	var n := int((tiempos[-1] + 0.08) * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for t0 in tiempos:
		var ini := int(t0 * RATE)
		for j in int(0.04 * RATE):
			if ini + j >= n:
				break
			var t := float(j) / RATE
			out[ini + j] += (sin(TAU * frec * t) * 0.5 + _rng.randf_range(-0.5, 0.5)) * exp(-t * 120.0)
	return _wav(out)


func _silbido(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var a := 0.0
	var b := 0.0
	for i in n:
		var x := float(i) / n
		var env := sin(PI * x)
		var r := _rng.randf_range(-1.0, 1.0)
		a += (r - a) * 0.35
		b += (a - b) * 0.35
		out[i] = (a - b) * env * 1.4
	return _wav(out)


func _golpe(dur: float, brillo: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * brillo
		out[i] = (lp * 2.5 + sin(TAU * 90.0 * t) * 0.5) * exp(-t * 30.0)
	return _wav(out)


func _herido() -> AudioStreamWAV:
	var n := int(0.35 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var fase := 0.0
	for i in n:
		var t := float(i) / RATE
		fase += TAU * (220.0 - t * 300.0) / RATE
		var saw := fmod(fase / TAU, 1.0) * 2.0 - 1.0
		out[i] = (saw * 0.5 + _rng.randf_range(-0.2, 0.2)) * exp(-t * 7.0) * minf(1.0, t * 60.0)
	return _wav(out)


func _tonos(frecs: Array, paso: float) -> AudioStreamWAV:
	var n := int((paso * frecs.size() + 0.3) * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for k in frecs.size():
		var ini := int(k * paso * RATE)
		for j in int(0.4 * RATE):
			if ini + j >= n:
				break
			var t := float(j) / RATE
			out[ini + j] += sin(TAU * frecs[k] * t) * exp(-t * 7.0) * 0.35
	return _wav(out)


func _latido() -> AudioStreamWAV:
	var n := int(0.6 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for t0 in [0.0, 0.22]:
		var ini := int(t0 * RATE)
		for j in int(0.18 * RATE):
			var t := float(j) / RATE
			out[ini + j] += sin(TAU * (55.0 - t * 80.0) * t) * exp(-t * 25.0)
	return _wav(out)


func _gruñido(base: float, dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var fase := 0.0
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := t / dur
		var f := base * (1.0 + 0.25 * sin(TAU * 0.7 * t) + 0.04 * sin(TAU * 13.0 * t)) * (1.15 - x * 0.35)
		fase += TAU * f / RATE
		var saw := fmod(fase / TAU, 1.0) * 2.0 - 1.0
		var crudo := saw * (0.7 + 0.3 * sin(TAU * 31.0 * t)) + _rng.randf_range(-0.6, 0.6)
		lp += (crudo - lp) * 0.18
		lp2 += (lp - lp2) * 0.25
		var env := sin(PI * x) * (0.6 + 0.4 * sin(TAU * 3.0 * t))
		out[i] = lp2 * env * 1.6
	return _wav(out)


func _helicoptero() -> AudioStreamWAV:
	var n := int(2.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.08
		var pulso := pow(maxf(0.0, sin(TAU * 11.0 * t)), 6.0)
		out[i] = lp * (0.3 + pulso * 2.5) + sin(TAU * 44.0 * t) * 0.15
	return _wav(out, true)


func _viento() -> AudioStreamWAV:
	var n := int(6.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.03
		lp2 += (lp - lp2) * 0.05
		# Modulación periódica para que el bucle no tenga corte audible.
		var mod := 0.5 + 0.5 * sin(TAU * t / 6.0) * sin(TAU * 2.0 * t / 6.0)
		out[i] = lp2 * 6.0 * (0.4 + mod)
	# Fundido en los extremos para cerrar el bucle.
	var f := int(0.2 * RATE)
	for i in f:
		var k := float(i) / f
		out[i] *= k
		out[n - 1 - i] *= k
	return _wav(out, true)


func _lluvia() -> AudioStreamWAV:
	var n := int(4.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.45
		var gota := 0.0
		if _rng.randf() < 0.0015:
			gota = _rng.randf_range(0.3, 0.8)
		out[i] = lp * 0.5 + gota
	var f := int(0.15 * RATE)
	for i in f:
		var k := float(i) / f
		out[i] *= k
		out[n - 1 - i] *= k
	return _wav(out, true)


func _trueno() -> AudioStreamWAV:
	var n := int(4.5 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.06
		lp2 += (lp - lp2) * 0.08
		var env := minf(1.0, t * 8.0) * exp(-t * 0.9) * (0.6 + 0.4 * sin(TAU * 1.7 * t) * sin(TAU * 0.6 * t))
		out[i] = lp2 * 9.0 * env
	return _wav(out)


func _explosion() -> AudioStreamWAV:
	var n := int(3.5 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var r := _rng.randf_range(-1.0, 1.0)
		lp += (r - lp) * (0.5 * exp(-t * 3.0) + 0.04)
		lp2 += (lp - lp2) * 0.1
		var bum := sin(TAU * (45.0 - t * 10.0) * t) * exp(-t * 2.0)
		out[i] = (lp * 1.8 * exp(-t * 4.0) + lp2 * 4.0 * exp(-t * 1.2) + bum * 0.9)
	return _wav(out)



# --- Sonidos reales opcionales -------------------------------------------------------
## Si hay archivos en res://assets/sonidos, sustituyen a los sintetizados según su nombre:
## zombie/growl/groan -> gruñidos, scream/attack -> ataque, pistol, shotgun, rifle, reload,
## thunder, helicopter, explosion, footstep, hurt, wind.
var _herido_real := false


func cargar_sonidos_reales() -> void:
	var dir := "res://assets/sonidos"
	var d := DirAccess.open(dir)
	if d == null:
		return
	var grunidos := 0
	for f in d.get_files():
		var n := f.trim_suffix(".import").trim_suffix(".remap")
		if not n.get_extension().to_lower() in ["wav", "ogg", "mp3"]:
			continue
		var s = load(dir.path_join(n))
		if not s is AudioStream:
			continue
		var b := n.to_lower()
		var clave := ""
		if b.begins_with("paso_"):
			pasos.append(s)   # pasos sueltos recortados con tools/cortar_pasos.py
			continue
		if b.begins_with("largo_zombi"):
			# Grabación larga de zombis: se usa por trozos de 2,5 s como gruñidos.
			var t := 0.0
			while t + 2.5 <= s.get_length():
				trozos_zombi.append([s, t, 2.5])
				t += 2.5
			continue
		for par in [["muerte_jugador", "muerte"], ["bombeo", "bombeo"], ["sirena", "sirena"], ["comiendo", "comiendo"], ["grito_lejano", "grito_lejano"], ["splat", "carne"], ["alarma", "alarma"], ["horda", "horda"], ["terror", "ambiente_terror"],
				["scream", "ataque_zombi"], ["attack", "ataque_zombi"], ["zombie", "gruñido"], ["growl", "gruñido"],
				["groan", "gruñido"], ["pistol", "pistola"], ["shotgun", "escopeta"], ["rifle", "rifle"],
				["ak", "rifle"], ["smg", "mac10"], ["reload", "recarga"], ["thunder", "trueno"], ["helicopter", "helicoptero"],
				["explosion", "explosion"], ["footstep", "paso"], ["step", "paso"], ["hurt", "herido"], ["wind", "viento"]]:
			if par[0] in b:
				clave = par[1]
				break
		if clave == "gruñido":
			if grunidos < 3:
				streams["gruñido%d" % grunidos] = s
				grunidos += 1
		elif clave != "":
			streams[clave] = s
			if clave == "herido":
				_herido_real = true
	# Si hay gruñidos reales, ninguno queda sintético (sonaban a zombi de Minecraft).
	if grunidos > 0:
		for i in range(grunidos, 3):
			streams["gruñido%d" % i] = streams["gruñido%d" % (i % grunidos)]
	# Los de fondo se repiten sin corte.
	for clave in ["ambiente_terror", "horda", "helicoptero"]:
		if streams.has(clave) and "loop" in streams[clave]:
			streams[clave].loop = true
	if not streams.has("mac10"):
		streams["mac10"] = streams["rifle"]
	# El "herido" sintético (zumbido con ruido) sonaba a escape de gas: mejor el golpe de carne real.
	if not _herido_real and streams.has("carne"):
		streams["herido"] = streams["carne"]


## Alarma corta y gruñidos de la horda en bucle mientras dura.
func horda(activa: bool) -> void:
	if activa:
		if streams.has("alarma"):
			play("alarma", -6.0)
			get_tree().create_timer(4.5).timeout.connect(func():
				for p in _pool:
					if p.stream == streams["alarma"]:
						p.stop())
		if streams.has("horda"):
			_horda.stream = streams["horda"]
			_horda.play()
	else:
		_horda.stop()


## Bus con filtro de banda y algo de distorsión: así suena la gente que habla por radio.
func _crear_bus_radio() -> void:
	if AudioServer.get_bus_index("Radio") >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Radio")
	AudioServer.set_bus_send(i, "Master")
	var banda := AudioEffectBandPassFilter.new()
	banda.cutoff_hz = 1600.0
	banda.resonance = 0.6
	AudioServer.add_bus_effect(i, banda)
	var dist := AudioEffectDistortion.new()
	dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
	dist.drive = 0.25
	dist.post_gain = 4.0
	AudioServer.add_bus_effect(i, dist)


## Dice la línea de diálogo si tiene voz grabada. Devuelve cuánto dura (0 si no hay voz).
func voz(linea: String) -> float:
	linea = Game.texto_heroe(linea)
	var ruta := "res://assets/voces/%s.wav" % linea.md5_text()
	if not ResourceLoader.exists(ruta):
		return 0.0
	var s: AudioStream = load(ruta)
	_voz.stop()
	_voz.stream = s
	var radio := "(radio)" in linea or linea.begins_with("RIVAS") or linea.begins_with("RADIO")
	_voz.bus = "Radio" if radio else "Master"
	_voz.play()
	return s.get_length()


func callar() -> void:
	_voz.stop()


func hablando() -> bool:
	return _voz.playing



## Un paso: uno de los reales al azar (sin repetir el anterior); si no hay, el sintético.
func paso(vol_db: float) -> void:
	if pasos.is_empty():
		play("paso", vol_db, randf_range(0.8, 1.1))
		return
	var i := randi() % pasos.size()
	if i == _paso_previo:
		i = (i + 1) % pasos.size()
	_paso_previo = i
	var elegido: AudioStreamPlayer = _pool[0]
	for p in _pool:
		if not p.playing:
			elegido = p
			break
	elegido.stream = pasos[i]
	elegido.volume_db = vol_db
	elegido.pitch_scale = randf_range(0.92, 1.08)
	elegido.play()
