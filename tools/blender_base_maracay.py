# Base Aérea El Libertador (Palo Negro, Maracay) hecha con código en Blender 5.
# Genera las piezas para el juego (assets/lugares/base_*.glb) y un render de la base completa.
# Ejes: en Blender el frente de cada pieza mira a +Y (en Godot eso es -Z, hacia la plataforma).
# Uso: blender -b --python tools/blender_base_maracay.py -- [muestras]
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix

R = "C:/Users/salad/Documents/zona-muerta/"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
MUESTRAS = int(args[0]) if args and args[0].isdigit() else 48
LOG = open(R + "renders/base_log.txt", "w", encoding="utf-8")
FUENTE = "C:/Windows/Fonts/arialbd.ttf"
rnd = random.Random(11)


def log(*a):
    LOG.write(" ".join(str(x) for x in a) + "\n")
    LOG.flush()


# --- Materiales ------------------------------------------------------------------------------
_mats = {}


def mat(nombre, color, rugoso=0.6, metal=0.0, emision=0.0, alfa=1.0):
    if nombre in _mats:
        return _mats[nombre]
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rugoso
    b.inputs["Metallic"].default_value = metal
    if emision > 0:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emision
    if alfa < 1.0:
        b.inputs["Alpha"].default_value = alfa
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            m.blend_method = "BLEND"
    _mats[nombre] = m
    return m


def materiales():
    _mats.clear()
    return {
        "lamina": mat("lamina", (0.36, 0.37, 0.33), 0.5, 0.6),
        "verde": mat("verde_militar", (0.07, 0.1, 0.045), 0.7, 0.2),
        "crema": mat("crema", (0.62, 0.5, 0.3), 0.75),
        "cuadro_rojo": mat("cuadro_rojo", (0.55, 0.03, 0.02), 0.6),
        "lamina_oxido": mat("lamina_oxido", (0.32, 0.17, 0.08), 0.8, 0.3),
        "acero": mat("acero", (0.12, 0.13, 0.14), 0.5, 0.8),
        "porton": mat("porton", (0.03, 0.07, 0.18), 0.6, 0.4),
        "concreto": mat("concreto", (0.5, 0.49, 0.46), 0.85),
        "concreto_osc": mat("concreto_osc", (0.3, 0.3, 0.29), 0.9),
        "blanco": mat("pintura_blanca", (0.72, 0.71, 0.68), 0.7),
        "vidrio": mat("vidrio", (0.06, 0.09, 0.1), 0.05, 0.2, alfa=0.45),
        "vidrio_roto": mat("vidrio_roto", (0.02, 0.02, 0.025), 0.4),
        "amarillo": mat("amarillo", (0.75, 0.55, 0.02), 0.5),
        "negro": mat("negro", (0.02, 0.02, 0.02), 0.6),
        "rojo": mat("rojo", (0.5, 0.02, 0.02), 0.5),
        "azul": mat("azul", (0.01, 0.06, 0.35), 0.5),
        "luz": mat("luz", (1.0, 0.9, 0.7), 0.3, emision=1.5),
        "hollin": mat("hollin", (0.03, 0.025, 0.02), 0.95),
        "madera": mat("madera", (0.3, 0.18, 0.08), 0.7),
        "alambre": mat("alambre", (0.35, 0.35, 0.36), 0.5, 0.8),
        "sangre": mat("sangre", (0.09, 0.0, 0.002), 0.2),
        "sangre_seca": mat("sangre_seca", (0.035, 0.004, 0.002), 0.55),
        "bala": mat("bala", (0.01, 0.01, 0.01), 0.9),
        "caucho": mat("caucho", (0.02, 0.02, 0.02), 0.85),
        "rin": mat("rin", (0.25, 0.25, 0.26), 0.45, 0.8),
        "verde_osc": mat("verde_osc", (0.05, 0.075, 0.035), 0.7, 0.2),
        "tanque": mat("tanque", (0.6, 0.6, 0.58), 0.35, 0.85),
        "rejilla_piso": mat("rejilla_piso", (0.2, 0.2, 0.2), 0.6, 0.7),
        "faro": mat("faro", (0.8, 0.8, 0.7), 0.1, 0.0),
        "naranja": mat("naranja", (0.9, 0.3, 0.0), 0.5),
    }


# --- Piezas sueltas ----------------------------------------------------------------------------
def caja(col, centro, tam, m, rot_z=0.0, nombre="pieza", rot_y=0.0):
    """Caja de tamaño 'tam' centrada en 'centro', girada en Z y/o Y alrededor de su propio centro."""
    me = bpy.data.meshes.new(nombre)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    rot = Matrix.Rotation(rot_z, 3, "Z") @ Matrix.Rotation(rot_y, 3, "Y")
    for v in bm.verts:
        v.co = rot @ Vector((v.co.x * tam[0], v.co.y * tam[1], v.co.z * tam[2])) + Vector(centro)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    ob = bpy.data.objects.new(nombre, me)
    col.objects.link(ob)
    return ob


def cilindro(col, centro, radio, alto, m, lados=16, eje="Z", radio2=None, nombre="cil"):
    me = bpy.data.meshes.new(nombre)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=lados, radius1=radio, radius2=radio if radio2 is None else radio2, depth=alto)
    giro = {"Z": Matrix.Identity(3), "X": Matrix.Rotation(math.pi / 2, 3, "Y"), "Y": Matrix.Rotation(math.pi / 2, 3, "X")}[eje]
    for v in bm.verts:
        v.co = giro @ v.co + Vector(centro)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    ob = bpy.data.objects.new(nombre, me)
    col.objects.link(ob)
    return ob


def texto(col, cuerpo, pos, tam, m, rot=(90, 0, 180), grosor=0.03):
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body = cuerpo
    cu.size = tam
    cu.extrude = grosor
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    try:
        cu.font = bpy.data.fonts.load(FUENTE, check_existing=True)
    except Exception:
        pass
    ob = bpy.data.objects.new("txt", cu)
    col.objects.link(ob)
    ob.location = pos
    ob.rotation_euler = tuple(math.radians(r) for r in rot)
    cu.materials.append(m)
    return ob


def mancha(col, centro, cara, tam, m, gotas=True, puntas=9):
    """Salpicadura irregular pegada a una superficie. cara: "+Y", "-Y", "+X", "-X" o "Z" (piso)."""
    n = max(10, puntas * 2)
    pts = []
    fase = rnd.uniform(0, 6.28)
    estira = rnd.uniform(0.6, 1.0)   # charcos alargados
    for k in range(n):
        a = 2 * math.pi * k / n
        # Borde ondulado suave (suma de senos), nunca puntas de estrella.
        r = tam * (0.85 + 0.12 * math.sin(3 * a + fase) + 0.08 * math.sin(5 * a + 2 * fase) + rnd.uniform(-0.05, 0.05))
        pts.append((math.cos(a) * r, math.sin(a) * r * estira))
    c = Vector(centro)
    def en(u, v, sep=0.0):
        if cara == "Z":
            return c + Vector((u, v, sep))
        if cara in ("+Y", "-Y"):
            s = 1 if cara == "+Y" else -1
            return c + Vector((u, s * sep, v))
        s = 1 if cara == "+X" else -1
        return c + Vector((s * sep, u, v))
    verts = [tuple(en(0, 0, 0.012))] + [tuple(en(u, v, 0.012)) for (u, v) in pts]
    caras = [(0, i + 1, (i + 1) % n + 1) for i in range(n)]
    if cara in ("-Y", "+X"):
        caras = [f[::-1] for f in caras]
    malla(col, verts, caras, m, "mancha")
    # Gotitas sueltas alrededor (salpicadura).
    if tam > 0.2:
        for k in range(rnd.randint(3, 7)):
            a = rnd.uniform(0, 6.28)
            d = tam * rnd.uniform(1.2, 1.9)
            g = tam * rnd.uniform(0.05, 0.12)
            u0, v0 = math.cos(a) * d, math.sin(a) * d
            gv = [tuple(en(u0, v0, 0.012))] + [tuple(en(u0 + math.cos(b) * g, v0 + math.sin(b) * g, 0.012)) for b in [i * 6.28 / 8 for i in range(8)]]
            gc = [(0, i + 1, (i + 1) % 8 + 1) for i in range(8)]
            if cara in ("-Y", "+X"):
                gc = [f[::-1] for f in gc]
            malla(col, gv, gc, m, "gota")
    # Chorreones hacia abajo en las paredes.
    if gotas and cara != "Z":
        for k in range(rnd.randint(2, 5)):
            u = rnd.uniform(-tam * 0.7, tam * 0.7)
            largo = rnd.uniform(tam * 0.8, tam * 3.0)
            ancho = rnd.uniform(0.03, 0.07)
            v0 = -tam * 0.3
            q = [en(u - ancho, v0, 0.013), en(u + ancho, v0, 0.013), en(u + ancho * 0.4, v0 - largo, 0.013), en(u - ancho * 0.4, v0 - largo, 0.013)]
            f = (0, 1, 2, 3) if cara not in ("-Y", "+X") else (3, 2, 1, 0)
            malla(col, [tuple(x) for x in q], [f], m, "chorreon")


def balazos(col, centro, cara, ancho, alto, cuantos, m):
    """Huecos de bala regados sobre una superficie."""
    for k in range(cuantos):
        u = rnd.uniform(-ancho / 2, ancho / 2)
        v = rnd.uniform(-alto / 2, alto / 2)
        p = Vector(centro) + (Vector((u, 0, v)) if cara in ("+Y", "-Y") else Vector((0, u, v)))
        mancha(col, tuple(p), cara, rnd.uniform(0.03, 0.06), m, gotas=False, puntas=4)


def malla(col, verts, caras, m, nombre="malla"):
    me = bpy.data.meshes.new(nombre)
    me.from_pydata(verts, [], caras)
    me.update()
    me.materials.append(m)
    ob = bpy.data.objects.new(nombre, me)
    col.objects.link(ob)
    if nombre in ("mancha", "gota", "chorreon"):
        ob["marca"] = True   # sangre/balazo pegado: se revisa que toque una superficie y va sin colisión
    return ob


def _juntar(obs, nombre):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = nombre
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return ob


def unir(col, nombre):
    """Junta la pieza en dos objetos: el sólido (con colisión en el juego) y "<nombre>_marcas" (sangre y
    balazos, sin colisión). Las marcas que no tocan ninguna superficie (caían en el hueco de una puerta o
    ventana y quedaban flotando) se borran."""
    from mathutils.bvhtree import BVHTree
    bpy.ops.object.select_all(action="DESELECT")
    for o in list(col.objects):
        if o.type in ("FONT", "CURVE"):
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            bpy.ops.object.convert(target="MESH")
            o.select_set(False)
    solidos = [o for o in col.objects if o.type == "MESH" and not o.get("marca")]
    marcas = [o for o in col.objects if o.type == "MESH" and o.get("marca")]
    ob = _juntar(solidos, nombre)
    log(nombre, "triángulos", sum(len(p.vertices) - 2 for p in ob.data.polygons))
    arbol = BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get())
    quedan = []
    flotando = 0
    for m in marcas:
        mw = m.matrix_world
        pts = [mw @ v.co for v in m.data.vertices]
        centro = sum(pts, Vector()) / len(pts)
        en_piso = centro.z < 0.03   # el piso de la base lo pone el juego
        cerca = arbol.find_nearest(centro)
        if en_piso or (cerca[0] is not None and cerca[3] < 0.05):
            quedan.append(m)
        else:
            flotando += 1
            bpy.data.objects.remove(m, do_unlink=True)
    log(nombre, "marcas", len(quedan), "quitadas por flotar", flotando)
    if quedan:
        mk = _juntar(quedan, nombre + "_marcas")
        ob["marcas"] = mk.name
    return ob


def exportar(ob, nombre):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    if ob.get("marcas") and ob["marcas"] in bpy.data.objects:
        bpy.data.objects[ob["marcas"]].select_set(True)
    bpy.ops.export_scene.gltf(filepath=R + "assets/lugares/%s.glb" % nombre, use_selection=True, export_format="GLB", export_apply=True)


# =============================================================================================
#  HANGAR: paredes de 7 m, bóveda de lámina corrugada hasta 13 m, cerchas de acero por dentro,
#  portón corredizo a medio abrir y ventanas altas. Boca hacia +Y.
# =============================================================================================
ANCHO, LARGO, PARED, FLECHA = 24.0, 30.0, 7.0, 6.0


def perfil_boveda(n=28):
    """Puntos (x, z) de la bóveda, de pared a pared."""
    pts = []
    for k in range(n + 1):
        t = k / n
        a = math.pi * t
        x = -ANCHO / 2 * math.cos(a)
        z = PARED + FLECHA * math.sin(a)
        pts.append((x, z))
    return pts


def hangar(col, M, numero):
    y0, y1 = -LARGO / 2, LARGO / 2
    # Lámina corrugada: la bóveda en tiras con ondas (dos alturas alternadas) a lo largo.
    pts = perfil_boveda(36)
    verts, caras = [], []
    ondas = 120
    for i, (x, z) in enumerate(pts):
        nx, nz = (x / (ANCHO / 2)) * 0.0, 1.0
        # normal aproximada del arco para "ondular" hacia afuera
        a = math.pi * i / (len(pts) - 1)
        nx, nz = -math.cos(a) * 0.5, math.sin(a)
        largo_n = math.hypot(nx, nz)
        nx, nz = nx / largo_n, nz / largo_n
        fila = []
        for j in range(ondas + 1):
            y = y0 + (y1 - y0) * j / ondas
            d = 0.06 if j % 2 == 0 else 0.0
            verts.append((x + nx * d, y, z + nz * d))
    for i in range(len(pts) - 1):
        for j in range(ondas):
            a = i * (ondas + 1) + j
            caras.append((a, a + 1, a + ondas + 2, a + ondas + 1))
    malla(col, verts, caras, M["lamina"], "boveda")
    # Paredes laterales de lámina (con chorreones de óxido) y fondo.
    for lado in (-1, 1):
        caja(col, (lado * ANCHO / 2, 0, PARED / 2), (0.25, LARGO, PARED), M["verde"], nombre="pared")
        caja(col, (lado * (ANCHO / 2 + 0.13), 0, 0.5), (0.04, LARGO, 1.0), M["concreto_osc"], nombre="zocalo")
        for k in range(6):
            yy = rnd.uniform(y0 + 2, y1 - 2)
            caja(col, (lado * (ANCHO / 2 + 0.14), yy, PARED / 2 + 0.5), (0.02, rnd.uniform(0.3, 0.8), PARED - 2), M["lamina_oxido"], nombre="oxido")
        # Ventanas altas a lo largo (algunas rotas: negras).
        for k in range(5):
            yy = y0 + 3 + k * 6
            caja(col, (lado * (ANCHO / 2 + 0.13), yy, PARED - 1.2), (0.04, 3.6, 1.1), M["vidrio_roto"] if rnd.random() < 0.4 else M["vidrio"], nombre="ventana")
            caja(col, (lado * (ANCHO / 2 + 0.15), yy, PARED - 1.2), (0.05, 3.8, 0.12), M["acero"], nombre="marco")
    # Fondo cerrado: lámina hasta la bóveda (tímpano) + puerta de personal.
    caja(col, (0, y0, PARED / 2), (ANCHO, 0.25, PARED), M["verde"], nombre="fondo")
    tim = [(x * 1.01, y0, z + 0.08) for (x, z) in perfil_boveda(36)]   # un poco más grande: sin rendijas de luz
    tim_v = [(0, y0, PARED)] + tim
    malla(col, tim_v, [tuple([0] + list(range(1, len(tim_v))))], M["verde"], "timpano_fondo")
    caja(col, (6, y0 + 0.16, 1.1), (1.0, 0.06, 2.2), M["porton"], nombre="puerta_personal")
    # Frente: marco de acero, tímpano de lámina sobre la boca y franja tricolor.
    boca_alto = 9.0
    caja(col, (0, y1, boca_alto + 0.2), (ANCHO + 0.4, 0.5, 0.4), M["acero"], nombre="dintel")
    for lado in (-1, 1):
        caja(col, (lado * (ANCHO / 2), y1, PARED / 2), (0.5, 0.5, PARED), M["porton"], nombre="columna")
    tim_f = [(x, y1 + 0.05, max(z, boca_alto + 0.4)) for (x, z) in perfil_boveda(36)]
    malla(col, [(0, y1 + 0.05, boca_alto + 0.4)] + tim_f, [tuple([0] + list(range(1, len(tim_f) + 1)))[::-1]], M["verde"], "timpano_frente")
    for k, c in enumerate(("amarillo", "azul", "rojo")):
        caja(col, (0, y1 + 0.12, boca_alto + 1.0 + k * 0.45), (ANCHO * 0.7, 0.04, 0.4), M[c], nombre="tricolor")
    texto(col, "HANGAR %d" % numero, (0, y1 + 0.16, boca_alto + 3.0), 1.2, M["blanco"], rot=(90, 0, 180))
    # Riel y portón corredizo: un tramo cerrado a la izquierda (x -12..-4), el resto abierto.
    caja(col, (0, y1 + 0.35, boca_alto - 0.1), (ANCHO, 0.2, 0.2), M["acero"], nombre="riel")
    caja(col, (-8, y1 + 0.4, boca_alto / 2), (8.0, 0.25, boca_alto - 0.3), M["porton"], nombre="porton")
    for k in range(9):
        caja(col, (-11.6 + k * 0.95, y1 + 0.55, boca_alto / 2), (0.08, 0.06, boca_alto - 0.4), M["acero"], nombre="nervio")
    caja(col, (-8, y1 + 0.55, boca_alto / 2 - 0.5), (7.6, 0.05, 0.8), M["amarillo"], nombre="franja_porton")
    # Estructura interior: cerchas de acero cada 5 m siguiendo la bóveda.
    pb = perfil_boveda(14)
    for k in range(7):
        yy = y0 + 2 + k * 4.4
        for i in range(len(pb) - 1):
            (xa, za), (xb, zb) = pb[i], pb[i + 1]
            c = Vector(((xa + xb) / 2, yy, (za + zb) / 2 - 0.3))
            largo = math.hypot(xb - xa, zb - za)
            caja(col, c, (largo + 0.05, 0.25, 0.35), M["acero"], nombre="cercha", rot_y=-math.atan2(zb - za, xb - xa))
        caja(col, (0, yy, PARED + 0.2), (ANCHO - 0.6, 0.18, 0.18), M["acero"], nombre="tensor")
        # Lámparas colgantes.
        if k % 2 == 1:
            for x in (-5, 5):
                caja(col, (x, yy, PARED + FLECHA - 2.5), (0.04, 0.04, 2.0), M["acero"], nombre="cable")
                cilindro(col, (x, yy, PARED + FLECHA - 3.6), 0.35, 0.3, M["luz"] if rnd.random() < 0.5 else M["acero"], 12, radio2=0.12, nombre="lampara")
    # Piso: losa con línea amarilla de seguridad y manchas de aceite / hollín.
    caja(col, (0, 0, 0.05), (ANCHO - 0.3, LARGO - 0.3, 0.1), M["concreto"], nombre="losa")
    for x in (-ANCHO / 2 + 1.5, ANCHO / 2 - 1.5):
        caja(col, (x, 0, 0.105), (0.15, LARGO - 3, 0.01), M["amarillo"], nombre="linea")
    for k in range(5):
        caja(col, (rnd.uniform(-8, 8), rnd.uniform(-10, 10), 0.104), (rnd.uniform(1, 3), rnd.uniform(1, 3), 0.005), M["hollin"], rot_z=rnd.uniform(0, 3), nombre="mancha")
    # --- El desastre: aquí adentro se atrincheraron y no sirvió de nada ---
    # Portón: manos ensangrentadas, chorreones y balazos.
    for k in range(5):   # dentro del portón cerrado (x -12..-4): nada queda en el aire
        mancha(col, (-8 + rnd.uniform(-2.5, 2.5), y1 + 0.58, rnd.uniform(1.0, 2.2)), "+Y", rnd.uniform(0.15, 0.4), M["sangre"])
    for k in range(4):
        mancha(col, (-10.5 + k * 0.5, y1 + 0.58, 1.3 + rnd.uniform(-0.2, 0.2)), "+Y", 0.09, M["sangre"], gotas=True, puntas=5)
    balazos(col, (-8, y1 + 0.58, 3.0), "+Y", 7.0, 5.0, 40, M["bala"])
    # Hollín de un incendio: sobre el portón cerrado y subiendo por el tímpano (solo donde hay lámina).
    for k in range(3):
        mancha(col, (-6.0 + rnd.uniform(-1, 1), y1 + 0.58, 4.5 + k * 1.3), "+Y", rnd.uniform(0.6, 1.0), M["hollin"], gotas=False)
    for k in range(4):
        mancha(col, (rnd.uniform(-7, 7), y1 + 0.07, boca_alto + 1.2 + rnd.uniform(0, 1.6)), "+Y", rnd.uniform(0.6, 1.1), M["hollin"], gotas=False)
    # Piso: charcos grandes, un rastro desde la boca hacia el fondo y sangre seca vieja.
    for k in range(5):
        mancha(col, (rnd.uniform(-9, 9), rnd.uniform(-12, 10), 0.11), "Z", rnd.uniform(0.7, 1.6), M["sangre"], puntas=11)
    for k in range(12):
        t = k / 11
        mancha(col, (3 - t * 5 + rnd.uniform(-0.2, 0.2), y1 - 1 - t * 18, 0.11), "Z", rnd.uniform(0.25, 0.45), M["sangre_seca"], puntas=6)
    # Paredes de adentro: salpicaduras y balazos.
    for lado in (-1, 1):
        cara = "-X" if lado > 0 else "+X"
        for k in range(4):
            mancha(col, (lado * (ANCHO / 2 - 0.14), rnd.uniform(-12, 12), rnd.uniform(1.0, 2.4)), cara, rnd.uniform(0.25, 0.6), M["sangre"])
        balazos(col, (lado * (ANCHO / 2 - 0.14), rnd.uniform(-6, 6), 2.0), cara, 10, 2.5, 25, M["bala"])
    oficinas(col, M, y0)
    # Escalera de servicio y repisas de herramientas contra la pared del fondo.
    for x in (-8, -4):
        caja(col, (x, y0 + 0.8, 1.2), (3.0, 0.6, 0.06), M["acero"], nombre="repisa")
        caja(col, (x, y0 + 0.8, 2.0), (3.0, 0.6, 0.06), M["acero"], nombre="repisa")
        for dx in (-1.45, 1.45):
            caja(col, (x + dx, y0 + 0.8, 1.2), (0.06, 0.06, 2.4), M["acero"], nombre="pata")


def oficinas(col, M, y0):
    """Bloque de oficinas de dos pisos contra el fondo izquierdo del hangar (x -11.8..-4, y y0..y0+7),
    con ventanas y puertas hacia el hangar, escalera por fuera y baranda en la azotea (mezzanine)."""
    x0, x1 = -11.8, -4.0
    ya, yb = y0 + 0.15, y0 + 7.0
    piso = 3.0
    for nivel in range(2):
        z = nivel * piso
        # Pared de frente (hacia +Y, al hangar) con dos ventanas y una puerta por piso.
        for (xa, xb) in ((x0, -10.4), (-9.2, -7.4), (-6.2, -5.6), (-4.6, x1)):
            caja(col, ((xa + xb) / 2, yb, z + piso / 2), (xb - xa, 0.2, piso), M["crema"], nombre="ofi_muro")
        for (xa, xb) in ((-10.4, -9.2), (-7.4, -6.2)):
            caja(col, ((xa + xb) / 2, yb, z + 0.5), (xb - xa, 0.2, 1.0), M["crema"], nombre="ofi_antepecho")
            caja(col, ((xa + xb) / 2, yb, z + piso - 0.4), (xb - xa, 0.2, 0.8), M["crema"], nombre="ofi_dintel")
            caja(col, ((xa + xb) / 2, yb + 0.02, z + 1.4), (xb - xa, 0.03, 1.0), M["vidrio_roto"] if rnd.random() < 0.5 else M["vidrio"], nombre="ofi_vidrio")
        caja(col, (-5.1, yb, z + piso - 0.45), (1.0, 0.2, 0.9), M["crema"], nombre="ofi_dintel_puerta")
        # Pared lateral y división interna.
        caja(col, (x1, (ya + yb) / 2, z + piso / 2), (0.2, yb - ya, piso), M["crema"], nombre="ofi_muro")
        caja(col, (-8.0, (ya + yb) / 2, z + piso / 2), (0.12, yb - ya, piso), M["crema"], nombre="ofi_division")
        # Losa, escritorio, archivador y silla en cada oficina.
        caja(col, ((x0 + x1) / 2, (ya + yb) / 2, z + piso), ((x1 - x0), (yb - ya), 0.2), M["concreto_osc"], nombre="ofi_losa")
        for cx in (-10.0, -6.0):
            caja(col, (cx, ya + 2.0, z + 0.75), (1.6, 0.8, 0.06), M["madera"], nombre="escritorio")
            for dx in (-0.7, 0.7):
                caja(col, (cx + dx, ya + 2.0, z + 0.37), (0.06, 0.7, 0.74), M["acero"], nombre="pata")
            caja(col, (cx - 1.4, ya + 0.5, z + 0.7), (0.5, 0.6, 1.4), M["acero"], nombre="archivador")
            caja(col, (cx + rnd.uniform(-0.6, 0.6), ya + 3.2, z + 0.25), (0.45, 0.45, 0.5), M["negro"], rot_z=rnd.uniform(0, 3), nombre="silla")
            # Papeles regados.
            for k in range(6):
                caja(col, (cx + rnd.uniform(-1.5, 1.5), ya + rnd.uniform(1, 6), z + 0.11), (0.21, 0.29, 0.005), M["blanco"], rot_z=rnd.uniform(0, 3), nombre="papel")
        texto(col, ["OPERACIONES", "MANTENIMIENTO"][nivel], ((x0 + x1) / 2, yb + 0.12, z + piso - 0.2), 0.22, M["azul"])
    # Escalera por fuera, pegada a la pared lateral derecha: sube del fondo hacia el frente y llega a un
    # descanso con baranda delante de la puerta del segundo piso (antes subía hacia el fondo y moría
    # contra la pared, sin llevar a ningún lado).
    escalones = 12
    paso = 0.42
    for k in range(escalones):
        y = yb - 0.6 - (escalones - 1 - k) * paso
        caja(col, (x1 + 0.7, y, (k + 1) * piso / escalones - 0.06), (1.2, paso, 0.12), M["acero"], nombre="escalon")
    # Pasamanos: un poste cada 3 escalones y un tramo de tubo a la altura de cada escalón.
    for k in range(escalones):
        y = yb - 0.6 - (escalones - 1 - k) * paso
        alto = (k + 1) * piso / escalones
        caja(col, (x1 + 1.27, y, alto + 0.95), (0.05, paso + 0.02, 0.05), M["amarillo"], nombre="pasamanos")
        if k % 3 == 0 or k == escalones - 1:
            caja(col, (x1 + 1.27, y, alto + 0.47), (0.05, 0.05, 0.95), M["amarillo"], nombre="poste")
    # Descanso: sobre el último escalón y por delante del frente hasta la puerta de arriba (x -5.6..-4.6).
    caja(col, (x1 + 0.7, yb + 0.25, piso - 0.06), (1.2, 1.3, 0.12), M["acero"], nombre="descanso")
    caja(col, ((-6.0 + x1 + 1.3) / 2, yb + 0.75, piso - 0.06), (x1 + 1.3 + 6.0, 1.1, 0.12), M["acero"], nombre="descanso")
    for bx in (-6.0, -5.1, -4.2, -3.3, x1 + 1.25):   # solo sobre el descanso (antes dos quedaban en el aire)
        caja(col, (bx, yb + 1.28, piso + 0.5), (0.05, 0.05, 1.0), M["amarillo"], nombre="baranda")
    caja(col, ((-6.0 + x1 + 1.3) / 2, yb + 1.28, piso + 1.0), (x1 + 1.3 + 6.0, 0.06, 0.06), M["amarillo"], nombre="baranda")
    caja(col, (-6.0, yb + 0.75, piso + 0.5), (0.05, 1.1, 0.05), M["amarillo"], nombre="baranda")
    # Baranda en la azotea.
    for k in range(9):
        caja(col, (x0 + 0.2 + k * 0.95, yb + 0.05, 2 * piso + 0.5), (0.05, 0.05, 1.0), M["amarillo"], nombre="baranda")
    caja(col, ((x0 + x1) / 2, yb + 0.05, 2 * piso + 1.0), (x1 - x0, 0.06, 0.06), M["amarillo"], nombre="baranda")
    # Sangre en la puerta de abajo y en la escalera: alguien subió herido.
    mancha(col, (-5.1, yb + 0.12, 1.2), "+Y", 0.35, M["sangre"])
    for k in range(5):
        kk = 1 + k * 2
        mancha(col, (x1 + 0.7, yb - 0.6 - (escalones - 1 - kk) * paso, (kk + 1) * piso / escalones + 0.01), "Z", 0.18, M["sangre_seca"], puntas=6)
    mancha(col, (-5.1, yb + 0.6, piso + 0.01), "Z", 0.3, M["sangre_seca"], puntas=8)


# =============================================================================================
#  TORRE DE CONTROL con edificio de operaciones (con puerta) al frente.
# =============================================================================================
def torre(col, M):
    # Fuste octogonal de concreto con ventanitas de la escalera.
    cilindro(col, (0, 0, 9), 2.8, 18, M["concreto"], 8, nombre="fuste")
    for k in range(5):
        caja(col, (0, 2.75, 3 + k * 3.2), (0.6, 0.2, 1.0), M["vidrio"], nombre="ventanita")
    # Cabina: losa, vidrio inclinado (más ancho arriba), techo y baranda.
    caja(col, (0, 0, 18.2), (8.6, 8.6, 0.4), M["concreto"], nombre="losa_cabina")
    # Cuadros rojos y blancos pegados a las 8 caras del fuste (apotema = 2,8 · cos 22,5° ≈ 2,59), dos por cara.
    for fila in range(2):
        for cara in range(8):
            a = math.pi / 8 + cara * math.pi / 4
            for k, lado in enumerate((-1, 1)):
                c = "cuadro_rojo" if (cara * 2 + k + fila) % 2 == 0 else "blanco"
                px = math.cos(a) * 2.6 - math.sin(a) * lado * 0.535
                py = math.sin(a) * 2.6 + math.cos(a) * lado * 0.535
                caja(col, (px, py, 16.6 + fila * 0.7), (0.06, 1.05, 0.7), M[c], rot_z=a, nombre="cuadro")
    cilindro(col, (0, 0, 19.7), 4.0, 2.8, M["vidrio"], 8, radio2=4.6, nombre="vidrio_cabina")
    cilindro(col, (0, 0, 21.3), 4.9, 0.4, M["cuadro_rojo"], 8, nombre="techo_cabina")
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        caja(col, (math.cos(a) * 4.3, math.sin(a) * 4.3, 19.7), (0.12, 0.12, 2.8), M["acero"], rot_z=a, nombre="parante")
    for k in range(16):
        a = k * math.pi / 8
        caja(col, (math.cos(a) * 4.7, math.sin(a) * 4.7, 18.9), (0.05, 0.05, 1.0), M["acero"], nombre="baranda")
    cilindro(col, (0, 0, 19.4), 4.75, 0.06, M["acero"], 16, nombre="pasamanos")
    # Antenas y radar en el techo.
    caja(col, (1.5, 0, 23.0), (0.08, 0.08, 3.2), M["acero"], nombre="antena")
    caja(col, (-1.8, 1.2, 22.4), (0.06, 0.06, 2.0), M["acero"], nombre="antena")
    cilindro(col, (-1.2, -1.6, 22.0), 0.7, 0.15, M["blanco"], 16, nombre="radar")
    cilindro(col, (0, 0, 22.2), 0.12, 1.0, M["rojo"], 8, nombre="baliza")
    # Edificio de operaciones (8 x 7 x 4) con puerta al frente y la radio adentro.
    ox, oy = 5.0, 0.0
    vano = [(-0.9 + ox, 0.9 + ox)]
    for lado in (-1, 1):
        caja(col, (ox + lado * 4.0, oy, 2.0), (0.25, 7.0, 4.0), M["crema"], nombre="muro")
    caja(col, (ox, oy - 3.5, 2.0), (8.0, 0.25, 4.0), M["crema"], nombre="muro")
    for lado in (-1, 1):
        caja(col, (ox + lado * 4.14, oy, 0.4), (0.04, 7.0, 0.8), M["azul"], nombre="franja")
    # Frente (+Y) con la puerta en el medio y dos ventanas.
    for (xa, xb) in ((ox - 4.0, ox - 0.9), (ox + 0.9, ox + 4.0)):
        caja(col, ((xa + xb) / 2, oy + 3.5, 2.0), (xb - xa, 0.25, 4.0), M["crema"], nombre="frente")
        caja(col, ((xa + xb) / 2, oy + 3.64, 0.4), (xb - xa, 0.04, 0.8), M["azul"], nombre="franja")
        caja(col, ((xa + xb) / 2, oy + 3.64, 2.0), (1.4, 0.04, 1.0), M["vidrio_roto"], nombre="ventana")
    caja(col, (ox, oy + 3.5, 3.3), (1.8, 0.25, 1.4), M["crema"], nombre="dintel")
    caja(col, (ox, oy, 4.1), (8.4, 7.4, 0.25), M["concreto_osc"], nombre="techo")
    caja(col, (ox, oy, 0.05), (7.8, 6.8, 0.1), M["concreto"], nombre="piso")
    # Letrero sobre la puerta (los nombres reales de la base y del componente militar).
    caja(col, (ox, oy + 3.66, 3.55), (6.6, 0.05, 0.75), M["azul"], nombre="letrero")
    texto(col, "BASE AÉREA EL LIBERTADOR", (ox, oy + 3.7, 3.65), 0.32, M["blanco"])
    texto(col, "AVIACIÓN MILITAR", (ox, oy + 3.7, 3.33), 0.22, M["amarillo"])
    # El desastre: manos en el marco de la puerta, sangre en el frente y en el piso, balazos.
    for k in range(4):
        mancha(col, (ox + rnd.choice((-1.1, 1.1)) + rnd.uniform(-0.2, 0.2), oy + 3.66, rnd.uniform(1.0, 1.9)), "+Y", rnd.uniform(0.08, 0.14), M["sangre"], puntas=5)
    for k in range(3):
        mancha(col, (ox + rnd.uniform(-3.5, 3.5), oy + 3.66, rnd.uniform(0.8, 2.5)), "+Y", rnd.uniform(0.3, 0.6), M["sangre"])
    balazos(col, (ox, oy + 3.66, 2.0), "+Y", 7.5, 3.0, 35, M["bala"])
    for k in range(3):
        mancha(col, (ox + rnd.uniform(-2.5, 2.5), oy + rnd.uniform(-2.5, 2.0), 0.11), "Z", rnd.uniform(0.6, 1.2), M["sangre"], puntas=10)
    for k in range(4):
        mancha(col, (rnd.uniform(-0.8, 0.8), 2.59, rnd.uniform(0.6, 2.0)), "+Y", rnd.uniform(0.25, 0.45), M["sangre"])
    # Mesón con la radio adentro, junto a la puerta.
    caja(col, (ox + 2.2, oy + 2.6, 0.5), (2.4, 0.8, 1.0), M["madera"], nombre="meson")
    caja(col, (ox + 2.2, oy + 2.6, 1.15), (0.6, 0.4, 0.3), M["negro"], nombre="radio")


# =============================================================================================
#  GARITA, ASTA y CERCA con alambre de púas (tramo que se repite en el juego).
# =============================================================================================
def garita(col, M):
    for lado in (-1, 1):
        caja(col, (lado * 1.5, 0, 1.3), (0.15, 3.0, 2.6), M["crema"], nombre="muro")
    caja(col, (0, -1.5, 1.3), (3.0, 0.15, 2.6), M["crema"], nombre="muro")
    caja(col, (0.8, 1.5, 1.3), (1.4, 0.15, 2.6), M["crema"], nombre="muro")
    for k, c in enumerate(("amarillo", "azul", "rojo")):
        caja(col, (0, 1.6, 2.2 + k * 0.12), (3.2, 0.04, 0.12), M[c], nombre="franja")
    caja(col, (-0.9, 1.5, 1.7), (1.2, 0.04, 1.0), M["vidrio_roto"], nombre="ventana")
    caja(col, (0, 0, 2.7), (3.6, 3.6, 0.2), M["concreto_osc"], nombre="techo")
    for k in range(6):   # franjas de la barrera
        caja(col, (2.6 + k * 1.0, 1.0, 1.0), (1.0, 0.12, 0.12), M["rojo"] if k % 2 else M["blanco"], nombre="barrera")
    mancha(col, (0.8, 1.6, 1.4), "+Y", 0.5, M["sangre"])
    mancha(col, (0.3, 0.6, 0.02), "Z", 0.9, M["sangre"], puntas=10)
    balazos(col, (0.5, 1.6, 1.5), "+Y", 2.0, 1.5, 15, M["bala"])
    # Asta con la bandera (tricolor con las estrellas como franja azul más clara).
    cilindro(col, (-4, 0, 5), 0.07, 10, M["acero"], 8, nombre="asta")
    for k, c in enumerate(("rojo", "azul", "amarillo")):
        caja(col, (-4 + 1.0, 0, 8.9 + k * 0.4), (2.0, 0.02, 0.4), M[c], nombre="bandera")


def cerca(col, M, largo=20.0):
    for k in range(int(largo / 3) + 1):
        x = -largo / 2 + k * 3.0
        caja(col, (x, 0, 1.4), (0.08, 0.08, 2.8), M["acero"], nombre="poste")
        caja(col, (x, 0.18, 2.95), (0.05, 0.4, 0.05), M["acero"], nombre="brazo")
    # Malla (rombos: líneas cruzadas) y tres hilos de alambre de púas arriba.
    paso = 0.25
    n = int(largo / paso)
    for k in range(n):
        x = -largo / 2 + k * paso
        caja(col, (x, 0, 1.3), (0.012, 0.012, 3.6), M["alambre"], nombre="malla", rot_y=math.radians(45 if k % 2 else -45))
    for h in (2.95, 3.1, 3.25):
        caja(col, (0, 0.18 + (h - 2.95) * 1.2, h), (largo, 0.02, 0.02), M["alambre"], nombre="alambre")


# =============================================================================================
#  CAMIÓN CISTERNA (Jet A-1): a lo largo de X con la cabina hacia -X, como en maracay.gd.
# =============================================================================================
def rueda(col, M, x, y, doble=False):
    for k, dy in enumerate((0.0, 0.36) if doble else (0.0,)):
        s = 1 if y > 0 else -1
        yy = y + s * dy
        cilindro(col, (x, yy, 0.55), 0.55, 0.34, M["caucho"], 20, eje="Y", nombre="llanta")
        cilindro(col, (x, yy + s * 0.18, 0.55), 0.32, 0.03, M["rin"], 12, eje="Y", nombre="rin")
        cilindro(col, (x, yy + s * 0.2, 0.55), 0.09, 0.04, M["acero"], 8, eje="Y", nombre="maza")


def cisterna(col, M):
    # Chasis: largueros, travesaños, guardafangos y tanques de diésel.
    for y in (-0.5, 0.5):
        caja(col, (0.2, y, 0.9), (10.0, 0.18, 0.3), M["negro"], nombre="larguero")
    for x in (-4.5, -2.0, 0.5, 3.0, 4.9):
        caja(col, (x, 0, 0.9), (0.15, 1.1, 0.2), M["negro"], nombre="travesano")
    for y in (-1.05, 1.05):
        caja(col, (-1.6, y, 0.95), (1.2, 0.5, 0.55), M["rin"], nombre="tanque_diesel")
    # Ruedas: un eje adelante, dos atrás con ruedas dobles.
    for y in (-1.05, 1.05):
        rueda(col, M, -4.0, y)
        rueda(col, M, 2.6, y, True)
        rueda(col, M, 3.9, y, True)
        caja(col, (-4.0, y * 1.02, 1.2), (1.4, 0.4, 0.08), M["verde"], nombre="guardafango")
        caja(col, (3.25, y, 1.2), (2.8, 0.75, 0.08), M["negro"], nombre="guardafango")
    # Cabina verde militar: parabrisas, ventanas, puertas, parrilla, faros, espejos.
    cx = -4.3
    caja(col, (cx, 0, 1.75), (2.2, 2.4, 1.5), M["verde"], nombre="cabina")
    caja(col, (cx + 0.25, 0, 2.85), (1.7, 2.3, 0.75), M["verde"], nombre="cabina_alta")
    caja(col, (cx - 0.62, 0, 2.85), (0.06, 2.1, 0.62), M["vidrio"], nombre="parabrisas", rot_y=math.radians(-12))
    for y in (-1.21, 1.21):
        caja(col, (cx + 0.2, y, 2.85), (1.2, 0.04, 0.55), M["vidrio_roto"] if y > 0 else M["vidrio"], nombre="ventana")
        caja(col, (cx + 0.3, y, 1.75), (1.3, 0.03, 1.3), M["verde_osc"], nombre="puerta")
        caja(col, (cx - 0.25, y, 1.9), (0.25, 0.05, 0.06), M["rin"], nombre="manilla")
        caja(col, (cx - 0.9, y * 1.12, 2.7), (0.08, 0.08, 0.5), M["negro"], nombre="espejo")
        caja(col, (cx - 0.95, y * 1.2, 2.6), (0.05, 0.22, 0.32), M["negro"], nombre="espejo")
        caja(col, (cx + 0.5, y * 0.98, 0.9), (0.5, 0.35, 0.06), M["rin"], nombre="escalon")
    caja(col, (cx - 1.12, 0, 1.45), (0.06, 1.6, 0.7), M["negro"], nombre="parrilla")
    for k in range(6):
        caja(col, (cx - 1.16, 0, 1.18 + k * 0.1), (0.03, 1.5, 0.03), M["rin"], nombre="rejilla")
    for y in (-0.85, 0.85):
        cilindro(col, (cx - 1.14, y, 1.5), 0.15, 0.08, M["faro"], 12, eje="X", nombre="faro")
    caja(col, (cx - 1.2, 0, 0.95), (0.2, 2.5, 0.3), M["negro"], nombre="parachoque")
    cilindro(col, (cx + 1.0, 0.9, 3.3), 0.08, 1.2, M["rin"], 8, nombre="escape")
    # Tanque elíptico de aluminio con tapas abombadas, zunchos, pasarela con barandas y escalera.
    tx, tl = 1.2, 7.0
    t = cilindro(col, (0, 0, 0), 1.25, tl, M["tanque"], 32, eje="X", nombre="tanque")
    t.location = (tx, 0, 2.0)
    t.scale = (1.0, 1.0, 0.85)
    for lado in (-1, 1):
        me = bpy.data.meshes.new("tapa")
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=1.25)
        for v in bm.verts:
            v.co = Vector((v.co.x * 0.25 + tx + lado * tl / 2, v.co.y, v.co.z * 0.85 + 2.0))
        bm.to_mesh(me)
        bm.free()
        me.materials.append(M["tanque"])
        col.objects.link(bpy.data.objects.new("tapa", me))
    for x in (tx - 2.5, tx, tx + 2.5):
        z = cilindro(col, (0, 0, 0), 1.27, 0.12, M["rin"], 32, eje="X", nombre="zuncho")
        z.location = (x, 0, 2.0)
        z.scale = (1.0, 1.0, 0.85)
    caja(col, (tx, 0, 3.12), (tl - 0.6, 0.6, 0.06), M["rejilla_piso"], nombre="pasarela")
    for k in range(8):
        x = tx - tl / 2 + 0.6 + k * (tl - 1.2) / 7
        for y in (-0.32, 0.32):
            caja(col, (x, y, 3.45), (0.04, 0.04, 0.6), M["amarillo"], nombre="baranda")
    for y in (-0.32, 0.32):
        caja(col, (tx, y, 3.75), (tl - 1.2, 0.04, 0.04), M["amarillo"], nombre="baranda")
    for x in (tx - 1.8, tx + 1.8):
        cilindro(col, (x, 0, 3.17), 0.32, 0.12, M["rin"], 16, nombre="boca_carga")
    for k in range(9):
        caja(col, (tx + tl / 2 + 0.35, 0, 0.9 + k * 0.28), (0.04, 0.5, 0.04), M["rin"], nombre="peldano")
    for y in (-0.25, 0.25):
        caja(col, (tx + tl / 2 + 0.35, y, 2.05), (0.05, 0.05, 2.4), M["rin"], nombre="larguero_escalera")
    # Gabinete de válvulas y carrete de manguera.
    caja(col, (tx + 1.5, -1.0, 1.0), (2.0, 0.55, 0.6), M["rin"], nombre="gabinete")
    for k in range(3):
        cilindro(col, (tx + 0.8 + k * 0.6, -1.3, 1.0), 0.18, 0.12, M["negro"], 12, eje="Y", nombre="valvula")
    cilindro(col, (tx - 2.6, -1.0, 1.1), 0.35, 0.4, M["negro"], 16, eje="Y", nombre="carrete")
    # Rombo naranja de peligro con el número ONU del Jet A-1 y "INFLAMABLE" a los dos lados.
    for lado in (-1, 1):
        cy = lado * 1.27
        rombo = caja(col, (0, 0, 0), (0.5, 0.02, 0.5), M["naranja"], nombre="rombo")
        rombo.location = (tx + 2.6, cy, 2.0)
        rombo.rotation_euler = (0, math.radians(45), 0)
        giro = 0 if lado < 0 else 180
        texto(col, "INFLAMABLE", (tx - 0.6, cy * 1.004, 2.1), 0.45, M["rojo"], rot=(90, 0, giro))
        texto(col, "1863", (tx + 2.6, cy * 1.012, 2.0), 0.14, M["negro"], rot=(90, 0, giro))
    # Óxido en el tanque y sangre en la puerta del chofer.
    for k in range(8):
        mancha(col, (tx + rnd.uniform(-3, 3), -1.09, rnd.uniform(1.4, 2.5)), "-Y", rnd.uniform(0.15, 0.35), M["lamina_oxido"])
        mancha(col, (tx + rnd.uniform(-3, 3), 1.09, rnd.uniform(1.4, 2.5)), "+Y", rnd.uniform(0.15, 0.35), M["lamina_oxido"])
    mancha(col, (cx + 0.1, 1.24, 1.9), "+Y", 0.3, M["sangre"])
    mancha(col, (cx + 0.4, 1.24, 1.4), "+Y", 0.12, M["sangre"], puntas=5)


# --- Escena de vista previa: la base completa con las piezas en su sitio del juego --------------
def godot(p):
    """Posición del juego (x, y, z) a Blender (x, -z, y)."""
    return Vector((p[0], -p[2], p[1]))


def poner_copia(ob, pos_godot, rot_z=0.0):
    c = ob.copy()
    bpy.context.scene.collection.objects.link(c)
    c.location = godot(pos_godot)
    c.rotation_euler.z = rot_z
    return c


def render_base(piezas):
    escena = bpy.context.scene
    M = materiales()
    # Terreno, plataforma, pista y helipuerto como en maracay.gd.
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, -0.01))
    g = bpy.context.active_object
    g.scale = (3000, 3000, 1)
    g.data.materials.append(mat("grama", (0.06, 0.12, 0.03), 0.95))
    col = escena.collection
    caja(col, godot((-20, 0.02, 10)), (150, 90, 0.06), mat("plataforma", (0.22, 0.22, 0.21), 0.9), nombre="plataforma")
    for z in (22.0, -2.0):   # líneas amarillas de rodaje frente a los hangares
        caja(col, godot((-30, 0.06, z)), (130, 0.3, 0.01), M["amarillo"], nombre="rodaje")
    for cx in (-85.0, -55.0, -25.0):
        caja(col, godot((cx, 0.06, 12)), (0.3, 20, 0.01), M["amarillo"], nombre="rodaje")
    caja(col, godot((0, 0.03, -60)), (220, 30, 0.06), mat("asfalto", (0.04, 0.04, 0.045), 0.9), nombre="pista")
    x = -102.0
    while x < 102:
        caja(col, godot((x, 0.07, -60)), (6, 0.5, 0.02), M["blanco"], nombre="raya")
        x += 14
    caja(col, godot((40, 0.05, 5)), (20, 20, 0.04), mat("helipuerto", (0.06, 0.065, 0.06), 0.9), nombre="helipuerto")
    texto(col, "H", (40, -5, 0.08), 9, M["amarillo"], rot=(0, 0, 0), grosor=0.01)
    for k, cx in enumerate((-85.0, -55.0, -25.0)):
        poner_copia(piezas["hangar_%d" % (k + 1)], (cx, 0, 40))
    poner_copia(piezas["torre"], (15, 0, 50))
    poner_copia(piezas["garita"], (95, 0, -105))
    poner_copia(piezas["cisterna"], (71, 0, 58))
    for k in range(5):
        poner_copia(piezas["cerca"], (85 - k * 20, 0, -120))
    # Tanques del depósito (como en el juego).
    for k in range(3):
        cilindro(col, godot((61 + k * 14, 4.5, 82)), 5.0, 9.0, mat("tanque", (0.75, 0.75, 0.72), 0.5, 0.4), 32)
    for o in piezas.values():
        o.hide_render = True
    # Mañana nublada de Aragua.
    mundo = bpy.data.worlds.new("cielo")
    escena.world = mundo
    mundo.use_nodes = True
    cielo = mundo.node_tree.nodes.new("ShaderNodeTexSky")
    try:
        cielo.sky_type = "NISHITA"
        cielo.sun_elevation = math.radians(20)
        cielo.sun_rotation = math.radians(120)
        cielo.air_density = 3.0
        cielo.dust_density = 4.0
    except Exception:
        pass
    mundo.node_tree.links.new(cielo.outputs[0], mundo.node_tree.nodes["Background"].inputs["Color"])
    mundo.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.25
    bpy.ops.object.light_add(type="SUN")
    sol = bpy.context.active_object
    sol.data.energy = 1.6
    sol.rotation_euler = (math.radians(55), 0, math.radians(-120))
    bpy.ops.object.camera_add(location=godot((40, 22, -20)))
    cam = bpy.context.active_object
    cam.data.lens = 22
    cam.rotation_euler = (godot((-45, 4, 40)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    escena.camera = cam
    escena.render.engine = "CYCLES"
    escena.cycles.device = "CPU"
    escena.cycles.samples = MUESTRAS
    escena.cycles.use_denoising = True
    escena.render.resolution_x = 1600
    escena.render.resolution_y = 900
    try:
        escena.view_settings.view_transform = "AgX"
        escena.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    escena.view_settings.exposure = -1.0
    escena.render.filepath = R + "renders/base_maracay.png"
    bpy.ops.render.render(write_still=True)
    # Vista de adentro del hangar 2.
    cam.location = godot((-55, 1.7, 30))
    cam.rotation_euler = (godot((-58, 4, 52)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 18
    escena.render.filepath = R + "renders/base_hangar.png"
    bpy.ops.render.render(write_still=True)
    cam.location = godot((64, 2.2, 51))
    cam.rotation_euler = (godot((71, 1.6, 58)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 28
    escena.render.filepath = R + "renders/base_cisterna.png"
    bpy.ops.render.render(write_still=True)
    log("renders listos")


# --- Principal -------------------------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
piezas = {}
M = materiales()
for nombre, hacer in [("hangar_1", lambda c: hangar(c, M, 1)), ("hangar_2", lambda c: hangar(c, M, 2)),
                      ("hangar_3", lambda c: hangar(c, M, 3)), ("torre", lambda c: torre(c, M)),
                      ("garita", lambda c: garita(c, M)), ("cerca", lambda c: cerca(c, M)),
                      ("cisterna", lambda c: cisterna(c, M))]:
    col = bpy.data.collections.new(nombre)
    bpy.context.scene.collection.children.link(col)
    hacer(col)
    ob = unir(col, nombre)
    exportar(ob, "base_" + nombre)
    piezas[nombre] = ob
log("exportadas")
if "--sin-render" not in sys.argv:
    render_base(piezas)
log("listo")
LOG.close()
