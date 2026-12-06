extends Node
## Estado global: controles, referencias a la partida, señales compartidas y guardado.

signal zombie_killed(pos: Vector3, kind: String)
signal zombi_muerto(datos: Dictionary)
signal brazo_cortado   # pos, tipo, modelo, cabeza, arma (para las mini misiones)
signal noise(pos: Vector3, radius: float)

const SAVE_PATH := "user://partida.cfg"

const TECLAS := {
	"adelante": [KEY_W, KEY_UP],
	"atras": [KEY_S, KEY_DOWN],
	"izquierda": [KEY_A, KEY_LEFT],
	"derecha": [KEY_D, KEY_RIGHT],
	"saltar": [KEY_SPACE],
	"correr": [KEY_SHIFT],
	"agacharse": [KEY_CTRL, KEY_C],
	"recargar": [KEY_R],
	"usar": [KEY_E],
	"linterna": [KEY_F],
	"curar": [KEY_H],
	"cuchillo": [KEY_V],
	"arma_1": [KEY_1],
	"arma_2": [KEY_2],
	"arma_3": [KEY_3],
	"arma_4": [KEY_4],
	"pausa": [KEY_ESCAPE, KEY_P],
	"vista": [KEY_T],
	"lanzar": [KEY_G],
}

# Referencias de la partida en curso (las asigna main.gd).
var player: Node3D
var world: Node3D
var missions: Node
var encargos: Node
var hordas: Node
var arma_golpe := ""   # arma del último golpe del jugador
var hud: CanvasLayer

var sensibilidad := 0.0025
var heroe := {}   # héroe elegido en el menú (ver HEROES)
var calidad_alta := false
var calidad_ultra := false
var invulnerable := false   # solo para la prueba automática

# Modelos de zombi importados (Mixamo u otros) y sus animaciones.
const DIR_ZOMBIS := "res://assets/zombis"
var zombi_modelos: Array[PackedScene] = []
var zombi_nombres: PackedStringArray = []   # nombre de archivo de cada modelo
var zombi_anims: AnimationLibrary
var _zombis_cargados := false

# Malla de navegación horneada: se reutiliza al reintentar una misión.
var nav_cache := {}   # nivel -> NavigationMesh

# Estadísticas de la partida.
var muertes_zombi := 0
var disparos := 0
var aciertos := 0
var tiempo := 0.0

# Punto de control: estado al empezar la misión actual.
var checkpoint := {}


func _ready() -> void:
	for accion in TECLAS:
		if not InputMap.has_action(accion):
			InputMap.add_action(accion)
		for k in TECLAS[accion]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(accion, ev)
	_boton_raton("disparar", MOUSE_BUTTON_LEFT)
	_boton_raton("apuntar", MOUSE_BUTTON_RIGHT)
	_boton_raton("arma_sig", MOUSE_BUTTON_WHEEL_DOWN)
	_boton_raton("arma_ant", MOUSE_BUTTON_WHEEL_UP)
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		sensibilidad = cfg.get_value("ajustes", "sensibilidad", sensibilidad)
		calidad_alta = cfg.get_value("ajustes", "calidad_alta", calidad_alta)
		calidad_ultra = cfg.get_value("ajustes", "calidad_ultra", calidad_ultra)
	# El acceso directo del escritorio abre con --graficos-bajos: siempre en BAJOS (tarjetas viejas).
	if "--graficos-bajos" in OS.get_cmdline_user_args():
		calidad_alta = false
		calidad_ultra = false


func _boton_raton(accion: String, boton: MouseButton) -> void:
	if not InputMap.has_action(accion):
		InputMap.add_action(accion)
	var ev := InputEventMouseButton.new()
	ev.button_index = boton
	InputMap.action_add_event(accion, ev)


func reiniciar_estadisticas() -> void:
	muertes_zombi = 0
	disparos = 0
	aciertos = 0
	tiempo = 0.0


func nuevo_checkpoint() -> Dictionary:
	return {
		"mision": 0,
		"armas": [],
		"cargador": {},
		"reserva": {},
		"actual": "",
		"botiquines": 1,
		"molotovs": 0,
		"stats": [0, 0, 0, 0.0],
		"v": VERSION_PARTIDA,
	}


func guardar(cp: Dictionary) -> void:
	checkpoint = cp.duplicate(true)
	checkpoint.v = VERSION_PARTIDA
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("partida", "checkpoint", checkpoint)
	cfg.set_value("ajustes", "sensibilidad", sensibilidad)
	cfg.save(SAVE_PATH)


func guardar_ajustes() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("ajustes", "sensibilidad", sensibilidad)
	cfg.set_value("ajustes", "calidad_alta", calidad_alta)
	cfg.set_value("ajustes", "calidad_ultra", calidad_ultra)
	cfg.save(SAVE_PATH)


func cargar() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return {}
	var cp: Dictionary = cfg.get_value("partida", "checkpoint", {})
	if not cp.is_empty() and int(cp.get("v", 1)) < VERSION_PARTIDA:
		if int(cp.get("v", 1)) < 2 and int(cp.get("mision", 0)) >= 7:
			cp.mision = int(cp.mision) + 1
		if int(cp.get("v", 1)) < 3 and int(cp.get("mision", 0)) >= 9:
			cp.mision = int(cp.mision) + 2
		if int(cp.get("v", 1)) < 4:
			# Caracas (0-6), Altamira (7) y La Carlota (8) se corren dos; la vieja parada en Maracay pasa a Angostura.
			var m := int(cp.get("mision", 0))
			cp.mision = m + 2 if m <= 8 else (PRIMERA_ANGOSTURA if m <= 10 else m)
		if int(cp.get("v", 1)) < 5:
			# Entraron "La casa de los Rangel" (3) y "Contrarreloj" (5).
			var m5 := int(cp.get("mision", 0))
			cp.mision = m5 if m5 <= 2 else (4 if m5 == 3 else m5 + 2)
		cp.v = VERSION_PARTIDA
	return cp


func borrar_partida() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	if cfg.has_section("partida"):
		cfg.erase_section("partida")
	cfg.save(SAVE_PATH)


func hacer_ruido(pos: Vector3, radio: float) -> void:
	noise.emit(pos, radio)


# --- Modelos de zombi -----------------------------------------------------------

## Carga los personajes de assets/zombis y las animaciones de assets/zombis/animaciones.
## Las animaciones se reconocen por el nombre del archivo (Zombie Walk, Zombie Attack...).
func cargar_zombis() -> void:
	if _zombis_cargados:
		return
	_zombis_cargados = true
	for f in _archivos_3d(DIR_ZOMBIS):
		var ps = load(DIR_ZOMBIS.path_join(f))
		if ps is PackedScene:
			zombi_modelos.append(ps)
			zombi_nombres.append(f.get_basename().to_lower())
	var lib := AnimationLibrary.new()
	var dir_anim := DIR_ZOMBIS.path_join("animaciones")
	for f in _archivos_3d(dir_anim):
		var nombre := _nombre_animacion(f)
		if nombre == "" or lib.has_animation(nombre):
			continue
		var ps = load(dir_anim.path_join(f))
		if not ps is PackedScene:
			continue
		var inst: Node = ps.instantiate()
		var aps := inst.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			var ap: AnimationPlayer = aps[0]
			var lista := ap.get_animation_list()
			if not lista.is_empty():
				var anim: Animation = ap.get_animation(lista[0]).duplicate(true)
				anim.loop_mode = Animation.LOOP_LINEAR if nombre in ["reposo", "caminar", "correr"] else Animation.LOOP_NONE
				_anclar_cadera(anim)
				lib.add_animation(nombre, anim)
		inst.free()
	if not lib.get_animation_list().is_empty():
		zombi_anims = lib
	print("Zombis importados: %d modelos, animaciones: %s" % [zombi_modelos.size(), lib.get_animation_list()])
	for a in lib.get_animation_list():
		print("   avance de '%s': %.2f alturas de cadera/s" % [a, lib.get_animation(a).get_meta("vel_rel", 0.0)])


func _archivos_3d(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		var n := f.trim_suffix(".import").trim_suffix(".remap")
		if n.get_extension().to_lower() in ["fbx", "glb", "gltf"] and not n in out:
			out.append(n)
	return out


func _nombre_animacion(archivo: String) -> String:
	var n := archivo.to_lower()
	for par in [["idle", "reposo"], ["walk", "caminar"], ["run", "correr"], ["attack", "atacar"],
			["bit", "atacar"], ["punch", "atacar"], ["death", "morir"], ["dying", "morir"],
			["die", "morir"], ["scream", "gritar"], ["roar", "gritar"]]:
		if par[0] in n:
			return par[1]
	return ""


## Cuánto avanza la animación por segundo, medido en "alturas de cadera" (antes de anclarla). Sirve
## para que los pies no patinen: la animación se acelera o frena según lo que el zombi avanza de verdad.
static func medir_avance(anim: Animation) -> void:
	if anim.has_meta("vel_rel"):
		return
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D or anim.track_get_key_count(t) < 2:
			continue
		var hueso := str(anim.track_get_path(t).get_concatenated_subnames()).to_lower()
		if not (hueso.ends_with("hips") or "hip" in hueso or "pelvis" in hueso):
			continue
		var a: Vector3 = anim.track_get_key_value(t, 0)
		var b: Vector3 = anim.track_get_key_value(t, anim.track_get_key_count(t) - 1)
		var dur := anim.track_get_key_time(t, anim.track_get_key_count(t) - 1) - anim.track_get_key_time(t, 0)
		if absf(a.y) > 0.0001 and dur > 0.05:
			anim.set_meta("vel_rel", Vector2(b.x - a.x, b.z - a.z).length() / dur / absf(a.y))
		return


## Quita el desplazamiento horizontal de la cadera para que la animación no "avance" sola.
func _anclar_cadera(anim: Animation) -> void:
	medir_avance(anim)
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var hueso := str(anim.track_get_path(t).get_concatenated_subnames()).to_lower()
		if not hueso.ends_with("hips"):
			continue
		if anim.track_get_key_count(t) == 0:
			continue
		var p0: Vector3 = anim.track_get_key_value(t, 0)
		for k in anim.track_get_key_count(t):
			var p: Vector3 = anim.track_get_key_value(t, k)
			anim.track_set_key_value(t, k, Vector3(p0.x, p.y, p0.z))


# --- Modelos 3D de Poly Haven ------------------------------------------------------

var _escenas := {}

# Piezas sobrantes de algunos modelos (variantes, cargadores sueltos, balas).
const SOBRANTES := {
	"service_pistol": ["pistol_b", "slide_b", "hammer_b", "trigger_b", "magazine_loaded", "magazine_empty", "bullet"],
	"bolt_action_rifle_7_62": ["bullet_54mm", "bolt_b"],
}


## Instancia un modelo de assets/modelos/<nombre>/<nombre>.gltf (cacheado).
func modelo(nombre: String) -> Node3D:
	if not _escenas.has(nombre):
		var ruta := nombre if nombre.begins_with("res://") else "res://assets/modelos/%s/%s.gltf" % [nombre, nombre]
		_escenas[nombre] = load(ruta) if ResourceLoader.exists(ruta) else null
	var ps: PackedScene = _escenas[nombre]
	if ps == null:
		return Node3D.new()
	var n: Node3D = ps.instantiate()
	for sufijo in SOBRANTES.get(nombre, []):
		for mi in n.find_children("*" + sufijo, "MeshInstance3D", true, false):
			mi.queue_free()
	return n



## Caja que envuelve todas las mallas de un nodo, en sus coordenadas locales.
func aabb_de(raiz: Node3D) -> AABB:
	var caja := AABB()
	var primero := true
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var x: Node = mi
		while x != raiz and x != null:
			if x is Node3D:
				t = (x as Node3D).transform * t
			x = x.get_parent()
		var a: AABB = t * (mi as MeshInstance3D).get_aabb()
		caja = a if primero else caja.merge(a)
		primero = false
	return caja


# --- Héroes -------------------------------------------------------------------

## Héroes jugables. "modelo" vacío = sin modelo 3D (se muestra solo la ficha).
const HEROES := [
	{"id": "alex", "nombre": "Álex Moreno", "modelo": "res://assets/personas/adventurer.gltf",
		"historia": "Exsoldado de la FANB. Desertó cuando le ordenaron disparar contra los que huían del Guaire.",
		"ventaja": "+25 de salud máxima", "vida": 25.0, "velocidad": 1.0, "municion": 1.0},
	# César Augusto se llamaba Joluin: el id sigue siendo "joluin" para que las partidas guardadas carguen.
	{"id": "joluin", "nombre": "César Augusto", "modelo": "res://assets/heroes/joluin.glb",
		"historia": "Estudiante de la UCV, criado en Petare. Conoce cada callejón de Caracas.",
		"ventaja": "Corre un 15 % más rápido y se cansa menos", "vida": 0.0, "velocidad": 1.15, "municion": 1.0},
	{"id": "aj", "nombre": "AJ", "modelo": "res://assets/personas/propios/aj.glb", "mujer": true,
		"historia": "Ex teniente e ingeniera de la Aviación. En una comisión de pruebas algo salió mal y perdió a su mejor amigo. Pidió la baja y no ha vuelto a hablar de eso.",
		"ventaja": "Ingeniera: usa y repara todo el doble de rápido, y recarga más rápido", "vida": 0.0, "velocidad": 1.0,
		"municion": 1.0, "uso": 0.5, "recarga": 0.75},
]


## Con una heroína, lo que le dicen a ella va en femenino (las voces de ambas versiones están generadas).
const FEMENINO := [["chamo", "chama"], ["Solo no vas", "Sola no vas"], [", mijo.", ", mija."]]


func texto_heroe(linea: String) -> String:
	if not heroe.get("mujer", false):
		return linea
	for par in FEMENINO:
		linea = linea.replace(par[0], par[1])
	return linea


func heroe_por_id(id: String) -> Dictionary:
	for h in HEROES:
		if h.id == id:
			return h
	return HEROES[0]


# --- Niveles ----------------------------------------------------------------------

## La historia: Maracay (misiones 0-1, día noventa: la plaga apenas llega) -> Caracas (2-8, perdida hace tres
## meses) -> Altamira (9) -> La Carlota (10) -> Angostura, Ciudad Bolívar (11-13).
const PRIMERA := {"maracay": 0, "caracas": 2, "altamira": 11, "carlota": 12, "angostura": 13}
const PRIMERA_ANGOSTURA := 13
const TOTAL_MISIONES := 16
const VERSION_PARTIDA := 5   # 2: Altamira y La Carlota; 3: parada en Maracay; 4: empieza en Maracay; 5: más Caracas


func nivel_de(mision: int) -> String:
	var nivel := "maracay"
	var mejor := -1
	for n in PRIMERA:
		if mision >= PRIMERA[n] and PRIMERA[n] > mejor:
			mejor = PRIMERA[n]
			nivel = n
	return nivel


func primera_mision(nivel: String) -> int:
	return PRIMERA.get(nivel, 0)



# --- Animaciones del héroe (tercera persona) -----------------------------------------

var heroe_anims: AnimationLibrary
var _heroe_cargado := false


## Animaciones Mixamo de assets/heroes/animaciones (Rifle Idle, Walk, Run...).
## Si no hay, se usa la caminata del maniquí.
func cargar_animaciones_heroe() -> void:
	if _heroe_cargado:
		return
	_heroe_cargado = true
	var lib := AnimationLibrary.new()
	var fuentes: Array = []
	var dir_anim := "res://assets/heroes/animaciones"
	for f in _archivos_3d(dir_anim):
		fuentes.append(dir_anim.path_join(f))
	if ResourceLoader.exists("res://assets/heroes/maniqui.fbx"):
		fuentes.append("res://assets/heroes/maniqui.fbx")
	for ruta in fuentes:
		var n: String = String(ruta).get_file().to_lower()
		var nombre := ""
		for par in [["idle", "reposo"], ["walk", "caminar"], ["maniqui", "caminar"], ["run", "correr"],
				["fir", "disparar"], ["shoot", "disparar"], ["death", "morir"], ["dying", "morir"]]:
			if par[0] in n:
				nombre = par[1]
				break
		if nombre == "" or lib.has_animation(nombre):
			continue
		var ps = load(ruta)
		if not ps is PackedScene:
			continue
		var inst: Node = ps.instantiate()
		var aps := inst.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty() and not (aps[0] as AnimationPlayer).get_animation_list().is_empty():
			var ap: AnimationPlayer = aps[0]
			var anim: Animation = ap.get_animation(ap.get_animation_list()[0]).duplicate(true)
			anim.loop_mode = Animation.LOOP_LINEAR if nombre != "morir" else Animation.LOOP_NONE
			_anclar_cadera(anim)
			lib.add_animation(nombre, anim)
		inst.free()
	if not lib.get_animation_list().is_empty():
		heroe_anims = lib


## Escala y apoya en el suelo un personaje usando sus huesos.
func ajustar_altura(m: Node3D, referencia: Node3D, altura: float) -> void:
	var esqueletos := m.find_children("*", "Skeleton3D", true, false)
	var mini := Vector3.INF
	var maxi := -Vector3.INF
	if esqueletos.is_empty():
		var a := aabb_de(m)
		mini = a.position
		maxi = a.end
	else:
		var sk: Skeleton3D = esqueletos[0]
		var inv := referencia.global_transform.affine_inverse() * sk.global_transform
		for i in sk.get_bone_count():
			var p := inv * sk.get_bone_global_pose(i).origin
			mini = mini.min(p)
			maxi = maxi.max(p)
		maxi.y += (maxi.y - mini.y) * 0.07
	var alto := maxf(maxi.y - mini.y, 0.001)
	var esc := altura / alto
	m.scale *= esc
	var centro := (mini + maxi) / 2
	m.position += Vector3(-centro.x, -mini.y, -centro.z) * esc



# --- Dificultad progresiva --------------------------------------------------------------

## Misión desde la que aparece cada zombi raro (antes solo salen los básicos).
const DESBLOQUEO := {"obrero": 1, "rastrero": 2, "exploradora": 2, "esqueleto": 3, "calabaza": 5, "bombardero": 6}
## Misión desde la que aparecen corredores y brutos sueltos.
const DESDE_CORREDOR := 2
const DESDE_BRUTO := 4


func mision_actual() -> int:
	if missions != null:
		return missions.offset + missions.mi
	return int(checkpoint.get("mision", 0))


## 0 al empezar la historia, 1 en la última misión.
func intensidad() -> float:
	return clampf(mision_actual() / float(TOTAL_MISIONES - 1), 0.0, 1.0)


func desbloqueado(modelo: String) -> bool:
	for clave in DESBLOQUEO:
		if clave in modelo:
			return mision_actual() >= DESBLOQUEO[clave]
	return true



## Cuántos zombis puede haber a la vez: pocos al principio, más hacia el final.
func max_zombis() -> int:
	return int(lerpf(14.0, 30.0, intensidad()))
