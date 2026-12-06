# Lista las piezas (mallas) y materiales de cada personaje Quaternius.
import bpy, json
R = "C:/Users/salad/Documents/zona-muerta/"
out = {}
import sys
LISTA = sys.argv[sys.argv.index("--") + 1].split(",") if "--" in sys.argv else ["punk", "casual_hoodie", "farmer", "swat", "worker", "beach", "suit", "adventurer", "casual_2"]
for n in LISTA:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=R + "assets/personas/%s.gltf" % n)
    info = {}
    for o in bpy.data.objects:
        if o.type == "MESH" and not o.name.startswith("Icosphere"):
            mats = []
            for m in o.data.materials:
                col = None
                if m and m.use_nodes:
                    b = m.node_tree.nodes.get("Principled BSDF")
                    if b:
                        col = [round(x, 3) for x in b.inputs["Base Color"].default_value[:3]]
                        if b.inputs["Base Color"].is_linked:
                            col = "textura"
                mats.append([m.name if m else None, col])
            info[o.name] = {"tris": sum(len(p.vertices) - 2 for p in o.data.polygons), "mats": mats}
    out[n] = info
open(R + "renders/piezas.json", "w", encoding="utf-8").write(json.dumps(out, indent=1, ensure_ascii=False))
