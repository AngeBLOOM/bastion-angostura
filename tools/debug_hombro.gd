extends SceneTree
const Mano := preload("res://scripts/mano_cc.gd")
func _init() -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	var n: Node3D = Mano.crear("bate", "")
	cam.add_child(n)
	await process_frame
	await process_frame
	var h: Node3D = n.get_node("Hombro")
	print("hombro ", h.position)
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	for b in ["R_arm_026", "R_elbow_027", "R_wrist_028"]:
		var i := sk.find_bone(b)
		print(b, " ", n.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(i)).origin)
	var mu: Node3D = n.get_meta("sosten")
	print("muneca ", n.global_transform.affine_inverse() * mu.global_position, " basis ", (n.global_transform.affine_inverse() * mu.global_transform).basis.orthonormalized())
	quit()
