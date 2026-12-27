import sys
import numpy as np
from telo import *

M, K = "macrodetails/", "-averagemuscle-minweight"
b = Body({M + "caucasian-male-young": 0.3, M + "caucasian-male-old": 0.7, M + "universal-male-young" + K: 1.0, "head/head-invertedtriangular": 0.6}, 1.95)
b.thicken(["upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r"], 1.15)
b.thicken(["spine_03", "clavicle_l", "clavicle_r"], 1.08)
b.swell(["head"], 1.12, b.head["head"])
for s in "lr":
    b.swell([x for x in b.bones if x[-2:] == "_" + s and x.split("_")[0] in ("hand", "thumb", "index", "middle", "ring", "pinky")], 1.25, b.head["hand_" + s])
H = b.head
for s in "lr":
    b.add_bone("magie_" + s, "hand_" + s, H["middle_01_" + s] + b.palm(s) * 0.22)
for i in range(4):
    b.add_bone("plast_%d" % i, "pelvis" if i == 0 else "plast_%d" % (i - 1), H["pelvis"] + [0, 0.05 - 0.25 * i, -0.08 - 0.02 * i])
m = Model(b)
v = b.v
rng = np.random.default_rng(8)
X, Y, Z = v.T
fingers = ("hand", "thumb", "index", "middle", "ring", "pinky")
arm = b.weight(*[x for x in b.bones if x.split("_")[0] in ("upperarm", "lowerarm") + fingers])
hands = b.weight(*[x for x in b.bones if x.split("_")[0] in fingers])
legs = b.weight(*[x + s for x in ("thigh_", "calf_", "foot_", "ball_") for s in "lr"])
head = b.weight("head") + b.weight("neck_01")
hc = H["head"]
eye = [hc + (b.joint[j] - hc) * 1.12 for j in ("joint-l-eye", "joint-r-eye")]
ey = eye[0][1]
RED, BLUE = np.array([1.0, 0.05, 0.04]), np.array([0.05, 0.35, 1.0])
CLOTH_R, CLOTH_B = np.array([0.075, 0.018, 0.028]), np.array([0.026, 0.03, 0.075])


def tint(p):
    # pravá půlka (x < 0) do ruda, levá do modra jako na schváleném obrázku
    k = np.clip(0.5 + p[:, :1] / 0.35, 0, 1)
    return CLOTH_R * (1 - k) + CLOTH_B * k


skin = np.tile([0.40, 0.27, 0.23], (len(v), 1)) * b.cavity(12)[:, None]
for e, g in zip(eye, (BLUE, RED)):
    d = np.linalg.norm((v - e) * [1, 1.2, 0.6], axis=1)
    skin *= (1 - 0.8 * np.exp(-(d / 0.026) ** 2))[:, None]
# praskliny temné hmoty na rukou
crack = np.abs(np.sin(X * 60 + 3 * np.sin(Y * 45)) * np.sin(Z * 70 + 2 * np.sin(X * 40))) < 0.09
skin[(hands > 0.4) & crack] *= 0.25
m.body(skin[:13380], keep=np.where(np.arange(len(v)) < 13380, (hands > 0.02) | (head > 0.3), False))
for e, c in zip(eye, (BLUE, RED)):
    m.lathe([(0.0001, 0.015), (0.011, 0.01), (0.015, 0.0), (0.011, -0.01), (0.0001, -0.015)], 10, "head", (R.identity(), v[14598:14670].mean(0) * [np.sign(e[0]), 1, 1] + [0, 0, 0.004]), c, GLOW)

# Boty, kalhoty, tělo roucha
kn = H["calf_l"][1]
m.shell((Y < H["pelvis"][1]) & (Y > 0.3) & (arm < 0.3), 0.018, [0.02, 0.018, 0.026], CLOTH, soft=6)
m.shell((Y < kn - 0.03) & (legs > 0.5), 0.026, [0.045, 0.03, 0.028], LEATHER, soft=10, thick=0.03)
for y in (0.17, 0.27, 0.37):
    m.shell((np.abs(Y - y) < 0.022) & (legs > 0.5), 0.036, [0.03, 0.02, 0.018], LEATHER, soft=3)
waist = H["pelvis"][1] + 0.12
m.shell((Y > waist - 0.12) & (head < 0.75) & (hands < 0.2) & (arm < 0.75), 0.034, tint(v), CLOTH, soft=8)

# Široké rukávy s potrhaným lemem
for s, c in (("l", CLOTH_B), ("r", CLOTH_R)):
    a, e, h = H["upperarm_" + s], H["lowerarm_" + s], H["hand_" + s]
    rows, n = 13, 26
    rag = rng.uniform(0, 0.13, n)
    g = np.zeros((rows, n, 3))
    for i in range(rows):
        t = i / (rows - 1)
        for j in range(n):
            q = 2 * np.pi * j / (n - 1)
            u = t * (1.0 + (rag[j % (n - 1)] if t > 0.7 else 0) * (t - 0.7) * 3)
            p = a + (e - a) * min(u * 2, 1) + (h - e) * max(u * 2 - 1, 0)
            ax = unit(h - a)
            s1 = unit(np.cross(ax, [0, 0, 1]))
            s2 = np.cross(ax, s1)
            r = 0.078 + 0.115 * max(t - 0.35, 0) ** 1.3 / 0.65 ** 1.3 + 0.006 * np.sin(q * 7) * t
            down = np.array([0, -1.0, 0]) * max(t - 0.45, 0) * 0.16 * (1 - np.cos(q - np.arctan2(s2[1], s1[1]) )) / 2
            g[i, j] = p + (s1 * np.cos(q) + s2 * np.sin(q)) * r + down
    def w(p, t, u, s=s):
        x = np.clip((t - 0.38) / 0.24, 0, 1)
        z = np.zeros((len(p), len(b.bones)))
        z[:, b.bones.index("upperarm_" + s)], z[:, b.bones.index("lowerarm_" + s)] = 1 - x, x
        return z
    tone = c * np.repeat(np.linspace(1.0, 1.35, rows), n)[:, None]
    m.sheet(g, w, tone, CLOTH)
    cuff = (np.abs((v - e) @ unit(h - e) / np.linalg.norm(h - e) - 0.8) < 0.18) & (arm > 0.6) & (np.sign(X) == np.sign(a[0]))
    m.shell(cuff, 0.018, [0.05, 0.035, 0.03], LEATHER, soft=3)


def panel(a0, a1, r0, y0, low, color, mat, flare, seed, bones="skirt", n=17, rows=13, ragged=0.16, zoff=0.0):
    q = np.random.default_rng(seed)
    g = np.zeros((rows, n, 3))
    rag = q.uniform(0, ragged, n) + ragged * 0.4 * np.abs(np.sin(np.arange(n) * 2.1 + seed))
    for j, a in enumerate(np.linspace(a0, a1, n)):
        for i in range(rows):
            t = i / (rows - 1)
            r = (r0 + flare * t ** 1.15) * (1 + 0.075 * t * np.sin(a * 9 + seed) + 0.035 * t * np.sin(a * 21 + seed))
            g[i, j] = [np.sin(a) * r * 1.05, y0 - (low - rag[j]) * t, np.cos(a) * r * 0.92 + zoff]
    def w(p, t, u):
        x = np.zeros((len(p), len(b.bones)))
        if bones == "cape":
            s = np.clip(t * 3.6 - 0.3, 0, 3)
            for i in range(4):
                x[:, b.bones.index("plast_%d" % i)] = np.clip(1 - np.abs(s - i), 0, 1)
            return x
        k = np.clip(t * 1.1 - 0.1, 0, 0.75)
        left = np.clip(0.5 + p[:, 0] / 0.24, 0, 1)
        x[:, b.bones.index("thigh_l")], x[:, b.bones.index("thigh_r")], x[:, b.bones.index("pelvis")] = k * left, k * (1 - left), 1 - k
        return x
    t = np.repeat(np.linspace(0, 1, rows), n)
    c = tint(g.reshape(-1, 3)) if color is None else np.tile(color, (rows * n, 1))
    ember = np.clip((t - 0.93) * 14, 0, 1)[:, None] * (q.random((rows * n, 1)) > 0.45) if color is None else 0
    c = c * (1.25 - 0.5 * t[:, None]) + ember * np.array([0.7, 0.12, 0.02])
    m.sheet(g, w, c, mat)


low = waist - 0.12
panel(1.75, 4.53, 0.185, waist, low + 0.08, None, CLOTH, 0.3, 1, "cape", n=31, rows=16, ragged=0.24)
panel(0.35, 1.9, 0.185, waist, low - 0.05, None, CLOTH, 0.23, 2)
panel(-1.9, -0.35, 0.185, waist, low - 0.05, None, CLOTH, 0.23, 3)
panel(-0.42, 0.42, 0.2, waist, low - 0.14, [0.035, 0.022, 0.04], TEAM, 0.17, 4, ragged=0.2)
for a in (-0.42, 0.42):
    panel(a - 0.05, a + 0.05, 0.215, waist, low - 0.2, [0.3, 0.19, 0.06], METAL, 0.17, 4, n=3, ragged=0.05)

# Opasek s kamenem
ring = (np.abs(Y - waist) < 0.04) & (arm < 0.3)
rx, rz, cz = np.abs(X[ring]).max() + 0.05, (Z[ring].max() - Z[ring].min()) / 2 + 0.06, (Z[ring].max() + Z[ring].min()) / 2
for y, h_, k in ((0.0, 0.05, 1.0), (-0.075, 0.02, 1.06), (0.065, 0.016, 0.98)):
    m.lathe([(0.96, y - h_), (1.0, y - h_ * 0.8), (1.0, y + h_ * 0.8), (0.96, y + h_)], 28, "pelvis", (R.identity(), np.array([0, waist, cz])), [0.045, 0.028, 0.025], LEATHER, squash=(rx * k, rz * k))
front = np.array([0, waist, v[(np.abs(X) < 0.03) & (np.abs(Y - waist) < 0.03), 2].max() + 0.07])
q = R.from_euler("x", 90, degrees=True)
m.lathe([(0.0001, 0.02), (0.06, 0.012), (0.075, 0.0)], 4, "pelvis", (q, front), [0.32, 0.2, 0.07], METAL, hard=True)
m.lathe([(0.0001, 0.05), (0.022, 0.035), (0.034, 0.015)], 6, "pelvis", (q, front), [0.55, 0.12, 1.0], GLOW, hard=True)
# Límec přes ramena a kápě
sh = H["clavicle_l"][1]
rows, n = 9, 40
g = np.zeros((rows, n, 3))
rag = rng.uniform(0, 0.06, n)
rag[-1] = rag[0]
nk = H["neck_01"]
for i in range(rows):
    t = i / (rows - 1)
    for j in range(n):
        q_ = 2 * np.pi * j / (n - 1)
        r = 0.095 + 0.2 * t ** 0.8 + 0.012 * np.sin(q_ * 8 + 1) * t
        g[i, j] = [np.sin(q_) * r * 1.12, nk[1] + 0.045 - (0.17 - rag[j]) * t ** 1.4 - 0.02 * t, nk[2] + np.cos(q_) * r * 0.86 + 0.01]
def cw(p, t, u):
    x = m.bw(len(p))
    k = np.clip((np.abs(p[:, 0]) - 0.1) / 0.15, 0, 0.75) * np.clip(t * 1.5, 0, 1)
    x[:, b.bones.index("clavicle_l")] = k * (p[:, 0] > 0)
    x[:, b.bones.index("clavicle_r")] = k * (p[:, 0] <= 0)
    x[:, b.bones.index("spine_03")] = 1 - k
    return x
m.sheet(g, cw, tint(g.reshape(-1, 3)) * 1.15, CLOTH, thick=0.02)

hood = (head > 0.35) & (Y < hc[1] + 1)
top = v[:13380, 1].max()
rows, n = 15, 27
g = np.zeros((rows, n, 3))
cx = np.array([0, ey + 0.02, hc[2] + 0.02])
for i in range(rows):
    # od čela dozadu dolů k ramenům
    t = i / (rows - 1)
    phi = -0.62 + t * 2.75
    for j in range(n):
        u = j / (n - 1) * 2 - 1
        q_ = u * 1.95
        R0 = 0.158 + 0.02 * np.cos(q_)
        wide = np.sin(q_) * (0.132 + 0.02 * t)
        rad = R0 * (1 + 0.12 * np.exp(-((t - 0.02) / 0.1) ** 2))
        up = np.cos(q_)
        # půlkruh kolem hlavy posunutý od obličeje dozadu
        z = cx[2] + 0.175 - 0.32 * t ** 0.9 - 0.05 * (1 - up) * (1 - t)
        yy = cx[1] + up * rad * (1.0 - 0.32 * t ** 2.4) - max(-up, 0) * 0.05
        peak = 0.02 * np.exp(-(u / 0.16) ** 2) * (1 - t * 0.5)
        shrink = 1 - 0.42 * max(t - 0.62, 0) / 0.38
        g[i, j] = [wide * shrink * (1 + 0.1 * max(-up, 0)), yy * 1 + peak - 0.10 * max(t - 0.6, 0) / 0.4 * max(up, 0), z]
m.sheet(g, lambda p, t, u: m.bw(len(p), head=0.85, spine_03=0.15), tint(g.reshape(-1, 3)) * 1.1, CLOTH, thick=0.02)
# zadní část kápě
back = g[-1]
c0 = back.mean(0) + [0, -0.02, -0.03]
gg = np.stack([back, back * 0.55 + c0 * 0.45 + [0, 0, -0.02], np.tile(c0 + [0, 0, -0.025], (n, 1))])
m.sheet(gg, lambda p, t, u: m.bw(len(p), head=0.85, spine_03=0.15), tint(gg.reshape(-1, 3)), CLOTH, thick=0.02)

m.shell((head > 0.6) & (Y > ey + 0.05) & (Z < hc[2] + 0.09), 0.012, [0.03, 0.02, 0.022], HAIR, rim=False)
# Dlouhé vlasy padající z kápě
for s in (-1, 1):
    for i in range(16):
        x0 = s * rng.uniform(0.055, 0.1)
        p0 = np.array([x0, ey + rng.uniform(-0.03, 0.06), hc[2] + rng.uniform(0.06, 0.12)])
        L = rng.uniform(0.18, 0.34)
        m.tufts(p0[None], np.array([[s * 0.5, 0, 0.85]]), m.bw(1, head=0.8, spine_03=0.2), [s * 0.12, -1, 0.1], L, 0.013, [0.03, 0.02, 0.022], rng=rng, spread=0.06)

# Rohy: velký pravý, menší levý, s prstenci
for s, size in ((-1, 1.3), (1, 0.85)):
    pts, rad = [], []
    for i in range(34):
        t = i / 33
        a = t * 2.0
        p = np.array([s * (0.062 + 0.10 * np.sin(a) * size), ey + 0.085 + 0.36 * t * size, cx[2] + 0.085 + (0.09 * np.sin(a * 1.2) - 0.11 * t) * size])
        pts.append(p)
        rad.append((0.034 * (1 - t) ** 0.8 + 0.002) * (0.8 + 0.2 * size) * (1 + 0.13 * np.sin(t * 75)))
    pts = np.array(pts)
    vv, ff = [], []
    k = 10
    for i in range(34):
        d = unit(pts[min(i + 1, 33)] - pts[max(i - 1, 0)])
        a1 = unit(np.cross(d, [1, 0, 0.2]))
        a2 = np.cross(d, a1)
        for j in range(k):
            q_ = 2 * np.pi * j / k
            vv.append(pts[i] + (a1 * np.cos(q_) + a2 * np.sin(q_)) * rad[i])
            if i < 33:
                ff.append([i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j])
    vv, ff = np.array(vv), np.array(ff)
    if np.dot(normals(vv, ff)[0], vv[0] - pts[0]) < 0:
        ff = ff[:, ::-1]
    base = np.array([0.075, 0.03, 0.03]) if s < 0 else np.array([0.035, 0.032, 0.06])
    m.raw(vv, ff, "head", base * np.repeat(np.linspace(1.5, 0.7, 34), k)[:, None], STONE)

mv = Moves()
clips = {"klid": "Spellcasting", "beh": "Running_A", "uder1": "Spellcast_Shoot", "uder2": "Throw", "kouzlo": "Spellcast_Raise", "velke": "Spellcast_Long", "zasah": "Hit_B", "smrt": "Death_B", "navrat": "Spellcast_Long"}
m.save(sys.argv[1], {k: mv.bake(b, c, grip=()) for k, c in clips.items()})
