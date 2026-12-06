extends Area3D
## Zona que se activa manteniendo [E] mientras se mira (generador, radio...).

signal activado

var texto := "Usar"
var duracion := 2.0
var requiere := ""          # objeto necesario en el inventario de misión
var texto_falta := ""
var tam := Vector3(2, 2, 2)
var activo := true


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = tam
	cs.shape = sh
	cs.position.y = tam.y / 2
	add_child(cs)


func puede_usar(jugador: Node3D) -> bool:
	return activo and (requiere == "" or requiere in jugador.objetos)


func indicacion(jugador: Node3D) -> String:
	if not activo:
		return ""
	if requiere != "" and not requiere in jugador.objetos:
		return texto_falta
	return "Mantén [E]: " + texto


func usar(jugador: Node3D) -> void:
	if not puede_usar(jugador):
		return
	activo = false
	if requiere != "":
		jugador.objetos.erase(requiere)
	activado.emit()
