"""Minioni: pěšák s mečem a štítem a mág s holí. Barvu týmu doplní hra."""
import sys
import numpy as np
from telo import *

M = "macrodetails/"
DARK, IRON, GOLD = [0.03, 0.03, 0.036], [0.085, 0.085, 0.1], [0.36, 0.23, 0.08]
KEEP = ("klid", "beh", "uder1", "smrt")
mv = Moves()


def build(kind):
    b = Body({M + "caucasian-male-young": 1.0, M + "universal-male-young-averagemuscle-averageweight": 1.0}, 1.5)
    # podsaditá figurka: velká hlava a ruce, krátké nohy
    b.thicken(["upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r"], 1.6)
    b.thicken(["thigh_l", "thigh_r", "calf_l", "calf_r"], 1.35)
    b.thicken(["spine_01", "spine_02", "spine_03", "pelvis"], 1.25)
    b.swell(["head"], 1.35, b.head["head"])
    for s in "lr":
        b.swell([x for x in b.bones if x[-2:] == "_" + s and x.split("_")[0] in ("hand", "thumb", "index", "middle", "ring", "pinky")], 1.5, b.head["hand_" + s])
    H, v = b.head, b.v
    b.add_bone("zbran", "hand_r", H["hand_r"] * 0.45 + H["middle_01_r"] * 0.55 + b.palm("r") * 0.03)
    X, Y, Z = v.T
    m = Model(b)
    arm = b.weight(*[x for x in b.bones if x.split("_")[0] in ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")])
    hand = b.weight(*[x for x in b.bones if x.split("_")[0] in ("hand", "thumb", "index", "middle", "ring", "pinky")])
    legs = b.weight(*[x + s for x in ("thigh_", "calf_", "foot_", "ball_") for s in "lr"])
    head = b.weight("head")
    neck = b.weight("neck_01") + head
    waist, I, W, hc = H["pelvis"][1] + 0.08, R.identity(), H["zbran"], H["head"]
    m.shell(hand > 0.3, 0.012, [0.05, 0.035, 0.03], LEATHER, soft=2, rim=False)
    m.shell((neck < 0.5) & (hand < 0.4), 0.014, DARK, CLOTH, soft=8, rim=False)
    m.shell((Y < H["calf_l"][1] - 0.02) & (legs > 0.5), 0.035, IRON if kind == "pesak" else [0.05, 0.035, 0.03], METAL if kind == "pesak" else LEATHER, soft=12, thick=0.03)
    face = hc + [0, 0.1, 0.0]
    if kind == "pesak":
        chest = (Y > waist + 0.02) & (neck < 0.3) & (arm < 0.35)
        m.shell(chest, 0.045, IRON, METAL, soft=14, thick=0.03)
        for s in "lr":
            q = turn(np.array([0, 1.0, 0]), unit(H["upperarm_" + s] - H["lowerarm_" + s] + [0, 0.1, 0]))
            c = H["upperarm_" + s] + [0, 0.02, 0]
            for i in range(2):
                r = 0.135 - 0.012 * i
                m.lathe([(r * np.sin(t), r * 0.85 * np.cos(t) - 0.05 * i) for t in np.linspace(0.05 + 0.6 * i, 1.5, 6)], 14, "upperarm_" + s, (q, c), [0.12, 0.12, 0.13], TEAM if i == 0 else METAL)
                m.lathe([(r * 1.08, 0.01 - 0.05 * i), (r * 1.08, -0.018 - 0.05 * i)], 14, "upperarm_" + s, (q, c), GOLD, METAL)
            t = (v - H["lowerarm_" + s]) @ unit(H["hand_" + s] - H["lowerarm_" + s]) / np.linalg.norm(H["hand_" + s] - H["lowerarm_" + s])
            m.shell((t > 0.2) & (t < 0.95) & (arm > 0.6) & (np.sign(X) == np.sign(H["hand_" + s][0])), 0.025, IRON, METAL, soft=5, thick=0.02)
        # přilba se svítícím průzorem a hřebenem
        m.lathe([(0.0001, 0.2), (0.07, 0.185), (0.125, 0.13), (0.148, 0.04), (0.15, -0.04), (0.135, -0.13), (0.1, -0.16)], 18, "head", (I, face), IRON, METAL, squash=(0.95, 1.12))
        m.lathe([(0.155, 0.075), (0.166, 0.06), (0.166, 0.035), (0.155, 0.025)], 18, "head", (I, face), GOLD, METAL, squash=(0.95, 1.12))
        m.block((0.17, 0.026, 0.05), 0.006, "head", (I, face + [0, -0.005, 0.15]), [1, 1, 1], GLOW)
        m.block((0.03, 0.2, 0.05), 0.008, "head", (I, face + [0, -0.03, 0.163]), IRON, METAL)
        m.block((0.03, 0.13, 0.36), 0.012, "head", (I, face + [0, 0.2, -0.04]), [0.14, 0.14, 0.14], TEAM)
        # meč
        m.block((0.075, 0.78, 0.022), 0.01, "zbran", (I, W + [0, 0.52, 0]), [0.2, 0.2, 0.22], METAL, taper=0.6)
        m.block((0.022, 0.62, 0.028), 0.004, "zbran", (I, W + [0, 0.45, 0]), [1, 1, 1], GLOW)
        m.block((0.24, 0.05, 0.05), 0.014, "zbran", (I, W + [0, 0.12, 0]), GOLD, METAL)
        m.block((0.035, 0.24, 0.035), 0.01, "zbran", (I, W), [0.05, 0.03, 0.02], LEATHER)
        # štít na levém předloktí
        q = R.from_euler("z", 0) * turn(np.array([0, 1.0, 0]), unit(np.array([0.75, 0.25, 0.25])))
        c = H["lowerarm_l"] * 0.45 + H["hand_l"] * 0.55 + [0.07, 0.02, 0.02]
        m.lathe([(0.0001, 0.05), (0.16, 0.035), (0.25, 0.0), (0.25, -0.02), (0.0001, 0.0)], 8, "lowerarm_l", (q, c), [0.13, 0.13, 0.14], TEAM, squash=(1, 1.25), hard=True)
        m.lathe([(0.225, 0.02), (0.27, 0.006), (0.27, -0.025), (0.22, -0.025)], 8, "lowerarm_l", (q, c), GOLD, METAL, squash=(1, 1.25), hard=True)
        m.lathe([(0.0001, 0.09), (0.04, 0.075), (0.065, 0.045)], 6, "lowerarm_l", (q, c), [1, 1, 1], GLOW, hard=True)
        lows = ((-0.6, 0.6, 0.3), (0.5, 1.9, 0.24), (-1.9, -0.5, 0.24), (1.8, 4.48, 0.3))
        clip = {"klid": "Idle", "beh": "Running_A", "uder1": "1H_Melee_Attack_Slice_Diagonal", "smrt": "Death_A"}
    else:
        # kápě: rotační tvar s otvorem vpředu
        a = np.linspace(0.75, 2 * np.pi - 0.75, 22)
        prof = [(0.03, 0.24), (0.1, 0.2), (0.15, 0.11), (0.165, 0.0), (0.16, -0.1), (0.21, -0.19), (0.3, -0.27)]
        g = np.array([[[np.sin(q) * r, y + 0.05 * (np.cos(q) > 0.4) * (y > 0.1), np.cos(q) * r * 1.1 - 0.03 * (y > 0.15) + 0.02] for q in a] for r, y in prof]) + face
        m.sheet(g, lambda p, t, u: m.bw(len(p), head=1.0) * (1 - np.clip(t * 2.5 - 1.4, 0, 1))[:, None] + m.bw(len(p), spine_03=1.0) * np.clip(t * 2.5 - 1.4, 0, 1)[:, None], [0.12, 0.12, 0.13], TEAM, thick=0.02)
        m.lathe([(0.0001, 0.17), (0.12, 0.08), (0.135, -0.03), (0.1, -0.14)], 12, "head", (I, face), [0.004, 0.004, 0.006], CLOTH)
        for s in (-1, 1):
            m.block((0.05, 0.026, 0.03), 0.008, "head", (R.from_euler("z", -0.3 * s), face + [0.05 * s, 0.01, 0.13]), [1, 1, 1], GLOW)
        m.lathe([(0.02, -0.62), (0.024, 0.0), (0.02, 0.72)], 8, "zbran", (I, W), [0.07, 0.045, 0.03], LEATHER)
        m.lathe([(0.0001, 0.98), (0.075, 0.86), (0.0001, 0.72)], 6, "zbran", (I, W), [1, 1, 1], GLOW, hard=True)
        for k in range(3):
            q = 2 * np.pi * k / 3
            m.block((0.028, 0.24, 0.028), 0.008, "zbran", (R.from_euler("yx", [q, 0.35]), W + [np.sin(q) * 0.075, 0.76, np.cos(q) * 0.075]), GOLD, METAL)
        lows = ((-0.5, 0.5, 0.5), (0.4, 1.9, 0.46), (-1.9, -0.4, 0.46), (1.8, 4.48, 0.54))
        clip = {"klid": "Idle", "beh": "Walking_A", "uder1": "Spellcast_Shoot", "smrt": "Death_B"}
    rng = np.random.default_rng(2)
    for n_, (a0, a1, low) in enumerate(lows):
        n, rows = 9, 6
        rag = rng.uniform(0, 0.07, n)
        g = np.array([[[np.sin(a) * (0.17 + 0.1 * t) * (1 + 0.06 * t * np.sin(a * 9)), waist - (low - rag[j]) * t, np.cos(a) * (0.16 + 0.1 * t)] for j, a in enumerate(np.linspace(a0, a1, n))] for t in np.linspace(0, 1, rows)])
        def w(p, t, u):
            k, l = np.clip(t * 0.9, 0, 0.75), np.clip(0.5 + p[:, 0] / 0.2, 0, 1)
            x = m.bw(len(p))
            x[:, b.bones.index("thigh_l")], x[:, b.bones.index("thigh_r")], x[:, b.bones.index("pelvis")] = k * l, k * (1 - l), 1 - k
            return x
        m.sheet(g, w, [0.12, 0.12, 0.13], TEAM)
    m.lathe([(0.175, -0.05), (0.195, -0.045), (0.195, 0.045), (0.175, 0.05)], 16, "pelvis", (I, np.array([0, waist, 0.0])), [0.05, 0.033, 0.026], LEATHER)
    m.lathe([(0.0001, 0.03), (0.045, 0.0)], 6, "pelvis", (R.from_euler("x", 90, degrees=True), np.array([0, waist, 0.19])), GOLD, METAL, hard=True)
    return m, {k: mv.bake(b, c, fps=15, grip=("r",)) for k, c in clip.items()}


for kind in ("pesak", "mag"):
    m, clips = build(kind)
    m.save(sys.argv[1] + "/" + kind + ".glb", clips)
