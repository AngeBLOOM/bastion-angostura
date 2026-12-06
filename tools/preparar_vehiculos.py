"""Simplifica los vehículos descargados (gltfpack) y reduce sus texturas.

Uso: python tools/preparar_vehiculos.py <ruta_gltfpack.cmd>
"""
import json
import os
import struct
import subprocess
import sys

sys.path.insert(0, os.path.dirname(__file__))
from optimizar_glb import optimizar  # noqa: E402

DESCARGAS = os.path.expanduser(r"~\Downloads")
DESTINO = os.path.join(os.path.dirname(__file__), "..", "assets", "vehiculos")

# archivo original -> (nombre en el juego, triángulos objetivo)
VEHICULOS = {
    "toyota_hilux_sr_2016.glb": ("hilux_2016", 25000),
    "toyota_hilux_revo_prerunner_2021.glb": ("hilux_revo", 25000),
    "2022_toyota_hilux.glb": ("hilux_2022", 25000),
    "toyota_land_cruiser_100_series.glb": ("land_cruiser_100", 25000),
    "toyota_land_cruiser_2016__76.glb": ("land_cruiser_76", 25000),
    "1976_toyota_land_cruiser_fj40.glb": ("land_cruiser_fj40", 25000),
    "toyota_land_cruiser.glb": ("land_cruiser_machito", 25000),
    "2005_toyota_corolla_luxel.glb": ("corolla_2005", 25000),
    "toyota_corolla_2020.glb": ("corolla_2020", 25000),
    "toyota_corolla_ke80.glb": ("corolla_ke80", 25000),
    "toyota_corolla_levin_ae92_gt_apex_kouki.glb": ("corolla_ae92", 25000),
    "chevrolet_spark.glb": ("chevrolet_spark", 25000),
    "fiat_uno_turbo_i.e_mk2.glb": ("fiat_uno", 25000),
    "peugeot_j5_minibus.glb": ("minibus_peugeot", 30000),
    "dodjikvjik_minibus.glb": ("minibus", 30000),
    "motorcycle.glb": ("moto", 20000),
    "s.i.a.m._-_spirit_v1.glb": ("siam_spirit", 25000),
    "mil_mi-17.glb": ("helicoptero_mi17", 45000),
    "as332_super_puma_old.glb": ("helicoptero_puma", 45000),
    "1990_cessna_citation_texture_detailed_exterior.glb": ("avion_citation", 30000),
    "beechcraft_super_king_air.glb": ("avion_king_air", 30000),
}


def triangulos(ruta):
    with open(ruta, "rb") as f:
        cab = f.read(20)
        ln = struct.unpack("<I", cab[12:16])[0]
        j = json.loads(f.read(ln))
    acc = j.get("accessors", [])
    t = 0
    for m in j.get("meshes", []):
        for p in m.get("primitives", []):
            idx = p.get("indices")
            t += (acc[idx]["count"] if idx is not None else acc[p["attributes"]["POSITION"]]["count"]) // 3
    return t


def main():
    gltfpack = sys.argv[1]
    os.makedirs(DESTINO, exist_ok=True)
    for archivo, (nombre, objetivo) in VEHICULOS.items():
        origen = os.path.join(DESCARGAS, archivo)
        if not os.path.exists(origen):
            print("FALTA", archivo)
            continue
        final = os.path.join(DESTINO, nombre + ".glb")
        if nombre.startswith("helicoptero"):
            continue   # el Mi-17 se usa sin simplificar
        tmp = final + ".tmp.glb"
        tris = triangulos(origen)
        ratio = min(1.0, objetivo / max(tris, 1))
        args = [gltfpack, "-i", origen, "-o", tmp, "-noq", "-ke"]   # sin -kn: une las piezas que comparten material
        if ratio < 1.0:
            args += ["-si", f"{ratio:.4f}"]
            args.append("-sa")   # sin esto algunos modelos no bajan del todo
        r = subprocess.run(args, capture_output=True, text=True, shell=True)
        if r.returncode != 0 or not os.path.exists(tmp):
            print("FALLO", archivo, r.stderr[-300:])
            continue
        optimizar(tmp, final, 1024)
        os.remove(tmp)
        print(f"{nombre:22s} {tris:>9,} -> {triangulos(final):>7,} tris  {os.path.getsize(final) / 1e6:5.1f} MB", flush=True)


if __name__ == "__main__":
    main()
