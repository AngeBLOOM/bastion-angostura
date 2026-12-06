extends SceneTree
func _init() -> void:
	var m: Node3D = load(OS.get_cmdline_user_args()[0]).instantiate()
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat = mi.mesh.surface_get_material(i)
			print(mi.name, " sup ", i, " ", mat.resource_name if mat else "-", " tex ", mat.albedo_texture.resource_path if mat and mat is StandardMaterial3D and mat.albedo_texture else "", " color ", mat.albedo_color if mat is StandardMaterial3D else "")
	quit()
