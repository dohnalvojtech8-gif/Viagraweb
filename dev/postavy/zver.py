"""Příšery: tělo se odlije z oblých tvarů kolem kostí, pak dostane srst, rohy a krystaly."""
import sys
import numpy as np
from satnik import *


class Kostra:
    """Kosti zvířete: jméno, rodič, začátek a konec."""
    def __init__(self, table):
        self.bones, self.parent, self.head, self.tail = [], {}, {"Root": np.zeros(3)}, {}
        for name, parent, a, z in [("Root", "", (0, 0, 0), (0, 0.1, 0))] + table:
            self.bones.append(name)
            self.parent[name], self.head[name], self.tail[name] = parent, np.array(a, float), np.array(z, float)


def mirror(rows):
    """Řádky s koncovkou _l doplní o zrcadlové _r."""
    out = []
    for r in rows:
        out.append(r)
        if r[0].endswith("_l"):
            f = lambda p: (-p[0], p[1], p[2])
            out.append((r[0][:-1] + "r", r[1][:-1] + "r" if r[1].endswith("_l") else r[1], f(r[2]), f(r[3])) + tuple(r[4:]))
    return out


def noise3(p, seed=0):
    g = np.random.default_rng(seed)
    out = 0
    for k in range(7):
        d = unit(g.normal(size=3)) * g.uniform(0.7, 1.4)
        out = out + np.sin(p @ d * 6.28 + g.uniform(0, 6.28))
    return out / 7


class Zver(Model):
    def __init__(self, table, seed=1):
        super().__init__(Kostra(mirror(table)))
        self.H = self.b.head
        self.rng = np.random.default_rng(seed)

    def flesh(self, shapes, step, color, mat=SKIN, blend=22.0, rough=0.0, freq=3.0, seed=0):
        """shapes: (kost, a, ra, b, rb) nebo navíc zploštění (x, y, z)."""
        from skimage.measure import marching_cubes
        shapes = mirror_shapes(shapes)
        P = np.array([p for s in shapes for p in (s[1], s[3])], float)
        big = max(max(s[2], s[4]) for s in shapes) * 1.5 + 0.1
        lo, hi = P.min(0) - big, P.max(0) + big
        n = np.ceil((hi - lo) / step).astype(int)
        G = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * step for i in range(3)], indexing="ij"), -1)
        def dist(q, s):
            sq = np.array(s[5] if len(s) > 5 else (1, 1, 1), float)
            a, z = np.array(s[1], float) / sq, np.array(s[3], float) / sq
            q = q / sq
            d = z - a
            t = np.clip((q - a) @ d / max(d @ d, 1e-9), 0, 1)
            return (np.linalg.norm(q - a - t[..., None] * d, axis=-1) - (s[2] + (s[4] - s[2]) * t)) * sq.min()
        acc = np.zeros(G.shape[:3])
        for s in shapes:
            acc += np.exp(np.clip(-blend * dist(G, s), -50, 50))
        F = -np.log(np.maximum(acc, 1e-20)) / blend
        if rough:
            F = F + rough * noise3(G * freq, seed)
        v, f, _, _ = marching_cubes(F, 0.0)
        v = v * step + lo
        if np.dot(normals(v, f)[f[0, 0]], v[f[0, 0]] - v.mean(0)) != 0:
            nn = normals(v, f)
            if ((nn * (v - v.mean(0))).sum(1)).mean() < 0:
                f = f[:, ::-1]
        n = normals(v, f)
        W = np.zeros((len(v), len(self.b.bones)))
        for s in shapes:
            j = self.b.bones.index(s[0])
            W[:, j] = np.maximum(W[:, j], np.exp(-np.clip(dist(v, s), -0.02, 3) * 28 / max(big, 0.3)))
        W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
        c = color(v, n) if callable(color) else np.broadcast_to(np.array(color, float), v.shape)
        self.raw(v, f, W, c, mat, n)
        self.v, self.f, self.n, self.w = v, f, n, W
        return v, f, n, W

    def fur(self, mask, count, down, length, width, color, spread=0.22, mat=HAIR):
        ids = np.where(mask)[0]
        k = self.rng.choice(ids, count, replace=count > len(ids))
        L = length(self.v[k]) if callable(length) else length
        d = down(self.v[k]) if callable(down) else down
        c = color(self.v[k]) if callable(color) else np.array(color)
        self.tufts(self.v[k], self.n[k], self.w[k], d, L, width, c, spread=spread, rng=self.rng, mat=mat)

    def tube(self, pts, rad, bone, color, mat, sides=8):
        Hero.tube(self, pts, rad, bone, color, mat, sides)

    def ball(self, at, r, bone, color, mat, n=10, squash=1.0):
        Hero.ball(self, at, r, bone, color, mat, n, squash)

    def horn(self, pts, r, bone, color, mat=SKIN, n=16, sides=8, tip=0.02, rings=0.0):
        """Zahnutý roh hladce vedený danými body."""
        from scipy.interpolate import CubicSpline
        pts = np.array(pts, float)
        T = np.linspace(0, 1, n)
        p = CubicSpline(np.linspace(0, 1, len(pts)), pts)(T)
        self.tube(p, r * (1 - T) ** 0.8 * (1 + rings * np.sin(T * 60)) + tip * r, bone, color, mat, sides)

    def crystal(self, at, d, L, r, bone, color, mat=GLOW):
        d = unit(np.array(d, float))
        q = turn(np.array([0, 1.0, 0]), d) * R.from_euler("y", self.rng.uniform(0, 6))
        self.lathe([(r * 0.7, -0.04), (r, L * 0.25), (r * 0.72, L * 0.72), (0.0001, L)], 6, bone, (q, np.array(at, float)), color, mat, hard=True)

    def pick(self, p):
        """Nejbližší bod povrchu."""
        k = np.argmin(((self.v - np.array(p)) ** 2).sum(1))
        return self.v[k], self.n[k], self.w[k]


def mirror_shapes(shapes):
    out = []
    for s in shapes:
        out.append(s)
        if s[0].endswith("_l"):
            f = lambda p: (-p[0], p[1], p[2])
            out.append((s[0][:-1] + "r", f(s[1]), s[2], f(s[3]), s[4]) + tuple(s[5:]))
    return out


def legs(front, back):
    """Tabulka kostí čtyř nohou: přední a zadní řada bodů (rameno, loket, zápěstí, tlapa, prsty)."""
    out = []
    for n, pts in (("p", front), ("z", back)):
        up = "hrud" if n == "p" else "pelvis"
        for i in range(len(pts) - 1):
            out.append((f"{n}{i}_l", up, pts[i], pts[i + 1]))
            up = f"{n}{i}_l"
    return out


# --- malý tábor ---

def vlk(out):
    fr = [(0.13, 0.72, 0.34), (0.17, 0.5, 0.24), (0.16, 0.26, 0.34), (0.16, 0.07, 0.31), (0.16, 0.035, 0.44)]
    ba = [(0.12, 0.7, -0.42), (0.17, 0.5, -0.27), (0.17, 0.3, -0.55), (0.17, 0.08, -0.49), (0.17, 0.035, -0.36)]
    m = Zver([("pelvis", "Root", (0, 0.74, -0.42), (0, 0.76, -0.1)), ("hrud", "pelvis", (0, 0.76, -0.05), (0, 0.82, 0.3)), ("krk", "hrud", (0, 0.84, 0.36), (0, 0.96, 0.6)),
              ("head", "krk", (0, 0.98, 0.64), (0, 0.9, 1.0)), ("celist", "head", (0, 0.9, 0.7), (0, 0.82, 0.95)), ("ocas", "pelvis", (0, 0.76, -0.5), (0, 0.55, -0.9))] + legs(fr, ba), 5)
    grey, dark, bone = np.array([0.075, 0.075, 0.09]), np.array([0.03, 0.03, 0.04]), np.array([0.33, 0.29, 0.215])
    S = [("pelvis", (0, 0.72, -0.42), 0.14, (0, 0.72, -0.15), 0.125), ("hrud", (0, 0.72, -0.1), 0.13, (0, 0.74, 0.28), 0.2, (0.9, 1.08, 1)), ("krk", (0, 0.82, 0.36), 0.165, (0, 0.95, 0.6), 0.115),
         ("head", (0, 0.98, 0.66), 0.105, (0, 0.95, 0.78), 0.08), ("head", (0, 0.94, 0.82), 0.056, (0, 0.905, 1.0), 0.04), ("celist", (0, 0.865, 0.74), 0.045, (0, 0.82, 0.95), 0.025),
         ("ocas", (0, 0.75, -0.5), 0.06, (0, 0.5, -0.85), 0.045)]
    for n, pts, r in (("p", fr, (0.105, 0.06, 0.042, 0.038, 0.045)), ("z", ba, (0.13, 0.085, 0.045, 0.036, 0.045))):
        for i in range(4):
            S.append((f"{n}{i}_l", pts[i], r[i], pts[i + 1], r[i + 1]))
    m.flesh(S, 0.022, lambda v, n: grey * (0.75 + 0.5 * (v[:, 1:2] > 0.7)) + dark * 0.3, HAIR, blend=34)
    v = m.v
    back = lambda p: np.stack([np.zeros(len(p)), -0.35 - 0.3 * (p[:, 1] < 0.6), -1.0 * np.ones(len(p))], 1)
    face = (v[:, 2] > 0.76) & (v[:, 1] > 0.78)
    m.fur(~face & (v[:, 1] > 0.3), 1500, back, 0.085, 0.013, lambda p: grey * m.rng.uniform(0.6, 1.6, (len(p), 1)))
    m.fur((v[:, 2] > 0.1) & (v[:, 2] < 0.7) & (v[:, 1] > 0.72) & ~face, 620, back, 0.17, 0.017, lambda p: dark * m.rng.uniform(0.8, 2.6, (len(p), 1)))
    m.fur((v[:, 2] < -0.5) & (v[:, 1] > 0.45), 260, lambda p: np.tile([0, -0.7, -0.7], (len(p), 1)), 0.15, 0.016, dark * 1.6)
    # kostěná maska
    mask = []
    for t in np.linspace(0, 1, 12):
        z = 0.66 + 0.385 * t
        y = 1.075 - 0.125 * t ** 0.8 - 0.02 * t
        w = 0.098 * (1 - t) ** 0.55 + 0.032
        mask.append([[np.sin(a) * w, y - (1 - np.cos(a)) * (0.075 * (1 - t) + 0.035), z] for a in np.linspace(-1.45, 1.45, 11)])
    m.sheet(np.array(mask), lambda p, t, u: m.bw(len(p), head=1.0), bone, SKIN, thick=0.016)
    for s in (-1, 1):
        m.ball((0.06 * s, 1.0, 0.815), 0.03, "head", [0.004, 0.003, 0.006], CLOTH, 8)
        m.ball((0.07 * s, 1.003, 0.832), 0.0165, "head", [1.0, 0.36, 0.02], GLOW, 8)
        m.horn([(0.06 * s, 1.05, 0.68), (0.1 * s, 1.16, 0.6), (0.11 * s, 1.24, 0.48)], 0.03, "head", bone * 0.7, SKIN, rings=0.06)
        m.horn([(0.09 * s, 1.03, 0.66), (0.15 * s, 1.1, 0.57), (0.17 * s, 1.13, 0.47)], 0.036, "head", grey, HAIR)
        for i in range(5):
            m.horn([(0.032 * s, 0.905 - 0.004 * i, 1.0 - 0.045 * i), (0.035 * s, 0.88, 1.005 - 0.045 * i), (0.032 * s, 0.862 + 0.008 * i, 1.0 - 0.045 * i)], 0.009, "head", bone * 1.3, SKIN, 5, 5)
        for n, pts in (("p", fr), ("z", ba)):
            for k in (-1, 0, 1):
                q = np.array(pts[4]) * [s, 1, 1] + [0.026 * k, 0.0, 0.02]
                m.horn([q, q + [0, 0.008, 0.05], q + [0, -0.028, 0.085]], 0.013, f"{n}3_" + ("l" if s > 0 else "r"), bone * 0.5, SKIN, 6, 5)
    # střepy temné hmoty na lopatkách
    for i in range(9):
        z = 0.32 - i * 0.085
        at, n, _ = m.pick((0.05 * (-1) ** i, 1.0, z))
        m.crystal(at - n * 0.02, [0.35 * (-1) ** i, 1.0, -0.55], m.rng.uniform(0.12, 0.25) * (1 - abs(i - 2) * 0.08), 0.024, "hrud" if z > -0.05 else "pelvis", [0.13, 0.015, 0.5])
    m.save(out, {})


# --- modrý tábor ---

def jelen(out):
    fr = [(0.26, 1.42, 0.62), (0.32, 1.02, 0.5), (0.3, 0.58, 0.6), (0.3, 0.16, 0.56), (0.3, 0.05, 0.66)]
    ba = [(0.24, 1.38, -0.68), (0.32, 1.02, -0.46), (0.31, 0.66, -0.88), (0.31, 0.16, -0.8), (0.31, 0.05, -0.68)]
    m = Zver([("pelvis", "Root", (0, 1.4, -0.7), (0, 1.45, -0.2)), ("hrud", "pelvis", (0, 1.45, -0.1), (0, 1.55, 0.5)), ("krk", "hrud", (0, 1.62, 0.6), (0, 1.98, 0.98)),
              ("head", "krk", (0, 2.0, 1.02), (0, 1.75, 1.5)), ("ocas", "pelvis", (0, 1.4, -0.95), (0, 1.1, -1.15))] + legs(fr, ba), 7)
    coat, dark, ice, pale = np.array([0.045, 0.055, 0.085]), np.array([0.018, 0.022, 0.035]), [0.02, 0.2, 0.95], np.array([0.22, 0.26, 0.33])
    S = [("pelvis", (0, 1.36, -0.68), 0.3, (0, 1.36, -0.25), 0.29), ("hrud", (0, 1.36, -0.1), 0.31, (0, 1.42, 0.48), 0.38, (0.92, 1.1, 1)), ("hrud", (0, 1.72, 0.2), 0.2, (0, 1.68, 0.55), 0.24),
         ("krk", (0, 1.6, 0.62), 0.29, (0, 1.95, 0.98), 0.19), ("head", (0, 1.98, 1.05), 0.165, (0, 1.9, 1.25), 0.125), ("head", (0, 1.86, 1.3), 0.095, (0, 1.72, 1.52), 0.075),
         ("ocas", (0, 1.42, -0.95), 0.06, (0, 1.15, -1.1), 0.04)]
    for n, pts, r in (("p", fr, (0.24, 0.13, 0.075, 0.07, 0.085)), ("z", ba, (0.28, 0.18, 0.085, 0.07, 0.085))):
        for i in range(4):
            S.append((f"{n}{i}_l", pts[i], r[i], pts[i + 1], r[i + 1]))
    m.flesh(S, 0.04, lambda v, n: coat * (0.7 + 0.8 * np.clip((v[:, 1:2] - 0.5), 0, 1)), HAIR, blend=18)
    v = m.v
    back = lambda p: np.stack([np.zeros(len(p)), -0.5 * np.ones(len(p)), -1.0 * np.ones(len(p))], 1)
    down = lambda p: np.tile([0, -1.0, -0.25], (len(p), 1))
    snout = (v[:, 2] > 1.12) & (v[:, 1] > 1.55)
    m.fur(~snout & (v[:, 1] > 0.62), 2100, back, 0.13, 0.021, lambda p: coat * m.rng.uniform(0.6, 1.7, (len(p), 1)))
    m.fur((v[:, 2] > 0.35) & ~snout & (v[:, 1] > 1.15), 1500, down, 0.36, 0.03, lambda p: (coat * 1.5 + pale * 0.35) * m.rng.uniform(0.6, 1.5, (len(p), 1)), spread=0.16)
    m.fur((v[:, 1] < 0.42) & (v[:, 1] > 0.16), 420, down, 0.16, 0.022, pale * 0.5)
    m.fur((v[:, 2] < -0.9) & (v[:, 1] > 1.05), 160, down, 0.24, 0.024, pale * 0.6)
    m.fur((v[:, 2] > 1.0) & (v[:, 2] < 1.42) & (v[:, 1] < 1.82), 170, down, 0.24, 0.02, pale * 0.6, spread=0.12)
    m.ball((0, 1.75, 1.55), 0.072, "head", dark, LEATHER, 10, 0.8)
    for s in (-1, 1):
        S_ = "l" if s > 0 else "r"
        m.ball((0.118 * s, 1.99, 1.21), 0.044, "head", [0.004, 0.005, 0.01], CLOTH, 8)
        m.ball((0.134 * s, 1.992, 1.222), 0.032, "head", [0.03, 0.3, 1.0], GLOW, 8)
        m.horn([(0.06 * s, 2.08, 1.16), (0.15 * s, 2.07, 1.24), (0.17 * s, 1.98, 1.14)], 0.032, "head", coat * 1.6, HAIR)
        m.ball((0.048 * s, 1.745, 1.585), 0.02, "head", [0.004, 0.004, 0.006], CLOTH, 8)
        m.horn([(0.12 * s, 2.06, 1.0), (0.26 * s, 2.1, 0.93), (0.36 * s, 2.04, 0.84)], 0.055, "head", coat, HAIR)
        # paroží z krystalu
        A = np.array([(0.07, 2.12, 1.06), (0.24, 2.36, 0.96), (0.52, 2.6, 0.92), (0.7, 2.95, 1.05), (0.68, 3.3, 1.2)]) * [s, 1, 1]
        m.horn(A, 0.062, "head", [0.05, 0.13, 0.3], STONE, 18, 6, tip=0.3)
        from scipy.interpolate import CubicSpline
        c = CubicSpline(np.linspace(0, 1, 5), A)
        for t, d, L in ((0.28, (0.2, 0.7, 1.0), 0.42), (0.45, (0.9, 0.35, 0.3), 0.36), (0.6, (-0.4, 1.0, 0.2), 0.5), (0.76, (1.0, 0.6, 0.0), 0.42), (0.88, (-0.45, 0.9, 0.1), 0.38), (1.0, (0.1, 1.0, 0.2), 0.36)):
            m.crystal(c(t), np.array(d) * [s, 1, 1], L, 0.055, "head", ice)
        for n, pts in (("p", fr), ("z", ba)):
            q = np.array(pts[4]) * [s, 1, 1]
            m.block((0.18, 0.13, 0.24), 0.035, f"{n}3_{S_}", (I, q + [0, 0.02, 0.0]), dark, STONE, taper=0.75)
    for i in range(17):
        z = 0.72 - i * 0.095
        at, n, w = m.pick((0.13 * (-1) ** i, 2.4, z))
        L = (0.62 - 0.03 * abs(i - 5)) * m.rng.uniform(0.75, 1.15)
        m.crystal(at - n * 0.05, [0.4 * (-1) ** i, 1.0, -0.5], L, 0.07, "hrud" if z > -0.1 else "pelvis", ice if i % 3 else [0.05, 0.16, 0.42], GLOW if i % 3 else STONE)
    m.save(out, {})


# --- rudý tábor ---

def kanec(out):
    fr = [(0.34, 1.15, 0.62), (0.42, 0.78, 0.52), (0.4, 0.42, 0.62), (0.4, 0.14, 0.6), (0.4, 0.06, 0.7)]
    ba = [(0.3, 1.0, -0.72), (0.38, 0.72, -0.52), (0.37, 0.44, -0.84), (0.37, 0.14, -0.78), (0.37, 0.06, -0.68)]
    m = Zver([("pelvis", "Root", (0, 1.05, -0.75), (0, 1.15, -0.2)), ("hrud", "pelvis", (0, 1.15, -0.1), (0, 1.35, 0.5)), ("krk", "hrud", (0, 1.3, 0.6), (0, 1.2, 0.95)),
              ("head", "krk", (0, 1.2, 1.0), (0, 0.85, 1.65)), ("ocas", "pelvis", (0, 1.1, -1.05), (0, 1.0, -1.35))] + legs(fr, ba), 9)
    hide, char, tusk = np.array([0.062, 0.022, 0.018]), np.array([0.03, 0.014, 0.013]), np.array([0.5, 0.4, 0.27])
    S = [("pelvis", (0, 1.02, -0.72), 0.37, (0, 1.05, -0.25), 0.4), ("hrud", (0, 1.1, -0.1), 0.45, (0, 1.2, 0.45), 0.54, (0.95, 1.1, 1)), ("hrud", (0, 1.62, 0.1), 0.2, (0, 1.6, 0.5), 0.26),
         ("krk", (0, 1.28, 0.65), 0.45, (0, 1.2, 0.95), 0.36), ("head", (0, 1.2, 1.05), 0.33, (0, 1.05, 1.3), 0.24), ("head", (0, 0.98, 1.38), 0.2, (0, 0.84, 1.68), 0.155),
         ("head", (0, 0.86, 1.2), 0.2, (0, 0.72, 1.56), 0.11), ("head", (0.16, 1.2, 1.25), 0.1, (0.18, 1.12, 1.42), 0.07), ("head", (-0.16, 1.2, 1.25), 0.1, (-0.18, 1.12, 1.42), 0.07),
         ("ocas", (0, 1.15, -1.05), 0.05, (0.04, 1.05, -1.3), 0.03)]
    for n, pts, r in (("p", fr, (0.34, 0.2, 0.115, 0.11, 0.13)), ("z", ba, (0.36, 0.25, 0.12, 0.11, 0.13))):
        for i in range(4):
            S.append((f"{n}{i}_l", pts[i], r[i], pts[i + 1], r[i + 1]))
    m.flesh(S, 0.042, lambda v, n: hide * (0.75 + 0.7 * np.clip(v[:, 1:2] - 0.5, 0, 1)), 8, blend=16, rough=0.022, freq=1.5)
    v = m.v
    back = lambda p: np.stack([np.zeros(len(p)), 0.25 * np.ones(len(p)), -1.0 * np.ones(len(p))], 1)
    ridge = (np.abs(v[:, 0]) < 0.2) & (v[:, 1] > 1.25) & (v[:, 2] > -1.0) & (v[:, 2] < 1.2)
    m.fur(ridge, 520, lambda p: np.tile([0, 0.9, -0.75], (len(p), 1)), lambda p: 0.24 + 0.26 * np.exp(-((p[:, 2] - 0.3) / 0.5) ** 2), 0.03, lambda p: char * m.rng.uniform(0.7, 2.2, (len(p), 1)), spread=0.17)
    core = (np.abs(v[:, 0]) < 0.1) & ridge
    m.fur(core, 170, lambda p: np.tile([0, 1.0, -0.6], (len(p), 1)), lambda p: 0.3 + 0.3 * np.exp(-((p[:, 2] - 0.3) / 0.5) ** 2), 0.026, [1.0, 0.11, 0.008], spread=0.14, mat=GLOW)
    side = (v[:, 1] > 0.75) & (v[:, 2] < 0.95) & (np.abs(v[:, 0]) > 0.15)
    m.fur(side, 900, lambda p: np.tile([0, -0.5, -1.0], (len(p), 1)), 0.15, 0.024, lambda p: char * m.rng.uniform(0.8, 2.6, (len(p), 1)))
    m.lathe([(0.0001, 0.05), (0.1, 0.045), (0.15, 0.01), (0.145, -0.05)], 14, "head", (R.from_euler("x", 1.95), np.array([0, 0.82, 1.77])), hide * 1.7, SKIN, squash=(1.1, 0.85))
    for s in (-1, 1):
        S_ = "l" if s > 0 else "r"
        m.ball((0.055 * s, 0.82, 1.822), 0.03, "head", [0.01, 0.004, 0.004], CLOTH, 8)
        m.ball((0.215 * s, 1.17, 1.38), 0.045, "head", [1.0, 0.45, 0.05], GLOW, 8)
        m.horn([(0.15 * s, 0.76, 1.58), (0.33 * s, 0.76, 1.74), (0.42 * s, 1.0, 1.9), (0.36 * s, 1.26, 1.9)], 0.075, "head", tusk, SKIN, 18, 9, rings=0.03)
        m.horn([(0.2 * s, 0.8, 1.4), (0.38 * s, 0.78, 1.46), (0.48 * s, 0.93, 1.52)], 0.052, "head", tusk * 0.8, SKIN)
        m.horn([(0.24 * s, 1.42, 1.02), (0.4 * s, 1.58, 0.94), (0.5 * s, 1.56, 0.78)], 0.09, "head", hide, SKIN)
        for i in range(5):
            at, n, w = m.pick((1.0 * s, 1.45 - 0.05 * i, 0.55 - 0.13 * i))
            m.horn([at - n * 0.04, at + n * 0.14 + [0, 0.06, -0.04], at + n * 0.2 + [0, 0.17, -0.12]], 0.06, "hrud", tusk * 0.55, SKIN, 10, 7)
        for n, pts in (("p", fr), ("z", ba)):
            q = np.array(pts[4]) * [s, 1, 1]
            for k in (-1, 1):
                m.block((0.11, 0.14, 0.24), 0.03, f"{n}3_{S_}", (R.from_euler("y", 0.15 * k), q + [0.06 * k, 0.015, 0.02]), char, STONE, taper=0.7)
    m.save(out, {})


# --- poutník z řeky ---

def poutnik(out):
    fr = [(0.52, 0.42, 0.52), (0.78, 0.36, 0.72), (0.86, 0.1, 0.86), (0.88, 0.05, 1.02)]
    ba = [(0.48, 0.4, -0.58), (0.7, 0.32, -0.74), (0.76, 0.1, -0.84), (0.78, 0.05, -0.72)]
    m = Zver([("pelvis", "Root", (0, 0.5, -0.4), (0, 0.5, 0)), ("hrud", "pelvis", (0, 0.5, 0.1), (0, 0.5, 0.6)), ("krk", "hrud", (0, 0.45, 0.72), (0, 0.62, 1.05)),
              ("head", "krk", (0, 0.66, 1.1), (0, 0.6, 1.45)), ("ocas", "pelvis", (0, 0.35, -0.9), (0, 0.2, -1.3))] + legs(fr, ba), 3)
    skin, shell, moss = np.array([0.07, 0.115, 0.095]), np.array([0.13, 0.115, 0.085]), np.array([0.05, 0.1, 0.028])
    S = [("hrud", (0, 0.42, -0.5), 0.36, (0, 0.42, 0.42), 0.4, (1.35, 0.7, 1)), ("krk", (0, 0.42, 0.7), 0.2, (0, 0.6, 1.02), 0.15), ("head", (0, 0.66, 1.1), 0.19, (0, 0.62, 1.3), 0.15, (1.1, 0.9, 1)),
         ("head", (0, 0.58, 1.36), 0.12, (0, 0.55, 1.45), 0.09), ("ocas", (0, 0.35, -0.85), 0.13, (0, 0.14, -1.35), 0.03)]
    for n, pts, r in (("p", fr, (0.2, 0.15, 0.12, 0.12)), ("z", ba, (0.2, 0.15, 0.12, 0.12))):
        for i in range(3):
            S.append((f"{n}{i}_l", pts[i], r[i], pts[i + 1], r[i + 1]))
    m.flesh(S, 0.035, lambda v, n: skin * (0.8 + 0.7 * np.clip(-n[:, 1:2], 0, 1)), LEATHER, blend=22, rough=0.008, freq=5)
    # krunýř ze štítků
    g = np.random.default_rng(4)
    dome = lambda x, z: 0.5 + 0.72 * np.maximum(0, 1 - (x / 0.92) ** 2 - ((z + 0.05) / 1.12) ** 2) ** 0.55
    m.lathe([(0.0001, 0.6), (0.4, 0.55), (0.7, 0.38), (0.88, 0.12), (0.95, -0.02), (0.86, -0.1), (0.5, -0.12)], 30, "hrud", (I, np.array([0, 0.54, -0.05])), shell * 0.45, STONE, squash=(1, 1.2))
    cells = [(0, 0.62), (0, 0.18), (0, -0.28), (0, -0.72)] + [(s * 0.45, z) for s in (-1, 1) for z in (0.42, -0.04, -0.5)] + [(s * 0.76, z) for s in (-1, 1) for z in (0.2, -0.3)]
    for i, (x, z) in enumerate(cells):
        y = dome(x, z) + 0.02
        n = unit(np.array([x * 1.1, 0.75, (z + 0.05) * 0.75]))
        r = 0.27 if abs(x) < 0.6 else 0.2
        m.lathe([(0.0001, 0.17), (r * 0.35, 0.15), (r * 0.72, 0.085), (r, 0.01), (r * 1.02, -0.08)], 6, "hrud", (turn(np.array([0, 1.0, 0]), n) * R.from_euler("y", 0.52), np.array([x, y - 0.06, z])), shell * g.uniform(0.8, 1.4), STONE, hard=True)
        for k in range(70):
            a, q = g.uniform(0, 6.28), r * g.uniform(0, 1) ** 0.5
            p = np.array([x + np.sin(a) * q, 0, z + np.cos(a) * q])
            if noise3(p[None] * 1.7, 3)[0] > -0.05:
                p[1] = dome(p[0], p[2]) + 0.09 - 0.1 * (q / r) ** 2
                m.tufts(p[None], n[None], m.bw(1, hrud=1.0), [g.normal() * 0.4, 0.9, g.normal() * 0.4], 0.075, 0.016, moss * g.uniform(0.6, 1.8), rng=g)
    for i in range(16):
        a = 2 * np.pi * i / 16
        p = np.array([np.sin(a) * 0.92, 0.55, np.cos(a) * 1.1 - 0.05])
        d = unit(np.array([np.sin(a), -0.15, np.cos(a) * 1.1]))
        m.lathe([(0.0001, 0.17), (0.09, 0.07), (0.13, -0.06)], 5, "hrud", (turn(np.array([0, 1.0, 0]), d), p), shell * g.uniform(0.7, 1.2), STONE, squash=(1.2, 0.5), hard=True)
    # svítící lekníny a houby
    for x, z, h, r in ((0.12, 0.05, 0.3, 0.13), (-0.2, 0.32, 0.2, 0.1), (-0.08, -0.35, 0.34, 0.15), (0.34, -0.38, 0.22, 0.11), (-0.42, -0.2, 0.2, 0.1), (0.3, 0.42, 0.18, 0.08), (0.02, -0.7, 0.2, 0.09)):
        y = dome(x, z) + 0.05
        m.tube([(x, y - 0.05, z), (x + 0.03, y + h * 0.6, z), (x, y + h, z)], [0.024, 0.02, 0.018], "hrud", [0.4, 0.5, 0.42], SKIN, 6)
        m.lathe([(0.0001, r * 0.62), (r * 0.6, r * 0.45), (r, 0.0), (r * 0.4, 0.0)], 12, "hrud", (I, np.array([x, y + h, z])), [0.01, 0.42, 0.2], GLOW)
    for s in (-1, 1):
        S_ = "l" if s > 0 else "r"
        m.ball((0.15 * s, 0.74, 1.27), 0.042, "head", [0.6, 0.75, 0.1], GLOW, 8)
        m.horn([(0.08 * s, 0.82, 1.18), (0.13 * s, 1.0, 1.2), (0.2 * s, 1.08, 1.3)], 0.022, "head", skin * 1.4, LEATHER, tip=0.3)
        m.ball((0.2 * s, 1.09, 1.32), 0.035, "head", [0.01, 0.42, 0.2], GLOW, 7)
        for n, pts in (("p", fr), ("z", ba)):
            for k in (-1, 0, 1):
                q = np.array(pts[3]) * [s, 1, 1] + [0.07 * k, 0.0, 0.07]
                m.horn([q, q + [0.01 * k, 0.01, 0.08], q + [0.02 * k, -0.04, 0.13]], 0.032, f"{n}2_{S_}", [0.3, 0.27, 0.2], SKIN, 6, 6)
        for i in range(5):
            m.tube([(0.05 * s * i - 0.02, 0.47, 1.4 - 0.05 * i), (0.05 * s * i, 0.36, 1.44 - 0.05 * i), (0.05 * s * i + 0.02, 0.24 + 0.02 * i, 1.4 - 0.05 * i)], [0.014, 0.01, 0.003], "head", moss * 1.3, HAIR, 5)
    m.save(out, {})


# --- obléhací stroj ---

def beran(out):
    m = Zver([("pelvis", "Root", (0, 0.6, 0), (0, 0.6, 0.5)), ("hlaven", "pelvis", (0, 1.0, 0), (0, 1.35, 0.9))] + [(f"kolo{i}_l", "pelvis", (0.62, 0.4 if i == 0 else 0.33, z), (0.8, 0.4, z)) for i, z in enumerate((-0.36, 0.5))], 2)
    wood, iron = np.array([0.1, 0.06, 0.035]), np.array([0.085, 0.085, 0.1])
    for x in (-0.3, 0.0, 0.3):
        m.block((0.27, 0.13, 1.6), 0.02, "pelvis", (I, np.array([x, 0.52, 0.0])), wood * m.rng.uniform(0.8, 1.3), LEATHER)
    for z in (-0.72, -0.05, 0.7):
        m.block((0.98, 0.09, 0.13), 0.015, "pelvis", (I, np.array([0, 0.6, z])), iron, METAL)
    for s in (-1, 1):
        S_ = "l" if s > 0 else "r"
        m.block((0.09, 0.42, 1.25), 0.025, "pelvis", (R.from_euler("z", -0.12 * s), np.array([0.47 * s, 0.82, -0.02])), [0.4, 0.4, 0.42], TEAM, taper=0.75)
        m.block((0.11, 0.07, 1.32), 0.015, "pelvis", (R.from_euler("z", -0.12 * s), np.array([0.455 * s, 1.03, -0.02])), GOLD, METAL)
        for z in (-0.45, -0.02, 0.4):
            m.ball((0.525 * s, 0.86, z), 0.035, "pelvis", GOLD, METAL, 8)
        # kola s loukotěmi
        for i, (z, r) in enumerate(((-0.36, 0.44), (0.52, 0.35))):
            c, q = np.array([0.66 * s, r, z]), R.from_euler("z", 90, degrees=True)
            k = f"kolo{i}_{S_}"
            m.lathe([(r * 0.8, -0.055), (r * 0.97, -0.065), (r, -0.05), (r, 0.05), (r * 0.97, 0.065), (r * 0.8, 0.055), (r * 0.8, -0.055)], 24, k, (q, c), wood * 0.9, LEATHER)
            m.lathe([(r * 0.985, -0.045), (r * 1.035, -0.04), (r * 1.035, 0.04), (r * 0.985, 0.045)], 24, k, (q, c), iron, METAL)
            for j in range(8):
                a = 2 * np.pi * j / 8 + 0.2
                m.block((0.055, r * 0.85, 0.065), 0.01, k, (R.from_euler("x", a), c + R.from_euler("x", a).apply([0, r * 0.43, 0])), wood, LEATHER)
                m.block((0.05, 0.09, 0.07), 0.01, k, (R.from_euler("x", a), c + R.from_euler("x", a).apply([0, r * 1.06, 0])), iron, METAL, taper=0.5)
            m.lathe([(0.0001, -0.12), (0.075, -0.09), (0.095, 0.0), (0.075, 0.09), (0.0001, 0.12)], 12, k, (q, c), GOLD, METAL)
    # hlaveň s beraní hlavou
    ax = unit(np.array([0, 0.42, 1.0]))
    q = turn(np.array([0, 1.0, 0]), ax)
    c = np.array([0, 1.02, -0.1])
    m.lathe([(0.0001, -0.62), (0.16, -0.58), (0.27, -0.42), (0.29, -0.15), (0.24, 0.1), (0.21, 0.5), (0.2, 0.72), (0.27, 0.78), (0.28, 0.93), (0.19, 0.95), (0.17, 0.7), (0.0001, 0.6)], 22, "hlaven", (q, c), iron * 1.1, METAL)
    m.lathe([(0.0001, 0.77), (0.165, 0.72)], 16, "hlaven", (q, c), [1, 1, 1], GLOW)
    for y, r in ((-0.34, 0.295), (0.02, 0.27), (0.36, 0.232)):
        m.lathe([(r * 0.95, y - 0.05), (r * 1.06, y - 0.04), (r * 1.06, y + 0.04), (r * 0.95, y + 0.05)], 22, "hlaven", (q, c), GOLD, METAL)
        for i in range(5):
            a = -1.0 + 0.5 * i
            m.block((0.05, 0.13, 0.02), 0.005, "hlaven", (q * R.from_euler("y", a + np.pi), c + q.apply([np.sin(a + np.pi) * r * 0.98, y + 0.15, np.cos(a + np.pi) * r * 0.98])), [1, 1, 1], GLOW)
    for s in (-1, 1):
        p = c + q.apply([0.24 * s, 0.86, -0.06])
        m.horn([p, p + [0.2 * s, 0.17, -0.1], p + [0.36 * s, 0.02, -0.18], p + [0.32 * s, -0.17, 0.0], p + [0.2 * s, -0.12, 0.14]], 0.085, "hlaven", np.array([0.32, 0.25, 0.16]), SKIN, 22, 9, rings=0.07)
        m.block((0.1, 0.5, 0.16), 0.02, "pelvis", (R.from_euler("z", 0.1 * s), np.array([0.32 * s, 0.86, -0.1])), wood * 1.2, LEATHER)
        m.lathe([(0.0001, 0.05), (0.08, 0.04), (0.09, -0.04)], 10, "pelvis", (R.from_euler("z", -90 * s, degrees=True), np.array([0.39 * s, 1.03, -0.1])), GOLD, METAL)
    # štít vpředu, řetězy, prapor vzadu
    for x in (-0.36, 0.0, 0.36):
        m.block((0.34, 0.36, 0.06), 0.015, "pelvis", (R.from_euler("x", -0.25), np.array([x, 0.68, 0.83])), iron, METAL)
        m.lathe([(0.05, 0.0), (0.0001, 0.2)], 6, "pelvis", (R.from_euler("x", 1.35), np.array([x, 0.62, 0.87])), [0.3, 0.3, 0.32], METAL, hard=True)
    m.tube([(0, 0.6, -0.76), (0, 1.3, -0.86), (0, 1.95, -0.94)], [0.028, 0.025, 0.02], "pelvis", wood, LEATHER)
    m.tube([(-0.25, 1.86, -0.93), (0.25, 1.86, -0.93)], [0.018, 0.018], "pelvis", GOLD, METAL)
    g = np.array([[[x * (1 - 0.12 * t), 1.85 - 0.72 * t - 0.1 * t * (1 - abs(x) / 0.24), -0.95 - 0.06 * np.sin(x * 9 + t * 4) - 0.1 * t] for x in np.linspace(-0.24, 0.24, 7)] for t in np.linspace(0, 1, 8)])
    m.sheet(g, lambda p, t, u: m.bw(len(p), pelvis=1.0), [0.4, 0.4, 0.42], TEAM)
    m.crystal((0, 1.95, -0.94), (0, 1, 0), 0.24, 0.06, "pelvis", [1, 1, 1])
    m.save(out, {})


# --- Lekron ---

def lekron(out):
    m = Hero(muscle="max", weight="max", age=0.5, height=2.25, arms=2.1, legs=1.65, torso=1.6, neck=1.9, head=0.92, hands=1.75, seed=12)
    b, H, q = m.b, m.H, m.rng
    rock, pale, iron = np.array([0.075, 0.062, 0.06]), np.array([0.14, 0.12, 0.115]), np.array([0.05, 0.048, 0.055])
    hot = [1.0, 0.16, 0.012]
    skin = m.v[:13380]
    m.body(rock * 1.2 * b.cavity(12)[:13380, None], 8)

    def slab(k, size, lift=0.02, color=None, tilt=0.25):
        """Kamenná deska přirostlá na povrchu těla."""
        n = unit(b.n[k] + q.normal(0, tilt, 3))
        R_ = turn(np.array([0, 0, 1.0]), n) * R.from_euler("z", q.uniform(0, 6.28))
        s = np.array([q.uniform(0.7, 1.25), q.uniform(0.7, 1.25), q.uniform(0.4, 0.65)]) * size
        n0 = len(m.parts)
        m.block(s, size * 0.13, "spine_03", (R_, skin[k] + b.n[k] * lift), (rock if color is None else color) * q.uniform(0.75, 1.45), STONE, taper=0.82)
        m.parts[-1][3] = np.repeat(b.W[k][None], len(m.parts[-1][0]), 0)

    def cover(mask, count, size, gap, lift=0.02):
        ids = np.where(mask[:13380])[0]
        done = []
        for k in q.permutation(ids):
            if len(done) >= count:
                break
            if all(np.linalg.norm(skin[k] - skin[j]) > gap for j in done):
                done.append(k)
                slab(k, size * q.uniform(0.75, 1.25), lift)
    torso = (m.arm < 0.35) & (m.neck < 0.3) & (m.Y > m.waist)
    cover(torso & (m.Z < 0.02), 34, 0.17, 0.115)
    cover(torso & (np.abs(m.X) > 0.15), 16, 0.13, 0.11)
    for s in "lr":
        side = 1 if s == "l" else -1
        t = m.along(s)
        cover((t > 0.15) & (t < 0.9), 12, 0.12, 0.1)
        cover((t > 1.1) & (t < 1.8), 16, 0.135, 0.09, 0.03)
        cover((m.hand > 0.6) & (m.X * side > 0) & (b.n[:, 1] > 0.2), 9, 0.05, 0.045, 0.006)
        cover((m.legs > 0.5) & (m.X * side > 0) & (m.Y > 0.12) & (m.Y < m.waist - 0.25), 30, 0.125, 0.1)
        # ramena jako skály s rozžhaveným krystalem
        c = H["upperarm_" + s] + [0.03 * side, 0.06, -0.02]
        for i in range(8):
            d = unit(np.array([side * q.uniform(0.1, 1), q.uniform(0.35, 1.1), q.uniform(-0.9, 0.9)]))
            m.block(np.array([0.2, 0.24, 0.18]) * q.uniform(0.7, 1.2), 0.03, "upperarm_" + s, (turn(np.array([0, 1.0, 0]), d), c + d * 0.13), pale * q.uniform(0.6, 1.1), STONE, taper=0.6)
        for i in range(4):
            d = unit(np.array([side * (0.2 + 0.25 * i), 1.0, 0.35 - 0.25 * i]))
            qq = turn(np.array([0, 1.0, 0]), d)
            m.lathe([(0.05, 0.0), (0.055, 0.12), (0.03, 0.26), (0.0001, 0.34 - 0.03 * i)], 6, "upperarm_" + s, (qq, c + d * 0.14 + [0, 0, 0.02]), hot if i % 2 == 0 else iron, GLOW if i % 2 == 0 else STONE, hard=True)
        # okovy s řetězem
        w, e = H["hand_" + s], H["lowerarm_" + s]
        d = unit(e - w)
        qq = turn(np.array([0, 1.0, 0]), d)
        m.lathe([(0.115, 0.03), (0.15, 0.035), (0.155, 0.13), (0.12, 0.14)], 14, "lowerarm_" + s, (qq, w), iron * 1.6, METAL)
        for i in range(6):
            a = i * np.pi / 3
            m.ball(w + d * 0.085 + qq.apply([np.sin(a) * 0.155, 0, np.cos(a) * 0.155]), 0.018, "lowerarm_" + s, GOLD, METAL, 7)
        p0 = w + d * 0.08 + [0.0, -0.15, 0]
        for i in range(5):
            m.lathe([(0.022, -0.012), (0.036, 0.0), (0.022, 0.012)], 10, "lowerarm_" + s, (R.from_euler("y", i * np.pi / 2) * R.from_euler("x", 90, degrees=True), p0 - [0, 0.055 * i, 0]), iron * 1.8, METAL, squash=(0.75, 1.2))
    # pec v hrudi
    fz = m.Z[(np.abs(m.X) < 0.08) & (np.abs(m.Y - H["spine_03"][1] - 0.02) < 0.05) & (m.arm < 0.3)].max()
    c = np.array([0, H["spine_03"][1] + 0.02, fz + 0.015])
    m.lathe([(0.0001, 0.02), (0.13, 0.018), (0.17, -0.02)], 20, "spine_03", (FRONT, c), hot, GLOW)
    m.lathe([(0.15, 0.0), (0.165, 0.06), (0.21, 0.055), (0.225, -0.05)], 20, "spine_03", (FRONT, c), iron * 1.5, METAL)
    for x in (-0.09, -0.03, 0.03, 0.09):
        h = 2 * np.sqrt(0.16 ** 2 - x * x)
        m.block((0.02, h, 0.022), 0.005, "spine_03", (I, c + [x, 0, 0.045]), iron, METAL)
    for i in range(9):
        a = 2 * np.pi * i / 9
        m.block((0.06, 0.1, 0.06), 0.012, "spine_03", (R.from_euler("z", -a), c + [np.sin(a) * 0.215, np.cos(a) * 0.215, 0.03]), pale * q.uniform(0.6, 1.0), STONE, taper=0.7)
    # hlava: obočí ze skály, rohy, vousy z popela a žáru
    face, bz = m.hc, m.ex["l"][2]
    for s in (-1, 1):
        e = m.ex["l" if s > 0 else "r"]
        m.ball(e + [0, 0, 0.004], 0.021, "head", [1.0, 0.3, 0.02], GLOW, 8)
        m.block((0.085, 0.05, 0.07), 0.014, "head", (R.from_euler("z", 0.3 * s), e + [0.006 * s, 0.038, 0.014]), pale, STONE)
        m.block((0.06, 0.06, 0.06), 0.014, "head", (R.from_euler("z", -0.4 * s), e + [0.028 * s, -0.045, -0.002]), rock * 1.6, STONE)
        from scipy.interpolate import CubicSpline
        k = CubicSpline(np.linspace(0, 1, 4), np.array([[0.075 * s, m.ey + 0.1, bz - 0.09], [0.24 * s, m.ey + 0.17, bz - 0.13], [0.34 * s, m.ey + 0.33, bz - 0.04], [0.29 * s, m.ey + 0.5, bz + 0.08]]))
        T = np.linspace(0, 1, 22)
        m.tube(k(T), 0.062 * (1 - T) ** 0.7 * (1 + 0.07 * np.sin(T * 70)) + 0.002, "head", iron * 1.3, STONE, 9)
    m.block((0.045, 0.1, 0.06), 0.014, "head", (I, np.array([0, m.ey - 0.035, bz + 0.03])), pale * 0.9, STONE, taper=0.6)
    for i in range(7):
        a = -1.2 + 0.4 * i
        m.block((0.075, 0.09, 0.07), 0.018, "head", (R.from_euler("yx", [a, -0.3]), np.array([np.sin(a) * 0.085, m.ey + 0.115 + 0.02 * np.cos(a), bz - 0.085 + np.cos(a) * 0.075])), rock * q.uniform(1.0, 1.7), STONE, taper=0.65)
    chin = np.where((m.head[:13380] > 0.6) & (m.Y[:13380] < m.ey - 0.06) & (m.Z[:13380] > bz - 0.09))[0]
    for col, n, L, mat, wd in ((rock * 0.7, 300, 0.24, HAIR, 0.016), (np.array(hot), 70, 0.22, GLOW, 0.011)):
        p = q.choice(chin, n)
        m.tufts(skin[p], b.n[p], m.bw(n, head=1.0), [0, -1, 0.3], L, wd, col, rng=q, mat=mat, spread=0.2)
    # kovářská zástěra a pás
    rx, rz, cz, Y = m.belt([0.05, 0.03, 0.022], half=0.075, buckle=GOLD, gem=hot)
    r = max(rx, rz) * 0.98
    m.panel(-0.85, 0.85, 0.82, [0.06, 0.034, 0.024], LEATHER, r=r, flare=0.12, rag=0.16, seed=2, ember=[0.9, 0.12, 0.0], thick=0.02)
    m.panel(0.8, 2.3, 0.45, [0.045, 0.028, 0.022], LEATHER, r=r, flare=0.12, rag=0.18, seed=3, thick=0.02); m.panel(-2.3, -0.8, 0.45, [0.045, 0.028, 0.022], LEATHER, r=r, flare=0.12, rag=0.18, seed=4, thick=0.02)
    m.panel(2.2, 4.08, 0.6, [0.045, 0.028, 0.022], LEATHER, r=r, flare=0.12, rag=0.2, seed=5, thick=0.02)
    # kladivo: násada, rozžhavená hlava s hrotem
    W = H["zbran"]
    m.lathe([(0.034, -0.45), (0.04, -0.44), (0.034, 0.3), (0.036, 1.05)], 9, "zbran", (I, W), iron * 1.2, METAL)
    m.lathe([(0.0001, -0.56), (0.055, -0.5), (0.055, -0.43), (0.03, -0.41)], 8, "zbran", (I, W), GOLD, METAL)
    k = W + [0, 1.02, 0]
    m.block((0.33, 0.32, 0.4), 0.04, "zbran", (I, k), iron * 1.25, METAL)
    for z in (-1, 1):
        m.block((0.4, 0.4, 0.17), 0.05, "zbran", (I, k + [0, 0, 0.25 * z]), pale * 0.8, STONE)
        m.block((0.29, 0.29, 0.03), 0.008, "zbran", (I, k + [0, 0, 0.34 * z]), hot, GLOW)
    for x in (-1, 1):
        for y in (-0.08, 0.08):
            m.block((0.02, 0.035, 0.32), 0.004, "zbran", (I, k + [0.168 * x, y, 0]), hot, GLOW)
    m.lathe([(0.07, 0.16), (0.055, 0.24), (0.0001, 0.42)], 6, "zbran", (I, k), iron * 1.4, METAL, hard=True)
    m.finish(out, TWO, grip=("r", "l"))


VSE = {"lekron": lekron, "vlk": vlk, "jelen": jelen, "kanec": kanec, "poutnik": poutnik, "beran": beran}

if __name__ == "__main__":
    for n in sys.argv[2:] or VSE:
        VSE[n](f"{sys.argv[1]}/{n}.glb")
