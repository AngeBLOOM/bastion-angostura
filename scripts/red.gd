extends Node
## Multijugador cooperativo (hasta 4). Uno es el ANFITRIÓN: en su PC corren los zombis, las misiones y las
## oleadas; los demás se unen con su IP y ven lo mismo. Cada uno maneja su propio jugador y manda su estado;
## el anfitrión manda el estado de los zombis y de la misión.
##
## Se juega por IP (ENet, puerto 7777): en la misma red de la casa funciona directo; por internet el
## anfitrión abre el puerto en su router, o todos entran a una red virtual (Radmin VPN, ZeroTier, Tailscale).

signal lista_cambiada          # alguien entró, salió o cambió de héroe (sala de espera)
signal empezar(mision: int)    # el anfitrión arrancó la partida
signal conexion_fallida(motivo: String)
signal desconectado

const PUERTO := 7777
const MAXIMO := 4

var activa := false            # hay partida en red
var es_host := false
var jugadores := {}            # peer_id -> {"nombre": String, "heroe": String}
var avatares := {}             # peer_id -> avatar.gd (los compañeros, en esta PC)
var mi_nombre := "Jugador"

var _t_estado := 0.0
var _t_zombis := 0.0
var _t_mision := 0.0
var _sig_id := 1               # ids de red de los zombis (los da el anfitrión)
var _titeres := {}             # id -> zombi títere (en los clientes)
var paquetes_zombis := 0
var vehiculos: Array = []     # carros y motos del nivel, en el mismo orden en todas las PCs
var entidades: Array = []      # personas del nivel en el mismo orden en todas las PCs (civiles, tiradores)
var _t_entidades := 0.0       # (para las pruebas) cuántas fotos de zombis se mandaron / recibieron


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_al_conectar_peer)
	multiplayer.peer_disconnected.connect(_al_desconectar_peer)
	multiplayer.connected_to_server.connect(_al_conectar)
	multiplayer.connection_failed.connect(func(): _cerrar(); conexion_fallida.emit("No se pudo conectar. Revisa la IP."))
	multiplayer.server_disconnected.connect(func(): _cerrar(); desconectado.emit())


# --- Crear / unirse / salir ---------------------------------------------------------------

func crear(nombre: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PUERTO, MAXIMO - 1)
	if err != OK:
		return "No se pudo abrir el puerto %d (¿ya hay una partida abierta?)." % PUERTO
	multiplayer.multiplayer_peer = peer
	activa = true
	es_host = true
	mi_nombre = nombre
	jugadores = {1: {"nombre": nombre, "heroe": Game.heroe.get("id", "alex")}}
	lista_cambiada.emit()
	return ""


func unirse(nombre: String, ip: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), PUERTO)
	if err != OK:
		return "Dirección no válida."
	multiplayer.multiplayer_peer = peer
	activa = true
	es_host = false
	mi_nombre = nombre
	return ""


func salir() -> void:
	_cerrar()


func _cerrar() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	activa = false
	es_host = false
	jugadores.clear()
	for a in avatares.values():
		if is_instance_valid(a):
			a.queue_free()
	avatares.clear()
	_titeres.clear()


## IPs de esta PC para dárselas a los amigos (las de la red de la casa y las de redes virtuales).
func mis_ips() -> Array:
	var r := []
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			r.append(ip)
	return r


func mi_id() -> int:
	return multiplayer.get_unique_id() if activa else 1


# --- Sala de espera -------------------------------------------------------------------------

func _al_conectar() -> void:
	# Cliente: se presenta al anfitrión.
	_presentarse.rpc_id(1, mi_nombre, Game.heroe.get("id", "alex"))


@rpc("any_peer", "reliable")
func _presentarse(nombre: String, heroe: String) -> void:
	if not es_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if jugadores.size() >= MAXIMO:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	jugadores[id] = {"nombre": nombre, "heroe": heroe}
	_lista.rpc(jugadores)
	lista_cambiada.emit()
	# Llegó con la partida ya empezada: entra directo a la misión en curso (como en Fortnite).
	if Game.missions != null and Game.world != null:
		_arrancar.rpc_id(id, Game.missions.offset + Game.missions.mi)
		_sincronizar_avatares()


@rpc("authority", "reliable")
func _lista(lista: Dictionary) -> void:
	jugadores = lista
	lista_cambiada.emit()
	if Game.world != null and Game.player != null:
		_sincronizar_avatares()


## Crea los compañeros que falten y quita los que se fueron (también a mitad de partida).
func _sincronizar_avatares() -> void:
	for id in jugadores:
		if id == mi_id() or (avatares.has(id) and is_instance_valid(avatares[id])):
			continue
		var a: Node3D = preload("res://scripts/avatar.gd").new()
		a.peer = id
		a.nombre = jugadores[id].nombre
		a.heroe = jugadores[id].heroe
		Game.world.add_child(a)
		a.global_position = Game.player.global_position + Vector3(randf_range(-2, 2), 0.3, randf_range(-2, 2))
		avatares[id] = a
	for id in avatares.keys():
		if not jugadores.has(id):
			if is_instance_valid(avatares[id]):
				avatares[id].queue_free()
			avatares.erase(id)


func cambiar_heroe(heroe: String) -> void:
	if not activa:
		return
	if es_host:
		jugadores[1].heroe = heroe
		_lista.rpc(jugadores)
		lista_cambiada.emit()
	else:
		_presentarse.rpc_id(1, mi_nombre, heroe)


func _al_conectar_peer(_id: int) -> void:
	pass


func _al_desconectar_peer(id: int) -> void:
	jugadores.erase(id)
	if avatares.has(id):
		if is_instance_valid(avatares[id]):
			avatares[id].queue_free()
		avatares.erase(id)
	if es_host:
		_lista.rpc(jugadores)
	lista_cambiada.emit()


## El anfitrión arranca: todos cargan la misma misión.
func arrancar(mision: int) -> void:
	if es_host:
		_arrancar.rpc(mision)
		empezar.emit(mision)


@rpc("authority", "reliable")
func _arrancar(mision: int) -> void:
	empezar.emit(mision)


# --- En la partida ----------------------------------------------------------------------------

## Se llama al terminar de cargar el nivel: crea los compañeros y, si soy compañero, pido en qué va
## la misión (el anfitrión pudo avanzar mientras yo cargaba).
func al_cargar_nivel() -> void:
	avatares.clear()
	_titeres.clear()
	_sincronizar_avatares()
	if not es_host:
		_pedir_estado.rpc_id(1)


@rpc("any_peer", "reliable")
func _pedir_estado() -> void:
	if es_host and Game.missions != null:
		_mision.rpc_id(multiplayer.get_remote_sender_id(), Game.missions.mi, Game.missions.oi)


func _process(delta: float) -> void:
	if not activa or Game.player == null or not is_instance_valid(Game.player) or Game.world == null:
		return
	_t_estado -= delta
	if _t_estado <= 0.0:
		_t_estado = 1.0 / 15.0
		var j: Node3D = Game.player
		var vidx := -1
		var vt := Transform3D()
		if j.vehiculo != null and is_instance_valid(j.vehiculo) and j.vehiculo.has_meta("red_vidx"):
			vidx = int(j.vehiculo.get_meta("red_vidx"))
			vt = j.vehiculo.global_transform
		_estado_jugador.rpc(j.global_position, j.rotation.y, j.cabeza.rotation.x, Vector2(j.velocity.x, j.velocity.z).length(),
			j.agachado, j.actual, j.muerto, j.linterna.visible, vidx, vt)
	if es_host:
		_t_zombis -= delta
		if _t_zombis <= 0.0:
			_t_zombis = 0.1
			_mandar_zombis()
		_t_entidades -= delta
		if _t_entidades <= 0.0:
			_t_entidades = 1.0 / 6.0
			_mandar_entidades()
		_t_mision -= delta
		if _t_mision <= 0.0 and Game.missions != null:
			_t_mision = 1.0
			_reloj.rpc(Game.missions.cronometro, Game.missions.contador)


@rpc("any_peer", "unreliable_ordered")
func _estado_jugador(pos: Vector3, rot_y: float, mirada: float, vel: float, agachado: bool, arma: String, muerto: bool,
		linterna: bool, vidx: int, vt: Transform3D) -> void:
	var id := multiplayer.get_remote_sender_id()
	var a = avatares.get(id)
	if a != null and is_instance_valid(a):
		a.recibir_estado(pos, rot_y, mirada, vel, agachado, arma, muerto, linterna)
		a.visible = vidx < 0 or not vehiculos[vidx].moto if vidx < vehiculos.size() else true
	# Va manejando: el carro o la moto se mueve igual aquí.
	if vidx >= 0 and vidx < vehiculos.size() and is_instance_valid(vehiculos[vidx]):
		var v: Node3D = vehiculos[vidx]
		v.global_transform = v.global_transform.interpolate_with(vt, 0.6)


## Lo que un compañero oye/hace: un disparo suyo suena en mi PC.
func disparo(arma: String) -> void:
	if activa:
		_disparo.rpc(arma)


@rpc("any_peer", "unreliable")
func _disparo(arma: String) -> void:
	var a = avatares.get(multiplayer.get_remote_sender_id())
	if a != null and is_instance_valid(a):
		a.disparar(arma)


# --- Zombis: el anfitrión manda; los clientes muestran títeres --------------------------------

func registrar_zombi(z: Node) -> void:
	if activa and es_host:
		z.set_meta("red_id", _sig_id)
		_sig_id += 1


func _mandar_zombis() -> void:
	var datos := []
	for z in Game.world.zombis.get_children():
		if not z.is_in_group("zombis") or not z.has_meta("red_id"):
			continue
		var p: Vector3 = z.global_position
		datos.append([z.get_meta("red_id"), p.x, p.y, p.z, z.rotation.y, z.estado, z.tipo, z.modelo_nombre, z.muerto,
			z.vida, z.velocity.length()])
	if not datos.is_empty() or not _titeres.is_empty():
		paquetes_zombis += 1
		_zombis.rpc(datos)


@rpc("authority", "unreliable_ordered")
func _zombis(datos: Array) -> void:
	paquetes_zombis += 1
	if Game.world == null:
		return
	var vistos := {}
	for d in datos:
		var id: int = d[0]
		vistos[id] = true
		var z = _titeres.get(id)
		if z == null or not is_instance_valid(z):
			if d[8]:
				continue   # ya muerto: no hace falta crearlo
			z = Game.world.crear_zombi(Vector3(d[1], d[2], d[3]), d[6], false, String(d[7]).trim_prefix("zombie_"))
			z.titere = true
			z.set_meta("red_id", id)
			_titeres[id] = z
		z.recibir_red(Vector3(d[1], d[2], d[3]), d[4], d[5], d[8], d[9], d[10])
	# Los que el anfitrión ya no tiene (se fueron lejos): fuera, salvo los muertos (quedan tirados).
	for id in _titeres.keys():
		if not vistos.has(id):
			var z = _titeres[id]
			if is_instance_valid(z) and not z.muerto:
				z.queue_free()
			_titeres.erase(id)


## Un cliente le pegó a un títere: el daño de verdad se aplica en el anfitrión.
func impacto_zombi(z: Node, cantidad: float, cabeza: bool, punto: Vector3, dir: Vector3) -> void:
	if z.has_meta("red_id"):
		_impacto.rpc_id(1, int(z.get_meta("red_id")), cantidad, cabeza, punto, dir, Game.arma_golpe)


@rpc("any_peer", "reliable")
func _impacto(id: int, cantidad: float, cabeza: bool, punto: Vector3, dir: Vector3, arma: String) -> void:
	if not es_host or Game.world == null:
		return
	for z in Game.world.zombis.get_children():
		if z.has_meta("red_id") and int(z.get_meta("red_id")) == id and not z.muerto:
			Game.arma_golpe = arma
			z.recibir_impacto(cantidad, cabeza, punto, dir)
			return


## Un zombi del anfitrión mordió a un compañero: el daño se le aplica en su PC.
func dano_a(peer: int, cantidad: float, desde: Vector3) -> void:
	_dano.rpc_id(peer, cantidad, desde)


@rpc("authority", "reliable")
func _dano(cantidad: float, desde: Vector3) -> void:
	if Game.player != null:
		Game.player.recibir_dano(cantidad, desde)


## Botín: cuando muere un zombi en el anfitrión, cada uno recibe su propia caja (botín por jugador).
func botin(tipo: String, pos: Vector3) -> void:
	if activa and es_host:
		_botin.rpc(tipo, pos)


@rpc("authority", "reliable")
func _botin(tipo: String, pos: Vector3) -> void:
	if Game.world != null:
		Game.world.crear_pickup(tipo, "", pos)


# --- Misión: el anfitrión decide; los clientes la siguen --------------------------------------

func mision_estado(mi: int, oi: int) -> void:
	if activa and es_host:
		_mision.rpc(mi, oi)


@rpc("authority", "reliable")
func _mision(mi: int, oi: int) -> void:
	if Game.missions != null:
		Game.missions.seguir_al_anfitrion(mi, oi)


@rpc("authority", "unreliable_ordered")
func _reloj(cronometro: float, contador: int) -> void:
	if Game.missions != null:
		Game.missions.cronometro = cronometro
		Game.missions.contador = contador


## Un cliente cumplió algo del objetivo actual (recogió, usó, recolectó): se lo dice al anfitrión.
func cumplir(oi: int, extra := -1) -> void:
	_cumplir.rpc_id(1, oi, extra)


@rpc("any_peer", "reliable")
func _cumplir(oi: int, extra: int) -> void:
	if es_host and Game.missions != null:
		Game.missions.cumplido_por_red(oi, extra)


## Fin de misión / fallo / cambio de nivel: todos a la vez.
func evento(nombre: String, dato := 0) -> void:
	if activa and es_host:
		_evento.rpc(nombre, dato)


signal evento_red(nombre: String, dato: int)


@rpc("authority", "reliable")
func _evento(nombre: String, dato: int) -> void:
	evento_red.emit(nombre, dato)


# --- Ayudas para el resto del juego -------------------------------------------------------

## Todos los jugadores vivos en esta PC (yo y los compañeros): los zombis eligen al más cercano.
func jugadores_vivos() -> Array:
	var r := []
	if Game.player != null and is_instance_valid(Game.player) and not Game.player.muerto:
		r.append(Game.player)
	for a in avatares.values():
		if is_instance_valid(a) and not a.muerto:
			r.append(a)
	return r



# --- Personas del nivel: el anfitrión las mueve, los compañeros las copian ----------------------

## Las personas se registran al crearse; como el nivel se arma igual en todas las PCs, el orden coincide.
func registrar_vehiculo(v: Node) -> void:
	v.set_meta("red_vidx", vehiculos.size())
	vehiculos.append(v)


func registrar_entidad(n: Node) -> void:
	n.set_meta("red_idx", entidades.size())
	entidades.append(n)
	if activa and not es_host:
		n.titere = true


func _mandar_entidades() -> void:
	var datos := []
	for i in entidades.size():
		var n = entidades[i]
		if not is_instance_valid(n):
			continue
		var p: Vector3 = n.global_position
		var anim := ""
		if n._ap != null:
			anim = n._ap.current_animation
		datos.append([i, p.x, p.y, p.z, n.rotation.y, anim, n.vida, n.muerto])
	if not datos.is_empty():
		_entidades.rpc(datos)


@rpc("authority", "unreliable_ordered")
func _entidades(datos: Array) -> void:
	for d in datos:
		var i: int = d[0]
		if i < entidades.size() and is_instance_valid(entidades[i]):
			entidades[i].recibir_red(Vector3(d[1], d[2], d[3]), d[4], d[5], d[6], d[7])


## Molotov: la lanza uno; en las demás PCs se ve volar y arder (solo el fuego del que la lanzó hace daño).
func molotov(pos: Vector3, vel: Vector3) -> void:
	if activa:
		_molotov.rpc(pos, vel)


@rpc("any_peer", "reliable")
func _molotov(pos: Vector3, vel: Vector3) -> void:
	if Game.world == null:
		return
	var m: RigidBody3D = preload("res://scripts/molotov.gd").new()
	m.solo_ver = true
	Game.world.add_child(m)
	m.global_position = pos
	m.linear_velocity = vel
