#!/usr/bin/env python3
"""Pintura das motos (ADR-186): uma textura por chassi, com os dois lados. Canais: R traço, G emblema e avisos,
B cor da equipe, A cor clara. A moto lê (z de -1,7 a 1,3 m; y de 0,1 a 1,15 m) em `paint.gdshaderinc`.
Uso: python3 tools/art/moto.py game/src/vehicle/livery"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

W, H, SS = 1024, 384, 3
KANJI = "/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf"
BOLD = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
INK, MARK, TEAM, PALE = range(4)


class Side:
    """Um lado: desenha em metros (z, y); `s` = 1 é o direito."""

    def __init__(self, s):
        self.s = s
        self.ch = [Image.new("L", (W * SS, H * SS), 0) for _ in range(4)]
        self.d = [ImageDraw.Draw(c) for c in self.ch]

    def at(self, z, y):
        u = (1.3 - z) / 3.0 if self.s > 0 else (z + 1.7) / 3.0
        return u * W * SS, (1.15 - y) / 1.05 * H * SS

    def poly(self, c, pts, over=()):
        p = [self.at(*q) for q in pts]
        for k in over:
            self.d[k].polygon(p, fill=0)
        self.d[c].polygon(p, fill=255)

    def line(self, pts, w=0.006, c=INK):
        self.d[c].line([self.at(*q) for q in pts], fill=255, width=max(1, int(w / 1.05 * H * SS)), joint="curve")

    def rivet(self, z, y):
        x, v = self.at(z, y)
        r = 4.2
        self.d[INK].ellipse([x - r, v - r, x + r, v + r], fill=255)

    def text(self, c, z, y, size, word, font=BOLD, lean=0.0, over=()):
        """Centro em (z, y), `size` = altura em metros."""
        px = int(size / 1.05 * H * SS * 1.35)
        f = ImageFont.truetype(font, px)
        box = f.getbbox(word)
        im = Image.new("L", (box[2] - box[0] + px, box[3] - box[1] + 20), 0)
        ImageDraw.Draw(im).text((px // 2 - box[0], 10 - box[1]), word, font=f, fill=255, stroke_width=2 if font == KANJI else 0)
        im = im.resize((int(im.width * (W / 3.0) / (H / 1.05)) or 1, im.height))  # o ponto da textura não é quadrado
        if lean:
            im = im.transform(im.size, Image.AFFINE, (1, lean, -lean * im.height / 2, 0, 1, 0))
        x, v = self.at(z, y)
        o = (int(x - im.width / 2), int(v - im.height / 2))
        for k in over:
            self.ch[k].paste(0, o, im)
        self.ch[c].paste(255, o, im)

    def hazard(self, z0, z1, y, h=0.022, c=MARK):
        n = max(2, int((z1 - z0) / 0.032))
        for i in range(n):
            a = z0 + (z1 - z0) * i / n
            self.poly(c, [(a, y), (a + 0.016, y), (a + 0.016 + h * 0.7, y + h), (a + h * 0.7, y + h)])

    def warn(self, z, y, word):
        self.text(PALE, z, y, 0.034, word, KANJI)
        self.hazard(z - 0.05, z + 0.05, y - 0.047, 0.016)


def beast(side, z, y, size, pts, c=MARK, flip=True):
    """Figura em contornos de 0 a 1, virada para a frente da moto."""
    for poly in pts:
        side.poly(c, [(z + (px - 0.5) * size, y + (0.5 - py) * size) for px, py in poly])


BOAR = [[(.0, .5), (.05, .4), (.14, .33), (.2, .22), (.24, .3), (.3, .16), (.34, .25), (.41, .12), (.45, .22), (.53, .11), (.56, .22), (.65, .15), (.67, .25),
         (.77, .23), (.86, .31), (.92, .43), (.99, .4), (.95, .52), (.93, .62), (1.0, .72), (.95, .88), (.88, .88), (.9, .76), (.8, .66), (.7, .64), (.72, .76),
         (.65, .9), (.58, .9), (.62, .76), (.55, .64), (.42, .66), (.33, .78), (.36, .92), (.28, .92), (.24, .78), (.27, .66), (.18, .72), (.08, .84), (.02, .8),
         (.1, .7), (.16, .62), (.12, .58), (.05, .6), (.09, .47), (.03, .56)]]


def lion():
    """O leão da equipe, tirado da pintura do tanque."""
    im = Image.open(os.path.dirname(os.path.abspath(__file__)) + "/leao.png").getchannel("G")
    return im.crop(im.getbbox())


def panel_lines(s):
    # Emendas e parafusos comuns: rabeta, turbinas, painel.
    s.line([(0.7, 1.15), (0.74, 0.86)])
    s.line([(1.02, 1.15), (0.98, 0.9)])
    for z in (0.66, 0.92):
        s.line([(z, 0.82), (z, 0.34)], 0.005)
    s.line([(0.7, 0.735), (0.88, 0.735)], 0.005)
    s.line([(-0.36, 0.37), (-0.3, 0.2)])
    s.line([(0.14, 0.4), (0.18, 0.2)])
    for z, y in ((0.52, 0.74), (1.03, 0.72), (0.52, 0.42), (1.03, 0.43), (-0.74, 0.65), (-0.27, 0.67), (-0.2, 0.46), (-0.66, 0.39), (-0.31, 0.39)):
        s.rivet(z, y)


def leao(s):
    s.line([(-0.78, 0.68), (-0.7, 0.55), (-0.76, 0.4)])
    s.text(PALE, -0.43, 0.545, 0.17, "01")
    s.line([(-0.6, 0.66), (-0.57, 0.47), (-0.53, 0.43)], 0.014)
    s.warn(-0.71, 0.6, "注意")
    s.warn(-0.69, 0.808, "危険")
    s.text(PALE, -1.52, 0.583, 0.02, "NEON DIVISION", lean=0.2)
    mark = LION if s.s < 0 else LION.transpose(Image.FLIP_LEFT_RIGHT)
    h = int(0.13 / 1.05 * H * SS)
    w = int(0.13 / 3.0 * W * SS * mark.width / mark.height)
    x, y = s.at(-1.06, 0.605)
    s.ch[MARK].paste(255, (int(x - w / 2), int(y - h / 2)), mark.resize((w, h)))
    s.line([(-1.24, 0.7), (-1.28, 0.52)])
    s.line([(-1.22, 0.52), (-1.0, 0.44)])
    s.line([(-0.86, 0.95), (-0.9, 0.7)])
    s.line([(-0.52, 1.03), (-0.47, 0.8)])
    s.hazard(-0.5, -0.34, 0.965, 0.022)
    s.text(MARK, -0.42, 0.94, 0.02, "THRUSTER")
    s.poly(PALE, [(0.76, 0.95), (1.12, 1.0), (1.12, 1.015), (0.76, 0.97)])
    s.text(PALE, 0.8, 0.7, 0.03, "NEON 01")
    s.hazard(0.72, 0.88, 0.44)


def estrela(s):
    # Raios da equipe rasgando a carenagem inteira.
    s.poly(TEAM, [(-1.22, 0.93), (-0.62, 1.03), (-0.44, 0.96), (-0.7, 0.93), (-0.62, 0.85), (-1.08, 0.86)])
    s.poly(TEAM, [(-1.02, 0.83), (-0.6, 0.74), (-0.52, 0.8), (-0.14, 0.62), (-0.42, 0.7), (-0.5, 0.63), (-0.86, 0.74)])
    s.poly(TEAM, [(-0.84, 0.5), (-0.5, 0.42), (-0.12, 0.37), (-0.12, 0.3), (-0.6, 0.34), (-0.84, 0.42)])
    s.poly(TEAM, [(-0.7, 0.3), (-0.3, 0.35), (0.1, 0.32), (0.4, 0.36), (0.4, 0.3), (-0.1, 0.2)])
    s.poly(TEAM, [(-0.6, 0.655), (-0.22, 0.655), (-0.17, 0.6), (-0.24, 0.45), (-0.54, 0.45)], over=(PALE,))
    s.text(PALE, -0.4, 0.55, 0.15, "03", over=(TEAM,))
    s.poly(TEAM, [(0.5, 0.9), (1.2, 1.07), (1.24, 1.02), (0.8, 0.94), (0.86, 0.9)])
    s.poly(TEAM, [(0.55, 0.74), (1.06, 0.78), (1.06, 0.74), (0.55, 0.69)])
    s.poly(TEAM, [(0.55, 0.41), (1.06, 0.46), (1.06, 0.42), (0.55, 0.36)])
    from math import cos, sin, pi
    for z, y, r in ((-0.93, 0.79, 0.062), (-0.36, 0.955, 0.055)):
        star = []
        for i in range(10):
            a = pi / 2 + pi * i / 5
            q = r if i % 2 == 0 else r * 0.42
            star.append((z + cos(a) * q, y + sin(a) * q))
        s.poly(MARK, star, over=(TEAM,))
        for k in range(3):
            s.poly(MARK, [(z + 0.05, y + 0.02 - 0.02 * k), (z + 0.05, y + 0.012 - 0.02 * k), (z + 0.2 - 0.03 * k, y + 0.045 - 0.02 * k)])
    s.warn(-0.72, 0.62, "注意")
    s.text(MARK, 0.18, 0.79, 0.034, "危険", KANJI)
    s.line([(-0.82, 1.0), (-0.78, 0.62)])


def javali(s):
    def chevron(z, y, w):
        s.poly(INK, [(z - 0.27, y + 0.17), (z, y), (z + 0.27, y + 0.17), (z + 0.27, y + 0.17 - w), (z, y - w), (z - 0.27, y + 0.17 - w)])
    chevron(-0.36, 0.56, 0.055)
    chevron(-0.36, 0.45, 0.055)
    s.poly(INK, [(-0.84, 0.62), (-0.55, 0.64), (-0.52, 0.32), (-0.84, 0.3)])
    s.text(PALE, -0.69, 0.475, 0.17, "04", over=(INK,))
    s.poly(INK, [(-0.94, 0.85), (-0.88, 0.85), (-0.6, 0.7), (-0.6, 0.64), (-0.66, 0.64), (-0.94, 0.79)])
    beast(s, -0.46, 0.925, 0.17, BOAR, c=INK)
    s.poly(TEAM, [(0.72, 1.15), (0.84, 1.15), (0.98, 0.88), (0.86, 0.88)])
    s.poly(TEAM, [(-0.8, 0.3), (0.4, 0.33), (0.4, 0.29), (-0.8, 0.26)])
    s.poly(TEAM, [(-0.62, 0.9), (-0.58, 0.9), (-0.58, 0.68), (-0.62, 0.68)])
    s.text(MARK, -0.8, 0.86, 0.034, "危険", KANJI)
    s.text(MARK, 0.16, 0.79, 0.034, "注意", KANJI)
    s.line([(-1.08, 0.98), (-1.04, 0.6)])


def make(name, draw):
    sheet = Image.new("RGBA", (W, H * 2))
    for i, side in enumerate((1, -1)):
        s = Side(side)
        panel_lines(s)
        draw(s)
        half = Image.merge("RGBA", [c.resize((W, H), Image.LANCZOS) for c in s.ch])
        sheet.paste(half, (0, i * H))
    sheet.save(f"{sys.argv[1]}/side_{name}.png")


LION = lion()
for name, draw in (("leao", leao), ("estrela", estrela), ("javali", javali)):
    make(name, draw)


class Top(Side):
    """A moto vista de cima: desenha em metros (x, z), a frente no alto. 0,7 m por 3 m."""

    def __init__(self):
        super().__init__(1)
        self.ch = [Image.new("L", (TW * SS, TH * SS), 0) for _ in range(4)]
        self.d = [ImageDraw.Draw(c) for c in self.ch]

    def at(self, x, z):
        return (x / 0.7 + 0.5) * TW * SS, (z + 1.7) / 3.0 * TH * SS

    def both(self, c, pts, over=()):
        for m in (1, -1):
            self.poly(c, [(x * m, z) for x, z in pts], over)

    def word(self, c, x, z, size, text, font=BOLD, over=()):
        f = ImageFont.truetype(font, int(size / 3.0 * TH * SS * 1.35))
        u, v = self.at(x, z)
        for k in over:
            self.d[k].text((u, v), text, font=f, fill=0, anchor="mm")
        self.d[c].text((u, v), text, font=f, fill=255, anchor="mm")

    def mark(self, im, z, size, c=MARK, over=()):
        h = int(size / 3.0 * TH * SS)
        w = int(size / 0.7 * TW * SS * im.width / im.height)
        u, v = self.at(0, z)
        for k in over:
            self.ch[k].paste(0, (int(u - w / 2), int(v - h / 2)), im.resize((w, h)))
        self.ch[c].paste(255, (int(u - w / 2), int(v - h / 2)), im.resize((w, h)))


TW, TH = 256, 1024


def star_mask():
    from math import cos, sin, pi
    im = Image.new("L", (400, 400), 0)
    ImageDraw.Draw(im).polygon([(200 + cos(-pi / 2 + pi * i / 5) * (195 if i % 2 == 0 else 80), 200 + sin(-pi / 2 + pi * i / 5) * (195 if i % 2 == 0 else 80)) for i in range(10)], fill=255)
    return im


def top_leao(t):
    t.both(PALE, [(0.055, -1.45), (0.078, -1.45), (0.1, -0.42), (0.066, -0.42)])
    t.both(PALE, [(0.06, -0.12), (0.098, -0.12), (0.075, 0.1), (0.045, 0.1)])
    t.both(PALE, [(0.108, -0.98), (0.114, -0.98), (0.122, -0.42), (0.114, -0.42)])
    t.word(PALE, 0, -0.79, 0.075, "01")
    t.mark(LION, -0.445, 0.13)
    t.both(PALE, [(0.035, 0.86), (0.055, 0.86), (0.04, 1.22), (0.025, 1.22)])
    t.line([(-0.2, -0.6), (0.2, -0.6)], 0.004)


def top_estrela(t):
    t.poly(TEAM, [(0, -1.5), (0.16, -1.1), (0.1, -0.62), (0.13, -0.42), (-0.13, -0.42), (-0.1, -0.62), (-0.16, -1.1)])
    t.poly(PALE, [(0, -1.36), (0.05, -1.1), (0.03, -0.68), (-0.03, -0.68), (-0.05, -1.1)], over=(TEAM,))
    t.poly(TEAM, [(-0.1, -0.12), (0.1, -0.12), (0.03, 0.1), (-0.03, 0.1)])
    t.mark(star_mask(), -0.445, 0.1, over=(TEAM,))
    t.word(PALE, 0, -0.56, 0.06, "03", over=(TEAM,))
    t.both(TEAM, [(0.02, 0.86), (0.09, 0.86), (0.04, 1.22), (0.0, 1.22)])
    t.line([(-0.2, -0.6), (0.2, -0.6)], 0.004)


def top_javali(t):
    for k in range(4):
        z = -1.12 + 0.16 * k
        t.poly(TEAM, [(0, z), (0.17, z + 0.12), (0.17, z + 0.18), (0, z + 0.06), (-0.17, z + 0.18), (-0.17, z + 0.12)])
    im = Image.new("L", (400, 400), 0)
    for poly in BOAR:
        ImageDraw.Draw(im).polygon([(x * 400, y * 400) for x, y in poly], fill=255)
    t.mark(im, -0.42, 0.12, c=TEAM)
    t.poly(TEAM, [(-0.1, -0.12), (0.1, -0.12), (0.07, 0.02), (-0.07, 0.02)])
    t.word(PALE, 0, -0.06, 0.07, "04", over=(TEAM,))
    t.both(TEAM, [(0.02, 0.86), (0.08, 0.86), (0.05, 1.2), (0.01, 1.2)])


for name, draw in (("leao", top_leao), ("estrela", top_estrela), ("javali", top_javali)):
    t = Top()
    draw(t)
    Image.merge("RGBA", [c.resize((TW, TH), Image.LANCZOS) for c in t.ch]).save(f"{sys.argv[1]}/top_{name}.png")
