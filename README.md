# Bastión: Angostura – El último puente

Juego 3D de zombis hecho en **Godot 4.7** (Forward+). Hordas, misiones, encargos, aliados, civiles y
vehículos en escenarios venezolanos: Caracas (Altamira y la Base Aérea La Carlota, reconstruidas con
OpenStreetMap, relieve y foto satelital), Maracay y Angostura.

## Jugar

Descarga la última versión en **[Releases](../../releases)**: baja `Bastion-Angostura.exe` y
`Bastion-Angostura.pck`, ponlos en la misma carpeta y abre el `.exe` (Windows 64 bits).

## Abrir el proyecto

1. Instala Godot 4.7.2.
2. Abre `project.godot` (o usa `Abrir en Godot.bat` / `Jugar.bat` cambiando la ruta de Godot que tienen adentro).
3. Escena principal: `scenes/main.tscn`.

| Carpeta | Qué tiene |
| --- | --- |
| `scripts/` | Lógica del juego: zombis, hordas, misiones, aliados, civiles, vehículos, HUD, mapa/GPS y escenarios |
| `scenes/`, `shaders/` | Escena principal y shaders |
| `assets/` | Modelos, personajes, armas, vehículos, sonidos y voces |
| `zonas/` | Escenarios reales de Caracas (Altamira y La Carlota), cargados por celdas |
| `farmadetodo/` | Escenario de la farmacia (de [Dixondarioms/farmadetodo](https://github.com/Dixondarioms/farmadetodo)) |
| `texturas/` | Texturas PBR de Poly Haven |
| `tools/` | Scripts de Blender y Godot para generar personajes, tiendas, la base de Maracay y las voces |
| `renders/` | Portada y vistas previas |

## Recursos que faltan en el repositorio

Algunos modelos tienen licencias que permiten usarlos **dentro del juego** (por eso sí vienen en el `.exe`
de la Release) pero no publicarlos como archivos sueltos. No están en el repo; para abrir el proyecto
completo hay que descargarlos de su fuente y guardarlos con estos nombres:

**Sketchfab (licencia Sketchfab Standard)** — descargar en formato glTF/GLB:

| Archivo | Modelo | Autor |
| --- | --- | --- |
| `assets/caracas/miranda.glb` | [Francisco de Miranda Sculture](https://sketchfab.com/3d-models/francisco-de-miranda-sculture-2505ba3560a74b8b9defa02bc09fce96) | sotiris_aspragkathos |
| `assets/caracas/poliedro.glb` | [Poliedro](https://sketchfab.com/3d-models/poliedro-2ba852798e584761895cd680e174fbf3) | Jesus.Miguel.Gonzalez |
| `assets/lugares/callejon.glb` | [Abandoned alley game ready](https://sketchfab.com/3d-models/abandoned-alley-game-ready-05ef7614bb9342e2a855158d266be1a6) | Pasha |
| `assets/vehiculos/avion_king_air.glb` | [Beechcraft Super King Air](https://sketchfab.com/3d-models/beechcraft-super-king-air-21fa704d821541c09c552ba6c33b0b0a) | helijah |
| `assets/vehiculos/chevrolet_spark.glb` | [Chevrolet Spark](https://sketchfab.com/3d-models/chevrolet-spark-3833436502494906a2ea9c3975f4de94) | Q.SARDOR |
| `assets/zombis/zombie_obrero.glb` | [Zombie](https://sketchfab.com/3d-models/zombie-6ff73b06cf63405d9557720c78cf5e0c) | David Glynch |
| `farmadetodo/vehiculos/` | [Low Poly Vehicle Mini Pack](https://sketchfab.com/3d-models/low-poly-vehicle-mini-pack-ef3c9ca5bc6b45ea9d6e1464155c7ec6) y [AC - Honda Acty Ha3](https://sketchfab.com/3d-models/ac-honda-acty-ha3-free-58e7efac08a54a2b9a163bf194cb2a5c) | Vladek; David & 3D |

**Biblioteca de las zonas reales** — `zonas/altamira/biblioteca.glb` y `zonas/lacarlota/biblioteca.glb`
(con sus texturas `biblioteca_*`) traen el King Air y el Chevrolet Spark; se generan con
[Dixondarioms/escenarios-3d-venezuela](https://github.com/Dixondarioms/escenarios-3d-venezuela).

**Mixamo (Adobe)** — personajes y animaciones descargados de [mixamo.com](https://www.mixamo.com) en FBX:
`assets/heroes/maniqui.fbx`, `assets/zombis/animaciones/` (zombie attack, death, idle, run, scream, walk) y
los zombis `zombie_calabaza.fbx`, `zombie_chica.fbx`, `zombie_esqueleto.fbx`, `zombie_exploradora.fbx`,
`zombie_guerra.fbx` y `zz_bruto_parasito.fbx` de `assets/zombis/`.

## Créditos

- Modelos de terceros, con autor y licencia: [`assets/creditos.txt`](assets/creditos.txt) y
  [`farmadetodo/CREDITOS.txt`](farmadetodo/CREDITOS.txt). Cada `.glb` de Sketchfab lleva además su autor y
  licencia dentro del archivo. Los modelos CC-BY-NC y CC-BY-NC-SA solo se pueden usar sin fines comerciales.
- Zonas reales: © OpenStreetMap contributors (ODbL); Copernicus DEM GLO-30 © DLR e.V. y Airbus;
  contiene datos modificados de Copernicus Sentinel 2024 (ESA), procesados con Earth Search (Element 84).
- Texturas y modelos CC0 de [Poly Haven](https://polyhaven.com); personajes base de Quaternius
  "Ultimate Modular Men" (CC0).
- Voces generadas con las voces de Windows (`tools/gen_voces.ps1`).
