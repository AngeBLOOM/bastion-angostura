# McDonald's y Farmatodo de Caracas, hechos con código en Blender 5.
# Genera assets/lugares/<tienda>.glb (para el juego) y renders/<tienda>.png (vista previa).
# Uso: blender -b --python tools/blender_tiendas.py -- [mcdonalds|farmatodo|ambos] [muestras]
import bpy, bmesh, sys, math, random
from mathutils import Vector

R = "C:/Users/salad/Documents/zona-muerta/"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
CUAL = args[0] if len(args) > 0 else "ambos"
MUESTRAS = int(args[1]) if len(args) > 1 else 64
LOG = open(R + "renders/tiendas_log.txt", "w", encoding="utf-8")
FUENTE = "C:/Windows/Fonts/arialbd.ttf"


def log(*a):
    LOG.write(" ".join(str(x) for x in a) + "\n")
    LOG.flush()


# --- Materiales --------------------------------------------------------------------------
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


# --- Piezas ------------------------------------------------------------------------------
def caja(col, centro, tam, m, nombre="pieza"):
    """Caja de tamaño `tam` centrada en `centro`."""
    me = bpy.data.meshes.new(nombre)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * tam[0] + centro[0], v.co.y * tam[1] + centro[1], v.co.z * tam[2] + centro[2]))
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    ob = bpy.data.objects.new(nombre, me)
    col.objects.link(ob)
    return ob


def cilindro(col, centro, radio, alto, m, lados=16, nombre="cil"):
    me = bpy.data.meshes.new(nombre)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=lados, radius1=radio, radius2=radio, depth=alto)
    for v in bm.verts:
        v.co += Vector(centro)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    ob = bpy.data.objects.new(nombre, me)
    col.objects.link(ob)
    return ob


def texto(col, cuerpo, pos, tam, m, rot_z=0.0, grosor=0.04, alinear="CENTER"):
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body = cuerpo
    cu.size = tam
    cu.extrude = grosor
    cu.align_x = alinear
    cu.align_y = "CENTER"
    try:
        cu.font = bpy.data.fonts.load(FUENTE, check_existing=True)
    except Exception as e:
        log("fuente", e)
    ob = bpy.data.objects.new("txt_" + cuerpo[:10], cu)
    col.objects.link(ob)
    ob.location = pos
    ob.rotation_euler = (math.radians(90), 0, rot_z)   # de pie, mirando a -Y
    cu.materials.append(m)
    return ob


def arcos(col, x0, z0, ancho, alto, grosor, fondo, m, y=0.0, nombre="arcos"):
    """Los arcos dorados: dos parábolas juntas en forma de M (cinta con espesor)."""
    verts, caras = [], []
    def arco(cx):
        puntos = []
        n = 28
        for i in range(n + 1):
            t = i / n
            x = cx + (t - 0.5) * ancho / 2
            u = (t - 0.5) * 2   # -1..1
            z = z0 + alto * (1 - abs(u) ** 2.2)
            puntos.append(Vector((x, z)))
        return puntos
    for cx in (x0 - ancho / 4, x0 + ancho / 4):
        pts = arco(cx)
        base = len(verts)
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            nrm = Vector((-d.y, d.x)) * grosor / 2
            for s in (-1, 1):
                q = p + nrm * s
                verts.append((q.x, y - fondo / 2, q.y))
                verts.append((q.x, y + fondo / 2, q.y))
        k = len(pts)
        for i in range(k - 1):
            a = base + i * 4
            b = a + 4
            # 0: interior-frente, 1: interior-atrás, 2: exterior-frente, 3: exterior-atrás
            caras += [(a, b, b + 2, a + 2), (a + 1, a + 3, b + 3, b + 1), (a, a + 1, b + 1, b), (a + 2, b + 2, b + 3, a + 3)]
        caras += [(base, base + 2, base + 3, base + 1)]
        u = base + (k - 1) * 4
        caras += [(u, u + 1, u + 3, u + 2)]
    me = bpy.data.meshes.new(nombre)
    me.from_pydata(verts, [], caras)
    me.update()
    me.materials.append(m)
    ob = bpy.data.objects.new(nombre, me)
    col.objects.link(ob)
    return ob


def ventanal(col, x0, x1, y, z0, z1, m_vidrio, m_marco, paneles, hueco=None):
    """Vidriera con parales. `hueco` = (xa, xb): puerta sin vidrio (la entrada)."""
    ancho = (x1 - x0) / paneles
    for i in range(paneles + 1):
        x = x0 + i * ancho
        caja(col, (x, y, (z0 + z1) / 2), (0.08, 0.12, z1 - z0), m_marco, "paral")
    caja(col, ((x0 + x1) / 2, y, z1), (x1 - x0, 0.14, 0.1), m_marco, "dintel")
    caja(col, ((x0 + x1) / 2, y, z0), (x1 - x0, 0.14, 0.08), m_marco, "solera")
    for i in range(paneles):
        xa = x0 + i * ancho
        xb = xa + ancho
        if hueco and xa >= hueco[0] - 0.01 and xb <= hueco[1] + 0.01:
            continue
        caja(col, ((xa + xb) / 2, y, (z0 + z1) / 2), (ancho - 0.06, 0.02, z1 - z0 - 0.1), m_vidrio, "vidrio")


def muro_con_vano(col, x0, x1, y, alto, grosor, m, vanos):
    """Pared en X de x0 a x1 (a la altura y) con huecos [(xa, xb, z_abajo, z_arriba)]."""
    cortes = sorted(vanos)
    x = x0
    for (xa, xb, za, zb) in cortes:
        if xa > x:
            caja(col, ((x + xa) / 2, y, alto / 2), (xa - x, grosor, alto), m, "muro")
        if za > 0.01:
            caja(col, ((xa + xb) / 2, y, za / 2), (xb - xa, grosor, za), m, "antepecho")
        if zb < alto - 0.01:
            caja(col, ((xa + xb) / 2, y, (zb + alto) / 2), (xb - xa, grosor, alto - zb), m, "dintel")
        x = xb
    if x < x1:
        caja(col, ((x + x1) / 2, y, alto / 2), (x1 - x, grosor, alto), m, "muro")


def muro_y(col, x, y0, y1, alto, grosor, m, vanos=()):
    """Pared en Y (lateral)."""
    y = y0
    for (ya, yb, za, zb) in sorted(vanos):
        if ya > y:
            caja(col, (x, (y + ya) / 2, alto / 2), (grosor, ya - y, alto), m, "muro")
        if za > 0.01:
            caja(col, (x, (ya + yb) / 2, za / 2), (grosor, yb - ya, za), m, "antepecho")
        if zb < alto - 0.01:
            caja(col, (x, (ya + yb) / 2, (zb + alto) / 2), (grosor, yb - ya, alto - zb), m, "dintel")
        y = yb
    if y < y1:
        caja(col, (x, (y + y1) / 2, alto / 2), (grosor, y1 - y, alto), m, "muro")


def mesa_con_sillas(col, x, y, m_mesa, m_silla, m_metal):
    caja(col, (x, y, 0.74), (0.8, 0.8, 0.04), m_mesa, "mesa")
    cilindro(col, (x, y, 0.37), 0.04, 0.72, m_metal, 8, "pata")
    for dx, dy in ((0, -0.65), (0, 0.65)):
        caja(col, (x + dx, y + dy, 0.45), (0.42, 0.42, 0.05), m_silla, "asiento")
        caja(col, (x + dx, y + dy * 1.32, 0.72), (0.42, 0.04, 0.5), m_silla, "respaldo")
        for px in (-0.17, 0.17):
            for py in (-0.17, 0.17):
                caja(col, (x + dx + px, y + dy + py, 0.22), (0.03, 0.03, 0.44), m_metal, "pata")


def unir(col, nombre):
    """Une todo en un solo objeto (menos cosas que dibujar en la GT 610)."""
    bpy.ops.object.select_all(action="DESELECT")
    obs = [o for o in col.objects if o.type in ("MESH", "FONT", "CURVE")]
    for o in obs:
        if o.type != "MESH":
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            bpy.ops.object.convert(target="MESH")
            o.select_set(False)
    obs = [o for o in col.objects if o.type == "MESH"]
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = nombre
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = ob.data
    log(nombre, "triángulos", sum(len(p.vertices) - 2 for p in me.polygons), "materiales", len(me.materials))
    return ob


# =========================================================================================
#  McDONALD'S (local de esquina con autoservicio, estilo de los de Caracas)
# =========================================================================================
def mcdonalds(col):
    rojo = mat("mc_rojo", (0.42, 0.0, 0.004), 0.45)
    amarillo = mat("mc_amarillo", (1.0, 0.5, 0.0), 0.35, 0.1, emision=0.25)
    gris = mat("mc_gris_oscuro", (0.09, 0.09, 0.1), 0.7)
    madera = mat("mc_madera", (0.22, 0.11, 0.05), 0.55)
    blanco = mat("mc_blanco", (0.85, 0.84, 0.8), 0.5)
    piso = mat("mc_piso", (0.55, 0.52, 0.48), 0.35)
    acera = mat("acera", (0.42, 0.41, 0.39), 0.9)
    vidrio = mat("vidrio", (0.08, 0.1, 0.11), 0.05, 0.0, alfa=0.35)
    aluminio = mat("aluminio", (0.55, 0.56, 0.57), 0.35, 0.9)
    acero = mat("acero", (0.6, 0.6, 0.62), 0.3, 1.0)
    menu = mat("mc_menu", (0.05, 0.05, 0.05), 0.2)
    menu_luz = mat("mc_menu_luz", (0.9, 0.55, 0.25), 0.3, emision=1.2)
    tapiz = mat("mc_tapiz", (0.7, 0.1, 0.05), 0.6)

    AX, AY, ALTO = 22.0, 15.0, 4.6       # local: x de -11 a 11, y de -7.5 a 7.5, frente en -y
    # Acera y piso.
    caja(col, (0, 0, 0.075), (AX + 4, AY + 4, 0.15), acera, "acera")
    caja(col, (0, 0, 0.16), (AX - 0.4, AY - 0.4, 0.02), piso, "piso")
    # Frente: vidriera grande con la puerta en el medio, muro de madera a los lados.
    muro_con_vano(col, -AX / 2, AX / 2, -AY / 2, ALTO, 0.3, madera, [(-8.0, -2.0, 0.6, 3.1), (-2.0, 0.0, 0.0, 3.1), (0.0, 6.0, 0.6, 3.1)])
    ventanal(col, -8.0, 6.0, -AY / 2, 0.6, 3.1, vidrio, aluminio, 7, hueco=(-2.0, 0.0))
    # Laterales y fondo (lateral este con ventana del autoservicio).
    muro_y(col, -AX / 2, -AY / 2, AY / 2, ALTO, 0.3, gris, [(-5.5, 1.5, 0.9, 3.0)])
    caja(col, (-AX / 2, -2.0, 1.95), (0.03, 7.0, 2.1), vidrio, "vidrio_lado")
    for y in (-5.5, -3.2, -0.8, 1.5):
        caja(col, (-AX / 2, y, 1.95), (0.14, 0.08, 2.1), aluminio, "paral_lado")
    caja(col, (AX / 2, 0.8, 1.6), (0.03, 1.6, 1.2), vidrio, "ventanilla")
    muro_y(col, AX / 2, -AY / 2, AY / 2, ALTO, 0.3, gris, [(0.0, 1.6, 1.0, 2.2)])
    muro_con_vano(col, -AX / 2, AX / 2, AY / 2, ALTO, 0.3, gris, [(7.5, 9.0, 0.0, 2.2)])
    # Techo con parapeto, banda roja arriba del frente y el letrero.
    caja(col, (0, 0, ALTO + 0.1), (AX, AY, 0.2), gris, "techo")
    caja(col, (0, -AY / 2 - 0.05, ALTO + 0.45), (AX + 0.2, 0.45, 0.9), gris, "parapeto")
    caja(col, (-1.0, -AY / 2 - 0.1, 3.85), (16.0, 0.35, 1.3), rojo, "banda_roja")
    texto(col, "MacArepa", (-2.6, -AY / 2 - 0.31, 3.85), 0.95, blanco)   # colores sí, marca no
    arcos(col, 4.2, 3.3, 2.2, 1.15, 0.22, 0.12, amarillo, y=-AY / 2 - 0.33, nombre="arcos_fachada")
    # Torre roja de la esquina con la M grande.
    caja(col, (-9.5, -AY / 2 + 0.2, 3.2), (2.6, 2.0, 6.4), rojo, "torre")
    arcos(col, -9.5, 4.0, 2.0, 1.4, 0.25, 0.12, amarillo, y=-AY / 2 - 0.85, nombre="arcos_torre")
    # Alero sobre la entrada.
    caja(col, (-1.0, -AY / 2 - 1.0, 3.25), (3.6, 2.0, 0.15), gris, "alero")
    # Aires acondicionados en el techo.
    for x, y in ((-6, 3), (-2, 4), (5, 2.5)):
        caja(col, (x, y, ALTO + 0.65), (1.8, 1.2, 0.9), blanco, "aire")
    # Poste con la M (se ve desde lejos).
    cilindro(col, (13.5, -9.0, 4.5), 0.25, 9.0, gris, 12, "poste")
    caja(col, (13.5, -9.0, 9.8), (3.4, 0.5, 2.6), rojo, "letrero_poste")
    arcos(col, 13.5, 8.75, 2.6, 1.6, 0.28, 0.14, amarillo, y=-9.3, nombre="arcos_poste")
    texto(col, "Autoservicio", (13.5, -9.31, 8.95), 0.32, blanco)

    # --- Adentro ---
    # Mostrador al fondo con cajas registradoras.
    caja(col, (0.5, 4.2, 0.55), (10.0, 0.9, 1.1), madera, "mostrador")
    caja(col, (0.5, 4.2, 1.12), (10.2, 1.0, 0.05), acero, "tope")
    for x in (-3, -0.5, 2, 4.5):
        caja(col, (x, 4.0, 1.3), (0.4, 0.35, 0.3), gris, "caja_reg")
    # Pantallas del menú (encendidas como si aún hubiera luz de planta).
    for i, x in enumerate((-3.4, -0.8, 1.8, 4.4)):
        caja(col, (x, 6.9, 2.9), (2.3, 0.08, 1.2), menu, "menu")
        for k in range(3):
            caja(col, (x - 0.7 + k * 0.7, 6.84, 3.1), (0.55, 0.02, 0.4), menu_luz, "foto_menu")
        caja(col, (x, 6.84, 2.55), (1.9, 0.02, 0.18), amarillo, "precios")
    # Cocina detrás: freidoras y planchas de acero.
    for x in (-3, -1, 1, 3):
        caja(col, (x, 6.2, 0.45), (1.6, 0.9, 0.9), acero, "cocina")
    caja(col, (0, 5.4, 2.2), (9.0, 0.05, 0.6), acero, "repisa")
    # Salón: mesas, bancos tapizados contra la vidriera y quiosco de pedidos.
    for x in (-7.5, -5.0, 2.5, 5.0):
        for y in (-5.2, -2.5):
            mesa_con_sillas(col, x, y, blanco, rojo, acero)
    for x in (-9.2,):
        for y in (-4.0, -1.0, 2.0):
            caja(col, (x, y, 0.45), (1.0, 2.2, 0.15), tapiz, "banco")
            caja(col, (x - 0.45, y, 0.9), (0.15, 2.2, 0.9), tapiz, "espaldar")
            caja(col, (x + 1.2, y, 0.74), (0.8, 1.6, 0.04), blanco, "mesa_banco")
            cilindro(col, (x + 1.2, y, 0.37), 0.05, 0.72, acero, 8, "pata")
    for x in (7.5, 8.6):
        caja(col, (x, -1.0, 0.9), (0.6, 0.4, 1.8), gris, "kiosco")
        caja(col, (x, -1.21, 1.35), (0.5, 0.02, 0.7), menu_luz, "pantalla")
    # Papelera y bandejas.
    caja(col, (6.2, -6.6, 0.6), (1.2, 0.6, 1.2), madera, "papelera")
    texto(col, "Gracias", (6.2, -6.92, 0.85), 0.18, blanco)
    # Lámparas colgantes.
    for x in (-6.5, -2.5, 2.5, 6.5):
        for y in (-4.0, 0.0):
            cilindro(col, (x, y, 3.6), 0.25, 0.25, amarillo, 12, "lampara")
    return col


# =========================================================================================
#  FARMATODO (farmacia-supermercado de 24 horas)
# =========================================================================================
def farmatodo(col):
    azul = mat("ft_azul", (0.0, 0.035, 0.28), 0.65)
    azul_luz = mat("ft_azul_luz", (0.05, 0.3, 0.85), 0.3, emision=0.8)
    rojo = mat("ft_rojo", (0.6, 0.0, 0.01), 0.4, emision=0.15)
    blanco = mat("ft_blanco", (0.88, 0.88, 0.86), 0.5)
    letras = mat("ft_letras", (1.0, 1.0, 1.0), 0.4, emision=1.0)
    piso = mat("ft_piso", (0.78, 0.78, 0.76), 0.25)
    acera = mat("acera", (0.42, 0.41, 0.39), 0.9)
    vidrio = mat("vidrio", (0.08, 0.1, 0.11), 0.05, 0.0, alfa=0.35)
    aluminio = mat("aluminio", (0.55, 0.56, 0.57), 0.35, 0.9)
    gris = mat("ft_gris", (0.3, 0.31, 0.33), 0.6)
    estante = mat("ft_estante", (0.82, 0.82, 0.84), 0.4, 0.3)
    panel = mat("ft_panel_luz", (1.0, 0.98, 0.94), 0.3, emision=2.0)
    colores = [mat("prod_%d" % i, c, 0.5) for i, c in enumerate([
        (0.85, 0.15, 0.1), (0.1, 0.35, 0.8), (0.95, 0.85, 0.2), (0.15, 0.6, 0.25), (0.9, 0.9, 0.9),
        (0.6, 0.2, 0.6), (0.95, 0.5, 0.1), (0.2, 0.7, 0.8)])]

    AX, AY, ALTO = 26.0, 20.0, 5.5
    caja(col, (0, 0, 0.075), (AX + 4, AY + 4, 0.15), acera, "acera")
    caja(col, (0, 0, 0.16), (AX - 0.4, AY - 0.4, 0.02), piso, "piso")
    # Frente: vidriera de punta a punta con puertas automáticas en el centro.
    muro_con_vano(col, -AX / 2, AX / 2, -AY / 2, ALTO, 0.3, blanco, [(-11.0, -1.0, 0.3, 3.3), (-1.0, 1.0, 0.0, 3.3), (1.0, 11.0, 0.3, 3.3)])
    ventanal(col, -11.0, 11.0, -AY / 2, 0.3, 3.3, vidrio, aluminio, 11, hueco=(-1.0, 1.0))
    muro_y(col, -AX / 2, -AY / 2, AY / 2, ALTO, 0.3, blanco)
    muro_y(col, AX / 2, -AY / 2, AY / 2, ALTO, 0.3, blanco)
    muro_con_vano(col, -AX / 2, AX / 2, AY / 2, ALTO, 0.3, blanco, [(9.0, 11.0, 0.0, 2.6)])
    caja(col, (0, 0, ALTO + 0.1), (AX, AY, 0.2), gris, "techo")
    # Banda azul que envuelve el frente y la esquina, con el nombre y la cruz.
    caja(col, (0, -AY / 2 - 0.12, 4.45), (AX + 0.3, 0.3, 2.1), azul, "banda")
    caja(col, (-AX / 2 - 0.12, -AY / 2 + 4.0, 4.45), (0.3, 8.0, 2.1), azul, "banda_lado")
    texto(col, "farmatodo", (1.0, -AY / 2 - 0.3, 4.45), 1.45, letras)
    caja(col, (-7.6, -AY / 2 - 0.3, 4.45), (1.4, 0.08, 0.42), rojo, "cruz_h")
    caja(col, (-7.6, -AY / 2 - 0.3, 4.45), (0.42, 0.08, 1.4), rojo, "cruz_v")
    texto(col, "farmatodo", (-AX / 2 - 0.3, -AY / 2 + 4.0, 4.45), 0.9, letras, rot_z=math.radians(-90))
    # Marquesina sobre la entrada con "Abierto 24 horas".
    caja(col, (0, -AY / 2 - 1.3, 3.55), (5.0, 2.6, 0.18), azul, "marquesina")
    caja(col, (0, -AY / 2 - 2.6, 3.4), (5.0, 0.06, 0.4), azul_luz, "frente_marquesina")
    texto(col, "Abierto 24 horas", (0, -AY / 2 - 2.65, 3.4), 0.26, letras)
    # Columnas de la marquesina.
    for x in (-2.3, 2.3):
        cilindro(col, (x, -AY / 2 - 2.4, 1.75), 0.1, 3.5, aluminio, 10, "columna")
    # Aires en el techo.
    for x, y in ((-8, 4), (-3, 5), (3, 5), (8, 4)):
        caja(col, (x, y, ALTO + 0.65), (2.0, 1.3, 0.9), blanco, "aire")

    # --- Adentro ---
    # Paneles de luz del techo.
    for x in (-9, -4.5, 0, 4.5, 9):
        for y in (-6, -1, 4):
            caja(col, (x, y, ALTO - 0.02), (1.2, 0.6, 0.04), panel, "luz")
    # Pasillos de góndolas con productos (cajitas de colores, varias alturas).
    rnd = random.Random(7)
    for x in (-9.0, -6.0, -3.0, 0.0, 3.0, 6.0):
        caja(col, (x, 1.0, 0.85), (1.0, 9.0, 1.7), estante, "gondola")
        for nivel in (0.35, 0.8, 1.25):
            caja(col, (x, 1.0, nivel - 0.04), (1.15, 9.0, 0.04), estante, "repisa")
            for lado in (-1, 1):
                y = -3.3
                while y < 5.3:
                    w = rnd.uniform(0.25, 0.7)
                    h = rnd.uniform(0.15, 0.36)
                    caja(col, (x + lado * 0.45, y + w / 2, nivel + h / 2), (0.18, w - 0.04, h), rnd.choice(colores), "producto")
                    y += w
        caja(col, (x, 1.0, 2.6), (0.9, 0.04, 0.35), azul_luz, "cartel_pasillo")
    # Neveras de bebidas en la pared oeste.
    for y in (-6, -3.5, -1, 1.5, 4):
        caja(col, (-12.4, y, 1.1), (0.9, 2.3, 2.2), aluminio, "nevera")
        caja(col, (-11.94, y, 1.15), (0.02, 2.1, 1.9), vidrio, "puerta_nevera")
        for nivel in (0.6, 1.1, 1.6):
            for k in range(6):
                caja(col, (-12.2, y - 0.9 + k * 0.36, nivel), (0.3, 0.14, 0.3), rnd.choice(colores), "botella")
    # Farmacia al fondo: mostrador alto, estantería de medicinas y su letrero.
    caja(col, (0, 8.0, 0.55), (12.0, 0.9, 1.1), blanco, "mostrador_farmacia")
    caja(col, (0, 8.0, 1.12), (12.2, 1.0, 0.05), azul, "tope")
    caja(col, (0, 9.6, 1.3), (12.0, 0.5, 2.6), estante, "medicinas")
    for k in range(60):
        caja(col, (-5.6 + (k % 20) * 0.58, 9.3, 0.5 + (k // 20) * 0.75), (0.5, 0.12, 0.35), rnd.choice(colores[:5]), "medicina")
    caja(col, (0, 9.8, 3.4), (5.0, 0.1, 0.8), azul, "letrero_farmacia")
    texto(col, "FARMACIA", (0.5, 9.72, 3.4), 0.5, letras)
    caja(col, (-2.0, 9.72, 3.4), (0.5, 0.06, 0.16), rojo, "cruz2_h")
    caja(col, (-2.0, 9.72, 3.4), (0.16, 0.06, 0.5), rojo, "cruz2_v")
    # Cajas registradoras cerca de la entrada.
    for x in (-8.0, -5.0, 5.0, 8.0):
        caja(col, (x, -6.5, 0.5), (0.8, 2.6, 1.0), gris, "caja")
        caja(col, (x + 0.2, -7.3, 1.25), (0.35, 0.3, 0.45), gris, "registradora")
        caja(col, (x, -6.5, 1.9), (0.06, 0.06, 0.8), aluminio, "poste_caja")
        caja(col, (x, -6.5, 2.4), (0.6, 0.06, 0.3), azul_luz, "numero_caja")
    return col


# --- Escena de vista previa ---------------------------------------------------------------
def preparar_render(objetivo, cam_pos, cam_mira, salida, de_noche=False):
    escena = bpy.context.scene
    mundo = bpy.data.worlds.new("cielo")
    escena.world = mundo
    mundo.use_nodes = True
    nodos = mundo.node_tree.nodes
    cielo = nodos.new("ShaderNodeTexSky")
    try:
        cielo.sky_type = "NISHITA"
    except Exception:
        pass
    try:
        cielo.sun_elevation = math.radians(6 if de_noche else 28)
        cielo.sun_rotation = math.radians(200)
    except Exception:
        pass
    mundo.node_tree.links.new(cielo.outputs[0], nodos["Background"].inputs["Color"])
    nodos["Background"].inputs["Strength"].default_value = 0.25 if de_noche else 1.0
    bpy.ops.object.light_add(type="SUN", location=(0, 0, 30))
    sol = bpy.context.active_object
    sol.data.energy = 1.2 if de_noche else 3.5
    sol.data.color = (1.0, 0.75, 0.55) if de_noche else (1.0, 0.95, 0.88)
    sol.rotation_euler = (math.radians(60 if de_noche else 45), 0, math.radians(-30))
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.01))
    calle = bpy.context.active_object
    calle.data.materials.append(mat("asfalto", (0.05, 0.05, 0.055), 0.85))
    bpy.ops.object.camera_add(location=cam_pos)
    cam = bpy.context.active_object
    cam.data.lens = 24
    cam.rotation_euler = (Vector(cam_mira) - Vector(cam_pos)).to_track_quat("-Z", "Y").to_euler()
    escena.camera = cam
    escena.render.engine = "CYCLES"
    escena.cycles.device = "CPU"
    escena.cycles.samples = MUESTRAS
    escena.cycles.use_denoising = True
    escena.render.resolution_x = 1600
    escena.render.resolution_y = 900
    try:
        escena.view_settings.view_transform = "AgX"
        escena.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    escena.view_settings.exposure = -0.3
    escena.render.filepath = salida
    bpy.ops.render.render(write_still=True)
    log("render", salida)


def hacer(nombre, constructor, cam_pos, cam_mira, interior_pos, interior_mira):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()
    col = bpy.data.collections.new(nombre)
    bpy.context.scene.collection.children.link(col)
    constructor(col)
    ob = unir(col, nombre)
    # Para el juego: GLB con el frente hacia +Z de Godot (-Y de Blender).
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=R + "assets/lugares/%s.glb" % nombre, use_selection=True, export_format="GLB",
                              export_apply=True)
    log("exportado", nombre)
    bpy.ops.wm.save_as_mainfile(filepath=R + "renders/%s.blend" % nombre)
    preparar_render(ob, cam_pos, cam_mira, R + "renders/%s.png" % nombre, de_noche=True)
    # Vista de adentro.
    escena = bpy.context.scene
    cam = escena.camera
    cam.location = interior_pos
    cam.rotation_euler = (Vector(interior_mira) - Vector(interior_pos)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 18
    escena.render.filepath = R + "renders/%s_adentro.png" % nombre
    bpy.ops.render.render(write_still=True)
    log("render adentro", nombre)


if CUAL in ("mcdonalds", "ambos"):
    hacer("mcdonalds", mcdonalds, (-14.0, -26.0, 4.0), (0.0, 0.0, 3.0), (8.5, -6.0, 1.7), (-2.0, 4.0, 1.4))
if CUAL in ("farmatodo", "ambos"):
    hacer("farmatodo", farmatodo, (12.0, -30.0, 4.0), (0.0, 0.0, 3.5), (10.5, -8.0, 1.8), (-3.0, 6.0, 1.2))
log("listo")
LOG.close()
