"""Pichações da LINHA ZERO (ADR-164): desenha game/src/tracks/posters/metro_graffiti.png.

Uso: python3 tools/art/graffiti.py   (precisa de Pillow e numpy)
Folha 1024x1024: 6 pixações (512x128), 4 letras gordas (512x256) e 8 símbolos (128x128).
"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

random.seed(164); np.random.seed(164)
K = 2  # desenha em dobro e reduz
OUT = os.path.join(os.path.dirname(__file__), "../../game/src/tracks/posters/metro_graffiti.png")
BOLD = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
CJK = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"

# Pixação: letras altas de traço reto, cada uma em (x, y) de 0 a 1.
L = {
    "A": [[(0, 1), (.45, 0), (.9, 1)], [(.05, .7), (1, .55)]], "C": [[(1, .1), (.3, 0), (0, .35), (0, .8), (.4, 1), (1, .9)]],
    "D": [[(.1, 1), (.1, 0), (.95, .3), (.9, .8), (.0, 1)]], "E": [[(1, 0), (.1, .08), (0, 1), (1, .92)], [(.05, .5), (.8, .42)]],
    "G": [[(1, .1), (.2, 0), (0, .5), (.1, 1), (.9, .95), (.95, .5), (.5, .55)]], "H": [[(.05, 0), (0, 1)], [(.95, 0), (1, 1)], [(0, .55), (1, .42)]],
    "I": [[(.5, 0), (.45, 1)], [(.2, 0), (.8, .02)]], "J": [[(.9, 0), (.8, .85), (.4, 1), (0, .75)]], "L": [[(.1, 0), (0, .95), (1, 1)]],
    "M": [[(0, 1), (.1, 0), (.5, .6), (.9, 0), (1, 1)]], "N": [[(0, 1), (.08, 0), (.92, 1), (1, 0)]],
    "O": [[(.5, 0), (0, .45), (.45, 1), (1, .5), (.5, 0)]], "P": [[(.05, 1), (.1, 0), (.95, .2), (.1, .52)]], "R": [[(0, 1), (.1, 0), (.95, .22), (.1, .5), (1, 1)]],
    "S": [[(1, .08), (.2, 0), (.05, .35), (.95, .6), (.8, 1), (0, .92)]], "T": [[(0, .05), (1, 0)], [(.52, 0), (.45, 1)]],
    "U": [[(0, 0), (.05, .9), (.5, 1), (.95, .85), (1, 0)]], "V": [[(0, 0), (.5, 1), (1, 0)]], "X": [[(0, 0), (1, 1)], [(1, 0), (0, 1)]],
    "Z": [[(0, .05), (1, 0), (0, 1), (1, .94)], [(.25, .5), (.8, .48)]], "K": [[(.05, 0), (0, 1)], [(.95, 0), (.05, .55), (1, 1)]],
    "0": [[(.5, 0), (0, .5), (.5, 1), (1, .5), (.5, 0)], [(.2, .85), (.8, .15)]], "B": [[(0, 1), (.05, 0), (.9, .22), (.1, .48), (1, .75), (0, 1)]],
}


def layer(w, h):
    return Image.new("L", (w * K, h * K), 0)


def spray(mask, soft=1.3, grain=0.22):
    """Borda de spray: um miolo cheio, um véu em volta e falhas."""
    core = mask.filter(ImageFilter.GaussianBlur(soft))
    veil = mask.filter(ImageFilter.GaussianBlur(9)).point(lambda v: int(v * .28))
    a = np.asarray(ImageChops.lighter(core, veil), np.float32)
    a *= 1.0 - grain * np.random.rand(*a.shape)
    spots = np.random.rand(*a.shape) < .0016
    a = np.maximum(a, np.where(spots & (np.asarray(veil) > 6), 190, 0))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def drips(d, points, width, most):
    for x, y in points:
        n = random.uniform(.25, 1) * most
        w = max(1, width * random.uniform(.3, .55))
        d.line([(x, y), (x + random.uniform(-2, 2), y + n)], fill=235, width=int(w))
        d.ellipse([x - w * .8, y + n - w, x + w * .8, y + n + w], fill=235)


def paint(sheet, mask, color, at):
    m = mask.resize((mask.width // K, mask.height // K), Image.LANCZOS)
    top = Image.new("RGBA", m.size, color + (0,)); top.putalpha(m)
    base = sheet.crop((at[0], at[1], at[0] + m.width, at[1] + m.height))
    sheet.paste(Image.alpha_composite(base, top), at)


def pixo(sheet, at, text, color, w=512, h=128, pen=5.0):
    m = layer(w, h); d = ImageDraw.Draw(m)
    n = len(text); pad = 12 * K; step = (w * K - pad * 2) / n
    ends = []
    for i, ch in enumerate(text):
        if ch == " ":
            continue
        x0 = pad + i * step; gw = step * .74; y0 = pad * .8 + random.uniform(-4, 6) * K; gh = h * K * .72
        for line in L[ch]:
            pts = [(x0 + x * gw + random.uniform(-2, 2), y0 + y * gh + random.uniform(-3, 3)) for x, y in line]
            d.line(pts, fill=255, width=int(pen * K), joint="curve")
            for p in pts:
                r = pen * K / 2
                d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=255)
            ends.append(max(pts, key=lambda p: p[1]))
    drips(d, random.sample(ends, min(6, len(ends))), pen * K, h * K * .2)
    paint(sheet, spray(m), color, at)


def bubble(sheet, at, text, fill, fill2, edge, shine, w=512, h=256, font=BOLD, size=150):
    m = layer(w, h); f = ImageFont.truetype(font, size * K)
    widths = [f.getlength(c) * .86 for c in text]
    x = (w * K - sum(widths)) / 2
    for c, cw in zip(text, widths):
        g = layer(w, h); ImageDraw.Draw(g).text((x - cw * .08, h * K * .5 + random.uniform(-9, 9) * K), c, font=f, fill=255, anchor="lm")
        g = g.rotate(random.uniform(-7, 7), center=(x + cw / 2, h * K / 2), resample=Image.BICUBIC)
        m = ImageChops.lighter(m, g); x += cw
    grow = lambda im, r: im.filter(ImageFilter.GaussianBlur(r * K)).point(lambda v: 255 if v > 38 else 0)
    fat = grow(m, 4.5); line = grow(m, 8.5)
    shadow = ImageChops.offset(line, 9 * K, 8 * K); shadow = ImageChops.lighter(shadow, line)
    d = ImageDraw.Draw(shadow); a = np.asarray(line)
    cols = [c for c in range(30 * K, (w - 30) * K, 7) if a[:, c].any()]
    drips(d, [(c, int(np.nonzero(a[:, c])[0].max())) for c in random.sample(cols, 11)], 7 * K, 34 * K)
    paint(sheet, spray(shadow, 1.5, .1), edge, at)
    paint(sheet, spray(fat, 1.2, .14), fill, at)
    ramp = Image.linear_gradient("L").resize(fat.size)
    paint(sheet, ImageChops.multiply(spray(fat, 1.2, .3), ramp), fill2, at)
    # Brilho: a beira de cima de cada letra.
    cut = ImageChops.subtract(fat, ImageChops.offset(fat, 5 * K, 7 * K)).filter(ImageFilter.GaussianBlur(1.6 * K)).point(lambda v: 255 if v > 150 else 0)
    paint(sheet, cut.filter(ImageFilter.GaussianBlur(1)), shine, at)


def icon(sheet, at, draw, color):
    m = layer(128, 128); draw(ImageDraw.Draw(m)); paint(sheet, spray(m), color, at)


def P(*pts):
    return [(x * 128 * K, y * 128 * K) for x, y in pts]


W = 6 * K
def crown(d): d.line(P((.12, .8), (.1, .25), (.32, .55), (.5, .15), (.68, .55), (.9, .25), (.88, .8), (.12, .8)), fill=255, width=W, joint="curve")
def bolt(d): d.polygon(P((.6, .05), (.2, .55), (.46, .55), (.36, .95), (.82, .4), (.54, .4)), fill=255)
def eye(d):
    d.arc(P((.06, .2), (.94, 1.0))[0] + P((.06, .2), (.94, 1.0))[1], 200, 340, fill=255, width=W)
    d.arc(P((.06, .0), (.94, .8))[0] + P((.06, .0), (.94, .8))[1], 20, 160, fill=255, width=W)
    d.ellipse(P((.36, .34), (.64, .62))[0] + P((.36, .34), (.64, .62))[1], fill=255)
    for a in (-.3, 0, .3): d.line(P((.5 + a, .16 + abs(a) * .3), (.5 + a * 1.4, .02 + abs(a) * .3)), fill=255, width=W)
def bull(d):
    d.line(P((.04, .1), (.12, .36), (.34, .42)), fill=255, width=W * 2, joint="curve"); d.line(P((.96, .1), (.88, .36), (.66, .42)), fill=255, width=W * 2, joint="curve")
    d.polygon(P((.32, .36), (.68, .36), (.72, .56), (.6, .9), (.4, .9), (.28, .56)), fill=255)
    for x in (.4, .6): d.line(P((x - .05, .5), (x + .05, .58)), fill=0, width=W); d.ellipse(P((x - .03, .76), (x + .03, .82))[0] + P((x - .03, .76), (x + .03, .82))[1], fill=0)
def arrow(d): d.line(P((.08, .75), (.35, .3), (.55, .62), (.92, .2)), fill=255, width=W, joint="curve"); d.line(P((.66, .16), (.93, .19), (.9, .46)), fill=255, width=W, joint="curve")
def skull(d):
    d.ellipse(P((.16, .08), (.84, .7))[0] + P((.16, .08), (.84, .7))[1], outline=255, width=W); d.line(P((.34, .66), (.34, .9), (.66, .9), (.66, .66)), fill=255, width=W, joint="curve")
    for x in (.36, .64): d.line(P((x - .08, .3), (x + .08, .48)), fill=255, width=W); d.line(P((x + .08, .3), (x - .08, .48)), fill=255, width=W)
    d.line(P((.5, .68), (.5, .9)), fill=255, width=W)
def zero(d): d.text((64 * K, 64 * K), "零", font=ImageFont.truetype(CJK, 104 * K), fill=255, anchor="mm")
def ex(d): d.line(P((.1, .12), (.88, .9)), fill=255, width=W * 2); d.line(P((.9, .1), (.12, .88)), fill=255, width=W * 2)


sheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
BLACK, WHITE, RED = (12, 10, 16), (228, 224, 220), (214, 30, 40)
for i, (text, color) in enumerate([("LINHA ZERO", BLACK), ("SEM VOLTA", WHITE), ("JUSTA OU NADA", BLACK), ("O TREM VEM", RED), ("NEON MORTO", WHITE), ("KROMO 00", BLACK)]):
    pixo(sheet, (512 * (i % 2), 128 * (i // 2)), text, color)
bubble(sheet, (0, 384), "NEON", (255, 70, 150), (120, 40, 255), (18, 10, 30), (255, 225, 245))
bubble(sheet, (512, 384), "ZERO", (60, 235, 220), (20, 90, 220), (14, 12, 34), (235, 255, 255))
bubble(sheet, (0, 640), "TUNG", (255, 170, 40), (230, 40, 50), (28, 8, 18), (255, 245, 200), size=140)
bubble(sheet, (512, 640), "終電", (190, 255, 70), (20, 160, 110), (12, 22, 26), (250, 255, 220), font=CJK, size=190)
for i, (f, c) in enumerate([(crown, (255, 210, 60)), (bolt, (255, 70, 150)), (eye, WHITE), (bull, BLACK), (arrow, RED), (skull, WHITE), (zero, RED), (ex, BLACK)]):
    icon(sheet, (128 * i, 896), f, c)
sheet.save(OUT, optimize=True)
print(os.path.getsize(OUT) // 1024, "kB")
