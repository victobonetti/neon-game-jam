"""Formas por distância (SDF): tudo recebe P (N, 3) em metros e devolve a distância até a superfície.
-Z é a frente, +X a direita do piloto, +Y para cima (igual ao Godot)."""
import numpy as np
from numba import njit, prange
from scipy.interpolate import PchipInterpolator

X, Y, Z = np.eye(3)


def v(*a):
    return np.array(a, dtype=np.float64)


def norm(a):
    return a / max(np.linalg.norm(a), 1e-9)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def bump(x, w):
    """Morro suave de meia largura w em x = 0."""
    return np.clip(1 - (x / w) ** 2, 0, 1) ** 2


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def ell(x, y, rx, ry, p=2.0):
    """Distância radial até uma (super)elipse."""
    r = (np.abs(x / rx) ** p + np.abs(y / ry) ** p) ** (1 / p) + 1e-9
    q = np.sqrt(x * x + y * y)
    return np.where(q < 1e-5, -np.minimum(rx, ry), q * (1 - 1 / r))


def ellipsoid(P, c, r, p=2.0):
    q = P - c
    k = (np.abs(q[:, 0] / r[0]) ** p + np.abs(q[:, 1] / r[1]) ** p + np.abs(q[:, 2] / r[2]) ** p) ** (1 / p) + 1e-9
    L = np.linalg.norm(q, axis=1)
    return np.where(L < 1e-5, -min(r), L * (1 - 1 / k))


def box(P, h, r=0.0):
    q = np.abs(P) - (np.asarray(h) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r


def capsule(P, a, b, ra, rb=None):
    rb = ra if rb is None else rb
    ab = b - a
    t = np.clip((P - a) @ ab / (ab @ ab), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)


class Frame:
    """Referencial local: colunas x, y, z e origem."""

    def __init__(self, o, x=X, y=Y, z=Z):
        self.o = np.asarray(o, float)
        self.B = np.stack([x, y, z], axis=1)

    @staticmethod
    def look(o, fwd, up):
        z = -norm(np.asarray(fwd, float))
        x = norm(np.cross(up, z))
        return Frame(o, x, np.cross(z, x), z)

    def loc(self, P):
        return (P - self.o) @ self.B

    def out(self, q):
        return self.o + self.B @ np.asarray(q, float)

    def dir(self, q):
        return self.B @ np.asarray(q, float)

    def mul(self, o, B):
        f = Frame(self.out(o))
        f.B = self.B @ B
        return f

    def mat(self):
        m = np.eye(4)
        m[:3, :3] = self.B
        m[:3, 3] = self.o
        return m


def rot(axis, a):
    c, s = np.cos(a), np.sin(a)
    x, y, z = norm(np.asarray(axis, float))
    K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + s * K + (1 - c) * K @ K


@njit(parallel=True, cache=True, fastmath=True)
def _near(P, C, S):
    n, m = P.shape[0], C.shape[0]
    out = np.empty(n)
    for i in prange(n):
        best = 1e18
        for j in range(m - 1):
            ax, ay, az = C[j, 0], C[j, 1], C[j, 2]
            bx, by, bz = C[j + 1, 0] - ax, C[j + 1, 1] - ay, C[j + 1, 2] - az
            px, py, pz = P[i, 0] - ax, P[i, 1] - ay, P[i, 2] - az
            t = (px * bx + py * by + pz * bz) / (bx * bx + by * by + bz * bz)
            lo = -1e9 if j == 0 else 0.0
            hi = 1e9 if j == m - 2 else 1.0
            t = min(max(t, lo), hi)
            tc = min(max(t, 0.0), 1.0)
            dx, dy, dz = px - bx * tc, py - by * tc, pz - bz * tc
            d = dx * dx + dy * dy + dz * dz
            if d < best:
                best = d
                out[i] = S[j] + t * (S[j + 1] - S[j])
    return out


class Tube:
    """Curva com seção elíptica. `at(P)` devolve s (m ao longo), x (lado) e y (frente) de cada ponto."""

    def __init__(self, pts, side=X, n=28):
        pts = np.asarray(pts, float)
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        t = np.linspace(0, s[-1], n)
        self.C = np.stack([PchipInterpolator(s, pts[:, i])(t) for i in range(3)], axis=1)
        self.knots = s
        self.S = np.r_[0, np.cumsum(np.linalg.norm(np.diff(self.C, axis=0), axis=1))]
        self.L = self.S[-1]
        T = np.gradient(self.C, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None]
        sd = np.asarray(side, float)
        sd = np.broadcast_to(sd, T.shape)
        X_ = sd - T * np.sum(sd * T, axis=1)[:, None]
        X_ /= np.linalg.norm(X_, axis=1)[:, None]
        self.T, self.X = T, X_
        self.F = np.cross(T, X_)

    def at(self, P):
        s = _near(P, self.C, self.S)
        sc = np.clip(s, 0, self.L)
        f = lambda A: np.stack([np.interp(sc, self.S, A[:, i]) for i in range(3)], axis=1)
        c = f(self.C)
        q = P - c
        return s, np.sum(q * f(self.X), axis=1), np.sum(q * f(self.F), axis=1)

    def prof(self, vals, at=None):
        at = self.knots * self.L / self.knots[-1] if at is None else np.asarray(at, float) * self.L
        c = PchipInterpolator(at, vals)
        return lambda s: c(np.clip(s, at[0], at[-1]))

    def frame(self, s):
        g = lambda A: np.array([np.interp(s, self.S, A[:, i]) for i in range(3)])
        return Frame(g(self.C), norm(g(self.X)), norm(g(self.F)), -norm(g(self.T)))


def capped(d, s, a, b, r=0.006):
    """Fecha um tubo entre s = a e s = b com a borda arredondada."""
    return smax(d, np.maximum(a - s, s - b), r)


# --- pano -----------------------------------------------------------------------------------------

def crease(x, sharp=2.2):
    """Perfil de dobra de pano: cristas arredondadas e vales finos. 0 a 1, período 2 pi."""
    return 1 - np.abs(np.cos(x * 0.5)) ** sharp * 0.98


def wob(P, f, seed=0.0):
    a, b, c = P[:, 0] * f, P[:, 1] * f, P[:, 2] * f
    return (np.sin(a * 1.0 + 1.3 * b + seed) + np.sin(b * 1.7 - 0.8 * c + seed * 2.1) + np.sin(c * 1.4 + 1.1 * a + seed * 3.7)) / 3


def folds(s, phi, P, freq, slant, amp, seed=0.0, warp=0.8):
    """Dobras atravessadas num tubo: `freq` por metro, `slant` inclina em volta do eixo."""
    w = wob(P, 14.0, seed) * warp
    a = crease(s * freq * 2 * np.pi + slant * np.sin(phi + seed) + w * 2.2)
    b = crease(s * freq * 1.37 * 2 * np.pi - slant * 1.3 * np.sin(phi + seed * 1.9 + 1.0) - w * 2.7 + 1.7)
    mask = 0.5 + 0.5 * np.sin(phi * 1.0 + seed * 2.3 + s * 9.0)
    return amp * (a * mask + b * (1 - mask) - 0.5)


def drape(t, phi, P, marks, warp=0.012, f=16.0, seed=0.0):
    """Dobras desenhadas uma a uma, como num quadro de mangá: nada se repete.
    Cada marca: (t no comprimento, volta, inclinação, curva, largura, extensão na volta, altura).
    A crista sobe devagar de um lado e cai num vale fino do outro; as pontas somem no pano."""
    s = t + warp * wob(P, f, seed) + 0.5 * warp * wob(P, f * 2.3, seed + 4.0)
    out = np.zeros_like(t)
    for t0, p0, tilt, bow, wide, span, high in marks:
        a = np.mod(phi - p0 + np.pi, 2 * np.pi) - np.pi
        x = (s - t0 - tilt * a - bow * a * a) / wide
        ridge = np.where(x < 0, np.exp(-(x * 0.75) ** 2), np.exp(-(x * 1.7) ** 2)) - 0.55 * np.exp(-((x - 1.25) / 0.5) ** 2)
        k = np.clip(1 - np.abs(a) / span, 0, 1)
        out = out + high * ridge * k * k * (3 - 2 * k)
    return out


def pleats(phi, s, P, n, amp, seed=0.0):
    """Pregas no comprimento."""
    return amp * (crease(phi * n + wob(P, 9.0, seed) * 1.6 + s * 3.0) - 0.5)


# --- metal ----------------------------------------------------------------------------------------

def lames(s, edges, lift=0.006, lip=0.0025):
    """Lâminas sobrepostas ao longo de s: cada uma sobe até a borda e cai num degrau."""
    out = np.zeros_like(s)
    for a, b in zip(edges[:-1], edges[1:]):
        t = (s - a) / (b - a)
        on = (t >= 0) & (t < 1)
        out = np.where(on, lift * t + lip * bump((1 - t) * (b - a) - 0.004, 0.0045), out)
    return out


def rivets(u, w, pitch, r=0.0042, h=0.0026):
    """Fila de rebites: u ao longo da fila (m), w a distância até ela."""
    a = (u / pitch - np.floor(u / pitch) - 0.5) * pitch
    q = np.sqrt(a * a + w * w) / r
    return h * np.sqrt(np.clip(1 - q * q, 0, 1)), q < 1.05


def groove(x, w=0.0015, h=0.0016):
    return -h * bump(x, w)
