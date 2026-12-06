extends SceneTree
const Mano := preload("res://scripts/mano_cc.gd")
func _init() -> void:
	for a in ["machete", "baseball_bat", "hatchet", "crowbar_01"]:
		var m: Node3D = load("res://assets/modelos/%s/%s.gltf" % [a, a]).instantiate()
		print(a, " ", Mano._caja(m))
		m.free()
	quit()
