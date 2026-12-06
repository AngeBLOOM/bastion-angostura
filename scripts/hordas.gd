extends Node
## Cada tantos minutos llega una HORDA: vienen todos los tipos de zombi juntos (uno de cada modelo,
## corredores, un bruto...) desde una dirección. Al acabar con todos hay premio.

const INTERVALO := 240.0   # segundos entre hordas
const PRIMERA := 150.0     # la primera llega antes
const AVISO := 12.0

var activa := false
var _t := PRIMERA
var _avisado := false
var _cola: Array = []      # [tipo, modelo] por soltar
var _t_ola := 0.0
var _centro := Vector3.ZERO
var _duracion := 0.0
var numero := 0


func _process(delta: float) -> void:
	if Red.activa and not Red.es_host:
		return   # las hordas las manda el anfitrión
	var j := Game.player
	var m := Game.missions
	if j == null or j.muerto or m == null or m.terminada or not m.activa:
		return
	if m.offset + m.mi < 2:
		return   # las dos primeras misiones son para aprender, sin hordas
	if not activa:
		if m._respiro > 0.0:
			return   # no justo después de terminar una misión
		_t -= delta
		if _t <= AVISO and not _avisado:
			_avisado = true
			Game.hud.aviso("Se oyen cientos de gruñidos... ¡viene una HORDA!")
			Sfx.play("gruñido0", 6.0, 0.6)
		if _t <= 0.0:
			_empezar()
		return
	_duracion += delta
	_t_ola -= delta
	if not _cola.is_empty() and _t_ola <= 0.0:
		_t_ola = 6.0
		_soltar(4)
	if _cola.is_empty() and (quedan() == 0 or _duracion > 150.0):
		_terminar(_duracion <= 150.0)


func _empezar() -> void:
	activa = true
	numero += 1
	_duracion = 0.0
	_cola.clear()
	# Uno de cada modelo, más corredores y un bruto: la horda trae a "todos".
	for n in Game.zombi_nombres:
		if not n.begins_with("zz_") and Game.desbloqueado(n):
			_cola.append(["normal", n.trim_prefix("zombie_")])
	var mision := Game.mision_actual()
	for k in clampi(mision - 2 + numero, 0, 4):
		_cola.append(["corredor", ""])
	if mision >= Game.DESDE_BRUTO:
		_cola.append(["bruto", ""])
	_cola.shuffle()
	var a := randf() * TAU
	_centro = Game.player.global_position + Vector3(cos(a), 0, sin(a)) * 32.0
	_t_ola = 0.0
	Sfx.play("ataque_zombi", 6.0, 0.7)
	Sfx.horda(true)
	Game.hud.titulo("¡HORDA!", "Vienen todos. ¡Aguanten juntos!", 3.0)


func _soltar(n: int) -> void:
	var w := Game.world
	for k in n:
		if _cola.is_empty() or w.numero_zombis() >= mini(22, Game.max_zombis()):   # la GT 610 no aguanta más
			return
		var e: Array = _cola.pop_front()
		var p: Vector3 = w.punto_aparicion(_centro, 0.0, 14.0, false)
		var z: Node3D = w.crear_zombi(p, e[0], true, e[1])
		z.de_mision = true
		z.set_meta("horda", true)


func quedan() -> int:
	var n := 0
	for z in Game.world.zombis.get_children():
		if z.is_in_group("zombis") and not z.muerto and z.has_meta("horda"):
			n += 1
	return n


func texto() -> String:
	if not activa:
		return ""
	return "☠ HORDA: quedan %d" % (quedan() + _cola.size())


func _terminar(ganada: bool) -> void:
	activa = false
	Sfx.horda(false)
	_avisado = false
	_t = INTERVALO
	_cola.clear()
	if not ganada:
		return
	var j := Game.player
	for id in j.armas:
		var a: Dictionary = j.ARMAS[id]
		j.reserva[id] = mini(j.reserva[id] + a.caja * 3, a.max_reserva)
	j.botiquines = mini(j.botiquines + 1, 5)
	Sfx.play("mision")
	Game.hud.titulo("¡HORDA SUPERADA!", "+ munición  + botiquín", 3.5)
