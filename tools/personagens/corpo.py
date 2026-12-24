"""Peças de corpo e armadura que as receitas montam. Cada função devolve Part."""
import numpy as np
from sdf import *
from forja import Part
from emblemas import decal

TEAMS = ["sun", "bolt", "moon", "flame"]


def bbox(*pts, pad=0.1):
    p = np.array(pts, float)
    return p.min(0) - pad, p.max(0) + pad


def ik(s, w, a, b, pole):
    to = w - s
    dist = min(np.linalg.norm(to), a + b - 0.001)
    ax = norm(to)
    al = (a * a - b * b + dist * dist) / (2 * dist)
    h = np.sqrt(max(a * a - al * al, 0))
    bend = norm(pole - ax * (pole @ ax))
    return s + ax * al + bend * h


# --- mão ------------------------------------------------------------------------------------------
LEN = [0.046, 0.05, 0.047, 0.037]
PHA = [1.0, 0.62, 0.46]
CURL = np.radians([85.0, 100.0, 72.0])


def hand_joints(f, side, curl, thumb):
    """Referenciais das juntas, iguais aos de rider_rig.gd. curl: 4 dedos."""
    out = []
    for i in range(4):
        q = f.mul([side * (0.031 - i * 0.0205), -0.001, -0.09], np.eye(3))
        row = []
        for k in range(3):
            q = q.mul([0, 0, 0], rot(X, -CURL[k] * curl[i]))
            row.append((q, LEN[i] * PHA[k]))
            q = q.mul([0, 0, -LEN[i] * PHA[k]], np.eye(3))
        out.append(row)
    q = f.mul([side * 0.043, -0.006, -0.022], rot(Y, side * 0.75) @ rot(-Z, side * 0.95))
    row = []
    for k, (ln, mx) in enumerate([(0.038, 40.0), (0.03, 65.0)]):
        q = q.mul([0, 0, 0], rot(X, -np.radians(mx) * thumb))
        row.append((q, ln))
        q = q.mul([0, 0, -ln], np.eye(3))
    out.append(row)
    return out


def hand(name, f, side, curl, thumb, armored, bones, fine=1.0, tris=3000, density=1.0, accent=False, bare=False, flare=0.02, bell_end=0.077):
    J = hand_joints(f, side, curl, thumb)
    rad = [[0.0102, 0.0096, 0.0088], [0.0104, 0.0098, 0.009], [0.0102, 0.0096, 0.0088], [0.0092, 0.0086, 0.008], [0.0118, 0.0108]]

    def glove(P):
        q = f.loc(P)
        d = box(q - [0, -0.002, -0.046], [0.0415, 0.0135, 0.046], 0.0125)
        d = smin(d, capsule(q, v(side * 0.022, -0.009, -0.006), v(side * 0.038, -0.01, -0.034), 0.0165, 0.013), 0.012)
        d = smin(d, capsule(q, v(-side * 0.024, -0.008, -0.006), v(-side * 0.028, -0.006, -0.05), 0.014, 0.011), 0.01)
        w = ell(q[:, 0], q[:, 1], 0.031, 0.0235)
        d = smin(d, capped(w, -q[:, 2], -0.055, 0.02, 0.01), 0.014)
        if armored:  # couro que enche o punho quando a mão dobra
            d = smin(d, np.linalg.norm(q - [0, 0, 0.008], axis=1) - 0.0335, 0.01)
        fs = []
        for i, row in enumerate(J):
            b = None
            for k, (g, ln) in enumerate(row):
                l = g.loc(P)
                r0 = rad[i][k]
                c = capsule(l, v(0, 0, 0), v(0, 0, -ln), r0, rad[i][min(k + 1, len(row) - 1)] * (0.97 if k == len(row) - 1 else 1))
                u = -l[:, 2]
                if not armored and not bare:  # costura no dorso e vincos nas juntas
                    c = c - 0.0011 * bump(l[:, 0], 0.0022) * (l[:, 1] > 0) * step(0, 0.006, u) * step(ln, ln - 0.005, u)
                    c = c + 0.0012 * bump(np.abs(u) - 0.004, 0.0016) * (l[:, 1] > 0)
                b = c if b is None else smin(b, c, 0.0035)
            fs.append(b)
        fd = np.minimum.reduce(fs)
        d = smin(d, fd, 0.0055)
        for i in range(4):  # nós dos dedos
            d = smin(d, np.linalg.norm(q - [side * (0.031 - i * 0.0205), 0.0035, -0.087], axis=1) - 0.0118, 0.006)
        if not armored and not bare:
            # Almofada dos nós, tira do pulso e costuras da palma.
            pad = box(q - [side * 0.0005, 0.0135, -0.066], [0.0335, 0.0042, 0.0165], 0.004)
            pad = pad + 0.001 * bump(np.abs(np.mod(q[:, 0] + 0.0615, 0.0205) - 0.01025), 0.0012)
            d = smin(d, pad, 0.0015)
            st = capped(ell(q[:, 0], q[:, 1], 0.0335, 0.0258), -q[:, 2], -0.02, 0.002, 0.002)
            d = smin(d, st, 0.0012)
            cuff = np.abs(ell(q[:, 0], q[:, 1], 0.036 + q[:, 2] * 0.12, 0.0285 + q[:, 2] * 0.12)) - 0.003
            d = np.minimum(d, capped(cuff, q[:, 2], 0.024, 0.056, 0.003))
            d = d + 0.0009 * wob(P, 150.0, 1.0) * step(0.0, 0.03, q[:, 2] + 0.05)
        return d

    def steel(P):
        q = f.loc(P)
        out = np.full(len(P), 1.0)
        for i, row in enumerate(J):
            for k, (g, ln) in enumerate(row):
                l = g.loc(P)
                u = -l[:, 2]
                r = rad[i][k] + 0.0026 + 0.0016 * step(ln * 0.3, ln, u)
                c = ell(l[:, 0], l[:, 1] * 1.0, r, r) - 0.0012 * bump(l[:, 0], 0.003)
                tip = ln * 0.98 - np.abs(l[:, 0]) * 0.55
                c = np.maximum.reduce([c, -(l[:, 1] - 0.0005 + 0.003 * step(0, ln, u)), -0.005 - u, u - tip - (0.006 if k == len(row) - 1 else 0)])
                out = np.minimum(out, c)
                cop = ellipsoid(l, v(0, rad[i][k] * 0.62, 0.0), v(0.0088, 0.0078, 0.0092))  # tampa da junta
                out = np.minimum(out, cop)
        # Dorso em lâminas e barra dos nós.
        u = -q[:, 2]
        top = box(q - [0, 0.0005, -0.047], [0.0455, 0.0175, 0.043], 0.013) - lames(u, [0.0, 0.026, 0.05, 0.074, 0.094], 0.0022, 0.0012) - 0.0014 * bump(q[:, 0], 0.006)
        top = np.maximum.reduce([top, -(q[:, 1] - 0.002), u - 0.0925])
        out = np.minimum(out, top)
        # Punho em sino.
        z = q[:, 2]
        R = 0.0365 + flare * step(0.004, bell_end, z) + 0.0025 * bump(z - bell_end + 0.005, 0.005)
        bell = np.abs(ell(q[:, 0], q[:, 1], R, R * 0.88)) - 0.0022
        rv, _ = rivets(np.arctan2(q[:, 1], q[:, 0]) * 0.05, z - bell_end + 0.017, 0.0225, 0.0036, 0.0024)
        ring = 0.0014 * bump(z - 0.03, 0.0035)
        out = np.minimum(out, capped(bell - rv - ring, z, -0.012, bell_end, 0.002))
        return out

    def sdf(P):
        return np.minimum(glove(P), steel(P)) if armored else glove(P)

    def paint(P, n):
        q = f.loc(P)
        if not armored:
            pad = (np.abs(q[:, 0]) < 0.034) & (np.abs(q[:, 2] + 0.066) < 0.017) & (q[:, 1] > 0.012)
            return {"rough": np.where(pad, 0.35, 0.52), "team": 0.0, "dark": 0.0}
        m = (steel(P) < glove(P) + 0.0004).astype(float)
        z = q[:, 2]
        rim = m * ((z > bell_end - 0.008) | ((-z > 0.083) & (q[:, 1] > 0.014)))
        return {"metal": m, "rough": np.where(m > 0.5, 0.3, 0.55), "gold": rim * (0.0 if not accent else 1.0)}

    pts = [f.o, f.out([0, 0, 0.08])] + [g.out([0, 0, -ln]) for r in J for g, ln in r]
    return Part(name, sdf, paint, bones, bbox(*pts, pad=0.05), res=0.002 / fine, tris=tris, density=density, blend=0.006)


# --- braços ---------------------------------------------------------------------------------------

# Dobras da manga (`drape`): um leque curto saindo da dobra do cotovelo, duas pregas de tensão compridas no
# braço, o pano repuxado na axila e uma sobra desigual em cima do punho. O avesso da dobra é phi = 0 (`IN`).
IN = 0.0
SLEEVE_MARKS = [
    (0.455, IN + 0.25, 0.085, 0.012, 0.040, 1.9, 1.0), (0.525, IN - 0.35, -0.060, 0.010, 0.030, 1.5, 0.85), (0.405, IN - 0.9, -0.110, 0.0, 0.028, 1.1, 0.5),
    (0.610, IN + 0.7, 0.120, -0.015, 0.045, 1.7, 0.7), (0.300, IN + 2.4, 0.150, 0.0, 0.050, 1.6, 0.42), (0.160, IN - 1.5, -0.090, 0.02, 0.045, 1.4, 0.55),
    (0.720, IN - 2.2, -0.120, 0.0, 0.050, 1.7, 0.45), (0.845, IN + 0.4, 0.030, 0.015, 0.032, 2.4, 0.95), (0.905, IN - 1.9, -0.045, 0.0, 0.024, 1.6, 0.6),
]


def sleeve(name, s, e, w, bones, paint=None, r=(0.074, 0.066, 0.063, 0.06, 0.045), amp=0.021, end=0.985, tris=2400, density=1.0, seed=0.0, side=1, cuff=True, res=0.0035):
    m1, m2 = s + (e - s) * 0.82, e + (w - e) * 0.18
    T = Tube([s, (s + e) / 2, m1, (m1 + m2 + e * 1.2) / 3.2, m2, (e + w) / 2, w], side=norm(np.cross(e - s, w - e) + v(0, 0, 1e-4)))
    R = T.prof([r[0], (r[0] + r[1]) / 2, r[1], r[2], r[2], r[3], r[4]])
    L = T.L
    mid = T.frame(L * 0.5)  # para que lado da volta fica a dobra do cotovelo
    inner = mid.loc(((s + w) / 2)[None, :])[0]
    PH = np.arctan2(inner[1], inner[0])

    def shape(P):
        u, x, y = T.at(P)
        phi = np.arctan2(y, x)
        rr = R(u)
        t = u / L
        f = amp * drape(t, phi - PH, P, SLEEVE_MARKS, seed=seed) * step(0.0, 0.1, t + 0.04)
        f = f + 0.004 * bump(t - 0.24, 0.16) - 0.003 * bump(t - 0.42, 0.08)  # músculo por baixo do pano
        d = ell(x, y, rr + f, rr * 0.94 + f)
        if cuff:  # punho canelado
            c = u - (L * end - 0.045)
            rib = 0.0012 * np.cos(phi * 34)
            d = np.where(c > 0, ell(x, y, 0.0425, 0.039) - rib - 0.004 * step(0.0, 0.008, c) * step(0.045, 0.036, c), d)
        d = d + groove(np.abs(y) + (x < 0) * 1.0, 0.0014, 0.0014)  # costura
        return capped(d, u, -0.03, L * end, 0.01), u, x, y

    def pt(P, n):
        d, u, x, y = shape(P)
        m = {"cloth": 1.0, "rough": 0.85, "team": 1.0}
        if paint:
            m.update(paint(P, n, u, L, x, y))
        return m

    return Part(name, lambda P: shape(P)[0], pt, bones, bbox(s, e, w, pad=0.11), res=res, tris=tris, density=density, blend=0.07)


def rerebrace(name, s, e, bone, r=(0.064, 0.058), n=3, tris=1200, density=1.0, side=None, res=0.003, trim=1.0):
    """Placas do braço."""
    T = Tube([s, (s + e) / 2, e], side=side if side is not None else Z)
    L = T.L
    R = T.prof([r[0], (r[0] + r[1]) / 2 + 0.002, r[1]])
    ed = np.linspace(L * 0.2, L * 0.93, n + 1)

    def shape(P):
        u, x, y = T.at(P)
        phi = np.arctan2(y, x)
        c = u - 0.012 * np.cos(phi) ** 2
        d = ell(x, y, R(u), R(u) * 0.95) - lames(c, ed, 0.0065, 0.003)
        on = np.zeros(len(P), bool)
        for b in ed[1:]:
            h, o = rivets(phi * 0.06, c - b + 0.015, 2 * np.pi * 0.06 / 10)
            d, on = d - h, on | o
        return capped(d, c, ed[0], ed[-1], 0.004), c, on

    def pt(P, n_):
        _, c, on = shape(P)
        lip = np.min([np.abs(c - b + 0.004) for b in ed[1:]], axis=0) < 0.0045
        return {"metal": 1.0, "rough": 0.3, "gold": np.maximum(on, lip * trim)}
    return Part(name, lambda P: shape(P)[0], pt, [bone], bbox(s, e, pad=0.09), res=res, tris=tris, density=density)


def couter(name, s, e, w, bone, out, r=0.066, tris=1300, density=1.0, res=0.003, trim=1.0, scale=1.0):
    """Cotoveleira: concha com vinco e uma asa em leque para fora."""
    back = norm(norm(e - s) + norm(e - w))  # para onde o cotovelo aponta
    ax = norm(w - s)
    f = Frame(e, norm(np.cross(ax, back)), back, 0 * X)
    f.B[:, 2] = np.cross(f.B[:, 0], f.B[:, 1])
    sg = np.sign(f.B[:, 0] @ out) or 1.0

    def shape(P):
        q = f.loc(P) / scale
        a, b, c = q[:, 0] * sg, q[:, 1], q[:, 2]
        k = np.arctan2(c, b)
        dome = ellipsoid(q, v(0, 0.004, 0), v(r, r * 1.02, r * 1.08))
        dome = dome - 0.004 * bump(np.abs(k) - 0.55, 0.12) - 0.004 * bump(a, 0.009) * (b > 0) - 0.003 * bump(np.abs(k) - 1.05, 0.08)
        dome = smax(dome, -b - 0.02, 0.006)
        # Asa: leque ondulado.
        rr = np.sqrt((b * 1.0 + 0.004) ** 2 + c * c)
        fan = np.arctan2(c, b)
        edge = 0.07 + 0.004 * np.cos(fan * 6)
        wing = np.abs(a - 0.058 - 0.35 * rr * rr / 0.09 * 0.2 - 0.0025 * np.cos(fan * 12)) - 0.0028
        wing = smax(wing, rr - edge, 0.003) - 0.0025 * bump(rr - edge + 0.004, 0.005)
        h = np.sqrt(b * b + c * c)
        boss = np.linalg.norm(q * [sg, 1, 1] - [0.066, 0, 0], axis=1) - 0.0125
        d = smin(np.minimum(dome, wing), boss, 0.004)
        return d * scale * 0.92, (rr > edge - 0.009) & (a > 0.045) | (boss < 0.002)

    def pt(P, n):
        return {"metal": 1.0, "rough": 0.28, "gold": shape(P)[1] * trim}
    return Part(name, lambda P: shape(P)[0], pt, [bone], bbox(e, pad=0.13 * scale), res=res, tris=tris, density=density)


def vambrace(name, e, w, bone, up, r=(0.058, 0.05, 0.041), tris=1500, density=1.0, res=0.003, trim=1.0, lamp=True):
    """Braçal: três lâminas compridas, espinha no dorso, tiras embaixo e a luz."""
    T = Tube([e, (e + w) / 2, w], side=norm(np.cross(w - e, up)))
    L = T.L
    R = T.prof(r)
    ed = [L * 0.17, L * 0.42, L * 0.66, L * 0.95]
    sg = np.sign(np.cross(T.T[0], T.X[0]) @ up)

    def shape(P):
        u, x, y = T.at(P)
        y = y * sg
        phi = np.arctan2(y, x)
        c = u + 0.016 * np.sin(phi) * (y > 0)
        d = ell(x, y, R(u), R(u) * 0.93) - lames(c, ed, 0.006, 0.003) - 0.0045 * bump(x, 0.011) * (y > 0)
        on = np.zeros(len(P), bool)
        for b in ed[1:]:
            h, o = rivets(phi * 0.05, c - b + 0.014, 2 * np.pi * 0.05 / 8)
            d, on = d - h, on | o
        strap = (y < -0.01) & (np.min([np.abs(u - L * k) for k in (0.36, 0.72)], axis=0) < 0.012)
        d = np.where(strap, d - 0.003, d)
        d = d + groove(np.abs(x) + (y > 0.0) - R(u) * 0.55, 0.0018, 0.003)
        lm = np.zeros(len(P), bool)
        if lamp:
            q = np.stack([x - 0.0, y - R(u) - 0.004, u - L * 0.54], 1)
            bx = box(q, [0.013, 0.008, 0.021], 0.003)
            d = np.minimum(d, bx)
            lm = (np.abs(x) < 0.0095) & (np.abs(u - L * 0.54) < 0.017) & (y > R(u) + 0.0015)
            d = np.where(lm, d + 0.0014, d)
        return capped(d, c, ed[0], ed[-1], 0.004), c, on, strap, lm

    def pt(P, n):
        _, c, on, strap, lm = shape(P)
        lip = np.min([np.abs(c - b + 0.004) for b in ed[1:]], axis=0) < 0.0045
        return {"metal": 1.0 * ~strap * ~lm, "rough": np.where(strap, 0.6, 0.3), "gold": np.maximum(on, lip * trim) * ~strap * ~lm, "glow": lm}
    return Part(name, lambda P: shape(P)[0], pt, [bone], bbox(e, w, pad=0.09), res=res, tris=tris, density=density)


def pauldron(name, c, arm, out, bone, plate=0, r=(0.1, 0.098, 0.112), collar=0.13, n=3, emblem=None, painted="team", tris=2600, density=1.0, spikes=0, res=0.0032, trim=1.0):
    """Ombreira: domo pintado, gola alta que sobe para o pescoço e lâminas descendo pelo braço.
    `c`: junta do ombro; `arm`: direção do braço; `out`: para fora."""
    up = norm(v(0, 1, 0) - out * out[1])
    f = Frame(c, out, up, np.cross(out, up))
    A = Tube([c, c + arm * 0.1, c + arm * 0.2], side=f.B[:, 2])

    def shape(P):
        q = f.loc(P)
        x, y, z = q.T
        dome = ellipsoid(q, v(0.012, 0.012, 0), v(*r))
        k = np.sqrt((x + 0.02) ** 2 + (z * 0.9) ** 2)
        rim = y + 0.012 + 0.1 * z * z / 0.01 * 0.1
        shell = smax(dome, -rim, 0.004) - 0.004 * bump(rim - 0.006, 0.007) * (np.abs(dome) < 0.012)
        inner = ellipsoid(q, v(0.012, 0.012, 0), v(*r) - 0.012)
        shell = smax(shell, -inner, 0.002)
        shell = smax(shell, -x - 0.085, 0.003)
        rh, on = rivets(np.arctan2(x, z) * 0.1, rim - 0.018, 0.026)
        shell = shell - rh * (dome > -0.004)
        shell = shell - 0.003 * bump(z, 0.006) * (y > 0.02)
        gold = (rim < 0.013) | (on & (dome > 0))
        # Gola: folha curva que sobe por dentro e abre para fora.
        dd = shell
        if collar > 0:
            h = y - 0.035
            xs = -0.07 - 0.02 * np.sin(np.clip(h / collar, 0, 1.1) * 2.6) + 0.085 * np.clip(h / collar, 0, 1.2) ** 3 + 0.75 * z * z
            top = collar * (0.62 + 0.38 * np.cos(np.clip(z * 11 + 0.35, -3, 3)))
            sh = np.abs(x - xs) * 0.8 - 0.0032
            sh = smax(sh, np.maximum(h - top, -h - 0.02), 0.003)
            sh = smax(sh, np.abs(z) - 0.088, 0.003)
            eb = np.maximum(h - top, np.abs(z) - 0.088)
            sh = sh - 0.0028 * bump(eb + 0.0045, 0.006)
            cg = (eb > -0.01) & (sh < dd + 0.002)
            gold = np.where(sh < dd, cg, gold)
            dd = smin(dd, sh, 0.006)
        # Lâminas de baixo, em volta do braço.
        lam = np.full(len(P), 1.0)
        for i in range(n):
            u, a, b = A.at(P)
            u0 = 0.03 + i * 0.034
            rr = 0.098 - i * 0.009 + 0.012 * (u - u0) / 0.05
            l = np.abs(ell(a, b, rr, rr * 0.94)) - 0.0026
            cu = u + 0.02 * (a / 0.09) ** 2
            l = smax(l, np.maximum(u0 - cu, cu - u0 - 0.05), 0.002)
            l = l - 0.0022 * bump(cu - u0 - 0.046, 0.005)
            side = (P - c) @ out
            l = smax(l, -side - 0.03, 0.003)
            hh, o2 = rivets(np.arctan2(b, a) * 0.09, cu - u0 - 0.034, 0.035)
            l = l - hh * (np.abs(l) < 0.004)
            g2 = (cu > u0 + 0.041) | o2
            gold = np.where(l < np.minimum(dd, lam), g2, gold)
            lam = np.minimum(lam, l)
        dome_on = shell < np.minimum(lam, dd + 0.004) - 0.0
        d = np.minimum(dd, lam)
        for i in range(spikes):
            a = (i - (spikes - 1) / 2) * 0.62
            base = f.out([0.012 + r[0] * 0.75 * np.cos(a) * 0.9, 0.012 + r[1] * 0.62, r[2] * np.sin(a) * 0.75])
            tip = base + f.dir([0.055, 0.085, 0.05 * np.sin(a)])
            sp = capsule(P, base, tip, 0.017, 0.0015)
            gold = np.where(sp < d, False, gold)
            d = smin(d, sp, 0.004)
        return d * 0.92, gold.astype(float), dome_on & (y > 0) & (dome > -0.004)

    def pt(P, n_):
        _, gold, dome = shape(P)
        body = dome * (1 - gold)
        m = {"metal": 1 - body * 0.85, "rough": np.where(body > 0.5, 0.3, 0.3), "gold": gold * trim, painted: body}
        fr = Frame.look(c + out * 0.1 + up * 0.05, -(out * 0.86 + up * 0.5), up)
        if emblem == "teams":
            for k, t in enumerate(TEAMS):
                m["e%d" % k] = decal(t, fr, 0.115, P, n_, 0.35) * body
        elif emblem:
            m["gold"] = np.maximum(m["gold"], decal(emblem, fr, 0.125, P, n_, 0.3) * body)
        return m

    return Part(name, lambda P: shape(P)[0], pt, [bone], bbox(c, c + arm * 0.13, c + up * (collar + 0.05), pad=0.135), res=res, tris=tris, plate=plate, density=density)


# --- tronco ---------------------------------------------------------------------------------------

class Torso:
    def __init__(self, pts, rx, ry, sh_l, sh_r):
        self.T = Tube(pts, side=X, n=40)
        self.rx, self.ry = self.T.prof(rx), self.T.prof(ry)
        self.sh = (sh_l, sh_r)

    def base(self, P, grow=0.0, p=2.3):
        u, x, y = self.T.at(P)
        a, b = self.rx(u) + grow, self.ry(u) + grow
        return ell(x, y, a, b, p), u, x, y

    def yoke(self, P, r):
        """Trapézio e ombros."""
        top = self.T.C[-6]
        return np.minimum(capsule(P, top, self.sh[0], r * 0.86, r), capsule(P, top, self.sh[1], r * 0.86, r))


JACKET_MARKS = [
    (0.22, 0.1, 0.05, 0.02, 0.040, 1.3, 0.7), (0.30, 0.5, 0.11, 0.0, 0.035, 1.2, 0.6), (0.24, 3.2, -0.06, 0.01, 0.045, 1.4, 0.7), (0.33, 2.7, -0.12, 0.0, 0.035, 1.1, 0.55),
    (0.19, -1.3, 0.03, 0.02, 0.035, 1.2, 0.45), (0.52, -0.5, 0.16, 0.0, 0.055, 1.1, 0.4), (0.55, -2.7, -0.15, 0.0, 0.055, 1.1, 0.4), (0.72, 0.4, 0.12, 0.0, 0.05, 1.0, 0.5), (0.70, 2.8, -0.14, 0.0, 0.05, 1.0, 0.5),
]


def jacket(name, to, bones, tris=4000, density=1.0, hem=0.05, amp=0.017, grow=0.012, back="teams", res=0.004, paint=None):
    L = to.T.L

    def shape(P):
        d, u, x, y = to.base(P, grow)
        phi = np.arctan2(y, x)
        t = u / L
        # O pano estica nas costas e só sobra na cintura, em dobras tortas que puxam para as laterais.
        f = amp * drape(t, phi, P, JACKET_MARKS, seed=2.0, f=12.0)
        d = d - f - 0.006 * bump(t - 0.2, 0.14)
        d = smin(d, to.yoke(P, 0.078) - f * 0.5, 0.05)
        # Barra canelada.
        c = u - hem
        d = np.where(c < 0.045, ell(x, y, to.rx(u) + 0.010, to.ry(u) + 0.010, 2.3) - 0.0013 * np.cos(phi * 70), d)
        # Fecho na frente, pala nas costas, costuras dos lados.
        fr = y > 0
        d = d - 0.0028 * bump(np.abs(x), 0.009) * fr + groove(np.abs(np.abs(x) - 0.011) + ~fr * 1.0, 0.0015, 0.002)
        d = d - 0.0012 * bump(x, 0.0035) * fr * (np.cos(u * 1100) > 0)
        d = d + groove(np.abs(u - L * 0.72 - 0.1 * np.abs(x)) + fr * 1.0, 0.002, 0.0022)
        d = d + groove(np.abs(np.abs(x) - 0.095) + fr * 1.0 + (t > 0.72) * 1.0, 0.002, 0.0022)
        d = d + groove(np.abs(y) + (t > 0.7) * 1.0, 0.002, 0.002)
        return capped(d, u, hem, L + 0.02, 0.012), u, x, y

    # Costas: plano do emblema.
    s = L * 0.7
    fb = to.T.frame(s)
    o = fb.o - fb.B[:, 1] * (to.ry(s) + 0.02)
    ups = norm(to.T.T[int(0.7 * 39)])
    back_f = Frame.look(o, fb.B[:, 1], ups)

    def pt(P, n):
        _, u, x, y = shape(P)
        m = {"cloth": 1.0, "rough": 0.85, "team": np.ones(len(P))}
        t = u / L
        rib = u < hem + 0.045
        pale = ((t > 0.72 + 0.1 * np.abs(x) / L) & (y < 0) & (np.abs(x) > 0.0)).astype(float) * 0
        stripe = (np.abs(np.abs(x) - 0.118) < 0.008) & (y < 0.02) & ~rib | (np.abs(np.abs(x) - 0.138) < 0.004) & (y < 0.02) & ~rib
        band = (np.abs(u - hem - 0.013) < 0.005) | (np.abs(u - hem - 0.031) < 0.005)
        m["pale"] = np.maximum(stripe, band).astype(float)
        zipm = (np.abs(x) < 0.0045) & (y > 0) & ~rib
        m["metal"] = zipm * 0.8
        m["gold"] = zipm * 0.7
        if back == "teams":
            for k, q in enumerate(TEAMS):
                m["e%d" % k] = decal(q, back_f, 0.2, P, n, 0.2)
        elif back:
            m["gold"] = np.maximum(m["gold"], decal(back, back_f, 0.21, P, n, 0.2))
        m["team"] = 1 - m["pale"]
        if paint:
            paint(m, P, n, u, x, y)
        return m

    lo, hi = bbox(*to.T.C, *to.sh, pad=0.2)
    return Part(name, lambda P: shape(P)[0], pt, bones, (lo, hi), res=res, tris=tris, density=density, blend=0.08)


def collar(name, base, up, fwd, bone, r=0.075, h=0.085, flare=0.42, gap=0.42, tris=900, density=1.0, mask="pale", thick=0.0035, res=0.003, trim=False):
    f = Frame(base, norm(np.cross(up, -fwd)), up, 0 * X)
    f.B[:, 2] = np.cross(f.B[:, 0], up)

    def shape(P):
        q = f.loc(P)
        a = np.arctan2(q[:, 0], -q[:, 2])  # 0 = frente
        y = q[:, 1]
        top = h * (0.72 + 0.28 * np.cos(a * 1.0)) + 0.012 * bump(np.abs(a) - gap - 0.1, 0.35)
        R = r + flare * np.clip(y, 0, 1) ** 1.25 * 1.4 + 0.0025 * np.sin(a * 5 + y * 40)
        rr = np.sqrt(q[:, 0] ** 2 + (q[:, 2] * 1.04) ** 2)
        d = np.abs(rr - R) * 0.86 - thick
        e = np.maximum.reduce([y - top, -y - 0.045, (gap - np.abs(a)) * R])
        d = smax(d, e, 0.004)
        d = d - 0.0016 * bump(e + 0.005, 0.0045) + groove(np.abs(e + 0.012), 0.0012, 0.0012)
        return d, e, rr - R

    def pt(P, n):
        _, e, s = shape(P)
        rim = (e > -0.0095).astype(float) * trim
        m = {"cloth": 1.0, "rough": 0.8, mask: 1 - rim, "gold": rim, "metal": rim}
        return m
    return Part(name, lambda P: shape(P)[0], pt, [bone], bbox(base, base + up * h, pad=0.14), res=res, tris=tris, density=density)


def cuirass(name, to, bones, plate=0, lo=0.24, hi=0.86, n=5, grow=0.024, emblem="teams", tris=3000, density=1.0, lamp=True, full=False, trim=1.0, res=0.0036, slant=0.16, em=(0.07, 0.52, 0.12), breast=0.0, rough=0.28):
    """Peitoral em lâminas curvas, alça no ombro esquerdo, fivelas nas costas."""
    L = to.T.L
    ed = np.r_[np.linspace(lo * L, 0.6 * L, n - 1), hi * L]

    def shape(P):
        d, u, x, y = to.base(P, grow, 2.35)
        a = to.rx(u) + grow
        w = x / a
        c = u - 0.05 * w * w + 0.018 * (1 - np.abs(w)) * (y > 0) + (slant * x * 0.35 if slant else 0)
        d = d - lames(-c, -ed[::-1], 0.0075, 0.0034) - 0.006 * bump(x, 0.02) * (y > 0)
        if breast:
            for s in (-1, 1):
                d = smin(d, np.linalg.norm(P - to.T.frame(L * 0.63).out([s * 0.068, to.ry(L * 0.63) - 0.012, 0]), axis=1) - breast, 0.02)
        on = np.zeros(len(P), bool)
        for b in ed[1:-1]:
            h, o = rivets(x, c - b - 0.016, 0.05)
            k = (np.abs(w) > 0.45) & (y > 0)
            d, on = d - h * k, on | (o & k)
        top = hi * L + slant * x - 0.9 * np.maximum(np.abs(x) - 0.12, 0) - 0.05 * bump(x, 0.075) * (y > 0)
        e = np.maximum(u - top, lo * L - c)
        front = -0.035 if not full else -9.0
        e = np.maximum(e, (front - y) + 0.0)
        # Furos dos braços.
        for s in to.sh:
            e = np.maximum(e, 0.082 - np.linalg.norm((P - s) * [0.55, 1, 1], axis=1))
        d = d - 0.0032 * bump(e + 0.006, 0.007)
        k = smax(np.abs(d + 0.006) - 0.006, e, 0.004)
        rim = e > -0.0115
        gold = (rim | on).astype(float)
        lm = np.zeros((len(P), 1), bool)
        leather = np.zeros(len(P), bool)
        # Tiras nas costas.
        if not full:
            for u0 in (0.3, 0.47):
                st, su, sx, sy = to.base(P, grow - 0.004, 2.3)
                st = smax(np.abs(st) - 0.0024, np.abs(u - u0 * L) - 0.014, 0.002)
                st = np.maximum(st, y - 0.0)
                bk = box(np.stack([x - 0.02, y + to.ry(u) + grow, u - u0 * L], 1), [0.016, 0.006, 0.019], 0.002)
                leather |= (st < k) & (st < bk)
                k = np.minimum(np.minimum(k, st), bk)
        glow = np.zeros(len(P), bool)
        if lamp:
            fr = to.T.frame(L * 0.74)
            q = fr.loc(P) - [-0.075, to.ry(L * 0.74) + grow + 0.004, 0]
            bx = box(q, [0.03, 0.011, 0.0115], 0.003)
            glow = (np.abs(q[:, 0]) < 0.025) & (np.abs(q[:, 2]) < 0.0072) & (q[:, 1] > 0.006) & (np.abs(np.mod(q[:, 0] + 0.025, 0.0167) - 0.0083) < 0.0068)
            bx = np.where(glow, bx + 0.002, bx)
            gold = np.where(bx < k, 0.0, gold)
            leather = leather & (k < bx)
            k = np.minimum(k, bx)
        return k, gold, leather, glow

    fc = to.T.frame(L * em[1])
    fe = Frame.look(fc.out([-em[0], to.ry(L * em[1]) + grow, 0]), -norm(fc.B[:, 1] - 0.35 * fc.B[:, 0]), norm(to.T.T[int(em[1] * 39)]))

    def pt(P, n_):
        _, gold, leather, glow = shape(P)
        on = ~leather & ~glow
        m = {"metal": on * 1.0, "rough": np.where(leather, 0.55, rough), "gold": gold * trim * on, "glow": glow}
        if emblem == "teams":
            for k, t in enumerate(TEAMS):
                m["e%d" % k] = decal(t, fe, em[2], P, n_, 0.2) * on
        elif emblem:
            m["gold"] = np.maximum(m["gold"], decal(emblem, fe, em[2], P, n_, 0.2) * on)
        return m
    lo_, hi_ = bbox(*to.T.C, pad=0.25)
    return Part(name, lambda P: shape(P)[0], pt, bones, (lo_, hi_), res=res, tris=tris, plate=plate, density=density, blend=0.06)


def belt(name, to, bone, at=0.05, w=0.02, mask="pale", tris=1100, density=1.0, pouches=True, res=0.003, grow=0.017):
    def shape(P):
        d, u, x, y = to.base(P, grow, 2.3)
        c = u - at
        b = smax(np.abs(d) - 0.0035, np.abs(c) - w, 0.002) - 0.001 * bump(np.abs(c) - w + 0.004, 0.003)
        a = np.arctan2(x, y)
        hole = np.sqrt((np.mod(x, 0.022) - 0.011) ** 2 + c ** 2)
        b = b + 0.002 * bump(hole, 0.0035) * (y > 0) * (np.abs(x) > 0.03) * (np.abs(x) < 0.12)
        q = np.stack([x, y - to.ry(u) - grow - 0.003, c], 1)
        bk = np.maximum(box(q, [0.03, 0.006, 0.026], 0.004), -box(q, [0.02, 0.02, 0.0155], 0.003))
        bk = np.minimum(bk, capsule(q, v(-0.021, 0.003, 0), v(0.026, 0.005, 0), 0.0028))
        met = bk < b
        d = np.minimum(b, bk)
        po = np.full(len(P), 1.0)
        if pouches:
            for k, ang in enumerate((1.9, 2.5, -1.9, -2.5)):
                R = 1 / np.sqrt((np.sin(ang) / (to.rx(at) + grow)) ** 2 + (np.cos(ang) / (to.ry(at) + grow)) ** 2)
                xx = (x * np.cos(ang) - y * np.sin(ang))
                yy = (x * np.sin(ang) + y * np.cos(ang)) - R - 0.014
                qq = np.stack([xx, yy, c + 0.006], 1)
                pb = box(qq, [0.026, 0.015, 0.032], 0.006)
                pb = pb - 0.002 * (qq[:, 2] > 0.006) + groove(np.abs(qq[:, 2] - 0.006), 0.0015, 0.0015)
                pb = np.minimum(pb, np.linalg.norm(qq - [0, 0.0175, -0.002], axis=1) - 0.004)
                po = np.minimum(po, pb)
        return np.minimum(d, po), met & (bk < po), po < d

    def pt(P, n):
        _, met, po = shape(P)
        return {"metal": met * 1.0, "gold": met * 1.0, mask: (~met & ~po) * 1.0, "rough": np.where(met, 0.3, 0.5)}
    c = to.T.frame(at).o
    return Part(name, lambda P: shape(P)[0], pt, [bone], bbox(c, pad=0.25), res=res, tris=tris, density=density)


# --- pernas ---------------------------------------------------------------------------------------

PANTS_MARKS = [
    (0.10, 1.2, 0.09, 0.0, 0.045, 1.5, 0.55), (0.20, -0.4, -0.12, 0.01, 0.050, 1.5, 0.5), (0.34, 2.6, 0.16, 0.0, 0.055, 1.4, 0.45),
    (0.455, -1.7, 0.05, 0.015, 0.035, 1.9, 0.8), (0.525, -1.2, -0.07, 0.01, 0.028, 1.6, 0.7), (0.60, -2.2, 0.12, 0.0, 0.040, 1.5, 0.6),
    (0.74, 0.9, -0.08, 0.0, 0.040, 1.8, 0.7), (0.83, -0.9, 0.05, 0.01, 0.034, 2.3, 1.0), (0.905, 2.2, -0.05, 0.0, 0.026, 2.0, 0.8),
]


def pants(name, to, hips, knees, tops, bones, r=(0.098, 0.092, 0.08, 0.083, 0.09, 0.052), tris=5000, density=1.0, amp=0.034, mask="dark", res=0.0045, stripe=False):
    """Calça bufante: pregas na cintura, dobras no joelho, pano sobrando em cima da bota."""
    Ts, Rs = [], []
    for h, k, t in zip(hips, knees, tops):
        a, b = h + (k - h) * 0.85, k + (t - k) * 0.17
        T = Tube([h, (h + k) / 2, a, (a + b + k * 1.6) / 3.6, b, k + (t - k) * 0.62, k + (t - k) * 0.86, t], side=X)
        Ts.append(T)
        Rs.append(T.prof([r[0], r[1], r[2] + 0.004, r[2], r[2], r[3], r[4], r[5]]))
    pelvis = to.T.frame(0.03).o

    def shape(P):
        out, uu, xx, wh = None, 0, 0, 0
        for i in (0, 1):
            u, x, y = Ts[i].at(P)
            phi = np.arctan2(y, x)
            t = u / Ts[i].L
            f = amp * drape(t, phi if i == 0 else np.pi - phi, P, PANTS_MARKS, seed=3.0 + i * 2.1, f=11.0)
            rr = Rs[i](u)
            d = capped(ell(x, y, rr + f, rr * 1.03 + f), u, -0.02, Ts[i].L, 0.02)
            if out is None:
                out, uu, xx = d, t, x
            else:
                wh = d < out
                uu, xx = np.where(wh, t, uu), np.where(wh, -x, xx)
                out = smin(out, d, 0.03)
        d0, u, x, y = to.base(P, 0.012, 2.3)
        phi = np.arctan2(y, x)
        d0 = capped(d0 - pleats(phi, u, P, 11, 0.007, 4.0) * step(0.1, 0.0, u), u, -0.06, 0.055, 0.03)
        return smin(out, d0, 0.045), uu, xx

    def pt(P, n):
        _, t, x = shape(P)
        m = {mask: 1.0, "cloth": 1.0, "rough": 0.88}
        if stripe:
            s = ((x < -0.055) & (np.abs(n[:, 0]) > 0.75)) * 1.0
            m = {mask: 1 - s, "team": s, "cloth": 1.0, "rough": 0.88}
        return m
    lo, hi = bbox(*hips, *knees, *tops, pelvis, pad=0.16)
    return Part(name, lambda P: shape(P)[0], pt, bones, (lo, hi), res=res, tris=tris, density=density, blend=0.09)


def boot(name, knee, ankle, toe, bones, tris=2600, density=1.0, mask="pale", accent="team", res=0.0034, armored=False, side=1):
    """Bota de cano alto: tiras, fivelas, canelas nervuradas e sola com cravos."""
    ax = norm(ankle - knee)
    top = ankle - ax * 0.225
    fwd = norm(toe - ankle)
    T = Tube([top, (top + ankle) / 2, ankle], side=X)
    R = T.prof([0.062, 0.056, 0.05])
    f = Frame.look(ankle, fwd, norm(-ax - fwd * (-ax @ fwd)))

    def shape(P):
        u, x, y = T.at(P)
        shaft = ell(x, y, R(u), R(u) * 1.05)
        shaft = shaft - 0.0045 * crease(u * 95 + 1.2 * np.sin(np.arctan2(y, x) * 2)) * bump(u - T.L * 0.86, 0.05)
        q = f.loc(P)
        a, b, c = q.T
        z = -c
        wide = 0.041 + 0.008 * step(-0.05, 0.12, z) - 0.02 * step(0.12, 0.2, z)
        foot = ell(a, b + 0.052 + 0.0 * z, wide, 0.047 - 0.018 * step(0.03, 0.17, z), 2.6)
        foot = capped(foot, z, -0.062, 0.185, 0.03)
        ank = np.linalg.norm(q - [0, -0.012, 0.004], axis=1) - 0.051
        d = smin(smin(capped(shaft, u, 0, T.L + 0.02, 0.006), foot, 0.03), ank, 0.02)
        toe_cap = np.maximum(foot - 0.0028, 0.118 - z)
        d = smin(d, toe_cap, 0.001)
        # Sola.
        so = capped(ell(a, b * 0 + 0.0001, wide + 0.006, 1.0), z, -0.07, 0.192, 0.018)
        lug = 0.004 * (np.cos(z * 260) > 0) * (b < -0.105)
        sole = np.maximum(so, np.abs(b + 0.1) - 0.0125 + lug)
        heel = np.maximum(np.maximum(so, np.abs(b + 0.106) - 0.02), z + 0.018)
        rub = np.minimum(sole, heel)
        # Canela: placa com nervuras.
        sh = np.maximum(np.abs(shaft - 0.004) - 0.0045, np.maximum(np.abs(x) - 0.033, np.maximum(0.02 - u, u - 0.165)))
        sh = np.maximum(sh, -y)
        ribs = (np.abs(u - 0.115) < 0.036) & (np.abs(x) < 0.02)
        sh = sh - 0.003 * ribs * (np.cos(u * 520) * 0.5 + 0.5)
        d2 = smin(d, sh, 0.002)
        st, bu = np.full(len(P), 1.0), np.full(len(P), 1.0)
        for u0 in (0.028, 0.183):
            st = np.minimum(st, smax(np.abs(shaft - 0.003) - 0.0035, np.abs(u - u0) - 0.013, 0.002))
            bu = np.minimum(bu, box(np.stack([x * side - R(u) - 0.006, y, u - u0], 1), [0.005, 0.014, 0.017], 0.002))
        z2 = z - 0.055
        st = np.minimum(st, np.maximum(np.abs(foot - 0.002) - 0.0035, np.maximum(np.abs(z2 + b * 0.3 + 0.01) - 0.013, -b - 0.09)))
        body = np.minimum(d2, st)
        k = np.minimum(np.minimum(body, rub), bu)
        kind = np.where(k == rub, 2, np.where(k == bu, 3, np.where(st < d2, 1, 0)))
        return k, kind, sh < d + 0.001, ribs, z > 0.118, u

    def pt(P, n):
        _, kind, plate, ribs, cap, u = shape(P)
        body = kind == 0
        acc = body & ((plate & ribs) | cap | ((u > 0.06) & (u < 0.155) & ~plate))
        m = {"rough": np.where(kind == 2, 0.8, 0.42), "metal": (kind == 3) * 1.0, "gold": (kind == 3) * 1.0}
        m[mask] = (body & ~acc) * 1.0
        m[accent] = np.maximum(m.get(accent, 0), acc * 1.0)
        return m
    return Part(name, lambda P: shape(P)[0], pt, bones, bbox(top, ankle, ankle + fwd * 0.2, pad=0.13), res=res, tris=tris, density=density, blend=0.03)


# --- cabeça ---------------------------------------------------------------------------------------

def helmet(name, f, bone, scale=0.93, tris=3200, density=1.4, emblem="teams", res=0.003, fin=0.0, stripes=True, jaw=1.0, crest=None):
    """Capacete fechado da prancha: casco, viseira escura, pivôs, respiros e faixas."""
    def shape(P):
        q = f.loc(P) / scale
        x, y, z = q.T
        sh = ellipsoid(q, v(0, 0.018, 0.012), v(0.128, 0.137, 0.156), 2.15)
        ch = ellipsoid(q, v(0, -0.088, -0.07), v(0.09, 0.062, 0.108), 2.7)
        ch = smin(ch, ellipsoid(q, v(0, -0.09, -0.142), v(0.05 * jaw, 0.034, 0.034), 2.4), 0.03)
        d = smin(sh, ch, 0.055)
        d = smin(d, ellipsoid(q, v(0, -0.05, 0.075), v(0.104, 0.085, 0.09), 2.3), 0.05)
        low = -0.142 + 0.25 * np.maximum(z, 0) * 0.55 + 0.03 * step(0.0, 0.12, z)
        # Abertura dos olhos em (ângulo, altura).
        a = np.arctan2(x, -z)
        ab = np.abs(a)
        up = 0.058 - 0.018 * (ab / 1.35) ** 2
        dn = -0.05 + 0.052 * (ab / 1.35) ** 2.2
        s = np.maximum(np.maximum(y - up, dn - y), (ab - 1.32) * 0.13)
        s = np.where((s > -0.02), s, s)
        port = s < 0
        rimw = bump(s - 0.003, 0.0035)
        d = d + 0.0062 * step(0.004, -0.001, s) - 0.0026 * bump(s - 0.0075, 0.005)
        glass = port
        d = np.where(port, d - 0.0045 * step(0.0, -0.007, s), d)
        d = d - 0.0022 * bump(y - (up - 0.006), 0.0016) * port  # canaleta de cima
        # Pivô da viseira.
        pv = np.sqrt((y - 0.012) ** 2 + (z + 0.012) ** 2)
        sidey = np.abs(x) > 0.09
        d = d - sidey * (0.007 * step(0.028, 0.024, pv) - 0.004 * step(0.016, 0.0135, pv) + 0.003 * step(0.006, 0.004, pv))
        piv = sidey & (pv < 0.026)
        # Respiros: queixeira, testa e nuca.
        sl = np.zeros(len(P))
        for k in range(3):
            yy = y + 0.083 + k * 0.0125
            sl = np.maximum(sl, step(0.0042, 0.0026, np.abs(yy + 0.12 * (np.abs(x) - 0.03))) * step(0.047, 0.043, np.abs(x)) * step(0.013, 0.016, np.abs(x)) * (z < -0.11))
        for sx in (-1, 1):
            q2 = np.stack([(x - sx * 0.052) * 1.0, z + 0.035 + 0.25 * np.abs(x)], 1)
            br = np.maximum(np.abs(q2[:, 0]) - 0.017, np.abs(q2[:, 1]) - 0.03)
            on = (y > 0.09)
            d = d - 0.006 * step(0.004, -0.004, br) * on * step(-0.09, 0.02, z + 0.045)
            sl = np.maximum(sl, on * step(0.0, -0.003, np.abs(q2[:, 0]) - 0.011) * step(0.0, -0.003, np.abs(q2[:, 1] + 0.02) - 0.004))
            q3 = np.stack([x - sx * 0.055, y - 0.03], 1)
            sl = np.maximum(sl, (z > 0.1) * step(0.0, -0.004, np.maximum(np.abs(q3[:, 0]) - 0.022, np.abs(np.mod(q3[:, 1] + 0.024, 0.016) - 0.008) - 0.004)) * (np.abs(q3[:, 1]) < 0.024))
        d = d + 0.0065 * sl
        # Vinco lateral e aerofólio curto atrás.
        d = d - 0.0035 * bump(y + 0.032 - 0.32 * (z - 0.02), 0.008) * step(0.0, 0.05, z) * sidey_soft(x)
        sp = np.maximum(np.abs(y - 0.075 + 0.35 * (z - 0.13)) - 0.0045, np.maximum(np.abs(x) - 0.072, np.abs(z - 0.135) - 0.03))
        d = smin(d, sp, 0.012)
        d = smax(d, low - y, 0.008)
        trim = y < low + 0.0115
        d = d - 0.002 * bump(y - low - 0.007, 0.006)
        if fin:
            fz = np.maximum(np.abs(x) - 0.006, np.maximum(np.abs(z - 0.02) - 0.13, np.sqrt((y - 0.02) ** 2 + (z * 0.85) ** 2) - 0.137 - fin * np.cos(np.clip((z - 0.03) * 9, -1.5, 1.5))))
            d = smin(d, fz, 0.01)
        return d * scale, dict(glass=glass & (s < -0.001), s=s, piv=piv, sl=sl > 0.4, trim=trim, q=q, a=a)

    def sidey_soft(x):
        return step(0.06, 0.1, np.abs(x))

    def pt(P, n):
        _, k = shape(P)
        x, y, z = k["q"].T
        glass, piv, sl, trim = k["glass"], k["piv"], k["sl"], k["trim"]
        shell = ~(glass | piv | sl | trim)
        rim = (k["s"] < 0.0045) & ~glass & ~piv
        shell &= ~rim
        team = np.zeros(len(P), bool)
        if stripes:
            # Faixas diagonais do lado (como na prancha) e topo na cor da equipe.
            w = z * 0.62 + y * 0.78 if True else 0
            side_ = np.abs(n @ f.B[:, 0]) > 0.35
            team = side_ & ((np.abs(y + 0.055 - 0.42 * z) < 0.02) | (np.abs(y + 0.098 - 0.42 * z) < 0.008)) & (z > -0.06)
            team |= (y > 0.03) & (np.abs(np.abs(x) - 0.052) < 0.021) & ~side_ & (z < 0.1)
            team |= (y > 0.112) & (z < -0.0) & (np.abs(x) > 0.02)
            team |= (y < -0.075) & (z < -0.05) & (np.abs(x) > 0.052)
        glow = (np.abs(k["s"] - 0.0055) < 0.0021) & (y > 0.02) & (np.abs(k["a"]) < 0.75)
        m = {"team": (shell & team) * 1.0, "pale": (shell & ~team) * 1.0, "gold": piv * 1.0, "metal": piv * 1.0 + glass * 0.35,
             "rough": np.where(glass, 0.06, np.where(piv, 0.3, np.where(shell, 0.2, 0.6))), "glow": glow, "dark": glass * 0.55}
        if emblem == "teams":
            fr = Frame.look(f.out([0, 0.07, 0.13]), f.dir([0, -0.35, -1.0]), f.B[:, 1])
            for i, t in enumerate(TEAMS):
                e = decal(t, fr, 0.125, P, n, 0.15)
                for sx in (-1, 1):
                    e = np.maximum(e, decal(t, Frame.look(f.out([sx * 0.13, 0.065, 0.035]), f.dir([-sx, -0.25, 0]), f.B[:, 1]), 0.085, P, n, 0.45))
                m["e%d" % i] = e * shell
        elif emblem:
            m["gold"] = np.maximum(m["gold"], shell * decal(emblem, Frame.look(f.out([0, 0.07, 0.13]), f.dir([0, -0.35, -1.0]), f.B[:, 1]), 0.12, P, n, 0.15))
        if fin:
            fn = (np.abs(x) < 0.0085) & (np.sqrt((y - 0.02) ** 2 + (z * 0.85) ** 2) > 0.142) & (y > 0.05)
            m["team"] = np.where(fn, 1.0, m["team"])
            m["pale"] = np.where(fn, 0.0, m["pale"])
        return m
    return Part(name, lambda P: shape(P)[0], pt, [bone], bbox(f.o, pad=0.215 + fin), res=res, tris=tris, density=density)


def ram_helm(name, f, bone, tris=5200, density=1.3, res=0.0034):
    """Elmo do Aríete: balde de ferro rebitado, cruz de bronze, fenda acesa e chifres enrolados."""
    horns = []
    for s in (-1, 1):
        t = np.linspace(0, 1, 15)
        a = t * 5.0
        r = 0.105 * (1 - 0.62 * t)
        horns.append(Tube(np.stack([s * (0.115 + 0.06 * np.sqrt(t) + 0.07 * t), 0.055 + r * np.cos(a) - 0.045 * t, 0.055 - r * np.sin(a) * -1.0 - 0.02], 1), side=X, n=70))
    hr = lambda T, u: 0.047 * (1 - np.clip(u / T.L, 0, 1)) ** 0.75 + 0.006

    def shape(P):
        q = f.loc(P)
        x, y, z = q.T
        R = 0.118 + 0.012 * step(0.12, -0.12, y)
        b = ell(x, z - 0.005, R, R * 1.14, 2.3) - 0.022 * bump(x, 0.05) * (z < 0)
        k = smax(b, np.abs(y - 0.005) - 0.145 + 0.35 * (x * x + z * z) * 2.0, 0.012)
        k = smin(k, ellipsoid(q, v(0, 0.12, 0.005), v(0.112, 0.062, 0.128)), 0.012)
        face = z < 0
        slit = np.maximum(np.abs(y - 0.03 - 0.12 * np.abs(x)) - 0.0105, np.maximum(np.abs(x) - 0.088, 0.013 - np.abs(x)))
        holes = np.sqrt((np.mod(x, 0.021) - 0.0105) ** 2 + (np.mod(y + 0.1, 0.021) - 0.0105) ** 2)
        hz = face & (y < -0.03) & (y > -0.105) & (np.abs(x) < 0.074) & (np.abs(x) > 0.012)
        cross = np.minimum(np.abs(x) - 0.011, np.maximum(np.abs(np.abs(y - 0.03 - 0.12 * np.abs(x)) - 0.018) - 0.0065, -z * 0 + (np.abs(x) - 0.12)))
        cross = np.where(face, cross, 1.0)
        band = np.minimum.reduce([np.abs(y + 0.128) - 0.011, np.abs(y - 0.095) - 0.009, cross])
        k = k - 0.0052 * step(0.0015, -0.0015, band)
        h1, o1 = rivets(np.arctan2(x, z) * 0.12, np.minimum(np.abs(y + 0.128), np.abs(y - 0.095)), 0.027)
        h2, o2 = rivets(y, x, 0.03)
        k = k - h1 - h2 * face
        k = np.where(face, k + 0.012 * step(0.0, -0.004, slit) + 0.007 * hz * step(0.0056, 0.0044, holes), k)
        hd, on = np.full(len(P), 1.0), None
        for T in horns:
            u, a, b_ = T.at(q)
            w = np.sqrt(a * a + b_ * b_) - hr(T, u) - 0.0045 * (crease(u * 210) - 0.6) * step(T.L, T.L * 0.8, u)
            hd = np.minimum(hd, capped(w, u, 0, T.L + 0.004, 0.004))
            ring = np.sqrt(a * a + b_ * b_) - hr(T, u) - 0.007
            ring = np.maximum(ring, np.abs(u - 0.028) - 0.011)
            k = np.minimum(k, ring)
            band = np.where(ring <= k, -1.0, band)
        return np.minimum(k, hd) * 0.92, (band < 0.001) | o1 | (o2 & face), hd < k, face & (slit < -0.001), hz & (holes < 0.005)

    def pt(P, n):
        _, gold, horn, slit, hole = shape(P)
        q = f.loc(P)
        iron = ~horn & ~slit
        return {"metal": iron * 1.0, "rough": np.where(horn, 0.5, 0.36), "gold": (gold & iron) * 1.0, "glow": slit | (hole & (np.abs(q[:, 0]) < 0.05)), "team": horn * 1.0}
    return Part(name, lambda P: shape(P)[0], pt, [bone], bbox(f.o, pad=0.33), res=res, tris=tris, density=density)


def fur(name, to, bone, tris=2600, density=0.9, res=0.0045, mask="dark"):
    """Manto de pele nos ombros."""
    top = to.T.frame(to.T.L * 0.93).o

    def sdf(P):
        d = np.minimum(capsule(P, top + v(0, 0.01, 0.02), to.sh[0] + v(0.02, 0.05, 0.02), 0.1, 0.082), capsule(P, top + v(0, 0.01, 0.02), to.sh[1] + v(-0.02, 0.05, 0.02), 0.1, 0.082))
        d = smin(d, np.linalg.norm((P - top - v(0, -0.06, 0.09)) * [0.7, 1, 1], axis=1) - 0.115, 0.06)
        a = np.arctan2(P[:, 0] - top[0], P[:, 2] - top[2])
        tuft = crease(P[:, 0] * 120 + 14 * np.sin(P[:, 1] * 38 + a * 3) + 3 * wob(P, 60, 1.0), 1.2) * 0.65 + crease(P[:, 0] * 260 + P[:, 2] * 180 + 9 * np.sin(P[:, 1] * 70), 1.2) * 0.35
        lock = 0.5 + 0.5 * np.sin(P[:, 1] * 150 + 5 * wob(P, 30, 4.0) + a * 7)
        return (d - 0.017 * tuft * (0.35 + 0.65 * lock)) * 0.8

    def pt(P, n):
        w = 0.5 + 0.5 * wob(P, 45, 2.0)
        return {"cloth": 1.0, "rough": 0.95, mask: 0.72 + 0 * w, "gold": 0.28 * step(0.45, 0.9, w)}
    return Part(name, sdf, pt, [bone], bbox(top, *to.sh, pad=0.2), res=res, tris=tris, density=density)


def tassets(name, to, hips, knees, bones, tris=1500, density=0.9, res=0.0036):
    """Placas das coxas, penduradas no cinto."""
    def shape(P):
        out, gold = np.full(len(P), 1.0), np.zeros(len(P), bool)
        for h, kn in zip(hips, knees):
            T = Tube([h, (h + kn) / 2, kn], side=X)
            u, x, y = T.at(P)
            sg = np.sign(h[0])
            for i in range(3):
                u0 = 0.05 + 0.062 * i
                R = 0.125 - 0.004 * i + 0.1 * (u - u0)
                a = np.arctan2(y, x * sg)
                l = np.abs(ell(x, y, R, R)) - 0.003
                c = u + 0.02 * np.cos(a - 0.9) ** 2
                e = np.maximum(np.maximum(u0 - c, c - u0 - 0.082), (np.abs(a - 0.55) - 1.05) * 0.1)
                l = smax(l, e, 0.003) - 0.0025 * bump(e + 0.006, 0.006)
                gold = np.where(l < out, e > -0.011, gold)
                out = np.minimum(out, l)
        return out, gold

    def pt(P, n):
        g_ = shape(P)[1]
        return {"metal": 1.0, "rough": 0.36, "gold": g_ * 1.0}
    return Part(name, lambda P: shape(P)[0], pt, bones, bbox(*hips, *knees, pad=0.16), res=res, tris=tris, density=density)


def greave(name, knee, ankle, bone, fwd, tris=1000, density=1.0, res=0.0034):
    """Joelheira e caneleira."""
    T = Tube([knee, (knee + ankle) / 2, ankle], side=X)
    sg = np.sign(np.cross(T.T[0], T.X[0]) @ fwd)

    def shape(P):
        u, x, y = T.at(P)
        y = y * sg
        R = 0.098 - 0.028 * np.clip(u / T.L, 0, 1)
        d = np.abs(ell(x, y, R, R * 1.06) - 0.006 * bump(x, 0.016)) - 0.0034
        e = np.maximum(np.maximum(0.055 - u, u - T.L * 0.9), -y - 0.0 + 0.35 * np.abs(x) * 0)
        d = smax(d, e, 0.003) - 0.0028 * bump(e + 0.006, 0.006)
        q = P - (knee + fwd * 0.045)
        k = ellipsoid(P, knee + fwd * 0.05, v(0.082, 0.088, 0.07)) - 0.005 * bump(q[:, 0], 0.012) - 0.003 * bump(np.abs(q[:, 1]) - 0.045, 0.01)
        k = np.maximum(k, -(q @ fwd) - 0.005)
        g_ = np.where(k < d, np.abs(np.abs(q[:, 1]) - 0.045) < 0.006, e > -0.011)
        return np.minimum(d, k), g_

    def pt(P, n):
        return {"metal": 1.0, "rough": 0.34, "gold": shape(P)[1] * 1.0}
    return Part(name, lambda P: shape(P)[0], pt, [bone], bbox(knee, ankle, pad=0.15), res=res, tris=tris, density=density)


def neck(name, a, b, bones, r=0.062, tris=300):
    T = Tube([a, (a + b) / 2, b])

    def sdf(P):
        u, x, y = T.at(P)
        return capped(ell(x, y, r, r) + 0.003 * crease(u * 160 + np.arctan2(y, x)), u, 0, T.L)
    return Part(name, sdf, lambda P, n: {"cloth": 1.0, "rough": 0.8}, bones, bbox(a, b, pad=0.09), res=0.005, tris=tris, density=0.6, blend=0.04)
