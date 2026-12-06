extends SceneTree
func _init() -> void:
	var esc: Node3D = (load("res://farmadetodo/Farmadetodo.tscn") as PackedScene).instantiate()
	root.add_child(esc)
	esc.position = Vector3(84.0, 0.0, -80.0)
	await process_frame
	for cs in esc.find_children("*", "CollisionShape3D", true, false):
		var s = cs.shape
		if not String(cs.get_parent().name).begins_with("COL_"):
			continue
		var bb := AABB()
		var pts: PackedVector3Array = s.points
		for k in pts.size():
			var q: Vector3 = cs.global_transform * pts[k]
			bb = AABB(q, Vector3.ZERO) if k == 0 else bb.expand(q)
		print(cs.get_parent().name, " desde=", bb.position.snapped(Vector3.ONE * 0.1), " hasta=", bb.end.snapped(Vector3.ONE * 0.1))
	quit()
