extends SceneTree
## Lista los huesos de un modelo con su posición (en el instante t de su primera animación).
## Uso: godot --headless --path . --script res://tools/huesos.gd -- res://ruta.glb [t]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n: Node3D = load(args[0]).instantiate()
	root.add_child(n)
	var aps := n.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		var ap: AnimationPlayer = aps[0]
		ap.play(ap.get_animation_list()[0])
		ap.seek(float(args[1]) if args.size() > 1 else 0.0, true)
	await process_frame
	for sk in n.find_children("*", "Skeleton3D", true, false):
		print("Esqueleto ", n.get_path_to(sk), " escala ", sk.global_transform.basis.get_scale())
		for i in sk.get_bone_count():
			var t: Transform3D = sk.global_transform * sk.get_bone_global_pose(i)
			print("  %-28s pos=(%.3f, %.3f, %.3f)  -Z=(%.2f, %.2f, %.2f)" % [sk.get_bone_name(i), t.origin.x, t.origin.y, t.origin.z, -t.basis.z.x, -t.basis.z.y, -t.basis.z.z])
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		print("Malla ", n.get_path_to(mi))
	quit()
