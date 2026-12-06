extends RefCounted
## Personas animadas (Quaternius "Ultimate Modular Men", en res://assets/personas): amigos que disparan,
## sobrevivientes que caminan y saludan, heridos que hay que escoltar. Todas traen las mismas 24
## animaciones; aquí se traducen a nombres del juego y se ajusta su velocidad para que no patinen.

const DIR := "res://assets/personas"
const ANIMS := {
	"reposo": "Idle", "neutral": "Idle_Neutral", "caminar": "Walk", "correr": "Run",
	"reposo_arma": "Idle_Gun", "apuntar": "Idle_Gun_Pointing", "disparar": "Idle_Gun_Shoot",
	"correr_disparando": "Run_Shoot", "saludar": "Wave", "usar": "Interact", "golpe": "HitRecieve",
	"morir": "Death",
}
const SIN_BUCLE := ["Death", "HitRecieve", "Wave", "Interact", "Gun_Shoot"]
# Lo que avanzan los pies en cada animación (m/s, medido con tools/anims_persona.gd).
const VEL_CAMINAR := 1.35
const VEL_CORRER := 2.6
const ALTURA := 1.86


static func es_persona(ruta: String) -> bool:
	return ruta.begins_with(DIR)


## Primero los personajes propios (tools/blender_personajes.py), si no los originales de Quaternius.
static func ruta(nombre: String) -> String:
	var propio := DIR.path_join("propios/%s.glb" % nombre)
	if ResourceLoader.exists(propio):
		return propio
	return DIR.path_join(nombre + ".gltf")


## Monta el modelo dentro de `padre` (frente hacia -Z) y devuelve su AnimationPlayer.
## Sin arma, se esconde la pistola que traen el SWAT y el de traje.
static func montar(padre: Node3D, nombre_o_ruta: String, con_arma := false, altura := ALTURA) -> AnimationPlayer:
	var r := nombre_o_ruta if nombre_o_ruta.begins_with("res://") else ruta(nombre_o_ruta)
	var m: Node3D = Game.modelo(r)
	padre.add_child(m)
	m.rotation.y = PI   # los modelos miran a +Z; en el juego el frente es -Z
	m.scale = Vector3.ONE * (altura / ALTURA)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Pistol" and not con_arma:
			mi.visible = false
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Game.calidad_alta \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if con_arma:
		_dar_pistola(m)
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		return null
	var ap: AnimationPlayer = aps[0]
	for a in ap.get_animation_list():
		ap.get_animation(a).loop_mode = Animation.LOOP_NONE if a in SIN_BUCLE else Animation.LOOP_LINEAR
	return ap


## Pone una animación del juego ("caminar", "disparar"...) con su fundido. Si es de moverse, ajusta la
## velocidad a la del cuerpo para que los pies no resbalen.
static func animar(ap: AnimationPlayer, que: String, vel := 0.0, fundido := 0.2) -> void:
	if ap == null:
		return
	var nombre: String = ANIMS.get(que, que)
	if not ap.has_animation(nombre):
		return
	if ap.current_animation != nombre:
		ap.play(nombre, fundido)
	match que:
		"caminar":
			ap.speed_scale = clampf(vel / VEL_CAMINAR, 0.5, 1.8)
		"correr", "correr_disparando":
			ap.speed_scale = clampf(vel / VEL_CORRER, 0.7, 2.8)
		_:
			ap.speed_scale = 1.0


## Lo normal según la velocidad: quieto, caminando o corriendo.
static func moverse(ap: AnimationPlayer, vel: float, quieto := "reposo") -> void:
	if vel > 3.2:
		animar(ap, "correr", vel)
	elif vel > 0.35:
		animar(ap, "caminar", vel)
	else:
		animar(ap, quieto)


## Copia la pistola del SWAT (malla con piel) al esqueleto de otro personaje: todos comparten huesos.
static func _dar_pistola(m: Node3D) -> void:
	if not m.find_children("Pistol", "MeshInstance3D", true, false).is_empty():
		return
	if not Game.has_meta("pistola_persona"):
		var swat: Node3D = Game.modelo(ruta("swat"))
		var lista := swat.find_children("Pistol", "MeshInstance3D", true, false)
		Game.set_meta("pistola_persona", [(lista[0] as MeshInstance3D).mesh, (lista[0] as MeshInstance3D).skin] if not lista.is_empty() else [])
		swat.free()
	var datos: Array = Game.get_meta("pistola_persona")
	var esq := m.find_children("*", "Skeleton3D", true, false)
	if datos.is_empty() or esq.is_empty():
		return
	var p := MeshInstance3D.new()
	p.name = "Pistol"
	p.mesh = datos[0]
	p.skin = datos[1]
	esq[0].add_child(p)
	p.skeleton = NodePath("..")



## Deja la pose actual como malla fija (sin esqueleto ni animación): para los muertos, que no se mueven
## y así no cuestan como un personaje animado.
static func congelar(raiz: Node3D) -> void:
	if not is_instance_valid(raiz):
		return
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.skin == null or not m.visible:
			continue
		var fija := MeshInstance3D.new()
		fija.mesh = m.bake_mesh_from_current_skeleton_pose()
		for s in fija.mesh.get_surface_count():
			fija.set_surface_override_material(s, m.get_active_material(s))   # la malla horneada viene sin colores
		fija.cast_shadow = m.cast_shadow
		raiz.add_child(fija)
		fija.global_transform = m.global_transform
	for hijo in raiz.get_children():
		if not (hijo is MeshInstance3D and (hijo as MeshInstance3D).skin == null and hijo.get_parent() == raiz):
			hijo.queue_free()
