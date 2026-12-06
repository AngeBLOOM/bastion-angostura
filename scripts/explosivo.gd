extends StaticBody3D
## Barril, bombona de gas o bidón que revienta al recibir suficiente daño. La escopeta, el fusil o la
## MAC-10 lo hacen volar de una; con la pistola hacen falta varios tiros. Mata a los zombis de alrededor,
## hiere al jugador si está muy cerca y hace estallar a los explosivos vecinos en cadena.

const EfectosScript := preload("res://scripts/efectos.gd")

var modelo: Node3D
var vida := 70.0
var radio := 6.0
var fuerza := 1.0
var exploto := false


func es_forma_cabeza(_indice: int) -> bool:
	return false


func recibir_impacto(cantidad: float, _en_cabeza: bool, punto: Vector3, _dir: Vector3) -> bool:
	if exploto:
		return false
	var mult := 1.0
	if Game.arma_golpe in ["pistola", "aliado"]:
		mult = 0.45
	elif Game.arma_golpe in ["machete", "bate", "hacha", "palanca"]:
		mult = 0.0   # a golpes no revienta
	vida -= cantidad * mult
	Sfx.play_at("impacto", punto, -2.0, 0.7)
	if vida <= 0.0:
		explotar.call_deferred()
	return false


func explotar() -> void:
	if exploto or not is_inside_tree():
		return
	exploto = true
	var pos := global_position + Vector3(0, 0.6, 0)
	var mundo := Game.world
	EfectosScript.explosion(mundo, pos, fuerza)
	mundo.fuego(global_position + Vector3(0, 0.2, 0), 1.2 * fuerza)
	var j := Game.player
	if j != null and not j.muerto:
		var d := j.global_position.distance_to(pos)
		if d < radio:
			j.recibir_dano(lerpf(60.0, 8.0, d / radio) * fuerza, pos)
			j._sacudida = 0.5
	for z in mundo.zombis.get_children():
		if not z.is_in_group("zombis") or z.muerto:
			continue
		var dz: float = z.global_position.distance_to(pos)
		if dz < radio:
			Game.arma_golpe = "explosion"
			z.recibir_impacto(lerpf(500.0, 80.0, dz / radio) * fuerza, false, z.global_position + Vector3.UP, z.global_position - pos)
	# Los explosivos vecinos estallan en cadena, con un respiro entre uno y otro.
	for e in get_tree().get_nodes_in_group("explosivos"):
		if e != self and not e.exploto and e.global_position.distance_to(pos) < radio * 0.8:
			get_tree().create_timer(randf_range(0.15, 0.35)).timeout.connect(e.explotar)
	if modelo != null and is_instance_valid(modelo):
		modelo.queue_free()
	queue_free()
