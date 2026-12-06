extends Node3D
## Arbol importado: reproduce en bucle su animacion de viento (con desfase aleatorio) y ajusta el
## recorte de las hojas para que no se "pelen" a distancia (el mipmap baja el alfa bajo 0.5).

@export var velocidad: float = 1.0
@export var umbral_alfa: float = 0.2


func _ready() -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s) as BaseMaterial3D
			if mat and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				mat.alpha_scissor_threshold = umbral_alfa
				mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ap := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or ap.get_animation_list().is_empty():
		return
	var nombre: StringName = ap.get_animation_list()[0]
	ap.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
	ap.speed_scale = velocidad * randf_range(0.85, 1.15)
	ap.play(nombre)
	ap.seek(randf() * ap.current_animation_length, true)
