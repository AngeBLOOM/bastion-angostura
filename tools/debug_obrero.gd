extends SceneTree
func _init() -> void:
	var n: Node3D = load("res://assets/zombis/zombie_obrero.glb").instantiate()
	root.add_child(n)
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	var p := sk.get_parent()
	while p != null and p != n:
		print("padre ", p.name, " escala ", p.scale, " pos ", p.position)
		p = p.get_parent()
	for nombre in ["mixamorig_Hips_65", "mixamorig_Spine_54", "mixamorig_Head_2", "mixamorig_LeftFoot_59"]:
		var i := sk.find_bone(nombre)
		if i >= 0:
			print(nombre, " rest ", sk.get_bone_rest(i).origin, " escala_rest ", sk.get_bone_rest(i).basis.get_scale(), " global ", sk.get_bone_global_rest(i).origin)
	print("hueso0 ", sk.get_bone_name(0), " rest ", sk.get_bone_rest(0))
	var fbx: Node3D = load("res://assets/zombis/animaciones/" + DirAccess.get_files_at("res://assets/zombis/animaciones")[0].trim_suffix(".import")).instantiate()
	var ap: AnimationPlayer = fbx.find_children("*", "AnimationPlayer", true, false)[0]
	var a := ap.get_animation(ap.get_animation_list()[0])
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
			print("pista pos ", a.track_get_path(t), " k0 ", a.track_get_key_value(t, 0))
		if a.track_get_type(t) == Animation.TYPE_SCALE_3D:
			print("pista escala ", a.track_get_path(t), " k0 ", a.track_get_key_value(t, 0))
	quit()
