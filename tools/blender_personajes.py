# Personajes propios de BASTIÓN armados con las piezas de Quaternius (Ultimate Modular Men).
# Todas las piezas comparten esqueleto: se mezclan cabeza/cuerpo/piernas/pies de distintos modelos y se
# repintan los materiales. Cada personaje sale como assets/personas/propios/<id>.glb con sus 24 animaciones.
# Uso: blender -b --python tools/blender_personajes.py -- [id1,id2,...|todos] [muestras_render]
import bpy, sys, os, math
from mathutils import Vector, Matrix

R = "C:/Users/salad/Documents/zona-muerta/"
SALIDA = R + "assets/personas/propios/"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
CUALES = args[0].split(",") if args and args[0] != "todos" else None
MUESTRAS = int(args[1]) if len(args) > 1 else 48
LOG = open(R + "renders/personajes_log.txt", "w", encoding="utf-8")


def log(*a):
    LOG.write(" ".join(str(x) for x in a) + "\n")
    LOG.flush()


# --- Colores (lineales) ---------------------------------------------------------------------
PIEL = {"clara": (0.70, 0.48, 0.30), "trigueña": (0.4, 0.24, 0.12), "media": (0.617, 0.418, 0.238), "morena": (0.36, 0.20, 0.10),
        "oscura": (0.13, 0.065, 0.035)}
OLIVA = (0.045, 0.055, 0.022)          # verde FANB
OLIVA_OSC = (0.02, 0.024, 0.01)
AZUL_POLICIA = (0.006, 0.012, 0.05)    # azul marino (PNB)
NEGRO = (0.012, 0.012, 0.014)
VINOTINTO = (0.17, 0.005, 0.025)
QUIRURGICO = (0.015, 0.16, 0.15)       # pijama de enfermero (verde agua)
CELESTE = (0.12, 0.26, 0.48)
BLANCO = (0.62, 0.62, 0.6)
CANAS = (0.35, 0.34, 0.32)
JEAN = (0.02, 0.04, 0.09)
CAQUI = (0.2, 0.16, 0.09)
AZUL_FARMACIA = (0.0, 0.022, 0.17)      # azul de farmacia de cadena (solo el color, sin marca)
MORADO_DELIVERY = (0.12, 0.012, 0.3)   # morado de app de delivery (solo el color)
CREMA = (0.55, 0.48, 0.34)             # liqui liqui
AMARILLO = (0.7, 0.45, 0.0)
ROJO = (0.4, 0.0, 0.01)
ROJO_VIVO = (0.6, 0.02, 0.01)
GRIS_OSC = (0.022, 0.026, 0.03)

# Pieza = (modelo, nombre del objeto). Pintura = {material base: color}.
PIEZAS = {
    "cabeza": {"punk": "Punk_Head", "hoodie": "Casual_Head", "granjero": "Farmer_Head", "swat": "Swat_Head",
               "obrero": "Worker_Head", "playa": "Beach_Head", "traje": "Suit_Head", "barba": "Adventurer_Head",
               "casual": "Casual2_Head"},
    "cuerpo": {"punk": "Punk_Body", "hoodie": "Casual_Body", "granjero": "Farmer_Body", "swat": "Swat_Body",
               "obrero": "Worker_Body", "playa": "Beach_Body", "traje": "Suit_Body", "aventurero": "Adventurer_Body",
               "franela": "Casual2_Body"},
    "piernas": {"punk": "Punk_Legs", "hoodie": "Casual_Legs", "pantalon": "Farmer_Pants", "swat": "Swat_Legs",
                "obrero": "Worker_Legs", "short": "Beach_Legs", "traje": "Suit_Legs", "cargo": "Adventurer_Legs",
                "jean": "Casual2_Legs"},
    "pies": {"punk": "Punk_Feet", "hoodie": "Casual_Feet", "botas_cuero": "Farmer_Feet", "botas": "Swat_Feet",
             "obrero": "Worker_Feet", "chancletas": "Beach_Feet", "zapatos": "Suit_Feet", "botas_trekking": "Adventurer_Feet",
             "zapatillas": "Casual2_Feet"},
}
# Piezas de mujer (Ultimate Modular Women): se nombran con "m_" y llevan (archivo, objeto).
for parte, objeto in (("cabeza", "Head"), ("cuerpo", "Body"), ("piernas", "Legs"), ("pies", "Feet")):
    for clave, archivo, prefijo in (("m_soldado", "mujer_soldier", "Soldier"), ("m_casual", "mujer_casual", "Casual"),
                                    ("m_traje", "mujer_suit", "Suit"), ("m_punk", "mujer_punk", "Punk"),
                                    ("m_aventurera", "mujer_adventurer", "Adventurer"), ("m_obrera", "mujer_worker", "Worker"),
                                    ("m_formal", "mujer_formal", "Formal" if objeto != "Head" else "Formad")):
        PIEZAS[parte][clave] = (archivo, "%s_%s" % (prefijo, objeto))

ARCHIVO = {"Punk": "punk", "Casual": "casual_hoodie", "Farmer": "farmer", "Swat": "swat", "Worker": "worker",
           "Beach": "beach", "Suit": "suit", "Adventurer": "adventurer", "Casual2": "casual_2"}

PERSONAJES = {
    # Teniente Marcano: piloto de la Aviación Militar, braga de vuelo verde.
    "marcano": {"nombre": "Tte. Marcano", "piel": "morena",
                "partes": {"cabeza": "traje", "cuerpo": "swat", "piernas": "swat", "pies": "botas"},
                "colores": {"Swat": OLIVA, "Swat_Black": OLIVA_OSC, "Hair": NEGRO}},
    # Soldado de la FANB con casco y uniforme verde.
    "soldado": {"nombre": "Soldado FANB", "piel": "media",
                "partes": {"cabeza": "swat", "cuerpo": "swat", "piernas": "swat", "pies": "botas"},
                "colores": {"Swat": OLIVA, "Swat_Black": OLIVA_OSC, "Visor": (0.01, 0.01, 0.01)}},
    # Cabo Pérez: soldado sin casco, se quedó cubriendo la retirada.
    "cabo_perez": {"nombre": "Cabo Pérez", "piel": "oscura",
                   "partes": {"cabeza": "casual", "cuerpo": "swat", "piernas": "swat", "pies": "botas"},
                   "colores": {"Swat": OLIVA, "Swat_Black": OLIVA_OSC, "Hair": NEGRO}},
    # Policía nacional, todo azul marino.
    "policia": {"nombre": "Policía", "piel": "morena",
                "partes": {"cabeza": "traje", "cuerpo": "swat", "piernas": "swat", "pies": "botas"},
                "colores": {"Swat": AZUL_POLICIA, "Swat_Black": NEGRO, "Hair": NEGRO}},
    # Enfermero Luis: pijama quirúrgico verde agua y zapatos blancos.
    "enfermero": {"nombre": "Enfermero Luis", "piel": "media",
                  "partes": {"cabeza": "hoodie", "cuerpo": "franela", "piernas": "pantalon", "pies": "zapatillas"},
                  "colores": {"LightBrown": QUIRURGICO, "LightBlue": QUIRURGICO, "Red_Dark": BLANCO}},
    # Camillero José: pijama celeste.
    "camillero": {"nombre": "Camillero José", "piel": "oscura",
                  "partes": {"cabeza": "casual", "cuerpo": "franela", "piernas": "pantalon", "pies": "zapatillas"},
                  "colores": {"LightBrown": CELESTE, "LightBlue": CELESTE, "Red_Dark": BLANCO, "Hair": NEGRO}},
    # Médico con bata blanca.
    "medico": {"nombre": "Médico", "piel": "clara",
               "partes": {"cabeza": "barba", "cuerpo": "traje", "piernas": "pantalon", "pies": "zapatos"},
               "colores": {"Suit": BLANCO, "Tie": (0.05, 0.12, 0.3), "LightBlue": (0.08, 0.08, 0.09), "Hair": CANAS,
                           "Eyebrows": CANAS}},
    # Sr. Andrés: señor mayor con canas y sombrero de llanero.
    "sr_andres": {"nombre": "Sr. Andrés", "piel": "morena",
                  "partes": {"cabeza": "granjero", "cuerpo": "franela", "piernas": "pantalon", "pies": "botas_cuero"},
                  "colores": {"LightBrown": (0.3, 0.27, 0.2), "LightBlue": CAQUI, "Eyebrows": CANAS}},
    # Sr. Ramón: vecino de Petare con la franela de la Vinotinto.
    "sr_ramon": {"nombre": "Sr. Ramón", "piel": "media",
                 "partes": {"cabeza": "barba", "cuerpo": "franela", "piernas": "pantalon", "pies": "chancletas"},
                 "colores": {"LightBrown": VINOTINTO, "LightBlue": JEAN, "Hair": CANAS, "Eyebrows": CANAS}},
    # Motorizado: chaqueta negra, jean y botas.
    "motorizado": {"nombre": "Motorizado", "piel": "morena",
                   "partes": {"cabeza": "punk", "cuerpo": "hoodie", "piernas": "pantalon", "pies": "botas"},
                   "colores": {"Purple": NEGRO, "LightBlue": JEAN, "Red_Dark": NEGRO, "Red": (0.05, 0.03, 0.02)}},
    # Wilmer: mecánico de la base aérea, braga azul.
    "wilmer": {"nombre": "Wilmer", "piel": "morena",
               "partes": {"cabeza": "obrero", "cuerpo": "obrero", "piernas": "obrero", "pies": "obrero"},
               "colores": {"LightBrown": (0.03, 0.06, 0.16), "Brown": (0.03, 0.06, 0.16), "Brown2": (0.02, 0.04, 0.1)}},
    # Empleado de farmacia: chemise azul de la cadena, pantalón negro.
    "farmaceuta": {"nombre": "Farmacéutico", "piel": "media",
                   "partes": {"cabeza": "traje", "cuerpo": "franela", "piernas": "pantalon", "pies": "zapatos"},
                   "colores": {"LightBrown": AZUL_FARMACIA, "LightBlue": NEGRO, "Hair": NEGRO}},
    # Repartidor en moto: chaqueta morada, casco con visor y la caja térmica a la espalda.
    "delivery": {"nombre": "Delivery", "piel": "morena",
                 "partes": {"cabeza": "swat", "cuerpo": "hoodie", "piernas": "pantalon", "pies": "botas_trekking"},
                 "colores": {"Purple": MORADO_DELIVERY, "Swat": (0.03, 0.03, 0.03), "Swat_Black": MORADO_DELIVERY, "LightBlue": JEAN},
                 "caja": MORADO_DELIVERY},
    # Llanero de liqui liqui, sombrero y alpargatas.
    "llanero": {"nombre": "Llanero", "piel": "morena",
                "partes": {"cabeza": "granjero", "cuerpo": "traje", "piernas": "traje", "pies": "chancletas"},
                "colores": {"Suit": CREMA, "Tie": CREMA, "White": CREMA, "Suit": CREMA, "Beige": (0.06, 0.04, 0.02),
                            "Red": (0.06, 0.04, 0.02), "Red_Dark": (0.3, 0.26, 0.17)}},
    # Chamo tricolor: franela amarilla, jean azul y zapatos rojos.
    "tricolor": {"nombre": "Chamo tricolor", "piel": "oscura",
                 "partes": {"cabeza": "playa", "cuerpo": "franela", "piernas": "pantalon", "pies": "zapatillas"},
                 "colores": {"LightBrown": AMARILLO, "LightBlue": (0.01, 0.03, 0.2), "Red_Dark": ROJO, "White": ROJO,
                             "Hair": NEGRO}},
    # Kevin: el chamo del grupo, con la gorra roja de siempre.
    # AJ: ex teniente e ingeniera de la Aviación. Braga verde oliva, chaleco y botas.
    "aj": {"nombre": "AJ", "piel": "morena", "base": "mujer_soldier",
           "partes": {"cabeza": "m_soldado", "cuerpo": "m_soldado", "piernas": "m_soldado", "pies": "m_soldado"},
           "colores": {"Swat": OLIVA, "Black": OLIVA_OSC, "Hair_Brown": NEGRO}},
    # Capitana Yelitza Rivas, de Protección Civil: chaleco naranja reflectivo y pantalón azul marino.
    "rivas": {"nombre": "Cap. Rivas", "piel": "media", "base": "mujer_soldier",
              "partes": {"cabeza": "m_traje", "cuerpo": "m_obrera", "piernas": "m_soldado", "pies": "m_soldado"},
              "colores": {"Worker_Vest": (0.75, 0.16, 0.0), "Worker_Yellow": (0.6, 0.6, 0.55), "White": (0.01, 0.02, 0.12),
                          "Swat": (0.01, 0.02, 0.12), "Hair_Blond": NEGRO, "Hair_Brown": NEGRO}},
    # Dra. Carmen Salas: bata blanca, pantalón gris, cansada (canas en las sienes).
    "dra_salas": {"nombre": "Dra. Salas", "piel": "clara", "base": "mujer_soldier",
                  "partes": {"cabeza": "m_traje", "cuerpo": "m_traje", "piernas": "m_traje", "pies": "m_traje"},
                  "colores": {"Black": (0.58, 0.58, 0.56), "White": CELESTE, "Hair_Blond": CANAS}},
    # Civiles mujeres para las calles, escoltas y sobrevivientes.
    "enfermera": {"nombre": "Enfermera", "piel": "morena", "base": "mujer_soldier",
                  "partes": {"cabeza": "m_casual", "cuerpo": "m_casual", "piernas": "m_traje", "pies": "m_traje"},
                  "colores": {"White": QUIRURGICO, "Black": QUIRURGICO}},
    "vecina": {"nombre": "Vecina", "piel": "oscura", "base": "mujer_soldier",
               "partes": {"cabeza": "m_casual", "cuerpo": "m_casual", "piernas": "m_casual", "pies": "m_casual"},
               "colores": {"White": VINOTINTO, "Orange": JEAN, "Hair_Blond": NEGRO}},
    "estudiante": {"nombre": "Estudiante", "piel": "media", "base": "mujer_soldier",
                   "partes": {"cabeza": "m_punk", "cuerpo": "m_punk", "piernas": "m_punk", "pies": "m_punk"},
                   "colores": {"Pink": (0.02, 0.06, 0.25)}},
    # Álex Moreno (héroe): el aventurero de Quaternius tal cual (para fotos de los tres héroes).
    "alex": {"nombre": "Álex Moreno", "piel": "clara",
             "partes": {"cabeza": "barba", "cuerpo": "aventurero", "piernas": "cargo", "pies": "botas_trekking"},
             "colores": {}},
    # César Augusto (héroe, id "joluin"): chaqueta y pantalón gris oscuro, bolso rojo cruzado, zapatillas rojas y blancas, barba.
    "joluin": {"nombre": "César Augusto", "piel": "trigueña",
               "partes": {"cabeza": "barba", "cuerpo": "hoodie", "piernas": "pantalon", "pies": "zapatillas"},
               "colores": {"Purple": GRIS_OSC, "LightBlue": GRIS_OSC, "Red_Dark": ROJO_VIVO, "White": BLANCO,
                           "Hair": NEGRO, "Eyebrows": NEGRO, "Red": GRIS_OSC},
               "bolso": ROJO_VIVO},
    "kevin": {"nombre": "Kevin", "piel": "media",
              "partes": {"cabeza": "punk", "cuerpo": "punk", "piernas": "punk", "pies": "punk"},
              "colores": {}},
}


def importar(archivo):
    antes = set(bpy.data.objects)
    acts0 = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=R + "assets/personas/%s.gltf" % archivo)
    nuevos = [o for o in bpy.data.objects if o not in antes]
    acts = [a for a in bpy.data.actions if a not in acts0]
    for o in list(nuevos):
        if o.name.startswith("Icosphere"):
            nuevos.remove(o)
            bpy.data.objects.remove(o)
    return nuevos, acts


def pintar(ob, colores, piel):
    for i, m in enumerate(ob.data.materials):
        if m is None:
            continue
        base = m.name.split(".")[0]
        color = PIEL[piel] if base == "Skin" else (tuple(c * 0.8 for c in PIEL[piel]) if base == "Skin_Darker" else colores.get(base))
        nuevo = m.copy()
        ob.data.materials[i] = nuevo
        if color is not None and nuevo.use_nodes:
            b = nuevo.node_tree.nodes.get("Principled BSDF")
            if b:
                for l in list(b.inputs["Base Color"].links):
                    nuevo.node_tree.links.remove(l)   # el jean de Casual2 es textura: lo pasamos a color plano
                b.inputs["Base Color"].default_value = (*color, 1)


def caja_termica(arm, color):
    """Caja de delivery colgada del hueso del pecho (se exporta como hija del hueso)."""
    hueso = arm.data.bones["Chest"]
    pecho = arm.matrix_world @ hueso.head_local
    for nombre, tam, desp, col in (("caja", (0.44, 0.32, 0.44), (0, 0.27, -0.08), color),
                                   ("franja", (0.445, 0.325, 0.07), (0, 0.27, 0.02), (0.6, 0.6, 0.58))):
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        c = bpy.context.active_object
        c.name = nombre
        c.scale = tam
        bpy.ops.object.transform_apply(scale=True)
        m = bpy.data.materials.new(nombre)
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*col, 1)
        m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.5
        c.data.materials.append(m)
        destino = pecho + Vector(desp)
        c.parent = arm
        c.parent_type = "BONE"
        c.parent_bone = "Chest"
        bpy.context.view_layer.update()
        c.matrix_world = Matrix.Translation(destino)   # derecha, sin heredar el giro del hueso
        bpy.context.view_layer.update()


def _pieza_hueso(arm, nombre, tam, destino, giro_y, color, rugosidad=0.55):
    """Caja pegada al hueso del pecho, girada `giro_y` grados sobre el eje de delante (Y)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    c = bpy.context.active_object
    c.name = nombre
    c.scale = tam
    bpy.ops.object.transform_apply(scale=True)
    bev = c.modifiers.new("bisel", "BEVEL")
    bev.width = min(tam) * 0.35
    bev.segments = 3
    bpy.ops.object.modifier_apply(modifier="bisel")
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*color, 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = rugosidad
    c.data.materials.append(m)
    c.parent = arm
    c.parent_type = "BONE"
    c.parent_bone = "Chest"
    bpy.context.view_layer.update()
    c.matrix_world = Matrix.Translation(destino) @ Matrix.Rotation(math.radians(giro_y), 4, "Y")
    bpy.context.view_layer.update()


def bolso(arm, color):
    """Bolso cruzado sobre el pecho: correa del hombro izquierdo a la cadera derecha y la riñonera delante."""
    pecho = arm.matrix_world @ arm.data.bones["Chest"].head_local
    _pieza_hueso(arm, "bolso", (0.26, 0.09, 0.1), pecho + Vector((0.03, -0.175, 0.0)), -45, color, 0.45)
    _pieza_hueso(arm, "bolso_cierre", (0.24, 0.005, 0.012), pecho + Vector((0.03, -0.223, 0.02)), -45, (0.05, 0.05, 0.05), 0.3)
    # La correa sigue la línea del bolso (largo en Z: 90° más que el bolso, que es largo en X).
    _pieza_hueso(arm, "correa", (0.04, 0.012, 0.48), pecho + Vector((0.0, -0.15, -0.04)), 45, color, 0.6)
    _pieza_hueso(arm, "correa_atras", (0.04, 0.012, 0.48), pecho + Vector((0.0, 0.125, -0.04)), -45, color, 0.6)


def armar(pid, receta):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Base: el SWAT (esqueleto + 24 animaciones con nombres limpios).
    base, acts_base = importar(receta.get("base", "swat"))
    arm = next(o for o in base if o.type == "ARMATURE")
    for o in base:
        if o.type == "MESH":
            bpy.data.objects.remove(o)
    for parte, clave in receta["partes"].items():
        ref = PIEZAS[parte][clave]
        if isinstance(ref, tuple):
            archivo, nombre_obj = ref
        else:
            nombre_obj = ref
            archivo = ARCHIVO[nombre_obj.split("_")[0]]
        nuevos, acts = importar(archivo)
        for a in acts:
            bpy.data.actions.remove(a)
        pieza = next(o for o in nuevos if o.type == "MESH" and o.name.split(".")[0] == nombre_obj)
        mw = pieza.matrix_world.copy()
        pieza.parent = arm
        pieza.matrix_world = mw
        for md in pieza.modifiers:
            if md.type == "ARMATURE":
                md.object = arm
        pieza.name = parte
        pintar(pieza, receta["colores"], receta["piel"])
        for o in nuevos:
            if o != pieza:
                bpy.data.objects.remove(o)
    if "caja" in receta:
        caja_termica(arm, receta["caja"])
    if "bolso" in receta:
        bolso(arm, receta["bolso"])
    # Que el esqueleto quede con la pose de reposo para exportar.
    arm.name = "Esqueleto"
    os.makedirs(SALIDA, exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=SALIDA + pid + ".glb", export_format="GLB", use_selection=True,
                              export_animations=True, export_animation_mode="ACTIONS")
    log("exportado", pid, "acciones", len(bpy.data.actions))


# --- Foto de grupo ----------------------------------------------------------------------------
def foto(ids, salida):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    escena = bpy.context.scene
    n = len(ids)
    for i, pid in enumerate(ids):
        antes = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=SALIDA + pid + ".glb")
        nuevos = [o for o in bpy.data.objects if o not in antes]
        raiz = bpy.data.objects.new("r_" + pid, None)
        escena.collection.objects.link(raiz)
        for o in nuevos:
            if o.parent is None:
                o.parent = raiz
            if o.type == "ARMATURE":
                act = bpy.data.actions.get("Idle_Neutral") or bpy.data.actions.get("Idle")
                for a in bpy.data.actions:
                    if a.name.split(".")[0] == ("Wave" if pid in ("kevin", "sr_ramon") else "Idle_Neutral"):
                        act = a
                if o.animation_data is None:
                    o.animation_data_create()
                o.animation_data.action = act
                try:
                    o.animation_data.action_slot = act.slots[0]
                except Exception:
                    pass
        raiz.location = ((i - (n - 1) / 2) * 1.05, 0, 0)
        raiz.rotation_euler.z = math.radians(((n - 1) / 2 - i) * 2.5 + (140 if pid == "delivery" else 0))
        # Nombre debajo.
        cu = bpy.data.curves.new("t", "FONT")
        cu.body = PERSONAJES[pid]["nombre"]
        cu.size = 0.085
        cu.align_x = "CENTER"
        t = bpy.data.objects.new("t_" + pid, cu)
        escena.collection.objects.link(t)
        t.location = (raiz.location.x, -0.42, 0.04)
        t.rotation_euler = (math.radians(90), 0, 0)   # de pie, mirando a la cámara
        mt = bpy.data.materials.new("t")
        mt.use_nodes = True
        mt.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.9, 0.75, 0.3, 1)
        cu.materials.append(mt)
    escena.frame_set(20)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    piso = bpy.context.active_object
    mp = bpy.data.materials.new("piso")
    mp.use_nodes = True
    mp.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.05, 0.05, 0.055, 1)
    piso.data.materials.append(mp)
    mundo = bpy.data.worlds.new("w")
    escena.world = mundo
    mundo.use_nodes = True
    mundo.node_tree.nodes["Background"].inputs["Color"].default_value = (0.02, 0.022, 0.03, 1)
    for pos, e, c in [((-4, -6, 6), 2500, (1.0, 0.92, 0.85)), ((5, -3, 3), 900, (0.7, 0.8, 1.0)), ((0, 4, 4), 1500, (1.0, 0.5, 0.25))]:
        bpy.ops.object.light_add(type="AREA", location=pos)
        l = bpy.context.active_object
        l.data.energy = e
        l.data.size = 4
        l.data.color = c
        l.rotation_euler = (Vector((0, 0, 1)) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    ancho = n * 1.05
    bpy.ops.object.camera_add(location=(0, -max(6.0, ancho * 1.12), 1.1))
    cam = bpy.context.active_object
    cam.data.lens = 35
    cam.rotation_euler = (Vector((0, 0, 0.85)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    escena.camera = cam
    escena.render.engine = "CYCLES"
    escena.cycles.device = "CPU"
    escena.cycles.samples = MUESTRAS
    escena.cycles.use_denoising = True
    escena.render.resolution_x = 1920
    escena.render.resolution_y = 800
    try:
        escena.view_settings.view_transform = "AgX"
        escena.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    escena.render.filepath = salida
    bpy.ops.render.render(write_still=True)
    log("foto", salida)


ids = [p for p in PERSONAJES if CUALES is None or p in CUALES]
for pid in ids:
    try:
        armar(pid, PERSONAJES[pid])
    except Exception as e:
        import traceback
        log("ERROR", pid, traceback.format_exc())
hechos = [p for p in ids if os.path.exists(SALIDA + p + ".glb")]
if len(hechos) > 8:   # en dos fotos para que se vean grandes
    foto(hechos[:8], R + "renders/personajes_1.png")
    foto(hechos[8:], R + "renders/personajes_2.png")
else:
    foto(hechos, R + "renders/personajes.png")
log("listo")
LOG.close()
