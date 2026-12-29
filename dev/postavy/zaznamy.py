"""Přirozené pohyby z nahrávek skutečných lidí (CMU mocap, volné i pro prodávané hry) převedené na naši kostru.
The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217."""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as R, Slerp
from telo import unit, turn, mix

UP = np.array([0, 1.0, 0])
MAP = {"pelvis": "Hips", "spine_01": "LowerBack", "spine_02": "Spine", "spine_03": "Spine1", "neck_01": "Neck1", "head": "Head"}
for _s, _S in (("l", "Left"), ("r", "Right")):
    MAP.update({"clavicle_" + _s: _S + "Shoulder", "upperarm_" + _s: _S + "Arm", "lowerarm_" + _s: _S + "ForeArm", "hand_" + _s: _S + "Hand",
                "thigh_" + _s: _S + "UpLeg", "calf_" + _s: _S + "Leg", "foot_" + _s: _S + "Foot", "ball_" + _s: _S + "ToeBase"})
KID = {"upperarm": "lowerarm_", "lowerarm": "hand_", "thigh": "calf_", "calf": "foot_"}


class Zaznam:
    """Jedna nahrávka: světová otočení a polohy všech kloubů, 120 snímků za sekundu."""

    def __init__(self, path):
        lines = open(path).read().split("\n")
        self.names, self.up, off, chan, stack, i = [], {}, [], [], [], 0
        while not lines[i].startswith("MOTION"):
            w = lines[i].split()
            if w and w[0] in ("ROOT", "JOINT"):
                self.names.append(w[1])
                self.up[w[1]] = stack[-1] if stack else None
                stack.append(w[1])
            elif w and w[0] == "End":
                stack.append(None)
            elif w and w[0] == "}":
                stack.pop()
            elif w and w[0] == "OFFSET" and stack[-1]:
                off.append([float(x) for x in w[1:]])
            elif w and w[0] == "CHANNELS":
                chan.append(w[2:])
            i += 1
        d = np.array([[float(x) for x in l.split()] for l in lines[i + 3:] if l.strip()])[1:]   # první snímek je rozpažený postoj
        self.off = dict(zip(self.names, np.array(off)))
        self.q, self.p, c = {}, {}, 0
        for n, ch in zip(self.names, chan):
            k = len(ch)
            x = d[:, c:c + k]
            c += k
            local = R.from_euler("".join(q[0] for q in ch[-3:]), x[:, -3:], degrees=True)
            u = self.up[n]
            if u is None:
                self.q[n], self.p[n] = local, x[:, :3]
            else:
                self.q[n], self.p[n] = self.q[u] * local, self.p[u] + self.q[u].apply(self.off[n])
        self.n = len(d)
        self.rest = {}
        for n in self.names:
            u = self.up[n]
            self.rest[n] = self.off[n] * (0 if u is None else 1) + (self.rest[u] if u else 0)
        self.leg = self.rest["Hips"][1] - self.rest["LeftToeBase"][1]

    def heading(self, f):
        """Směr pohledu pánve ve vodorovné rovině."""
        z = self.q["Hips"][f].apply([0, 0, 1.0])
        return np.arctan2(z[..., 0], z[..., 2])


def cut(z, a, b, fps=30, loop=False, turn_to=None, still=False, smooth=1.5):
    """Vybere úsek a..b (s). Vrátí světová otočení a posun boků, otočené dopředu (+Z)."""
    fa, fb = int(a * 120), min(int(b * 120), z.n - 1)
    k = max(2, int((fb - fa) / 120 * fps) + 1)
    f = np.linspace(fa, fb, k)
    t = (f - fa) / 120
    Q = {n: Slerp(np.arange(z.n), z.q[n])(f) for n in z.names}
    P = np.stack([np.interp(f, np.arange(z.n), z.p["Hips"][:, i]) for i in range(3)], 1)
    if turn_to is None:
        h = np.unwrap(z.heading(slice(fa, fb + 1)))
        turn_to = h.mean()
        if loop and np.ptp(z.p["Hips"][fa:fb][:, [0, 2]], axis=0).max() > z.leg * 0.8:
            d = P[-1] - P[0]
            turn_to = np.arctan2(d[0], d[2])
    spin = R.from_rotvec(UP * -turn_to)
    Q = {n: spin * q for n, q in Q.items()}
    P = spin.apply(P - [P[0, 0], 0, P[0, 2]])
    if loop:
        # Chod na místě: ujetá dráha se odečte, konec plynule přejde do začátku.
        drift = np.linspace(0, 1, k)[:, None] * (P[-1] - P[0]) * [1, 1, 1]
        P = P - drift
        P[:, [0, 2]] -= P[:, [0, 2]].mean(0)
        w = np.linspace(0, 1, k)
        for n in Q:
            end = (Q[n][0] * Q[n][-1].inv()).as_rotvec()
            Q[n] = R.from_rotvec(end * w[:, None]) * Q[n]
    return t, Q, P


def best_loop(z, a, b, low, high):
    """Najde úsek, ve kterém se poza po jednom cyklu nejvíc opakuje."""
    step = 2
    fr = np.arange(int(a * 120), min(int(b * 120), z.n - 2), step)
    loc = []
    base = z.q["Hips"].inv()
    for n in ("LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "Spine1"):
        m = (base[fr] * z.q[n][fr]).as_matrix().reshape(len(fr), 9)
        loc.append(m)
        loc.append(np.gradient(m, axis=0) * 6)
    X = np.hstack(loc)
    best = (1e9, 0, 0)
    for L in range(int(low * 120 / step), int(high * 120 / step)):
        if L >= len(fr):
            break
        d = ((X[L:] - X[:-L]) ** 2).sum(1)
        i = d.argmin()
        if d[i] < best[0]:
            best = (d[i], fr[i] / 120, fr[i + L] / 120)
    return best


def bake(b, z, piece, grip=0.45, lean=0.0, wide=0.0, hunch=0.0, weight=1.0):
    """Převod na kostru b: každá část těla míří v prostoru stejně jako u nahraného člověka.
    wide roztáhne paže od těla, hunch předkloní hrudník a zvedne hlavu, weight zvětší pohyb boků."""
    t, Q, P = piece
    k = len(t)
    G = {}
    one = R.from_quat(np.tile([0, 0, 0, 1.0], (k, 1)))
    for x in b.bones:
        n = MAP.get(x)
        if n:
            base, A = x.split("_")[0], R.identity()
            if base in KID or base == "hand":
                kid = KID.get(base, "middle_01_") + x[-1] if base != "hand" else "middle_01_" + x[-1]
                have = unit(b.head[kid] - b.head[x])
                src = MAP.get(kid)
                want = unit(z.rest[src] - z.rest[n]) if src else unit(z.rest[n] - z.rest[z.up[n]])
                A = turn(have, want)
            G[x] = Q[n] * A
            if x in ("spine_03", "clavicle_l", "clavicle_r") and hunch:
                G[x] = R.from_rotvec([hunch, 0, 0]) * G[x]
            if x == "spine_02" and hunch:
                G[x] = R.from_rotvec([hunch * 0.5, 0, 0]) * G[x]
            if wide and base in ("upperarm", "lowerarm", "hand"):
                s = 1 if x[-1] == "l" else -1
                G[x] = R.from_rotvec([0, 0, s * wide * (1.0 if base == "upperarm" else 0.55)]) * G[x]
        elif "pinky_01_l" in b.head and x[-1] in "lr" and x.split("_")[0] in ("thumb", "index", "middle", "ring", "pinky"):
            s = x[-1]
            ax = unit(b.head["pinky_01_" + s] - b.head["index_01_" + s])
            bend = grip * (-1 if s == "r" else 1) * (-0.45 if x.startswith("thumb") else 1)
            G[x] = G[b.parent[x]] * R.from_rotvec(ax * bend)
        else:
            G[x] = G.get(b.parent[x], one)
        if G[x].single or len(G[x]) != k:
            G[x] = R.from_quat(np.tile(np.atleast_2d(G[x].as_quat())[0], (k, 1)))
    if lean:
        for x in G:
            if x != "Root":
                G[x] = R.from_rotvec([lean, 0, 0]) * G[x]
    leg = (b.head["pelvis"][1] - b.head["ball_l"][1]) / z.leg
    hip = P * leg * [1, 1, 1]
    # Výška se dorovná tak, aby nejnižší chodidlo stálo na zemi.
    low = np.full(k, 1e9)
    for s in "lr":
        p = np.zeros((k, 3)) + b.head["pelvis"]
        for u, x in (("pelvis", "thigh_"), ("thigh_", "calf_"), ("calf_", "foot_"), ("foot_", "ball_")):
            u = u + s if u != "pelvis" else u
            p = p + G[u].apply(b.head[x + s] - b.head[u])
            if x in ("foot_", "ball_"):
                low = np.minimum(low, p[:, 1] - b.head[x + s][1])
    hip[:, 1] = hip[:, 1] - hip[:, 1].mean()
    off = np.percentile(-low - hip[:, 1], 50)
    air = hip[:, 1] + off
    ground = -low                                       # posun, při kterém noha přesně stojí
    hip[:, 1] = np.maximum(air, ground)                 # nikdy pod zem
    hip[:, 1] = gaussian_filter1d(hip[:, 1], 1.2, mode="nearest")
    return finish(b, t, G, hip)


def finish(b, t, G, hip):
    k, rot = len(t), {}
    for x in b.bones:
        if x.startswith("plast"):
            continue
        p = b.parent[x]
        q = (G[p].inv() * G[x] if p else G[x]).as_quat()
        for i in range(1, k):
            if q[i] @ q[i - 1] < 0:
                q[i] = -q[i]
        rot[x] = q
    return t, rot, hip


def chain(b, G, hip, *names):
    """Poloha kosti v prostoru."""
    k = len(hip)
    p = np.zeros((k, 3)) + b.head["pelvis"] + hip
    for a, c in zip(names, names[1:]):
        p = p + G[a].apply(np.tile(b.head[c] - b.head[a], (k, 1)))
    return p


def plant(b, G, hip, side, foot, sole=None):
    """Noha dosáhne kotníkem na dané místo (k×3), koleno zůstane mířit, kam mířilo."""
    th, ca, fo = "thigh_" + side, "calf_" + side, "foot_" + side
    a, kn = chain(b, G, hip, "pelvis", th), chain(b, G, hip, "pelvis", th, ca)
    l1, l2 = np.linalg.norm(b.head[ca] - b.head[th]), np.linalg.norm(b.head[fo] - b.head[ca])
    d = foot - a
    L = np.clip(np.linalg.norm(d, axis=1, keepdims=True), 0.1, (l1 + l2) * 0.995)
    u = unit(d)
    fw = G["pelvis"].apply([0, 0, 1.0]) * 0.15 + unit(kn - a)
    bend = unit(fw - u * (fw * u).sum(1, keepdims=True))
    c = np.clip((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1)
    e = a + u * l1 * c + bend * l1 * np.sqrt(1 - c * c)
    old = G[ca]
    G[th] = R.concatenate([turn(p, q) for p, q in zip(G[th].apply(unit(b.head[ca] - b.head[th])), unit(e - a))]) * G[th]
    G[ca] = R.concatenate([turn(p, q) for p, q in zip(old.apply(unit(b.head[fo] - b.head[ca])), unit(a + u * L - e))]) * old
    if sole is not None:
        G[fo] = sole
        G["ball_" + side] = sole


def world(b, clip):
    """Zpět z místních otočení do prostoru, aby šel pohyb dál upravovat."""
    t, rot, hip = clip
    G = {}
    for x in b.bones:
        p = b.parent[x]
        q = R.from_quat(rot[x]) if x in rot else R.from_quat(np.tile([0, 0, 0, 1.0], (len(t), 1)))
        G[x] = G[p] * q if p else q
    return t, G, hip


def hit(b, idle, length=0.75, fps=30, side=1.0, power=1.0, freq=2.1, damp=5.5):
    """Reakce na zásah: náraz projde tělem od hrudi do hlavy a rukou, pak se vrátí jako pružina."""
    _, G0, hip0 = world(b, idle)
    k = int(length * fps) + 1
    t = np.linspace(0, length, k)
    G = {x: R.from_quat(np.tile(G0[x].as_quat()[0], (k, 1))) for x in G0}
    hip = np.tile(hip0[0], (k, 1))
    feet = {s: chain(b, G, hip, "pelvis", "thigh_" + s, "calf_" + s, "foot_" + s) for s in "lr"}
    sole = {s: G["foot_" + s] for s in "lr"}

    def spring(delay):
        q = np.maximum(t - delay, 0)
        return np.sin(np.minimum(q * freq * np.pi, 8)) * np.exp(-q * damp) * 1.75 * power
    parts = {"pelvis": (0.0, -0.16, 0.18), "spine_01": (0.01, -0.26, 0.3), "spine_02": (0.02, -0.36, 0.42), "spine_03": (0.03, -0.46, 0.55),
             "neck_01": (0.06, -0.28, 0.35), "head": (0.085, 0.1, 0.1)}
    fall = {"clavicle": (0.03, -0.42, 0.5), "upperarm": (0.06, 0.45, 0.35), "lowerarm": (0.1, 0.95, 0.3), "hand": (0.13, 1.2, 0.3)}
    for x in b.bones:
        key = x if x in parts else x.split("_")[0]
        if key in ("thumb", "index", "middle", "ring", "pinky"):
            key = "hand"
        spec = parts.get(key) or fall.get(key)
        if spec:
            s = spring(spec[0])
            out = np.zeros((k, 3))
            out[:, 0] = spec[1] * s * (1 if key in parts or key == "clavicle" else -0.7)
            out[:, 1] = spec[2] * s * side * (0.7 if key in parts or key == "clavicle" else 0.3)
            if key in ("upperarm", "lowerarm", "hand"):
                out[:, 2] = (1 if x[-1] == "l" else -1) * s * 0.5
            G[x] = R.from_rotvec(out) * G[x]
    s = spring(0.02)
    hip = hip + np.stack([0.03 * s * side, -0.07 * np.abs(s), -0.15 * s], 1)
    for q in "lr":
        plant(b, G, hip, q, feet[q], sole[q])
    return finish(b, t, G, hip)
