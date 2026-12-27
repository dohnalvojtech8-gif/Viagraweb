import sys
import numpy as np
from telo import *

M, K = "macrodetails/", "-maxmuscle-averageweight"
b = Body({M + "caucasian-male-young": 0.6, M + "caucasian-male-old": 0.4, M + "universal-male-young" + K: 1.0,
          "head/head-square": 0.7, "chin/chin-width-incr": 0.6, "chin/chin-prominent-incr": 0.5, "neck/neck-scale-horiz-incr": 0.8,
          "arms/l-upperarm-shoulder-muscle-incr": 0.8, "arms/r-upperarm-shoulder-muscle-incr": 0.8,
          "arms/l-lowerarm-muscle-incr": 0.8, "arms/r-lowerarm-muscle-incr": 0.8, "arms/l-upperarm-muscle-incr": 0.6, "arms/r-upperarm-muscle-incr": 0.6}, 2.05)
b.thicken(["upperarm_l", "upperarm_r"], 1.42)
b.thicken(["lowerarm_l", "lowerarm_r"], 1.34)
b.thicken(["thigh_l", "thigh_r", "calf_l", "calf_r"], 1.12)
b.thicken(["spine_02", "spine_03", "clavicle_l", "clavicle_r"], 1.13)
b.thicken(["neck_01"], 1.22)
b.swell(["head"], 1.1, b.head["head"])
for s in "lr":
    b.swell([x for x in b.bones if x[-2:] == "_" + s and x.split("_")[0] in ("hand", "thumb", "index", "middle", "ring", "pinky")], 1.22, b.head["hand_" + s])
H = b.head
palm = H["hand_r"] * 0.45 + H["middle_01_r"] * 0.55
b.add_bone("zbran", "hand_r", palm + b.palm("r") * 0.045)
back = H["spine_03"] + [0, 0.08, -0.13]
for i in range(4):
    b.add_bone("plast_%d" % i, "spine_03" if i == 0 else "plast_%d" % (i - 1), back + [0, -0.33 * i, -0.03 * i])
m = Model(b)
v = b.v
rng = np.random.default_rng(5)
Y, Z, X = v[:, 1], v[:, 2], v[:, 0]
arm = b.weight(*[x for x in b.bones if x.split("_")[0] in ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")])
legs = b.weight("thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r")
head = b.weight("head") + b.weight("neck_01")

# Kůže s jizvami, tmavší kolem očí a rtů
skin = np.tile([0.44, 0.215, 0.135], (len(v), 1)) * b.cavity()[:, None]
eye = [b.joint["joint-l-eye"], b.joint["joint-r-eye"]]
hc = H["head"]
face = (Z > hc[2]) & (head > 0.5)
for e in eye:
    e = hc + (e - hc) * 1.1 if abs(e[1] - hc[1]) < 0.3 else e
    d = np.linalg.norm((v - e) * [1, 1.5, 0.6], axis=1)
    skin *= (1 - 0.72 * np.exp(-(d / 0.022) ** 2))[:, None]
    brow = np.exp(-(((X - e[0]) / 0.03) ** 2 + ((Y - e[1] - 0.026) / 0.008) ** 2)) * face
    skin = skin * (1 - 0.8 * brow[:, None]) + np.array([0.07, 0.04, 0.025]) * 0.8 * brow[:, None]
for x0, y0, dx, dy in ((0.02, H["spine_03"][1] + 0.06, 0.16, -0.09), (-0.05, H["spine_02"][1] + 0.02, -0.1, -0.1), (0.05, H["spine_02"][1] - 0.02, 0.09, 0.05)):
    t = np.clip(((X - x0) * dx + (Y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
    d = np.hypot(X - x0 - t * dx, Y - y0 - t * dy)
    s = np.exp(-(d / 0.009) ** 2) * (Z > 0) * (arm < 0.4)
    skin = skin * (1 - s[:, None] * 0.6) + np.array([0.5, 0.05, 0.03]) * 0.6 * s[:, None]
m.body(skin[:13380])
ey = 14598
from telo import D as _D
for g, side in ((range(14598, 14670), 0), (range(14670, 14742), 1)):
    c = v[list(g)].mean(0)
    m.lathe([(0.0001, -0.013), (0.009, -0.009), (0.013, 0), (0.009, 0.009), (0.0001, 0.013)], 10, "head", (R.identity(), c), [0.75, 0.72, 0.68], SKIN)
    m.lathe([(0.0001, 0.0), (0.006, 0.0)], 8, "head", (R.from_euler("x", 90, degrees=True), c + [0, 0, 0.0135]), [0.02, 0.05, 0.06], METAL)

# Kalhoty, boty
waist = H["pelvis"][1] + 0.1
pants = (Y < waist) & (arm < 0.3) & (Y > 0.3)
m.shell(pants, 0.018, [0.035, 0.032, 0.036], CLOTH, soft=6)
kn = H["calf_l"][1]
boots = (Y < kn - 0.06) & (legs > 0.5)
m.shell(boots, 0.026, [0.085, 0.05, 0.03], LEATHER, soft=10, thick=0.03)
cuff = (Y < kn - 0.03) & (Y > kn - 0.16) & (legs > 0.5)
m.shell(cuff, 0.045, [0.11, 0.065, 0.04], LEATHER, soft=3, thick=0.035)
for s in "lr":
    for y in (0.16, 0.25):
        c = H["calf_" + s] * ((y - H["foot_" + s][1]) / (kn - H["foot_" + s][1])) + H["foot_" + s] * (1 - (y - H["foot_" + s][1]) / (kn - H["foot_" + s][1]))
        band = (np.abs(Y - y) < 0.024) & (legs > 0.5) & (np.sign(X) == np.sign(c[0]))
        m.shell(band, 0.036, [0.05, 0.03, 0.02], LEATHER, soft=3)
    sole = (Y < 0.05) & (legs > 0.5) & (np.sign(X) == np.sign(H["foot_" + s][0]))
    m.shell(sole, 0.033, [0.03, 0.02, 0.015], LEATHER, soft=2)

# Pás: kůže, kožešina, kované pláty
belt = (np.abs(Y - waist - 0.02) < 0.085) & (arm < 0.3)
m.shell(belt, 0.036, [0.06, 0.04, 0.03], LEATHER, soft=8, thick=0.03)
line = (np.abs(Y - waist - 0.09) < 0.035) & (arm < 0.3)
bv, bf, bn = m.shell(line, 0.03, [0.12, 0.09, 0.07], HAIR, soft=5)
pick = rng.choice(len(bv), 170)
bw = b.W[np.array([np.argmin(np.linalg.norm(v[:13380] - p, axis=1)) for p in bv[pick]])]
m.tufts(bv[pick], bn[pick], bw, [0, -1, 0], 0.075, 0.016, [0.13, 0.095, 0.07], rng=rng)
for a in np.linspace(-1.25, 1.25, 5):
    m.block((0.105, 0.15, 0.025), 0.012, "pelvis", (R.from_euler("y", a), np.array([np.sin(a) * 0.215, waist + 0.01, np.cos(a) * 0.185 + 0.01])), [0.09, 0.085, 0.09], METAL)
    m.block((0.112, 0.018, 0.03), 0.006, "pelvis", (R.from_euler("y", a), np.array([np.sin(a) * 0.217, waist + 0.08, np.cos(a) * 0.187 + 0.01])), [0.42, 0.27, 0.09], METAL)
m.lathe([(0.0001, 0.03), (0.035, 0.028), (0.055, 0.015), (0.06, 0.0)], 8, "pelvis", (R.from_euler("x", 90, degrees=True), np.array([0, waist + 0.01, 0.205])), [0.45, 0.29, 0.1], METAL, hard=True)


# Sukně z potrhané látky, čtyři díly přes sebe
def skirt(a0, a1, r0, low, color, mat, flare, seed):
    q = np.random.default_rng(seed)
    n, rows = 15, 9
    g = np.zeros((rows, n, 3))
    rag = q.uniform(0, 0.1, n)
    for j, a in enumerate(np.linspace(a0, a1, n)):
        for i in range(rows):
            t = i / (rows - 1)
            fold = 1 + 0.07 * t * np.sin(a * 11 + seed) + 0.04 * t * np.sin(a * 23)
            r = (r0 + flare * t ** 0.8) * fold
            g[i, j] = [np.sin(a) * r * 1.06, waist - 0.05 - (low - rag[j]) * t, np.cos(a) * r * 0.95 + 0.005]
    def w(p, t, u):
        x = m.bw(len(p))
        k = np.clip(t * 1.15 - 0.1, 0, 0.85)
        left = np.clip(0.5 + p[:, 0] / 0.22, 0, 1)
        x[:, b.bones.index("thigh_l")] = k * left
        x[:, b.bones.index("thigh_r")] = k * (1 - left)
        x[:, b.bones.index("pelvis")] = 1 - k
        return x
    m.sheet(g, w, color, mat)

for a0, a1, low, sd in ((-0.75, 0.75, 0.5, 1), (0.6, 1.75, 0.46, 2), (-1.75, -0.6, 0.46, 3), (1.6, 4.68, 0.55, 4)):
    skirt(a0, a1, 0.2, low, [0.13, 0.02, 0.018], TEAM, 0.11, sd)
skirt(-0.16, 0.16, 0.225, 0.42, [0.07, 0.045, 0.03], LEATHER, 0.1, 7)

# Popruh přes hruď
c0, c1 = H["clavicle_l"] + [0.1, 0.03, 0], H["pelvis"] + [-0.2, 0.2, 0]
dirv = unit((c1 - c0) * [1, 1, 0])
nv = np.array([-dirv[1], dirv[0], 0])
dist = (v - c0) @ nv
strap = (np.abs(dist) < 0.036) & (arm < 0.35) & (Y > waist) & (head < 0.3)
m.shell(strap, 0.02, [0.07, 0.042, 0.028], LEATHER, soft=2, thick=0.02)

# Nátepníky
for s in "lr":
    a, e = H["lowerarm_" + s], H["hand_" + s]
    ax = unit(e - a)
    L = np.linalg.norm(e - a)
    t = (v - a) @ ax / L
    side = np.sign(X) == np.sign(a[0])
    m.shell((t > 0.33) & (t < 0.97) & (arm > 0.6) & side, 0.02, [0.06, 0.042, 0.034], LEATHER, soft=5, thick=0.022)
    for q in (0.36, 0.93):
        m.shell((np.abs(t - q) < 0.055) & (arm > 0.6) & side, 0.03, [0.3, 0.2, 0.08], METAL, soft=3, thick=0.02)
    # kovový hřbet
    out = np.cross(ax, [0, 0, 1.0])
    out *= np.sign(out[1])
    m.shell((t > 0.42) & (t < 0.86) & (arm > 0.6) & side & (((b.n if len(b.n) == len(v) else b.n) @ out) > 0.25), 0.03, [0.08, 0.077, 0.085], METAL, soft=4, thick=0.02)

# Levý nárameník: tři pláty přes sebe se zlatým lemem
sh = H["upperarm_l"]
ax = unit(H["lowerarm_l"] - sh)
for i, (r, off, bone) in enumerate(((0.165, -0.045, "clavicle_l"), (0.15, 0.03, "upperarm_l"), (0.138, 0.095, "upperarm_l"))):
    q = turn(np.array([0, 1.0, 0]), unit(-ax + np.array([0.55, 0.15, 0]) * (1 - i * 0.35)))
    c = sh + ax * off + np.array([0.015, 0.03, 0.0])
    prof = [(r * np.sin(t), r * 0.8 * np.cos(t)) for t in np.linspace(0.02 if i == 0 else 0.75, 1.55, 9)]
    m.lathe(prof, 24, bone, (q, c), [0.075, 0.073, 0.085], METAL, squash=(1.0, 1.12))
    m.lathe([(r * 1.0, 0.03), (r * 1.09, 0.02), (r * 1.09, -0.008), (r * 0.98, -0.012)], 24, bone, (q, c), [0.46, 0.29, 0.09], METAL, squash=(1.0, 1.12))
m.lathe([(0.02, 0.17), (0.05, 0.1), (0.06, 0.0)], 6, "clavicle_l", (R.from_euler("z", 18, degrees=True), sh + [-0.075, 0.075, 0]), [0.09, 0.087, 0.1], METAL, hard=True)

# Kožešina přes pravé rameno a kolem krku
fur = (((X < -0.02) & (Y > H["upperarm_r"][1] - 0.02) & (head < 0.45)) | ((Y > H["clavicle_l"][1] - 0.01) & (Z < H["neck_01"][2] - 0.02) & (head < 0.6))) & ((v - H["upperarm_r"]) @ unit(H["lowerarm_r"] - H["upperarm_r"]) < 0.13)
fur &= ~((Z > H["neck_01"][2] + 0.05) & (X > -0.09))
fv, ff, fn = m.shell(fur, 0.035, [0.1, 0.08, 0.065], HAIR, soft=5, thick=0.05)
k = 620
p = rng.integers(0, len(fv), k)
near = np.array([np.argmin(np.linalg.norm(v[:13380] - q, axis=1)) for q in fv[p]])
out = unit((fv[p] - H["neck_01"]) * [1, 0.2, 1])
base = np.array([0.15, 0.12, 0.095]) * rng.uniform(0.55, 1.35, (k, 1))
m.tufts(fv[p], fn[p], b.W[near], out * 0.7 + [0, -0.8, 0], 0.13, 0.021, base, rng=rng)

# Plášť na vlastních kostech, potrhaný dole
rows, cols = 18, 23
g = np.zeros((rows, cols, 3))
rag = rng.uniform(0, 0.22, cols) + 0.07 * np.abs(np.sin(np.arange(cols) * 1.7))
top = H["clavicle_l"][1] + 0.02
for i in range(rows):
    t = i / (rows - 1)
    for j in range(cols):
        u = j / (cols - 1) * 2 - 1
        wd = 0.2 + 0.24 * t ** 0.7
        fold = 0.03 * (0.4 + t) * np.sin(u * 13 + t * 1.5)
        g[i, j] = [u * wd, top - (1.42 - rag[j]) * t - 0.05 * u * u * (1 - t), H["spine_03"][2] - 0.155 - 0.16 * t + 0.10 * u * u * (1 - 0.6 * t) + fold]
def cw(p, t, u):
    x = m.bw(len(p))
    s = np.clip(t * 4.2 - 0.5, 0, 3)
    for i in range(4):
        x[:, b.bones.index("plast_%d" % i)] = np.clip(1 - np.abs(s - i), 0, 1)
    f = np.clip(1 - t * 6, 0, 1)[:, None]
    return x * (1 - f) + m.bw(len(p), spine_03=1.0) * f
tone = np.repeat(np.linspace(1.0, 0.65, rows), cols)[:, None] * np.array([0.15, 0.018, 0.016])
m.sheet(g, cw, tone, TEAM)

# Vlasy a vous
er = [hc + (e - hc) * 1.0 for e in eye]
ey_y = v[14598:14670, 1].mean()
ear = v[14598:14670, 2].mean() - 0.09
hair = (head > 0.6) & (Y > ey_y + 0.045 + np.clip((Z - ear) * 0.25, -0.12, 0.03) - np.clip((ear - Z) * 1.6, 0, 0.09))
hv, hf, hn = m.shell(hair, 0.008, [0.085, 0.055, 0.035], HAIR, soft=1, rim=False)
p = rng.integers(0, len(hv), 420)
hw = m.bw(len(p), head=1.0)
m.tufts(hv[p], hn[p], hw, [0, 0.25, -0.9], 0.035, 0.009, [0.13, 0.085, 0.05], rng=rng)
mouth = b.joint["joint-mouth"] if "joint-mouth" in b.joint else None
my = ey_y - 0.085
beard = (head > 0.5) & (Y < ey_y - 0.045) & (Y > ey_y - 0.2) & (Z > ear + 0.0) & ~((np.abs(X) < 0.03) & (Y > my + 0.013)) & ~((np.abs(X) < 0.028) & (np.abs(Y - my) < 0.009))
beard &= (Y < ey_y - 0.055 - np.clip((0.06 - np.abs(X)) * 0.5, 0, 0.03))
dv, df, dn = m.shell(beard, 0.012, [0.1, 0.055, 0.03], HAIR, soft=1, rim=False)
p = rng.integers(0, len(dv), 380)
m.tufts(dv[p], dn[p], m.bw(len(p), head=1.0), [0, -1, 0.35], np.where(dv[p][:, 1] < my, 0.075, 0.035), 0.0105, [0.17, 0.09, 0.045], rng=rng, spread=0.2)

# Kovářské kladivo; osa zbraně je y
W = H["zbran"]
I = R.identity()
m.lathe([(0.024, -0.6), (0.026, 0.0), (0.024, 0.85)], 10, "zbran", (I, W), [0.09, 0.05, 0.03], LEATHER)
for y in (-0.6, -0.1, 0.42):
    m.lathe([(0.03, y - 0.035), (0.036, y - 0.03), (0.036, y + 0.03), (0.03, y + 0.035)], 10, "zbran", (I, W), [0.42, 0.27, 0.09], METAL, hard=True)
hm = W + [0, 0.95, 0]
m.block((0.24, 0.27, 0.34), 0.04, "zbran", (I, hm), [0.06, 0.058, 0.066], METAL)
for s in (-1, 1):
    m.block((0.33, 0.35, 0.16), 0.055, "zbran", (I, hm + [0, 0, 0.24 * s]), [0.08, 0.077, 0.085], METAL)
    m.block((0.25, 0.28, 0.05), 0.01, "zbran", (I, hm + [0, 0, 0.12 * s]), [0.44, 0.28, 0.09], METAL)
    for a, x, y, l in ((0.5, 0.05, 0.05, 0.16), (-0.6, -0.02, -0.03, 0.17), (0.9, -0.07, 0.08, 0.1), (-0.2, 0.08, -0.1, 0.1)):
        m.block((0.014, l, 0.012), 0.003, "zbran", (R.from_euler("z", a), hm + [x, y, 0.319 * s]), [1.0, 0.25, 0.04], GLOW)
    for sx in (-1, 1):
        m.block((0.012, 0.2, 0.014), 0.003, "zbran", (R.from_euler("x", 0.5 * sx), hm + [0.164 * sx, 0.0, 0.24 * s]), [1.0, 0.25, 0.04], GLOW)

mv = Moves()
clips = {"klid": "2H_Melee_Idle", "beh": "Running_B", "uder1": "2H_Melee_Attack_Slice", "uder2": "2H_Melee_Attack_Chop", "tocka": "2H_Melee_Attack_Spin",
         "kouzlo": "Spellcast_Raise", "zasah": "Hit_A", "smrt": "Death_A", "navrat": "Spellcasting", "skok": "Jump_Full_Short"}
m.save(sys.argv[1], {k: mv.bake(b, c, two=k in ("klid", "beh", "uder1", "uder2", "tocka", "zasah")) for k, c in clips.items()})
