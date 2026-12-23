"""Mão humana da Ren (ADR-93): luva de couro sem pontas; dos dedos para fora, pele de verdade.

Referencial da mão: origem no punho, -Z para os dedos, +Y o dorso; x cresce para o lado do polegar
(quem espelha é `side`). As juntas valem também em rider_arms_model.gd (classe Hand)."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from sdf import *
from forja import Part

# Nós dos dedos em arco, cada dedo do seu tamanho: indicador, médio, anelar, mínimo.
BASE = [v(0.0292, -0.0010, -0.0880), v(0.0095, 0.0014, -0.0920), v(-0.0103, 0.0004, -0.0880), v(-0.0284, -0.0034, -0.0795)]
PHAL = [(0.044, 0.026, 0.0225), (0.049, 0.0300, 0.0235), (0.046, 0.0280, 0.0230), (0.036, 0.0210, 0.0205)]
FAT = [1.0, 1.02, 0.97, 0.86]
ROLL = [0.07, 0.02, -0.03, -0.09]  # fechando, os dedos convergem
CURL = np.radians([85.0, 100.0, 72.0])
# Polegar: três juntas. Aberto, aponta para a frente e para o lado; fechado, abraça o cabo por trás.
CMC = v(0.0255, -0.0125, -0.0125)
THUMB = (0.042, 0.032, 0.0245)
OPEN = [(v(34, -13, -30), v(0.6, 0.8, 0.0)), (v(13, -8, -30), v(0.95, 0.1, 0.4)), (v(3, -5, -27), v(1.0, 0.0, 0.1))]
SHUT = [(v(24, -26, -17), v(0.75, 0.2, 0.75)), (v(-1, -25, -20), v(0.45, -0.6, 0.65)), (v(-9, -3, -25), v(0.25, -0.95, 0.0))]


def _basis(d, up, side):
    m = v(side, 1, 1)
    z = -norm(d * m)
    y = up * m
    y = norm(y - z * (y @ z))
    return np.stack([np.cross(y, z), y, z], 1)


def _quat(B):
    from scipy.spatial.transform import Rotation
    q = Rotation.from_matrix(B).as_quat()
    return q if q[3] >= 0 else -q


def thumb_quats(side):
    """Rotação de cada junta em relação à anterior, aberta e fechada: [(aberta, fechada)] * 3."""
    out = []
    for pose in (OPEN, SHUT):
        B = [np.eye(3)] + [_basis(d, u, side) for d, u in pose]
        out.append([_quat(B[k].T @ B[k + 1]) for k in range(3)])
    return list(zip(*out))


def joints(f, side, curl, thumb):
    from scipy.spatial.transform import Rotation, Slerp
    out = []
    for i in range(4):
        q = f.mul(BASE[i] * v(side, 1, 1), rot(-Z, -side * ROLL[i]))
        row = []
        for k in range(3):
            q = q.mul([0, 0, 0], rot(X, -CURL[k] * curl))
            row.append((q, PHAL[i][k]))
            q = q.mul([0, 0, -PHAL[i][k]], np.eye(3))
        out.append(row)
    q = f.mul(CMC * v(side, 1, 1), np.eye(3))
    row = []
    for k, (a, b) in enumerate(thumb_quats(side)):
        q = q.mul([0, 0, 0], Slerp([0, 1], Rotation.from_quat([a, b if a @ b >= 0 else -b]))(thumb).as_matrix())
        row.append((q, THUMB[k]))
        q = q.mul([0, 0, -THUMB[k]], np.eye(3))
    out.append(row)
    return out


def _bone(l, ln, us, rs, flat=1.05):
    """Falange: tubo de perfil variável com pontas redondas. Devolve (distância, u)."""
    u = -l[:, 2]
    t = np.clip(u, 0, ln)
    return np.sqrt(l[:, 0] ** 2 + (l[:, 1] * flat) ** 2 + (u - t) ** 2) - PchipInterpolator(us, rs)(t), u


def _round_rect(x, y, hx, hy, r):
    a, b = np.abs(x) - hx + r, np.abs(y) - hy + r
    return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0) - r


def human_hand(name, f, side, curl, thumb, bones, res=0.0015, tris=10000, density=3.6):
    J = joints(f, side, curl, thumb)
    HEM = [0.60, 0.58, 0.60, 0.62]  # onde a luva acaba, na primeira falange

    def digit(P, i):
        """Dedo i: (pele, luva) e, na ponta, a distância até a borda da unha."""
        row = J[i]
        th = i == 4
        s = 1.16 if th else FAT[i]
        skin_, glove, nail = None, None, np.full(len(P), 1.0)
        for k, (g, ln) in enumerate(row):
            l = g.loc(P)
            if th:
                prof = [([0, 0.5, 1], [0.0128, 0.0122, 0.0106]), ([0, 0.5, 1], [0.0100, 0.0086, 0.0086]), ([0, 0.45, 0.8, 1], [0.0084, 0.0088, 0.0076, 0.0060])][k]
            else:
                prof = [([0, 0.25, 0.6, 1], [0.0102, 0.0099, 0.0091, 0.0087]), ([0, 0.35, 1], [0.0087, 0.0084, 0.0076]), ([0, 0.4, 0.78, 1], [0.0076, 0.0077, 0.0070, 0.0054])][k]
            us, rs = np.array(prof[0]) * ln, np.array(prof[1]) * s
            c, u = _bone(l, ln, us, rs, 1.0 if th and k == 0 else 1.06)
            volar = step(0.001, -0.006, l[:, 1])
            dors = step(-0.001, 0.004, l[:, 1])
            on = step(-0.002, 0.002, u) * step(ln + 0.002, ln - 0.002, u)
            c = c - 0.0014 * s * bump(u - ln * 0.5, ln * 0.45) * volar  # almofada de cada falange
            last = k == len(row) - 1
            if k > 0:
                # Junta: osso largo por cima, rugas atravessadas; por baixo, o vinco.
                c = c - 0.0005 * bump(u, 0.008) * dors * (1.2 if k == len(row) - 2 else 0.5)
                arc = u + 26.0 * l[:, 0] ** 2
                w = 1.0 if k == len(row) - 2 else 0.6
                for o, a in ((-0.0036, 0.6), (-0.0016, 1.0), (0.0004, 0.9), (0.0024, 0.7)):
                    c = c + 0.00042 * w * a * bump(arc - o - 0.0003 * np.sin(l[:, 0] * 1900 + o * 9e3), 0.0007) * dors
                c = c + 0.0007 * bump(u - 0.0006, 0.0011) * volar
            if last:
                c = c - 0.0010 * s * bump(u - ln * 0.62, 0.010) * volar
                hw = (0.0072 if th else 0.0058) * s / (1.16 if th else 1)
                hl = 0.0066 if not th else 0.0074
                uc = ln + 0.0035 - hl
                nail = np.where(l[:, 1] > 0, _round_rect(l[:, 0], u - uc, hw, hl, hw * 0.75), 1.0)
                plate = np.sqrt((l[:, 0] * 0.92) ** 2 + (l[:, 1] + 0.0016) ** 2) - (rs[2] + 0.0013)  # curva própria, mais chata
                c = np.where(nail < 0, c + (np.clip(plate, -0.0008, 0.0008) - 0.0002) * 0.55, c)
                c = c + 0.0008 * bump(nail, 0.0009) - 0.0004 * bump(nail - 0.0014, 0.0013) * dors
            skin_ = c if skin_ is None else smin(skin_, c, 0.0030)
            if (not th and k == 0) or (th and k < 2):
                full = th and k == 0
                hem = np.full(len(P), -1.0) if full else u - ln * (0.42 if th else HEM[i])
                cut = c - 0.0015 - 0.0006 * bump(hem + 0.0016, 0.0016)  # bainha virada
                st = np.abs(np.mod(np.arctan2(l[:, 1], l[:, 0]) * 0.0095 / 0.0026, 1.0) - 0.5) * 0.0026
                cut = cut + 0.0005 * bump(hem + 0.0044, 0.0008) - 0.0007 * bump(np.hypot(st, hem + 0.0044), 0.0009)
                # Couro franzido onde o dedo dobra.
                cut = cut - 0.0006 * (crease(u * 620 + 2.0 * np.sin(l[:, 0] * 260 + i), 1.6) - 0.5) * bump(u - 0.004, 0.012) * (1 - dors * 0.4)
                cut = np.maximum(cut, hem)
                glove = cut if glove is None else smin(glove, cut, 0.004)
        return skin_, glove, nail

    def palm(q):
        x, y, z = q[:, 0] * side, q[:, 1], q[:, 2]
        m = np.stack([x, y, z], 1)
        d = box(m - [0.001, -0.0025, -0.046], [0.031, 0.0088, 0.038], 0.0088)
        for i in range(4):  # metacarpos
            a = v(BASE[i][0] * 0.62, -0.001, -0.010)
            d = smin(d, capsule(m, a, BASE[i] + v(0, -0.0012, 0.004), 0.0125, 0.0106 * (0.6 + 0.4 * FAT[i])), 0.008)
            d = smin(d, np.linalg.norm(m - BASE[i] - v(0, 0.0012, 0.0005), axis=1) - 0.0108 * FAT[i], 0.005)
        d = smin(d, ellipsoid(m, v(-0.0245, -0.0085, -0.034), v(0.0135, 0.0115, 0.031)), 0.010)  # borda de fora
        d = smin(d, ellipsoid(m, v(0.0190, -0.0105, -0.031), v(0.0150, 0.0120, 0.026)), 0.012)  # base do polegar
        w = ell(x, y + 0.001, 0.0272 + 0.03 * np.maximum(z, 0), 0.0198 + 0.03 * np.maximum(z, 0))
        d = smin(d, capped(w, -z, -0.085, 0.018, 0.008), 0.016)
        d = smin(d, np.linalg.norm(m - [-0.0225, 0.0095, 0.012], axis=1) - 0.0085, 0.010)  # osso do punho
        # Tendões, do punho a cada nó.
        for i in range(4):
            t = np.clip((-z - 0.004) / (-BASE[i][2] - 0.004), 0, 1)
            d = d - 0.0011 * bump(x - (0.004 + (BASE[i][0] - 0.004) * t), 0.0036) * step(0.002, 0.008, y) * bump(t - 0.62, 0.55)
        return d, x, y, z, m

    def layers(P):
        """(pele, luva, tira do punho, botão, unha, ponto espelhado)."""
        q = f.loc(P)
        d, x, y, z, m = palm(q)
        dg = [digit(P, i) for i in range(5)]
        fing = np.minimum.reduce([a for a, _, _ in dg[:4]])
        skin_ = smin(smin(d, fing, 0.0045), dg[4][0], 0.007)
        g = d - 0.0016
        for i in range(4):
            g = smin(g, dg[i][1], 0.0050)
        g = smin(g, dg[4][1], 0.016)  # a pele entre o polegar e o indicador
        up = step(0.0, 0.006, y)
        # Janela oval no dorso, com bainha e costura; por ela se vê a mão mexer.
        win = (np.sqrt(((x - 0.001) / 0.0165) ** 2 + ((z + 0.046) / 0.0135) ** 2) - 1) * 0.0145
        win = np.where(y > 0, win, 1.0)
        g = g - 0.0007 * bump(win - 0.0018, 0.0018) + 0.0005 * bump(win - 0.0046, 0.0008)
        # Costuras: do punho aos vãos dos dedos, e a de fora.
        for i in range(3):
            xe = (BASE[i][0] + BASE[i + 1][0]) / 2
            t = np.clip((-z - 0.060) / 0.03, 0, 1)
            g = g + 0.0008 * bump(x - xe * (0.93 + 0.07 * t), 0.0011) * up * step(0.061, 0.066, -z)
        # Protetor macio em cada nó, como na arte.
        for i in range(4):
            c = BASE[i] + v(0, 0.0108 * FAT[i], 0.0045)
            g = smin(g, ellipsoid(m, c, v(0.0082 * FAT[i], 0.0046, 0.0112)), 0.0012)
        # Palma: reforço costurado, linhas da mão marcadas no couro.
        pal = step(-0.004, -0.008, y)
        rf = _round_rect(x + 0.004, z + 0.062, 0.028, 0.016, 0.008)
        g = g - 0.0006 * step(0.0006, -0.0006, rf) * pal + 0.0004 * bump(rf + 0.0022, 0.0007) * pal
        g = g + 0.0009 * bump(np.hypot(x - 0.034, z + 0.004) - 0.034, 0.0013) * pal
        # Couro que franze no punho e no vão do polegar.
        g = g - 0.0011 * (crease(-z * 480 + 3.0 * np.sin(x * 60) + wob(P, 60.0, 2.0) * 1.5, 1.5) - 0.5) * bump(z - 0.001, 0.013)
        g = g + 0.0005 * wob(P, 210.0, 1.0)
        # Tira do punho: dá a volta e fecha no dorso com um botão.
        tilt = z - 0.0155 - 0.06 * x
        band = np.maximum(d - 0.0034, np.abs(tilt) - 0.0085)
        band = band + 0.0005 * bump(np.abs(tilt) - 0.0068, 0.0007)
        tab = _round_rect(x + 0.006, tilt, 0.0175, 0.0098, 0.0045)
        tab = np.where(y > 0, np.maximum(d - 0.0052, tab), 1.0) + 0.0005 * bump(np.where(y > 0, tab, 1.0) + 0.0018, 0.0007)
        snap = capsule(m, v(-0.016, 0.018, 0.0145), v(-0.016, 0.0218, 0.0145), 0.0034)
        end = z - 0.040
        g = np.maximum(np.maximum(g, -win), end)
        strap = smin(band, tab, 0.0006)
        return skin_, g, strap, snap, np.minimum.reduce([n for _, _, n in dg]), m

    def sdf_(P):
        a, g, st, sn, *_ = layers(P)
        return np.minimum.reduce([a, g, st, sn])

    def paint(P, n):
        a, g, st, sn, nail, m = layers(P)
        k = np.argmin(np.stack([a, g, st, sn]), 0)
        flesh = (k == 0) * 1.0
        # Rosado nas juntas, nas pontas e em volta da unha.
        blush = np.zeros(len(P))
        for i in range(5):
            for j, (fr, ln) in enumerate(J[i]):
                if j == 0:
                    continue
                blush = np.maximum(blush, 0.85 * np.exp(-(np.linalg.norm(P - fr.out([0, 0.005, 0]), axis=1) / 0.0085) ** 2))
                if j == len(J[i]) - 1:
                    blush = np.maximum(blush, np.exp(-(np.linalg.norm(P - fr.out([0, -0.002, -ln]), axis=1) / 0.0105) ** 2))
        u = (nail < -0.0002) * 1.0
        x, y, z = m.T
        tab = (k == 2) & (y > 0) & (np.abs(x + 0.006) < 0.018)
        return {
            "metal": np.where(flesh > 0, 1.0, (k == 3) * 1.0), "cloth": flesh,
            "team": np.where(flesh > 0, blush, tab * 1.0), "pale": flesh * u,
            "gold": (k == 3) * 1.0,
            "rough": np.where(flesh > 0, np.where(u > 0, 0.34, 0.6), np.where(k == 3, 0.3, 0.68)),
        }

    meta = [(bones[0], f.o, f.out(BASE[i] * v(side, 1, 1))) for i in range(4)] + [(bones[1], f.out([0, 0, 0.09]), f.o)]
    fing = [("f_%s_%d_%d" % (name[-1], i, j), g.o, g.out([0, 0, -ln])) for i, r in enumerate(J) for j, (g, ln) in enumerate(r)]
    pts = np.array([f.o, f.out([0, 0, 0.06])] + [b for _, _, b in fing])
    p = Part(name, sdf_, paint, bones, (pts.min(0) - 0.045, pts.max(0) + 0.045), res=res, tris=tris, density=density)
    p.segs, p.soft, p.whole = meta + fing, 9, True
    return p


if __name__ == "__main__":  # as constantes de rider_arms_model.gd
    for a, b in thumb_quats(-1):
        print("\t[Quaternion(%s), Quaternion(%s)]," % (", ".join("%.5f" % c for c in a), ", ".join("%.5f" % c for c in b)))
