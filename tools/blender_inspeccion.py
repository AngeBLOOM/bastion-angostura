# Importa los modelos de la portada y anota objetos, acciones y tamaños (para preparar el render).
import bpy, json, sys
R = r"C:/Users/salad/Documents/zona-muerta/"
log = {}
bpy.ops.wm.read_factory_settings(use_empty=True)
for nombre, ruta in [("worker", "assets/personas/worker.gltf"), ("obrero", "assets/zombis/zombie_obrero.glb"),
                     ("joluin", "assets/heroes/joluin.glb"), ("corolla", "assets/vehiculos/corolla_ae92.glb")]:
    antes = set(bpy.data.objects)
    acts0 = set(bpy.data.actions)
    try:
        bpy.ops.import_scene.gltf(filepath=R + ruta)
    except Exception as e:
        log[nombre] = "ERROR " + str(e)
        continue
    nuevos = [o for o in bpy.data.objects if o not in antes]
    acts = [a.name for a in bpy.data.actions if a not in acts0]
    info = {"objs": [(o.name, o.type, [round(x, 2) for x in o.dimensions], o.parent.name if o.parent else None) for o in nuevos][:15],
            "acciones": acts[:40]}
    for o in nuevos:
        if o.type == "ARMATURE" and o.animation_data:
            info["activa"] = o.animation_data.action.name if o.animation_data.action else None
    log[nombre] = info
open(R + "renders/inspeccion.json", "w", encoding="utf-8").write(json.dumps(log, indent=1, ensure_ascii=False))
