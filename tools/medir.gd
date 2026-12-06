extends SceneTree
## Imprime el tamaño (AABB) de cada modelo de assets/modelos.
## Uso: godot --headless --path . --script res://tools/medir.gd

func _init() -> void:
	var d := DirAccess.open("res://assets/modelos")
	for carpeta in d.get_directories():
		var ruta := "res://assets/modelos/%s/%s.gltf" % [carpeta, carpeta]
		var ps = load(ruta)
		if not ps is PackedScene:
			print("NO CARGA ", ruta)
			continue
		var n: Node3D = ps.instantiate()
		var caja := AABB()
		var primero := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var t: Transform3D = _global(mi, n)
			var a: AABB = t * mi.get_aabb()
			caja = a if primero else caja.merge(a)
			primero = false
		print("%-28s tam=(%.2f, %.2f, %.2f) min=(%.2f, %.2f, %.2f)" % [carpeta, caja.size.x, caja.size.y, caja.size.z, caja.position.x, caja.position.y, caja.position.z])
		n.free()
	quit()


func _global(nodo: Node, raiz: Node) -> Transform3D:
	var t := Transform3D()
	var x := nodo
	while x != raiz and x != null:
		if x is Node3D:
			t = (x as Node3D).transform * t
		x = x.get_parent()
	return t
