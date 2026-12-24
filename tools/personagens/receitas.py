"""Os personagens. Cada receita devolve (peças, ossos); osso = (nome, pai, matriz, ponta a, ponta b)."""
import numpy as np
from sdf import *
from forja import Part
from corpo import *
import mao


def bone(name, parent, a, b, fr=None):
    m = np.eye(4)
    m[:3, 3] = a
    if fr is not None:
        m = fr.mat()
    return (name, parent, m, np.asarray(a, float), np.asarray(b, float))


def grip(c, across, back, r):
    x = norm(across)
    y = norm(back - x * (back @ x))
    z = np.cross(x, y)
    return Frame(c + y * (0.0125 + r) + z * 0.058, x, y, z)


# O corpo de quem é visto de fora: curvado sobre o tanque, mão direita no guidão, esquerda na lança
# (LanceState.HAND). As mesmas medidas estão em rider_body.gd.
HAND_L, HAND_R = v(-0.5, 0.9, -0.46), v(0.31, 0.995, -0.565)


def seated(wide=1.0, lift=0.0):
    k = dict(pelvis=v(0, 0.985, 0.35), spine=v(0, 1.095, 0.262), chest=v(0, 1.24, 0.115), neck=v(0, 1.41, -0.075), head=v(0, 1.475, -0.137))
    k["sh_l"], k["sh_r"] = v(-0.2 * wide, 1.362, -0.075), v(0.2 * wide, 1.362, -0.075)
    k["hip_l"], k["hip_r"] = v(-0.095, 0.968, 0.335), v(0.095, 0.968, 0.335)
    k["ank_l"], k["ank_r"] = v(-0.215, 0.5, 0.17), v(0.215, 0.5, 0.17)
    # A lança parada (LanceState): eixo -Z girado; o punho fica atrás e acima da empunhadura.
    lance = np.array([[0.918, 0.1615, 0.3622], [0.0, 0.9133, -0.4073], [-0.3966, 0.3739, 0.8384]])
    k["hl"] = grip(HAND_L, lance @ v(0, 0, -1), lance @ v(-0.35, 1.0, 0.0), 0.042)
    k["hr"] = grip(HAND_R, v(0.12, -0.012, 0.04), v(0, 0.85, 0.5), 0.021)
    k["elb_l"] = ik(k["sh_l"], k["hl"].o, 0.31, 0.29, v(-0.8, -0.45, 0.35))
    k["elb_r"] = ik(k["sh_r"], k["hr"].o, 0.31, 0.29, v(0.75, -0.6, 0.25))
    k["knee_l"] = ik(k["hip_l"], k["ank_l"], 0.45, 0.44, v(-0.4, 0.25, -1))
    k["knee_r"] = ik(k["hip_r"], k["ank_r"], 0.45, 0.44, v(0.4, 0.25, -1))
    return k


def limb(a, b, bend):
    """Referencial de osso igual a RiderRig.frame: -Z de a para b, Y para o lado da dobra."""
    z = norm(a - b)
    y = norm(bend - z * (bend @ z))
    return Frame(a, np.cross(y, z), y, z)


def seated_bones(k):
    def two(up, lo, parent, s, e, w):
        ax = norm(w - s)
        bend = norm((e - s) - ax * ((e - s) @ ax))
        return [bone(up, parent, s, e, limb(s, e, bend)), bone(lo, up, e, w, limb(e, w, bend))]
    b = [bone("pelvis", None, k["pelvis"], k["spine"]), bone("spine", "pelvis", k["spine"], k["chest"]), bone("chest", "spine", k["chest"], k["neck"]),
         bone("neck", "chest", k["neck"], k["head"]), bone("head", "neck", k["head"], k["head"] + v(0, 0.2, 0))]
    b += [bone("pauldron_l", "chest", k["sh_l"], k["sh_l"] + v(-0.1, 0, 0)), bone("pauldron_r", "chest", k["sh_r"], k["sh_r"] + v(0.1, 0, 0))]
    for s in "lr":
        b += two("arm_" + s, "fore_" + s, "chest", k["sh_" + s], k["elb_" + s], k["h" + s].o)
        b.append(bone("hand_" + s, "fore_" + s, k["h" + s].o, k["h" + s].out([0, 0, -0.09]), k["h" + s]))
    for s in "lr":
        b += two("thigh_" + s, "shin_" + s, "pelvis", k["hip_" + s], k["knee_" + s], k["ank_" + s])
        b.append(bone("foot_" + s, "shin_" + s, k["ank_" + s], k["ank_" + s] + toe_dir(s) * 0.2))
    return b


def toe_dir(s):
    return norm(v((-0.12 if s == "l" else 0.12), -0.12, -1))


def seated_torso(k, bulk=1.0, waist=1.0):
    c = lambda *a: [x * bulk for x in a]
    # Um arco só, da bacia à nuca: costas longas e retas, cintura fina, peito em V (ADR-110).
    return Torso([k["pelvis"] - v(0, 0.022, -0.016), v(0, 1.062, 0.29), v(0, 1.16, 0.2), v(0, 1.265, 0.09), v(0, 1.355, -0.012), v(0, 1.42, -0.088)],
                 [0.138 * bulk, 0.124 * waist, 0.142 * bulk, 0.176 * bulk, 0.158 * bulk, 0.075], [0.1 * bulk, 0.088 * waist, 0.1 * bulk, 0.114 * bulk, 0.1 * bulk, 0.066], k["sh_l"], k["sh_r"])


def head_frame(k):
    return Frame(k["head"] + v(0, 0.118, -0.032), X, rot(X, -0.12) @ Y, rot(X, -0.12) @ Z)


def aoi_sleeve(P, n, u, L, x, y):
    """Manga da jaqueta: ombro na cor da equipe, resto claro, listras no punho."""
    t = u / L
    cuff = u > L * 0.985 - 0.045
    c = u - (L * 0.985 - 0.045)
    line = cuff & ((np.abs(c - 0.014) < 0.005) | (np.abs(c - 0.031) < 0.005))
    team = (t < 0.36 + 0.05 * np.sin(np.arctan2(y, x))) | (cuff & ~line)
    edge = np.abs(t - 0.36 - 0.05 * np.sin(np.arctan2(y, x)) - 0.018) < 0.007
    return {"team": team * 1.0, "pale": (~team & ~edge) * 1.0, "gold": edge * 1.0}


def rider():
    """Os rivais e os outros jogadores, pela prancha da Aoi (Legado/aoi.webp)."""
    k = seated()
    to = seated_torso(k)
    tr = ["pelvis", "spine", "chest"]
    L = [-1, 1]
    arm = lambda s: norm(k["elb_" + s] - k["sh_" + s])
    P = [
        jacket("jacket", to, tr, tris=3400, density=1.1),
        neck("neck", k["neck"] - v(0, 0.02, 0), k["head"] + v(0, 0.02, -0.01), ["chest", "neck", "head"]),
        collar("collar", v(0, 1.427, -0.086), norm(v(0, 0.86, -0.42)), norm(v(0, -0.42, -0.86)), "chest", r=0.088, h=0.09, density=1.1, tris=1100),
        belt("belt", to, "pelvis", at=0.062),
        pants("pants", to, [k["hip_l"], k["hip_r"]], [k["knee_l"], k["knee_r"]], [k["ank_l"] + norm(k["knee_l"] - k["ank_l"]) * 0.18, k["ank_r"] + norm(k["knee_r"] - k["ank_r"]) * 0.18],
              ["pelvis", "thigh_l", "shin_l", "thigh_r", "shin_r"], tris=4400, density=0.85),
        sleeve("sleeve_r", k["sh_r"], k["elb_r"], k["hr"].o + k["hr"].dir([0, 0, 0.035]), ["arm_r", "fore_r"], paint=aoi_sleeve, density=1.1),
        sleeve("sleeve_l", k["sh_l"], k["elb_l"], k["hl"].o, ["arm_l", "fore_l"], r=(0.066, 0.052, 0.05, 0.046, 0.036), amp=0.005, tris=800, density=0.5, cuff=False),
        hand("hand_r", k["hr"], -1, [0.9] * 4, 0.8, False, ["hand_r"], tris=1300, density=1.2, fine=0.8),
        hand("hand_l", k["hl"], 1, [0.95] * 4, 0.9, True, ["hand_l"], tris=1900, density=1.2, fine=0.8),
        rerebrace("rerebrace_l", k["sh_l"], k["elb_l"], "arm_l", tris=900),
        couter("couter_l", k["sh_l"], k["elb_l"], k["hl"].o, "fore_l", v(-1, 0.1, -0.4), tris=1500),
        vambrace("vambrace_l", k["elb_l"], k["hl"].o, "fore_l", v(-0.4, 1, -0.2), tris=1000),
        helmet("helmet", head_frame(k), "head", tris=3000, density=1.5),
        cuirass("cuirass", to, tr, plate=3, tris=2400, density=1.15, grow=0.018),
        pauldron("pauldron_l", k["sh_l"], arm("l"), norm(v(-1, 0.16, -0.1)), "pauldron_l", plate=2, emblem="teams", tris=2300, density=1.2),
        pauldron("pauldron_r", k["sh_r"], arm("r"), norm(v(1, 0.12, -0.1)), "pauldron_r", plate=1, r=(0.088, 0.084, 0.098), collar=0, n=2, emblem="teams", tris=1300),
    ]
    for s, sg in zip("lr", L):
        P.append(boot("boot_" + s, k["knee_" + s], k["ank_" + s], k["ank_" + s] + toe_dir(s), ["shin_" + s, "foot_" + s], tris=2200, side=sg))
    return P, seated_bones(k)


def ariete():
    """Chefe do ferro: armadura completa dos dois lados, manto de pele, elmo de carneiro."""
    k = seated(1.16)
    to = seated_torso(k, 1.17, 1.12)
    tr = ["pelvis", "spine", "chest"]
    arm = lambda s: norm(k["elb_" + s] - k["sh_" + s])
    f = head_frame(k)
    f.o = f.o + v(0, 0.02, -0.01)
    P = [
        jacket("jacket", to, tr, tris=2600, density=0.8, back="ram", paint=lambda m, P, n, u, x, y: m.update(team=0.0 * u, pale=0.0 * u, dark=1 - m["gold"], metal=0.0 * u)),
        neck("neck", k["neck"] - v(0, 0.02, 0), k["head"] + v(0, 0.02, -0.01), ["chest", "neck", "head"], r=0.075),
        fur("fur", to, "chest"),
        belt("belt", to, "pelvis", at=0.062, mask="x", w=0.026),
        pants("pants", to, [k["hip_l"], k["hip_r"]], [k["knee_l"], k["knee_r"]], [k["ank_l"] + norm(k["knee_l"] - k["ank_l"]) * 0.18, k["ank_r"] + norm(k["knee_r"] - k["ank_r"]) * 0.18],
              ["pelvis", "thigh_l", "shin_l", "thigh_r", "shin_r"], r=(0.106, 0.1, 0.084, 0.08, 0.08, 0.055), tris=2800, density=0.6),
        tassets("tassets", to, [k["hip_l"], k["hip_r"]], [k["knee_l"], k["knee_r"]], ["thigh_l", "thigh_r"]),
        ram_helm("helm", f, "head"),
        cuirass("cuirass", to, tr, plate=3, tris=2600, density=1.1, full=True, emblem="ram", slant=0.0, em=(0.0, 0.66, 0.15), rough=0.38, grow=0.03),
        pauldron("pauldron_l", k["sh_l"], arm("l"), norm(v(-1, 0.2, -0.1)), "pauldron_l", plate=2, r=(0.128, 0.12, 0.14), collar=0.1, emblem="ram", painted="pale", spikes=3, tris=2700),
        pauldron("pauldron_r", k["sh_r"], arm("r"), norm(v(1, 0.2, -0.1)), "pauldron_r", plate=1, r=(0.128, 0.12, 0.14), collar=0.1, emblem="ram", painted="pale", spikes=3, tris=2700),
    ]
    for s, sg in zip("lr", (-1, 1)):
        h = k["h" + s]
        P += [
            sleeve("sleeve_" + s, k["sh_" + s], k["elb_" + s], h.o, ["arm_" + s, "fore_" + s], r=(0.074, 0.06, 0.056, 0.052, 0.04), amp=0.006, tris=900, density=0.5, cuff=False, paint=lambda P, n, u, L, x, y: {"team": 0.0, "dark": 1.0}),
            hand("hand_" + s, h, -sg, [0.93] * 4, 0.85, True, ["hand_" + s], tris=1700, fine=0.8, accent=True),
            rerebrace("rerebrace_" + s, k["sh_" + s], k["elb_" + s], "arm_" + s, r=(0.074, 0.067), tris=800),
            couter("couter_" + s, k["sh_" + s], k["elb_" + s], h.o, "fore_" + s, v(sg, 0.1, -0.4), tris=1200, scale=1.14),
            vambrace("vambrace_" + s, k["elb_" + s], h.o, "fore_" + s, v(sg * 0.4, 1, -0.2), r=(0.068, 0.06, 0.047), tris=900),
            boot("boot_" + s, k["knee_" + s], k["ank_" + s], k["ank_" + s] + toe_dir(s), ["shin_" + s, "foot_" + s], tris=1500, density=0.7, side=sg, mask="x", accent="y"),
            greave("greave_" + s, k["knee_" + s], k["ank_" + s], "shin_" + s, norm(v(0.0, 0.35, -1)), tris=900),
        ]
    return P, seated_bones(k)


def rainha():
    """Chefe da realeza: silhueta fina, couraça de filigrana, gola alta e ombreiras em pétala."""
    k = seated(0.92)
    to = seated_torso(k, 0.92, 0.82)
    tr = ["pelvis", "spine", "chest"]
    arm = lambda s: norm(k["elb_" + s] - k["sh_" + s])

    def slim(P, n, u, L, x, y):
        a = np.arctan2(y, x)
        g_ = np.abs(np.sin(u * 34 + 1.2 * np.sin(a * 2))) < 0.07
        return {"team": (~g_) * 1.0, "gold": g_ * 1.0}

    def corset(m, P, n, u, x, y):
        a = np.abs(np.abs(x) - 0.05 - 0.02 * np.cos(u * 14)) < 0.004
        m["pale"] = 0 * u
        m["gold"] = np.maximum(m["gold"], a * 1.0)
        m["team"] = 1 - m["gold"]
    P = [
        jacket("jacket", to, tr, tris=2800, amp=0.005, grow=0.006, back="rose", hem=0.03, paint=corset),
        neck("neck", k["neck"] - v(0, 0.02, 0), k["head"] + v(0, 0.02, -0.01), ["chest", "neck", "head"], r=0.05),
        collar("collar", v(0, 1.415, -0.07), norm(v(0, 0.93, 0.12)), norm(v(0, 0.12, -0.93)), "chest", r=0.088, h=0.2, flare=0.95, gap=1.15, tris=1500, density=1.2, trim=True),
        belt("belt", to, "pelvis", at=0.06, mask="pale", w=0.014, pouches=False),
        pants("pants", to, [k["hip_l"], k["hip_r"]], [k["knee_l"], k["knee_r"]], [k["ank_l"] + norm(k["knee_l"] - k["ank_l"]) * 0.18, k["ank_r"] + norm(k["knee_r"] - k["ank_r"]) * 0.18],
              ["pelvis", "thigh_l", "shin_l", "thigh_r", "shin_r"], r=(0.094, 0.08, 0.062, 0.062, 0.055, 0.05), amp=0.006, tris=3000, density=0.8, stripe=True),
        helmet("helmet", head_frame(k), "head", scale=0.88, tris=3000, density=1.4, emblem="rose", stripes=False, jaw=0.8, fin=0.03),
        cuirass("cuirass", to, tr, plate=3, tris=2800, density=1.2, full=True, emblem="rose", slant=0.0, em=(0.0, 0.42, 0.1), grow=0.014, breast=0.06, n=6, lamp=False, rough=0.22, lo=0.26),
        pauldron("pauldron_l", k["sh_l"], arm("l"), norm(v(-1, 0.2, -0.1)), "pauldron_l", plate=2, r=(0.088, 0.086, 0.1), collar=0.15, emblem="rose", painted="pale", tris=2400),
        pauldron("pauldron_r", k["sh_r"], arm("r"), norm(v(1, 0.2, -0.1)), "pauldron_r", plate=1, r=(0.088, 0.086, 0.1), collar=0.15, emblem="rose", painted="pale", tris=2400),
    ]
    for s, sg in zip("lr", (-1, 1)):
        h = k["h" + s]
        P += [
            sleeve("sleeve_" + s, k["sh_" + s], k["elb_" + s], h.o, ["arm_" + s, "fore_" + s], r=(0.058, 0.048, 0.044, 0.042, 0.032), amp=0.004, tris=1200, density=0.9, cuff=False, paint=slim),
            hand("hand_" + s, h, -sg, [0.93] * 4, 0.85, True, ["hand_" + s], tris=1700, fine=0.8, accent=True),
            couter("couter_" + s, k["sh_" + s], k["elb_" + s], h.o, "fore_" + s, v(sg, 0.1, -0.4), tris=1200, scale=0.82),
            vambrace("vambrace_" + s, k["elb_" + s], h.o, "fore_" + s, v(sg * 0.4, 1, -0.2), r=(0.05, 0.044, 0.036), tris=900),
            boot("boot_" + s, k["knee_" + s], k["ank_" + s], k["ank_" + s] + toe_dir(s), ["shin_" + s, "foot_" + s], tris=1700, side=sg, accent="team"),
        ]
    return P, seated_bones(k)


def sahur():
    """Tung Tung Tung Sahur: um tronco com cara de gente, braços e pernas finos."""
    k = seated(1.0)
    lo, hi = v(0, 0.9, 0.31), v(0, 1.95, -0.02)
    T = Tube([lo, (lo + hi) / 2 + v(0, 0, 0.015), hi])
    R = T.prof([0.19, 0.215, 0.2])
    fc = T.frame(T.L * 0.7)
    F = Frame(fc.o, X, norm(hi - lo), np.cross(X, norm(hi - lo)))
    eyes = [F.out([s * 0.082, 0.045, -0.185]) for s in (-1, 1)]

    def grain(P):
        q = F.loc(P)
        a = np.arctan2(q[:, 0], q[:, 2])
        w = q[:, 1] * 9 + 2.2 * np.sin(a * 2 + 1) + 1.4 * wob(P, 11, 2.0)
        return crease(a * 21 + w * 1.6 + 2.5 * wob(P * [1, 0.25, 1], 26, 1.0), 1.4), a, q

    def shape(P):
        u, x, y = T.at(P)
        g_, a, q = grain(P)
        d = ell(x, y, R(u), R(u)) + 0.004 * g_ + 0.004 * wob(P, 13, 3.0)
        # Casca rachada em baixo e topo serrado.
        d = d - 0.006 * crease(a * 13 + 2 * wob(P, 20, 5.0), 3.0) * step(0.2, 0.05, u)
        d = capped(d, u, 0, T.L, 0.012)
        ring = np.sqrt(x * x + y * y)
        d = d + 0.003 * (u > T.L - 0.01) * crease(ring * 210 + 2 * wob(P, 25, 1.0))
        X_, Y_, Z_ = q.T
        ax = np.abs(X_)
        # Órbitas, sobrancelhas, maçãs do rosto, nariz, boca com lábios e queixo.
        for s in (-1, 1):
            d = smax(d, 0.052 - np.linalg.norm((q - [s * 0.082, 0.045, -0.214]) * [0.8, 1, 1], axis=1), 0.03)
        brow = np.linalg.norm(np.stack([np.maximum(np.abs(ax - 0.085) - 0.04, 0), Y_ - 0.112 - 0.25 * (ax - 0.085), Z_ + 0.198 - 0.16 * ax * 0], 1), axis=1) - 0.019
        d = smin(d, brow, 0.016)
        nose = capsule(q, v(0, 0.06, -0.2), v(0, -0.028, -0.245), 0.014, 0.024)
        for s in (-1, 1):
            nose = smin(nose, np.linalg.norm(q - [s * 0.024, -0.034, -0.224], axis=1) - 0.0165, 0.012)
        d = smin(d, nose, 0.018)
        for s in (-1, 1):
            d = smax(d, 0.0075 - np.linalg.norm((q - [s * 0.0135, -0.05, -0.24]) * [1, 1, 0.6], axis=1), 0.004)
            d = smin(d, np.linalg.norm((q - [s * 0.105, -0.045, -0.155]) * [1, 1, 1], axis=1) - 0.048, 0.04)
        my = Y_ + 0.115 - 0.5 * ax * ax
        lipz = Z_ + 0.198 + 1.6 * ax * ax
        wide = step(0.088, 0.06, ax)
        up = np.sqrt((my - 0.0125) ** 2 + lipz ** 2) - 0.0155 * wide - 0.001
        dn = np.sqrt((my + 0.014) ** 2 + (lipz - 0.002) ** 2) - 0.0175 * wide - 0.001
        d = smin(d, np.maximum(np.minimum(up, dn), ax - 0.085), 0.01)
        d = d + 0.011 * bump(my, 0.0045) * step(0.092, 0.075, ax) * (Z_ < 0)
        d = smin(d, np.linalg.norm((q - [0, -0.178, -0.165]) * [0.7, 1, 1], axis=1) - 0.045, 0.035)
        ball = np.minimum(*[np.linalg.norm(P - e, axis=1) for e in eyes]) - 0.043
        lid = np.maximum(ball - 0.0058, -np.maximum(Y_ - 0.045 - 0.0225, -(Y_ - 0.045) - 0.027) - 0.0)
        d2 = smin(d, lid, 0.006)
        return np.minimum(d2, ball), ball < d2, brow < 0.002, np.abs(my) < 0.0042, q

    def wood(P, n):
        _, eye, brow, mouth, q = shape(P)
        g_ = grain(P)[0]
        u = T.at(P)[0]
        mouth = mouth & (np.abs(q[:, 0]) < 0.082) & (q[:, 2] < -0.12)
        r_ = np.min([np.sqrt((q[:, 0] - s * 0.079) ** 2 + (q[:, 1] - 0.043) ** 2) for s in (-1, 1)], 0)
        iris, pupil = eye & (r_ < 0.0205), eye & (r_ < 0.0115)
        spark = eye & (np.min([np.sqrt((q[:, 0] - s * 0.079 + 0.007) ** 2 + (q[:, 1] - 0.051) ** 2) for s in (-1, 1)], 0) < 0.0042)
        top = u > T.L - 0.012
        vein = np.clip(0.62 * (g_ < 0.45) + 0.2 * (np.abs(np.sin(u * 13)) < 0.05) + 0.5 * top, 0, 0.8)
        dark_ = ((brow | mouth) & ~eye) | (pupil & ~spark)
        w = ~eye & ~dark_
        return {"team": w * (1 - vein), "gold": w * vein + (iris & ~pupil) * 0.9, "dark": dark_ * 1.0, "pale": (eye & ~iris) | spark, "rough": np.where(eye, 0.16, 0.55), "cloth": 0.0}

    def stick(name, pts, r, bones, seed, tris=700):
        S_ = Tube(pts, side=v(0.3, 0.2, 1))
        rr = S_.prof(r)

        def sh(P):
            u, x, y = S_.at(P)
            a = np.arctan2(y, x)
            return capped(ell(x, y, rr(u), rr(u)) + 0.0035 * crease(a * 5 + u * 16 + 2 * wob(P, 22, seed), 1.4) - 0.005 * bump(np.mod(u + seed * 0.05, 0.19) - 0.095, 0.02), u, -0.02, S_.L + 0.01, 0.01), u, a

        def p_(P, n):
            _, u, a = sh(P)
            g_ = 0.6 * (crease(a * 5 + u * 16 + 2 * wob(P, 22, seed), 1.4) < 0.4)
            return {"team": 1 - g_, "gold": g_, "rough": 0.55}
        return Part(name, lambda P: sh(P)[0], p_, bones, bbox(*pts, pad=0.08), res=0.003, tris=tris, blend=0.05)
    P = [Part("log", lambda P: shape(P)[0], wood, ["pelvis", "spine", "chest", "neck", "head"], bbox(lo, hi, pad=0.31), res=0.004, tris=9000, density=1.2, blend=0.1)]
    for s, sg in zip("lr", (-1, 1)):
        h = k["h" + s]
        sh_ = k["sh_" + s] + v(-sg * 0.03, 0.0, 0.02)
        P.append(stick("arm_" + s, [sh_, (sh_ + k["elb_" + s]) / 2, k["elb_" + s], (k["elb_" + s] + h.o) / 2, h.o], [0.042, 0.034, 0.036, 0.031, 0.026], ["arm_" + s, "fore_" + s], 1.0 + sg))
        hd = hand("hand_" + s, h, -sg, [0.93] * 4, 0.85, False, ["hand_" + s], tris=1300, fine=0.8, bare=True)
        hd.paint = lambda P, n: {"team": 0.85, "gold": 0.15, "rough": 0.55}
        P.append(hd)
        kn, an = k["knee_" + s], k["ank_" + s]
        P.append(stick("leg_" + s, [k["hip_" + s], (k["hip_" + s] + kn) / 2, kn, (kn + an) / 2, an], [0.055, 0.047, 0.05, 0.042, 0.035], ["thigh_" + s, "shin_" + s], 3.0 + sg, 900))
        f = Frame.look(an, toe_dir(s), Y)

        def foot(P, f=f):
            q = f.loc(P)
            d = capsule(q, v(0, 0.0, 0.0), v(0, -0.045, 0.02), 0.038, 0.036)
            d = smin(d, capsule(q * [0.72, 1, 1], v(0, -0.05, 0.02), v(0, -0.062, -0.13), 0.033, 0.024), 0.03)
            for i in range(5):
                x = (-0.036 + 0.018 * i) * -sg
                r = 0.0155 if i == 0 else 0.0105
                d = smin(d, capsule(q, v(x, -0.066, -0.12), v(x * 1.15, -0.07, -0.168 + 0.007 * i), r), 0.006)
            return smax(d, -0.088 - q[:, 1], 0.008)
        P.append(Part("foot_" + s, foot, lambda P, n: {"team": 0.85, "gold": 0.15, "rough": 0.55}, ["foot_" + s], bbox(an, an + toe_dir(s) * 0.2, pad=0.11), res=0.003, tris=1100))
    return P, seated_bones(k)


# O corpo do jogador, visto de dentro (Legado/ren.webp). As medidas são as de rider_arms_model.gd.
def ren():
    sl, sr = v(-0.21, 1.2, 0.05), v(0.21, 1.19, 0.05)
    el, er = v(-0.414373, 1.033771, -0.148744), v(0.335437, 1.017191, -0.2016)
    hl = Frame(v(-0.45487, 0.96448, -0.448175), v(-0.362207, 0.407261, -0.838418), v(-0.150814, 0.862037, 0.483888), v(0.919816, 0.301713, -0.250815))
    hr = Frame(v(0.345855, 0.942988, -0.502408), v(0.975739, -0.081312, 0.203279), v(-0.055627, 0.805935, 0.589385), v(-0.211753, -0.586394, 0.781859))
    hipl, hipr = v(-0.14, 0.86, 0.3), v(0.14, 0.86, 0.3)
    knl, knr = v(-0.295896, 0.778248, -0.114141), v(0.295896, 0.778248, -0.114141)
    anl, anr = v(-0.27, 0.42, 0.14), v(0.27, 0.42, 0.14)
    C, TH = 0.5, 0.45  # dedos meio fechados: dobra bem para os dois lados
    pel = v(0, 0.86, 0.3)

    def two(up, lo, s, e, w):
        ax = norm(w - s)
        bend = norm((e - s) - ax * ((e - s) @ ax))
        return [bone(up, None, s, e, limb(s, e, bend)), bone(lo, up, e, w, limb(e, w, bend))]
    B = [bone("torso", None, pel, v(0, 1.2, 0.12))]
    B += two("arm_l", "fore_l", sl, el, hl.o) + two("arm_r", "fore_r", sr, er, hr.o)
    B += two("thigh_l", "shin_l", hipl, knl, anl) + two("thigh_r", "shin_r", hipr, knr, anr)
    fing = {}
    for s, f, sd in (("l", hl, 1), ("r", hr, -1)):
        B.append(bone("hand_" + s, None, f.o, f.out([0, 0, -0.085]), f))
        names = ["hand_" + s]
        if s == "r":  # dobra entre a mão e a manga (ADR-93)
            B.append(bone("wrist_r", None, f.o, f.out([0, 0, 0.09]), f))
            names.append("wrist_r")
        for i, row in enumerate(hand_joints(f, sd, [C] * 4, TH) if s == "l" else mao.joints(f, sd, C, TH)):
            for j, (g_, ln) in enumerate(row):
                nm = "f_%s_%d_%d" % (s, i, j)
                B.append(bone(nm, "hand_" + s if j == 0 else "f_%s_%d_%d" % (s, i, j - 1), g_.o, g_.out([0, 0, -ln]), g_))
                names.append(nm)
        fing[s] = names
    for s, sg in (("l", -1), ("r", 1)):
        B.append(bone("flap_" + s, "torso", v(sg * 0.17, 0.9, 0.16), v(sg * 0.2, 0.86, -0.12)))
    to = Torso([v(0, 0.84, 0.31), v(0, 0.95, 0.27), v(0, 1.07, 0.22), v(0, 1.18, 0.17), v(0, 1.26, 0.13)], [0.165, 0.155, 0.17, 0.19, 0.13], [0.125, 0.115, 0.12, 0.125, 0.09], sl + v(0.03, 0, 0.03), sr + v(-0.03, 0, 0.03))

    def coat(m, P, n, u, x, y):
        open_ = (y > 0) & (np.abs(x) < 0.105)
        edge = (y > 0) & (np.abs(np.abs(x) - 0.112) < 0.006)
        m["team"] = (~open_ & ~edge) * 1.0
        m["gold"] = edge * 1.0
        m["pale"] = 0 * u
        m["metal"] = 0 * u
        m["dark"] = open_ * 0.35

    def stripes(P, n, u, L, x, y):
        a = np.arctan2(y, x)
        cuff = u > L * 0.985 - 0.045
        w = np.abs(np.abs(x + 0.004) - 0.0)
        line = (y < 0) & ((np.abs(x - 0.007) < 0.0042) | (np.abs(x + 0.007) < 0.0042))
        pipe = np.abs(u - (L * 0.985 - 0.049)) < 0.004
        c = u - (L * 0.985 - 0.045)
        rib = cuff & (np.abs(np.mod(c, 0.018) - 0.009) < 0.0035)
        line = line | rib
        return {"team": (~line & ~pipe) * 1.0, "pale": line * 1.0, "gold": pipe * 1.0}

    def flap(name, sg):
        o = v(sg * 0.17, 0.9, 0.16)

        def sh(P):
            q = P - o
            z = -q[:, 2]
            sag = -0.02 - 0.12 * z + 0.012 * np.sin(q[:, 0] * 70 + z * 9) + 0.006 * wob(P, 30, 1.0) - 1.6 * np.maximum(np.abs(q[:, 0]) - 0.05, 0) ** 1.5 * 3
            d = np.abs(q[:, 1] - sag) * 0.8 - 0.0045
            e = np.maximum(np.maximum(-z - 0.03, z - 0.3), np.abs(q[:, 0] - sg * 0.035) - 0.085 - 0.06 * z)
            return smax(d, e, 0.004) - 0.0015 * bump(e + 0.005, 0.005), e, q

        def p_(P, n):
            _, e, q = sh(P)
            z = -q[:, 2]
            g_ = e > -0.007
            w = q[:, 0] * sg - 0.09 - 0.05 * z
            st = (np.abs(w) < 0.005) | (np.abs(w + 0.016) < 0.005)
            return {"cloth": 1.0, "rough": 0.85, "gold": g_ * 1.0, "pale": (st & ~g_) * 1.0, "team": (~st & ~g_) * 1.0}
        return Part(name, lambda P: sh(P)[0], p_, [name], bbox(o + v(0, -0.06, -0.14), pad=0.24), res=0.0045, tris=900, density=0.55)
    a_l = norm(el - sl)
    P = [
        sleeve("sleeve_r", sr, er, hr.o + hr.dir([0, 0, 0.03]), ["arm_r", "fore_r"], paint=stripes, r=(0.08, 0.07, 0.062, 0.058, 0.044), amp=0.019, tris=4200, density=1.9, res=0.0028),
        mao.human_hand("hand_r", hr, -1, C, TH, fing["r"]),
        sleeve("sleeve_l", sl, el, hl.o, ["arm_l", "fore_l"], r=(0.06, 0.055, 0.05, 0.044, 0.034), amp=0.005, tris=900, density=0.7, cuff=False),
        hand("hand_l", hl, 1, [C] * 4, TH, True, fing["l"], tris=8500, density=3.4, fine=1.15, flare=0.0075, bell_end=0.048),
        rerebrace("rerebrace_l", sl, el, "arm_l", tris=2000, density=1.8, res=0.0024),
        couter("couter_l", sl, el, hl.o, "fore_l", v(-1, 0.3, 0.1), tris=2400, density=1.9, res=0.0024, scale=0.92),
        vambrace("vambrace_l", el, hl.o, "fore_l", v(-0.2, 1, 0.1), tris=2600, density=2.4, res=0.0022),
        pauldron("pauldron_l", sl, a_l, norm(v(-1, 0.25, 0.0)), "arm_l", emblem="lion", collar=0, r=(0.088, 0.084, 0.095), tris=2600, density=1.6, res=0.0028),
        jacket("coat", to, ["torso"], tris=2200, density=0.8, back=None, hem=0.03, paint=coat, grow=0.014),
        cuirass("cuirass", to, ["torso"], tris=2600, density=1.0, emblem=None, lo=0.2, hi=0.9, grow=0.022),
        belt("belt", to, "torso", at=0.07, mask="x", tris=900, density=0.9, pouches=False),
        flap("flap_l", -1), flap("flap_r", 1),
        pants("pants", to, [hipl, hipr], [knl, knr], [anl + norm(knl - anl) * 0.18, anr + norm(knr - anr) * 0.18], ["torso", "thigh_l", "shin_l", "thigh_r", "shin_r"], tris=4200, density=0.6),
        boot("boot_l", knl, anl, anl + v(-0.03, -0.05, -0.2), ["shin_l"], tris=1300, density=0.5, side=-1, mask="x", accent="x"),
        boot("boot_r", knr, anr, anr + v(0.03, -0.05, -0.2), ["shin_r"], tris=1300, density=0.5, side=1, mask="x", accent="x"),
    ]
    return P, B


RECIPES = {"rider": rider, "ariete": ariete, "rainha": rainha, "sahur": sahur, "ren": ren}
