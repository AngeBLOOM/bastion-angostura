# Render de portada para BASTIÓN: ANGOSTURA – EL ÚLTIMO PUENTE (Blender 5, Cycles en CPU).
# Uso: blender -b --python tools/blender_portada.py -- [muestras] [ancho] [alto] [salida]
import bpy, sys, math, os
OS_ENV = os.environ
from mathutils import Vector

R = "C:/Users/salad/Documents/zona-muerta/"
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
MUESTRAS = int(args[0]) if len(args) > 0 else 96
ANCHO = int(args[1]) if len(args) > 1 else 1600
ALTO = int(args[2]) if len(args) > 2 else 900
SALIDA = args[3] if len(args) > 3 else R + "renders/portada.png"
LOG = open(R + "renders/portada_log.txt", "w", encoding="utf-8")


def log(*a):
    LOG.write(" ".join(str(x) for x in a) + "\n")
    LOG.flush()


bpy.ops.wm.read_factory_settings(use_empty=True)
escena = bpy.context.scene
escena.frame_set(1)


def importar(ruta, nombre):
    """Importa un glTF/GLB debajo de un vacío propio. Devuelve (raiz, objetos nuevos, acciones nuevas)."""
    antes = set(bpy.data.objects)
    acts0 = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=R + ruta)
    nuevos = [o for o in bpy.data.objects if o not in antes]
    for o in list(nuevos):
        if o.name.startswith("Icosphere"):   # formas de hueso que crea el importador
            nuevos.remove(o)
            bpy.data.objects.remove(o)
    raiz = bpy.data.objects.new("raiz_" + nombre, None)
    escena.collection.objects.link(raiz)
    for o in nuevos:
        if o.parent is None:
            o.parent = raiz
    acts = [a for a in bpy.data.actions if a not in acts0]
    return raiz, nuevos, acts


def poner_accion(objs, acts, nombre, cuadro):
    """Pone la pose de una animación (por nombre) en el esqueleto importado."""
    act = None
    for a in acts:
        if a.name == nombre or a.name.split(".")[0] == nombre:
            act = a
    if act is None and acts:
        act = acts[0]
    for o in objs:
        if o.type == "ARMATURE":
            if o.animation_data is None:
                o.animation_data_create()
            o.animation_data.action = act
            try:
                if act is not None and len(act.slots) > 0:
                    o.animation_data.action_slot = act.slots[0]
            except Exception as e:
                log("slot", e)
    escena.frame_set(cuadro)


def caja(objs):
    """Caja (en el mundo) de las mallas ya deformadas por la pose."""
    dg = bpy.context.evaluated_depsgraph_get()
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        if o.type != "MESH" or o.hide_render:
            continue
        ev = o.evaluated_get(dg)
        m = ev.to_mesh()
        for v in m.vertices:
            p = ev.matrix_world @ v.co
            mn = Vector((min(mn.x, p.x), min(mn.y, p.y), min(mn.z, p.z)))
            mx = Vector((max(mx.x, p.x), max(mx.y, p.y), max(mx.z, p.z)))
        ev.to_mesh_clear()
    return mn, mx


def colocar(raiz, objs, pos, altura, giro_grados):
    bpy.context.view_layer.update()
    mn, mx = caja(objs)
    alto = mx.z - mn.z
    s = altura / alto if alto > 0.001 else 1.0
    raiz.scale = (s, s, s)
    bpy.context.view_layer.update()
    mn, mx = caja(objs)
    centro = (mn + mx) / 2
    raiz.location = raiz.location + Vector((pos[0] - centro.x, pos[1] - centro.y, -mn.z))
    # Girar alrededor de su propio centro.
    bpy.context.view_layer.update()
    pivote = Vector((pos[0], pos[1], 0))
    rot = math.radians(giro_grados)
    rel = raiz.location - pivote
    raiz.location = pivote + Vector((rel.x * math.cos(rot) - rel.y * math.sin(rot), rel.x * math.sin(rot) + rel.y * math.cos(rot), rel.z))
    raiz.rotation_euler.z += rot
    bpy.context.view_layer.update()
    log("colocado", raiz.name, "alto original", round(alto, 2), "escala", round(s, 3))


# --- Personas (Quaternius) con pistola ------------------------------------------------
_, swat_objs, _ = importar("assets/personas/swat.gltf", "swat_pistola")
pistola = next(o for o in swat_objs if o.name.startswith("Pistol"))
for o in swat_objs:
    o.hide_render = True
    o.hide_viewport = True


def persona(modelo, nombre, pos, giro, anim, cuadro=10, altura=1.8):
    ruta = ("assets/personas/" + modelo) if modelo.endswith(".glb") else "assets/personas/%s.gltf" % modelo
    raiz, objs, acts = importar(ruta, nombre)
    arm = next(o for o in objs if o.type == "ARMATURE")
    if not any(o.name.startswith("Pistol") for o in objs):
        p = pistola.copy()
        p.hide_render = False
        p.hide_viewport = False
        escena.collection.objects.link(p)
        p.parent = arm
        p.matrix_parent_inverse.identity()
        for md in p.modifiers:
            if md.type == "ARMATURE":
                md.object = arm
        objs.append(p)
    poner_accion(objs, acts, anim, cuadro)
    colocar(raiz, objs, pos, altura, giro)
    return raiz


PROTA = OS_ENV.get("PROTA", "aj")
if PROTA == "aj":   # AJ al centro, con Wilmer y Kevin (los personajes propios del juego)
    persona("propios/wilmer.glb", "wilmer", (-1.3, 1.0), 155, "Idle_Gun_Pointing", 12, 1.78)
    persona("propios/aj.glb", "aj", (0.0, 0.0), 12, "Idle_Gun", 8, 1.72)
    persona("propios/kevin.glb", "kevin", (1.45, 1.2), 125, "Idle_Gun_Pointing", 18, 1.74)
else:
    persona("worker", "wilmer", (-1.3, 1.0), 155, "Idle_Gun_Pointing", 12, 1.78)
    persona("adventurer", "alex", (0.0, 0.0), 12, "Idle_Gun", 8, 1.84)
    persona("punk", "kevin", (1.45, 1.2), 125, "Idle_Gun_Pointing", 18, 1.74)

# --- Zombis entre la niebla -------------------------------------------------------------
for i, (pos, giro) in enumerate([((3.4, 5.6), 210), ((-1.2, 7.8), 175), ((1.4, 9.5), 190), ((5.2, 9.0), 215),
                                  ((-3.4, 12.0), 165), ((3.0, 13.5), 200), ((0.0, 16.0), 180)]):
    raiz, objs, acts = importar("assets/zombis/zombie_obrero.glb", "zombi%d" % i)
    poner_accion(objs, acts, "", 5 + i * 9)
    colocar(raiz, objs, pos, 1.85 + 0.05 * (i % 2), giro)

# --- Carro abandonado ----------------------------------------------------------------------
raiz, objs, _ = importar("assets/vehiculos/corolla_ae92.glb", "carro")
colocar(raiz, objs, (-4.3, 4.2), 1.35, 35)
bpy.context.view_layer.update()
mn, mx = caja(objs)
log("carro largo", round(max(mx.x - mn.x, mx.y - mn.y), 2))

# --- Suelo: asfalto mojado ------------------------------------------------------------------
bpy.ops.mesh.primitive_plane_add(size=120, location=(0, 20, 0))
suelo = bpy.context.active_object
mat = bpy.data.materials.new("asfalto")
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
ruido = nt.nodes.new("ShaderNodeTexNoise")
ruido.inputs["Scale"].default_value = 60.0
ruido.inputs["Detail"].default_value = 8.0
charcos = nt.nodes.new("ShaderNodeTexNoise")
charcos.inputs["Scale"].default_value = 0.6
rampa = nt.nodes.new("ShaderNodeValToRGB")
rampa.color_ramp.elements[0].position = 0.5
rampa.color_ramp.elements[0].color = (0.22, 0.22, 0.22, 1)
rampa.color_ramp.elements[1].position = 0.62
rampa.color_ramp.elements[1].color = (0.75, 0.75, 0.75, 1)
mezcla = nt.nodes.new("ShaderNodeMix")
mezcla.data_type = "RGBA"
mezcla.inputs[6].default_value = (0.035, 0.035, 0.038, 1)
mezcla.inputs[7].default_value = (0.07, 0.068, 0.065, 1)
nt.links.new(ruido.outputs["Fac"], mezcla.inputs[0])
nt.links.new(mezcla.outputs[2], bsdf.inputs["Base Color"])
nt.links.new(charcos.outputs["Fac"], rampa.inputs["Fac"])
nt.links.new(rampa.outputs["Color"], bsdf.inputs["Roughness"])
suelo.data.materials.append(mat)

# --- Mundo: noche con niebla ----------------------------------------------------------------
mundo = bpy.data.worlds.new("noche")
escena.world = mundo
mundo.use_nodes = True
wn = mundo.node_tree
wn.nodes["Background"].inputs["Color"].default_value = (0.006, 0.009, 0.018, 1)
wn.nodes["Background"].inputs["Strength"].default_value = 1.0
vol = wn.nodes.new("ShaderNodeVolumePrincipled")
vol.inputs["Density"].default_value = 0.014
vol.inputs["Color"].default_value = (0.75, 0.8, 0.9, 1)
vol.inputs["Anisotropy"].default_value = 0.3
wn.links.new(vol.outputs["Volume"], wn.nodes["World Output"].inputs["Volume"])

# Luna (azul, de atrás) y el incendio del carro (naranja).
bpy.ops.object.light_add(type="SUN", location=(0, 30, 20))
luna = bpy.context.active_object
luna.data.energy = 0.35
luna.data.color = (0.55, 0.65, 1.0)
luna.data.angle = math.radians(2)
luna.rotation_euler = (math.radians(-55), 0, math.radians(165))
for pos, e in [((-4.0, 5.8, 0.9), 700), ((-5.2, 4.8, 1.6), 350)]:
    bpy.ops.object.light_add(type="POINT", location=pos)
    f = bpy.context.active_object
    f.data.energy = e
    f.data.color = (1.0, 0.42, 0.12)
    f.data.shadow_soft_size = 0.6
# Linterna/farol de calle que recorta al grupo por detrás.
bpy.ops.object.light_add(type="SPOT", location=(1.5, 6.0, 5.0))
farol = bpy.context.active_object
farol.data.energy = 1400
farol.data.color = (0.75, 0.85, 1.0)
farol.data.spot_size = math.radians(55)
farol.data.spot_blend = 0.6
farol.rotation_euler = (math.radians(-40), 0, math.radians(180))
# Relleno suave frontal para que se lean las caras.
bpy.ops.object.light_add(type="AREA", location=(2.5, -4.0, 2.2))
rel = bpy.context.active_object
rel.data.energy = 120
rel.data.size = 3.0
rel.data.color = (1.0, 0.85, 0.75)
rel.rotation_euler = (math.radians(70), 0, math.radians(35))

# --- Cámara baja, de cine -------------------------------------------------------------------
bpy.ops.object.camera_add(location=(0.6, -6.2, 1.05))
cam = bpy.context.active_object
escena.camera = cam
cam.data.lens = 32
mira = Vector((0.0, 3.0, 1.35))
cam.rotation_euler = (mira - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.dof.use_dof = True
cam.data.dof.focus_distance = 6.3
cam.data.dof.aperture_fstop = 2.8

# --- Título, pegado a la cámara ----------------------------------------------------------------
def texto(cuerpo, tam, y, color, fuerza, fuente):
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = cuerpo
    cu.align_x = "CENTER"
    cu.size = tam
    cu.extrude = 0.0
    try:
        cu.font = bpy.data.fonts.load(fuente)
    except Exception as e:
        log("fuente", e)
    ob = bpy.data.objects.new("titulo", cu)
    escena.collection.objects.link(ob)
    ob.parent = cam
    ob.location = (0, y, -1.5)
    m = bpy.data.materials.new("titulo")
    m.use_nodes = True
    em = m.node_tree.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = color
    em.inputs["Strength"].default_value = fuerza
    m.node_tree.links.new(em.outputs[0], m.node_tree.nodes["Material Output"].inputs["Surface"])
    cu.materials.append(m)
    ob.visible_shadow = False
    ob.visible_volume_scatter = False
    return ob


# El título va aparte (tools/titulo_portada.py): aquí lo desenfocaría la profundidad de campo.
# texto("ANGOSTURA", 0.17, 0.27, (1.0, 0.82, 0.35, 1), 2.2, "C:/Windows/Fonts/impact.ttf")
# texto("EL ÚLTIMO PUENTE", 0.06, 0.205, (0.92, 0.92, 0.9, 1), 1.4, "C:/Windows/Fonts/impact.ttf")

# --- Render ---------------------------------------------------------------------------------
escena.render.engine = "CYCLES"
escena.cycles.device = "CPU"
escena.cycles.samples = MUESTRAS
escena.cycles.use_denoising = True
escena.cycles.max_bounces = 6
escena.cycles.volume_bounces = 1
escena.render.resolution_x = ANCHO
escena.render.resolution_y = ALTO
escena.render.resolution_percentage = 100
escena.render.threads_mode = "AUTO"
try:
    escena.view_settings.view_transform = "AgX"
    escena.view_settings.look = "AgX - Medium High Contrast"
except Exception as e:
    log("look", e)
escena.view_settings.exposure = 0.0
escena.render.filepath = SALIDA
escena.render.image_settings.file_format = "PNG"
log("renderizando", MUESTRAS, ANCHO, ALTO)
bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=R + "renders/portada.blend")
log("listo", SALIDA)
LOG.close()
