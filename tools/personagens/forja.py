"""Do SDF ao modelo do jogo: malha fina -> malha leve -> UV -> texturas (normal, sombra, quinas, máscaras
de cor) -> .glb com esqueleto. Uma receita (ver receitas.py) é uma lista de Part e um esqueleto."""
import os
import time
from concurrent.futures import ProcessPoolExecutor
import numpy as np
import fast_simplification
import xatlas
from numba import njit, prange
from PIL import Image
from scipy.ndimage import distance_transform_edt, zoom
from skimage.measure import marching_cubes
import pygltflib as g


class Part:
    """`sdf(P)`; `paint(P, n)` -> máscaras; `bones`: ossos que a movem; `plate`: ordem em que cai com o
    dano (0 = não cai); `density`: texels por metro em relação às outras."""

    def __init__(self, name, sdf, paint, bones, box, res=0.004, tris=1500, plate=0, density=1.0, blend=0.03, inner=True):
        self.__dict__.update(locals())
        del self.__dict__["self"]


def grad(f, P, e=0.0008):
    k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], float)
    n = np.zeros_like(P)
    for d in k:
        n += d * f(P + d * e)[:, None]
    return n / (np.linalg.norm(n, axis=1)[:, None] + 1e-12)


def mesh_of(part):
    lo, hi = np.asarray(part.box[0], float), np.asarray(part.box[1], float)
    h = part.res
    n = np.ceil((hi - lo) / h).astype(int) + 1
    n = (n + 3) // 4 * 4 + 1
    ax = [lo[i] + np.arange(n[i]) * h for i in range(3)]
    ca = [a[::4] for a in ax]
    G = np.stack(np.meshgrid(*ca, indexing="ij"), -1).reshape(-1, 3)
    c = part.sdf(G).reshape([len(a) for a in ca])
    vol = zoom(c, [n[i] / c.shape[i] for i in range(3)], order=1, grid_mode=False).astype(np.float32)
    near = np.abs(vol) < h * 7 + 0.008
    idx = np.argwhere(near)
    pts = np.stack([ax[i][idx[:, i]] for i in range(3)], 1)
    vals = np.concatenate([part.sdf(q) for q in np.array_split(pts, max(1, len(pts) // 300000))])
    vol[near] = vals
    V, F, _, _ = marching_cubes(vol, 0.0, spacing=(h, h, h))
    V = V + lo
    # Vira as faces para fora.
    m = V[F].mean(1)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if np.sum(np.einsum("ij,ij->i", fn, grad(part.sdf, m[:4000]) if len(m) <= 4000 else 0 * fn)) < 0 or \
            np.einsum("ij,ij->i", fn[::7], grad(part.sdf, m[::7])).sum() < 0:
        F = F[:, ::-1]
    if len(F) > part.tris:
        V, F = fast_simplification.simplify(V.astype(np.float32), F.astype(np.int32), target_count=int(part.tris), agg=4)
        V = V.astype(float)
    d = part.sdf(V)
    V = V - grad(part.sdf, V) * np.clip(d, -0.002, 0.002)[:, None]
    return V, F


def _mesh_job(a):
    recipe, name = a
    import receitas
    t = time.time()
    parts = receitas.RECIPES[recipe]()[0]
    out = mesh_of(next(p for p in parts if p.name == name))
    return name, out, time.time() - t


def union(parts, P):
    d = np.full(len(P), 1e3)
    for p in parts:
        lo, hi = np.asarray(p.box[0]) - 0.05, np.asarray(p.box[1]) + 0.05
        on = np.all((P > lo) & (P < hi), axis=1)
        if on.any():
            d[on] = np.minimum(d[on], p.sdf(P[on]))
    return d


def soft_skin(part, V, F, bones):
    """Pele macia: cada vértice segue o osso mais perto e os pesos se espalham pela malha, sem dobra dura."""
    names = [b[0] for b in bones]
    D = []
    for _, a, b in part.segs:
        ab = b - a
        t = np.clip((V - a) @ ab / (ab @ ab), 0, 1)
        D.append(np.linalg.norm(V - a - t[:, None] * ab, axis=1))
    own = np.array([names.index(s[0]) for s in part.segs])[np.argmin(D, 0)]
    W = np.zeros((len(V), len(bones)))
    W[np.arange(len(V)), own] = 1
    E = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0)
    deg = np.bincount(E.reshape(-1), minlength=len(V))[:, None] + 1e-9
    for _ in range(part.soft):
        S = np.zeros_like(W)
        np.add.at(S, E[:, 0], W[E[:, 1]])
        np.add.at(S, E[:, 1], W[E[:, 0]])
        W = 0.5 * W + 0.5 * S / deg
    J = np.argsort(-W, 1)[:, :4]
    W = np.take_along_axis(W, J, 1)
    return J.astype(np.uint16), (W / W.sum(1)[:, None]).astype(np.float32)


def skin(part, V, bones):
    """Osso mais perto e, junto da junta, meio a meio com o vizinho."""
    names = [b[0] for b in bones]
    own = [names.index(b) for b in part.bones]
    J = np.zeros((len(V), 4), np.uint16)
    W = np.zeros((len(V), 4), np.float32)
    if len(own) == 1:
        J[:, 0] = own[0]
        W[:, 0] = 1
        return J, W
    D, T, L = [], [], []
    for i in own:
        a, b = bones[i][3], bones[i][4]
        ab = b - a
        t = (V - a) @ ab / (ab @ ab)
        D.append(np.linalg.norm(V - a - np.clip(t, 0, 1)[:, None] * ab, axis=1))
        T.append(t * np.linalg.norm(ab))
        L.append(np.linalg.norm(ab))
    D = np.array(D)
    k = D.argmin(0)
    r = np.arange(len(V))
    T = np.array(T)[k, r]
    ln = np.array(L)[k]
    J[:, 0] = np.array(own)[k]
    par = np.array([names.index(bones[i][1]) if bones[i][1] in part.bones else -1 for i in own])[k]
    child = np.array([next((j for j in own if bones[j][1] == names[i]), -1) for i in own])[k]
    bl = part.blend
    s = lambda x: 0.5 * (1 - np.clip(x / bl, 0, 1)) ** 2
    wp = np.where(par >= 0, s(T), 0)
    wc = np.where(child >= 0, s(ln - T), 0)
    J[:, 1], J[:, 2] = np.maximum(par, 0), np.maximum(child, 0)
    W[:, 1], W[:, 2] = wp, wc
    W[:, 0] = 1 - wp - wc
    return J, W


@njit(cache=True)
def raster(uv, F, size, tri, bary):
    for f in range(F.shape[0]):
        a, b, c = uv[F[f, 0]], uv[F[f, 1]], uv[F[f, 2]]
        d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9:
            continue
        x0, x1 = int(max(0, min(a[0], b[0], c[0]) - 1)), int(min(size - 1, max(a[0], b[0], c[0]) + 1))
        y0, y1 = int(max(0, min(a[1], b[1], c[1]) - 1)), int(min(size - 1, max(a[1], b[1], c[1]) + 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px, py = x + 0.5, y + 0.5
                w1 = ((px - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (py - a[1])) / d
                w2 = ((b[0] - a[0]) * (py - a[1]) - (px - a[0]) * (b[1] - a[1])) / d
                w0 = 1 - w1 - w2
                m = min(w0, w1, w2)
                if m > -0.02 and (tri[y, x] < 0 or m > bary[y, x, 3]):
                    tri[y, x] = f
                    bary[y, x, 0], bary[y, x, 1], bary[y, x, 2], bary[y, x, 3] = w0, w1, w2, m


def vertex_normals(V, F):
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    N = np.zeros_like(V)
    for i in range(3):
        np.add.at(N, F[:, i], fn)
    return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-15)


def _dirs(n=26):
    i = np.arange(n) + 0.5
    a, z = np.pi * (1 + 5 ** 0.5) * i, 1 - 2 * i / n
    return np.stack([np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z], 1)


GRID = 0.009


def grid_job(a):
    recipe, name, lo, n = a
    import receitas
    p = next(q for q in receitas.RECIPES[recipe]()[0] if q.name == name)
    i0 = np.maximum(np.floor((np.asarray(p.box[0]) - lo) / GRID).astype(int), 0)
    i1 = np.minimum(np.ceil((np.asarray(p.box[1]) - lo) / GRID).astype(int) + 1, n)
    ax = [lo[i] + np.arange(i0[i], i1[i]) * GRID for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
    return name, i0, i1, p.sdf(G).reshape(i1 - i0).astype(np.float32)


@njit(cache=True, parallel=True)
def escape(C, N, D, vol, lo, h):
    """Triângulos que alguém consegue ver: algum raio escapa das outras peças."""
    out = np.zeros(len(C), np.bool_)
    n = vol.shape
    for i in prange(len(C)):
        for d in D:
            if N[i, 0] * d[0] + N[i, 1] * d[1] + N[i, 2] * d[2] < 0.12:
                continue
            t = 0.0
            hit = False
            for _ in range(40):
                q0 = (C[i, 0] + N[i, 0] * 0.006 + d[0] * t - lo[0]) / h
                q1 = (C[i, 1] + N[i, 1] * 0.006 + d[1] * t - lo[1]) / h
                q2 = (C[i, 2] + N[i, 2] * 0.006 + d[2] * t - lo[2]) / h
                a, b, c = int(q0), int(q1), int(q2)
                if t > 0.4 or min(q0, q1, q2) < 0 or a >= n[0] - 1 or b >= n[1] - 1 or c >= n[2] - 1:
                    break
                x, y, z = q0 - a, q1 - b, q2 - c
                v = 0.0
                for k in range(8):
                    e, f, g_ = k & 1, k >> 1 & 1, k >> 2
                    v += vol[a + e, b + f, c + g_] * (x if e else 1 - x) * (y if f else 1 - y) * (z if g_ else 1 - z)
                if v < 0.001:
                    hit = True
                    break
                t += max(v, 0.004)
            if not hit:
                out[i] = True
                break
    return out


MASKS = ["team", "pale", "gold", "dark", "metal", "rough", "cloth", "glow", "e0", "e1", "e2", "e3"]


def paint_job(a):
    recipe, name, P, N0, texel = a
    import receitas
    parts = receitas.RECIPES[recipe]()[0]
    p = next(q for q in parts if q.name == name)
    for _ in range(3):
        n = grad(p.sdf, P)
        P = P - n * np.clip(p.sdf(P), -0.004, 0.004)[:, None]
    n = grad(p.sdf, P)
    bad = np.einsum("ij,ij->i", n, N0) < 0.05
    n[bad] = N0[bad]
    # Quinas e vales: quanto a superfície foge do plano a 3 mm dali.
    t1 = np.cross(n, np.where(np.abs(n[:, :1]) < 0.8, [[1.0, 0, 0]], [[0, 1.0, 0]]))
    t1 /= np.linalg.norm(t1, axis=1)[:, None] + 1e-9
    t2 = np.cross(n, t1)
    e = 0.003
    cur = sum(p.sdf(P + d * e) for d in (t1, -t1, t2, -t2)) / 4 / e
    edge = np.clip(0.5 + cur * 1.6, 0, 1)
    # Sombra: distância livre ao longo da normal, com todas as peças que ficam no lugar.
    solid = [q for q in parts if q.inner and (q.plate == 0 or p.plate > 0)] + ([p] if not p.inner else [])
    occ = np.zeros(len(P))
    w = 1.0
    for h in (0.006, 0.014, 0.03, 0.06, 0.11):
        occ += w * np.clip(h - union(solid, P + n * h), 0, h) / h
        w *= 0.72
    ao = np.clip(1 - occ * 0.42, 0, 1)
    M = 0  # quatro amostras por texel: borda de cor lisa
    for i, j in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        m = p.paint(P + (t1 * i + t2 * j) * texel * 0.3 / p.density, n)
        M = M + np.stack([np.clip(np.broadcast_to(np.asarray(m.get(k, 0.0), float), len(P)), 0, 1) for k in MASKS], 1) / 4
    M[:, [0, 1, 3]] *= np.clip(1 - M[:, 2:3], 0, 1)  # dourado cobre as outras cores
    return name, n, ao, edge, M


def forge(recipe, out_dir, size=1024, log=print):
    import receitas
    t0 = time.time()
    parts, bones = receitas.RECIPES[recipe]()
    with ProcessPoolExecutor(4) as pool:
        meshes = {n: m for n, m, dt in pool.map(_mesh_job, [(recipe, p.name) for p in parts])}
        log("malhas %.0fs" % (time.time() - t0))
        lo = np.min([p.box[0] for p in parts], 0)
        n = np.ceil((np.max([p.box[1] for p in parts], 0) - lo) / GRID).astype(int) + 1
        fixed, full = np.full(n, 0.05, np.float32), np.full(n, 0.05, np.float32)
        for name, i0, i1, d in pool.map(grid_job, [(recipe, p.name, lo, n) for p in parts]):
            sl = tuple(slice(x, y) for x, y in zip(i0, i1))
            full[sl] = np.minimum(full[sl], d)
            if next(p for p in parts if p.name == name).plate == 0:
                fixed[sl] = np.minimum(fixed[sl], d)
        seen = {}
        for p in parts:
            V, F = meshes[p.name]
            fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
            fn /= np.linalg.norm(fn, axis=1)[:, None] + 1e-15
            seen[p.name] = escape(V[F].mean(1), fn, _dirs(), full if p.plate else fixed, lo, GRID)
        log("visíveis %.0fs" % (time.time() - t0))
        Vs, Fs, Js, Ws, Is, off = [], [], [], [], [], 0
        for i, p in enumerate(parts):
            V, F = meshes[p.name]
            ok = seen[p.name] | hasattr(p, "whole")
            vis = np.zeros(len(V), bool)
            for _ in range(2):  # folga de dois triângulos em volta do que se vê
                vis[F[ok].reshape(-1)] = True
                ok = ok | vis[F].any(1)
            log("   %-14s %5d de %5d" % (p.name, ok.sum(), len(F)))
            F = F[ok]
            J, W = soft_skin(p, V, meshes[p.name][1], bones) if hasattr(p, "segs") else skin(p, V, bones)
            Vs.append(V); Fs.append(F + off); Js.append(J); Ws.append(W); Is.append(np.full(len(V), i))
            off += len(V)
        V, F, J, W, I = map(np.concatenate, (Vs, Fs, Js, Ws, Is))
        N = vertex_normals(V, F)
        dens = np.array([p.density for p in parts])[I]
        atlas = xatlas.Atlas()
        ch = xatlas.ChartOptions()
        ch.max_iterations = 2
        ch.normal_deviation_weight = 0.9
        ch.roundness_weight = 0.01
        ch.straightness_weight = 3.0
        ch.normal_seam_weight = 0.5
        ch.max_cost = 14.0
        pk = xatlas.PackOptions()
        pk.resolution = size
        pk.padding = 3
        pk.bruteForce = size <= 1024
        pk.bilinear = True
        for i in range(len(parts)):
            atlas.add_mesh((V * dens[:, None]).astype(np.float32), F[I[F[:, 0]] == i].astype(np.uint32), N.astype(np.float32))
        # Densidade que cabe numa folha só.
        area = np.linalg.norm(np.cross(*(((V * dens[:, None])[F[:, k]] - (V * dens[:, None])[F[:, 0]]) for k in (1, 2))), axis=1).sum() / 2
        fill = 0.7
        while True:
            pk.texels_per_unit = float(np.sqrt(size * size * fill / area))
            atlas.generate(ch, pk)
            if atlas.atlas_count <= 1 and max(atlas.width, atlas.height) <= size:
                break
            fill *= 0.93
        ms = [atlas[i] for i in range(len(parts))]
        vm = np.concatenate([m[0] for m in ms]).astype(int)
        o = np.cumsum([0] + [len(m[0]) for m in ms])
        F = np.concatenate([m[1].astype(int) + o[i] for i, m in enumerate(ms)])
        uv = np.concatenate([m[2] * [atlas.width, atlas.height] for m in ms])  # em texels
        V, N, J, W, I = V[vm], N[vm], J[vm], W[vm], I[vm]
        log("uv %.0fs, uso %.2f, %.2f mm/texel, %d tri, %d vert" % (time.time() - t0, fill, 1000 / pk.texels_per_unit, len(F), len(V)))
        # Tangente ao longo de +u.
        e1, e2 = V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]
        u1, u2 = uv[F[:, 1]] - uv[F[:, 0]], uv[F[:, 2]] - uv[F[:, 0]]
        r = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]
        r = np.where(np.abs(r) < 1e-9, 1e-9, r)
        ft = (e1 * u2[:, 1:] - e2 * u1[:, 1:]) / r[:, None]
        fb = (e2 * u1[:, :1] - e1 * u2[:, :1]) / r[:, None]
        T, B = np.zeros_like(V), np.zeros_like(V)
        for i in range(3):
            np.add.at(T, F[:, i], ft)
            np.add.at(B, F[:, i], fb)
        T -= N * np.einsum("ij,ij->i", T, N)[:, None]
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-12
        flat = np.linalg.norm(T, axis=1) < 0.5
        T[flat] = np.cross(N[flat], [0.3, 0.8, 0.52])
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-12
        sg = np.where(np.einsum("ij,ij->i", np.cross(N, T), B) < 0, -1.0, 1.0)
        # Texels.
        tri = np.full((size, size), -1, np.int64)
        bary = np.zeros((size, size, 4))
        raster(uv, F, size, tri, bary)
        yy, xx = np.nonzero(tri >= 0)
        f = F[tri[yy, xx]]
        bc = bary[yy, xx, :3][:, :, None]
        mix = lambda A: (A[f] * bc).sum(1)
        P, n0, t, s = mix(V), mix(N), mix(T), sg[f[:, 0]]
        n0 /= np.linalg.norm(n0, axis=1)[:, None] + 1e-12
        b = np.cross(n0, t) * s[:, None]
        own = I[f[:, 0]]
        jobs, where = [], []
        for i, p in enumerate(parts):
            for q in np.array_split(np.nonzero(own == i)[0], max(1, (own == i).sum() // 60000)):
                if len(q):
                    jobs.append((recipe, p.name, P[q], n0[q], 1 / pk.texels_per_unit))
                    where.append(q)
        nn, ao, ed, M = np.zeros_like(P), np.zeros(len(P)), np.zeros(len(P)), np.zeros((len(P), len(MASKS)))
        for q, (_, a, c, d, m) in zip(where, pool.map(paint_job, jobs)):
            nn[q], ao[q], ed[q], M[q] = a, c, d, m
    ts = np.stack([(nn * t).sum(1), (nn * b).sum(1)], 1)
    ts = np.clip(ts, -0.92, 0.92)
    maps = {"n": np.c_[ts * 0.5 + 0.5, ao, ed], "m": M[:, :4], "s": M[:, 4:8]}
    if M[:, 8:].max() > 0:
        maps["e"] = M[:, 8:]
    hole = np.ones((size, size), bool)
    hole[yy, xx] = False
    ix = distance_transform_edt(hole, return_distances=False, return_indices=True)
    os.makedirs(out_dir, exist_ok=True)
    for key, val in maps.items():
        im = np.zeros((size, size, val.shape[1]))
        im[yy, xx] = val
        im = im[ix[0], ix[1]]
        if key in "se":  # matéria e emblemas: metade do tamanho basta
            im = im.reshape(size // 2, 2, size // 2, 2, -1).mean((1, 3))
        if key != "n":  # alfa invertido: a importação apaga a cor de pixel com alfa 0
            im[..., 3] = 1 - im[..., 3]
        im = Image.fromarray((np.clip(im, 0, 1) * 255 + 0.5).astype(np.uint8))
        im.save(f"{out_dir}/{recipe}_{key}.png", optimize=True)
    plate = np.array([p.plate for p in parts])[I]
    write_glb(f"{out_dir}/{recipe}.glb", recipe, V, N, np.c_[T, sg], uv / size, F, J, W, plate, bones)
    log("%s pronto em %.0fs" % (recipe, time.time() - t0))


def write_glb(path, name, V, N, T, uv, F, J, W, plate, bones):
    """`bones`: (nome, pai, matriz 4x4 no espaço do modelo, ponta a, ponta b)."""
    blob, views, acc = b"", [], []

    def add(a, ctype, typ, target=None, mm=False):
        nonlocal blob
        raw = a.tobytes()
        views.append(g.BufferView(buffer=0, byteOffset=len(blob), byteLength=len(raw), target=target))
        blob += raw + b"\0" * (-len(raw) % 4)
        k = dict(min=a.min(0).tolist(), max=a.max(0).tolist()) if mm else {}
        acc.append(g.Accessor(bufferView=len(views) - 1, componentType=ctype, count=len(a) if typ != "SCALAR" else a.size, type=typ, **k))
        return len(acc) - 1

    col = np.zeros((len(V), 4), np.uint8)
    col[:, 0] = plate * 25
    col[:, 3] = 255
    at = g.Attributes(POSITION=add(V.astype("<f4"), 5126, "VEC3", 34962, True), NORMAL=add(N.astype("<f4"), 5126, "VEC3", 34962),
                      TANGENT=add(T.astype("<f4"), 5126, "VEC4", 34962), TEXCOORD_0=add(uv.astype("<f4"), 5126, "VEC2", 34962),
                      JOINTS_0=add(J.astype("<u2"), 5123, "VEC4", 34962), WEIGHTS_0=add((W / W.sum(1)[:, None]).astype("<f4"), 5126, "VEC4", 34962))
    ac = g.Accessor(bufferView=0, componentType=5121, count=len(V), type="VEC4", normalized=True)
    i = add(col, 5121, "VEC4", 34962)
    ac.bufferView = acc[i].bufferView
    acc[i] = ac
    at.COLOR_0 = i
    ind = add(F.astype("<u4").reshape(-1), 5125, "SCALAR", 34963)
    names = [b[0] for b in bones]
    ibm = np.stack([np.linalg.inv(b[2]).T for b in bones]).astype("<f4")
    im = add(ibm, 5126, "MAT4")
    nodes = []
    for b in bones:
        m = b[2] if b[1] is None else np.linalg.inv(bones[names.index(b[1])][2]) @ b[2]
        from scipy.spatial.transform import Rotation
        q = Rotation.from_matrix(m[:3, :3]).as_quat()
        nodes.append(g.Node(name=b[0], translation=m[:3, 3].tolist(), rotation=q.tolist(), children=[names.index(c[0]) for c in bones if c[1] == b[0]]))
    nodes.append(g.Node(name=name, mesh=0, skin=0))
    roots = [k for k, b in enumerate(bones) if b[1] is None]
    f = g.GLTF2(asset=g.Asset(generator="tools/personagens"), scene=0, scenes=[g.Scene(nodes=roots + [len(bones)])], nodes=nodes,
                meshes=[g.Mesh(name=name, primitives=[g.Primitive(attributes=at, indices=ind)])],
                skins=[g.Skin(joints=list(range(len(bones))), inverseBindMatrices=im)], accessors=acc, bufferViews=views, buffers=[g.Buffer(byteLength=len(blob))])
    f.set_binary_blob(blob)
    f.save_binary(path)
