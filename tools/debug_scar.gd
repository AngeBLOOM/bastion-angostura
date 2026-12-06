extends SceneTree
func _init() -> void:
	var t := float(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 0.0
	var m: Node3D = load("res://assets/brazos/scar_fps.glb").instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	ap.play(ap.get_animation_list()[0])
	ap.seek(t, true)
	ap.pause()
	await process_frame
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	for b in ["ROOT_05", "shoulder.R_032", "hand.R_037", "hand.L_011", "upper_arm.L_07"]:
		var i := sk.find_bone(b)
		if i < 0:
			for k in sk.get_bone_count():
				if sk.get_bone_name(k).begins_with(b.split("_")[0]):
					i = k
					break
		print(b, " ", sk.get_bone_name(i), " ", (sk.global_transform * sk.get_bone_global_pose(i)).origin)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mi.global_transform * mi.get_aabb()
		print(m.get_path_to(mi), " ", a, " skin=", mi.skin != null)
	for n in m.find_children("*", "Node3D", true, false):
		if n.get_child_count() > 0 and not n is Skeleton3D:
			print("nodo ", m.get_path_to(n), " ", n.global_position, " esc ", n.global_basis.get_scale())
	quit()
