"""Pone el título sobre el render de la portada (Blender lo desenfocaba con la profundidad de campo)."""
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = "C:/Users/salad/Documents/zona-muerta/renders/"
img = Image.open(sys.argv[1] if len(sys.argv) > 1 else R + "portada_sin_titulo.png").convert("RGBA")
W, H = img.size
capa = Image.new("RGBA", img.size, (0, 0, 0, 0))
d = ImageDraw.Draw(capa)
grande = ImageFont.truetype("C:/Windows/Fonts/impact.ttf", int(H * 0.15))
chica = ImageFont.truetype("C:/Windows/Fonts/impact.ttf", int(H * 0.05))
def centrado(texto, fuente, y, color):
    w = d.textlength(texto, font=fuente)
    d.text(((W - w) / 2, y), texto, font=fuente, fill=color)
centrado("B  A  S  T  I  Ó  N", chica, H * 0.03, (235, 235, 230, 255))
centrado("ANGOSTURA", grande, H * 0.09, (255, 200, 90, 255))
centrado("EL  ÚLTIMO  PUENTE", chica, H * 0.265, (235, 235, 230, 255))
# Resplandor cálido detrás de las letras.
brillo = capa.filter(ImageFilter.GaussianBlur(H * 0.02))
sombra = Image.new("RGBA", img.size, (0, 0, 0, 0))
sombra.paste((0, 0, 0, 200), (0, 0), capa.split()[3].filter(ImageFilter.GaussianBlur(4)))
out = Image.alpha_composite(img, sombra)
out = Image.alpha_composite(out, brillo)
out = Image.alpha_composite(out, capa)
out.convert("RGB").save(sys.argv[2] if len(sys.argv) > 2 else R + "portada.png")
print("ok")
