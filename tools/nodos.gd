extends SceneTree
## Lista los nodos de malla de un modelo. Uso: godot --headless --path . --script res://tools/nodos.gd -- nombre

func _init() -> void:
	for nombre in OS.get_cmdline_user_args():
		var ruta: String = nombre if nombre.begins_with("res://") else "res://assets/modelos/%s/%s.gltf" % [nombre, nombre]
		var n: Node3D = load(ruta).instantiate()
		print("== ", nombre)
		for mi in n.find_children("*", "Node3D", true, false):
			var extra := ""
			if mi is MeshInstance3D:
				var a: AABB = mi.get_aabb()
				extra = "aabb_pos=%s tam=%s" % [a.position, a.size]
			print("  %s  pos=%s  %s" % [n.get_path_to(mi), mi.position, extra])
		n.free()
	quit()
