"""Čtyřnohá postava převedená z obrázku: kostra podle zadaných kloubů, chůze dopočítaná tak, aby nohy neklouzaly.
  python3 ctyrnohy.py ukaz kanec model.glb obr.png     náhled kloubů
  python3 ctyrnohy.py kanec model.glb ../../assets/prisery/red.glb"""
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R
import prevod

LEGS = ("pred", "zad")

# Klouby při výšce 2, čelem k +Z. Levá noha je na +X. noha: rameno, loket, zápěstí, konec kopyta.
POSTAVY = {
    "kanec": {
        "vyska": 2.25, "pohled": -0.85, "jas": (0.85, 1.12), "krok": 0.42, "oci": True,
        "telo": {"pelvis": (-.04, 1.1, -1.36), "spine_01": (-.04, 1.14, -.86), "spine_02": (-.04, 1.24, -.36), "neck_01": (0, 1.22, .1), "head": (.06, 1.06, .42), "konec": (.1, .86, .9)},
        "ocas": [(-.04, 1.16, -1.64), (-.04, .86, -1.74), (-.04, .52, -1.74)],
        "pred": [(.21, 1.06, -.2), (.21, .68, -.28), (.2, .28, -.2), (.2, .05, -.06)],
        "zad": [(.18, .94, -1.34), (.2, .62, -1.26), (.2, .36, -1.58), (.2, .05, -1.36)],
        "posun": {"zad_l": -.09, "zad_r": .09, "pred_l": -.03, "pred_r": .03}, "stred": -.06},
    "vlk": {
        "vyska": 1.5, "pohled": -0.95, "zrcadlo_do": 0.3, "jas": (1.0, 1.15), "krok": 0.5, "utok": "kous", "sirka": 0.28, "oci": "fialove", "hlava": -14,
        "telo": {"pelvis": (0, 1.42, -.85), "spine_01": (0, 1.42, -.42), "spine_02": (0, 1.42, 0), "neck_01": (0, 1.4, .3), "head": (.08, 1.5, .6), "konec": (.33, 1.3, 1.05)},
        "ocas": [(0, 1.36, -1.15), (.08, .97, -1.38), (.12, .6, -1.5)],
        "pred": [(.2, 1.24, .16), (.21, .9, .02), (.22, .26, .08), (.23, .05, .26)],
        "zad": [(.18, 1.34, -.95), (.2, .86, -.84), (.2, .48, -1.18), (.21, .05, -.96)], "stred": -.03},
}


class Kostra:
    def __init__(self, d):
        k = d["vyska"] / 2.0
        self.gaze = d.get("hlava", 0.0)
        p = lambda x: np.array(x, float) * k
        self.bones, self.parent, self.head, self.tail = ["Root"], {"Root": ""}, {"Root": np.zeros(3)}, {}
        body = list(d["telo"].items())
        for i, (n, at) in enumerate(body[:-1]):
            self.add(n, "Root" if i == 0 else body[i - 1][0], p(at), p(body[i + 1][1]))
        for i in range(len(d["ocas"]) - 1):
            self.add(f"ocas_{i + 1}", "pelvis" if i == 0 else f"ocas_{i}", p(d["ocas"][i]), p(d["ocas"][i + 1]))
        for leg, top in (("pred", "spine_02"), ("zad", "pelvis")):
            for s, side in (("l", 1), ("r", -1)):
                back = d.get("posun", {}).get(f"{leg}_{s}", 0.0)         # nohy nestojí na obrázku přesně vedle sebe
                pts = [p((d["stred"] + side * x, y, z + back * min(1, 1.3 - y))) for x, y, z in d[leg]]
                for i in range(3):
                    self.add(f"{leg}{i + 1}_{s}", top if i == 0 else f"{leg}{i}_{s}", pts[i], pts[i + 1])

    def add(self, name, parent, a, z):
        self.bones.append(name)
        self.parent[name], self.head[name], self.tail[name] = parent, a, z


def rot(x=0.0, y=0.0, z=0.0):
    return R.from_euler("YXZ", [y, x, z], degrees=True)


def align(a, c):
    """Nejkratší otočení směru a do směru c."""
    a, c = a / np.linalg.norm(a), c / np.linalg.norm(c)
    v, w = np.cross(a, c), 1.0 + a @ c
    return R.from_quat([*v, max(w, 1e-6)])


class Snimek:
    """Jedna poloha: natočení těla a cíle nohou, z toho místní natočení všech kostí."""

    def __init__(self, b, hip=(0, 0, 0), **turn):
        self.b, self.hip = b, np.array(hip, float)
        self.local = {n: turn.get(n, R.identity()) for n in b.bones[1:]}
        for n in ("neck_01", "head"):                        # na obrázku kouká stranou, ve hře má hledět před sebe
            self.local[n] = rot(0, b.gaze) * self.local[n]
        self.G, self.at = {"Root": R.identity()}, {"Root": np.zeros(3)}
        for n in b.bones[1:]:
            self._place(n)

    def _place(self, n):
        p = self.b.parent[n]
        rest = self.b.head[n] - self.b.head[p]
        self.at[n] = self.at[p] + self.G[p].apply(rest) + (self.hip if n == "pelvis" else 0)
        self.G[n] = self.G[p] * self.local[n]

    def leg(self, leg, s, shift, toe=0.0):
        """Zápěstí se posune o shift od klidového místa, kopyto se natočí o toe stupňů dopředu."""
        b = self.b
        n1, n2, n3 = (f"{leg}{i}_{s}" for i in (1, 2, 3))
        A, B = b.head[n2] - b.head[n1], b.head[n3] - b.head[n2]
        goal = b.head[n3] + np.array(shift, float) - self.at[n1]
        la, lb = np.linalg.norm(A), np.linalg.norm(B)
        far = np.clip(np.linalg.norm(goal), abs(la - lb) * 1.05, (la + lb) * 0.998)
        rest = np.arccos(np.clip(A @ B / la / lb, -1, 1))
        need = np.arccos(np.clip((far * far - la * la - lb * lb) / (2 * la * lb), -1, 1))
        axis = np.cross(A, B)
        axis = axis / np.linalg.norm(axis)
        bend = R.from_rotvec(axis * (need - rest))
        g1 = align(A + bend.apply(B), goal)
        g2 = g1 * bend
        for n, g in ((n1, g1), (n2, g2), (n3, rot(toe))):
            p = b.parent[n]
            self.local[n] = self.G[p].inv() * g
            self._place(n)


def clip(b, t, frames):
    names = b.bones[1:]
    out = {}
    for n in names:
        q = np.array([f.local[n].as_quat() for f in frames])
        for i in range(1, len(q)):
            if q[i] @ q[i - 1] < 0:
                q[i] = -q[i]
        out[n] = q
    return np.asarray(t, float), out, np.array([f.hip for f in frames])


def bump(x, at, wide):
    return np.exp(-((x - at) / wide) ** 2)


def ease(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def stand(b, k, x, breathe=1.0):
    """Klid: dýchá, přenáší váhu, větří hlavou."""
    s, c = np.sin(2 * np.pi * x), np.cos(2 * np.pi * x)
    f = Snimek(b, (0.012 * k * s, 0.012 * k * np.sin(4 * np.pi * x) * breathe, 0), pelvis=rot(0.6 * s, 0, 0.8 * s), spine_01=rot(-0.8 * np.sin(4 * np.pi * x)), spine_02=rot(-0.8 * np.sin(4 * np.pi * x), 1.0 * c),
               neck_01=rot(2.5 * s, 4.0 * c), head=rot(3.0 * np.sin(4 * np.pi * x + 0.7), 5.0 * np.sin(2 * np.pi * x + 0.6), 2.0 * s), ocas_1=rot(4 * s, 12 * np.sin(4 * np.pi * x)), ocas_2=rot(4 * c, 16 * np.sin(4 * np.pi * x - 0.8)))
    for leg in LEGS:
        for side in "lr":
            f.leg(leg, side, (0, 0, 0))
    return f


def run(b, k, x, stride, lift, phases, ground=0.42, bound=1.0):
    """Cval: zadní nohy odrazí, přední doskočí. x je díl kroku 0 až 1."""
    w = 2 * np.pi * x
    pitch = 5.0 * bound * np.sin(w)
    f = Snimek(b, (0, (0.05 * np.cos(2 * w + 0.6) - 0.02) * k * bound, 0.02 * k * np.sin(w)), pelvis=rot(pitch - 3, 0, 1.5 * np.sin(w)), spine_01=rot(-6 * bound * np.sin(w + 0.7)), spine_02=rot(-5 * bound * np.sin(w + 1.1)),
               neck_01=rot(4 * np.sin(w + 2.4) - 4, 0, 0), head=rot(6 * np.sin(w + 1.6) - 2, 2 * np.sin(w)), ocas_1=rot(26 + 9 * np.sin(w), 7 * np.cos(w)), ocas_2=rot(12 + 14 * np.sin(w - 0.9), 9 * np.sin(w)))
    for (leg, side), ph in phases.items():
        u = (x + ph) % 1.0
        if u < ground:                                   # na zemi se noha posouvá stejně rychle jako zem
            z, y, toe = stride * (0.5 - u / ground), 0.0, 25 * ease((u / ground - 0.7) / 0.3)
        else:
            v = (u - ground) / (1 - ground)
            z = stride * (ease(v) - 0.5) + 0.12 * stride * np.sin(np.pi * v)
            y, toe = lift * np.sin(np.pi * v) ** 0.8, 55 * np.sin(np.pi * min(1, v * 1.15)) ** 1.2 + 25 * (1 - ease(v * 3))
        f.leg(leg, side, (0, y, z), toe)
    return f


def gore(b, k, x):
    """Výpad: sníží hlavu a couvne vahou, pak vyrazí a trhne kly nahoru. Zásah je ve 45 %."""
    back = ease(x / 0.3) * (1 - ease((x - 0.33) / 0.1))
    thrust = ease((x - 0.33) / 0.12) * (1 - ease((x - 0.55) / 0.42))
    toss = ease((x - 0.4) / 0.12) * (1 - ease((x - 0.58) / 0.38))
    f = Snimek(b, (0, (-0.1 * back + 0.05 * toss) * k, (-0.2 * back + 0.34 * thrust) * k), pelvis=rot(5 * back - 6 * toss), spine_01=rot(4 * back - 5 * toss), spine_02=rot(7 * back - 8 * toss),
               neck_01=rot(16 * back + 8 * thrust - 24 * toss, 0, 0), head=rot(20 * back + 8 * thrust - 30 * toss, 10 * back - 16 * toss, -14 * toss), ocas_1=rot(20 * thrust, 14 * np.sin(x * 25)), ocas_2=rot(20 * thrust))
    for leg in LEGS:
        for side in "lr":
            hop = 0.1 * k * bump(x, 0.4, 0.05) * (leg == "pred")
            f.leg(leg, side, (0, hop + 0.02 * k * bump(x, 0.42, 0.05), 0.24 * k * thrust * (0.9 if side == "l" else 0.6) * (leg == "pred")))
    return f


def bite(b, k, x):
    """Skok po kořisti: přikrčí se, odrazí předními nohami, trhne hlavou do strany. Zásah je ve 45 %."""
    low = ease(x / 0.28) * (1 - ease((x - 0.3) / 0.1))
    leap = ease((x - 0.3) / 0.15) * (1 - ease((x - 0.52) / 0.4))
    shake = np.sin((x - 0.45) * 40) * ease((x - 0.44) / 0.04) * (1 - ease((x - 0.6) / 0.2))
    f = Snimek(b, (0, (-0.16 * low + 0.1 * leap) * k, (-0.22 * low + 0.42 * leap) * k), pelvis=rot(4 * low - 15 * leap), spine_01=rot(5 * low - 6 * leap), spine_02=rot(4 * low - 2 * leap, 4 * shake),
               neck_01=rot(14 * low - 4 * leap, 9 * shake), head=rot(-16 * low + 26 * leap, 16 * shake, 14 * shake), ocas_1=rot(26 * leap + 8 * low, 6 * shake), ocas_2=rot(12 * leap, 10 * shake))
    for leg in LEGS:
        for side in "lr":
            front = leg == "pred"
            f.leg(leg, side, (0, (0.42 if side == "l" else 0.3) * k * leap * front, (0.5 if side == "l" else 0.36) * k * leap * front), -30 * leap * front)
    return f


def wince(b, k, x):
    h = np.sin(np.pi * min(1, x * 1.6)) * (1 - x)
    j = np.sin(x * 26) * np.exp(-x * 5)
    f = Snimek(b, (0.05 * k * j, -0.05 * k * h, -0.12 * k * h), pelvis=rot(3 * h, 0, 4 * j), spine_01=rot(3 * h, 4 * j), spine_02=rot(-4 * h, 5 * j), neck_01=rot(-14 * h, 12 * j), head=rot(-12 * h, 14 * j, 12 * j))
    for leg in LEGS:
        for side in "lr":
            f.leg(leg, side, (0, 0, 0))
    return f


def fall(b, k, x, low):
    """Přední nohy povolí, tělo se svalí na bok a ještě jednou škubne."""
    kneel, roll = ease(x / 0.35), ease((x - 0.22) / 0.4)
    twitch = 6 * bump(x, 0.78, 0.05)
    f = Snimek(b, (0.35 * k * roll, -low * k * (0.35 * kneel * (1 - roll) + roll), -0.05 * k * kneel), pelvis=rot(12 * kneel * (1 - roll), 0, -84 * roll), spine_01=rot(3 * kneel, 0, 3 * roll), spine_02=rot(6 * kneel, 3 * roll, 2 * roll),
               neck_01=rot(10 * kneel - 6 * roll, 0, -5 * roll + twitch), head=rot(14 * kneel - 20 * roll, 0, -6 * roll + twitch), ocas_1=rot(12 * roll, 10 * roll))
    for leg in LEGS:
        for i, side in enumerate("lr"):
            n1, n2, n3 = (f"{leg}{j}_{side}" for j in (1, 2, 3))
            d = (1 if leg == "pred" else -1)
            fold = kneel * (1 - roll) * (1 if leg == "pred" else 0.5)
            for n, r in ((n1, rot(-55 * fold - d * (18 + 8 * i) * roll + twitch, 0, 6 * i * roll)), (n2, rot(d * 70 * fold + d * 22 * roll)), (n3, rot(30 * fold + 20 * roll))):
                f.local[n] = r
                f._place(n)
    return f


UTOK = {"trk": gore, "kous": bite}
CVAL = {("zad", "l"): 0.0, ("zad", "r"): 0.12, ("pred", "l"): 0.45, ("pred", "r"): 0.58}
KLUS = {("zad", "l"): 0.0, ("pred", "r"): 0.0, ("zad", "r"): 0.5, ("pred", "l"): 0.5}


BEH_ZEM, KLUS_ZEM = 0.44, 0.55                         # jakou část kroku stojí kopyto na zemi


def clips(b, d):
    k = d["vyska"] / 2.0
    T = lambda length, n: np.linspace(0, length, n)
    stride = d["krok"] * 2 * k
    low = d["telo"]["pelvis"][1] - d.get("sirka", 0.42)
    out = {}
    for name, length, n, pose in (("klid", 3.6, 73, lambda x: stand(b, k, x)), ("chuze", 0.9, 28, lambda x: run(b, k, x, stride * 0.75, 0.13 * k, KLUS, KLUS_ZEM, 0.3)),
                                  ("beh", 0.52, 23, lambda x: run(b, k, x, stride, 0.24 * k, CVAL, BEH_ZEM, 1.0)), ("uder", 1.0, 41, lambda x: UTOK[d.get("utok", "trk")](b, k, x)),
                                  ("zasah", 0.55, 19, lambda x: wince(b, k, x)), ("smrt", 1.5, 46, lambda x: fall(b, k, x, low))):
        t = T(length, n)
        out[name] = clip(b, t, [pose(x) for x in t / length])
    print("rychlost bez klouzání: chuze %.0f, beh %.0f" % (stride * 75 / KLUS_ZEM / 0.9, stride * 100 / BEH_ZEM / 0.52))
    return out


def eyes(c, violet=False):
    """Svítí jen výrazně rudé (nebo fialové) oči a praskliny."""
    r, g, q = c[..., 0], c[..., 1], c[..., 2]
    if violet:
        m = np.clip((np.minimum(r * 1.4, q) - 1.9 * g - 0.1) / 0.2, 0, 1)
        return m[..., None] * np.stack([r, g * 0.6, q], -1)
    m = np.clip((r - 2.4 * np.maximum(g, q) - 0.12) / 0.15, 0, 1)
    return m[..., None] * np.stack([0.4 + r, g, q], -1)


def make(who, src, out, photo=None):
    d = POSTAVY[who]
    v, f, uv, mat = prevod.load(src, d["vyska"], d.get("otoc", 0.0))
    if photo:
        import obraz
        mat.baseColorTexture = obraz.paint(v, f, uv, mat, photo, d["vyska"], yaw=d["pohled"], mirror=d["stred"], mirror_to=d.get("zrcadlo_do", 9.0))
    b = Kostra(d)
    W = prevod.weights(v, f, b, cells=130)
    hot = None
    if d.get("oci"):
        hot = eyes(np.asarray(mat.baseColorTexture.convert("RGB"), dtype=np.float32) / 255, d["oci"] == "fialove")
    mat.baseColorTexture = prevod.brighter(mat.baseColorTexture, *d["jas"])
    prevod.save(out, v, f, uv, mat, b, W, clips(b, d), glow=(lambda _c: hot) if hot is not None else None)


if __name__ == "__main__":
    if sys.argv[1] == "ukaz":
        d = POSTAVY[sys.argv[2]]
        prevod.show(sys.argv[3], sys.argv[4], d["vyska"], d.get("otoc", 0.0), Kostra(d), 1.8)
    else:
        make(*sys.argv[1:5])
