extends SceneTree
func _init() -> void:
	for f in DirAccess.get_files_at("res://assets/zombis"):
		if not (f.ends_with(".fbx") or f.ends_with(".glb")):
			continue
		var n: Node3D = load("res://assets/zombis/" + f).instantiate()
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var l := []
		for i in sk.get_bone_count():
			var b := sk.get_bone_name(i).to_lower()
			if "arm" in b or "shoulder" in b or "clav" in b or "elbow" in b:
				l.append(sk.get_bone_name(i))
		print(f, " ", l)
		n.free()
	quit()
