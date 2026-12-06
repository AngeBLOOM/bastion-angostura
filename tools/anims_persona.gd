extends SceneTree
## Mide cuánto avanzan los pies en Walk/Run de los personajes Quaternius (m/s a escala del modelo).
var n: Node3D
var sk: Skeleton3D
var ap: AnimationPlayer
var rel := Transform3D()
var cola := ["Walk", "Run", "Run_Shoot"]
var k := -1
var maxsep := 0.0
var an := ""

func _initialize() -> void:
	n = (load("res://assets/personas/worker.gltf") as PackedScene).instantiate()
	root.add_child(n)
	sk = n.find_children("*", "Skeleton3D", true, false)[0]
	ap = n.find_children("*", "AnimationPlayer", true, false)[0]

func _process(_d: float) -> bool:
	if k >= 0:
		var a := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Foot.L")).origin
		var b := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Foot.R")).origin
		maxsep = maxf(maxsep, Vector2(a.x - b.x, a.z - b.z).length())
	k += 1
	if an == "" or k > 40:
		if an != "":
			var h := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin).y
			print(an, " len ", ap.get_animation(an).length, " sep ", maxsep, " head ", h, " speed ", 2.0 * maxsep / ap.get_animation(an).length)
		if cola.is_empty():
			return true
		an = cola.pop_front()
		ap.play(an)
		maxsep = 0.0
		k = -1
		return false
	ap.seek(ap.get_animation(an).length * k / 40.0, true)
	return false
