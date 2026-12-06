extends SceneTree
func _init() -> void:
	var esc: Node3D = (load("res://farmadetodo/Farmadetodo.tscn") as PackedScene).instantiate()
	var ed: Node3D = esc.get_node("Edificio")
	for n in ed.get_children():
		var extra := ""
		if n is MeshInstance3D:
			var a: AABB = n.transform * n.get_aabb()
			extra = "desde=%s hasta=%s" % [a.position.snapped(Vector3.ONE * 0.1), a.end.snapped(Vector3.ONE * 0.1)]
		elif n is Label3D:
			extra = "LABEL '%s' pos=%s" % [n.text, n.position]
		print(n.name, " ", n.get_class(), " ", extra)
	quit()
