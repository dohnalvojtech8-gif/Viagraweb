"""Rosnar: tělo ze spletených kořenů a hlava jako rozevřený květ."""
from satnik import *
from scipy.spatial import cKDTree

BARK, DARK, MOSS, THORN, CRIMSON = map(np.array, ([0.15, 0.088, 0.048], [0.07, 0.042, 0.026], [0.062, 0.078, 0.026], [0.36, 0.25, 0.15], [0.2, 0.011, 0.02]))


def rosnar(out):
    m = Hero(muscle="max", weight="average", age=0.4, height=2.02, arms=1.6, legs=1.3, torso=1.32, neck=1.3, head=0.8, hands=1.65, seed=33)
    b, q = m.b, m.rng
    skin = m.v[:13380]
    grain = 0.72 + 0.5 * (np.sin(skin[:, 0] * 90 + skin[:, 1] * 24) * np.sin(skin[:, 2] * 80 - skin[:, 1] * 31) > 0.1)
    m.body(DARK * 1.15 * (b.cavity(10)[:13380] * grain)[:, None], LEATHER, np.where(np.arange(len(m.v)) < 13380, m.head < 0.45, False))

    def strands(chain, mask, count, turns, r, reach, seed_, lift=0.35):
        """Úponky ovinuté kolem kostí, položené na povrch těla."""
        ids = np.where(mask[:13380])[0]
        tree = cKDTree(skin[ids])
        J = np.array(chain, float)
        g = np.random.default_rng(seed_)
        for s in range(count):
            a0 = s * 2 * np.pi / count + g.uniform(-0.2, 0.2)
            way = (1 if s % 3 else -1) * turns * g.uniform(0.6, 1.3)
            lo, hi = g.uniform(0, 0.12), g.uniform(0.86, 1.0)
            n = 12 * (len(J) - 1) + 1
            T = np.linspace(lo, hi, n) * (len(J) - 1)
            i = np.minimum(T.astype(int), len(J) - 2)
            ax = J[i] + (J[i + 1] - J[i]) * (T - i)[:, None]
            d = unit(J[-1] - J[0])
            u = unit(np.cross(d, [0.05, 0.1, 1.0])); w = np.cross(d, u)
            a = a0 + way * np.linspace(0, 1, n) + 0.25 * np.sin(np.linspace(0, 9, n) + s)
            p = ax + (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w) * reach
            k = ids[tree.query(p)[1]]
            size = r * g.uniform(0.6, 1.3)
            pts = skin[k] + b.n[k] * size * lift
            for _ in range(3):
                pts[1:-1] = (pts[:-2] + pts[1:-1] * 2 + pts[2:]) / 4
            wide = size * (0.35 + 0.65 * np.sin(np.linspace(0.15, np.pi - 0.15, n)) ** 0.6) * (1 + 0.16 * np.sin(np.arange(n) * 1.9 + s))
            base = MOSS * g.uniform(0.7, 1.5) if g.random() < 0.24 else BARK * g.uniform(0.65, 1.5)
            m.tube(pts, wide, b.W[k], np.tile(base, (n, 1)) * g.uniform(0.8, 1.2, (n, 1)), LEATHER, 6)

    H = m.H
    for j, s in enumerate("lr"):
        side = 1 if s == "l" else -1
        arm = (m.arm > 0.5) & (m.X * side > 0) & (m.hand < 0.35)
        leg = (m.X * side > -0.01) & (m.Y < H["pelvis"][1] + 0.04) & (m.arm < 0.3) & (m.Y > 0.05)
        strands([H["upperarm_" + s], H["lowerarm_" + s], H["hand_" + s]], arm, 13, 3.2, 0.024, 0.2, 40 + j)
        strands([H["thigh_" + s] + [0, 0.05, 0], H["calf_" + s], H["foot_" + s]], leg, 14, 3.0, 0.03, 0.25, 50 + j)
        # kořeny místo chodidel
        for i in range(11):
            a = 2 * np.pi * i / 11 + 0.2 * j
            f = H["foot_" + s]
            L = q.uniform(0.17, 0.3) * (1.25 if np.cos(a) > 0.3 else 0.85)
            d = np.array([np.sin(a), 0, np.cos(a)])
            top = np.array([f[0], 0.27 + 0.05 * np.sin(i * 2.3), f[2]]) + d * 0.045
            pts = [top, [f[0], 0.12, f[2]] + d * 0.085, [f[0], 0.045, f[2]] + d * L * 0.55, [f[0], 0.022, f[2]] + d * L * 0.85 + np.cross(d, [0, 1, 0]) * q.uniform(-0.05, 0.05), [f[0], 0.006, f[2]] + d * L * 1.15]
            m.tube(pts, [0.026, 0.034, 0.03, 0.019, 0.003], "foot_" + s if np.cos(a) < 0.5 else "foot_" + s, BARK * q.uniform(0.6, 1.3), LEATHER, 6)
        # drápy z kořenů
        for k in ("index", "middle", "ring", "pinky", "thumb"):
            a, z = H[k + "_02_" + s], b.tail[k + "_03_" + s]
            d, pd = unit(z - H[k + "_03_" + s]), b.palm(s)
            m.tube([H[k + "_01_" + s], a, H[k + "_03_" + s]], [0.02, 0.024, 0.019], np.vstack([m.bw(1, **{k + "_0%d_" % i + s: 1.0}) for i in (1, 2, 3)]), BARK * 1.2, LEATHER, 6)
            L = 0.19 if k != "thumb" else 0.12
            m.tube([H[k + "_03_" + s] + (z - H[k + "_03_" + s]) * 0.2 + d * L * t + pd * L * 0.5 * t * t for t in np.linspace(0, 1, 6)], [0.021, 0.021, 0.017, 0.012, 0.007, 0.001], k + "_03_" + s, np.linspace(BARK * 1.5, THORN * 0.55, 6), LEATHER, 6)
        # trny na předloktí a ramenou
        t = m.along(s)
        for lo, hi, count, size in ((1.1, 1.85, 7, 0.17), (-0.1, 0.45, 6, 0.24)):
            ids = np.where((t[:13380] > lo) & (t[:13380] < hi) & arm[:13380] & (b.n[:13380, 1] > (0.1 if size < 0.2 else 0.45)) & (skin[:, 2] < H["upperarm_" + s][2] + 0.1))[0]
            for i in range(count):
                k = q.choice(ids)
                thorn(m, skin[k], unit(b.n[k] + [0.35 * side, 0.35, -0.35]), size * q.uniform(0.7, 1.25), b.W[k])
    body = (m.arm < 0.55) & (m.head < 0.25) & (m.Y > m.waist - 0.12)
    strands([H["pelvis"], H["spine_01"], H["spine_02"], H["spine_03"], H["neck_01"]], body, 26, 1.7, 0.03, 0.42, 60)
    # svazky přes hrudník od ramen k pasu
    front = np.where(body[:13380])[0]
    tree = cKDTree(skin[front])
    for i in range(18):
        side = 1 if i % 2 else -1
        z = 0.35 if i % 3 else -0.4
        a = np.array([side * q.uniform(0.1, 0.24), H["clavicle_l"][1] + 0.02, z * 0.6]); c = np.array([-side * q.uniform(-0.06, 0.16), m.waist + q.uniform(-0.05, 0.12), z])
        p = a + (c - a) * np.linspace(0, 1, 16)[:, None] + np.array([side * 0.1, 0, 0]) * np.sin(np.linspace(0, np.pi, 16))[:, None]
        k = front[tree.query(p)[1]]
        r = q.uniform(0.016, 0.034)
        pts = skin[k] + b.n[k] * r * 0.7
        for _ in range(3):
            pts[1:-1] = (pts[:-2] + pts[1:-1] * 2 + pts[2:]) / 4
        m.tube(pts, r * np.sin(np.linspace(0.3, np.pi - 0.3, 16)) ** 0.5, b.W[k], (MOSS if i % 4 == 0 else BARK) * q.uniform(0.8, 1.5), LEATHER, 6)
    back = np.where((b.n[:13380, 2] < -0.35) & body[:13380] & (m.Y[:13380] > m.waist + 0.12))[0]
    for i in range(14):
        k = q.choice(back)
        thorn(m, skin[k], unit(b.n[k] + [0, 0.7, 0]), q.uniform(0.16, 0.36), b.W[k])
    # listí na ramenou a kolem krku
    neck = H["neck_01"]
    for i in range(30):
        a = 2 * np.pi * i / 30 + q.uniform(-0.1, 0.1)
        d = np.array([np.sin(a) * 1.35, 0.0, np.cos(a) * 0.85])
        root = neck + [0, 0.02, -0.01] + d * 0.09
        leaf(m, root, d + [0, 0.05, 0], q.uniform(0.15, 0.27), q.uniform(0.04, 0.065), (MOSS if i % 3 else np.array([0.13, 0.04, 0.05])) * q.uniform(0.5, 1.2), 0.35, "spine_03")
    # hlava: květ
    c = m.hc + [0, 0.085, 0.045]
    m.tube([neck - [0, 0.05, 0.02], neck + [0, 0.05, 0.0], c - [0, 0.05, 0.06]], [0.115, 0.1, 0.1], np.vstack([m.bw(1, spine_03=1.0), m.bw(1, neck_01=1.0), m.bw(1, head=1.0)]), BARK, LEATHER, 10)
    for i in range(9):
        a = 2 * np.pi * i / 9 + 0.3
        leaf(m, c + [0.05 * np.sin(a), 0.05 * np.cos(a), -0.06], [np.sin(a), np.cos(a), -0.15], q.uniform(0.3, 0.37), 0.075, MOSS * q.uniform(0.6, 1.1), -0.1, "head", FRONT_N)
    for ring, count, L, wide, tilt in ((0, 6, 0.33, 0.125, 0.1), (1, 5, 0.23, 0.095, 0.35)):
        for i in range(count):
            a = 2 * np.pi * (i + 0.5 * ring) / count
            petal(m, c + [0, 0, -0.03 + 0.045 * ring], a, L * q.uniform(0.93, 1.07), wide, tilt, q)
    # tvář: tlama s trny a fialové oči
    m.ball(c + [0, 0.0, 0.045], 0.128, "head", CRIMSON * 0.75, CLOTH, 16, 1.12)
    for s in (-1, 1):
        for y, z, x, r in ((0.075, 0.142, 0.045, 0.028), (0.03, 0.158, 0.075, 0.03), (-0.06, 0.13, 0.09, 0.034)):
            m.tube([c + [0.012 * s, y + 0.01, z - 0.005], c + [x * s, y + 0.025, z - 0.01], c + [(x + 0.055) * s, y + 0.055, z - 0.075]], [0.012, r, 0.008], "head", CRIMSON * 1.15, CLOTH, 7)
        m.tube([c + [0.02 * s, 0.022, 0.166], c + [0.052 * s, 0.037, 0.168], c + [0.09 * s, 0.062, 0.14]], [0.005, 0.0155, 0.003], "head", [0.24, 0.03, 0.85], GLOW, 7)
    A = np.linspace(-1.15, 1.15, 13)
    m.tube([c + [np.sin(a) * 0.082, -0.052 - 0.045 * np.cos(a) * 0.4, 0.05 + np.cos(a) * 0.108] for a in A], [0.004] + [0.031] * 11 + [0.004], "head", [0.012, 0.002, 0.008], CLOTH, 8)
    for i, a in enumerate(np.linspace(-1.0, 1.0, 9)):
        p = c + np.array([np.sin(a) * 0.09, 0, 0.055 + np.cos(a) * 0.123])
        L = 0.052 if i % 2 else 0.038
        m.tube([p + [0, -0.032, 0], p + [0, -0.032 - L, 0.004]], [0.0095, 0.0005], "head", [0.7, 0.62, 0.45], SKIN, 5)
        if i < 8:
            p = c + np.array([np.sin(a + 0.12) * 0.088, 0, 0.055 + np.cos(a + 0.12) * 0.12])
            m.tube([p + [0, -0.108, 0], p + [0, -0.108 + L * 0.8, 0.004]], [0.0085, 0.0005], "head", [0.7, 0.62, 0.45], SKIN, 5)
    # rudé úponky s rosou
    for i in range(11):
        a = 2 * np.pi * i / 11 + 0.15
        d = np.array([np.sin(a), 0.55 * np.cos(a) + 0.1, -0.1])
        side = np.cross(d, [0, 0, 1.0])
        L = q.uniform(0.38, 0.56)
        T = np.linspace(0, 1, 12)
        curl = np.maximum(T - 0.6, 0) * 9
        pts = [c + [0, -0.03, -0.07] + d * L * (t - 0.12 * (1 - np.cos(k))) + side * (0.05 * np.sin(t * 5 + i) + 0.07 * np.sin(k)) + np.array([0, -0.1 * t * t, 0.12 * t]) for t, k in zip(T, curl)]
        m.tube(pts, np.linspace(0.0135, 0.0065, 12), "head", CRIMSON * 1.4, SKIN, 6)
        m.ball(pts[-1], 0.0165, "head", [0.75, 0.12, 0.14], SKIN, 7)
    # zástěra s nožem
    rag = [0.085, 0.05, 0.03]
    rx, rz, cz, Y = m.belt([0.06, 0.036, 0.022], half=0.04, buckle=None)
    r = max(rx, rz) * 0.97
    m.panel(-0.75, 0.75, 0.62, rag, LEATHER, r=r, flare=0.1, rag=0.26, seed=2)
    m.panel(0.65, 1.9, 0.36, rag, TEAM, r=r, flare=0.1, rag=0.2, seed=3); m.panel(-1.9, -0.65, 0.36, rag, TEAM, r=r, flare=0.1, rag=0.2, seed=4)
    m.panel(1.8, 4.48, 0.42, rag, LEATHER, r=r, flare=0.08, rag=0.24, seed=5)
    turn_ = R.from_euler("z", 0.9)
    k = np.array([-0.05, Y - 0.01, cz + rz + 0.06])
    m.lathe([(0.0001, 0.0), (0.02, 0.005), (0.023, 0.08), (0.018, 0.14), (0.0001, 0.15)], 8, "pelvis", (turn_, k), [0.3, 0.16, 0.05], LEATHER, squash=(1, 0.6))
    m.block((0.055, 0.27, 0.011), 0.004, "pelvis", (turn_, k + turn_.apply([0.0, -0.13, 0])), [0.3, 0.2, 0.15], METAL, taper=1.5)
    import pohyby
    m.real = pohyby.rosnar
    m.finish(out, FISTS, grip=())


FRONT_N = np.array([0, 0, 1.0])


def thorn(m, at, d, L, w):
    side = unit(np.cross(d, m.rng.normal(size=3)))
    T = np.linspace(0, 1, 6)
    r = np.clip(L * 0.17, 0.018, 0.045)
    m.tube([at - d * 0.02 + d * L * t + side * L * 0.22 * t * t for t in T], [r, r * 0.8, r * 0.6, r * 0.4, r * 0.2, 0.0005], np.repeat(w[None], 6, 0), np.linspace(BARK, THORN * 1.3, 6), LEATHER, 7)


def leaf(m, at, d, L, wide, color, droop, bone, up=np.array([0, 1.0, 0])):
    """List: špičatý, uprostřed prohnutý, ke konci padá."""
    d = unit(np.array(d, float))
    s = unit(np.cross(d, up))
    n = np.cross(s, d)
    g = np.zeros((7, 3, 3))
    for j, t in enumerate(np.linspace(0, 1, 7)):
        w = wide * np.sin(np.pi * (0.06 + 0.94 * t)) ** 0.8
        for k, u in enumerate((-1, 0, 1)):
            g[j, k] = np.asarray(at) + d * L * t + s * u * w + n * (abs(u) * w * 0.35 + 0.05 * np.sin(np.pi * t) - droop * L * t * t)
    m.sheet(g, lambda p, t, u: m.bw(len(p), **{bone: 1.0}), color, CLOTH, thick=0.008)


def petal(m, c, a, L, wide, tilt, q):
    """Okvětní lístek kolem tváře, zvlněný a na konci špičatý."""
    d, s, f = np.array([np.sin(a), np.cos(a), 0]), np.array([np.cos(a), -np.sin(a), 0]), np.array([0, 0, 1.0])
    rows, cols = 10, 7
    g = np.zeros((rows, cols, 3))
    cc = np.zeros((rows, cols, 3))
    ph = q.uniform(0, 6)
    for i, t in enumerate(np.linspace(0, 1, rows)):
        w = wide * (np.sin(np.pi * (0.16 + 0.84 * t) ** 1.1) ** 0.75 if t < 1 else 0.02)
        for j, u in enumerate(np.linspace(-1, 1, cols)):
            g[i, j] = c + d * (0.07 + L * t) + s * u * w + f * (0.14 * np.sin(t * 2.2) * tilt / 0.35 * 0.6 + tilt * 0.12 * t + 0.045 * u * u * np.sin(np.pi * t) + 0.018 * np.sin(u * 5 + t * 8 + ph) * t - 0.09 * t ** 3)
            cc[i, j] = CRIMSON * (1.25 - 0.75 * np.exp(-(u * 4) ** 2) * (1 - t) - 0.3 * (abs(u) > 0.9)) * (0.6 + 0.7 * t)
    m.sheet(g, lambda p, t, u: m.bw(len(p), head=1.0), cc.reshape(-1, 3), CLOTH, thick=0.01)
