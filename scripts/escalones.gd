extends RefCounted
## Subir escalones bajos (brocales, bordes de acera, el canto de la plaza de la farmacia) para los que
## caminan: jugador, zombis, amigos y civiles. Sin esto, cualquier borde de más de unos 10 cm frena
## como una pared invisible.

const ALTO := 0.65  # lo más alto que se sube sin saltar (la plaza de Altamira tiene bordes de 60 cm sin escalones)


## Llamar justo después de move_and_slide(), con la dirección en la que se QUERÍA ir (antes del choque).
static func subir(c: CharacterBody3D, deseo: Vector3) -> void:
	deseo.y = 0.0
	if deseo.length() < 0.3 or not c.is_on_floor() or not c.is_on_wall():
		return
	var dir := deseo.normalized()
	var arriba := Vector3(0, ALTO, 0)
	var t := c.global_transform
	if c.test_move(t, arriba):
		return   # techo o algo encima
	if c.test_move(t.translated(arriba), dir * 0.3):
		return   # más arriba también tapa: es una pared de verdad
	# Sube y avanza un poquito... pero solo si arriba hay PISO donde pararse (no la base inclinada de
	# una pared, donde quedaba colgado sin poder caminar ni saltar).
	var antes := c.global_position
	c.global_position += arriba + dir * 0.15
	var abajo := c.move_and_collide(Vector3(0, -(ALTO + 0.1), 0), true)
	if abajo == null or abajo.get_normal().y < 0.75 or abajo.get_travel().length() < 0.05:
		c.global_position = antes
		return
	c.velocity.y = 0.0
