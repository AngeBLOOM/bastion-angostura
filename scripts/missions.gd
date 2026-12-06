extends Node
## Historia y misiones: objetivos encadenados, oleadas, población de zombis y helicóptero final.

signal mision_iniciada(indice: int)
signal mision_fallida(motivo: String)
signal partida_ganada
signal fin_de_nivel(siguiente: int)

const InteractableScript := preload("res://scripts/interactable.gd")
const ZombieScript := preload("res://scripts/zombie.gd")
const CivilScript := preload("res://scripts/civil.gd")

var world: Node3D
var misiones: Array = []
var mi := 0
var offset := 0   # índice global de la primera misión de este nivel
var oi := -1
var obj: Dictionary = {}
var contador := 0
var cronometro := 0.0
var activa := false
var terminada := false

var _pickups: Array = []
var _interactuable: Node = null
var _t_oleada := 0.0
var _t_director := 0.0
var _helicoptero: Node3D
var _rotor: Node3D
var _audio_heli: AudioStreamPlayer3D
var _aterrizado := false
var _t_oleada_m := 0.0
var _respiro := 0.0
var _disparos_al_empezar := 0
var _escoltados: Array = []

const DESTINOS := {
	"altamira": ["RUMBO A ALTAMIRA", "Por los túneles del Metro de Caracas"],
	"carlota": ["RUMBO A LA CARLOTA", "Por la avenida Francisco de Miranda"],
	"caracas": ["RUMBO A CARACAS", "Halcón Uno despega de Maracay con lo justo"],
	"angostura": ["RUMBO A GUAYANA", "Halcón Uno despega de La Carlota con los tanques llenos"],
}


func _ready() -> void:
	Game.zombie_killed.connect(_al_matar)
	_definir()


func _definir() -> void:
	var L: Dictionary = world.locs
	offset = Game.primera_mision(world.nivel)
	match world.nivel:
		"angostura":
			_definir_angostura(L)
			return
		"altamira":
			_definir_altamira(L)
			return
		"carlota":
			_definir_carlota(L)
			return
		"maracay":
			_definir_maracay(L)
			return
	misiones = [
		{
			"titulo": "3. Petare — Tres meses después",
			"spawn": L.casa, "mirar": L.calle,
			"poblacion": 6,
			"dialogo": [
				"RIVAS (radio): Los vi bajar del helicóptero. Bienvenidos a Petare... o a lo que queda después de tres meses.",
				"RIVAS (radio): Ese rancho era uno de mis refugios. En la mesa les dejé una radio para que no me pierdan.",
				"RIVAS (radio): Y no hagan ruido de más: aquí oyen los disparos desde lejos.",
			],
			"objetivos": [
				{"tipo": "recoger", "texto": "Toma la radio que dejó Rivas en la mesa", "pos": L.pistola, "pickup": "objeto", "id": "radio_policia",
					"nombre": "Radio de Rivas"},
				{"tipo": "ir", "texto": "Sal a la calle", "pos": L.calle, "radio": 3.5},
			],
		},
		{
			"titulo": "4. La casa de los Rangel",
			"spawn": L.calle, "mirar": L.petare,
			"poblacion": 4,
			"dialogo": [
				"RIVAS (radio): La familia de César vivía en Petare, al fondo del callejón del barrio. Hace semanas que no sé de ellos.",
				"RIVAS (radio): Ese barrio está lleno de infectados dormidos. Si disparas, se despierta el cerro entero: pasa en silencio y usa el machete.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Llega a la entrada del callejón de Petare", "pos": L.petare_entrada, "radio": 5.0},
				{"tipo": "ir", "texto": "Cruza el callejón SIN DISPARAR (usa [V])", "pos": L.rangel, "radio": 3.0, "sigilo": true,
					"fallo": "Disparaste: se despertó el cerro entero.",
					"horda": {"normal": 7}, "centro": L.petare, "dormidos": true},
				{"tipo": "recoger", "texto": "Lee la nota que dejaron en la mesa", "pos": L.nota, "pickup": "objeto", "id": "nota",
					"nombre": "Nota de la familia Rangel",
					"dialogo_fin": [
						"NOTA: «Nos fuimos al sur, a Guayana. Te esperamos en Ciudad Bolívar. Cuídate mucho. —Mamá»",
						"RIVAS (radio): Están vivos... Una razón más para llegar a ese puente.",
					]},
			],
		},
		{
			"titulo": "5. Hospital Universitario",
			"spawn": L.calle, "mirar": L.hospital,
			"poblacion": 10,
			"dialogo": [
				"RIVAS: Te recibo, chamo. En el puesto de mando tenemos heridos y hace semanas que no hay ni una gasa.",
				"RIVAS: El Hospital Universitario está al este, cruzando la avenida. Trae todo lo que consigas.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Llega al Hospital Universitario", "pos": L.hospital, "radio": 4.0},
				{"tipo": "recolectar", "texto": "Recoge suministros médicos", "posiciones": L.suministros, "id": "suministro", "nombre": "Suministros médicos",
					"horda": {"normal": 5}, "centro": L.hospital + Vector3(10, 0, 0),
					"dialogo_fin": ["DRA. SALAS: Aquí la doctora Carmen Salas, del hospital. Gracias por las medicinas... llevamos tres meses resistiendo aquí adentro. Los primeros enfermos venían todos de las orillas del Guaire."]},
				{"tipo": "escoltar", "texto": "Lleva a Luis y al señor Andrés al refugio de Petare", "pos": L.hospital + Vector3(-3.0, 0, 1.0),
					"destino": L.casa, "radio": 6.0,
					"personas": [["Enfermero Luis", "enfermero", false], ["Sr. Andrés", "sr_andres", true]],
					"fallo": "No los protegiste en el camino.",
					"dialogo": [
						"DRA. SALAS: Una cosa más. El señor Andrés tiene la pierna mala y aquí ya no lo puedo atender. Luis va con él.",
						"DRA. SALAS: Llévalos al refugio de Rivas. Andrés no puede correr: no te le adelantes, y no dejes que se le acerquen.",
						"ENFERMERO LUIS: Vámonos ya, antes de que oscurezca. Te seguimos.",
					],
					"horda": {"normal": 4, "corredor": 1}, "centro": L.hospital + Vector3(-40, 0, 20),
					"dialogo_fin": ["RIVAS (radio): ¡Los veo desde aquí! Pasen, pasen rápido. Luis, el catre del fondo es para el señor Andrés."]},
			],
		},
		{
			"titulo": "6. Contrarreloj",
			"spawn": L.hospital, "mirar": L.gasolinera,
			"poblacion": 8,
			"dialogo": [
				"DRA. SALAS (radio): Un niño del puesto de mando de Rivas es diabético y se nos acabó la insulina.",
				"DRA. SALAS (radio): En el Farmadetodo, al norte del hospital, debe quedar alguna en el mostrador de la farmacia. La entrada es por la esquina de la plaza. ¡Rápido!",
			],
			"objetivos": [
				{"tipo": "recoger", "texto": "Busca insulina en la farmacia del Farmadetodo", "pos": L.insulina, "pickup": "objeto",
					"id": "insulina", "nombre": "Insulina", "horda": {"normal": 3}, "centro": L.get("farmacia", L.gasolinera) + Vector3(8, 0, 10),
					# La insulina está adentro: el GPS lleva primero a la puerta (si no, mandaba a la pared del fondo).
					"entrada": L.get("farmacia", null), "interior": L.get("farmacia_interior", null)},
				{"tipo": "ir", "texto": "¡Lleva la insulina al refugio de Petare antes de que sea tarde!", "pos": L.casa, "radio": 4.0, "limite": 75.0,   # a pie (sin la moto de antes)
					"fallo": "No llegaste a tiempo con la insulina.",
					"horda": {"corredor": 2, "normal": 3}, "centro": L.casa + Vector3(0, 0, -20),
					"dialogo_fin": ["RIVAS (radio): ¡Llegó! El niño va a estar bien. Gracias, de verdad."]},
			],
		},
		{
			"titulo": "7. La comisaría",
			"spawn": L.hospital, "mirar": L.comisaria,
			"poblacion": 12,
			"dialogo": [
				"RIVAS: Con esa pistolita no llegas lejos. La comisaría queda al oeste del parque Los Caobos.",
				"RIVAS: El armero debería seguir ahí. Y busca el expediente de las denuncias del río.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Ve a la comisaría", "pos": L.comisaria, "radio": 4.0},
				{"tipo": "recoger", "texto": "Consigue la escopeta del armero", "pos": L.escopeta, "pickup": "arma", "id": "escopeta",
					"horda": {"normal": 4, "corredor": 2}, "centro": L.comisaria + Vector3(0, 0, 8)},
				{"tipo": "recoger", "texto": "Lee el expediente de las denuncias", "pos": L.expediente, "pickup": "objeto", "id": "expediente", "nombre": "Expediente del caso Guaire",
					"dialogo_fin": [
						"EXPEDIENTE: «La Planta Química Guaire vierte residuos al río desde hace once meses. Denuncia archivada por orden superior.»",
						"RIVAS: ¿Archivada? Esto no fue un accidente...",
					]},
			],
		},
		{
			"titulo": "8. Plaza Venezuela",
			"spawn": L.comisaria, "mirar": L.plaza,
			"poblacion": 8,
			"dialogo": [
				"RIVAS: Plaza Venezuela está llena de infectados y es el único paso hacia el este.",
				"RIVAS: Despéjala. Y pendiente con los que corren: esos no se cansan nunca.",
				"RIVAS: Y no toques el agua de la Fuente Luminosa: se le filtró algo del Guaire y está saliendo medio verde.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Ve a Plaza Venezuela", "pos": L.plaza + Vector3(-18, 0, -18), "radio": 6.0},
				{"tipo": "matar", "texto": "Elimina a los zombis de la plaza", "cantidad": 15, "centro": L.plaza, "radio": 32.0,
					"horda": {"normal": 11, "corredor": 4}},
			],
		},
		{
			"titulo": "9. Los informes del origen",
			"spawn": L.plaza, "mirar": L.planta,
			"poblacion": 12,
			"dialogo": [
				"DRA. SALAS: Los informes que buscan están en la Planta Química, junto al Guaire. Y tráiganme muestras del agua de la tubería.",
				"DRA. SALAS: Con los informes y las muestras, en Guayana pueden hacer una vacuna. No se acerquen al vapor ni se caigan al río.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Llega a la Planta Química Guaire", "pos": L.planta, "radio": 6.0},
				{"tipo": "recoger", "texto": "Busca los informes del laboratorio", "pos": L.informes, "pickup": "objeto", "id": "informes",
					"nombre": "Informes del Proyecto Caudal", "horda": {"normal": 4, "corredor": 2}, "centro": L.planta + Vector3(15, 0, 0),
					"dialogo_fin": [
						"INFORME: «Proyecto Caudal. Agente replicante en suspensión acuosa. Prueba de campo autorizada: río Guaire.»",
						"RIVAS (radio): ¿Prueba de campo? Lo soltaron a propósito... Esto no fue un accidente.",
					]},
				{"tipo": "recolectar", "texto": "Toma muestras del agua tóxica", "posiciones": L.muestras, "id": "muestra", "nombre": "Muestra tóxica",
					"horda": {"normal": 4, "corredor": 3}, "centro": L.planta,
					"dialogo_fin": [
						"DRA. SALAS: Ya está: el agente se reproduce en el agua y en la sangre. Con esto, en Guayana pueden pararlo.",
						"DRA. SALAS: Los infectados siguen las carreteras hacia el sur. Si cruzan el Orinoco, no habrá quien los pare.",
					]},
			],
		},
		{
			"titulo": "10. Gasolina para la torre",
			"spawn": L.planta, "mirar": L.gasolinera,
			"poblacion": 12,
			"dialogo": [
				"RIVAS: Para hablar con Marcano en La Carlota necesito la torre de radio del cerro, pero su planta eléctrica está seca.",
				"RIVAS: En la estación de servicio del sureste quedaban bidones. Lléname esa planta.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Ve a la estación de servicio", "pos": L.gasolinera, "radio": 5.0},
				{"tipo": "recoger", "texto": "Busca un bidón de gasolina en la tienda", "pos": L.bidon, "pickup": "objeto", "id": "bidon", "nombre": "Bidón de gasolina",
					"horda": {"normal": 4, "corredor": 2, "bruto": 1}, "centro": L.gasolinera + Vector3(-10, 0, -8)},
				{"tipo": "usar", "texto": "Llena la planta eléctrica de la torre de radio", "pos": L.generador, "tam": Vector3(3.6, 2.2, 2.6),
					"accion": "llenar la planta eléctrica", "duracion": 3.0, "requiere": "bidon",
					"falta": "Necesitas un bidón de gasolina"},
			],
		},
		{
			"titulo": "11. Señal a La Carlota",
			"spawn": L.generador + Vector3(3, 0, 0), "mirar": L.radio,
			"poblacion": 10,
			"dialogo": [
				"RIVAS: ¡Prendió! Hay un fusil en el puesto militar del recinto. Agárralo.",
				"RIVAS: Luego enciende la radio. El ruido va a atraer a media Caracas: prepárate.",
			],
			"objetivos": [
				{"tipo": "recoger", "texto": "Toma el fusil del puesto militar", "pos": L.rifle, "pickup": "arma", "id": "rifle"},
				{"tipo": "usar", "texto": "Transmite la señal de auxilio desde la radio", "pos": L.radio, "tam": Vector3(2.0, 2.2, 3.0),
					"accion": "transmitir", "duracion": 4.0, "requiere": "", "falta": ""},
				{"tipo": "sobrevivir", "texto": "Resiste hasta que respondan", "duracion": 75.0, "centro": L.radio + Vector3(12, 0, -6),
					"cada": 7.0, "oleada": 4,
					"dialogo": ["RIVAS: ¡La señal salió! Aguanta mientras el mando responde."],
					"dialogo_fin": [
						"DRA. SALAS: Malas noticias: una columna de infectados baja por la troncal hacia Guayana.",
						"RIVAS: Si cruzan el Puente de Angostura, la plaga llega a todo el sur. Hay que volar ese puente.",
						"TTE. MARCANO: Halcón Uno a Petare: los oigo. Llegué a La Carlota con el tanque en cero. Si queda Jet A-1 en esta base, está en los hangares.",
						"RIVAS: Métanse al Metro y salgan en Altamira. De ahí a La Carlota es un trote. Yo me quedo con los heridos.",
					]},
			],
		},
	]


## Altamira (escenario real): de la salida del Metro a la Plaza Francia y hacia La Carlota.
func _definir_altamira(L: Dictionary) -> void:
	misiones = [
		{
			"titulo": "12. Plaza Altamira",
			"spawn": L.metro, "mirar": L.obelisco,
			"poblacion": 10,
			"dialogo": [
				"RIVAS: Saliste en Altamira. Esa plaza era de los patinadores y de las protestas... ahora es de ellos.",
				"RIVAS: Cruza hasta el Obelisco y abre paso. Con cuidado: el agua de la fuente también viene del Guaire.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Cruza la avenida hasta el Obelisco", "pos": L.obelisco, "radio": 9.0,
					"horda": {"normal": 4}, "centro": L.obelisco + Vector3(0, 0, -25)},
				{"tipo": "matar", "texto": "Despeja la Plaza Francia", "cantidad": 14, "centro": L.plaza, "radio": 80.0,
					"horda": {"normal": 8, "corredor": 4, "bruto": 1},
					"dialogo_fin": ["RIVAS: ¡Buen trabajo! Al norte quedó una patrulla de PoliChacao con la radio encendida."]},
				{"tipo": "recoger", "texto": "Toma la radio de la patrulla de PoliChacao", "pos": L.radio_pol, "pickup": "objeto",
					"id": "radio_policia", "nombre": "Radio de PoliChacao",
					"horda": {"normal": 3, "corredor": 2}, "centro": L.patrulla + Vector3(15, 0, 10),
					"dialogo_fin": [
						"TTE. MARCANO: ...Halcón Uno. Te oigo clarito por esa frecuencia. Estoy repostando en La Carlota.",
						"TTE. MARCANO: Baja por la Francisco de Miranda hacia el oeste. No te pares en los semáforos, ja.",
					]},
				{"tipo": "ir", "texto": "Baja por la avenida Francisco de Miranda hacia La Carlota", "pos": L.salida, "radio": 10.0,
					"fin_nivel": true, "horda": {"corredor": 5, "normal": 3}, "centro": L.avenida},
			],
		},
	]


## La Carlota (escenario real): de la cerca de la base a los helipuertos, donde aterriza Halcón Uno.
func _definir_carlota(L: Dictionary) -> void:
	misiones = [
		{
			"titulo": "13. Base Aérea La Carlota",
			"spawn": L.entrada, "mirar": L.plataforma,
			"poblacion": 14,
			"dialogo": [
				"TTE. MARCANO: Estás en la base. Halcón Uno está en los helipuertos, al oeste, con el tanque en cero.",
				"TTE. MARCANO: La cisterna de Jet A-1 de la base está en el hangar grande. Sin eso no llegamos a Guayana.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Entra a la plataforma de la base", "pos": L.plataforma, "radio": 12.0,
					"horda": {"normal": 6, "corredor": 2}, "centro": L.plataforma + Vector3(-20, 0, 0)},
				{"tipo": "usar", "texto": "Revisa la cisterna de Jet A-1 del hangar", "pos": L.hangar, "tam": Vector3(3.0, 2.4, 3.0),
					"accion": "abrir la válvula", "duracion": 3.0, "requiere": "", "falta": "",
					"horda": {"normal": 4, "corredor": 3, "bruto": 1}, "centro": L.hangar + Vector3(-25, 0, -10),
					"dialogo_fin": ["TTE. MARCANO: ¡Está a la mitad! Con eso llegamos a Guayana. Tráela a los helipuertos."]},
				{"tipo": "ir", "texto": "Lleva la cisterna hasta los helipuertos", "pos": L.oeste, "radio": 12.0,
					"horda": {"corredor": 5, "normal": 4}, "centro": L.oeste + Vector3(30, 0, 0)},
				{"tipo": "sobrevivir", "texto": "Defiende a Marcano mientras llena el tanque", "duracion": 45.0,
					"centro": L.oeste + Vector3(20, 0, 10), "cada": 8.0, "oleada": 3,
					"dialogo": ["TTE. MARCANO: ¡Llenando! Que no se acerquen a la manguera."],
					"dialogo_fin": ["TTE. MARCANO: ¡Tanque lleno! Despego y bajo en el helipuerto. ¡Corre!"]},
				{"tipo": "ir", "texto": "¡Sube a Halcón Uno en el helipuerto!", "pos": L.helipuerto, "radio": 7.0, "limite": 75.0,
					"helicoptero": true, "fin_nivel": true, "fallo": "Halcón Uno despegó sin ti.",
					"horda": {"corredor": 6, "normal": 5, "bruto": 1}, "centro": L.oeste},
			],
		},
	]


## Acto 1 — Maracay, día noventa: la plaga entra a la Base Aérea El Libertador.
func _definir_maracay(L: Dictionary) -> void:
	misiones = [
		{
			"titulo": "1. Maracay — Día noventa",
			"spawn": L.llegada, "mirar": L.hangar2,
			"poblacion": 6,
			"dialogo": [
				"TTE. MARCANO: ¡Despierta! Rompieron la cerca de Palo Negro. La base se está llenando de infectados.",
				"TTE. MARCANO: En el taller del Hangar 2 quedó una pistola. Agárrala y nos vemos en la torre.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Entra al Hangar 2", "pos": L.hangar2, "radio": 13.0,
					"ayuda": ["[Shift] correr · [E] mantener para usar y hablar · [V] machete",
						"Mantén [Tab] para ver el mapa y lo que llevas: armas, balas, botiquines y molotov."],
					"horda": {"normal": 3}, "centro": L.hangar2 + Vector3(0, 0, -25)},
				{"tipo": "recoger", "texto": "Toma la pistola del taller", "pos": L.armeria, "pickup": "arma", "id": "pistola"},
				{"tipo": "ir", "texto": "Ve a la torre de control", "pos": L.torre, "radio": 6.0,
					"horda": {"normal": 4}, "centro": L.torre + Vector3(-15, 0, -10)},
				{"tipo": "usar", "texto": "Sintoniza la radio de la torre", "pos": L.registro, "tam": Vector3(2.5, 2.2, 2.5),
					"accion": "sintonizar", "duracion": 2.5, "requiere": "", "falta": "",
					"dialogo_fin": [
						"RADIO: ...aquí la capitana Yelitza Rivas, de Protección Civil. Día noventa. Si alguien escucha: Caracas está perdida.",
						"RIVAS (radio): Todo empezó en el Guaire. En la Planta Química están los informes de lo que pasó. Alguien tiene que sacarlos.",
						"RIVAS (radio): El país cayó. Lo único limpio que queda es Guayana, al sur del Orinoco. Si la plaga cruza el Puente de Angostura, se acabó.",
						"TTE. MARCANO: Guayana... Halcón Uno está casi seco. El último Jet A-1 de la región está en La Carlota, en Caracas.",
					]},
			],
		},
		{
			"titulo": "2. Lo justo para Caracas",
			"spawn": L.registro + Vector3(0, 0, -3), "mirar": L.hangar2,
			"poblacion": 8,
			"dialogo": [
				"TTE. MARCANO: El depósito lo vaciaron cuando evacuaron. A la cisterna 04 le queda un resto: lo justo para llegar a Caracas.",
				"TTE. MARCANO: Está sin batería. La de repuesto está en el taller del Hangar 2.",
			],
			"objetivos": [
				{"tipo": "recoger", "texto": "Toma la batería del taller", "pos": L.bateria, "pickup": "objeto", "id": "bateria",
					"nombre": "Batería del camión", "horda": {"normal": 3, "corredor": 1}, "centro": L.hangar2 + Vector3(0, 0, -30),
					"dialogo_fin": [
						"TTE. MARCANO: ¡Esa es! Vámonos al depósito, al fondo, pasando la torre.",
						"WILMER: Espere, mi teniente. Si nos van a caer encima en el depósito, armemos unas molotov.",
						"WILMER: Botellas vacías hay en las oficinas de los hangares y en operaciones. Trapos, aquí mismo en el taller.",
					]},
				{"tipo": "recolectar", "texto": "Busca botellas vacías en las oficinas", "id": "botella", "nombre": "Botella vacía",
					# Justo pasando la puerta de cada oficina (en el centro quedaban en un cuarto sin entrada).
					"posiciones": [Vector3(-87.6, 0.3, 49.8), Vector3(-28.3, 0.3, 49.6), Vector3(15.0, 0.3, 52.6)],
					"ayuda": ["Mantén [Tab] para ver el mapa: el rombo amarillo marca lo que buscas."]},
				{"tipo": "recoger", "texto": "Toma unos trapos del taller", "pos": L.bateria + Vector3(-0.9, 0, 0), "pickup": "objeto",
					"id": "trapos", "nombre": "Trapos del taller"},
				{"tipo": "ir", "texto": "Llega al depósito de combustible", "pos": L.deposito, "radio": 8.0,
					"horda": {"normal": 4}, "centro": L.deposito + Vector3(-20, 0, 10)},
				{"tipo": "usar", "texto": "Llena las botellas en los tambores y arma las molotov", "pos": L.deposito + Vector3(-20, 0, 9),
					"tam": Vector3(4, 2.4, 3), "accion": "llenar las botellas y armar las molotov", "duracion": 4.0,
					"requiere": "trapos", "falta": "Te faltan los trapos del taller del Hangar 2", "dar_molotov": 4,
					"dialogo_fin": ["WILMER: Trapo bien metido en el pico y lo prendes antes de lanzarla. Con la G la tiras, y lejos de ti."]},
				{"tipo": "usar", "texto": "Ponle la batería al camión cisterna", "pos": L.camion, "tam": Vector3(3, 2.4, 3),
					"accion": "instalar la batería", "duracion": 3.0, "requiere": "bateria", "falta": "Necesitas la batería del Hangar 2"},
				{"tipo": "usar", "texto": "Arranca la bomba de combustible", "pos": L.bomba, "tam": Vector3(2.5, 2.4, 2.5),
					"accion": "arrancar la bomba", "duracion": 2.0, "requiere": "", "falta": ""},
				{"tipo": "sobrevivir", "texto": "Defiende el depósito mientras pasa el combustible", "duracion": 50.0,
					"centro": L.deposito + Vector3(-25, 0, -10), "cada": 7.0, "oleada": 3,
					"dialogo": ["TTE. MARCANO: ¡El ruido de la bomba los atrae! Aguanten hasta que pase todo."],
					"dialogo_fin": ["TTE. MARCANO: ¡Listo! Arranco motores. ¡Corran al helipuerto, nos vamos a Caracas!"]},
				{"tipo": "ir", "texto": "¡Sube a Halcón Uno en el helipuerto!", "pos": L.helipuerto, "radio": 7.0, "limite": 80.0,
					"helicoptero": true, "fin_nivel": true, "fallo": "Halcón Uno despegó sin ti.",
					"horda": {"normal": 5, "corredor": 2}, "centro": L.deposito},
			],
		},
	]


func _definir_angostura(L: Dictionary) -> void:
	misiones = [
		{
			"titulo": "14. Angostura",
			"spawn": L.llegada, "mirar": L.puente,
			"poblacion": 8,
			"dialogo": [
				"TTE. MARCANO: Ahí lo tienes: el Puente de Angostura, sobre el Orinoco. Del otro lado ya vienen.",
				"RIVAS (radio): El ejército dejó cargas de demolición en el puesto de control del puente. Búscalas.",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "Ve al puesto de control del puente", "pos": L.puesto, "radio": 5.0},
				{"tipo": "recoger", "texto": "Toma las cargas de demolición", "pos": L.cargas, "pickup": "objeto", "id": "cargas", "nombre": "Cargas de demolición",
					"horda": {"normal": 5, "corredor": 2}, "centro": L.puesto + Vector3(0, 0, -20)},
			],
		},
		{
			"titulo": "15. Las cargas",
			"spawn": L.puesto, "mirar": L.puente,
			"poblacion": 6,
			"oleadas": {"centro": L.norte, "cada": 9.0, "n": 4},
			"dialogo": [
				"RIVAS: Pon una carga en la torre sur, otra en el centro y la última en la torre norte.",
				"RIVAS: La horda viene cruzando desde el norte. No te quedes quieto en el puente.",
			],
			"objetivos": [
				{"tipo": "usar", "texto": "Coloca la carga en la torre sur", "pos": L.carga_sur, "tam": Vector3(3, 2.4, 3),
					"accion": "colocar la carga", "duracion": 3.0, "requiere": "", "falta": ""},
				{"tipo": "usar", "texto": "Coloca la carga en el centro del puente", "pos": L.carga_centro, "tam": Vector3(3, 2.4, 3),
					"accion": "colocar la carga", "duracion": 3.0, "requiere": "", "falta": ""},
				{"tipo": "usar", "texto": "Coloca la carga en la torre norte", "pos": L.carga_norte, "tam": Vector3(3, 2.4, 3),
					"accion": "colocar la carga", "duracion": 3.0, "requiere": "", "falta": "",
					"horda": {"corredor": 5, "bruto": 1}, "centro": L.norte},
			],
		},
		{
			"titulo": "16. ¡Vuela el puente!",
			"spawn": L.carga_norte, "mirar": L.detonador,
			"poblacion": 4,
			"oleadas": {"centro": L.norte, "cada": 6.0, "n": 5},
			"dialogo": [
				"RIVAS: ¡Cargas listas! Corre a la orilla sur, al detonador. ¡Ya!",
			],
			"objetivos": [
				{"tipo": "ir", "texto": "¡Corre al detonador en la orilla sur!", "pos": L.detonador, "radio": 4.0, "limite": 70.0,
					"fallo": "La horda cruzó el puente."},
				{"tipo": "usar", "texto": "Activa el detonador", "pos": L.detonador, "tam": Vector3(2.5, 2.2, 2.5),
					"accion": "detonar", "duracion": 2.0, "requiere": "", "falta": "", "final": true},
			],
		},
	]


# --- Flujo --------------------------------------------------------------------

func iniciar(indice: int) -> void:
	mi = clampi(indice - offset, 0, misiones.size() - 1)
	oi = -1
	activa = true
	var m: Dictionary = misiones[mi]
	var j := Game.player
	j.global_position = m.spawn
	var mirar: Vector3 = m.mirar
	j.look_at(Vector3(mirar.x, j.global_position.y, mirar.z), Vector3.UP)
	j.cabeza.rotation.x = 0.0
	Game.hud.titulo(m.titulo, "", 3.0)
	Game.hud.dialogo(m.dialogo, true)
	if m.get("helicoptero", false):
		_crear_helicoptero()
	_siguiente_objetivo()
	mision_iniciada.emit(offset + mi)
	# Tutorial de controles al empezar la historia (no en las pruebas automáticas).
	if offset + mi == 0 and not "--prueba" in OS.get_cmdline_user_args():
		add_child(preload("res://scripts/tutorial.gd").new())


func _siguiente_objetivo() -> void:
	_limpiar()
	oi += 1
	contador = 0
	var lista: Array = misiones[mi].objetivos
	if oi >= lista.size():
		_mision_completada()
		return
	obj = lista[oi]
	cronometro = obj.get("limite", obj.get("duracion", 0.0))
	if obj.has("dialogo"):
		Game.hud.dialogo(obj.dialogo)
	for t in obj.get("ayuda", []):
		Game.hud.aviso(t)
	if obj.get("helicoptero", false) and _helicoptero == null:
		_crear_helicoptero()
	match obj.tipo:
		"recoger":
			var tipo_p: String = obj.pickup
			var p: Node3D = world.crear_pickup(tipo_p, obj.id, obj.pos, obj.get("nombre", ""))
			p.recogido.connect(func(_x): _accion_local())
			_pickups.append(p)
		"recolectar":
			for pos in obj.posiciones:
				var p: Node3D = world.crear_pickup("objeto", obj.id, pos, obj.nombre)
				p.set_meta("idx", _pickups.size())
				p.recogido.connect(_al_recolectar)
				_pickups.append(p)
		"usar":
			var it := InteractableScript.new()
			it.texto = obj.accion
			it.duracion = obj.duracion
			it.requiere = obj.requiere
			it.texto_falta = obj.falta
			it.tam = obj.tam
			world.add_child(it)
			it.global_position = obj.pos
			it.activado.connect(_accion_local)
			_interactuable = it
			_zona = _marca_zona(obj.pos)
		"sobrevivir" when not Red.activa or Red.es_host:
			_t_oleada = 2.0
			# Los zombis regados lejos (que no te vieron) se van: si no, ocupan el cupo y no llega ninguna oleada.
			var cen: Vector3 = obj.centro
			for z in world.zombis.get_children():
				if z.is_in_group("zombis") and not z.muerto and not z.de_mision and z.estado != ZombieScript.Estado.PERSEGUIR 						and z.global_position.distance_to(cen) > 45.0:
					z.queue_free()
		"escoltar":
			_escoltados.clear()
			var i := 0
			for datos in obj.personas:
				var c: CharacterBody3D = CivilScript.new()
				c.nombre = datos[0]
				c.modelo = datos[1]
				c.herido = datos[2]
				c.modo = "escolta"
				c.puesto = i
				world.add_child(c)
				c.global_position = obj.pos + Vector3(i * 1.2, 0.2, i * 0.6)
				c.murio.connect(_al_morir_escoltado)
				_escoltados.append(c)
				i += 1
	_disparos_al_empezar = Game.disparos
	Red.mision_estado(mi, oi)   # en red: los compañeros pasan al mismo objetivo
	if obj.has("horda"):
		_soltar_horda(obj.horda, obj.get("centro", obj.get("pos", Vector3.ZERO)), obj.get("dormidos", false))


func _completar() -> void:
	if not activa:
		return
	Sfx.play("recoger", 0.0, 1.3)
	if obj.has("dialogo_fin"):
		Game.hud.dialogo(obj.dialogo_fin)
	if obj.has("dar_molotov") and Game.player != null:
		Game.player.molotovs += int(obj.dar_molotov)
		Game.player.objetos.erase("botella")
		Game.hud.aviso("+ %d molotov   [G] para lanzar" % int(obj.dar_molotov))
	if obj.get("final", false):
		_final_puente()
		return
	_siguiente_objetivo()


func _al_morir_escoltado(c: Node3D) -> void:
	if not activa or obj.get("tipo", "") != "escoltar":
		return
	activa = false
	Sfx.play("fallo")
	mision_fallida.emit("Murió %s. %s" % [c.nombre, obj.get("fallo", "")])


func _al_recolectar(_p: Node3D) -> void:
	if Red.activa and not Red.es_host:
		Red.cumplir(oi, int(_p.get_meta("idx", -1)) if _p != null else -1)
		return
	if _p != null and Red.activa:
		Red.evento("quitar", int(_p.get_meta("idx", -1)))
	contador += 1
	if contador >= obj.posiciones.size():
		_completar()


## "Elimina N zombis de la plaza": si entre los muertos y los que quedan vivos cerca no alcanzan
## (la horda se cortó por el tope de zombis, o se fueron lejos), llegan más a la plaza.
## Antes la misión podía quedar imposible de terminar.
var _t_reponer := 0.0


func _reponer_matar(delta: float) -> void:
	_t_reponer -= delta
	if _t_reponer > 0.0:
		return
	_t_reponer = 2.0
	var vivos := 0
	for z in world.zombis.get_children():
		if z.is_in_group("zombis") and not z.muerto and 				Vector2(z.global_position.x - obj.centro.x, z.global_position.z - obj.centro.z).length() <= obj.radio:
			vivos += 1
	var faltan: int = int(obj.cantidad) - contador - vivos
	if faltan <= 0 or vivos >= 8:
		return
	for k in mini(faltan, 3):
		var tipo := "corredor" if randf() < 0.3 else "normal"
		var p: Vector3 = world.punto_aparicion(obj.centro, 6.0, obj.radio * 0.8, false)
		var z: Node3D = world.crear_zombi(p, tipo, true)
		z.de_mision = true


func _al_matar(pos: Vector3, _tipo: String) -> void:
	if not activa or obj.get("tipo", "") != "matar":
		return
	if Vector2(pos.x - obj.centro.x, pos.z - obj.centro.z).length() <= obj.radio:
		contador += 1
		if contador >= obj.cantidad:
			_completar()


func _mision_completada() -> void:
	activa = false
	_respiro = 30.0   # medio minuto sin refuerzos al terminar una misión
	# Los que quedaron lejos y no te vieron se dispersan: no te cae encima "la ciudad entera".
	var j := Game.player
	for z in world.zombis.get_children():
		if z.is_in_group("zombis") and not z.muerto and z.estado != ZombieScript.Estado.PERSEGUIR \
				and z.global_position.distance_to(j.global_position) > 25.0:
			z.queue_free()
	Sfx.play("mision")
	Game.hud.titulo("MISIÓN COMPLETADA", misiones[mi].titulo, 2.5)
	Red.evento("completada", mi)
	if mi == 0:
		Game.hud.aviso("Consejo: mantén [Shift] para correr (barra amarilla). Los disparos atraen zombis.")
		Game.hud.aviso("Usa [V] para el machete.")
	await get_tree().create_timer(4.0).timeout
	if not is_inside_tree():
		return
	if mi + 1 < misiones.size():
		_continuar_en(mi + 1)
	else:
		_victoria(offset + misiones.size() < Game.TOTAL_MISIONES)


## Pasa a la siguiente misión sin teletransportar al jugador.
func _continuar_en(indice: int) -> void:
	mi = indice
	oi = -1
	activa = true
	var m: Dictionary = misiones[mi]
	Game.hud.titulo(m.titulo, "", 3.0)
	Game.hud.dialogo(m.dialogo, true)
	if m.get("helicoptero", false):
		_crear_helicoptero()
	_siguiente_objetivo()
	mision_iniciada.emit(offset + mi)


func _limpiar() -> void:
	for p in _pickups:
		if is_instance_valid(p):
			p.queue_free()
	_pickups.clear()
	if _interactuable != null and is_instance_valid(_interactuable):
		_interactuable.queue_free()
	_interactuable = null
	if _zona != null and is_instance_valid(_zona):
		_zona.queue_free()
	_zona = null


## Marca en el piso dónde pararse para una acción de "mantén [E]": anillo amarillo que late, una
## columna de luz suave y "Párate aquí". Va en el piso caminable más cercano a la cosa (si la radio
## está sobre un mesón, la marca queda delante del mesón, no debajo).
var _zona: Node3D = null


## Busca alrededor de la cosa un punto del PISO (no el tope de un mesón) donde quepa una persona parada.
func _piso_para_pararse(pos: Vector3) -> Vector3:
	var espacio := world.get_world_3d().direct_space_state
	var hallados := []
	var min_y := INF
	for r in [0.9, 1.2, 1.6, 2.0]:
		for k in 16:
			var a := TAU * k / 16.0
			var c: Vector3 = pos + Vector3(cos(a), 0, sin(a)) * float(r)
			var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, pos.y + 1.0, c.z), Vector3(c.x, pos.y - 5.0, c.z), 1)
			var h: Dictionary = espacio.intersect_ray(q)
			if h.has("position") and (h.normal as Vector3).y > 0.7:
				hallados.append(h.position)
				min_y = minf(min_y, h.position.y)
	var caja := BoxShape3D.new()
	caja.size = Vector3(0.5, 1.5, 0.5)
	for c in hallados:
		if c.y > min_y + 0.15:
			continue   # encima de un mueble, no en el piso
		var qs := PhysicsShapeQueryParameters3D.new()
		qs.shape = caja
		qs.transform = Transform3D(Basis(), c + Vector3(0, 0.85, 0))
		qs.collision_mask = 1
		if espacio.intersect_shape(qs, 1).is_empty():
			return c
	# Sin lugar libre a la vista: el piso justo debajo.
	var abajo: Dictionary = espacio.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.5, 0), pos + Vector3(0, -5, 0), 1))
	return abajo.get("position", pos)


func _marca_zona(pos: Vector3) -> Node3D:
	var punto := _piso_para_pararse(pos)
	var raiz := Node3D.new()
	world.add_child(raiz)
	raiz.global_position = punto + Vector3(0, 0.03, 0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.2)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var anillo := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.5
	t.outer_radius = 0.62
	t.rings = 32
	anillo.mesh = t
	anillo.material_override = mat
	anillo.scale = Vector3(1, 0.15, 1)
	raiz.add_child(anillo)
	var disco := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 0.5
	cil.bottom_radius = 0.5
	cil.height = 0.01
	disco.mesh = cil
	var md := mat.duplicate()
	md.albedo_color = Color(1.0, 0.85, 0.2, 0.18)
	disco.material_override = md
	raiz.add_child(disco)
	var haz := MeshInstance3D.new()
	var ch := CylinderMesh.new()
	ch.top_radius = 0.45
	ch.bottom_radius = 0.55
	ch.height = 2.2
	ch.cap_top = false
	ch.cap_bottom = false
	haz.mesh = ch
	var mh := mat.duplicate()
	mh.albedo_color = Color(1.0, 0.85, 0.2, 0.08)
	mh.cull_mode = BaseMaterial3D.CULL_DISABLED
	haz.material_override = mh
	haz.position.y = 1.1
	raiz.add_child(haz)
	var etiqueta := Label3D.new()
	etiqueta.text = "Párate aquí · mantén [E]"
	etiqueta.font_size = 30
	etiqueta.outline_size = 8
	etiqueta.modulate = Color(1.0, 0.9, 0.4)
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.no_depth_test = true
	etiqueta.position.y = 2.35
	etiqueta.pixel_size = 0.004
	raiz.add_child(etiqueta)
	# Que lata: el anillo crece y se encoge.
	var tw := raiz.create_tween().set_loops()
	tw.tween_property(anillo, "scale", Vector3(1.15, 0.15, 1.15), 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(anillo, "scale", Vector3(1.0, 0.15, 1.0), 0.6).set_trans(Tween.TRANS_SINE)
	return raiz


func _soltar_horda(horda: Dictionary, centro: Vector3, dormidos := false) -> void:
	if Red.activa and not Red.es_host:
		return   # los zombis los crea el anfitrión
	for tipo in horda:
		for k in int(horda[tipo]):
			if world.numero_zombis() >= Game.max_zombis() + 4:
				return
			var p: Vector3 = world.punto_aparicion(centro, 4.0, 22.0, false)
			var z: Node3D = world.crear_zombi(p, tipo, tipo == "corredor" and not dormidos)
			if dormidos:
				z.rango_vista *= 0.45   # dormidos: casi no ven; pasando agachado y en silencio se puede
			z.de_mision = true


# --- Bucle --------------------------------------------------------------------

func _process(delta: float) -> void:
	var j := Game.player
	if Red.activa and not Red.es_host:
		return
	if (j == null or j.muerto or terminada) and not Red.activa:
		return
	if terminada:
		return
	_director(delta)
	if not activa:
		return
	match obj.get("tipo", ""):
		"matar":
			_reponer_matar(delta)
		"ir":
			if _alguien_llego(obj.pos, obj.radio):
				if obj.get("fin_nivel", false):
					if _aterrizado or _helicoptero == null:
						_victoria(true)
				else:
					_completar()
		"sobrevivir":
			cronometro -= delta
			_t_oleada -= delta
			if _t_oleada <= 0.0:
				_t_oleada = obj.cada
				# El ruido (la bomba, los disparos) los sigue atrayendo: los que se perdieron vuelven a venir.
				for z in world.zombis.get_children():
					if z.is_in_group("zombis") and not z.muerto and z.estado != ZombieScript.Estado.PERSEGUIR 							and z.global_position.distance_to(j.global_position) < 60.0:
						z.alertar()
				if world.numero_zombis() < Game.max_zombis() + 6:   # las oleadas pasan un poco el tope
					var n: int = obj.oleada + (1 if randf() < 0.5 else 0)
					for k in n:
						var r := randf()
						var tipo := "normal"
						if r < 0.12:
							tipo = "bruto"
						elif r < 0.5:
							tipo = "corredor"
						# Cerca del punto a defender: que lleguen de verdad mientras corre el tiempo.
						var p: Vector3 = world.punto_aparicion(obj.centro, 14.0, 30.0, true)
						var z: Node3D = world.crear_zombi(p, tipo, true)
						z.de_mision = true
			if cronometro <= 0.0:
				_completar()
		"escoltar":
			var llegaron := not _escoltados.is_empty()
			var adentro: bool = Vector2(j.global_position.x - obj.destino.x, j.global_position.z - obj.destino.z).length() < obj.radio
			for c in _escoltados:
				if not is_instance_valid(c) or c.muerto:
					llegaron = false
					continue
				if adentro:
					c.refugio = obj.destino   # el jugador llegó: que terminen de entrar
				if Vector2(c.global_position.x - obj.destino.x, c.global_position.z - obj.destino.z).length() > obj.radio + 1.5:
					llegaron = false
			if llegaron:
				for c in _escoltados:
					c.quedarse()
				_escoltados.clear()
				_completar()
	if obj.get("sigilo", false) and activa and Game.disparos > _disparos_al_empezar:
		activa = false
		Sfx.play("fallo")
		mision_fallida.emit(obj.get("fallo", "Te oyeron."))
		return
	if obj.has("limite") and activa:
		cronometro -= delta
		if cronometro <= 0.0:
			activa = false
			Sfx.play("fallo")
			mision_fallida.emit(obj.get("fallo", "Se acabó el tiempo."))
	var ol: Dictionary = misiones[mi].get("oleadas", {})
	if activa and not ol.is_empty():
		_t_oleada_m -= delta
		if _t_oleada_m <= 0.0:
			_t_oleada_m = ol.cada
			if world.numero_zombis() < Game.max_zombis():
				for k in int(ol.n):
					var tipo := "corredor" if randf() < 0.45 else ("bruto" if randf() < 0.1 else "normal")
					var p: Vector3 = world.punto_aparicion(ol.centro, 0.0, 25.0, false)
					var z: Node3D = world.crear_zombi(p, tipo, true)
					z.de_mision = true


## Mantiene una población de zombis alrededor del jugador y retira los lejanos.
func _director(delta: float) -> void:
	_respiro = maxf(0.0, _respiro - delta)
	_t_director -= delta
	if _t_director > 0.0:
		return
	_t_director = 1.5
	var j := Game.player
	var objetivo: int = misiones[mi].get("poblacion", 10)
	var vivos := 0
	for z in world.zombis.get_children():
		if not z.is_in_group("zombis") or z.muerto:
			continue
		var d: float = z.global_position.distance_to(j.global_position)
		if d > 85.0 and not z.de_mision and z.estado != ZombieScript.Estado.PERSEGUIR:
			z.queue_free()
			continue
		if not z.de_mision:
			vivos += 1
	if (Game.hordas != null and Game.hordas.activa) or _respiro > 0.0:
		objetivo = 0
	if vivos < objetivo and world.numero_zombis() < Game.max_zombis():
		for k in mini(2, objetivo - vivos):
			var p: Vector3 = world.punto_aparicion(j.global_position, 26.0, 55.0, true)
			var r := randf()
			var tipo := "normal"
			var m := offset + mi
			var p_corr := 0.0 if m < Game.DESDE_CORREDOR else lerpf(0.06, 0.28, Game.intensidad())
			var p_bruto := 0.0 if m < Game.DESDE_BRUTO else lerpf(0.03, 0.12, Game.intensidad())
			if r < p_corr:
				tipo = "corredor"
			elif r < p_corr + p_bruto:
				tipo = "bruto"
			# Una parte ya viene oliendo al grupo: si no, se quedan rondando lejos y los amigos los
			# tumban antes de que lleguen ("no viene ningún zombi").
			var cazando := randf() < lerpf(0.35, 0.6, Game.intensidad())
			world.crear_zombi(p, tipo, cazando)


# --- Consultas para el HUD ---------------------------------------------------

func titulo_actual() -> String:
	if misiones.is_empty():
		return ""
	return misiones[mi].titulo


func texto_objetivo() -> String:
	if not activa:
		return ""
	return obj.get("texto", "")


func texto_progreso() -> String:
	if not activa:
		return ""
	match obj.get("tipo", ""):
		"recolectar":
			return "%d / %d" % [contador, obj.posiciones.size()]
		"matar":
			return "%d / %d" % [contador, obj.cantidad]
		"sobrevivir":
			return "Tiempo: %d s" % ceili(cronometro)
		"escoltar":
			var partes := []
			for c in _escoltados:
				if is_instance_valid(c):
					partes.append("%s %d%%" % [c.nombre, ceili(c.vida)])
			return "   ".join(partes)
	if obj.has("limite"):
		var extra := "" if _aterrizado else "   (el helicóptero está aterrizando)"
		return "¡Quedan %d s!%s" % [ceili(cronometro), extra]
	return ""


func punto_ruta() -> Variant:
	if not activa:
		return null
	match obj.get("tipo", ""):
		"recolectar":
			var j := Game.player
			var mejor: Variant = null
			var dmin := INF
			for p in _pickups:
				if is_instance_valid(p) and not p.is_queued_for_deletion():
					var d: float = p.global_position.distance_to(j.global_position)
					if d < dmin:
						dmin = d
						mejor = p.global_position
			return mejor
		"matar":
			return obj.centro
		"sobrevivir":
			return null
		"escoltar":
			# Primero a buscarlos; si alguno se quedó atrás, de vuelta por él; si no, al destino.
			var j := Game.player
			for c in _escoltados:
				if is_instance_valid(c) and not c.muerto and (not c.siguiendo or c.global_position.distance_to(j.global_position) > 14.0):
					return c.global_position
			return obj.destino
	# Objetivo dentro de un edificio: primero la puerta, hasta que el jugador esté adentro.
	if obj.get("entrada") is Vector3 and obj.get("interior") is Rect2 and Game.player != null:
		var jp: Vector3 = Game.player.global_position
		if not (obj.interior as Rect2).has_point(Vector2(jp.x, jp.z)):
			return obj.entrada
	return obj.get("pos", null)


# --- Final ----------------------------------------------------------------------

func _crear_helicoptero() -> void:
	var h := Node3D.new()
	world.add_child(h)
	if _helicoptero_real(h):
		_luces_y_vuelo(h)
		return
	var verde := StandardMaterial3D.new()
	verde.albedo_color = Color(0.2, 0.25, 0.18)
	verde.roughness = 0.6
	var negro := StandardMaterial3D.new()
	negro.albedo_color = Color(0.05, 0.05, 0.06)
	var cristal := StandardMaterial3D.new()
	cristal.albedo_color = Color(0.1, 0.15, 0.2)
	cristal.metallic = 0.6
	cristal.roughness = 0.1
	_parte(h, Vector3(0, 1.6, 0), Vector3(2.4, 2.0, 5.0), verde)
	_parte(h, Vector3(0, 1.9, -2.7), Vector3(2.0, 1.2, 1.2), cristal)
	_parte(h, Vector3(0, 2.0, 5.0), Vector3(0.5, 0.6, 5.5), verde)
	_parte(h, Vector3(0, 2.9, 7.5), Vector3(0.15, 1.6, 1.0), verde)
	for x in [-1.1, 1.1]:
		_parte(h, Vector3(x, 0.2, 0), Vector3(0.12, 0.12, 4.5), negro)
	_parte(h, Vector3(0, 2.75, 0), Vector3(0.4, 0.4, 0.4), negro)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 3.0, 0)
	h.add_child(_rotor)
	_parte(_rotor, Vector3.ZERO, Vector3(0.3, 0.05, 12.0), negro)
	_parte(_rotor, Vector3.ZERO, Vector3(12.0, 0.05, 0.3), negro)
	_luces_y_vuelo(h)


## Foco, baliza, sonido y la llegada al helipuerto (común a los dos modelos).
func _luces_y_vuelo(h: Node3D) -> void:
	var foco := SpotLight3D.new()
	foco.light_energy = 8.0
	foco.spot_range = 60.0
	foco.spot_angle = 22.0
	foco.light_color = Color(1, 0.97, 0.9)
	foco.position = Vector3(0, 0.5, -2.5)
	foco.rotation.x = -PI / 2 + 0.3
	h.add_child(foco)
	var baliza := OmniLight3D.new()
	baliza.light_color = Color(1, 0.1, 0.1)
	baliza.light_energy = 2.0
	baliza.omni_range = 12.0
	baliza.position = Vector3(0, 0.6, 0)
	h.add_child(baliza)
	_audio_heli = AudioStreamPlayer3D.new()
	_audio_heli.stream = Sfx.streams["helicoptero"]
	_audio_heli.max_distance = 220.0
	_audio_heli.unit_size = 30.0
	_audio_heli.volume_db = 6.0
	h.add_child(_audio_heli)
	_audio_heli.play()
	var pad: Vector3 = world.locs.helipuerto
	h.global_position = pad + Vector3(-60, 45, 40)
	h.look_at(pad + Vector3(0, 45, 0), Vector3.UP)
	_helicoptero = h
	var tw := create_tween()
	tw.tween_property(h, "global_position", pad + Vector3(0, 30, 0), 9.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(h, "global_position", pad + Vector3(0, 0.15, 0), 10.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _aterrizado = true)


func _parte(padre: Node3D, pos: Vector3, tam: Vector3, mat: Material) -> MeshInstance3D:
	var mi_mesh := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	mi_mesh.mesh = b
	mi_mesh.material_override = mat
	mi_mesh.position = pos
	padre.add_child(mi_mesh)
	return mi_mesh


func _physics_process(delta: float) -> void:
	if _rotor != null and is_instance_valid(_rotor):
		_rotor.rotation.y += delta * 22.0


func _victoria(fin_nivel := false) -> void:
	if terminada:
		return
	terminada = true
	activa = false
	_limpiar()
	var j := Game.player
	j.bloqueado = true
	j.set_physics_process(false)
	j.vista.visible = false
	Sfx.play("mision")
	if fin_nivel:
		var destino: Array = DESTINOS.get(Game.nivel_de(offset + misiones.size()), DESTINOS.angostura)
		Game.hud.titulo(destino[0], destino[1], 6.0)
	else:
		Game.hud.titulo("¡HAS ESCAPADO!", "", 6.0)
	if _helicoptero != null:
		var tw := create_tween()
		tw.tween_interval(1.5)
		tw.tween_property(_helicoptero, "global_position", _helicoptero.global_position + Vector3(0, 60, -80), 7.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		# La cámara sigue al helicóptero mientras se aleja.
		j.reparent(_helicoptero)
		j.position = Vector3(0.8, 1.0, -2.5)
	await get_tree().create_timer(7.5).timeout
	if is_inside_tree():
		if fin_nivel:
			Red.evento("nivel", offset + misiones.size())
			fin_de_nivel.emit(offset + misiones.size())
		else:
			Red.evento("ganada")
			partida_ganada.emit()



## Mi-17 real. Sus aspas vienen pegadas al cuerpo, así que encima gira un disco translúcido.
func _helicoptero_real(h: Node3D) -> bool:
	var ruta := "res://assets/vehiculos/helicoptero_mi17.glb"
	if not ResourceLoader.exists(ruta):
		return false
	var m := Game.modelo(ruta)
	var a := Game.aabb_de(m)
	var esc := 25.3 / maxf(a.size.z, 0.01)   # largo real con rotores
	h.add_child(m)
	m.scale = Vector3.ONE * esc
	m.position = Vector3(-a.get_center().x, -a.position.y, -a.get_center().z) * esc
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, a.size.y * esc * 0.86, 0)
	h.add_child(_rotor)
	var disco := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 10.6
	cm.bottom_radius = 10.6
	cm.height = 0.02
	cm.radial_segments = 48
	disco.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.05, 0.05, 0.05, 0.22)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	disco.material_override = mat
	_rotor.add_child(disco)
	for k in 5:
		_parte(_rotor, Vector3.ZERO, Vector3(0.35, 0.04, 21.0), mat).rotation.y = k * TAU / 5
	return true


## El detonador: la cámara se va al cielo y el puente cae al Orinoco.
func _final_puente() -> void:
	activa = false
	terminada = true
	_limpiar()
	var j := Game.player
	j.bloqueado = true
	await world.volar_puente()
	if is_inside_tree():
		partida_ganada.emit()



# --- En red ------------------------------------------------------------------------------------

## Recogió o usó algo del objetivo en esta PC: si soy un compañero, se lo digo al anfitrión.
func _accion_local() -> void:
	if Red.activa and not Red.es_host:
		Red.cumplir(oi)
	else:
		_completar()


## (Anfitrión) Un compañero cumplió algo del objetivo 'oi_n'.
func cumplido_por_red(oi_n: int, extra: int) -> void:
	if not activa or oi_n != oi:
		return
	match obj.get("tipo", ""):
		"recoger":
			if obj.get("pickup", "") == "objeto" and Game.player != null:
				Game.player.objetos.append(obj.id)   # lo que recoge uno, lo tiene el equipo
			_completar()
		"usar":
			_completar()
		"recolectar":
			if extra < 0 or extra >= _pickups.size():
				return
			var p = _pickups[extra]
			if not is_instance_valid(p) or p.is_queued_for_deletion():
				return   # ya lo había recogido otro
			p.queue_free()
			Red.evento("quitar", extra)
			contador += 1
			if contador >= obj.posiciones.size():
				_completar()


## (Compañero) El anfitrión pasó al objetivo 'oi_n' de la misión 'mi_n'.
func seguir_al_anfitrion(mi_n: int, oi_n: int) -> void:
	if mi_n != mi or oi < 0:
		mi = mi_n
		var m: Dictionary = misiones[mi]
		Game.hud.titulo(m.titulo, "", 3.0)
		Game.hud.dialogo(m.dialogo, true)
		if m.get("helicoptero", false) and _helicoptero == null:
			_crear_helicoptero()
		mision_iniciada.emit(offset + mi)
	elif oi >= 0 and oi < misiones[mi].objetivos.size() and oi_n > oi:
		var hecho: Dictionary = misiones[mi].objetivos[oi]
		Sfx.play("recoger", 0.0, 1.3)
		if hecho.has("dialogo_fin"):
			Game.hud.dialogo(hecho.dialogo_fin)
		if hecho.get("tipo", "") in ["recoger", "recolectar"] and Game.player != null:
			Game.player.objetos.append(hecho.id)
		if hecho.has("dar_molotov") and Game.player != null:
			Game.player.molotovs += int(hecho.dar_molotov)
			Game.hud.aviso("+ %d molotov   [G] para lanzar" % int(hecho.dar_molotov))
	activa = true
	oi = oi_n - 1
	_siguiente_objetivo()


## (Compañero) Otro recogió una de las cosas a recolectar: desaparece también aquí.
func quitar_pickup(idx: int) -> void:
	if idx >= 0 and idx < _pickups.size() and is_instance_valid(_pickups[idx]):
		_pickups[idx].queue_free()


## ¿Llegó alguno del equipo al punto?
func _alguien_llego(pos: Vector3, radio: float) -> bool:
	for p in (Red.jugadores_vivos() if Red.activa else [Game.player]):
		if p != null and Vector2(p.global_position.x - pos.x, p.global_position.z - pos.z).length() < radio:
			return true
	return false
