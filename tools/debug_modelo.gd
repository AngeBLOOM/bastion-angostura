extends SceneTree
## Imprime cajas, escalas y huesos de un modelo (para depurar tamaños).
func _init() -> void:
	for ruta in OS.get_cmdline_user_args():
		var n: Node3D = load(ruta).instantiate()
		root.add_child(n)
		print("== ", ruta)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			print("  malla ", mi.name, " aabb ", mi.get_aabb().size, " global_scale ", mi.global_transform.basis.get_scale(), " skin ", mi.skin != null)
		for sk in n.find_children("*", "Skeleton3D", true, false):
			print("  esqueleto ", sk.name, " huesos ", sk.get_bone_count(), " escala ", sk.global_transform.basis.get_scale(), " b0..4 ", [sk.get_bone_name(0), sk.get_bone_name(1), sk.get_bone_name(2), sk.get_bone_name(3)])
		for ap in n.find_children("*", "AnimationPlayer", true, false):
			var a: Animation = ap.get_animation(ap.get_animation_list()[0])
			print("  ap root ", ap.root_node, " pista0 ", a.track_get_path(0), " pista5 ", a.track_get_path(min(5, a.get_track_count() - 1)))
	quit()
