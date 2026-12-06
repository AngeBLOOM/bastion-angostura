extends SceneTree
func _initialize() -> void:
	for f in ["swat", "mujer_soldier"]:
		var n: Node = (load("res://assets/personas/%s.gltf" % f) as PackedScene).instantiate()
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var nombres := []
		for i in sk.get_bone_count(): nombres.append(sk.get_bone_name(i))
		print(f, " anims=", ap.get_animation_list().size(), " ", ap.get_animation_list().slice(0, 8), " huesos=", sk.get_bone_count())
		print("   ", nombres.slice(0, 12), " ... ", nombres.slice(54, 62))
		n.free()
	quit()
