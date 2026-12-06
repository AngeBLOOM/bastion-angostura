extends SceneTree
func _initialize() -> void:
	for f in ["wilmer", "enfermero"]:
		var r := "res://assets/personas/propios/%s.glb" % f
		print(f, " existe=", ResourceLoader.exists(r))
		var ps = load(r)
		if ps == null:
			print("  no carga")
			continue
		var n: Node = ps.instantiate()
		root.add_child(n)
		var aps := n.find_children("*", "AnimationPlayer", true, false)
		print("  aps ", aps.size(), " ", (aps[0] as AnimationPlayer).get_animation_list() if aps.size() > 0 else [])
		var sk := n.find_children("*", "Skeleton3D", true, false)
		print("  esqueletos ", sk.size(), " huesos ", sk[0].get_bone_count() if sk.size() > 0 else 0, " mallas ", n.find_children("*", "MeshInstance3D", true, false).map(func(m): return m.name))
	quit()
