extends SceneTree
func _initialize() -> void:
	var n: Node3D = (load("res://farmadetodo/Farmadetodo.tscn") as PackedScene).instantiate()
	root.add_child(n)
	await process_frame
	for sb in n.get_node("Edificio").find_children("COL_*", "StaticBody3D", false, false):
		for cs in sb.find_children("*", "CollisionShape3D", true, false):
			var s = cs.shape
			var extra := ""
			if s is BoxShape3D: extra = str(s.size)
			elif s is ConvexPolygonShape3D:
				var a := AABB(s.points[0], Vector3.ZERO)
				for p in s.points: a = a.expand(p)
				extra = "conv " + str(a.position.snapped(Vector3.ONE*0.1)) + " " + str(a.size.snapped(Vector3.ONE*0.1))
			print(sb.name, " ", cs.global_position.snapped(Vector3.ONE*0.1), " ", extra)
	for c in ["Vehiculos", "Arboles", "Luces_Interior"]:
		var x = n.get_node_or_null(c)
		if x: print(c, " ", x.get_child_count())
	var sp = n.get_node_or_null("Spawn_Jugador")
	if sp: print("spawn ", sp.global_position, " ", sp.global_rotation)
	quit()
