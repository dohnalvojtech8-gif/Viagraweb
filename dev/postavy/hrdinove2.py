"""Druhá půlka hrdinů: mágové, střelci a supporti."""
from satnik import *


# --- držení zbraní na dálku ---

def shot(a, hits=(0.4,)):
    return sum(a.pulse(h + 0.03, 0.05) for h in hits)[:, None]


def cannon_arms(shoot=False, low=0.0):
    def f(a):
        k = shot(a) if shoot else np.zeros((a.k, 1))
        ch = a.P["spine_02"]
        y = np.array([0.0, -0.05 - low, 1.0]) + k * [0, 0.35, 0]
        g = ch + np.array([-0.24, -0.08 - low * 0.2, 0.2]) - k * [0, 0, 0.16]
        d = unit(a.spread(y))
        a.aim("zbran", d)
        a.reach("r", g, across=np.array([0, 1.0, 0.4]), elbow=(0.7, -0.4, -0.6))
        a.reach("l", g + d * 0.5 + np.array([0.13, 0.13, 0]), across=np.array([1.0, 0.0, 0.0]), elbow=(0.9, -0.3, 0.1))
        a.aim("zbran", d)
    return f


def gun_arms(mode="idle"):
    def f(a):
        ch = a.P["spine_03"]
        if mode == "aim":
            kr, kl = shot(a, (0.3, 0.62)), shot(a, (0.46, 0.78))
            for s, k, x in (("r", kr, -0.2), ("l", kl, 0.22)):
                y = np.array([0.0, 0.02, 1.0]) + k * [0, 0.8, 0]
                a.reach(s, ch + np.array([x, 0.08, 0.56]) - k * [0, -0.1, 0.14], across=np.array([0, 1.0, 0.1]), elbow=(0.5, -0.7, -0.2))
                a.aim("zbran" if s == "r" else "zbran_l", unit(a.spread(y)))
        else:
            sway = np.sin(a.p * 2 * np.pi)[:, None] * (0.05 if mode == "idle" else 0.16)
            for s, x, q in (("r", -0.33, 1), ("l", 0.33, -1)):
                a.reach(s, ch + np.array([x, -0.3, 0.27]) + sway * q * [0, 0.4, 1], across=np.array([0, 1.0, 0.5]), elbow=(0.6, -0.3, -0.7))
                a.aim("zbran" if s == "r" else "zbran_l", np.array([0.08 * q, -0.35, 1.0]))
    return f


def bow_arms(mode="idle"):
    def f(a):
        ch = a.P["spine_03"]
        if mode == "aim":
            draw = np.clip(a.p / 0.38, 0, 1)[:, None] * (a.p < 0.44)[:, None]
            a.reach("l", ch + np.array([0.1, 0.13, 0.62]), across=np.array([0, 1.0, 0]), elbow=(0.9, -0.2, 0.0))
            grip = a.P["zbran_l"]
            a.reach("r", grip + np.array([-0.03, 0, -0.18]) + draw * np.array([-0.05, 0.0, -0.4]), across=np.array([0, 1.0, 0]), elbow=(0.9, 0.15, -0.5))
            a.aim("zbran_l", [0.1, 1.0, 0], [0, 0, 1.0])
            a.G["zbran"] = frames(unit(grip - a.P["zbran"] + [0, 0.0, 0.001]), a.spread([0, 1.0, 0]))
        else:
            sway = np.sin(a.p * 2 * np.pi)[:, None] * (0.03 if mode == "idle" else 0.12)
            a.reach("l", ch + np.array([0.36, -0.32, 0.3]) + sway * [0, 0.3, 1], across=np.array([0.3, 1.0, 0.3]), elbow=(0.7, -0.3, -0.6))
            a.aim("zbran_l", [0.35, 1.0, 0.25], [0, -0.2, 1.0])
            if mode == "idle":
                a.reach("r", ch + np.array([-0.3, -0.42, 0.18]) + sway * [0, 0.3, 0], elbow=(0.7, -0.3, -0.6))
            a.aim("zbran", [0.2, -1.0, 0.4])
    return f


def staff_arms(mode="idle"):
    def f(a):
        ch = a.P["spine_03"]
        k = (a.pulse(0.45, 0.14)[:, None]) if mode == "cast" else np.zeros((a.k, 1))
        sway = np.sin(a.p * 2 * np.pi)[:, None] * (0.02 if mode != "run" else 0.07)
        a.reach("l", ch + np.array([0.4, -0.1, 0.24]) + sway * [0, 1, 1] + k * [0, 0.16, 0.1], across=np.array([0, 1.0, 0.1]), elbow=(0.7, -0.5, -0.5))
        a.aim("zbran_l", unit(np.array([0.05, 1.0, 0.0]) + k * [0, 0, 0.4]), [0, 0, 1.0])
        if mode != "cast":
            orb_arms("r")(a)
    return f


def shield_arms(mode="idle"):
    def f(a):
        ch = a.P["spine_02"]
        k = np.zeros((a.k, 1)) if mode != "bash" else shot(a, (0.35,))
        a.reach("l", ch + np.array([0.22, 0.04, 0.34]) + k * [0, 0.1, 0.25], across=np.array([1.0, 0.0, -0.3]), elbow=(0.9, -0.4, 0.0))
        a.aim("zbran_l", [0, 1.0, 0.12], [0.28, 0.0, 1.0])
    return f


def spear_arms(mode="idle"):
    def f(a):
        ch = a.P["spine_03"]
        w = np.sin(a.p * 2 * np.pi)[:, None] * (0.02 if mode == "idle" else 0.1)
        a.reach("r", ch + np.array([-0.4, 0.0, 0.2]) + w * [0, 0.3, 1], across=np.array([0, 1.0, 0.2]), elbow=(0.75, -0.6, -0.2))
        a.aim("zbran", [0.12, 1.0, 0.25] if mode == "idle" else [0.05, 0.45, 1.0])
        a.reach("l", ch + np.array([0.36, -0.2, 0.3]) - w, across=np.array([1.0, 0.15, 0]), elbow=(0.6, -0.6, -0.3))
    return f


def with_arms(base, fn, table):
    """Sada pohybů, kde ruce drží zbraň podle fn(mode)."""
    return {k: (c if isinstance(c, str) else c[0], {"arms": fn(table[k])}) if k in table else c for k, c in base.items()}


# --- mágové ---

def naela(out):
    m = Hero("female", "average", age=0.05, height=1.9, arms=1.12, legs=1.05, torso=1.0, hands=1.18, seed=21)
    m.skin([0.5, 0.3, 0.22], brow=(0.03, 0.02, 0.02), lips=(0.4, 0.12, 0.11), eyes=(0.02, 0.12, 0.2))
    blue, deep = np.array([0.02, 0.1, 0.17]), np.array([0.014, 0.05, 0.1])
    ch = m.H["spine_03"][1]
    m.shirt(blue, 0.024, -9, CLOTH, soft=7, neck=0.25)
    m.pants(deep, 0.014, low=0.5)
    # rybářská síť a perly
    net = [0.24, 0.17, 0.08]
    for k in range(5):
        for s in (-1, 1):
            q = np.abs((m.Y - m.waist - 0.05 * k) + s * 0.8 * (m.X - 0.02) - 0.05)
            m.shell((q < 0.012) & (m.arm < 0.3) & (m.Y > m.waist - 0.05) & (m.Y < ch), 0.032, net, METAL, soft=1, rim=False)
    m.belt([0.2, 0.14, 0.07], half=0.022, extra=0.035, buckle=GOLD, mat=METAL, gem=[0.15, 0.7, 1.0]); m.belt([0.16, 0.11, 0.05], y=-0.07, half=0.014, extra=0.045, buckle=None, mat=METAL)
    grad = lambda p, t: blue * (1 - t[:, None]) + np.array([0.03, 0.16, 0.24]) * t[:, None]
    m.panel(-0.05, 2.2, 0.8, grad, TEAM, r=0.17, flare=0.2, rag=0.26, seed=1, stiff=0.75, rows=13, folds=1.4)
    m.panel(-2.2, 0.12, 0.7, grad, TEAM, r=0.17, flare=0.17, rag=0.3, seed=2, stiff=0.75, rows=13, folds=1.4)
    m.panel(1.9, 4.38, 0.95, lambda p, t: deep * (1 + 1.2 * t[:, None]), CLOTH, r=0.17, flare=0.3, rag=0.26, seed=3, stiff=0.6, rows=13, folds=1.5)
    # šupinatý šos na boku
    for row in range(6):
        for i in range(7 - row):
            a = 0.45 + (i + row * 0.5) * 0.12
            m.block((0.045, 0.06, 0.01), 0.012, "pelvis", (R.from_euler("yx", [a, 0.15]), np.array([np.sin(a) * (0.2 + 0.02 * row), m.waist - 0.05 - row * 0.045, np.cos(a) * (0.19 + 0.02 * row)])), [0.2, 0.32, 0.38], METAL)
    m.bracers([0.24, 0.17, 0.08], 1.6, 1.9, mat=METAL, off=0.012)
    m.shell((m.neck > 0.3) & (m.head < 0.4) & (np.abs(m.Y - m.H["neck_01"][1] - 0.03) < 0.02), 0.012, GOLD, METAL, soft=2)
    m.long_hair([0.02, 0.016, 0.022], 0.5, 150, wave=0.06)
    # korunka
    for a in np.linspace(-1.7, 1.7, 11):
        c = m.hc + [np.sin(a) * 0.105, 0.145 - 0.02 * np.cos(a), np.cos(a) * 0.12 + 0.012]
        m.lathe([(0.0001, 0.075 - 0.02 * abs(a)), (0.009, 0.02), (0.012, 0.0)], 5, "head", (R.from_euler("z", -a * 0.18), c), GOLD, METAL)
    m.tube([m.hc + [np.sin(a) * 0.107, 0.143 - 0.02 * np.cos(a), np.cos(a) * 0.122 + 0.012] for a in np.linspace(-1.9, 1.9, 20)], [0.011] * 20, "head", GOLD, METAL, 6)
    # vodní oštěp
    w, water = m.W[0], [0.12, 0.55, 0.95]
    T = np.linspace(-1, 1, 26)
    for q in range(3):
        pts = [w + [np.sin(t * 9 + q * 2.1) * 0.026 * (1 - abs(t)), t * 0.92 + 0.12, np.cos(t * 9 + q * 2.1) * 0.026 * (1 - abs(t))] for t in T]
        m.tube(pts, 0.021 * (1 - np.abs(T) ** 3) + 0.001, "zbran", [np.array(water) * (0.6 + 0.35 * q)] * 26, GLOW, 6)
    kit = with_arms(CAST, spear_arms, {"klid": "idle", "beh": "run"})
    kit["uder1"], kit["uder2"] = ("Throw", {"clasp": ("r",)}), ("1H_Melee_Attack_Stab", {"clasp": ("r",)})
    m.finish(out, kit, grip=("r",))


def ishara(out):
    m = Hero("female", "average", age=0.1, height=1.92, race="african", arms=1.1, torso=1.0, hands=1.15, seed=22, extra={M + "caucasian-female-young": 0.35, M + "african-female-young": -0.25})
    m.skin([0.27, 0.145, 0.09], brow=(0.02, 0.013, 0.01), lips=(0.26, 0.07, 0.06), eyes=(0.05, 0.04, 0.02))
    day, night = [0.42, 0.37, 0.28], [0.016, 0.024, 0.085]
    two = tint2(day, night, 0.05)
    cc = two(m.v, None)
    m.shirt(cc, 0.028, 0.9, CLOTH, soft=8)
    m.belt([0.09, 0.055, 0.033], half=0.075, extra=0.045, buckle=None)
    rx, rz, cz, Y = m.ring
    m.lathe([(0.0001, 0.03), (0.045, 0.022), (0.055, 0.0)], 14, "pelvis", (FRONT, np.array([0, Y, cz + rz])), [1.0, 0.55, 0.12], GLOW)
    for i in range(10):
        a = i * np.pi / 5
        m.lathe([(0.0001, 0.05), (0.012, 0.0)], 4, "pelvis", (R.from_euler("z", a), np.array([-np.sin(a) * 0.06, Y + np.cos(a) * 0.06, cz + rz + 0.004])), GOLD, METAL)
    for a in (-0.9, -0.55, 0.55, 0.9):
        m.lathe([(0.0001, 0.015), (0.026, 0.01), (0.03, 0.0)], 10, "pelvis", (R.from_euler("y", a) * FRONT, np.array([np.sin(a) * rx, Y, cz + np.cos(a) * rz])), GOLD, METAL)
    low = m.waist - 0.06
    m.panel(-3.2, -0.12, low, [x * 1.05 for x in day], CLOTH, r=0.18, flare=0.27, rag=0.03, seed=1, rows=13, n=27, fade=0.1)
    m.panel(0.12, 3.2, low, night, CLOTH, r=0.18, flare=0.27, rag=0.03, seed=2, rows=13, n=27, fade=0.1)
    for i in range(60):
        a, t = m.rng.uniform(-3.0, 3.0), m.rng.uniform(0.12, 0.95)
        rr = 0.18 + 0.27 * t ** 1.1 + 0.012 + 0.01 * t
        p = np.array([np.sin(a) * rr * 1.06, m.waist - low * t, np.cos(a) * rr * 0.93])
        m.ball(p, m.rng.uniform(0.006, 0.013), "pelvis", GOLD if a < 0 else [0.75, 0.75, 0.6], METAL if a < 0 else GLOW, 5)
        m.parts[-1][3] = np.repeat(m.legw(p[None], np.array([np.clip(t * 1.1 - 0.1, 0, 0.8)])), len(m.parts[-1][0]), 0)
    m.panel(-0.2, 0.2, low - 0.08, [0.3, 0.26, 0.2], TEAM, r=0.195, flare=0.25, rag=0.01, seed=3, n=7, folds=0.2)
    for a in (-0.22, 0.22):
        m.panel(a - 0.035, a + 0.035, low - 0.06, GOLD, METAL, r=0.2, flare=0.255, rag=0.0, seed=3, n=3, folds=0.0)
    m.sleeve("r", day, 0.15, 0.1, 1.92, 0.03, trim=GOLD); m.sleeve("l", night, 0.15, 0.1, 1.92, 0.03, trim=GOLD)
    m.cape(lambda p, t: tint2(day, night, 0.05)(p, t), 1.35, 0.17, 0.33, CLOTH, rag=0.06, seed=6)
    m.long_hair(None, 0.48, 120, wave=0.03, half=([0.42, 0.29, 0.13], [0.025, 0.018, 0.02]))
    m.braid(m.hc + [-0.1, 0.02, 0.02], m.H["spine_03"] + [-0.12, -0.12, 0.15], [0.42, 0.29, 0.13], 0.02, tie=GOLD)
    m.braid(m.hc + [0.1, 0.02, 0.02], m.H["spine_03"] + [0.12, -0.12, 0.15], [0.03, 0.02, 0.022], 0.02, tie=GOLD)
    m.tube([m.hc + [np.sin(a) * 0.108, 0.135 - 0.03 * np.cos(a), np.cos(a) * 0.122 + 0.012] for a in np.linspace(-1.9, 1.9, 20)], [0.008] * 20, "head", GOLD, METAL, 6)
    m.ball(m.hc + [0, 0.115, 0.138], 0.014, "head", [0.5, 0.75, 1.0], GLOW)
    for s, k, c in (("r", "zbran", [1.0, 0.42, 0.06]), ("l", "zbran_l", [0.45, 0.62, 1.0])):
        at = m.W[0 if s == "r" else 1] + m.b.palm(s) * 0.17
        m.ball(at, 0.085, k, c, GLOW, 14)
    at = m.W[1] + m.b.palm("l") * 0.17
    m.ball(at + [0.035, 0.015, 0.035], 0.078, "zbran_l", [0.03, 0.035, 0.07], STONE, 14)
    m.finish(out, with_arms(CAST, orb_arms, {"klid": "rl", "beh": "rl"}), grip=())


# --- střelci ---

def coat(m, color, low, mat=CLOTH, r=0.2, rag=0.12, gap=0.55, flare=0.2, sleeve=1.9, seed=1, open_=0.05, off=0.034):
    """Dlouhý rozepnutý kabát."""
    m.shirt(color, off, sleeve, mat, soft=7, open_=open_, neck=0.35, low=m.waist - 0.08)
    m.panel(gap, np.pi + 0.05, low, color, mat, r=r, flare=flare, rag=rag, seed=seed, rows=13, n=23, stiff=0.6, y=-0.02)
    m.panel(np.pi - 0.05, 2 * np.pi - gap, low, color, mat, r=r, flare=flare, rag=rag, seed=seed + 1, rows=13, n=23, stiff=0.6, y=-0.02)


def vandal(out):
    m = Hero(muscle="average", age=0.25, height=1.95, arms=1.3, torso=1.08, seed=23, extra={"chin/chin-width-incr": 0.4})
    m.skin([0.47, 0.26, 0.17], brow=(0.04, 0.025, 0.015))
    m.pants([0.045, 0.04, 0.038], 0.02)
    m.boots([0.1, 0.066, 0.042], -0.02, cuff=[0.12, 0.08, 0.05], straps=(0.16, 0.25, 0.34))
    m.shirt([0.12, 0.05, 0.03], 0.026, -9, LEATHER, soft=8, neck=0.1)
    for k in range(4):
        m.shell((np.abs(m.Y - m.waist - 0.08 - 0.075 * k) < 0.014) & (m.arm < 0.3) & (m.Z > 0), 0.036, [0.04, 0.026, 0.02], LEATHER, soft=3)
    coat(m, [0.25, 0.17, 0.095], 0.72, rag=0.16, flare=0.24, open_=0.075)
    m.belt(BROWN, half=0.045, buckle=GOLD); m.pouch(1.3); m.pouch(-1.0); m.pouch(-1.6, size=(0.07, 0.15, 0.06), y=-0.09)
    for s in (-1, 1):
        m.shell((np.abs(m.Y - m.knee - 0.2) < 0.022) & (m.legs > 0.5) & (m.X * s > 0), 0.034, BROWN, LEATHER, soft=3)
    m.gloves([0.05, 0.03, 0.022])
    m.collar([0.33, 0.27, 0.17], TEAM, r0=0.088, r1=0.09, drop=0.12, rag=0.03, up=0.075, thick=0.03)
    # vlající cípy šály
    m.cape_bones(m.H["neck_01"] + [0.02, 0.0, -0.1], 0.17, back=0.06)
    for q in (-1, 1):
        g = np.array([[[0.05 * q + u * 0.05 + 0.03 * q * t, m.H["neck_01"][1] + 0.04 - 0.66 * t * (0.8 + 0.1 * q), m.H["neck_01"][2] - 0.12 - 0.12 * t + 0.012 * np.sin(u * 5 + t * 6)] for u in np.linspace(-1, 1, 6)] for t in np.linspace(0, 1, 12)])
        m.sheet(g, lambda p, t, u: m.capew(p, t), [0.33, 0.27, 0.17], TEAM)
    m.short_hair([0.075, 0.045, 0.026], 0.06, 420, way=(0.1, 0.75, -0.2), width=0.012)
    m.beard([0.07, 0.042, 0.026], 0.012, 0)
    # brýle na čele
    y = m.ey + 0.075
    m.tube([[np.sin(a) * 0.112, y + 0.012, m.hc[2] + 0.012 + np.cos(a) * 0.125] for a in np.linspace(-np.pi, np.pi, 26)], [0.014] * 26, "head", BROWN, LEATHER, 6)
    for s in (-1, 1):
        q = (R.from_euler("yx", [0.3 * s, 72], degrees=False) if False else R.from_euler("x", 72, degrees=True), np.array([0.041 * s, y + 0.006, m.hc[2] + 0.125]))
        m.lathe([(0.034, 0.0), (0.04, 0.012), (0.036, 0.034), (0.026, 0.036)], 14, "head", q, [0.32, 0.2, 0.08], METAL)
        m.lathe([(0.0001, 0.034), (0.028, 0.03)], 14, "head", q, [0.05, 0.75, 0.75], GLOW)
    # dělo: osa y od pažby k ústí
    w = m.W[0]
    gun, brass = [0.075, 0.07, 0.075], [0.36, 0.22, 0.08]
    c = w + [0.0, 0.0, 0.09]
    m.grip("zbran", w + [0, 0, 0.0], 0.05)
    m.block((0.05, 0.06, 0.12), 0.012, "zbran", (I, w + [0, 0, 0.03]), gun, METAL)
    m.lathe([(0.03, -0.42), (0.07, -0.4), (0.09, -0.3), (0.085, -0.16)], 14, "zbran", (I, c), gun, METAL)
    m.lathe([(0.066, -0.16), (0.066, 0.16)], 14, "zbran", (I, c), [0.4, 0.12, 1.0], GLOW)
    for i in range(6):
        a = i * np.pi / 3
        m.tube([c + [np.sin(a) * 0.088, -0.18, np.cos(a) * 0.088], c + [np.sin(a) * 0.088, 0.18, np.cos(a) * 0.088]], [0.011, 0.011], "zbran", brass, METAL, 6)
    m.lathe([(0.095, 0.16), (0.1, 0.2), (0.105, 0.6), (0.118, 0.88), (0.14, 0.93), (0.14, 1.0), (0.105, 1.0), (0.095, 0.8)], 18, "zbran", (I, c), gun, METAL)
    for yy, rr in ((-0.17, 0.1), (0.17, 0.11), (0.36, 0.112), (0.56, 0.116), (0.76, 0.124)):
        m.lathe([(rr - 0.01, yy - 0.026), (rr + 0.008, yy - 0.02), (rr + 0.008, yy + 0.02), (rr - 0.01, yy + 0.026)], 18, "zbran", (I, c), brass, METAL, hard=True)
        for i in range(6):
            a = i * np.pi / 3 + 0.3
            m.ball(c + [np.sin(a) * (rr + 0.01), yy, np.cos(a) * (rr + 0.01)], 0.009, "zbran", GOLD, METAL, 6)
    m.lathe([(0.0001, 0.9), (0.1, 0.9)], 14, "zbran", (I, c), [0.1, 0.95, 0.9], GLOW)
    m.tube([c + [0.0, 0.3, 0.15], c + [0.0, 0.72, 0.15]], [0.03, 0.03], "zbran", gun, METAL, 8)
    m.tube([c + [0.0, 0.42, -0.1], c + [0.0, 0.42, -0.19], c + [0.0, 0.62, -0.19], c + [0.0, 0.62, -0.1]], [0.014] * 4, "zbran", brass, METAL, 6)
    base = {"klid": "2H_Ranged_Aiming", "beh": "Running_B", "uder1": "2H_Ranged_Shoot", "uder2": "2H_Ranged_Shoot", "kouzlo": "2H_Ranged_Shoot", "velke": "2H_Ranged_Shooting", "zasah": "Hit_A", "smrt": "Death_A", "navrat": "Idle", "skok": "Jump_Full_Short"}
    m.finish(out, with_arms(base, lambda q: cannon_arms(q == "s", 0.35 if q == "b" else (0.12 if q == "k" else 0)), {"klid": "k", "beh": "b", "uder1": "s", "uder2": "s", "kouzlo": "s", "velke": "s", "navrat": "k", "zasah": "k", "skok": "b"}))


def pistol(m, bone, at, glow):
    brass, wood = [0.36, 0.22, 0.08], [0.12, 0.06, 0.032]
    m.tube([at + [0, -0.03, -0.07], at + [0, 0.0, -0.01], at + [0, 0.05, 0.045]], [0.026, 0.022, 0.026], bone, wood, LEATHER, 8)
    m.ball(at + [0, -0.035, -0.08], 0.03, bone, brass, METAL, 8)
    m.tube([at + [0, 0.02, 0.05], at + [0, 0.3, 0.05]], [0.026, 0.02], bone, wood, LEATHER, 8)
    m.lathe([(0.021, 0.02), (0.019, 0.36), (0.028, 0.42), (0.03, 0.44), (0.018, 0.44)], 10, bone, (I, at + [0, 0, 0.072]), [0.11, 0.1, 0.11], METAL)
    for y in (0.12, 0.27):
        m.lathe([(0.025, y - 0.012), (0.034, y), (0.025, y + 0.012)], 10, bone, (I, at + [0, 0, 0.064]), brass, METAL)
    m.block((0.018, 0.05, 0.05), 0.006, bone, (I, at + [0.02, 0.05, 0.095]), brass, METAL)
    m.ball(at + [0, 0.43, 0.072], 0.018, bone, glow, GLOW, 8)
    m.ball(at + [0, 0.06, 0.1], 0.02, bone, glow, GLOW, 8)


def saimon(out):
    m = Hero(muscle="average", age=0.35, height=1.95, arms=1.22, torso=1.05, seed=24)
    m.skin([0.42, 0.23, 0.15], brow=(0.025, 0.017, 0.013))
    teal = [0.024, 0.07, 0.08]
    m.pants([0.075, 0.062, 0.05], 0.022)
    m.boots([0.06, 0.038, 0.027], 0.0, cuff=[0.085, 0.054, 0.036], straps=(0.13,))
    m.shirt([0.42, 0.37, 0.29], 0.018, 1.95, CLOTH)
    m.shirt([0.1, 0.066, 0.04], 0.026, -9, LEATHER, soft=8, neck=0.05, open_=0.02)
    coat(m, teal, 0.82, rag=0.1, flare=0.24, open_=0.07, sleeve=1.85)
    for s in (-1, 1):
        for k in range(6):
            y = m.waist + 0.02 + k * 0.065
            q = (np.abs(m.Y - y) < 0.03) & (m.Z > 0) & (m.arm < 0.3)
            x = s * (0.085 + (y - m.waist) * 0.12)
            z = m.Z[q & (np.abs(m.X - x) < 0.03)]
            if len(z):
                m.ball([x, y, z.max() + 0.045], 0.014, "spine_02" if k > 2 else "spine_01", GOLD, METAL, 8)
    for s in "lr":
        t = m.along(s)
        m.shell((t > 1.55) & (t < 1.88), 0.056, [0.035, 0.09, 0.1], CLOTH, soft=4, thick=0.03)
        m.shell(np.abs(t - 1.56) < 0.03, 0.062, GOLD, METAL, soft=2)
    m.belt([0.2, 0.14, 0.1], half=0.07, extra=0.05, buckle=None, mat=TEAM); m.belt(BROWN, half=0.035, extra=0.062, buckle=GOLD); m.pouch(-0.9); m.pouch(0.8, size=(0.07, 0.08, 0.05))
    m.panel(-1.2, -0.75, 0.42, [0.2, 0.14, 0.1], TEAM, r=0.23, flare=0.05, rag=0.1, n=6, seed=4)
    m.strap("l", BROWN, 0.052, 0.032)
    m.collar([0.36, 0.31, 0.24], CLOTH, r0=0.085, r1=0.07, drop=0.09, rag=0.03, up=0.05, thick=0.02)
    m.long_hair([0.035, 0.022, 0.016], 0.17, 95, wave=0.03, width=0.013)
    m.beard([0.035, 0.022, 0.016], 0.03, 260)
    # třírohý klobouk
    c = m.hc + [0, 0.175, -0.005]
    felt = np.array([0.045, 0.032, 0.026])
    m.lathe([(0.0001, 0.085), (0.06, 0.08), (0.098, 0.05), (0.112, 0.0), (0.114, -0.03)], 18, "head", (I, c), felt, LEATHER, squash=(1, 1.1))
    n, rows = 40, 6
    A = np.linspace(0, 2 * np.pi, n)
    g = np.zeros((rows, n, 3))
    for i, t in enumerate(np.linspace(0, 1, rows)):
        tri = 0.5 + 0.5 * np.cos(3 * A)   # 1 v rozích, 0 na zvednutých stranách
        r = 0.112 + t * (0.055 + 0.135 * tri)
        g[i] = np.stack([np.sin(A) * r, -0.028 + t * (0.115 * (1 - tri) - 0.012 * tri), np.cos(A) * r * 1.08], -1) + c
    m.sheet(g, lambda p, t, u: m.bw(len(p), head=1.0), felt * 1.3, LEATHER, thick=0.014)
    m.tube(g[-1], [0.009] * n, "head", GOLD, METAL, 6)
    m.lathe([(0.115, -0.02), (0.121, -0.015), (0.119, 0.012), (0.111, 0.016)], 18, "head", (I, c), [0.28, 0.05, 0.035], CLOTH, squash=(1, 1.1))
    p = np.repeat([c + [0.115, 0.04, -0.03]], 14, 0) + m.rng.normal(0, 0.008, (14, 3))
    m.tufts(p, np.repeat([[1.0, 0, 0]], 14, 0), m.bw(14, head=1.0), [0.25, 0.6, -0.85], 0.24, 0.013, [0.5, 0.48, 0.44], rng=m.rng, spread=0.12)
    pistol(m, "zbran", m.W[0], [0.1, 1.0, 0.75]); pistol(m, "zbran_l", m.W[1], [0.6, 0.2, 1.0])
    base = {"klid": "Idle", "beh": "Running_A", "uder1": "1H_Ranged_Shoot", "uder2": "1H_Ranged_Shoot", "kouzlo": "1H_Ranged_Shoot", "velke": "1H_Ranged_Shooting", "zasah": "Hit_A", "smrt": "Death_A", "navrat": "Spellcasting", "skok": "Jump_Full_Short"}
    m.finish(out, with_arms(base, gun_arms, {"klid": "idle", "beh": "run", "uder1": "aim", "uder2": "aim", "kouzlo": "aim", "velke": "aim", "skok": "run"}))


def leaves(m, a0, a1, y, low, count, color, seed, size=1.0, mat=TEAM, rows=2):
    q = np.random.default_rng(seed)
    for r_ in range(rows):
        for i in range(count):
            a = a0 + (a1 - a0) * (i + 0.5 * (r_ % 2) + 0.25) / count
            L = low * q.uniform(0.75, 1.15) * (1 - 0.3 * r_)
            wd = 0.05 * size * q.uniform(0.85, 1.2)
            T = np.linspace(0, 1, 6)
            g = np.zeros((6, 3, 3))
            rad = 0.19 + 0.012 * r_
            for j, t in enumerate(T):
                ww = wd * np.sin(np.pi * min(0.18 + t * 0.82, 1)) ** 0.7
                rr = rad + 0.13 * t ** 1.3
                for k, u in enumerate((-1, 0, 1)):
                    g[j, k] = [np.sin(a) * rr + np.cos(a) * u * ww, y - L * t, np.cos(a) * rr * 0.93 - np.sin(a) * u * ww]
                g[j, 1] += np.array([np.sin(a), 0, np.cos(a)]) * 0.018
            m.sheet(g, lambda p, t, u: m.legw(p, np.clip(t * 1.1 - 0.1, 0, 0.8)), np.array(color) * q.uniform(0.7, 1.4), mat, thick=0.008)


def liora(out):
    m = Hero("female", "average", age=0.05, height=1.9, arms=1.15, legs=1.05, torso=1.0, hands=1.18, seed=25)
    m.skin([0.52, 0.32, 0.23], brow=(0.2, 0.13, 0.06), lips=(0.4, 0.15, 0.12), eyes=(0.03, 0.1, 0.03))
    leaf, bark = [0.055, 0.085, 0.022], [0.1, 0.066, 0.036]
    m.pants([0.075, 0.052, 0.032], 0.016, LEATHER)
    m.boots(bark, 0.02, straps=(0.13, 0.2, 0.27, 0.34, 0.41), strap_color=(0.055, 0.036, 0.02))
    m.shirt(bark, 0.022, -9, LEATHER, soft=6, neck=0.1)
    # kůra: svislé pláty na trupu
    for i in range(16):
        a = i / 16 * 2 * np.pi
        for y, h in ((m.waist + 0.07, 0.15), (m.waist + 0.2, 0.15)):
            d = np.array([np.sin(a + (y > m.waist + 0.1) * 0.2), 0, np.cos(a + (y > m.waist + 0.1) * 0.2)])
            ring = (np.abs(m.Y - y) < 0.03) & (m.arm < 0.3)
            r_ = np.max((m.v @ d)[ring]) + 0.03
            p = d * r_ + [0, y, 0]
            m.block((0.062, h, 0.016), 0.012, "spine_02", (R.from_euler("yx", [np.arctan2(d[0], d[2]), 0.07]), p), np.array(bark) * m.rng.uniform(0.7, 1.5), LEATHER, taper=0.8)
            m.parts[-1][3] = np.repeat(m.near(p), len(m.parts[-1][0]), 0)
    m.belt(bark, half=0.03, extra=0.045, buckle=GOLD, gem=[0.3, 1.0, 0.25])
    leaves(m, -3.14, 3.14, m.waist - 0.02, 0.36, 15, leaf, 1)
    m.bracers(bark, 1.12, 1.95, trim=[0.05, 0.08, 0.02])
    m.cape([0.05, 0.075, 0.022], 1.05, 0.17, 0.2, TEAM, rag=0.3, seed=7)
    # listový límec
    nk = m.H["neck_01"]
    for i in range(22):
        a = i / 22 * 2 * np.pi
        d = np.array([np.sin(a) * 1.25, 0, np.cos(a) * 0.95])
        g = np.array([[nk + d * (0.075 + 0.17 * t) + [0, 0.02 - 0.12 * t ** 1.5, 0] + np.array([np.cos(a), 0, -np.sin(a)]) * u * 0.032 * np.sin(np.pi * min(0.2 + t * 0.8, 1)) for u in (-1, 0, 1)] for t in np.linspace(0, 1, 5)])
        m.sheet(g, lambda p, t, u: m.bw(len(p), spine_03=1.0), np.array(leaf) * m.rng.uniform(0.7, 1.5), TEAM, thick=0.008)
    gold = [0.5, 0.36, 0.15]
    m.long_hair(gold, 0.42, 140, wave=0.035)
    m.braid(m.hc + [0.1, 0.04, 0.03], m.H["spine_03"] + [0.11, -0.05, 0.14], gold, 0.018, tie=[0.05, 0.1, 0.03])
    for s in (-1, 1):
        e = m.hc + np.array([0.095 * s, 0.05, 0.0])
        m.tube([e, e + [0.05 * s, 0.035, -0.02], e + [0.1 * s, 0.085, -0.05]], [0.022, 0.017, 0.001], "head", [0.5, 0.3, 0.22], SKIN, 7)
        for k in range(4):
            p = m.hc + [s * (0.05 + 0.018 * k), 0.165 - 0.02 * k, 0.07 - 0.02 * k]
            m.tufts(p[None], unit(np.array([[s, 1.0, 0.3]])), m.bw(1, head=1.0), [s, 0.8, -0.5], 0.07, 0.016, [0.1, 0.2, 0.04], rng=m.rng, mat=CLOTH)
    # toulec
    q = R.from_euler("z", 0.45)
    c = m.H["spine_03"] + [0.02, -0.02, -0.2]
    m.lathe([(0.0001, -0.24), (0.055, -0.23), (0.06, 0.2), (0.07, 0.22), (0.052, 0.22), (0.05, 0.1)], 12, "spine_03", (q, c), bark, LEATHER)
    for i in range(6):
        o = q.apply([m.rng.uniform(-0.03, 0.03), 0.3, m.rng.uniform(-0.03, 0.03)])
        m.tube([c + o - q.apply([0, 0.2, 0]), c + o], [0.006, 0.006], "spine_03", bark, LEATHER, 5)
        m.block((0.03, 0.07, 0.004), 0.001, "spine_03", (q, c + o), [0.4, 0.42, 0.25], CLOTH)
    # luk: osa y svisle, z dopředu; tětiva vzadu
    w = m.W[1]
    T = np.linspace(-1, 1, 27)
    pts = np.stack([0.012 * np.sin(T * 9), T * 0.8, 0.02 - 0.3 * np.abs(T) ** 1.7 + 0.12 * np.clip(np.abs(T) - 0.82, 0, 1) * 3], 1) + w
    m.tube(pts, 0.024 * (1 - 0.72 * np.abs(T)) + 0.003, "zbran_l", [0.13, 0.08, 0.04], LEATHER, 7)
    m.tube(pts + [0.012, 0, 0.012], 0.011 * (1 - 0.7 * np.abs(T)) + 0.002, "zbran_l", [0.06, 0.1, 0.03], LEATHER, 5)
    for t in (-0.75, -0.5, -0.3, 0.3, 0.5, 0.75):
        p = w + [0, t * 0.8, 0.02 - 0.3 * abs(t) ** 1.7]
        m.tufts(p[None], np.array([[1.0, 0, 0]]), m.bw(1, zbran_l=1.0), [0.4 * np.sign(t), 0.5, 0.8], 0.09, 0.02, [0.12, 0.26, 0.05], rng=m.rng, mat=CLOTH)
    m.tube([pts[1], pts[-2]], [0.004, 0.004], "zbran_l", [0.75, 0.85, 0.35], GLOW, 4)
    m.b.add_bone("sip", "zbran", m.W[0])
    a = m.W[0]
    m.tube([a - [0, 0.05, 0], a + [0, 0.62, 0]], [0.008, 0.008], "sip", [1.0, 0.75, 0.2], GLOW, 5)
    m.lathe([(0.0001, 0.74), (0.026, 0.64), (0.006, 0.6)], 5, "sip", (I, a), [1.0, 0.8, 0.3], GLOW)
    base = {"klid": "Idle", "beh": "Running_A", "uder1": "2H_Ranged_Shoot", "uder2": "2H_Ranged_Shoot", "kouzlo": "2H_Ranged_Shoot", "velke": "2H_Ranged_Shooting", "zasah": "Hit_A", "smrt": "Death_A", "navrat": "Spellcasting", "skok": "Jump_Full_Short"}
    m.finish(out, with_arms(base, bow_arms, {"klid": "idle", "beh": "run", "uder1": "aim", "uder2": "aim", "kouzlo": "aim", "velke": "aim", "skok": "run"}))


# --- supporti ---

def ramona(out):
    lift = 0.2
    m = Hero("female", "average", age=0.05, height=1.78, arms=1.12, legs=1.0, torso=1.0, hands=1.2, lift=lift, seed=26)
    b, H = m.b, m.H
    hip = H["pelvis"]
    m.skin([0.48, 0.28, 0.19], keep=np.where(np.arange(len(m.v)) < 13380, m.legs < 0.35, False), brow=(0.2, 0.07, 0.03), lips=(0.38, 0.12, 0.1), eyes=(0.03, 0.12, 0.04))
    coat_, cream, dark = np.array([0.32, 0.15, 0.06]), np.array([0.5, 0.42, 0.32]), np.array([0.05, 0.035, 0.028])
    # tělo antilopy: hrudník, hřbet, záď
    Tz = np.array([0.12, 0.13, 0.09, 0.0, -0.13, -0.28, -0.45, -0.62, -0.78, -0.9, -0.97, -1.0])
    Ty = np.array([-0.05, -0.08, -0.13, -0.16, -0.15, -0.14, -0.13, -0.12, -0.1, -0.1, -0.12, -0.13]) + hip[1] + 0.05
    Rx = np.array([0.02, 0.09, 0.15, 0.185, 0.2, 0.205, 0.2, 0.19, 0.185, 0.16, 0.1, 0.01])
    Ry = np.array([0.02, 0.12, 0.19, 0.225, 0.225, 0.215, 0.2, 0.195, 0.2, 0.18, 0.11, 0.01])
    n = 22
    vv, cc, ff = [], [], []
    for i in range(12):
        for j in range(n):
            a = 2 * np.pi * j / n
            vv.append([np.sin(a) * Rx[i], Ty[i] + np.cos(a) * Ry[i], Tz[i]])
            k = np.clip(-np.cos(a) * 1.4 - 0.35, 0, 1)
            cc.append(coat_ * (1 - k) + cream * k + (np.cos(a) > 0.93) * -0.06 * coat_)
            if i < 11:
                q = (j + 1) % n
                ff.append([i * n + j, i * n + q, (i + 1) * n + q, (i + 1) * n + j])
    vv, cc, ff = np.array(vv), np.clip(cc, 0, 1), np.array(ff)
    if np.dot(normals(vv, ff)[5 * n], [0, 1, 0]) < 0:
        ff = ff[:, ::-1]
    for i, z in enumerate((-0.35, -0.7)):
        b.add_bone("hrbet_%d" % i, "pelvis" if i == 0 else "hrbet_0", [0, Ty[5], z])
    def bodyw(p):
        x = m.bw(len(p))
        s = np.clip((-p[:, 2] - 0.05) / 0.32, 0, 2)
        for i, k in enumerate(("pelvis", "hrbet_0", "hrbet_1")):
            x[:, b.bones.index(k)] = np.clip(1 - np.abs(s - i), 0, 1)
        return x
    m.raw(vv, ff, bodyw(vv), cc, HAIR)
    nn = normals(vv, ff)
    p = m.rng.integers(n, 11 * n, 900)
    jit = vv[p] + m.rng.normal(0, 0.02, (900, 3))
    m.tufts(jit, nn[p], bodyw(jit), [0, -0.35, -1], 0.045, 0.009, cc[p] * m.rng.uniform(0.85, 1.2, (900, 1)), rng=m.rng, spread=0.12)
    # světlé skvrny
    for i in range(46):
        a, z = m.rng.uniform(-1.35, 1.35), m.rng.uniform(-0.9, -0.12)
        rx, ry, y = np.interp(z, Tz[::-1], Rx[::-1]), np.interp(z, Tz[::-1], Ry[::-1]), np.interp(z, Tz[::-1], Ty[::-1])
        q = np.array([np.sin(a) * rx, y + np.cos(a) * ry, z])
        d = unit(np.array([np.sin(a), np.cos(a), 0.0]))
        m.lathe([(0.0001, 0.02), (0.016, 0.017), (0.02, 0.008)], 8, "pelvis", (turn(np.array([0, 1.0, 0]), d), q), cream * 1.25, HAIR)
        m.parts[-1][3] = np.repeat(bodyw(q[None]), len(m.parts[-1][0]), 0)
    # ocásek
    t = np.array([0, Ty[-2] + 0.08, -0.97])
    p = np.repeat(t[None], 40, 0) + m.rng.normal(0, 0.018, (40, 3))
    m.tufts(p, np.repeat([[0, 0.3, -1.0]], 40, 0), m.bw(40, hrbet_1=1.0), [0, -0.75, -0.6], 0.2, 0.013, cream * 1.2, rng=m.rng)
    # čtyři nohy, každá se třemi klouby
    self_legs = []
    for front in (True, False):
        for s in (-1, 1):
            k = ("p" if front else "z") + ("l" if s > 0 else "r")
            z = 0.02 if front else -0.8
            y0 = Ty[3] - 0.06
            pts = ([[0.115 * s, y0, z], [0.112 * s, y0 * 0.55, z + 0.02], [0.11 * s, 0.13, z + 0.005], [0.11 * s, 0.055, z + 0.035]] if front else
                   [[0.12 * s, y0 + 0.02, z], [0.115 * s, y0 * 0.62, z + 0.06], [0.11 * s, y0 * 0.42, z - 0.1], [0.11 * s, 0.055, z - 0.05]])
            pts = np.array(pts)
            par = "pelvis" if front else "hrbet_1"
            for i, nme in enumerate(("noha_", "holen_", "kopyto_")):
                b.add_bone(nme + k, par if i == 0 else ("noha_", "holen_")[i - 1] + k, pts[i])
            fine = np.vstack([pts[0] + [0, 0.06, 0], pts[0], (pts[0] * 0.6 + pts[1] * 0.4), pts[1] + [0, 0.05, 0], pts[1], pts[1] - (pts[1] - pts[2]) * 0.25, (pts[1] + pts[2]) / 2, pts[2], (pts[2] + pts[3]) / 2, pts[3]])
            rad = np.array([0.07, 0.1, 0.078, 0.052, 0.049, 0.036, 0.03, 0.033, 0.025, 0.027]) if front else np.array([0.09, 0.125, 0.1, 0.066, 0.055, 0.047, 0.04, 0.04, 0.026, 0.027])
            seg = np.array([0, 0, 0, 0.35, 0.6, 1, 1, 1.5, 2, 2])
            w = np.zeros((10, len(b.bones)))
            for i, nme in enumerate(("noha_", "holen_", "kopyto_")):
                w[:, b.bones.index(nme + k)] = np.clip(1 - np.abs(seg - i), 0, 1)
            col = np.outer(np.linspace(1.0, 1.0, 10), coat_) + np.linspace(0, 1, 10)[:, None] ** 2 * (cream * 0.6 - coat_ * 0.6)
            m.tube(fine, rad, w, col, HAIR, 10)
            m.lathe([(0.024, 0.045), (0.036, 0.0), (0.04, -0.05), (0.0001, -0.052)], 8, "kopyto_" + k, (I, pts[3] + [0, 0.0, 0.008]), dark, METAL)
            self_legs.append((k, front, s))
    # přechod mezi člověkem a zvířetem
    sel = np.where((np.abs(m.Y[:13380] - m.waist + 0.06) < 0.07) & (m.arm[:13380] < 0.3))[0]
    p = m.rng.choice(sel, 330)
    m.tufts(m.v[p], b.n[p], b.W[p], [0, -1, 0], 0.09, 0.013, coat_ * m.rng.uniform(0.8, 1.25, (330, 1)), rng=m.rng, spread=0.15)
    ch = H["spine_03"][1]
    lea = [0.1, 0.055, 0.032]
    m.shirt(lea, 0.024, -9, LEATHER, soft=7, neck=0.25, low=ch - 0.11)
    for i in range(18):
        a = i / 18 * 2 * np.pi
        d = np.array([np.sin(a), 0, np.cos(a)])
        ring = (np.abs(m.Y - ch + 0.1) < 0.03) & (m.arm < 0.3)
        r_ = np.max((m.v @ d)[ring]) + 0.02
        g = np.array([[d * (r_ + 0.03 * t) + [0, ch - 0.09 - 0.11 * t, 0] + np.array([np.cos(a), 0, -np.sin(a)]) * u * 0.028 * np.sin(np.pi * min(0.25 + t * 0.75, 1)) for u in (-1, 0, 1)] for t in np.linspace(0, 1, 5)])
        m.sheet(g, lambda p, t, u: m.bw(len(p), spine_02=0.5, spine_03=0.5), np.array([0.08, 0.17, 0.035]) * m.rng.uniform(0.7, 1.4), CLOTH, thick=0.008)
    for s in "lr":
        t = m.along(s)
        m.shell(np.abs(t - 1.86) < 0.05, 0.016, GOLD, METAL, soft=2); m.shell(np.abs(t - 0.55) < 0.05, 0.014, GOLD, METAL, soft=2)
    m.shell((m.along("l") > 1.2) & (m.along("l") < 1.75), 0.012, [0.42, 0.36, 0.27], CLOTH, soft=2)
    green = [0.09, 0.115, 0.06]
    m.cape(green, 0.85, 0.18, 0.17, TEAM, rag=0.16, seed=8)
    m.collar(green, TEAM, r1=0.13, drop=0.12, rag=0.03)
    red = [0.34, 0.1, 0.03]
    m.long_hair(red, 0.42, 170, wave=0.07, width=0.015)
    for s in (-1, 1):
        base = m.hc + np.array([0.05 * s, 0.165, 0.045])
        T = np.linspace(0, 1, 24)
        pts = base + np.stack([s * (0.05 * T + 0.035 * np.sin(T * 5)), 0.36 * T, -0.05 * np.sin(T * 3.5)], 1)
        m.tube(pts, (0.026 * (1 - T) ** 0.8 + 0.002) * (1 + 0.14 * np.sin(T * 70)), "head", np.outer(np.linspace(1.3, 0.7, 24), [0.1, 0.07, 0.05]), STONE, 8)
        e = m.hc + np.array([0.105 * s, 0.1, 0.0])
        d = unit(np.array([s, 0.35, -0.1]))
        m.lathe([(0.0001, 0.17), (0.028, 0.12), (0.042, 0.06), (0.02, 0.0)], 9, "head", (turn(np.array([0, 1.0, 0]), d), e), coat_, HAIR, squash=(1, 0.4))
        m.lathe([(0.0001, 0.145), (0.018, 0.1), (0.026, 0.055), (0.01, 0.02)], 9, "head", (turn(np.array([0, 1.0, 0]), d), e + [0, 0.0, 0.014]), [0.5, 0.33, 0.27], SKIN, squash=(1, 0.4))
    at = m.W[0] + b.palm("r") * 0.17
    m.ball(at, 0.062, "zbran", [0.18, 1.0, 0.2], GLOW, 14)
    # chůze: diagonální pár nohou proti sobě
    order = {"pl": 0.0, "pr": np.pi, "zl": np.pi + 0.5, "zr": 0.5}

    def gait(run, amp, orb=False):
        def f(a):
            q = a.p * 2 * np.pi * run
            flat = R.from_quat(np.tile([0, 0, 0, 1.0], (a.k, 1)))
            rx = lambda x: R.from_rotvec(np.outer(x, [1.0, 0, 0]))
            a.hip[:] = a.hip * [1, 0.25, 0.2] + np.outer(np.abs(np.sin(q)) * 0.035 * (amp > 0.2), [0, 1, 0])
            a.G["pelvis"] = rx(np.sin(q) * 0.03 * amp)
            a.G["hrbet_0"], a.G["hrbet_1"] = rx(np.sin(q + 1) * 0.06 * amp), rx(np.sin(q + 1.6) * 0.08 * amp)
            for k, ph in order.items():
                s, back = np.sin(q + ph), k[0] == "z"
                up = np.clip(np.cos(q + ph), 0, 1)
                th = -s * 0.75 * amp
                a.G["noha_" + k] = rx(th)
                a.G["holen_" + k] = rx(th + up * (1.15 if not back else 0.85) * amp)
                a.G["kopyto_" + k] = rx(th + up * (1.5 if not back else 0.4) * amp)
            a.place()
            if orb:
                orb_arms("r")(a)
        return f
    kit = dict(CAST)
    kit["zasah"], kit["smrt"] = "Hit_A", "Death_B"
    m.finish(out, {k: (c, {"arms": gait({"beh": 1, "smrt": 0}.get(k, 1), {"beh": 1.0, "smrt": 0.0}.get(k, 0.05), k in ("klid", "beh"))}) for k, c in kit.items()}, grip=())


def dexa(out):
    m = Hero("female", "max", age=0.2, height=1.93, arms=1.3, legs=1.1, torso=1.06, seed=27)
    m.skin([0.5, 0.3, 0.21], brow=(0.18, 0.11, 0.05), lips=(0.38, 0.13, 0.11), eyes=(0.04, 0.08, 0.13))
    steel, gold = [0.2, 0.2, 0.215], [0.4, 0.27, 0.1]
    m.pants([0.06, 0.055, 0.055], 0.018); m.boots(steel, -0.02, mat=METAL)
    m.greaves(steel, gold)
    m.shirt([0.07, 0.068, 0.075], 0.018, 1.9, METAL)
    m.plate(steel, 0.036, 0.02, gold)
    m.shell((np.abs(m.X) < 0.014) & (m.Z > 0) & (m.arm < 0.3) & (m.Y > m.waist + 0.05) & (m.neck < 0.3), 0.05, gold, METAL, soft=1)
    m.collar(steel, METAL, r0=0.1, r1=0.06, drop=0.09, rag=0.0, up=0.055, thick=0.015, folds=0)
    m.belt(BROWN, half=0.045, buckle=gold); m.pouch(-1.4)
    for a in (-1.35, -0.8, 0.8, 1.35):
        m.panel(a - 0.28, a + 0.28, 0.25, steel, METAL, r=0.195, flare=0.09, rag=0.03, n=7, folds=0, scallop=1)
    cream = [0.38, 0.32, 0.22]
    m.panel(-0.5, 0.5, 0.42, cream, TEAM, r=0.19, flare=0.08, rag=0.05, seed=2)
    m.panel(1.5, 4.78, 0.42, cream, TEAM, r=0.185, flare=0.05, rag=0.08, seed=3)
    for s in "lr":
        m.pauldron(s, 0.14, 3, steel, gold)
    m.bracers(steel, 1.12, 1.95, trim=gold, mat=METAL, off=0.026); m.gloves([0.05, 0.034, 0.026])
    m.cape(cream, 1.38, 0.19, 0.27, TEAM, rag=0.1, seed=9, edge=gold)
    hair = [0.42, 0.28, 0.13]
    m.short_hair(hair, 0.085, 600, way=(0, -1.0, -3.2), width=0.011)
    m.braid(m.hc + [0.02, 0.05, -0.12], m.H["spine_03"] + [-0.16, 0.06, 0.11], hair, 0.03, sag=(-0.09, 0.04, -0.06), tie=gold)
    m.tube([m.hc + [np.sin(a) * 0.107, 0.125 - 0.02 * np.cos(a), np.cos(a) * 0.122 + 0.012] for a in np.linspace(-1.9, 1.9, 20)], [0.007] * 20, "head", gold, METAL, 6)
    w = m.W[0]
    m.grip("zbran", w, 0.24)
    m.ball(w - [0, 0.15, 0], 0.03, "zbran", gold, METAL)
    m.block((0.27, 0.035, 0.05), 0.012, "zbran", (I, w + [0, 0.13, 0]), gold, METAL)
    m.blade("zbran", w, 0.14, 0.98, 0.044, [0.3, 0.3, 0.32], [0.32, 0.32, 0.34], tip=0.85)
    m.parts[-1][5][:] = METAL
    # štít: slunce, žhavý střed, pravý okraj pohlcený temnou hmotou; z míří ven
    c = m.W[1] + [0, 0.0, 0.15]
    disc = [0.34, 0.24, 0.11]
    m.lathe([(0.0001, 0.05), (0.15, 0.048), (0.33, 0.02), (0.4, -0.02), (0.4, -0.035), (0.0001, 0.02)], 36, "zbran_l", (FRONT, c), disc, METAL)
    m.lathe([(0.385, 0.01), (0.42, -0.005), (0.42, -0.035), (0.385, -0.04)], 36, "zbran_l", (FRONT, c), [0.26, 0.17, 0.07], METAL)
    m.lathe([(0.0001, 0.085), (0.07, 0.078), (0.11, 0.05)], 20, "zbran_l", (FRONT, c), [1.0, 0.35, 0.04], GLOW)
    m.lathe([(0.105, 0.06), (0.125, 0.072), (0.14, 0.045)], 24, "zbran_l", (FRONT, c), gold, METAL)
    for i in range(12):
        a = i * np.pi / 6
        d = np.array([np.sin(a), np.cos(a), 0])
        L = 0.17 if i % 2 == 0 else 0.11
        m.tube([c + d * 0.14 + [0, 0, 0.05], c + d * (0.14 + L * 0.5) + np.array([d[1], -d[0], 0]) * 0.012 + [0, 0, 0.045], c + d * (0.14 + L) + [0, 0, 0.032]], [0.024, 0.015, 0.001], "zbran_l", [0.5, 0.34, 0.13], METAL, 5)
    for i in range(16):
        a = i * np.pi / 8 + 0.2
        m.ball(c + [np.sin(a) * 0.36, np.cos(a) * 0.36, 0.012], 0.013, "zbran_l", [0.5, 0.34, 0.13], METAL, 6)
    for i in range(9):
        a = m.rng.uniform(0.9, 2.3)
        r_ = m.rng.uniform(0.3, 0.42)
        q = c + [np.sin(a) * r_, np.cos(a) * r_, 0.02]
        s = m.rng.uniform(0.05, 0.1)
        m.block((s, s * 0.8, 0.03), 0.01, "zbran_l", (R.from_euler("zy", [a, m.rng.uniform(-0.4, 0.4)]), q), [0.03, 0.022, 0.045], STONE)
        m.block((0.008, s * 1.2, 0.034), 0.002, "zbran_l", (R.from_euler("z", a + 0.6), q + [0, 0, 0.005]), [0.45, 0.1, 1.0], GLOW)
    m.finish(out, with_arms(SHIELD, shield_arms, {"klid": "idle", "beh": "run", "uder1": "idle", "uder2": "idle", "velke": "idle", "kouzlo": "bash", "zasah": "idle", "skok": "idle"}))


def orsek(out):
    m = Hero(muscle="average", weight="max", age=0.85, height=1.86, arms=1.25, legs=1.1, torso=1.12, neck=1.15, seed=28)
    m.skin([0.47, 0.26, 0.18], brow=(0.3, 0.28, 0.25))
    plum, vest = [0.11, 0.02, 0.05], [0.09, 0.026, 0.045]
    m.pants([0.035, 0.032, 0.034], 0.026); m.boots([0.05, 0.034, 0.026], -0.04, cuff=[0.065, 0.045, 0.034])
    m.shirt([0.38, 0.34, 0.27], 0.018, 1.98, CLOTH)
    m.shirt([0.15, 0.07, 0.09], 0.03, -9, TEAM, soft=8, neck=0.08)
    fz = lambda y: m.Z[(np.abs(m.X) < 0.05) & (np.abs(m.Y - y) < 0.03)].max()
    for k in range(6):
        y = m.waist + 0.06 + k * 0.06
        m.ball([0, y, fz(y) + 0.036], 0.012, "spine_02", GOLD, METAL, 8)
    coat(m, plum, 0.8, rag=0.03, flare=0.2, open_=0.1, sleeve=1.85, off=0.05, r=0.24)
    for s in "lr":
        t = m.along(s)
        m.shell((t > 1.58) & (t < 1.88), 0.07, [0.13, 0.028, 0.062], CLOTH, soft=4, thick=0.03)
    # zlaté šňůry na kabátě
    for s in (-1, 1):
        for k in range(6):
            y = m.waist + 0.0 + k * 0.062
            x = s * (0.15 + (y - m.waist) * 0.12)
            q = (np.abs(m.Y - y) < 0.03) & (np.abs(m.X - x) < 0.04) & (m.arm < 0.3)
            if q.any():
                z = m.Z[q].max() + 0.062
                m.block((0.075, 0.012, 0.012), 0.004, "spine_02" if k > 2 else "spine_01", (R.from_euler("y", 0.5 * s), np.array([x, y, z])), GOLD, METAL)
    m.belt(BROWN, half=0.05, extra=0.055, buckle=GOLD); m.pouch(0.75); m.pouch(-0.85, size=(0.1, 0.12, 0.07)); m.pouch(-0.45, size=(0.05, 0.08, 0.05))
    # kožešinový límec
    fv, _, fn = m.shell((m.neck < 0.55) & (m.Y > m.H["clavicle_l"][1] - 0.02) & (m.arm < 0.5) & ~((m.Z > m.H["neck_01"][2] + 0.03) & (np.abs(m.X) < 0.045)), 0.055, [0.1, 0.07, 0.045], HAIR, soft=5, thick=0.04)
    p = m.rng.integers(0, len(fv), 420)
    m.tufts(fv[p], fn[p], m.near(fv[p]), unit((fv[p] - m.H["neck_01"]) * [1, 0.2, 1]) * 0.7 + [0, -0.8, 0], 0.08, 0.015, np.array([0.15, 0.1, 0.06]) * m.rng.uniform(0.6, 1.4, (420, 1)), rng=m.rng)
    m.strap("l", BROWN, 0.05)
    m.beard([0.42, 0.4, 0.37], 0.1, 420, low=0.21, width=0.012)
    # černá perla místo oka
    m.ball(m.ex["l"] + [0, 0, 0.007], 0.02, "head", [0.012, 0.01, 0.02], METAL, 12)
    m.tube([m.hc + [np.sin(a) * 0.107, 0.04 + 0.055 * np.cos(a + 0.5), np.cos(a) * 0.125 + 0.008] for a in np.linspace(-np.pi, np.pi, 24)], [0.005] * 24, "head", [0.03, 0.02, 0.018], LEATHER, 5)
    # hůl s lucernou v levé ruce, z dopředu
    w = m.W[1]
    T = np.linspace(0, 1, 20)
    pts = np.stack([0.018 * np.sin(T * 14), -1.0 + 1.75 * T, 0.012 * np.cos(T * 11)], 1)
    hook = np.array([[0.02, 0.82, 0.05], [0.02, 0.87, 0.13], [0.02, 0.84, 0.22]])
    m.tube(np.vstack([pts, hook]) + w, np.concatenate([0.024 + 0.006 * np.sin(T * 17), [0.02, 0.016, 0.01]]), "zbran_l", [0.11, 0.065, 0.035], LEATHER, 8)
    L = w + [0.02, 0.68, 0.22]
    m.tube([L + [0, 0.16, 0], L + [0, 0.08, 0]], [0.004, 0.004], "zbran_l", GOLD, METAL, 5)
    m.lathe([(0.0001, 0.1), (0.03, 0.08), (0.055, 0.05), (0.05, 0.045)], 8, "zbran_l", (I, L), [0.3, 0.19, 0.07], METAL, hard=True)
    m.lathe([(0.038, 0.05), (0.042, 0.0), (0.038, -0.05)], 8, "zbran_l", (I, L), [1.0, 0.5, 0.12], GLOW)
    m.lathe([(0.048, -0.045), (0.056, -0.055), (0.05, -0.075), (0.0001, -0.08)], 8, "zbran_l", (I, L), [0.3, 0.19, 0.07], METAL, hard=True)
    for i in range(4):
        a = i * np.pi / 2 + 0.4
        m.tube([L + [np.sin(a) * 0.05, 0.05, np.cos(a) * 0.05], L + [np.sin(a) * 0.05, -0.05, np.cos(a) * 0.05]], [0.005, 0.005], "zbran_l", [0.3, 0.19, 0.07], METAL, 4)
    # perly nad pravou dlaní krouží
    at = m.W[0] + m.b.palm("r") * 0.2
    m.ball(at, 0.055, "zbran", [0.025, 0.018, 0.045], METAL, 14)
    m.lathe([(0.062, -0.006), (0.068, 0.0), (0.062, 0.006)], 20, "zbran", (R.from_euler("x", 0.5), at), [0.45, 0.12, 1.0], GLOW)
    m.b.add_bone("perly", "spine_03", m.H["spine_03"])
    for i in range(8):
        a = i * np.pi / 4
        m.ball(m.H["spine_03"] + [np.sin(a) * 0.62, -0.08 + 0.08 * np.sin(i * 2.4), np.cos(a) * 0.62], 0.028 + 0.012 * (i % 3), "perly", [0.05, 0.03, 0.085], METAL, 10)
    kit = dict(CAST)
    kit["beh"] = "Running_B"
    m.finish(out, with_arms(kit, staff_arms, {"klid": "idle", "beh": "run", "uder1": "cast", "uder2": "cast", "kouzlo": "cast", "velke": "cast"}), grip=("l",))


def tint2(a, b, soft=0.35):
    def f(p, t):
        k = np.clip(0.5 + p[:, :1] / soft, 0, 1)
        return np.array(a) * (1 - k) + np.array(b) * k
    return f


ALL = {"naela": naela, "ishara": ishara, "vandal": vandal, "saimon": saimon, "liora": liora, "ramona": ramona, "dexa": dexa, "orsek": orsek}
