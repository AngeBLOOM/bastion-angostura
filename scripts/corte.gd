extends SkeletonModifier3D
## Brazos cortados: después de la animación encoge el hueso del brazo para que desaparezca del cuerpo
## (la animación lo vuelve a poner en cada fotograma, por eso va como modificador del esqueleto).

var huesos: Array[int] = []


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for b in huesos:
		sk.set_bone_pose_scale(b, Vector3.ONE * 0.001)
