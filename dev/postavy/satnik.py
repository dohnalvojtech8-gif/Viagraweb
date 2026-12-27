"""Díly, ze kterých se skládají hrdinové: kalhoty, boty, kabáty, zbroj, vlasy, zbraně a sady pohybů."""
import numpy as np
from telo import *

M = "macrodetails/"
FINGERS = ("hand", "thumb", "index", "middle", "ring", "pinky")
IRON, STEEL, GOLD, WOOD = [0.085, 0.083, 0.095], [0.17, 0.17, 0.185], [0.42, 0.27, 0.09], [0.08, 0.05, 0.03]
BROWN, BLACK = [0.07, 0.045, 0.03], [0.022, 0.02, 0.026]
I = R.identity()
FRONT = R.from_euler("x", 90, degrees=True)


class Hero(Model):
    def __init__(self, sex="male", muscle="average", weight="average", age=0.3, height=1.95, race="caucasian", arms=1.2, legs=1.08, torso=1.05, neck=1.0,
                 head=1.1, hands=1.22, extra=None, lift=0.0, seed=3, eye_glow=None):
        t = {M + f"{race}-{sex}-young": 1 - age, M + f"{race}-{sex}-old": age, M + f"universal-{sex}-young-{muscle}muscle-{weight}weight": 1.0}
        t.update(extra or {})
        b = Body(t, height)
        if lift:
            b.v = b.v + [0, lift, 0]
            for d in (b.head, b.tail, b.joint):
                for k in d:
                    if k != "Root":
                        d[k] = d[k] + [0, lift, 0]
        b.thicken(["upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r"], arms)
        b.thicken(["thigh_l", "thigh_r", "calf_l", "calf_r"], legs)
        b.thicken(["spine_02", "spine_03", "clavicle_l", "clavicle_r"], torso)
        b.thicken(["neck_01"], neck)
        hc0 = b.head["head"].copy()
        b.swell(["head"], head, hc0)
        for s in "lr":
            b.swell([x for x in b.bones if x[-2:] == "_" + s and x.split("_")[0] in FINGERS], hands, b.head["hand_" + s])
        super().__init__(b)
        self.H = b.head
        self.rng = np.random.default_rng(seed)
        self.ex = {s: b.v[(slice(14598, 14670) if s == "l" else slice(14670, 14742))].mean(0) for s in "lr"}
        for s, z in (("l", "zbran_l"), ("r", "zbran")):
            b.add_bone(z, "hand_" + s, self.H["hand_" + s] * 0.45 + self.H["middle_01_" + s] * 0.55 + b.palm(s) * 0.045)
        self.masks()

    def masks(self):
        b = self.b
        self.v = v = b.v
        self.X, self.Y, self.Z = v.T
        self.cover, self.under = np.zeros(len(v), bool), -1
        g = lambda *n: b.weight(*[x for x in b.bones if x.split("_")[0] in n])
        self.arm, self.hand, self.legs = g("upperarm", "lowerarm", *FINGERS), g(*FINGERS), g("thigh", "calf", "foot", "ball")
        self.head, self.neck = b.weight("head"), b.weight("neck_01") + b.weight("head")
        self.waist, self.knee, self.hc = self.H["pelvis"][1] + 0.1, self.H["calf_l"][1], self.H["head"]
        self.ey = self.ex["l"][1]
        self.ear = self.ex["l"][2] - 0.095
        self.W = self.H["zbran"], self.H["zbran_l"]

    def along(self, s):
        """Kde na paži vrchol leží: 0 rameno, 1 loket, 2 zápěstí."""
        H, v = self.H, self.v
        a, e, h = H["upperarm_" + s], H["lowerarm_" + s], H["hand_" + s]
        t1 = (v - a) @ (e - a) / ((e - a) @ (e - a))
        t2 = (v - e) @ (h - e) / ((h - e) @ (h - e))
        out = np.where(t2 > 0, 1 + t2, np.minimum(t1, 1.0))
        return np.where((self.arm > 0.3) & (np.sign(self.X) == np.sign(a[0])), out, -9)

    # --- tělo ---

    def skin(self, color, keep=None, brow=(0.07, 0.04, 0.025), eyes=(0.03, 0.05, 0.06), shade=0.7, lips=None, glow=None, cavity=9.0, mat=SKIN):
        b, v = self.b, self.v
        c = np.tile(np.array(color, float), (len(v), 1)) * b.cavity(cavity)[:, None]
        for s in "lr":
            e = self.ex[s]
            d = np.linalg.norm((v - e) * [1, 1.5, 0.6], axis=1)
            c *= (1 - shade * np.exp(-(d / 0.022) ** 2))[:, None]
            if brow is not None:
                k = 0.8 * np.exp(-(((self.X - e[0]) / 0.03) ** 2 + ((self.Y - e[1] - 0.027) / 0.008) ** 2)) * (self.Z > self.hc[2]) * (self.head > 0.5)
                c = c * (1 - k[:, None]) + np.array(brow) * k[:, None]
        if lips is not None:
            k = 0.7 * np.exp(-((self.X / 0.024) ** 2 + ((self.Y - self.ey + 0.083) / 0.009) ** 2)) * (self.Z > self.hc[2]) * (self.head > 0.5)
            c = c * (1 - k[:, None]) + np.array(lips) * k[:, None]
        self.tone = c
        self.under = len(self.parts)
        self.body(c[:13380], mat, keep)
        for s in "lr":
            e = self.ex[s]
            if glow is not None:
                self.ball(e + [0, 0, 0.004], 0.014, "head", glow if np.ndim(glow) == 1 else glow["lr".index(s)], GLOW)
            else:
                self.ball(e, 0.0135, "head", [0.72, 0.7, 0.66], SKIN)
                self.lathe([(0.0001, 0.0), (0.0065, 0.0)], 8, "head", (FRONT, e + [0, 0, 0.014]), eyes, METAL)

    def ball(self, at, r, bone, color, mat, n=10, squash=1.0):
        a = np.linspace(0.02, np.pi - 0.02, 7)
        self.lathe([(np.sin(x) * r, np.cos(x) * r * squash) for x in a], n, bone, (I, np.array(at, float)), color, mat)

    def tube(self, pts, rad, bone, color, mat, sides=8):
        """Trubka podél bodů: rohy, větve, řetězy, copy."""
        pts, rad = np.array(pts, float), np.array(rad, float)
        n = len(pts)
        vv = []
        a1 = None
        for i in range(n):
            d = unit(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)])
            if a1 is None:
                a1 = np.cross(d, [0.31, 0.2, 0.93])
            a1 = unit(a1 - d * (a1 @ d))
            a2 = np.cross(d, a1)
            q = np.arange(sides) * 2 * np.pi / sides
            vv.append(pts[i] + (np.outer(np.cos(q), a1) + np.outer(np.sin(q), a2)) * rad[i])
        vv = np.vstack(vv)
        f = np.array([[i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j] for i in range(n - 1) for j in range(sides)])
        c = np.asarray(color, float)
        if c.ndim == 2:
            c = np.repeat(c, sides, 0)
        w = np.repeat(bone, sides, 0) if isinstance(bone, np.ndarray) else bone
        self.raw(vv, f, w, c, mat)

    def near(self, p):
        """Váhy kostí nejbližších bodů těla."""
        from scipy.spatial import cKDTree
        if not hasattr(self, "_tree"):
            self._tree = cKDTree(self.v[:13380])
        return self.b.W[self._tree.query(np.atleast_2d(p))[1]]

    # --- oblečení ---

    def pants(self, color, off=0.018, mat=CLOTH, soft=6, low=0.3):
        m = (self.Y < self.waist) & (self.arm < 0.3) & (self.Y > low)
        self.cover |= m
        self.shell(m, off, color, mat, soft=soft)

    def boots(self, color, top=-0.05, cuff=None, straps=(), strap_color=(0.04, 0.026, 0.02), mat=LEATHER, off=0.026):
        L = self.legs > 0.5
        self.shell((self.Y < self.knee + top) & L, off, color, mat, soft=10, thick=0.03)
        if cuff is not None:
            self.shell((self.Y < self.knee + top + 0.03) & (self.Y > self.knee + top - 0.1) & L, off + 0.018, cuff, mat, soft=3, thick=0.03)
        for y in straps:
            self.shell((np.abs(self.Y - y) < 0.024) & L, off + 0.012, strap_color, LEATHER, soft=3)
        self.shell((self.Y < 0.05) & L, off + 0.007, [0.03, 0.02, 0.015], LEATHER, soft=2)

    def gloves(self, color, mat=LEATHER, off=0.01):
        self.cover |= self.hand > 0.3
        self.shell(self.hand > 0.3, off, color, mat, soft=1, rim=False)

    def shirt(self, color, off=0.022, sleeve=-1.0, mat=CLOTH, soft=6, low=None, neck=0.5, open_=0.0, mask=None):
        """Horní díl. sleeve: -9 bez rukávů, 1 k lokti, 2 k zápěstí. open_ nechá odkrytou hruď."""
        m = (self.Y > (self.waist - 0.06 if low is None else low)) & (self.neck < neck) & (self.legs < 0.6)
        a = np.maximum(self.along("l"), self.along("r"))
        m &= (a < sleeve) & (self.hand < 0.5) if sleeve > -5 else self.arm < 0.45
        if open_:
            m &= ~((np.abs(self.X) < open_ + np.clip(self.Y - self.waist, 0, 1) * 0.12) & (self.Z > 0))
        if mask is not None:
            m &= mask
        self.cover |= m
        return self.shell(m, off, color, mat, soft=soft)

    def bracers(self, color, a=1.3, z=1.95, trim=None, mat=LEATHER, off=0.022, sides="lr"):
        for s in sides:
            t = self.along(s)
            self.shell((t > a) & (t < z), off, color, mat, soft=5, thick=0.022)
            if trim is not None:
                for q in (a + 0.05, z - 0.05):
                    self.shell(np.abs(t - q) < 0.055, off + 0.011, trim, METAL, soft=3, thick=0.018)

    def belt(self, color=BROWN, y=0.0, half=0.05, extra=0.05, buckle=GOLD, mat=LEATHER, gem=None):
        Y = self.waist + y
        ring = (np.abs(self.Y - Y) < 0.04) & (self.arm < 0.3)
        rx = np.abs(self.X[ring]).max() + extra
        z0, z1 = self.Z[ring].min(), self.Z[ring].max()
        rz, cz = (z1 - z0) / 2 + extra, (z0 + z1) / 2
        self.lathe([(0.94, -half), (1.0, -half * 0.8), (1.0, half * 0.8), (0.94, half)], 28, "pelvis" if y < 0.12 else "spine_01", (I, np.array([0, Y, cz])), color, mat, squash=(rx, rz))
        if buckle is not None:
            self.block((half * 2.1, half * 2.0, 0.022), 0.008, "pelvis", (I, np.array([0, Y, cz + rz + 0.004])), buckle, METAL)
            self.block((half * 1.1, half * 1.0, 0.026), 0.006, "pelvis", (I, np.array([0, Y, cz + rz + 0.007])), gem or color, GLOW if gem else mat)
        self.ring = rx, rz, cz, Y
        return rx, rz, cz, Y

    def pouch(self, a, color=BROWN, size=(0.09, 0.1, 0.06), y=-0.04):
        rx, rz, cz, Y = self.ring
        at = np.array([np.sin(a) * (rx + 0.015), Y + y, cz + np.cos(a) * (rz + 0.015)])
        self.block(size, 0.02, "pelvis", (R.from_euler("y", a), at), color, LEATHER)
        self.block((size[0] * 1.05, size[1] * 0.4, size[2] * 1.1), 0.012, "pelvis", (R.from_euler("y", a), at + [0, size[1] * 0.33, 0]), np.array(color) * 0.7, LEATHER)

    def strap(self, side="l", color=BROWN, off=0.03, half=0.034, to=-0.2):
        s = 1 if side == "l" else -1
        c0 = self.H["clavicle_" + side] + [0.1 * s, 0.03, 0]
        c1 = self.H["pelvis"] + [to * s, 0.2, 0]
        d = unit((c1 - c0) * [1, 1, 0])
        q = np.abs((self.v - c0) @ np.array([-d[1], d[0], 0]))
        self.shell((q < half) & (self.arm < 0.35) & (self.Y > self.waist) & (self.neck < 0.3), off, color, LEATHER, soft=2, thick=0.02)

    def legw(self, p, k, narrow=0.24):
        x = self.bw(len(p))
        left = np.clip(0.5 + p[:, 0] / narrow, 0, 1)
        B = self.b.bones
        x[:, B.index("thigh_l")], x[:, B.index("thigh_r")], x[:, B.index("pelvis")] = k * left, k * (1 - left), 1 - k
        return x

    def panel(self, a0, a1, low, color, mat=CLOTH, r=0.19, y=0.0, flare=0.14, n=17, rows=10, rag=0.1, seed=1, stiff=0.8, folds=1.0, ember=None, cz=0.0, thick=0.012, scallop=0, fade=0.35):
        """Díl sukně nebo šosu od pasu dolů mezi úhly a0 a a1 (0 je vpředu)."""
        q = np.random.default_rng(seed)
        ra = q.uniform(0, rag, n) + rag * 0.4 * np.abs(np.sin(np.arange(n) * 2.1 + seed))
        if scallop:
            ra = rag * np.abs(np.sin(np.linspace(0, np.pi * scallop, n)))
        A, T = np.linspace(a0, a1, n), np.linspace(0, 1, rows)
        g = np.zeros((rows, n, 3))
        for i, t in enumerate(T):
            rr = (r + flare * t ** 1.1) * (1 + folds * (0.07 * t * np.sin(A * 9 + seed) + 0.035 * t * np.sin(A * 21 + seed)))
            g[i] = np.stack([np.sin(A) * rr * 1.06, self.waist + y - (low - ra) * t, np.cos(A) * rr * 0.93 + cz], -1)
        t = np.repeat(T, n)
        c = color(g.reshape(-1, 3), t) if callable(color) else np.tile(np.array(color, float), (rows * n, 1))
        c = c * (1.12 - fade * t[:, None])
        if ember is not None:
            c = c + np.clip((t - 0.9) * 10, 0, 1)[:, None] * np.array(ember) * (q.random((rows * n, 1)) > 0.4)
        self.sheet(g, lambda p, t, u: self.legw(p, np.clip(t * 1.1 - 0.1, 0, stiff)), c, mat, thick=thick)

    def cape_bones(self, at, down=0.3, parent="spine_03", back=0.03):
        for i in range(4):
            self.b.add_bone("plast_%d" % i, parent if i == 0 else "plast_%d" % (i - 1), np.array(at) + [0, -down * i, -back * i])

    def capew(self, p, t, lock="spine_03"):
        x = self.bw(len(p))
        s = np.clip(t * 4.2 - 0.5, 0, 3)
        for i in range(4):
            x[:, self.b.bones.index("plast_%d" % i)] = np.clip(1 - np.abs(s - i), 0, 1)
        f = np.clip(1 - t * 6, 0, 1)[:, None]
        return x * (1 - f) + self.bw(len(p), **{lock: 1.0}) * f

    def cape(self, color, length=1.35, wide=0.2, spread=0.24, mat=TEAM, rag=0.2, seed=4, y=0.02, edge=None, rows=18, cols=23):
        """Plášť na vlastních kostech, hra ho nechá vlát."""
        H, q = self.H, np.random.default_rng(seed)
        back = self.Z[(np.abs(self.X) < 0.1) & (np.abs(self.Y - H["spine_03"][1] - 0.08) < 0.08)].min()
        self.cape_bones([0, H["spine_03"][1] + 0.08, back - 0.02], length / 4.2)
        ra = q.uniform(0, rag, cols) + rag * 0.3 * np.abs(np.sin(np.arange(cols) * 1.7))
        top = H["clavicle_l"][1] + y
        U, T = np.linspace(-1, 1, cols), np.linspace(0, 1, rows)
        g = np.zeros((rows, cols, 3))
        for i, t in enumerate(T):
            g[i] = np.stack([U * (wide + spread * t ** 0.7), top - (length - ra) * t - 0.05 * U * U * (1 - t),
                             back - 0.045 - 0.15 * t + 0.10 * U * U * (1 - 0.6 * t) + 0.03 * (0.4 + t) * np.sin(U * 13 + t * 1.5)], -1)
        t, u = np.repeat(T, cols), np.tile(U, rows)
        c = color(g.reshape(-1, 3), t) if callable(color) else np.tile(np.array(color, float), (rows * cols, 1))
        c = c * (1.0 - 0.35 * t[:, None])
        if edge is not None:
            c[np.abs(u) > 0.93] = edge
        self.sheet(g, lambda p, t, u: self.capew(p, t), c, mat)

    def collar(self, color, mat=CLOTH, r0=0.095, r1=0.2, drop=0.17, rag=0.05, up=0.045, thick=0.02, seed=2, folds=1.0):
        """Límec, šála nebo pelerína přes ramena."""
        q = np.random.default_rng(seed)
        nk, n, rows = self.H["neck_01"], 40, 9
        ra = q.uniform(0, rag, n)
        ra[-1] = ra[0]
        A = np.linspace(0, 2 * np.pi, n)
        g = np.zeros((rows, n, 3))
        for i, t in enumerate(np.linspace(0, 1, rows)):
            r = r0 + r1 * t ** 0.8 + 0.012 * np.sin(A * 8 + 1) * t * folds
            g[i] = np.stack([np.sin(A) * r * 1.12, nk[1] + up - (drop - ra) * t ** 1.4 - 0.02 * t, nk[2] + np.cos(A) * r * 0.86 + 0.01], -1)
        def w(p, t, u):
            x = self.bw(len(p))
            k = np.clip((np.abs(p[:, 0]) - 0.1) / 0.15, 0, 0.75) * np.clip(t * 1.5, 0, 1)
            B = self.b.bones
            x[:, B.index("clavicle_l")], x[:, B.index("clavicle_r")], x[:, B.index("spine_03")] = k * (p[:, 0] > 0), k * (p[:, 0] <= 0), 1 - k
            return x
        self.sheet(g, w, color(g.reshape(-1, 3), None) if callable(color) else color, mat, thick=thick)

    def hood(self, color, mat=CLOTH, deep=0.175, thick=0.02):
        rows, n = 15, 27
        g = np.zeros((rows, n, 3))
        cx = np.array([0, self.ey + 0.02, self.hc[2] + 0.02])
        for i in range(rows):
            t = i / (rows - 1)
            for j in range(n):
                u = j / (n - 1) * 2 - 1
                q, up = u * 1.95, np.cos(u * 1.95)
                rad = (0.158 + 0.02 * up) * (1 + 0.12 * np.exp(-((t - 0.02) / 0.1) ** 2))
                z = cx[2] + deep - 0.32 * t ** 0.9 - 0.05 * (1 - up) * (1 - t)
                y = cx[1] + up * rad * (1.0 - 0.32 * t ** 2.4) - max(-up, 0) * 0.05
                sh = 1 - 0.42 * max(t - 0.62, 0) / 0.38
                g[i, j] = [np.sin(q) * (0.132 + 0.02 * t) * sh * (1 + 0.1 * max(-up, 0)), y + 0.02 * np.exp(-(u / 0.16) ** 2) * (1 - t * 0.5) - 0.10 * max(t - 0.6, 0) / 0.4 * max(up, 0), z]
        w = lambda p, t, u: self.bw(len(p), head=0.85, spine_03=0.15)
        tint = (lambda a: color(a.reshape(-1, 3), None)) if callable(color) else (lambda a: color)
        self.sheet(g, w, tint(g), mat, thick=thick)
        back = g[-1]
        c0 = back.mean(0) + [0, -0.02, -0.03]
        gg = np.stack([back, back * 0.55 + c0 * 0.45 + [0, 0, -0.02], np.tile(c0 + [0, 0, -0.025], (n, 1))])
        self.sheet(gg, w, tint(gg), mat, thick=thick)

    def sleeve(self, s, color, wide=0.115, start=0.0, end=2.0, rag=0.1, mat=CLOTH, r0=0.078, seed=6, trim=None):
        """Volný rukáv, dole visí."""
        H, q = self.H, np.random.default_rng(seed)
        a, e, h = H["upperarm_" + s], H["lowerarm_" + s], H["hand_" + s]
        rows, n = 13, 26
        ra = q.uniform(0, rag, n)
        ra[-1] = ra[0]
        Q = np.linspace(0, 2 * np.pi, n)
        ax = unit(h - a)
        s1 = unit(np.cross(ax, [0, 0, 1]))
        s2 = np.cross(ax, s1)
        g = np.zeros((rows, n, 3))
        T = np.linspace(0, 1, rows)
        for i, t in enumerate(T):
            k = (start + (end - start) * t) * (1 + np.where(t > 0.7, ra * (t - 0.7) * 3, 0))
            p = a + np.outer(np.minimum(k, 1), e - a) + np.outer(np.maximum(k - 1, 0), h - e)
            r = r0 + wide * max(t - 0.35, 0) ** 1.3 / 0.65 ** 1.3 + 0.006 * np.sin(Q * 7) * t
            hang = max(t - 0.45, 0) * wide * 1.4 * (1 - np.cos(Q - np.arctan2(s2[1], s1[1]))) / 2
            g[i] = p + (np.outer(np.cos(Q), s1) + np.outer(np.sin(Q), s2)) * r[:, None] + np.outer(hang, [0, -1, 0])
        def w(p, t, u):
            x = np.clip((start + (end - start) * t - 0.76) / 0.48, 0, 1)
            z = self.bw(len(p))
            z[:, self.b.bones.index("upperarm_" + s)], z[:, self.b.bones.index("lowerarm_" + s)] = 1 - x, x
            return z
        c = np.tile(np.array(color, float), (rows * n, 1)) * np.repeat(np.linspace(1.0, 1.25, rows), n)[:, None]
        if trim is not None:
            c[-n * 2:] = trim
        self.sheet(g, w, c, mat)

    # --- zbroj ---

    def pauldron(self, s, r=0.15, layers=3, color=IRON, trim=GOLD, spike=False, mat=METAL):
        H = self.H
        sh = H["upperarm_" + s]
        k = 1 if s == "l" else -1
        ax = unit(H["lowerarm_" + s] - sh)
        for i in range(layers):
            rr, off = r * (1 - 0.08 * i), (-0.045 + 0.068 * i) * r / 0.15
            q = turn(np.array([0, 1.0, 0]), unit(-ax + np.array([0.55 * k, 0.15, 0]) * (1 - i * 0.35)))
            c = sh + ax * off + np.array([0.015 * k, 0.03, 0.0])
            bone = ("clavicle_" if i == 0 else "upperarm_") + s
            self.lathe([(rr * np.sin(t), rr * 0.8 * np.cos(t)) for t in np.linspace(0.02 if i == 0 else 0.75, 1.55, 9)], 24, bone, (q, c), color, mat, squash=(1.0, 1.12))
            if trim is not None:
                self.lathe([(rr, 0.03), (rr * 1.09, 0.02), (rr * 1.09, -0.008), (rr * 0.98, -0.012)], 24, bone, (q, c), trim, METAL, squash=(1.0, 1.12))
        if spike:
            self.lathe([(0.0001, 0.26), (0.03, 0.12), (0.045, 0.0)], 6, "clavicle_" + s, (R.from_euler("z", -35 * k, degrees=True), sh + [0.03 * k, 0.09, 0]), color, mat, hard=True)

    def plate(self, color=STEEL, off=0.04, low=0.02, trim=None):
        self.shell((self.Y > self.waist + low) & (self.neck < 0.3) & (self.arm < 0.35), off, color, METAL, soft=14, thick=0.03)
        if trim is not None:
            self.shell((np.abs(self.Y - self.waist - low - 0.03) < 0.028) & (self.arm < 0.35), off + 0.012, trim, METAL, soft=8, thick=0.02)

    def greaves(self, color=STEEL, trim=None, thigh=True):
        L = self.legs > 0.5
        self.shell((self.Y < self.knee - 0.02) & L, 0.032, color, METAL, soft=12, thick=0.03)
        if thigh:
            self.shell((self.Y > self.knee + 0.09) & (self.Y < self.waist - 0.17) & L, 0.036, color, METAL, soft=10, thick=0.03)
        for s in "lr":
            c = self.H["calf_" + s] + [0, 0.02, 0.055]
            self.lathe([(0.0001, 0.05), (0.04, 0.04), (0.075, 0.0)], 8, "calf_" + s, (FRONT, c), trim or color, METAL, squash=(1.0, 1.25))
        if trim is not None:
            self.shell((np.abs(self.Y - self.knee + 0.07) < 0.025) & L, 0.046, trim, METAL, soft=5, thick=0.02)

    # --- vlasy ---

    def cap(self, color, line=0.045, off=0.008, front=0.03):
        m = (self.head > 0.6) & (self.Y > self.ey + line + np.clip((self.Z - self.ear) * 0.25, -0.12, front) - np.clip((self.ear - self.Z) * 1.6, 0, 0.09))
        return self.shell(m, off, color, HAIR, soft=1, rim=False)

    def short_hair(self, color, length=0.035, n=420, line=0.045, way=(0, 0.25, -0.9), width=0.009):
        hv, hf, hn = self.cap(np.array(color) * 0.65, line)
        p = self.rng.integers(0, len(hv), n)
        self.tufts(hv[p], hn[p], self.bw(n, head=1.0), list(way), length, width, color, rng=self.rng)

    def beard(self, color, length=0.075, n=380, down=(0, -1, 0.35), low=0.2, width=0.0105):
        X, Y, my = self.X, self.Y, self.ey - 0.085
        m = (self.head > 0.5) & (Y < self.ey - 0.055 - np.clip((0.06 - np.abs(X)) * 0.5, 0, 0.03)) & (Y > self.ey - low) & (self.Z > self.ear)
        m &= ~((np.abs(X) < 0.03) & (Y > my + 0.013)) & ~((np.abs(X) < 0.028) & (np.abs(Y - my) < 0.009))
        dv, df, dn = self.shell(m, 0.01, np.array(color) * 0.6, HAIR, soft=1, rim=False)
        if n:
            p = self.rng.integers(0, len(dv), n)
            self.tufts(dv[p], dn[p], self.bw(n, head=1.0), list(down), np.where(dv[p][:, 1] < my, length, length * 0.45), width, color, rng=self.rng, spread=0.2)

    def long_hair(self, color, length=0.4, n=130, sides=1.0, back=True, wave=0.03, width=0.013, line=0.045, front=0.03, half=None):
        """Dlouhé vlasy: prameny z temene po stranách a vzadu."""
        rng = self.rng
        col = (lambda x: np.array(half[0] if x < 0 else half[1])) if half else (lambda x: np.array(color))
        hv, hf, hn = self.cap(np.array(color) * 0.6 if not half else np.array(half[0]) * 0.6, line, front=front)
        if half:
            m = self.X > 0
            self.shell((self.head > 0.6) & m & (self.Y > self.ey + line + 0.02), 0.011, np.array(half[1]) * 0.6, HAIR, soft=1, rim=False)
        c = np.array([0, self.ey + 0.03, self.hc[2] + 0.005])
        k, n, width = 9, int(n * 1.9), width * 0.74
        for i in range(n):
            a = rng.uniform(-1, 1)
            a = np.sign(a) * (0.95 + abs(a) ** 0.8 * 2.15)
            if not back and abs(a) > 2.0:
                continue
            L = length * rng.uniform(0.75, 1.1)
            r = rng.uniform(0.0, 0.02)
            pts, ph = [], rng.uniform(0, 6)
            for j in range(k):
                t = j / (k - 1)
                # nejdřív po hlavě, pak volně dolů po zádech
                th = min(t * 2.6, 1.0) * 1.25
                R0 = 0.098 + r
                p = c + np.array([np.sin(a) * np.sin(th + 0.25) * R0, np.cos(th + 0.25) * 0.115 + 0.012, np.cos(a) * np.sin(th + 0.25) * R0 * 1.12])
                if t * 2.6 > 1:
                    u = (t - 1 / 2.6) / (1 - 1 / 2.6)
                    out = np.array([np.sin(a), 0, np.cos(a) * (1.0 if np.cos(a) < 0 else 0.35)])
                    p = p + np.array([0, -L * u, 0]) + out * (0.055 * np.sin(min(u * 2.2, 1.57)) + 0.02) + np.array([np.sin(u * 7 + ph), 0, np.cos(u * 6 + ph)]) * wave * u
                pts.append(p)
            pts = np.array(pts)
            down = np.clip((c[1] - 0.1 - pts[:, 1]) / 0.25, 0, 0.75)[:, None]
            w = self.bw(k, head=1.0) * (1 - down) + self.bw(k, spine_03=1.0) * down
            rad = width * np.array([0.7, 1, 1.15, 1.2, 1.2, 1.1, 0.95, 0.7, 0.08])
            tone = np.clip(col(pts[-1][0] if half else 0) * rng.uniform(0.7, 1.35), 0, 1)
            self.tube(pts, rad, w, np.outer(np.linspace(0.75, 1.2, k), tone), HAIR, sides=4)

    def braid(self, start, end, color, r=0.028, n=22, bones=("head", "spine_03"), sag=(0, 0, -0.05), tie=None):
        a, z = np.array(start, float), np.array(end, float)
        T = np.linspace(0, 1, n)
        pts = a + np.outer(T, z - a) + np.outer(np.sin(T * np.pi), sag)
        w = np.outer(1 - np.clip(T * 1.8 - 0.3, 0, 1), self.bw(1, **{bones[0]: 1.0})[0]) + np.outer(np.clip(T * 1.8 - 0.3, 0, 1), self.bw(1, **{bones[1]: 1.0})[0])
        for k in (0, 1):
            o = np.stack([np.sin(T * n * 0.9 + k * np.pi), 0 * T, np.cos(T * n * 0.45 + k * np.pi) * 0.4], 1) * r * 0.6
            self.tube(pts + o, r * (0.75 + 0.25 * np.sin(T * n * 1.8 + k * np.pi)) * np.where(T > 0.96, 0.3, 1.0), w, np.array(color) * (0.85 + 0.3 * k), HAIR, sides=6)
        if tie is not None:
            self.ball(pts[-2], r * 0.9, bones[1], tie, METAL, 8)

    # --- zbraně, osa y míří ze sevřené pěsti ven ---

    def grip(self, bone, at, length=0.26, color=BROWN):
        self.lathe([(0.02, -length / 2), (0.024, 0), (0.02, length / 2)], 8, bone, (I, at), color, LEATHER)

    def blade(self, bone, at, y0, length, wide, color=STEEL, edge=None, curve=0.0, thick=0.018, glow=False, rows=12, tip=0.75):
        """Čepel do špičky, zahnutá podle curve; edge je barva ostří."""
        T = np.linspace(0, 1, rows)
        w = wide * np.where(T < tip, 0.85 + 0.3 * np.sin(T * 2.2), (1 - T) / (1 - tip) * (0.85 + 0.3 * np.sin(tip * 2.2))) + 0.001
        cx = curve * T ** 2 * length
        cc = np.array(color, float)
        for lo, hi, c, m in ((-1.0, 0.45, cc, GLOW if glow else METAL), (0.45, 1.0, np.array(edge if edge is not None else cc * 1.6, float), GLOW if edge is not None or glow else METAL)):
            v, f = [], []
            for i, t in enumerate(T):
                y = y0 + length * t
                xs = (cx[i] + w[i] * lo, cx[i] + w[i] * hi)
                th = [thick * (1 - abs(q)) + 0.002 for q in (lo, hi)]
                v += [[xs[0], y, th[0]], [xs[1], y, th[1]], [xs[1], y, -th[1]], [xs[0], y, -th[0]]]
                if lo < 0:
                    v[-4][2], v[-1][2] = 0.002, -0.002
            for i in range(rows - 1):
                for j in range(4):
                    k = (j + 1) % 4
                    f.append([i * 4 + j, i * 4 + k, i * 4 + 4 + k, i * 4 + 4 + j])
            self.hard(np.array(v) + at, np.array(f), bone, c, m)

    # --- zápis ---

    def undress(self):
        """Kůže schovaná pod oblečením se vynechá, aby nikde neprosvítala."""
        c = self.cover.copy()
        for i in range(2):
            edge = np.zeros(len(c), bool)
            edge[self.b.f[~c[self.b.f].all(1)].ravel()] = True
            c &= ~edge
        if self.under < 0:
            return
        p = self.parts[self.under]
        p[1] = p[1][~c[p[1]].all(1)]

    real = None

    def finish(self, path, kit, **kw):
        self.undress()
        mv = Moves()
        out = {}
        for name, spec in kit.items():
            clip, opt = (spec, {}) if isinstance(spec, str) else spec
            out[name] = mv.bake(self.b, clip, **{**kw, **opt})
        if self.real:
            out.update(self.real(self.b))     # pohyby z nahrávek skutečných lidí
        self.save(path, out)


# --- sady pohybů ---

CAST = {"klid": "Idle", "beh": "Running_A", "uder1": "Spellcast_Shoot", "uder2": "Throw", "kouzlo": "Spellcast_Raise", "velke": "Spellcast_Long", "zasah": "Hit_B", "smrt": "Death_B", "navrat": "Spellcast_Long", "skok": "Jump_Full_Short"}
TWO = {k: (c, {"two": k in ("klid", "beh", "uder1", "uder2", "velke", "zasah")}) for k, c in {
    "klid": "2H_Melee_Idle", "beh": "Running_B", "uder1": "2H_Melee_Attack_Slice", "uder2": "2H_Melee_Attack_Chop", "velke": "2H_Melee_Attack_Spin", "kouzlo": "2H_Melee_Attack_Stab",
    "zasah": "Hit_A", "smrt": "Death_A", "navrat": "Spellcasting", "skok": "Jump_Full_Short"}.items()}
def guard_arms(run=False):
    """Zbraň v každé ruce, čepele míří dopředu v nízkém střehu."""
    def f(a):
        ch = a.P["spine_03"]
        w = np.sin(a.p * 2 * np.pi)[:, None] * (0.17 if run else 0.02)
        for s, q in (("r", 1), ("l", -1)):
            a.reach(s, ch + np.array([-0.36 * q, -0.32, 0.2]) + w * [0, 0.3 if run else 1, q if run else 0], across=np.array([0.1 * q, 0.75, 0.6]), elbow=(0.65, -0.4, -0.6))
            a.aim("zbran" if s == "r" else "zbran_l", np.array([0.18 * q, 0.7, 0.75]) if not run else np.array([-0.15 * q, 0.1, 1.0]), [0.3 * q, 0, 1.0])
    return f


def orb_arms(sides="rl"):
    """Dlaně vzhůru, nad nimi se vznáší kouzlo."""
    def f(a):
        ch = a.P["spine_03"]
        w = np.sin(a.p * 2 * np.pi)[:, None] * 0.02
        for s in sides:
            q = -1.0 if s == "r" else 1.0
            a.reach(s, ch + np.array([0.33 * q, -0.24, 0.3]) + w * [0, 1, 0], across=np.array([q, 0.15, 0.0]), elbow=(0.55, -0.7, -0.4))
            a.G["zbran" if s == "r" else "zbran_l"] = a.G["hand_" + s]
    return f


BOTH = {"clasp": ("r", "l")}
DUAL = {"klid": ("Unarmed_Idle", {"arms": guard_arms()}), "beh": ("Running_A", {"arms": guard_arms(True)}), "uder1": ("Dualwield_Melee_Attack_Slice", BOTH), "uder2": ("Dualwield_Melee_Attack_Chop", BOTH), "velke": ("2H_Melee_Attack_Spin", BOTH), "kouzlo": ("Dualwield_Melee_Attack_Stab", BOTH),
        "zasah": "Hit_A", "smrt": "Death_A", "navrat": "Spellcasting", "skok": "Jump_Full_Short"}
FISTS = {"klid": "Unarmed_Idle", "beh": "Running_A", "uder1": "Unarmed_Melee_Attack_Punch_A", "uder2": "Unarmed_Melee_Attack_Punch_B", "velke": "Spellcast_Long", "kouzlo": "2H_Melee_Attack_Chop",
         "zasah": "Hit_A", "smrt": "Death_A", "navrat": "Spellcasting", "skok": "Jump_Full_Short"}
SHIELD = {"klid": "Idle", "beh": "Running_A", "uder1": ("1H_Melee_Attack_Slice_Diagonal", {"clasp": ("r",)}), "uder2": ("1H_Melee_Attack_Chop", {"clasp": ("r",)}), "velke": "Spellcast_Raise", "kouzlo": "Block_Attack",
          "zasah": "Block_Hit", "smrt": "Death_A", "navrat": "Spellcasting", "skok": "Jump_Full_Short"}
