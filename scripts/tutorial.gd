extends CanvasLayer
## Tutorial de controles al empezar la historia (Maracay, misión 1): un cartel arriba dice qué probar y se
## marca solo cuando el jugador lo hace. Los pasos de armas esperan a que tenga la pistola. [Enter] lo salta.

const PASOS := [
	{"texto": "Muévete con  [W] [A] [S] [D]  y mira con el ratón", "hecho": "mover"},
	{"texto": "Corre manteniendo  [Shift]  (gasta la barra amarilla)", "hecho": "correr"},
	{"texto": "Agáchate con  [Ctrl]  o  [C]: así te ven desde menos lejos", "hecho": "agachar"},
	{"texto": "Salta con  [Espacio]", "hecho": "saltar"},
	{"texto": "Enciende o apaga la linterna con  [F]", "hecho": "linterna"},
	{"texto": "Mantén  [Tab]  para ver el mapa y lo que llevas", "hecho": "mapa"},
	{"texto": "Saca el machete con  [V]  y golpea con  [Clic izquierdo]", "hecho": "machete"},
	{"texto": "Busca la pistola del taller del Hangar 2 para seguir...", "hecho": "tener_pistola"},
	{"texto": "Cambia de arma con  [1] [2] [3] [4]  o la rueda del ratón: saca la pistola", "hecho": "pistola"},
	{"texto": "Apunta con  [Clic derecho]  y dispara con  [Clic izquierdo]", "hecho": "disparar"},
	{"texto": "Recarga con  [R]", "hecho": "recargar"},
	{"texto": "Mantén  [E]  para usar cosas y hablar con la gente.  [H]  te cura con un botiquín", "hecho": "usar"},
]

var paso := 0
var _panel: PanelContainer
var _texto: Label
var _cuenta: Label
var _t_listo := 0.0
var _disparos0 := 0
var _pos0 := Vector3.ZERO


func _ready() -> void:
	layer = 5
	_panel = PanelContainer.new()
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.02, 0.02, 0.03, 0.78)
	fondo.border_color = Color(1.0, 0.8, 0.3, 0.9)
	fondo.set_border_width_all(2)
	fondo.set_corner_radius_all(6)
	fondo.content_margin_left = 18
	fondo.content_margin_right = 18
	fondo.content_margin_top = 8
	fondo.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", fondo)
	var caja := VBoxContainer.new()
	_panel.add_child(caja)
	_cuenta = Label.new()
	_cuenta.add_theme_font_size_override("font_size", 14)
	_cuenta.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	caja.add_child(_cuenta)
	_texto = Label.new()
	_texto.add_theme_font_size_override("font_size", 20)
	caja.add_child(_texto)
	add_child(_panel)
	_mostrar()


func _mostrar() -> void:
	if paso >= PASOS.size():
		Game.hud.aviso("¡Tutorial completo! Ya sabes lo básico. Consulta los controles en el menú cuando quieras.")
		queue_free()
		return
	_cuenta.text = "TUTORIAL  %d / %d          [Enter] saltar tutorial" % [paso + 1, PASOS.size()]
	_texto.text = PASOS[paso].texto
	_texto.add_theme_color_override("font_color", Color(1, 1, 1))
	var j := Game.player
	if j != null:
		_disparos0 = Game.disparos
		_pos0 = j.global_position


func _process(delta: float) -> void:
	# A la izquierda, debajo de la misión: arriba al centro salen los avisos y se montaban encima.
	_panel.position = Vector2(24.0, 190.0)
	if Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER):
		queue_free()
		return
	var j := Game.player
	if j == null or j.muerto or paso >= PASOS.size():
		return
	if _t_listo > 0.0:
		# Pausita con la marca verde antes del siguiente paso.
		_t_listo -= delta
		if _t_listo <= 0.0:
			paso += 1
			_mostrar()
		return
	if _cumplido(PASOS[paso].hecho, j):
		_texto.text = "✓  " + PASOS[paso].texto
		_texto.add_theme_color_override("font_color", Color(0.45, 1.0, 0.5))
		Sfx.play("recoger", -6.0, 1.4)
		_t_listo = 1.1


func _cumplido(que: String, j: Node) -> bool:
	match que:
		"mover":
			return j.global_position.distance_to(_pos0) > 3.0
		"correr":
			return Input.is_action_pressed("correr") and Vector2(j.velocity.x, j.velocity.z).length() > 6.0
		"agachar":
			return j.agachado
		"saltar":
			return Input.is_action_just_pressed("saltar")
		"linterna":
			return Input.is_action_just_pressed("linterna")
		"mapa":
			return Input.is_physical_key_pressed(KEY_TAB)
		"machete":
			return Input.is_action_just_pressed("cuchillo")
		"tener_pistola":
			return "pistola" in j.armas
		"pistola":
			return Input.is_action_just_pressed("arma_1") or Input.is_action_just_pressed("arma_sig") 				or Input.is_action_just_pressed("arma_ant")
		"disparar":
			return Game.disparos > _disparos0
		"recargar":
			return Input.is_action_just_pressed("recargar")
		"usar":
			return Input.is_action_pressed("usar") or Input.is_action_just_pressed("curar")
	return false
