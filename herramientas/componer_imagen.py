"""Imagenes del addon a partir de una captura del juego.

  miniatura  cuadrada (fallen_squad/addonimage.jpg): titulo en dos lineas y lema.
  preview    principal del Workshop, 16:9 (workshop/preview.jpg): titulo en una linea y lema.

Las dos recortan la captura, suben contraste y saturacion, oscurecen un poco, ponen una vineta y
franjas oscuras arriba y abajo, y escriben FALLEN en blanco y SQUAD en rojo con contorno y brillo.

  py tareas.py miniatura captura.jpg fallen_squad/addonimage.jpg
  py tareas.py preview captura.jpg workshop/preview.jpg --cx 120 --cy 40 --ancho 1040
"""

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROJO_BARRA = (210, 20, 20)
BLANCO = ((255, 255, 255), (190, 196, 200))
ROJO = ((235, 30, 30), (140, 0, 0))


def fuente(nombre, size):
    try:
        return ImageFont.truetype(nombre, size)
    except OSError:
        return None


def titulo_fuente(size):
    f = fuente("impact.ttf", size)
    return (f, "Impact") if f else (fuente("ariblk.ttf", size), "Arial Black")


class Lienzo:
    """Imagen en coma flotante (RGB 0-255) sobre la que se pinta con alfa."""

    def __init__(self, img):
        self.a = np.asarray(img.convert("RGB"), dtype=np.float64)
        self.h, self.w = self.a.shape[:2]

    def pintar(self, color, alpha):
        """color: (3,) o (h, w, 3); alpha: 0-255, escalar o (h, w)."""
        al = np.clip(np.asarray(alpha, dtype=np.float64) / 255.0, 0, 1)
        if al.ndim == 2:
            al = al[..., None]
        self.a = self.a * (1 - al) + np.asarray(color, dtype=np.float64) * al

    def imagen(self):
        return Image.fromarray(np.clip(np.rint(self.a), 0, 255).astype(np.uint8))

    def filas(self):
        return np.arange(self.h)[:, None] + 0.5


def ajustar(src, box, size):
    """Recorte con contraste y saturacion algo mas altos y un poco mas oscuro."""
    img = Image.open(src).convert("RGB").resize(size, Image.Resampling.BICUBIC, box=box)
    c, t, sat = 1.30, -0.03, 1.15
    lr, lg, lb = 0.3086 * (1 - sat), 0.6094 * (1 - sat), 0.0820 * (1 - sat)
    m = ((lr + sat) * c, lg * c, lb * c, t * 255,
         lr * c, (lg + sat) * c, lb * c, t * 255,
         lr * c, lg * c, (lb + sat) * c, t * 255)
    return img.convert("RGB", m)


def vineta(cv, elipse, centro):
    """Degradado de transparente (centro) a negro 230 (borde de la elipse), con el reparto de
    Blend (0, 0.35, 0.7, 1) -> (0, 0.35, 0.85, 1) medido desde el borde."""
    ex, ey, ew, eh = elipse
    ra, rb = ew / 2, eh / 2
    ox, oy = ex + ra, ey + rb
    ys, xs = np.mgrid[0:cv.h, 0:cv.w] + 0.5
    px, py = (centro[0] - ox) / ra, (centro[1] - oy) / rb
    qx, qy = (xs - centro[0]) / ra, (ys - centro[1]) / rb
    a = qx * qx + qy * qy
    b = 2 * (px * qx + py * qy)
    c = px * px + py * py - 1
    with np.errstate(divide="ignore", invalid="ignore"):
        s = (-b + np.sqrt(b * b - 4 * a * c)) / (2 * a)  # el rayo desde el centro llega al borde en s
        frac = np.where(a > 0, 1 / s, 0.0)
    pos = 1 - np.clip(frac, 0, 1)
    factor = np.interp(pos, (0, 0.35, 0.7, 1), (0, 0.35, 0.85, 1))
    cv.pintar((0, 0, 0), 230 * (1 - factor))


def franjas(cv, alto_arriba, alto_abajo):
    """Franja oscura arriba y otra abajo con un tinte rojo, para el texto."""
    y = cv.filas()
    t = np.clip(y / alto_arriba, 0, 1)
    cv.pintar((5, 8, 10), np.where(y < alto_arriba, 215 * (1 - t), 0) * np.ones((1, cv.w)))
    y0 = cv.h - alto_abajo
    t = np.clip((y - y0) / alto_abajo, 0, 1)
    color = np.zeros((cv.h, 1, 3))
    color[..., 0] = 40 + (25 - 40) * t
    cv.pintar(color, np.where(y >= y0, 235 * t, 0) * np.ones((1, cv.w)))


def degradado(cv, top, alto, c1, c2):
    """Color de un degradado vertical que se repite cada `alto` filas desde `top`."""
    t = ((cv.filas() - top) / alto) % 1.0
    c1, c2 = np.array(c1, float), np.array(c2, float)
    return (c1 + (c2 - c1) * t[..., None]) * np.ones((1, cv.w, 1))


class Texto:
    """Un texto colocado por su tinta (no por la caja de la fuente), como un trazado."""

    def __init__(self, txt, font, cv):
        self.txt, self.font, self.cv = txt, font, cv
        m = 4 * font.size
        tmp = Image.new("L", (int(font.getlength(txt)) + 2 * m, 3 * m))
        ImageDraw.Draw(tmp).text((m, m), txt, font=font, fill=255)
        l, t, r, b = tmp.getbbox()
        self.dx, self.dy = l - m, t - m
        self.width, self.height = r - l, b - t
        self.x = self.y = 0

    def mover(self, x, y):
        self.x, self.y = x, y
        return self

    @property
    def right(self):
        return self.x + self.width

    def mascara(self, borde=0.0):
        """Tinta del texto (0-255); con borde, ensanchada esa distancia (la mitad del grosor de un trazo)."""
        img = Image.new("L", (self.cv.w, self.cv.h))
        ImageDraw.Draw(img).text((self.x - self.dx, self.y - self.dy), self.txt, font=self.font, fill=255,
                                 stroke_width=borde, stroke_fill=255)
        return np.asarray(img, dtype=np.float64)

    def trazo(self, color, alpha, grosor):
        self.cv.pintar(color, alpha * self.mascara(grosor / 2) / 255)

    def rellenar(self, color):
        self.cv.pintar(color, self.mascara())


def lema(cv, txt, size, y, margen, hueco, barra, contorno):
    """Lema centrado entre dos rayas rojas."""
    t = Texto(txt, fuente("arialbd.ttf", size), cv)
    t.mover((cv.w - t.width) / 2, y)
    yb = round(t.y + t.height / 2 - barra / 2)
    a = np.zeros((cv.h, cv.w))
    a[yb:yb + barra, margen:round(t.x - hueco)] = 255
    a[yb:yb + barra, round(t.right + hueco):cv.w - margen] = 255
    cv.pintar(ROJO_BARRA, a)
    t.trazo((0, 0, 0), 220, contorno)
    t.rellenar((235, 235, 235))


def miniatura(a):
    s = a.tam
    cv = Lienzo(ajustar(a.captura, (a.cx, a.cy, a.cx + a.lado, a.cy + a.lado), (s, s)))
    vineta(cv, (-s * 0.35, -s * 0.25, s * 1.7, s * 1.55), (s * 0.5, s * 0.58))
    franjas(cv, 190, 150)
    font, fam = titulo_fuente(92)
    p1 = Texto("FALLEN", font, cv)
    p1.mover((s - p1.width) / 2, 22)
    p2 = Texto("SQUAD", font, cv)
    p2.mover((s - p2.width) / 2, 104)
    for w in (18, 12, 7):
        p2.trazo((220, 0, 0), 35, w)
    p1.trazo((0, 0, 0), 240, 6)
    p2.trazo((0, 0, 0), 240, 6)
    p1.rellenar(degradado(cv, 20, 90, *BLANCO))
    p2.rellenar(degradado(cv, 102, 90, *ROJO))
    lema(cv, a.lema or "EMBOSCADA EN CADA CAPÍTULO", 24, s - 52, 28, 12, 4, 4)
    return cv, fam, 93


def preview(a):
    w, h = 1280, 720
    ch = int(a.ancho * h / w)
    cv = Lienzo(ajustar(a.captura, (a.cx, a.cy, a.cx + a.ancho, a.cy + ch), (w, h)))
    vineta(cv, (-w * 0.25, -h * 0.35, w * 1.5, h * 1.75), (w * 0.5, h * 0.6))
    franjas(cv, 230, 170)
    font, fam = titulo_fuente(150)
    p1 = Texto("FALLEN", font, cv)
    p2 = Texto("SQUAD", font, cv)
    gap = 34
    x0 = (w - (p1.width + gap + p2.width)) / 2
    p1.mover(x0, 34)
    p2.mover(x0 + p1.width + gap, 34)
    for pw in (26, 17, 10):
        p2.trazo((220, 0, 0), 35, pw)
    p1.trazo((0, 0, 0), 240, 9)
    p2.trazo((0, 0, 0), 240, 9)
    top, alto = int(p1.y) - 1, int(p1.height) + 2
    p1.rellenar(degradado(cv, top, alto, *BLANCO))
    p2.rellenar(degradado(cv, top, alto, *ROJO))
    lema(cv, a.lema or "AN AMBUSH IN EVERY CHAPTER", 40, h - 78, 60, 22, 6, 6)
    return cv, fam, 92


def main(argv):
    kind, argv = argv[0], argv[1:]
    ap = argparse.ArgumentParser(prog=f"tareas.py {kind}", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("captura", type=Path)
    ap.add_argument("salida", type=Path)
    ap.add_argument("--lema", help="texto de abajo")
    if kind == "miniatura":
        ap.add_argument("--cx", type=int, default=185, help="recorte: esquina izquierda (185)")
        ap.add_argument("--cy", type=int, default=0, help="recorte: esquina de arriba (0)")
        ap.add_argument("--lado", type=int, default=630, help="recorte: lado del cuadrado (630)")
        ap.add_argument("--tam", type=int, default=512, help="lado de la imagen (512)")
    else:
        ap.add_argument("--cx", type=int, default=120, help="recorte: esquina izquierda (120)")
        ap.add_argument("--cy", type=int, default=40, help="recorte: esquina de arriba (40)")
        ap.add_argument("--ancho", type=int, default=1040, help="recorte: ancho, el alto sale de 16:9 (1040)")
    a = ap.parse_args(argv)
    cv, fam, quality = (miniatura if kind == "miniatura" else preview)(a)
    cv.imagen().save(a.salida, "JPEG", quality=quality)
    print(f"ok {fam} {a.salida.stat().st_size} bytes")
