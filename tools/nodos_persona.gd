extends SceneTree
func _initialize() -> void:
	var n: Node3D = (load("res://assets/personas/swat.gltf") as PackedScene).instantiate()
	root.add_child(n)
	_ver(n, 0)
	quit()
func _ver(x: Node, d: int) -> void:
	var extra := ""
	if x is MeshInstance3D: extra = " skin=%s skel=%s pos=%s" % [x.skin != null, x.skeleton, x.transform]
	if x is BoneAttachment3D: extra = " bone=" + x.bone_name
	print("  ".repeat(d), x.name, " <", x.get_class(), ">", extra)
	for c in x.get_children(): _ver(c, d + 1)
