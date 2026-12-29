"""Hrdinové podle schválených obrázků. Použití: python3 hrdinove.py výstupní_složka [jména]"""
import sys
from satnik import *


def scars(m, tone, lines, color=(0.45, 0.06, 0.04)):
    pass


def tint2(a, b, soft=0.35):
    """Dvoubarevná látka: pravá půlka a, levá b."""
    def f(p, t):
        k = np.clip(0.5 + p[:, :1] / soft, 0, 1)
        return np.array(a) * (1 - k) + np.array(b) * k
    return f


def gromar(out):
    m = Hero(muscle="max", weight="max", age=0.6, height=2.0, arms=1.75, legs=1.5, torso=1.35, neck=1.7, head=1.02, hands=1.75, seed=11,
             extra={"head/head-square": 1.0, "chin/chin-width-incr": 1.0})
    rock = [0.17, 0.155, 0.15]
    b = m.b
    # tělo z kamenných ker: povrch se hrubě zvlní
    v = m.v
    lump = 0.018 * (np.sin(v[:, 0] * 31 + 2 * np.sin(v[:, 1] * 17)) * np.sin(v[:, 1] * 27) * np.sin(v[:, 2] * 29 + 1)) * (m.head < 0.3) * (m.hand < 0.3)
    b.v = v + b.n * lump[:, None]
    b.n = normals(b.v, b.f)
    m.masks()
    m.skin(rock, brow=None, glow=[1.0, 0.3, 0.05], mat=LAVA, cavity=14, shade=0.6)
    for i in range(70):
        # vystouplé kameny na ramenou, zádech a stehnech
        k = m.rng.integers(0, 13380)
        if m.head[k] > 0.2 or m.hand[k] > 0.3 or m.Y[k] < 0.15 or (m.Z[k] > 0 and m.arm[k] < 0.3 and m.Y[k] > m.waist):
            continue
        s = m.rng.uniform(0.06, 0.13)
        n0 = len(m.parts)
        m.block((s, s * 0.8, s * 0.7), s * 0.18, "pelvis", (R.from_rotvec(m.rng.normal(0, 1, 3)), v[k] + b.n[k] * 0.01), np.array(rock) * m.rng.uniform(0.7, 1.2), STONE)
        m.parts[-1][3] = np.repeat(b.W[k][None], len(m.parts[-1][0]), 0)
    m.beard([0.3, 0.28, 0.25], length=0.17, n=420, low=0.22, width=0.015)
    for s in "lr":
        m.pauldron(s, 0.21, 3, IRON, [0.16, 0.12, 0.08], spike=True)
    m.bracers(IRON, 1.12, 1.95, trim=[0.16, 0.11, 0.07], mat=METAL, off=0.04)
    rx, rz, cz, Y = m.belt([0.055, 0.04, 0.032], half=0.08, buckle=None)
    for a in np.linspace(-1.2, 1.2, 5):
        m.block((0.12, 0.13, 0.03), 0.015, "pelvis", (R.from_euler("y", a), np.array([np.sin(a) * rx, Y, cz + np.cos(a) * rz])), IRON, METAL)
    for a0, a1, low, sd in ((-0.6, 0.6, 0.62, 1), (0.5, 2.0, 0.42, 2), (-2.0, -0.5, 0.42, 3), (1.9, 4.38, 0.5, 4)):
        m.panel(a0, a1, low, [0.085, 0.062, 0.045], TEAM, r=rx * 0.94, flare=0.1, rag=0.2, seed=sd)
    # řetězy a klíč od bran
    ch = m.H["spine_03"]
    fz = m.Z[(np.abs(m.X) < 0.05) & (np.abs(m.Y - ch[1]) < 0.05)].max() + 0.05
    key = np.array([0, ch[1] - 0.05, fz + 0.03])
    for s in (-1, 1):
        a = np.array([0.2 * s, m.H["clavicle_l"][1] + 0.05, fz - 0.12])
        for i in range(11):
            p = a + (key - a) * i / 10 + [0, 0, 0.05 * np.sin(np.pi * i / 10)]
            m.block((0.028, 0.05, 0.02), 0.008, "spine_03", (R.from_euler("yz", [i % 2 * 1.3, 0.7 * s]), p), IRON, METAL)
    m.tube([key + [np.cos(q) * 0.055, np.sin(q) * 0.055, 0] for q in np.linspace(0, 2 * np.pi, 13)], [0.013] * 13, "spine_03", GOLD, METAL, 6)
    m.block((0.035, 0.3, 0.03), 0.008, "spine_02", (I, key + [0, -0.2, 0]), GOLD, METAL)
    m.block((0.12, 0.035, 0.03), 0.008, "spine_02", (I, key + [0.04, -0.33, 0]), GOLD, METAL)
    m.block((0.09, 0.035, 0.03), 0.008, "spine_02", (I, key + [0.03, -0.26, 0]), GOLD, METAL)
    m.finish(out, FISTS)


def brenna(out):
    m = Hero("female", "max", age=0.15, height=1.88, arms=1.45, legs=1.12, torso=1.05, hands=1.25, seed=12)
    m.skin([0.47, 0.25, 0.17], brow=(0.16, 0.05, 0.02), lips=(0.35, 0.1, 0.08), eyes=(0.05, 0.09, 0.03))
    leather, red = [0.1, 0.058, 0.034], [0.3, 0.085, 0.025]
    m.pants([0.04, 0.034, 0.032])
    m.boots([0.055, 0.036, 0.026], -0.06, cuff=[0.07, 0.045, 0.03], straps=(0.15, 0.24, 0.33))
    m.shirt([0.05, 0.042, 0.04], 0.016, -9, TEAM)
    m.shirt(leather, 0.034, -9, LEATHER, soft=9, neck=0.05, mask=(m.Y < m.H["clavicle_l"][1] - 0.02))
    for s in (-1, 1):
        m.shell((np.abs(m.X - 0.085 * s) < 0.024) & (m.neck < 0.35) & (m.Y > m.H["spine_03"][1]), 0.036, leather, LEATHER, soft=2)
    m.belt([0.05, 0.032, 0.024], half=0.045, buckle=STEEL)
    m.pouch(1.2); m.pouch(1.75, size=(0.07, 0.12, 0.05)); m.pouch(-1.5)
    m.panel(-0.95, 0.95, 0.52, leather, LEATHER, r=0.185, flare=0.1, rag=0.09, seed=1)
    m.panel(0.85, 5.43, 0.24, [0.06, 0.045, 0.036], TEAM, r=0.185, flare=0.07, rag=0.05, seed=2)
    # řetěz s hákem u pasu
    rx, rz, cz, Y = m.ring
    for i in range(12):
        a = -0.9 + i * 0.1
        m.block((0.02, 0.034, 0.014), 0.005, "pelvis", (R.from_euler("yx", [a, i % 2 * 1.2]), np.array([np.sin(a) * (rx + 0.02), Y - 0.04 - 0.07 * np.sin(np.pi * i / 11), cz + np.cos(a) * (rz + 0.02)])), IRON, METAL)
    m.bracers([0.06, 0.04, 0.03], 1.25, 1.98, trim=STEEL)
    m.gloves([0.05, 0.034, 0.027])
    m.pauldron("l", 0.13, 3, STEEL, IRON)
    m.strap("l")
    # zrzavé vlasy: vyholený bok, hřeben a cop
    m.short_hair(red, 0.055, 380, line=0.055, way=(0.1, 0.35, -0.8), width=0.012)
    m.braid(m.hc + [-0.05, 0.1, -0.1], m.H["spine_03"] + [-0.13, 0.02, 0.13], red, 0.026, sag=(-0.09, 0, -0.02), tie=GOLD)
    m.braid(m.hc + [0.0, 0.17, -0.08], m.H["spine_03"] + [0.0, -0.02, -0.17], red, 0.03, sag=(0, 0.02, -0.05), tie=GOLD)
    # pravá: kladivo a čepel (hra ukazuje jen jedno), levá: čepel
    r_, l_ = m.W
    hot = [1.0, 0.3, 0.04]
    b = m.b
    for name, par, at in (("kladivo", "zbran", r_), ("cepel", "zbran", r_), ("cepel_l", "zbran_l", l_)):
        b.add_bone(name, par, at)
    m.lathe([(0.018, -0.35), (0.021, 0), (0.018, 0.62)], 9, "kladivo", (I, r_), WOOD, LEATHER)
    hd = r_ + [0, 0.66, 0]
    m.block((0.17, 0.19, 0.24), 0.03, "kladivo", (I, hd), IRON, METAL)
    for s in (-1, 1):
        m.block((0.21, 0.23, 0.11), 0.035, "kladivo", (I, hd + [0, 0, 0.16 * s]), [0.12, 0.07, 0.05], METAL)
        m.block((0.15, 0.17, 0.02), 0.03, "kladivo", (I, hd + [0, 0, 0.215 * s]), hot, GLOW)
        for sx in (-1, 1):
            m.block((0.01, 0.15, 0.018), 0.003, "kladivo", (R.from_euler("x", 0.6 * s), hd + [0.107 * sx, 0, 0.16 * s]), hot, GLOW)
    for bone, at in (("cepel", r_), ("cepel_l", l_)):
        m.grip(bone, at)
        m.block((0.14, 0.03, 0.05), 0.01, bone, (I, at + [0, 0.13, 0]), IRON, METAL)
        m.blade(bone, at, 0.14, 0.68, 0.055, [0.35, 0.1, 0.03], hot, curve=0.06, tip=0.8)
    m.finish(out, DUAL)


def kiril(out):
    m = Hero(muscle="average", age=0.2, height=1.93, arms=1.25, torso=1.08, seed=13)
    b = m.b
    dark, team = [0.024, 0.026, 0.034], [0.03, 0.036, 0.05]
    m.skin([0.3, 0.2, 0.17], keep=np.where(np.arange(len(m.v)) < 13380, (m.neck > 0.4) | (m.hand > 0.2), False), brow=None, glow=[0.1, 1.0, 0.85])
    # maska
    m.shell((m.head > 0.5) & (m.Z > m.hc[2] - 0.02) & ((m.Y < m.ey - 0.018) | (m.Y > m.ey + 0.03)), 0.007, [0.012, 0.013, 0.017], LEATHER, soft=5, rim=False)
    m.pants(dark, 0.02, LEATHER, soft=4)
    m.boots([0.03, 0.026, 0.028], 0.02, cuff=[0.04, 0.034, 0.034], straps=(0.18, 0.28, 0.38))
    m.shirt(dark, 0.024, 1.95, LEATHER, soft=6)
    # šupinový kyrys
    for row in range(7):
        y = m.waist + 0.06 + row * 0.052
        for i in range(22):
            a = (i + 0.5 * (row % 2)) / 22 * 2 * np.pi
            ring = (np.abs(m.Y - y) < 0.03) & (m.arm < 0.35)
            d = np.array([np.sin(a), 0, np.cos(a)])
            k = np.argmax((m.v @ d) * ring - 9 * ~ring)
            if m.neck[k] > 0.3:
                continue
            p = np.array([d[0] * abs(m.v[k] @ d) , y, d[2] * abs(m.v[k] @ d)]) + d * 0.036
            m.block((0.052, 0.07, 0.014), 0.012, "spine_02", (R.from_euler("yx", [a, 0.18]), p), np.array([0.045, 0.052, 0.066]) * m.rng.uniform(0.8, 1.25), METAL, taper=1.0)
            m.parts[-1][3] = np.repeat(m.near(p), len(m.parts[-1][0]), 0)
    m.strap("l", BROWN, 0.052); m.strap("r", BROWN, 0.048)
    m.belt(BROWN, half=0.045, buckle=STEEL); m.belt([0.045, 0.03, 0.023], y=0.1, half=0.025, extra=0.055, buckle=STEEL)
    m.pouch(1.3); m.pouch(-1.3); m.pouch(2.2)
    for a0, a1, low, sd in ((-0.45, 0.45, 0.3, 1), (0.4, 1.5, 0.36, 2), (-1.5, -0.4, 0.36, 3)):
        m.panel(a0, a1, low, dark, LEATHER, r=0.19, flare=0.07, rag=0.05, seed=sd)
    m.panel(1.4, 4.88, 0.62, team, TEAM, r=0.19, flare=0.13, rag=0.22, seed=4)
    for s in "lr":
        m.pauldron(s, 0.125, 4, [0.05, 0.055, 0.07], None)
    m.bracers([0.05, 0.053, 0.066], 1.15, 1.95, trim=[0.1, 0.11, 0.13], mat=METAL)
    m.gloves([0.025, 0.023, 0.026])
    m.cape(team, 1.25, 0.17, 0.2, TEAM, rag=0.35, seed=5)
    m.collar(team, CLOTH, r1=0.17, drop=0.16, rag=0.06)
    m.hood(team, CLOTH, deep=0.185)
    teal = [0.12, 1.0, 0.8]
    for bone, at in zip(("zbran", "zbran_l"), m.W):
        m.grip(bone, at, 0.24)
        m.ball(at - [0, 0.14, 0], 0.028, bone, STEEL, METAL)
        m.block((0.13, 0.03, 0.045), 0.01, bone, (R.from_euler("z", 0.25), at + [0, 0.12, 0]), [0.1, 0.11, 0.13], METAL)
        m.blade(bone, at, 0.12, 0.72, 0.05, [0.05, 0.1, 0.11], teal, curve=0.24, tip=0.6)
    m.finish(out, DUAL)


def taron(out):
    m = Hero(muscle="max", age=0.25, height=1.96, arms=1.4, torso=1.12, neck=1.12, race="caucasian", seed=14)
    m.skin([0.36, 0.19, 0.12], brow=(0.02, 0.014, 0.012))
    lin, lea = [0.17, 0.135, 0.095], [0.09, 0.056, 0.034]
    m.pants([0.1, 0.075, 0.052])
    m.boots(lea, -0.06, straps=(0.14, 0.2, 0.26, 0.32, 0.38), strap_color=(0.055, 0.034, 0.022))
    m.shirt(lin, 0.02, 0.75, CLOTH)
    m.shell((m.Y > m.waist + 0.02) & (m.neck < 0.2) & (m.arm < 0.3), 0.038, [0.13, 0.08, 0.045], LEATHER, soft=9, thick=0.03)
    m.shell((np.abs(m.Y - m.H["spine_03"][1] - 0.02) < 0.02) & (m.arm < 0.3), 0.048, [0.2, 0.13, 0.06], METAL, soft=4)
    m.strap("l", BROWN, 0.055); m.strap("r", BROWN, 0.05)
    m.belt(BROWN, half=0.05, buckle=[0.28, 0.2, 0.1]); m.pouch(1.4); m.pouch(-1.7)
    for i, a in enumerate(np.linspace(-1.9, 1.9, 9)):
        if abs(a) > 0.35:
            m.panel(a - 0.2, a + 0.2, 0.27, lea, LEATHER, r=0.2, flare=0.07, n=4, rag=0.02, seed=i)
    m.panel(-0.4, 0.4, 0.62, lin, TEAM, r=0.205, flare=0.12, rag=0.16, seed=7)
    m.panel(1.7, 4.58, 0.55, lin, TEAM, r=0.195, flare=0.14, rag=0.18, seed=8)
    m.pauldron("r", 0.14, 4, [0.15, 0.115, 0.08], [0.2, 0.13, 0.06]); m.pauldron("l", 0.125, 3, [0.13, 0.1, 0.07], [0.2, 0.13, 0.06])
    m.bracers(lea, 1.2, 1.95, trim=[0.2, 0.14, 0.07])
    m.short_hair([0.022, 0.017, 0.015], 0.05, 420, way=(0.1, 0.6, -0.4), width=0.011)
    # šedivý pramen a strniště
    p = np.array([[0.03 + 0.012 * i, m.ey + 0.105 + 0.004 * i, m.hc[2] + 0.095 - 0.012 * i] for i in range(6)])
    m.tufts(p, unit(p - m.hc), m.bw(6, head=1.0), [0.1, 0.7, -0.5], 0.06, 0.011, [0.55, 0.53, 0.5], rng=m.rng)
    m.beard([0.025, 0.018, 0.015], 0.02, 260)
    w = m.W[0]
    m.lathe([(0.02, -0.34), (0.023, 0.0), (0.02, 0.14)], 9, "zbran", (I, w), BROWN, LEATHER)
    m.ball(w - [0, 0.36, 0], 0.036, "zbran", [0.25, 0.18, 0.09], METAL)
    m.block((0.34, 0.045, 0.055), 0.014, "zbran", (I, w + [0, 0.15, 0]), [0.25, 0.18, 0.09], METAL)
    m.blade("zbran", w, 0.17, 1.42, 0.075, [0.26, 0.265, 0.28], None, curve=0.1, tip=0.82, thick=0.02)
    m.block((0.014, 1.0, 0.044), 0.004, "zbran", (R.from_euler("z", -0.05), w + [0.0, 0.72, 0]), [1.0, 0.6, 0.18], GLOW)
    m.finish(out, TWO)


def murgan(out):
    m = Hero(muscle="max", weight="max", age=0.4, height=1.75, arms=1.85, legs=1.45, torso=1.45, neck=2.0, head=0.9, hands=1.9, seed=15)
    b = m.b
    fur, pale = np.array([0.1, 0.07, 0.05]), np.array([0.42, 0.37, 0.3])
    m.body((np.tile(fur, (13380, 1)) * b.cavity(10)[:13380, None]) * np.where(m.hand[:13380] > 0.3, 1.3, 1.0)[:, None], SKIN, np.where(np.arange(len(m.v)) < 13380, m.head < 0.45, False))
    # srst po celém těle
    f = m.v[:13380]
    ok = np.where((m.head[:13380] < 0.5) & (m.hand[:13380] < 0.25) & ~((m.Z[:13380] > 0.02) & (m.arm[:13380] < 0.3) & (m.Y[:13380] < m.H["clavicle_l"][1] - 0.02) & (m.Y[:13380] > m.waist - 0.1)))[0]
    p = m.rng.choice(ok, 2300)
    back = np.clip((-f[p, 2]) * 4, 0, 1) * (f[p, 1] > m.waist)
    m.tufts(f[p], b.n[p], b.W[p], [0, -1, -0.15], 0.085 + 0.07 * back, 0.017, fur[None] * m.rng.uniform(0.7, 1.6, (2300, 1)) + 0.03 * back[:, None], rng=m.rng)
    # hlava jezevce: lebka, čenich, bílý pruh
    c = m.hc + [0, 0.06, 0.07]
    T = np.linspace(0, 1, 13)
    ax = np.array([[0, 0.055 - 0.13 * t ** 1.4, -0.16 + 0.44 * t] for t in T]) + c
    rad = np.array([0.06, 0.12, 0.155, 0.168, 0.165, 0.15, 0.128, 0.105, 0.088, 0.078, 0.07, 0.058, 0.02])
    n = 18
    vv, cc, ff = [], [], []
    for i in range(13):
        for j in range(n):
            a = 2 * np.pi * j / n
            vv.append(ax[i] + [np.sin(a) * rad[i] * 1.02, np.cos(a) * rad[i] * 0.92, 0])
            side = abs(np.sin(a))
            top = np.cos(a)
            strip = top > 0.93 and i > 1
            cheek = 0.45 < side < 0.95 and top < 0.35 and top > -0.75 and i > 3
            cc.append(pale if strip or cheek else fur * (0.9 if top > 0 else 1.3))
            if i < 12:
                k = (j + 1) % n
                ff.append([i * n + j, (i + 1) * n + j, (i + 1) * n + k, i * n + k])
    vv, cc, ff = np.array(vv), np.array(cc), np.array(ff)
    if np.dot(normals(vv, ff)[5 * n], vv[5 * n] - ax[5]) < 0:
        ff = ff[:, ::-1]
    m.raw(vv, ff, "head", cc, HAIR)
    nn = normals(vv, ff)
    p = m.rng.integers(n, 9 * n, 620)
    m.tufts(vv[p], nn[p], m.bw(620, head=1.0), [0, -0.35, -1], np.where(vv[p, 2] < c[2], 0.085, 0.045), 0.011, cc[p] * m.rng.uniform(0.75, 1.3, (620, 1)), rng=m.rng, spread=0.18)
    tip = ax[-1]
    m.ball(tip + [0, 0.022, 0.0], 0.034, "head", [0.012, 0.01, 0.012], METAL)
    m.tube([tip + [0, -0.075, -0.15], tip + [0, -0.075, -0.06], tip + [0, -0.06, -0.01]], [0.05, 0.045, 0.012], "head", fur * 0.7, SKIN)
    m.tube([tip + [0, -0.048, -0.14], tip + [0, -0.046, -0.03]], [0.04, 0.03], "head", [0.2, 0.03, 0.03], SKIN)
    for s in (-1, 1):
        for z, l in ((-0.02, 0.05), (-0.06, 0.03), (-0.09, 0.03)):
            m.lathe([(0.009, 0.0), (0.0001, -l)], 5, "head", (I, tip + [0.032 * s, -0.022, z]), [0.6, 0.55, 0.42], SKIN)
            m.lathe([(0.008, 0.0), (0.0001, l * 0.8)], 5, "head", (I, tip + [0.027 * s, -0.07, z - 0.012]), [0.6, 0.55, 0.42], SKIN)
        m.ball(c + [0.078 * s, 0.055, 0.145], 0.017, "head", [1.0, 0.45, 0.08], GLOW)
        e = c + np.array([0.125 * s, 0.13, -0.07])
        m.lathe([(0.0001, 0.085), (0.032, 0.05), (0.045, 0.0)], 8, "head", (R.from_euler("z", -0.45 * s), e), fur * 0.8, HAIR, squash=(1, 0.5))
    # drápy
    for s in "lr":
        for k in ("index", "middle", "ring", "pinky", "thumb"):
            a, z = m.H[k + "_03_" + s], b.tail[k + "_03_" + s]
            d = unit(z - a)
            pd = b.palm(s)
            L = 0.17 if k != "thumb" else 0.11
            pts = [z - d * 0.02 + d * L * t + pd * L * 0.55 * t * t for t in np.linspace(0, 1, 6)]
            m.tube(pts, [0.021, 0.02, 0.017, 0.013, 0.008, 0.001], k + "_03_" + s, [0.33, 0.28, 0.2], SKIN, 7)
    for s in (-1, 1):
        for k in range(3):
            q = m.H["ball_l" if s > 0 else "ball_r"] + [0.045 * (k - 1), 0.0, 0.1]
            m.tube([q, q + [0, 0.0, 0.05], q + [0, -0.03, 0.09]], [0.018, 0.014, 0.001], "ball_l" if s > 0 else "ball_r", [0.33, 0.28, 0.2], SKIN, 6)
    # hadry, opasek, provaz s kostmi
    rag = [0.1, 0.085, 0.06]
    m.shirt(rag, 0.035, -9, CLOTH, soft=10, neck=0.1, low=m.waist - 0.05)
    rx, rz, cz, Y = m.belt(BROWN, half=0.055, buckle=[0.3, 0.23, 0.13])
    m.panel(-0.7, 0.7, 0.5, rag, TEAM, r=rx * 0.93, flare=0.06, rag=0.2, seed=2)
    m.panel(0.6, 2.4, 0.33, rag, TEAM, r=rx * 0.93, flare=0.08, rag=0.18, seed=3); m.panel(-2.4, -0.6, 0.33, rag, TEAM, r=rx * 0.93, flare=0.08, rag=0.18, seed=4)
    m.strap("l", [0.2, 0.16, 0.1], 0.07, 0.03)
    fz = m.Z[(np.abs(m.X) < 0.06) & (np.abs(m.Y - m.H["spine_02"][1]) < 0.06)].max() + 0.08
    for i in range(3):
        q = np.array([0.02 + 0.05 * i, m.H["spine_02"][1] + 0.08 - 0.07 * i, fz])
        m.tube([q, q - [0, 0.09, 0]], [0.011, 0.011], "spine_02", [0.55, 0.5, 0.4], SKIN)
        m.ball(q - [0, 0.09, 0], 0.017, "spine_02", [0.55, 0.5, 0.4], SKIN, 6)
    # kořeny a svítící houby na hřbetě
    bk = np.where((m.Z[:13380] < -0.04) & (m.Y[:13380] > m.H["spine_03"][1] - 0.05) & (m.arm[:13380] < 0.7) & (m.head[:13380] < 0.3))[0]
    for i in range(16):
        k = m.rng.choice(bk)
        d = unit(b.n[k] + [m.rng.normal(0, 0.5), 0.7, m.rng.normal(0, 0.3)])
        L = m.rng.uniform(0.15, 0.32)
        side = unit(np.cross(d, m.rng.normal(size=3)))
        w0 = np.repeat(b.W[k][None], 6, 0)
        m.tube([m.v[k] + d * L * t + side * 0.06 * np.sin(t * 4 + i) for t in np.linspace(0, 1, 6)], [0.02, 0.017, 0.013, 0.01, 0.006, 0.001], w0, [0.09, 0.06, 0.04], LEATHER, 5)
        k = m.rng.choice(bk)
        q = m.v[k] + b.n[k] * 0.06
        h = m.rng.uniform(0.07, 0.13)
        w1 = np.repeat(b.W[k][None], 3, 0)
        m.tube([q, q + [0, h * 0.6, 0], q + [0, h, 0]], [0.01, 0.009, 0.008], w1, [0.4, 0.5, 0.45], SKIN, 5)
        n0 = len(m.parts)
        r_ = m.rng.uniform(0.032, 0.06)
        m.lathe([(0.0001, r_ * 0.6), (r_ * 0.6, r_ * 0.45), (r_, 0.0), (r_ * 0.4, 0.0)], 10, "spine_03", (I, q + [0, h, 0]), [0.1, 0.75, 0.55], GLOW)
        m.parts[-1][3] = np.repeat(b.W[k][None], len(m.parts[-1][0]), 0)
    m.finish(out, FISTS, grip=())


ALL = {"gromar": gromar, "brenna": brenna, "kiril": kiril, "taron": taron, "murgan": murgan}

if __name__ == "__main__":
    import hrdinove2
    from rosnar import rosnar
    ALL.update(hrdinove2.ALL, rosnar=rosnar)
    for n in sys.argv[2:] or ALL:
        ALL[n](f"{sys.argv[1]}/{n}.glb")
