"""Reduce las texturas de un .glb (p. ej. 4K -> 1K) para que el juego vaya fluido.

Uso: python tools/optimizar_glb.py entrada.glb salida.glb [lado_max=1024]
"""
import io
import json
import struct
import sys

from PIL import Image


def leer_glb(ruta):
    data = open(ruta, "rb").read()
    magic, _version, _total = struct.unpack("<III", data[:12])
    assert magic == 0x46546C67, "no es un GLB"
    pos = 12
    js, binario = None, b""
    while pos < len(data):
        largo, tipo = struct.unpack("<II", data[pos:pos + 8])
        trozo = data[pos + 8:pos + 8 + largo]
        if tipo == 0x4E4F534A:
            js = json.loads(trozo)
        elif tipo == 0x004E4942:
            binario = trozo
        pos += 8 + largo
    return js, binario


def escribir_glb(ruta, js, binario):
    j = json.dumps(js, separators=(",", ":")).encode("utf-8")
    j += b" " * ((4 - len(j) % 4) % 4)
    binario += b"\0" * ((4 - len(binario) % 4) % 4)
    total = 12 + 8 + len(j) + 8 + len(binario)
    with open(ruta, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(j), 0x4E4F534A) + j)
        f.write(struct.pack("<II", len(binario), 0x004E4942) + binario)


def optimizar(entrada, salida, lado_max):
    js, binario = leer_glb(entrada)
    vistas = js.get("bufferViews", [])
    nuevos = {}
    for img in js.get("images", []):
        if "bufferView" not in img:
            continue
        v = vistas[img["bufferView"]]
        crudo = binario[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]
        try:
            im = Image.open(io.BytesIO(crudo))
            im.load()
        except Exception:
            continue
        if max(im.size) <= lado_max and len(crudo) < 1_500_000:
            continue
        esc = min(1.0, lado_max / max(im.size))
        im = im.resize((max(1, int(im.width * esc)), max(1, int(im.height * esc))), Image.LANCZOS)
        out = io.BytesIO()
        if im.mode in ("RGBA", "LA") or (im.mode == "P" and "transparency" in im.info):
            im.save(out, "PNG", optimize=True)
            img["mimeType"] = "image/png"
        else:
            im.convert("RGB").save(out, "JPEG", quality=88)
            img["mimeType"] = "image/jpeg"
        nuevos[img["bufferView"]] = out.getvalue()
    # Reconstruir el bloque binario con las imágenes nuevas.
    nuevo_bin = bytearray()
    for i, v in enumerate(vistas):
        trozo = nuevos.get(i)
        if trozo is None:
            ini = v.get("byteOffset", 0)
            trozo = binario[ini:ini + v["byteLength"]]
        nuevo_bin += b"\0" * ((4 - len(nuevo_bin) % 4) % 4)
        v["byteOffset"] = len(nuevo_bin)
        v["byteLength"] = len(trozo)
        v["buffer"] = 0
        nuevo_bin += trozo
    js["buffers"] = [{"byteLength": len(nuevo_bin)}]
    escribir_glb(salida, js, bytes(nuevo_bin))
    return len(nuevos)


if __name__ == "__main__":
    lado = int(sys.argv[3]) if len(sys.argv) > 3 else 1024
    n = optimizar(sys.argv[1], sys.argv[2], lado)
    print(f"{sys.argv[2]}: {n} texturas reducidas")
