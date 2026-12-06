extends Node
## El grupo de amigos que pelea junto al jugador. En Maracay se unen el héroe que no elegiste y dos
## compañeros de la base (modelos animados de assets/personas); si hay archivos en res://assets/amigos,
## esos van primero.

const AliadoScript := preload("res://scripts/aliado.gd")
const Persona := preload("res://scripts/persona.gd")
# Compañeros de la base aérea: [nombre, modelo]. Wilmer era mecánico del Hangar 2; Kevin, cocinero.
const COMPANEROS := [["Wilmer", "wilmer"], ["Kevin", "kevin"], ["Yorman", "motorizado"]]
# Si el otro héroe no tiene modelo propio (Álex), va con este.
const MODELO_ALEX := "adventurer"
const DIR_AMIGOS := "res://assets/amigos"
const COLORES := [Color(0.5, 1.0, 0.6), Color(0.5, 0.8, 1.0), Color(1.0, 0.8, 0.45), Color(1.0, 0.6, 0.8)]
const MAX_AMIGOS := 3   # más amigos = menos fps en tarjetas viejas

var aliados: Array = []
var _unidos := false


func _process(_delta: float) -> void:
	if _unidos or Game.player == null or Game.missions == null or not Game.missions.activa:
		return
	if Game.missions.offset + Game.missions.mi < 1:
		return
	_unidos = true
	_unir()


func _unir() -> void:
	var lista := _amigos()
	var j := Game.player
	for i in lista.size():
		var a := AliadoScript.new()
		a.nombre = lista[i][0]
		a.ruta_modelo = lista[i][1]
		a.lado = 1.0 if i % 2 == 0 else -1.0
		a.color_nombre = COLORES[i % COLORES.size()]
		Game.world.add_child(a)
		a.global_position = j.global_position + j.global_basis.z * (2.5 + i) + j.global_basis.x * a.lado * 2.0 + Vector3(0, 0.4, 0)
		aliados.append(a)
	if Game.missions.offset + Game.missions.mi == 1 and not lista.is_empty():
		var nombres := []
		for l in lista:
			nombres.append(l[0])
		var lineas := ["WILMER: ¡Epa, epa! ¡No disparen! Kevin y yo nos escondimos en el comedor de la base cuando entraron."
			if "Kevin" in nombres else "WILMER: ¡Epa, epa! ¡No disparen! Me escondí en el comedor de la base cuando entraron."]
		if Game.heroe.get("id", "alex") != "joluin":
			lineas.append("CÉSAR: Si van para Caracas, voy con ustedes. Mi familia está en Petare. Solo no vas a llegar a ningún lado: yo te cubro.")
		else:
			lineas.append("ÁLEX: Si vamos para Caracas, voy con ustedes. Fui soldado: solos no van a llegar a ningún lado. Yo los cubro.")
		Game.hud.dialogo(lineas)
		Game.hud.aviso("Se unen al grupo: " + ", ".join(nombres))


## [nombre, ruta del modelo]: el otro héroe (si tiene modelo propio) y los de assets/amigos.
func _amigos() -> Array:
	var lista := []
	var mio: String = Game.heroe.get("id", "alex")
	for h in Game.HEROES:
		if h.id != mio:
			var nombre_h := String(h.nombre).get_slice(" ", 0)
			lista.append([nombre_h, h.modelo if h.modelo != "" else Persona.ruta(MODELO_ALEX)])
	var d := DirAccess.open(DIR_AMIGOS)
	if d != null:
		for f in d.get_files():
			var n := f.trim_suffix(".import")
			if n.get_extension().to_lower() in ["glb", "gltf", "fbx"] and lista.size() < MAX_AMIGOS:
				var ruta := DIR_AMIGOS.path_join(n)
				var ya := false
				for l in lista:
					ya = ya or l[1] == ruta
				if not ya:
					lista.append([n.get_basename().replace("_", " ").capitalize(), ruta])
	for c in COMPANEROS:
		if lista.size() < MAX_AMIGOS and ResourceLoader.exists(Persona.ruta(c[1])):
			lista.append([c[0], Persona.ruta(c[1])])
	return lista
