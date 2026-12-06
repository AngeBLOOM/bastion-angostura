"""Corta pasos sueltos de grabaciones con varios pasos seguidos (WAV) y los guarda como paso_N.wav.

Uso: python tools/cortar_pasos.py salida_dir entrada1.wav entrada2.wav ...
"""
import array
import os
import struct
import sys
import wave


def leer(ruta):
    w = wave.open(ruta, "rb")
    canales, ancho, tasa, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
    datos = w.readframes(n)
    w.close()
    if ancho == 2:
        m = array.array("h", datos)
        escala = 32768.0
    elif ancho == 4:
        m = array.array("f", datos) if True else None
        escala = 1.0
        # Algunos WAV de 32 bits son enteros: si los valores son enormes, se tratan como int32.
        if max(abs(x) for x in m[:2000]) > 10.0:
            m = array.array("i", datos)
            escala = 2147483648.0
    else:
        raise ValueError("ancho no soportado: %d" % ancho)
    mono = [sum(m[i + c] for c in range(canales)) / canales / escala for i in range(0, len(m), canales)]
    return mono, tasa


def guardar(ruta, muestras, tasa):
    w = wave.open(ruta, "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(tasa)
    w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, x)) * 32000)) for x in muestras))
    w.close()


def pasos(mono, tasa):
    ventana = int(tasa * 0.01)
    env = []
    for i in range(0, len(mono) - ventana, ventana):
        trozo = mono[i:i + ventana]
        env.append((sum(x * x for x in trozo) / ventana) ** 0.5)
    pico = max(env) if env else 0
    umbral = pico * 0.28
    salida, ultimo = [], -999
    for k in range(1, len(env)):
        if env[k] > umbral and env[k - 1] <= umbral and k - ultimo > 25:   # 0,25 s entre pasos
            inicio = max(0, k * ventana - int(tasa * 0.012))
            fin = min(len(mono), inicio + int(tasa * 0.32))
            trozo = mono[inicio:fin]
            m = max(abs(x) for x in trozo) or 1.0
            n = len(trozo)
            # Normaliza y apaga al final (nada de cortes secos).
            trozo = [x / m * 0.85 * (1.0 if j < n * 0.55 else max(0.0, 1.0 - (j - n * 0.55) / (n * 0.45))) for j, x in enumerate(trozo)]
            salida.append((env[k], trozo))
            ultimo = k
    return salida


def main():
    dir_salida = sys.argv[1]
    todos = []
    for ruta in sys.argv[2:]:
        mono, tasa = leer(ruta)
        for fuerza, trozo in pasos(mono, tasa):
            todos.append((fuerza, trozo, tasa))
    todos.sort(key=lambda t: -t[0])
    elegidos = todos[:8]
    for i, (_, trozo, tasa) in enumerate(elegidos):
        guardar(os.path.join(dir_salida, "paso_%d.wav" % (i + 1)), trozo, tasa)
    print("pasos detectados:", len(todos), "guardados:", len(elegidos))


if __name__ == "__main__":
    main()
