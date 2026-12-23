"""Os emblemas das equipes como máscaras (0 a 1), 512 x 512."""
import os
from functools import lru_cache
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import map_coordinates

N = 1024
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")


def _done(im):
    return np.asarray(im.filter(ImageFilter.GaussianBlur(1.5)).resize((512, 512), Image.LANCZOS), float) / 255


@lru_cache(None)
def emblem(name):
    im = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(im)
    if name == "sun":  # Aoi: meio sol e raios
        cx, cy = N / 2, N * 0.78
        d.pieslice([cx - 190, cy - 190, cx + 190, cy + 190], 180, 360, fill=255)
        for k in range(11):
            a = np.pi * (k + 0.5) / 11
            for r0, r1, w0, w1 in [(240, 500, 0.045, 0.078)]:
                d.polygon([(cx - np.cos(a + s * w) * r, cy - np.sin(a + s * w) * r) for r, w, s in [(r0, w0, -1), (r1, w1, -1), (r1, w1, 1), (r0, w0, 1)]], fill=255)
    elif name == "bolt":
        d.polygon([(600, 40), (250, 560), (470, 560), (380, 985), (790, 400), (560, 400), (720, 40)], fill=255)
        d.polygon([(170, 120), (400, 120), (330, 230), (100, 230)], fill=255)
        d.polygon([(110, 270), (300, 270), (235, 370), (50, 370)], fill=255)
    elif name == "moon":
        d.ellipse([130, 110, 910, 890], fill=255)
        d.ellipse([330, 60, 990, 720], fill=0)
        for x, y, r in [(690, 330, 120), (850, 560, 60)]:
            p = []
            for k in range(8):
                q = r if k % 2 == 0 else r * 0.28
                p.append((x + q * np.sin(k * np.pi / 4), y - q * np.cos(k * np.pi / 4)))
            d.polygon(p, fill=255)
    elif name == "flame":
        t = np.linspace(0, 1, 60)
        for sx, h, cx, w in [(1, 940, 512, 330), (1, 560, 250, 170), (-1, 600, 780, 170)]:
            x = cx + sx * np.sin(t * 5.2) * 70 * t
            r = w * np.sin(np.pi * np.clip(t * 0.93 + 0.13, 0, 1)) ** 0.8 * (1 - t) ** 0.6
            y = 975 - t * h
            d.polygon([(a - b, c) for a, b, c in zip(x, r, y)] + [(a + b, c) for a, b, c in zip(x, r, y)][::-1], fill=255)
        d.ellipse([400, 640, 640, 900], fill=0)
        d.polygon([(420, 720), (540, 470), (620, 720)], fill=0)
    elif name == "lion":  # o leão da prancha da Ren
        src = np.asarray(Image.open(os.path.join(ROOT, "Legado", "ren.webp")).convert("RGB").crop((1340, 150, 1502, 350)), float)
        m = np.clip((src[..., 1] - 95) / 35, 0, 1)
        im = Image.fromarray((m * 255).astype(np.uint8)).resize((830, 1024), Image.LANCZOS).filter(ImageFilter.GaussianBlur(5)).point(lambda q: 255 if q > 128 else 0)
        out = Image.new("L", (N, N), 0)
        out.paste(im, (97, 0))
        im = out
        ImageDraw.floodfill(im, (97, 0), 0)
    elif name == "ram":  # Aríete: cabeça de carneiro
        t = np.linspace(0, 1, 90)
        for s in (-1, 1):
            a = t * 5.0
            r = 210 * (1 - t * 0.72)
            x, y = 512 + s * (240 + r * np.sin(a)), 400 - r * np.cos(a)
            for u, w, q in zip(x, y, 74 * (1 - t * 0.8)):
                d.ellipse([u - q, w - q, u + q, w + q], fill=255)
        d.polygon([(370, 220), (654, 220), (620, 600), (560, 900), (464, 900), (404, 600)], fill=255)
        for s in (-1, 1):
            d.polygon([(512 + s * 40, 430), (512 + s * 125, 370), (512 + s * 110, 450)], fill=0)
            d.ellipse([512 + s * 26 - 14, 790, 512 + s * 26 + 14, 840], fill=0)
    elif name == "rose":  # Rainha: rosa em pétalas
        for ring, (n, R, r) in enumerate([(7, 330, 150), (5, 185, 120), (1, 0, 90)]):
            for k in range(n):
                a = 2 * np.pi * (k + ring * 0.4) / n
                x, y = 512 + R * np.sin(a), 512 - R * np.cos(a)
                d.ellipse([x - r - 16, y - r - 16, x + r + 16, y + r + 16], fill=0)
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    return _done(im)


def decal(name, frame, size, P, n, facing=0.25):
    """Projeta o emblema no plano XY de `frame` (Z para fora), com `size` metros de lado."""
    q = frame.loc(P)
    on = (np.abs(q[:, 0]) < size / 2) & (np.abs(q[:, 1]) < size / 2) & (np.abs(q[:, 2]) < size * 0.6) & (n @ frame.B[:, 2] > facing)
    out = np.zeros(len(P))
    if on.any():
        im = emblem(name)
        u, w = (q[on, 0] / size + 0.5) * 511, (0.5 - q[on, 1] / size) * 511
        out[on] = map_coordinates(im, [w, u], order=1, mode="constant")
    return out
