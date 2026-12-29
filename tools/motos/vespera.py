"""Converte uma moto exportada da Véspera (addon de Blender) para a moto de peças do jogo (ADR-188).

  python -m venv .v && .v/bin/pip install bpy
  .v/bin/python -I tools/motos/vespera.py Vespera.blend /tmp/vespera.json
  godot --headless --path game -s ../tools/motos/vespera_mesh.gd -- /tmp/vespera.json

Cada objeto da Véspera vira uma ou mais das 32 peças do `BikeRig`. O tanque e o bico, inteiros no original, são cortados
em partes que se mexem. A matéria sai do quadradinho do atlas em que a face está; a cor é a da equipe, no jogo.
Blender: −Y é a frente, Z é alto. Jogo: −Z é a frente, Y é alto.
"""
import json
import math
import sys

import bpy
import bmesh  # só existe depois do bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

PARTS = ("CORE BARS JAW CANARD_L CANARD_R CHEEK_L CHEEK_R SHOULDER_L SHOULDER_R PANEL_L PANEL_R JET_FL JET_FR JET_RL JET_RR "
         "KEEL POD_L POD_R TOP_L TOP_R LOW_L LOW_R NOZZLE_L NOZZLE_R FIN_L FIN_R WING_L WING_R FLAP VISOR SINK TAIL").split()
TILES = {(0, 0): "armor", (1, 0): "trim", (2, 0): "gold", (3, 0): "dark", (0, 1): "steel", (1, 1): "black", (2, 1): "deep", (3, 1): "armor"}
LIT = {"Lamp": "lamp", "Tail": "stop", "Drive": "rotor", "Core": "neon", "Fin": "neon", "Lift": "rotor", "Bar": "lamp"}


def place(name, c):
    """Do Blender para o jogo, com o guidão, o tanque e o para-brisa na altura do nosso piloto."""
    x, y, z = -c.x, c.z, c.y
    if name == "Bar":
        y -= 0.17
    elif name == "Dashboard":
        y -= 0.22
        z -= 0.01
    elif name == "Tank":
        y = 0.941 + (y - 0.941) * 0.72
    elif name == "Screen":
        y = 0.966 + (y - 0.966) * 0.8
    elif name == "Body" and y > 0.98:  # a coluna e os suportes do vidro
        y = 0.98 + (y - 0.98) * 0.55
    return Vector((x, y - 0.03, z))


def split(bm, co, no):
    """Corta uma malha fechada em duas, também fechadas: (do lado da normal, do outro)."""
    out = []
    for keep in (1, -1):
        b = bm.copy()
        r = bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=co, plane_no=no,
                                   clear_inner=keep > 0, clear_outer=keep < 0, dist=1e-5)
        edges = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if edges:
            cap = bmesh.ops.triangle_fill(b, use_beauty=True, edges=edges)
            slot = b.faces.layers.int["slot"]
            for f in cap["geom"]:
                if isinstance(f, bmesh.types.BMFace):
                    f[slot] = SLOTS.index("dark")
            bmesh.ops.recalc_face_normals(b, faces=b.faces[:])
        out.append(b)
    return out


SLOTS = ["armor", "trim", "gold", "dark", "steel", "black", "deep", "lamp", "stop", "rotor", "neon", "blue", "glass"]


def slot_of(name, mat, uv):
    kind = mat.name.split("_")[-1]
    if kind == "PBR":
        return TILES[(min(3, int(uv.x * 4)), min(1, int(uv.y * 2)))]
    if kind == "Glass":
        return "glass"
    if kind == "Plasma":
        return "blue"
    return LIT[name.split("_")[0]]


def islands(bm):
    left = set(bm.faces)
    while left:
        todo = [left.pop()]
        one = list(todo)
        while todo:
            for v in todo.pop().verts:
                for f in v.link_faces:
                    if f in left:
                        left.remove(f)
                        todo.append(f)
                        one.append(f)
        yield one


def side(name, right):
    return name + ("_R" if right else "_L")


def main(src, out):
    bpy.ops.wm.open_mainfile(filepath=src, use_scripts=False, load_ui=False)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    arm.animation_data_clear()
    for bone in arm.pose.bones:
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()
    pieces = []  # (peça, bmesh, objeto de onde veio)
    for o in sorted((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: o.name):
        name = o.name.split(".")[0]
        if name.startswith("FX") or name == "GlassHighlights" or not any(m and m.name.endswith(("PBR", "LED")) for m in o.data.materials):
            continue
        whole = bmesh.new()
        whole.from_mesh(o.data)
        uv = whole.loops.layers.uv[0]
        slot = whole.faces.layers.int.new("slot")
        drop = []
        for f in whole.faces:
            mat = o.data.materials[f.material_index]
            if mat.name.endswith("HUD") or (name == "Dashboard" and mat.name.endswith("LED")):
                drop.append(f)  # o painel do jogo tem o mostrador de verdade
                continue
            at = sum((l[uv].uv for l in f.loops), Vector((0, 0))) / len(f.loops)
            f[slot] = SLOTS.index(slot_of(name, mat, at))
        bmesh.ops.delete(whole, geom=drop, context="FACES")
        for v in whole.verts:
            v.co = place(name, o.matrix_world @ v.co)
        for one in list(islands(whole)):
            b = whole.copy()
            b.faces.ensure_lookup_table()
            keep = {f.index for f in one}
            bmesh.ops.delete(b, geom=[f for f in b.faces if f.index not in keep], context="FACES")
            for part, m in assign(name, b):
                lo, _hi = box_of(m)
                origin = name.split("_")[0]
                if origin == "Drive" and lo[2] > 0.72:
                    origin = "Jet"  # os motores em si: o 03 e o 04 têm os deles
                pieces.append((part, m, origin))
    shade(pieces, out)


def box_of(b):
    return [min(v.co[i] for v in b.verts) for i in range(3)], [max(v.co[i] for v in b.verts) for i in range(3)]


def assign(name, b):
    lo, hi = box_of(b)
    mid = [(p + q) * 0.5 for p, q in zip(lo, hi)]
    right = mid[0] > 0
    base = name.split("_")[0]
    if base == "Armor":
        return [(side("PANEL", right), b)]
    if base in ("Bar", "Dashboard"):
        return [("BARS", b)]
    if base == "Body":
        return [("KEEL" if hi[0] > 0.2 and lo[0] < -0.2 and hi[1] < 0.62 else "CORE", b)]
    if base in ("Core", "Seat"):
        return [("CORE", b)]
    if base == "CoverUp":
        return [(side("TOP", right), b)]
    if base == "CoverLow":
        return [(side("LOW", right), b)]
    if base == "Drive":
        return [(side("NOZZLE" if lo[2] > 1.33 else "POD", right), b)]
    if base == "Fin":
        return [(side("WING" if hi[1] < 1.1 else "FIN", right), b)]
    if base == "Lamp":
        return [("CORE", b)]
    if base == "Lift":
        return [("JET_%s%s" % ("F" if mid[2] < -0.4 else "R", "R" if right else "L"), b)]
    if base == "Screen":
        return [("CORE", b)]
    if base == "Wing":
        return [(side("CANARD", right), b)]
    if base == "Tail":
        if hi[1] - lo[1] < 0.1:
            return [("TAIL", b)]
        return tail(b)
    if base == "Tank":
        if hi[0] - lo[0] < 0.2:
            return [("CORE", b)]
        r, l = split(b, Vector((0, 0, 0)), Vector((1, 0, 0)))
        return [("SHOULDER_R", r), ("SHOULDER_L", l)]
    if base == "Nose":
        if hi[0] - lo[0] < 0.3:
            return [("CORE", b)]
        if mid[1] > 0.85:  # a tampa do bico: o meio é a pálpebra, os lados são guelras
            r, rest = split(b, Vector((0.105, 0, 0)), Vector((1, 0, 0)))
            m, l = split(rest, Vector((-0.105, 0, 0)), Vector((1, 0, 0)))
            return [("CHEEK_R", r), ("VISOR", m), ("CHEEK_L", l)]
        up, low = split(b, Vector((0, 0.655, 0)), Vector((0, 1, 0)))  # o queixo se solta por baixo do farol
        return [("CORE", up), ("JAW", low)]
    raise ValueError(name)


def tail(b):
    """Da rabeta sai o freio de ar: a tampa de trás, entre as aletas."""
    rest, flap = [], None
    top, low = split(b, Vector((0, 1.035, 0)), Vector((0, 1, 0)))
    back, front = split(top, Vector((0, 0, 0.86)), Vector((0, 0, 1)))
    return [("TAIL", low), ("TAIL", front), ("FLAP", back)]


def shade(pieces, out):
    """Normais pesadas pela área (a quina chanfrada encurta a normal e o shader acha a quina) e a sombra dos cantos."""
    verts, polys = [], []
    for _part, b, _from in pieces:
        bmesh.ops.triangulate(b, faces=b.faces[:])
        b.verts.index_update()
        base = len(verts)
        verts += [v.co.copy() for v in b.verts]
        polys += [[base + v.index for v in f.verts] for f in b.faces]
    tree = BVHTree.FromPolygons(verts, polys)
    rays = []
    n = 40
    for i in range(n):
        z = 1 - (i + 0.5) / n
        a = i * 2.399963
        r = math.sqrt(1 - z * z)
        rays.append(Vector((r * math.cos(a), r * math.sin(a), z)))
    groups, total = {}, 0
    for part, b, origin in pieces:
        slot = b.faces.layers.int["slot"]
        for f in b.faces:
            key = (part, SLOTS[f[slot]], origin)
            g = groups.setdefault(key, {"v": [], "n": [], "ao": [], "i": [], "at": {}})
            for l in f.loops:
                v = l.vert
                acc = Vector((0, 0, 0))
                for o in v.link_faces:
                    if o.normal.dot(f.normal) > 0.64:  # até 50° é a mesma pele; mais que isso, aresta viva
                        acc += o.normal * o.calc_area() ** 2  # a face grande manda: ela fica lisa até a quina
                if acc.length < 1e-16:
                    acc = f.normal.copy()
                nrm = acc.normalized()
                k = (b, v.index, round(nrm.x, 2), round(nrm.y, 2), round(nrm.z, 2))
                if k not in g["at"]:
                    g["at"][k] = len(g["v"]) // 3
                    g["v"] += [round(c, 5) for c in v.co]
                    g["n"] += [round(c, 4) for c in nrm]
                    g["ao"].append(round(open_sky(tree, v.co, nrm, rays), 3))
                g["i"].append(g["at"][k])
            total += 1
    json.dump({"%s:%s:%s" % k: {x: g[x] for x in ("v", "n", "ao", "i")} for k, g in groups.items()}, open(out, "w"))
    print(total, "triangulos", sum(len(g["ao"]) for g in groups.values()), "vertices", len(groups), "grupos")
    for part in PARTS:
        vs = [g["v"][i:i + 3] for k, g in groups.items() if k[0] == part for i in range(0, len(g["v"]), 3)]
        if vs:
            print("%-11s" % part, " ".join("%s[%.2f %.2f]" % ("xyz"[a], min(v[a] for v in vs), max(v[a] for v in vs)) for a in range(3)),
                  sorted(k[1] for k in groups if k[0] == part))
        else:
            print("%-11s nada" % part)


def open_sky(tree, at, n, rays):
    t = Vector((1, 0, 0)) if abs(n.x) < 0.8 else Vector((0, 1, 0))
    t = (t - n * t.dot(n)).normalized()
    s = n.cross(t)
    free = 0.0
    for r in rays:
        hit = tree.ray_cast(at + n * 0.004, t * r.x + s * r.y + n * r.z, 0.35)
        free += 1.0 if hit[0] is None else min(1.0, hit[3] / 0.35) * 0.6
    return 0.45 + 0.55 * min(1.0, free / len(rays) * 1.1)


main(sys.argv[-2], sys.argv[-1])
