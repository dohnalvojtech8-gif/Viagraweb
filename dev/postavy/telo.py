"""Stavba postav: skutečné lidské tělo (MakeHuman, CC0), oblečení a zbroj z jeho povrchu,
pohyby z balíku KayKit Adventurers (CC0) převedené na naši kostru. Výstup je GLB pro Godot."""
import gzip, json, os, struct
from collections import defaultdict
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp

SRC = os.environ.get("ZDROJE", "/home/user/zdroje")
D = SRC + "/mpfb2/src/mpfb/data/"
KK = SRC + "/kk/addons/kaykit_character_pack_adventures/Characters/gltf/Barbarian.glb"
# Druh povrchu, viz shaders/postava.gdshader
SKIN, CLOTH, LEATHER, METAL, HAIR, GLOW, STONE, TEAM, LAVA = range(9)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def normals(v, f):
    n = np.zeros_like(v)
    for a, b, c in ((0, 1, 2), (0, 2, 3)) if f.shape[1] == 4 else ((0, 1, 2),):
        fn = np.cross(v[f[:, b]] - v[f[:, a]], v[f[:, c]] - v[f[:, a]])
        for k in (a, b, c):
            np.add.at(n, f[:, k], fn)
    return unit(n)


def smooth(v, f, times, w=0.5):
    e = np.vstack([f[:, [i, (i + 1) % f.shape[1]]] for i in range(f.shape[1])])
    e = np.vstack([e, e[:, ::-1]])
    cnt = np.maximum(np.bincount(e[:, 0], minlength=len(v)), 1)[:, None]
    for _ in range(times):
        s = np.zeros_like(v)
        np.add.at(s, e[:, 0], v[e[:, 1]])
        v = v * (1 - w) + s / cnt * w
    return v


class Body:
    def __init__(self, targets, height):
        v, faces, g = [], defaultdict(list), None
        for l in open(D + "3dobjs/base.obj"):
            if l[0] == "g":
                g = l.split()[1]
            elif l.startswith("v "):
                v.append([float(x) for x in l.split()[1:4]])
            elif l[0] == "f":
                faces[g].append([int(t.split("/")[0]) - 1 for t in l.split()[1:]])
        v = np.array(v)
        for name, k in targets.items():
            for l in gzip.open(D + "targets/" + name + ".target.gz", "rt"):
                p = l.split()
                if len(p) == 4 and p[0].isdigit():
                    v[int(p[0])] += np.array([float(x) for x in p[1:]]) * k
        body = np.array(faces["body"])
        low, high = v[:13380, 1].min(), v[:13380, 1].max()
        v[:, 1] -= low
        v *= height / (high - low)
        self.h = height
        rig = json.load(open(D + "rigs/standard/rig.game_engine.json"))
        self.joint = {k: v[sorted({i for q in q_ for i in q})].mean(0) for k, q_ in faces.items() if k.startswith("joint")}
        self.head, self.tail, self.parent = {}, {}, {}
        for b, r in rig.items():
            self.head[b] = self.joint[r["head"]["cube_name"]]
            self.tail[b] = self.joint[r["tail"]["cube_name"]] if r["tail"]["strategy"] == "CUBE" else self.head[b] + [0, 0.1, 0]
            self.parent[b] = r["parent"]
        self.head["Root"] = np.zeros(3)
        self.w = defaultdict(dict)
        for b, l in json.load(open(D + "rigs/standard/weights.game_engine.json"))["weights"].items():
            for i, x in l:
                self.w[b][i] = x
        self.v, self.f = v, body
        self.n = normals(v, body)
        self.bones = [b for b in self.order()]
        self.W = np.zeros((len(v), len(self.bones)))
        for b, l in self.w.items():
            for i, x in l.items():
                self.W[i, self.bones.index(b)] = x
        self.W /= np.maximum(self.W.sum(1, keepdims=True), 1e-9)

    def order(self):
        out = []
        def go(p):
            for b in self.parent:
                if self.parent[b] == p:
                    out.append(b)
                    go(b)
        go("")
        return out

    def add_bone(self, name, parent, at):
        self.bones.append(name)
        self.parent[name], self.head[name], self.tail[name] = parent, np.array(at, float), np.array(at, float) + [0, 0.1, 0]
        self.W = np.hstack([self.W, np.zeros((len(self.W), 1))])

    def weight(self, *names):
        return self.W[:, [self.bones.index(n) for n in names]].sum(1)

    def swell(self, names, k, about):
        """Zvětší část těla kolem bodu (větší ruce a hlava jsou v pohledu shora čitelnější)."""
        w = self.weight(*names)[:, None]
        self.v = self.v + (self.v - about) * (k - 1) * w
        for b in names:
            self.head[b] = about + (self.head[b] - about) * k
            self.tail[b] = about + (self.tail[b] - about) * k
        self.n = normals(self.v, self.f)


    def thicken(self, names, k):
        """Zesílí končetinu nebo trup kolem osy kosti."""
        v = self.v.copy()
        for x in names:
            a = self.head[x]
            d = unit(self.tail[x] - a)
            r = self.v - a
            r = r - np.outer(r @ d, d)
            v += r * (k - 1) * self.weight(x)[:, None]
        self.v = v
        self.n = normals(v, self.f)

    def palm(self, side):
        """Směr, kterým míří dlaň."""
        h = self.head
        n = unit(np.cross(h["middle_01_" + side] - h["hand_" + side], h["index_01_" + side] - h["pinky_01_" + side]))
        return n * -np.sign(n[1])

    def cavity(self, strength=9.0):
        """Tmavší prohlubně mezi svaly a světlejší hřbety, počítáno z povrchu."""
        n = 13380
        c = np.zeros(len(self.v))
        for k, w in ((3, 0.5), (12, 0.7)):
            s = smooth(self.v, self.f, k)
            c += w * ((self.v - s) * self.n).sum(1) * strength * (14 if k == 3 else 6)
        c[n:] = 0
        return np.clip(1 + c, 0.45, 1.3)


class Model:
    def __init__(self, body):
        self.b = body
        self.parts = []

    def raw(self, v, f, w, color, mat, n=None, shade=None):
        """f trojúhelníky nebo čtverce, w matice vah nebo jméno kosti."""
        v, f = np.asarray(v, float), np.asarray(f)
        if isinstance(w, str):
            m = np.zeros((len(v), len(self.b.bones)))
            m[:, self.b.bones.index(w)] = 1
            w = m
        c = np.broadcast_to(np.asarray(color, float), (len(v), 3)).copy()
        if shade is not None:
            c *= shade[:, None]
        n = normals(v, f) if n is None else n
        if f.shape[1] == 4:
            f = np.vstack([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
        m = np.broadcast_to(np.asarray(mat, float), (len(v),)).copy()
        self.parts.append([v, f, n, w, c, m])

    def hard(self, v, f, bone, color, mat):
        """Díl s ostrými hranami: každá plocha má vlastní vrcholy."""
        f = np.asarray(f)
        self.raw(np.asarray(v, float)[f.ravel()], np.arange(f.size).reshape(f.shape), bone, color, mat)

    def body(self, color, mat=SKIN, keep=None):
        b = self.b
        f = b.f if keep is None else b.f[keep[b.f].all(1)]
        self.raw(b.v[:13380], f, b.W[:13380], color, mat, b.n[:13380])

    def shell(self, mask, off, color, mat, soft=0, rim=True, thick=0.012, push=None):
        """Oděv nebo plát z povrchu těla. off může být pole po vrcholech."""
        b = self.b
        f = b.f[mask[b.f].all(1)]
        ids = np.unique(f)
        at = np.full(len(b.v), -1)
        at[ids] = np.arange(len(ids))
        f = at[f]
        v = b.v[ids]
        if soft:
            v = smooth(v, f, soft)
        n = normals(v, f)
        o = off[ids] if isinstance(off, np.ndarray) else np.full(len(ids), off)
        v = v + n * o[:, None]
        if push is not None:
            v = push(v, n)
        n = normals(v, f)
        c = color[ids] if isinstance(color, np.ndarray) and color.ndim == 2 else color
        self.raw(v, f, b.W[ids], c, mat, n)
        if rim:
            e = np.vstack([f[:, [i, (i + 1) % 4]] for i in range(4)])
            key = {(x, y) for x, y in e}
            edge = np.array([(x, y) for x, y in e if (y, x) not in key])
            if len(edge):
                a, d = edge[:, 0], edge[:, 1]
                q = np.vstack([v[a], v[d], v[d] - n[d] * thick, v[a] - n[a] * thick])
                k = len(a)
                r = np.arange(k)
                cc = c if np.ndim(c) == 1 else np.vstack([c[a], c[d], c[d], c[a]])
                w = b.W[ids]
                self.raw(q, np.stack([r + k, r, r + 3 * k, r + 2 * k], 1), np.vstack([w[a], w[d], w[d], w[a]]), np.asarray(cc) * 0.8, mat)
        return v, f, n

    def tufts(self, v, n, w, down, length, width, color, spread=0.35, rng=None, mat=HAIR):
        """Chomáče kožešiny nebo vousů: prohnuté jehlany podél směru down."""
        rng = rng or np.random.default_rng(1)
        k = len(v)
        L = np.broadcast_to(length, k) * rng.uniform(0.7, 1.25, k)
        d = unit(np.broadcast_to(down, v.shape) + rng.normal(0, spread, (k, 3)) + n * 0.45)
        s = unit(np.cross(d, n))
        u = np.cross(s, d)
        wd = np.broadcast_to(width, k)[:, None]
        mid = v + d * L[:, None] * 0.55 + n * L[:, None] * 0.12
        tip = v + d * L[:, None] * 0.95 - n * L[:, None] * 0.05
        rows = [v + s * wd, v + u * wd * 0.8, v - s * wd, mid + s * wd * 0.6, mid + u * wd * 0.6, mid - s * wd * 0.6, tip]
        vv = np.stack(rows, 1).reshape(-1, 3)
        base = np.arange(k)[:, None] * 7
        q = [[0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4], [3, 4, 6], [4, 5, 6]]
        f = np.vstack([base + t for t in q])
        nn = unit(np.stack([n + s * 0.6, n, n - s * 0.6] * 2 + [n], 1).reshape(-1, 3))
        c = np.broadcast_to(color, (k, 3)) * rng.uniform(0.75, 1.25, (k, 1))
        sh = np.array([0.45, 0.5, 0.45, 0.9, 1.0, 0.9, 1.25])
        cc = (c[:, None] * sh[None, :, None]).reshape(-1, 3)
        self.raw(vv, f, np.repeat(w, 7, 0), cc, mat, nn)

    def lathe(self, prof, sides, bone, M, color, mat, squash=(1, 1), arc=1.0, hard=False):
        """Rotační díl podél osy y; prof je [(r, y)...]. M je (Rotation, posun)."""
        prof = np.array(prof, float)
        a = np.linspace(0, 2 * np.pi * arc, sides + 1) - np.pi * arc
        v = np.stack([np.outer(prof[:, 0], np.sin(a)) * squash[0], np.repeat(prof[:, 1:2], sides + 1, 1), np.outer(prof[:, 0], np.cos(a)) * squash[1]], -1)
        v = M[0].apply(v.reshape(-1, 3)) + M[1]
        s = sides + 1
        f = np.array([[i * s + j, i * s + j + 1, (i + 1) * s + j + 1, (i + 1) * s + j] for i in range(len(prof) - 1) for j in range(sides)])
        if np.dot(normals(v, f)[f[len(f) // 2, 0]], v[f[len(f) // 2, 0]] - v.mean(0)) < 0:
            f = f[:, ::-1]
        (self.hard if hard else self.raw)(v, f, bone, color, mat)

    def block(self, size, bevel, bone, M, color, mat, taper=1.0):
        """Kvádr se zkosenými hranami."""
        s = np.array(size, float) / 2
        pts, f = [], []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    c = np.array([sx, sy, sz]) * s
                    for ax in range(3):
                        p = c - np.array([sx, sy, sz]) * bevel
                        p[ax] = c[ax]
                        if sy > 0:
                            p[[0, 2]] *= taper
                        pts.append(p)
        pts = np.array(pts)
        from scipy.spatial import ConvexHull
        h = ConvexHull(pts)
        tri = []
        for t, eq in zip(h.simplices, h.equations):
            if np.dot(np.cross(pts[t[1]] - pts[t[0]], pts[t[2]] - pts[t[0]]), eq[:3]) < 0:
                t = t[::-1]
            tri.append(t)
        self.hard(M[0].apply(pts) + M[1], np.array(tri), bone, color, mat)

    def sheet(self, grid, wfun, color, mat, thick=0.012):
        """Oboustranná látka z mřížky bodů (řádky shora dolů)."""
        r, c, _ = grid.shape
        v = grid.reshape(-1, 3)
        f = np.array([[i * c + j, (i + 1) * c + j, (i + 1) * c + j + 1, i * c + j + 1] for i in range(r - 1) for j in range(c - 1)])
        n = normals(v, f)
        w = wfun(v, np.repeat(np.linspace(0, 1, r), c), np.tile(np.linspace(0, 1, c), r))
        col = np.broadcast_to(color, (len(v), 3))
        self.raw(v + n * thick / 2, f, w, col, mat, n)
        self.raw(v - n * thick / 2, f[:, ::-1], w, col * 0.55, mat, -n)

    def bw(self, n, **k):
        w = np.zeros((n, len(self.b.bones)))
        for b, x in k.items():
            w[:, self.b.bones.index(b)] = x
        return w

    # --- zápis ---

    def merge(self):
        o, out = 0, [[] for _ in range(6)]
        k = len(self.b.bones)
        for v, f, n, w, c, m in self.parts:
            w = np.pad(w, ((0, 0), (0, k - w.shape[1])))  # kosti přidané později
            for i, x in enumerate((v, f + o, n, w, c, m)):
                out[i].append(x)
            o += len(v)
        return [np.concatenate(x) for x in out]

    def ao(self, v, f, n, rays=40, reach=0.45, strength=0.75):
        import bpy  # přináší mathutils
        from mathutils.bvhtree import BVHTree
        from mathutils import Vector
        t = BVHTree.FromPolygons(v.tolist(), f.tolist())
        rng = np.random.default_rng(3)
        d = unit(rng.normal(size=(rays, 3)))
        out = np.zeros(len(v))
        for i in range(len(v)):
            o = Vector(v[i] + n[i] * 0.006)
            s = np.where((d @ n[i])[:, None] < 0, -d, d)
            hit = 0.0
            for q in s:
                h = t.ray_cast(o, Vector(q), reach)
                if h[0] is not None:
                    hit += 1 - h[3] / reach
            out[i] = hit / rays
        return np.clip(1 - out * 1.5 * strength, 0.18, 1)

    def save(self, path, clips, weapon_bone=None):
        v, f, n, w, c, m = self.merge()
        c = np.clip(c * self.ao(v, f, n)[:, None], 0, 1)
        b = self.b
        top = np.argsort(-w, 1)[:, :4]
        tw = np.take_along_axis(w, top, 1)
        tw /= np.maximum(tw.sum(1, keepdims=True), 1e-9)
        g = Glb()
        prim = {"attributes": {
            "POSITION": g.acc(v.astype("f4"), "VEC3", True), "NORMAL": g.acc(unit(n).astype("f4"), "VEC3"),
            "TEXCOORD_0": g.acc(v[:, :2].astype("f4"), "VEC2"), "TEXCOORD_1": g.acc(np.stack([v[:, 2], m], 1).astype("f4"), "VEC2"),
            "COLOR_0": g.acc(np.hstack([c, np.ones((len(c), 1))]).astype("f4"), "VEC4"),
            "JOINTS_0": g.acc(top.astype("u2"), "VEC4"), "WEIGHTS_0": g.acc(tw.astype("f4"), "VEC4")},
            "indices": g.acc(f.astype("u4").ravel(), "SCALAR"), "material": 0}
        nodes = []
        for x in b.bones:
            p = b.parent[x]
            nodes.append({"name": x, "translation": (b.head[x] - (b.head[p] if p else 0)).tolist(), "children": []})
        for i, x in enumerate(b.bones):
            if b.parent[x]:
                nodes[b.bones.index(b.parent[x])]["children"].append(i)
        for q in nodes:
            if not q["children"]:
                del q["children"]
        ib = np.tile(np.eye(4), (len(b.bones), 1, 1))
        for i, x in enumerate(b.bones):
            ib[i, 3, :3] = -b.head[x]
        k = len(b.bones)
        nodes.append({"name": "Telo", "mesh": 0, "skin": 0})
        g.j.update(nodes=nodes, meshes=[{"primitives": [prim], "name": "Telo"}], materials=[{"name": "postava"}],
                   skins=[{"joints": list(range(k)), "skeleton": 0, "inverseBindMatrices": g.acc(ib.astype("f4").reshape(-1, 16), "MAT4")}],
                   scenes=[{"nodes": [0, k]}], scene=0, animations=[])
        for name, (t, rot, hip) in clips.items():
            ti = g.acc(t.astype("f4"), "SCALAR", True)
            a = {"name": name, "samplers": [], "channels": []}
            for x, q in rot.items():
                a["channels"].append({"sampler": len(a["samplers"]), "target": {"node": b.bones.index(x), "path": "rotation"}})
                a["samplers"].append({"input": ti, "output": g.acc(q.astype("f4"), "VEC4")})
            a["channels"].append({"sampler": len(a["samplers"]), "target": {"node": b.bones.index("pelvis"), "path": "translation"}})
            a["samplers"].append({"input": ti, "output": g.acc((hip + b.head["pelvis"] - b.head["Root"]).astype("f4"), "VEC3")})
            g.j["animations"].append(a)
        g.write(path)
        print(path, len(v), "vrcholů", len(f), "trojúhelníků")


class Glb:
    def __init__(self):
        self.j = {"asset": {"version": "2.0"}, "accessors": [], "bufferViews": []}
        self.b = b""

    def acc(self, a, kind, mm=False):
        self.b += b"\0" * (-len(self.b) % 4)
        self.j["bufferViews"].append({"buffer": 0, "byteOffset": len(self.b), "byteLength": a.nbytes})
        d = {"bufferView": len(self.j["bufferViews"]) - 1, "componentType": {"f4": 5126, "u4": 5125, "u2": 5123}[a.dtype.str[1:]], "count": len(a), "type": kind}
        if mm:
            d["min"], d["max"] = np.atleast_1d(a.min(0)).tolist(), np.atleast_1d(a.max(0)).tolist()
        self.b += a.tobytes()
        self.j["accessors"].append(d)
        return len(self.j["accessors"]) - 1

    def write(self, path):
        self.b += b"\0" * (-len(self.b) % 4)
        self.j["buffers"] = [{"byteLength": len(self.b)}]
        j = json.dumps(self.j).encode()
        j += b" " * (-len(j) % 4)
        with open(path, "wb") as o:
            o.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(self.b)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(self.b), b"BIN\0") + self.b)


# --- převod pohybů ---

class Moves:
    MAP = {"pelvis": "hips", "spine_01": "spine", "spine_03": "chest", "head": "head"}
    for _s in "lr":
        MAP.update({"upperarm_" + _s: "upperarm." + _s, "lowerarm_" + _s: "lowerarm." + _s, "hand_" + _s: "hand." + _s,
                    "thigh_" + _s: "upperleg." + _s, "calf_" + _s: "lowerleg." + _s, "foot_" + _s: "foot." + _s, "ball_" + _s: "toes." + _s})
    NEXT = {"upperarm": "lowerarm", "lowerarm": "hand", "upperleg": "lowerleg", "lowerleg": "foot", "foot": "toes"}

    def __init__(self):
        d = open(KK, "rb").read()
        n = struct.unpack("<I", d[12:16])[0]
        self.j, self.bin = json.loads(d[20:20 + n]), d[28 + n:]
        self.names = [x.get("name") for x in self.j["nodes"]]
        self.up = {c: i for i, x in enumerate(self.j["nodes"]) for c in x.get("children", [])}
        self.clips = {a["name"]: a for a in self.j["animations"]}
        self.rest = self.sample("T-Pose", np.zeros(1))

    def read(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        k = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        x = np.frombuffer(self.bin, "<f4", a["count"] * k, o)
        return x if k == 1 else x.reshape(-1, k)

    def length(self, clip):
        return max(self.read(s["input"])[-1] for s in self.clips[clip]["samplers"])

    def sample(self, clip, t):
        """Světové otočení a poloha všech kostí v časech t."""
        T = {i: np.tile(x.get("translation", [0, 0, 0]), (len(t), 1)) for i, x in enumerate(self.j["nodes"])}
        Q = {i: R.from_quat(np.tile(x.get("rotation", [0, 0, 0, 1]), (len(t), 1))) for i, x in enumerate(self.j["nodes"])}
        a = self.clips[clip]
        for c in a["channels"]:
            s = a["samplers"][c["sampler"]]
            ti, x, node = self.read(s["input"]), self.read(s["output"]), c["target"]["node"]
            tt = np.clip(t, ti[0], ti[-1])
            if c["target"]["path"] == "translation":
                T[node] = np.stack([np.interp(tt, ti, x[:, k]) for k in range(3)], 1)
            elif c["target"]["path"] == "rotation":
                Q[node] = Slerp(ti, R.from_quat(x))(tt) if len(ti) > 1 else R.from_quat(np.repeat(x, len(t), 0))
        out = {}
        def go(i):
            if i in out:
                return out[i]
            if i in self.up:
                p = go(self.up[i])
                out[i] = (p[0] * Q[i], p[1] + p[0].apply(T[i]))
            else:
                out[i] = (Q[i], T[i])
            return out[i]
        return {self.names[i]: go(i) for i in range(len(self.names))}

    def bake(self, b, clip, fps=24, grip=("r", "l"), t0=0.0, t1=None, two=False, arms=None, clasp=()):
        end = t1 or self.length(clip)
        t = np.linspace(t0, end, max(2, int((end - t0) * fps) + 1))
        s = self.sample(clip, t)
        G = {}
        k = len(t)
        for x in b.bones:
            m = self.MAP.get(x)
            if m:
                d = s[m][0] * self.rest[m][0].inv()
                base = m.split(".")[0]
                A = R.identity()
                if base in self.NEXT or base == "hand":
                    src = self.NEXT.get(base)
                    side = m[-2:]
                    want = (self.rest[src + side][1] - self.rest[m][1])[0] if src else (self.rest["handslot" + side][1] * 0 + self.rest["hand" + side][1] - self.rest["lowerarm" + side][1])[0]
                    kid = {"upperarm": "lowerarm_", "lowerarm": "hand_", "hand": "middle_01_", "upperleg": "calf_", "lowerleg": "foot_", "foot": "ball_"}[base] + m[-1]
                    have = b.head[kid] - b.head[x]
                    if base == "foot":
                        A = R.identity()
                    else:
                        A = turn(unit(have), unit(want))
                    if "arm" in base or base == "hand":
                        # dlaň v rozpažení míří dolů
                        A = R.from_rotvec(unit(want) * extra_twist(m[-1])) * A
                G[x] = d * A
            elif x == "spine_02":
                G[x] = mix(G["spine_01"], s["chest"][0] * self.rest["chest"][0].inv())
            elif x == "neck_01":
                G[x] = mix(G["spine_03"], s["head"][0] * self.rest["head"][0].inv())
            elif x.startswith("clavicle"):
                up = s["upperarm." + x[-1]][0] * self.rest["upperarm." + x[-1]][0].inv()
                G[x] = mix(G["spine_03"], up, 0.12)
            elif x == "zbran":
                G[x] = s["handslot.r"][0]
            elif x == "zbran_l":
                G[x] = s["handslot.l"][0]
            elif x[-1] in "lr" and x.split("_")[0] in ("thumb", "index", "middle", "ring", "pinky"):
                side = x[-1]
                p = G[b.parent[x]]
                # prsty se ohnou kolem osy napříč dlaní
                ax = unit(b.head["pinky_01_" + side] - b.head["index_01_" + side])
                bend = (1.0 if side in grip else 0.28) * (-1 if side == "r" else 1)
                if x.startswith("thumb"):
                    bend *= -0.45
                G[x] = p * R.from_rotvec(ax * bend)
            else:
                G[x] = G.get(b.parent[x], R.from_quat(np.tile([0, 0, 0, 1.0], (k, 1))))
            if len(G[x]) != k if not G[x].single else True:
                G[x] = R.from_quat(np.tile(np.atleast_2d(G[x].as_quat())[0], (k, 1)))
        leg = b.head["pelvis"][1] / self.rest["hips"][1][0, 1]
        hip = (s["hips"][1] - self.rest["hips"][1]) * leg
        if two:
            self.hold(b, G, s, hip)
        if arms:
            arms(Arms(b, G, hip, t - t[0], end - t0))
        else:
            for side in clasp:
                self.clasp(b, G, side)
        for x in b.bones:
            if b.parent[x] in ("zbran", "zbran_l"):
                G[x] = G[b.parent[x]]
        rot = {}
        for x in b.bones:
            if x.startswith("plast"):
                continue  # plášť vlní hra sama
            p = b.parent[x]
            q = (G[p].inv() * G[x] if p else G[x]).as_quat()
            for i in range(1, k):
                if q[i] @ q[i - 1] < 0:
                    q[i] = -q[i]
            rot[x] = q if np.abs(q - q[0]).max() > 1e-4 else np.vstack([q[0]] * k)
        return t - t[0], rot, hip


    def clasp(self, b, G, side, weapon=None):
        """Osa napříč dlaní se srovná s násadou, aby ji prsty objaly."""
        across = G["hand_" + side].apply(unit(b.head["index_01_" + side] - b.head["pinky_01_" + side]))
        shaft = G[weapon or ("zbran" if side == "r" else "zbran_l")].apply([0, 1.0, 0])
        shaft = shaft * np.sign((shaft * across).sum(1))[:, None]
        fix = R.concatenate([turn(p, q) for p, q in zip(across, shaft)])
        for x in b.bones:
            if x[-2:] == "_" + side and x.split("_")[0] in ("hand", "thumb", "index", "middle", "ring", "pinky"):
                G[x] = fix * G[x]

    def hold(self, b, G, s, hip):
        """Levá ruka se natáhne na násadu zbraně, kterou drží pravá."""
        self.clasp(b, G, "r")
        self.clasp(b, G, "l", "zbran")
        P = {}
        for x in b.bones:
            p = b.parent[x]
            P[x] = P[p] + G[p].apply(np.tile(b.head[x] - b.head[p], (len(hip), 1))) if p else np.zeros((len(hip), 3))
            if x == "pelvis":
                P[x] = P[x] + hip
        src = s["handslot.r"][0].inv().apply(s["handslot.l"][1] - s["handslot.r"][1])[:, 1]
        y = np.clip(np.median(src) * 1.4, -0.5, 0.5)
        y = y if abs(y) > 0.28 else 0.38
        grip = P["zbran"] + G["zbran"].apply([0, y, 0])
        off = G["hand_l"].apply(b.head["index_01_l"] * 0.3 + b.head["middle_01_l"] * 0.25 + b.head["hand_l"] * 0.45 - b.head["hand_l"] + b.palm("l") * 0.045)
        goal = grip - off
        sh, el, ha = P["upperarm_l"], P["lowerarm_l"], P["hand_l"]
        l1, l2 = np.linalg.norm(el[0] - sh[0]), np.linalg.norm(ha[0] - el[0])
        for i in range(len(hip)):
            d = goal[i] - sh[i]
            L = min(np.linalg.norm(d), (l1 + l2) * 0.985)
            u = unit(d)
            bend = el[i] - sh[i] + np.array([0.12, -0.25, 0])
            bend = unit(bend - u * (bend @ u))
            c = np.clip((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1)
            e = sh[i] + u * l1 * c + bend * l1 * np.sqrt(1 - c * c)
            for x, a, z in (("upperarm_l", el[i] - sh[i], e - sh[i]), ("lowerarm_l", ha[i] - el[i], sh[i] + u * L - e)):
                q = G[x].as_quat()
                q[i] = (turn(unit(a), unit(z)) * R.from_quat(q[i])).as_quat()
                G[x] = R.from_quat(q)


def frames(y, z):
    """Otočení, ve kterém osa y míří podél y a osa z co nejblíž z."""
    y = unit(np.asarray(y, float))
    z = np.asarray(z, float)
    z = unit(z - y * (z * y).sum(-1, keepdims=True))
    return R.from_matrix(np.stack([np.cross(y, z), y, z], -1))


class Arms:
    """Paže nastavené ručně: ruce sáhnou na dané místo, zbraně míří daným směrem."""

    def __init__(self, b, G, hip, t, length):
        self.b, self.G, self.hip, self.t, self.p, self.k = b, G, hip, t, t / max(length, 1e-6), len(t)
        self.place()

    def place(self):
        b, G, P = self.b, self.G, {}
        for x in b.bones:
            p = b.parent[x]
            P[x] = P[p] + G[p].apply(np.tile(b.head[x] - b.head[p], (self.k, 1))) if p else np.zeros((self.k, 3))
            if x == "pelvis":
                P[x] = P[x] + self.hip
        self.P = P

    def spread(self, v):
        return np.broadcast_to(np.asarray(v, float), (self.k, 3))

    def pulse(self, at, width):
        return np.exp(-((self.p - at) / width) ** 2)

    def aim(self, bone, y, z=(0, 1, 0)):
        self.G[bone] = frames(self.spread(y), self.spread(z))

    def reach(self, side, goal, across=None, elbow=(0.25, -0.6, -0.35)):
        """Dlaň na místo goal; across je směr, kolem kterého se sevřou prsty."""
        b, G, P = self.b, self.G, self.P
        up, lo, ha = "upperarm_" + side, "lowerarm_" + side, "hand_" + side
        sgn = 1 if side == "l" else -1
        elbow = unit(np.array(elbow, float) * [sgn, 1, 1])
        l1 = np.linalg.norm(b.head[lo] - b.head[up])
        l2 = np.linalg.norm(b.head[ha] - b.head[lo])
        mid = b.head["middle_01_" + side] * 0.55 + b.head[ha] * 0.45 - b.head[ha] + b.palm(side) * 0.04
        goal = self.spread(goal)
        for turn_ in range(3):
            off = G[ha].apply(np.tile(mid, (self.k, 1)))
            d = goal - off - P[up]
            L = np.minimum(np.linalg.norm(d, axis=1, keepdims=True), (l1 + l2) * 0.99)
            L = np.maximum(L, abs(l1 - l2) + 0.02)
            u = unit(d)
            bend = unit(elbow - u * (u @ elbow)[:, None])
            c = np.clip((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1)
            e = P[up] + u * l1 * c + bend * l1 * np.sqrt(1 - c * c)
            h = P[up] + u * L
            G[up] = R.concatenate([turn(unit(b.head[lo] - b.head[up]), unit(q)) for q in e - P[up]])
            G[lo] = R.concatenate([turn(unit(b.head[ha] - b.head[lo]), unit(q)) for q in h - e])
            old = G[ha]
            new = G[lo]
            if across is not None:
                a0 = unit(b.head["index_01_" + side] - b.head["pinky_01_" + side])
                now = new.apply(np.tile(a0, (self.k, 1)))
                new = R.concatenate([turn(p, q) for p, q in zip(now, unit(self.spread(across)))]) * new
            fix = new * old.inv()
            for x in b.bones:
                if x[-2:] == "_" + side and x.split("_")[0] in ("hand", "thumb", "index", "middle", "ring", "pinky"):
                    G[x] = fix * G[x]
        self.place()


def extra_twist(side):
    return 0.0


def turn(a, b):
    ax = np.cross(a, b)
    s = np.linalg.norm(ax)
    return R.from_rotvec(ax / max(s, 1e-9) * np.arctan2(s, a @ b))


def mix(a, b, k=0.5):
    return a * R.from_rotvec((a.inv() * b).as_rotvec() * k)
