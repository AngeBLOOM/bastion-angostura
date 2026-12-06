extends Node
## Mini misiones (encargos) que corren en paralelo a la historia: matar tantas niñas zombi, tiros a la
## cabeza, machetazos, un bruto... Al cumplir una dan premio y, al rato, sale otra.

const ENCARGOS := [
	{"id": "chicas", "texto": "Mata %d Lilys", "cantidad": 8, "modelo": "chica", "manada": 5,
		"aviso": "¡Una manada de Lilys viene hacia ti!", "premio": "botiquin"},
	{"id": "cabeza", "texto": "Mata %d zombis de un tiro en la cabeza", "cantidad": 6, "premio": "municion"},
	{"id": "machete", "texto": "Mata %d zombis cuerpo a cuerpo [V]", "cantidad": 4, "premio": "botiquin"},
	{"id": "corredores", "texto": "Mata %d corredores", "cantidad": 6, "tipo": "corredor", "manada": 4,
		"aviso": "Se oyen pasos rápidos... ¡corredores!", "premio": "municion"},
	{"id": "esqueletos", "texto": "Mata %d zombis esqueleto (aguantan mucho)", "cantidad": 3, "modelo": "esqueleto", "manada": 3,
		"aviso": "Huesos que caminan: vienen zombis esqueleto.", "premio": "botiquin"},
	{"id": "bruto", "texto": "Elimina al bruto", "cantidad": 1, "tipo": "bruto", "manada": 1,
		"aviso": "Un bruto anda suelto por la zona.", "premio": "ambos"},
	{"id": "racha", "texto": "Mata %d zombis sin que te hieran", "cantidad": 7, "premio": "municion"},
	{"id": "brazos", "texto": "Corta %d brazos con el machete [V]", "cantidad": 5, "premio": "ambos"},
	{"id": "bombardero", "texto": "Revienta a %d bombarderos antes de que lleguen a ti", "cantidad": 2, "modelo": "bombardero", "manada": 2,
		"aviso": "¡Bombarderos! Dispárales de lejos: explotan.", "premio": "municion"},
	{"id": "calabaza", "texto": "Caza al zombi calabaza (el más raro)", "cantidad": 1, "modelo": "calabaza", "manada": 1,
		"aviso": "Dicen que por aquí ronda un zombi con cabeza de calabaza...", "premio": "ambos"},
]

var actual: Dictionary = {}
var cuenta := 0
var cumplidos := 0
var _espera := 25.0     # segundos hasta el próximo encargo
var _orden: Array = []
var _t_revisar := 4.0


func _ready() -> void:
	Game.zombi_muerto.connect(_al_morir_zombi)
	Game.brazo_cortado.connect(_al_cortar)
	Game.player.herido.connect(_al_herir)
	_orden = range(ENCARGOS.size())
	_orden.shuffle()
	# La primera siempre es la de las Lilys (las niñas zombi).
	_orden.erase(0)
	_orden.push_front(0)


func _process(delta: float) -> void:
	var j := Game.player
	if j == null or j.muerto or Game.missions == null or Game.missions.terminada:
		return
	if Game.missions.offset + Game.missions.mi < 1:
		return   # en la primera misión todavía no hay encargos
	if actual.is_empty():
		_espera -= delta
		if _espera <= 0.0:
			_nuevo()
	elif actual.has("manada"):
		_t_revisar -= delta
		if _t_revisar <= 0.0:
			_t_revisar = 4.0
			var quedan := 0
			for z in Game.world.zombis.get_children():
				if z.is_in_group("zombis") and not z.muerto and z.get_meta("encargo", "") == actual.id:
					quedan += 1
			if quedan == 0:
				_nuevo_grupo()


func _nuevo() -> void:
	for intento in ENCARGOS.size() * 2:
		if _orden.is_empty():
			_orden = range(ENCARGOS.size())
			_orden.shuffle()
		var e: Dictionary = ENCARGOS[_orden.pop_front()]
		if _disponible(e):
			actual = e
			break
	if actual.is_empty():
		_espera = 20.0
		return
	cuenta = 0
	Game.hud.titulo("MINI MISIÓN", texto(), 3.0)
	Sfx.play("mision", -6.0, 1.3)
	if actual.has("aviso"):
		Game.hud.aviso(actual.aviso)
	_nuevo_grupo()


## Suelta los zombis que pide el encargo (la manada de niñas, el bruto...). Mientras dure el encargo
## vuelven a salir si se acaban, para que siempre haya a quién cazar.
func _nuevo_grupo() -> void:
	if not actual.has("manada"):
		return
	var w := Game.world
	var j := Game.player
	for k in int(actual.manada):
		var p: Vector3 = w.punto_aparicion(j.global_position, 25.0, 50.0, true)
		var z: Node3D = w.crear_zombi(p, actual.get("tipo", "normal"), k < 2, actual.get("modelo", ""))
		z.de_mision = true
		z.set_meta("encargo", actual.id)


## Un encargo de corredores, brutos o zombis raros espera a que la historia llegue a ellos.
func _disponible(e: Dictionary) -> bool:
	if e.has("modelo") and not Game.desbloqueado("zombie_" + String(e.modelo)):
		return false
	match e.get("tipo", ""):
		"corredor":
			return Game.mision_actual() >= Game.DESDE_CORREDOR
		"bruto":
			return Game.mision_actual() >= Game.DESDE_BRUTO
	return true


func texto() -> String:
	if actual.is_empty():
		return ""
	var t: String = actual.texto
	return t % int(actual.cantidad) if "%d" in t else t


func texto_progreso() -> String:
	if actual.is_empty():
		return ""
	return "★ %s  (%d/%d)" % [texto(), cuenta, int(actual.cantidad)]


func _al_morir_zombi(d: Dictionary) -> void:
	if actual.is_empty():
		return
	var vale := false
	match actual.id:
		"chicas", "esqueletos", "calabaza", "bombardero":
			vale = actual.modelo in String(d.modelo) and d.arma != "kamikaze"
		"corredores", "bruto":
			vale = d.tipo == actual.tipo
		"cabeza":
			vale = d.cabeza and not d.arma in ["machete", "bate", "hacha", "palanca"]
		"machete":
			vale = d.arma in ["machete", "bate", "hacha", "palanca"]
		"racha":
			vale = true
	if not vale:
		return
	cuenta += 1
	if cuenta >= int(actual.cantidad):
		_cumplido()


func _al_cortar() -> void:
	if not actual.is_empty() and actual.id == "brazos":
		cuenta += 1
		if cuenta >= int(actual.cantidad):
			_cumplido()


func _al_herir(_desde: Vector3) -> void:
	if not actual.is_empty() and actual.id == "racha" and cuenta > 0:
		cuenta = 0
		Game.hud.aviso("Te hirieron: la racha vuelve a cero.")


func _cumplido() -> void:
	var j := Game.player
	var premio: String = actual.premio
	var textos := []
	if premio == "municion" or premio == "ambos":
		for id in j.armas:
			var a: Dictionary = j.ARMAS[id]
			j.reserva[id] = mini(j.reserva[id] + a.caja * 2, a.max_reserva)
		textos.append("+ munición")
	if premio == "botiquin" or premio == "ambos":
		j.botiquines = mini(j.botiquines + 1, 5)
		textos.append("+ botiquín")
	cumplidos += 1
	Sfx.play("mision", -2.0)
	Game.hud.titulo("¡MINI MISIÓN CUMPLIDA!", "  ".join(textos), 3.0)
	actual = {}
	_espera = randf_range(25.0, 45.0)
