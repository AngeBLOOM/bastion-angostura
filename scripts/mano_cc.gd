extends RefCounted
## Brazo derecho de verdad sosteniendo el arma cuerpo a cuerpo en primera persona.
## Usa el rig de brazos de las MAC-10 (mano cerrada sobre la empuñadura): se esconden las
## metralletas y el brazo izquierdo, y el machete (o bate, hacha, palanca) va dentro del puño.

const RIG := "res://assets/brazos/mac10_fps.glb"
const MANGA_OLIVA := "res://assets/brazos/manga_oliva.png"

## Cómo va cada arma en el puño, en metros y grados respecto a la empuñadura de la MAC-10
## (Y = hacia arriba por el mango, -Z = hacia delante):
## modelo, punto del modelo que queda en el centro del puño, giro (inclinación adelante, vuelta sobre
## el mango, inclinación de lado) y largo deseado (0 = el suyo).
const AJUSTE := {
	"machete": {"modelo": "machete", "agarre": Vector3(0, -0.03, 0), "giro": Vector3(-35, 80, 0), "largo": 0.0},
	"bate": {"modelo": "baseball_bat", "agarre": Vector3(0, -0.17, 0), "giro": Vector3(-30, 0, 0), "largo": 0.85},
	"hacha": {"modelo": "hatchet", "agarre": Vector3(0, 0.0, 0), "giro": Vector3(-30, 90, 0), "largo": 0.45},
	"palanca": {"modelo": "crowbar_01", "agarre": Vector3(0, -0.2, 0), "giro": Vector3(-30, 90, 0), "largo": 0.6},
}

## Devuelve el brazo listo para ponerlo en la vista de la cámara (o un nodo vacío si falta el rig).
static func crear(arma: String, heroe: String) -> Node3D:
	var raiz := Node3D.new()
	if not ResourceLoader.exists(RIG):
		return raiz
	var hombro := Node3D.new()   # el golpe gira el brazo desde el hombro (así no se ve el corte de la manga)
	hombro.name = "Hombro"
	raiz.add_child(hombro)
	var m: Node3D = load(RIG).instantiate()
	m.position = Vector3(0.13, -0.24, -0.62)   # la mano a la derecha, que no tape la mira
	hombro.add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 16384.0
	_manga(m, heroe if heroe != "" else _heroe_actual())
	raiz.set_meta("arma", arma)
	raiz.ready.connect(_posar.bind(raiz, m))
	return raiz


## La manga del color del héroe: verde oliva para Álex (ex soldado) y AJ (braga de la Aviación);
## César Augusto (id "joluin") conserva la chaqueta gris oscuro del rig.
static func _manga(m: Node3D, heroe: String) -> void:
	if heroe == "joluin" or not ResourceLoader.exists(MANGA_OLIVA):
		return
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).skin == null:
			continue
		var base = mi.mesh.surface_get_material(0)
		if base is StandardMaterial3D:
			var mat: StandardMaterial3D = base.duplicate()
			mat.albedo_texture = load(MANGA_OLIVA)
			mi.set_surface_override_material(0, mat)


static func _heroe_actual() -> String:
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null or arbol.root == null:
		return "alex"
	var g: Node = arbol.root.get_node_or_null("Game")
	if g == null or g.heroe.is_empty():
		return "alex"
	return String(g.heroe.get("id", "alex"))


## Ya en escena: congela la pose de agarre, esconde lo que sobra y mete el arma en el puño.
static func _posar(raiz: Node3D, m: Node3D) -> void:
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		var ap: AnimationPlayer = aps[0]
		ap.play(ap.get_animation_list()[0])
		ap.seek(0.2, true)
		ap.pause()
		ap.queue_free()
	for sk in m.find_children("*", "Skeleton3D", true, false):
		var i: int = sk.find_bone("L_arm_02")
		if i >= 0 and not raiz.has_meta("izquierda"):
			sk.set_bone_pose_scale(i, Vector3.ZERO)   # sin brazo izquierdo
		var h: int = sk.find_bone("R_arm_026")
		if h >= 0:
			var p: Vector3 = raiz.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(h)).origin
			var hombro: Node3D = raiz.get_node("Hombro")
			hombro.position = p
			m.position -= p
	var empunadura: Node3D = m.find_child("mac10r_base", true, false)
	for n in m.find_children("mac10*", "Node3D", true, false):
		if n is MeshInstance3D:
			n.visible = false
	if empunadura != null:
		var sosten := Node3D.new()
		sosten.name = "Sosten"
		empunadura.add_child(sosten)
		# El rig está en centímetros: el sostén vuelve a metros y se centra en el cargador (la empuñadura).
		var cargador: MeshInstance3D = empunadura.find_child("mac10r_magazine_Mac-10_0", true, false)
		var centro := Vector3.ZERO
		if cargador != null:
			var t: Transform3D = empunadura.global_transform.affine_inverse() * cargador.global_transform
			var a: AABB = cargador.get_aabb()
			centro = t * Vector3(a.get_center().x, a.end.y - 4.5, a.get_center().z)
		var esc: float = empunadura.global_basis.get_scale().x
		sosten.position = centro
		sosten.scale = Vector3.ONE / maxf(esc, 0.0001)
		var muneca := Node3D.new()   # la muñeca: el arma cae hacia delante al golpear
		sosten.add_child(muneca)
		raiz.set_meta("sosten", muneca)
		poner_arma(raiz, String(raiz.get_meta("arma", "machete")))
		if raiz.has_meta("agarre"):
			_alinear(raiz, muneca)
		if raiz.has_meta("izquierda"):
			_mano_izquierda(raiz, m)
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Cambia lo que lleva en la mano.
static func poner_arma(raiz: Node3D, arma: String) -> void:
	raiz.set_meta("arma", arma)
	if not raiz.has_meta("sosten") or arma == "":
		return
	var sosten: Node3D = raiz.get_meta("sosten")
	for h in sosten.get_children():
		h.queue_free()
	var aj: Dictionary = AJUSTE.get(arma, AJUSTE["machete"])
	var ruta := "res://assets/modelos/%s/%s.gltf" % [aj.modelo, aj.modelo]
	var m: Node3D = load(ruta).instantiate() if ResourceLoader.exists(ruta) else Node3D.new()
	var giro := Node3D.new()
	sosten.add_child(giro)
	giro.add_child(m)
	# Primero gira el arma sobre su mango (Y) y luego la inclina hacia delante (X) o de lado (Z).
	var g: Vector3 = aj.giro * (PI / 180.0)
	giro.basis = Basis.from_euler(Vector3(g.x, 0, g.z)) * Basis.from_euler(Vector3(0, g.y, 0))
	var a := _caja(m)
	var largo := maxf(a.size.x, maxf(a.size.y, a.size.z))
	var esc := 1.0 if float(aj.largo) <= 0.0 else float(aj.largo) / maxf(largo, 0.001)
	giro.basis = giro.basis.scaled(Vector3.ONE * esc)
	m.position = -aj.agarre
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Caja de todas las mallas del modelo, en sus coordenadas.
static func _caja(n: Node3D) -> AABB:
	var caja := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var x: Node = mi
		while x != n and x != null:
			if x is Node3D:
				t = (x as Node3D).transform * t
			x = x.get_parent()
		var a: AABB = t * (mi as MeshInstance3D).get_aabb()
		caja = a if primero else caja.merge(a)
		primero = false
	return caja




## Pone el brazo en la fase f (0..1) del golpe; con f = 0 queda en reposo.
## El brazo gira desde el hombro hacia la izquierda y la muñeca deja caer el arma hacia delante y abajo.
static func aplicar_golpe(raiz: Node3D, f: float) -> void:
	var hombro: Node3D = raiz.get_node_or_null("Hombro")
	if hombro == null or not raiz.has_meta("sosten"):
		return
	var k := sin(clampf(f, 0.0, 1.0) * PI)
	var alza := sin(clampf(f * 2.5, 0.0, 1.0) * PI) * 0.12   # toma impulso al principio
	hombro.rotation = Vector3(alza - k * 0.12, k * 0.5, -k * 0.1)
	var muneca: Node3D = raiz.get_meta("sosten")
	var padre: Node3D = muneca.get_parent()
	if not muneca.has_meta("reposo"):
		muneca.set_meta("reposo", (raiz.global_basis.inverse() * padre.global_basis).orthonormalized())
	# Giro de la muñeca visto desde la cámara: la punta va de arriba hacia delante, abajo y a la izquierda.
	var giro := Basis(Vector3(-0.5, 0.0, 0.6).normalized(), k * 1.9 - alza * 2.0)
	var rel_padre := (raiz.global_basis.inverse() * padre.global_basis).orthonormalized()
	var reposo: Basis = muneca.get_meta("reposo")
	muneca.basis = rel_padre.inverse() * giro * reposo


# --- La mano en la empuñadura de un arma de fuego -------------------------------------------

## Brazos para la pistola, el rifle o la escopeta ya montados (cañón hacia -Z): busca la empuñadura
## y, en las armas largas, el guardamanos para la mano izquierda.
static func armar(raiz: Node3D, id: String) -> Node3D:
	var c := _caja(raiz)
	var l := c.size.z
	var punto := Vector3(c.get_center().x, lerpf(c.position.y, c.end.y, 0.3), c.end.z - l * 0.25)
	var izquierda = null
	# La boca del cañón (si el arma la trae marcada) da la altura del guardamanos.
	var boca: Vector3 = raiz.get_meta("boca", Vector3(c.get_center().x, c.end.y - 0.03, c.position.z))
	match id:
		"rifle":
			punto = Vector3(c.get_center().x, lerpf(c.position.y, c.end.y, 0.38), c.position.z + l * 0.64)
		"escopeta":
			punto = Vector3(c.get_center().x, lerpf(c.position.y, c.end.y, 0.35), c.position.z + l * 0.68)
	if id in ["rifle", "escopeta"]:
		# El puño izquierdo justo debajo del guardamanos, algo más cerca de la boca que de la empuñadura.
		izquierda = Vector3(c.get_center().x, boca.y - 0.065, lerpf(punto.z, boca.z, 0.42))
	return en_arma(raiz, punto, 18.0, izquierda)


## Pone el brazo en un arma ya armada (pistola, escopeta, rifle): el puño se cierra en `agarre`
## (coordenadas del arma, con el cañón hacia -Z) y el mango va inclinado `inclinacion` grados hacia atrás.
static func en_arma(arma: Node3D, agarre: Vector3, inclinacion: float, izquierda = null) -> Node3D:
	var b := crear("", "")
	b.name = "Brazo"
	if izquierda is Vector3:
		b.set_meta("izquierda", izquierda)   # punto del guardamanos para la mano izquierda
	b.set_meta("agarre", Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(inclinacion)), agarre))
	arma.add_child(b)
	return b


## Mueve el brazo entero para que la muñeca quede justo en el agarre.
static func _alinear(b: Node3D, muneca: Node3D) -> void:
	var rel: Transform3D = b.global_transform.affine_inverse() * muneca.global_transform
	rel = rel.orthonormalized()
	var g: Transform3D = b.get_meta("agarre")
	b.transform = g * rel.affine_inverse()


## Rifle y escopeta: la mano izquierda va debajo del guardamanos. Se dobla el brazo izquierdo del rig
## (hombro y codo, como un brazo de verdad) hasta que el puño llega al punto `izquierda` del arma.
static func _mano_izquierda(b: Node3D, m: Node3D) -> void:
	var sks := m.find_children("*", "Skeleton3D", true, false)
	var cargador: MeshInstance3D = m.find_child("mac10l_magazine_Mac-10_0", true, false)
	if sks.is_empty() or cargador == null:
		return
	var sk: Skeleton3D = sks[0]
	var hombro := sk.find_bone("L_arm_02")
	var codo := sk.find_bone("L_elbow_03")
	if hombro < 0 or codo < 0:
		return
	var a_sk := sk.global_transform.affine_inverse()
	# Centro del puño izquierdo (donde estaba la empuñadura de la otra MAC-10), en el espacio del esqueleto.
	var ca: AABB = cargador.get_aabb()
	var puno: Vector3 = a_sk * (cargador.global_transform * Vector3(ca.get_center().x, ca.end.y - 4.5, ca.get_center().z))
	var arma: Node3D = b.get_parent()
	var meta: Vector3 = a_sk * (arma.global_transform * Vector3(b.get_meta("izquierda")))
	var ps: Vector3 = sk.get_bone_global_pose(hombro).origin
	var pc: Vector3 = sk.get_bone_global_pose(codo).origin
	var la := pc.distance_to(ps)
	var lb := puno.distance_to(pc)
	# Si el guardamanos queda más lejos de lo que llega el brazo, el hombro se adelanta (no se ve).
	var sobra := meta.distance_to(ps) - (la + lb) * 0.9
	if sobra > 0.0:
		var mover := (meta - ps).normalized() * sobra
		var g0: Transform3D = sk.get_bone_global_pose(hombro)
		sk.set_bone_global_pose(hombro, Transform3D(g0.basis, g0.origin + mover))
		ps += mover
		pc += mover
		puno += mover
	var d := clampf(meta.distance_to(ps), absf(la - lb) + 0.01, la + lb - 0.01)
	# 1) El codo se abre o se cierra hasta que la distancia hombro-puño sea la que hace falta.
	var u := (pc - ps).normalized()
	var v := (puno - pc).normalized()
	var normal := u.cross(v)
	if normal.length() < 0.0001:
		normal = Vector3.RIGHT
	normal = normal.normalized()
	var actual := acos(clampf((-u).dot(v), -1.0, 1.0))           # ángulo interior del codo ahora
	var quiero := acos(clampf((la * la + lb * lb - d * d) / (2.0 * la * lb), -1.0, 1.0))
	var g_codo: Transform3D = sk.get_bone_global_pose(codo)
	var giro_codo := Basis(normal, actual - quiero)
	sk.set_bone_global_pose(codo, Transform3D(giro_codo * g_codo.basis, g_codo.origin))
	puno = pc + giro_codo * (puno - pc)
	# 2) El hombro gira todo el brazo para que el puño apunte al guardamanos.
	var desde := (puno - ps).normalized()
	var hacia := (meta - ps).normalized()
	var eje := desde.cross(hacia)
	if eje.length() > 0.0001:
		var g_hombro: Transform3D = sk.get_bone_global_pose(hombro)
		var giro := Basis(eje.normalized(), desde.angle_to(hacia))
		sk.set_bone_global_pose(hombro, Transform3D(giro * g_hombro.basis, g_hombro.origin))
