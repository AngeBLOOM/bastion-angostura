extends SceneTree
func _initialize() -> void:
	var r := "res://assets/lugares/mcdonalds.glb"
	print("existe ", ResourceLoader.exists(r))
	var ps = load(r)
	print("carga ", ps)
	quit()
