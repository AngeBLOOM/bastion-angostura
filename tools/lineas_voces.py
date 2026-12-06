"""Saca las líneas de diálogo de los scripts y arma la lista de voces a generar."""
import re, json, hashlib, sys, os
BASE = r"C:\Users\salad\Documents\zona-muerta\scripts"
lineas = set()
patron = re.compile(r'"((?:[A-ZÁÉÍÓÚÑ][A-ZÁÉÍÓÚÑ\. ]+(?: \([a-záéíóú]+\))?): ([^"]+))"')
for f in ["missions.gd", "cinematica.gd", "grupo.gd", "aliado.gd", "utileria.gd"]:
    s = open(os.path.join(BASE, f), encoding="utf-8").read()
    for m in patron.finditer(s):
        lineas.add(m.group(1))
    if f == "cinematica.gd":
        for m in re.finditer(r'^\s*"([^"]{12,})",\s*$', s, re.M):
            lineas.add(m.group(1))
# Frases de combate de los amigos (aliado.gd): cada amigo con su voz.
s = open(os.path.join(BASE, "aliado.gd"), encoding="utf-8").read()
for lista in re.findall(r'const FRASES_\w+ := \[(.*?)\]', s):
    for frase in re.findall(r'"([^"]+)"', lista):
        for amigo in ["CÉSAR", "ÁLEX", "AJ", "WILMER", "KEVIN", "YORMAN"]:
            lineas.add(amigo + ": " + frase)
# Quejas de las personas escoltadas (civil.gd).
s = open(os.path.join(BASE, "civil.gd"), encoding="utf-8").read()
for lista in re.findall(r'const QUEJAS := \[(.*?)\]', s):
    for frase in re.findall(r'"([^"]+)"', lista):
        for quien in ["ENFERMERO LUIS", "SR. ANDRÉS"]:
            lineas.add(quien + ": " + frase)
# Gritos de la gente que huye (huidas.gd).
s = open(os.path.join(BASE, "huidas.gd"), encoding="utf-8").read()
for lista in re.findall(r'const GRITOS := \[(.*?)\]', s, re.S):
    for frase in re.findall(r'"([^"]+)"', lista):
        lineas.add("CIVIL: " + frase)
# Gritos de los que resisten a tiros (tirador.gd).
s = open(os.path.join(BASE, "tirador.gd"), encoding="utf-8").read()
for lista in re.findall(r'const GRITOS := \[(.*?)\]', s, re.S):
    for frase in re.findall(r'"([^"]+)"', lista):
        for quien in ["SOLDADO", "CIVIL"]:
            lineas.add(quien + ": " + frase)
lineas = {l for l in lineas if "%" not in l}
# Versiones en femenino (cuando juega AJ), igual que Game.texto_heroe().
FEMENINO = [["chamo", "chama"], ["Solo no vas", "Sola no vas"], [", mijo.", ", mija."]]
for l in list(lineas):
    f = l
    for a, b in FEMENINO:
        f = f.replace(a, b)
    lineas.add(f)
VOCES = {  # hablante -> [voz, tono 0..2, rapidez]
    "RIVAS": ["Sabina", 1.0, 1.05], "RADIO": ["Sabina", 1.0, 1.05], "DRA. SALAS": ["Sabina", 0.85, 0.95],
    "TTE. MARCANO": ["Raul", 0.8, 1.05], "CÉSAR": ["Raul", 1.25, 1.15],
    "ÁLEX": ["Raul", 0.85, 1.05], "WILMER": ["Raul", 0.7, 1.1], "KEVIN": ["Raul", 1.4, 1.2], "YORMAN": ["Raul", 1.1, 1.25],
    "SR. ANDRÉS": ["Raul", 0.6, 0.85], "YENDER": ["Raul", 1.2, 1.2], "AJ": ["Sabina", 1.05, 1.1], "CAP. RIVAS": ["Sabina", 1.0, 1.05], "FARMACÉUTICO OMAR": ["Raul", 0.95, 1.0], "JHONNY": ["Raul", 1.35, 1.2],
    "DR. HERRERA": ["Raul", 0.7, 0.9], "SARGENTO PAZ": ["Raul", 0.75, 1.0], "DON EUSEBIO": ["Raul", 0.55, 0.85], "SOLDADO": ["Raul", 0.9, 1.25], "CIVIL": ["Raul", 1.2, 1.3],
    "EXPEDIENTE": ["Raul", 0.95, 0.95], "REGISTRO": ["Raul", 0.95, 0.95],
    "SR. RAMÓN": ["Raul", 0.65, 0.85], "ENFERMERO LUIS": ["Raul", 1.1, 1.05], "CAMILLERO JOSÉ": ["Raul", 1.0, 1.1], "CABO PÉREZ": ["Raul", 0.9, 1.0],
    "AGENTE MORILLO": ["Raul", 0.8, 0.95], "NOTA": ["Sabina", 0.9, 0.9], "INFORME": ["Raul", 0.85, 0.9],
}
out = []
for l in sorted(lineas):
    m = re.match(r'^([A-ZÁÉÍÓÚÑ][A-ZÁÉÍÓÚÑ\. ]+?)(?: \(([a-záéíóú]+)\))?: (.*)$', l)
    if m:
        quien, texto = m.group(1), m.group(3)
    else:
        quien, texto = "NARRADOR", l
    voz = VOCES.get(quien, ["Raul", 0.9, 0.9])
    texto = texto.replace("«", "").replace("»", "").replace("...", ", ")
    out.append({"archivo": hashlib.md5(l.encode("utf-8")).hexdigest() + ".wav", "linea": l, "texto": texto,
                "voz": voz[0], "tono": voz[1], "rapidez": voz[2]})
json.dump(out, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False, indent=0)
print(len(out), "líneas")
for o in out[:6]: print(o["voz"], "|", o["linea"][:70])
quienes = sorted({re.match(r'^([^:]+):', o["linea"]).group(1) if ":" in o["linea"][:25] else "NARRADOR" for o in out})
print(quienes)
