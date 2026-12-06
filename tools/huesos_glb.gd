extends SceneTree
func _init() -> void:
	for ruta in OS.get_cmdline_user_args():
		var n: Node3D = load(ruta).instantiate()
		for sk in n.find_children("*", "Skeleton3D", true, false):
			var l := []
			for i in sk.get_bone_count():
				l.append(sk.get_bone_name(i))
			print(sk.name, " ", l)
		for ap in n.find_children("*", "AnimationPlayer", true, false):
			print("anims ", ap.get_animation_list())
		n.free()
	quit()
