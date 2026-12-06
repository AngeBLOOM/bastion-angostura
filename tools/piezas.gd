extends SceneTree
## Lista las piezas (nodos con malla) de un paquete y su tamaño/posición, para usarlas por separado.
func _init() -> void:
	var n: Node3D = load(OS.get_cmdline_user_args()[0]).instantiate()
	root.add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mi.global_transform * mi.get_aabb()
		if a.size.length() > 0.25:
			print("PIEZA %-40s tam %s centro %s" % [String(mi.get_parent().name) + "/" + String(mi.name), a.size.snapped(Vector3.ONE * 0.01), a.get_center().snapped(Vector3.ONE * 0.1)])
	quit()
