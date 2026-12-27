"""Postava převedená z obrázku do 3D (trellis.cpp, GLB s texturami) dostane kostru, váhy a pohyby z nahrávek.
  python3 prevod.py lekron model.glb ../../assets/prisery/lekron.glb [původní obrázek, z něj se vezme detail]
Klouby se zadávají ručně v KLOUBY podle nahledu z  python3 prevod.py ukaz model.glb obrazek.png"""
import io
import sys
import numpy as np
import trimesh
from PIL import Image
from scipy import sparse
from scipy.ndimage import binary_fill_holes, binary_dilation, label
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree
from telo import Glb, unit, normals

LIMB = ["clavicle", "upperarm", "lowerarm", "hand", "middle_01", "thigh", "calf", "foot", "ball"]
UPPER = {"clavicle": "spine_03", "upperarm": "clavicle", "lowerarm": "upperarm", "hand": "lowerarm", "middle_01": "hand",
         "thigh": "pelvis", "calf": "thigh", "foot": "calf", "ball": "foot"}


def load(path, height, spin=0.0):
    """Síť stojící na zemi, čelem k +Z, s danou výškou. Vrátí i materiál s texturami."""
    s = trimesh.load(path)
    m = max(s.geometry.values(), key=lambda g: len(g.faces)) if isinstance(s, trimesh.Scene) else s
    v = np.array(m.vertices)
    c, q = np.cos(spin), np.sin(spin)
    v = v @ np.array([[c, 0, -q], [0, 1, 0], [q, 0, c]])
    v -= [np.median(v[:, 0]), v[:, 1].min(), np.median(v[:, 2])]
    v *= height / v[:, 1].max()
    return v, np.array(m.faces), np.array(m.visual.uv), m.visual.material


class Kostra:
    """Stejná jména kostí jako u hrdinů, takže na ni sedí stejné nahrávky pohybů."""

    def __init__(self, joints):
        self.head, self.parent, self.bones = {"Root": np.zeros(3)}, {"Root": ""}, ["Root"]
        for i, n in enumerate(["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head"]):
            self._add(n, "Root" if i == 0 else self.bones[-1], joints[n])
        for s in "lr":
            for n in LIMB:
                p = np.array(joints.get(n + "_" + s, joints.get(n)), float)
                if n + "_" + s not in joints:
                    p = p * [1 if s == "l" else -1, 1, 1]
                u = UPPER[n]
                self._add(n + "_" + s, u if u in ("pelvis", "spine_03") else u + "_" + s, p)
        self.tail = {}
        for b in self.bones[1:]:
            kids = [k for k in self.bones if self.parent[k] == b]
            main = {"spine_03": "neck_01", "pelvis": "spine_01"}.get(b, kids[0] if kids else None)
            self.tail[b] = self.head[main] if main else np.array(joints.get("tail_" + b, self.head[b] + (self.head[b] - self.head[self.parent[b]]) * (1.0 if b[:4] != "head" else 1.6)))

    def _add(self, name, parent, at):
        self.bones.append(name)
        self.parent[name], self.head[name] = parent, np.array(at, float)


def weights(v, f, b, cells=120, power=3.0, stiff=()):
    """Váhy podle vzdálenosti skrz tělo (ne vzduchem), takže ruka u boku netáhne bok."""
    low, size = v.min(0), np.ptp(v, axis=0).max() / cells
    dim = np.ceil(np.ptp(v, axis=0) / size).astype(int) + 5
    tri = v[f]
    n = np.maximum(1, np.ceil(np.linalg.norm(tri - np.roll(tri, 1, 1), axis=2).max(1) / size * 1.6)).astype(int)
    pts = [tri.reshape(-1, 3)]
    for k in np.unique(n):
        t = tri[n == k]
        for i in range(k + 1):
            for j in range(k + 1 - i):
                pts.append(t[:, 0] + (t[:, 1] - t[:, 0]) * i / k + (t[:, 2] - t[:, 0]) * j / k)
    ix = ((np.vstack(pts) - low) / size).astype(int) + 2
    shell = np.zeros(dim, bool)
    shell[tuple(ix.T)] = True
    solid = binary_fill_holes(shell)
    if solid.sum() < shell.sum() * 1.3:                      # děravá síť, vnitřek se zalepí
        solid = binary_fill_holes(binary_dilation(shell, iterations=2))
    lab, _ = label(solid, np.ones((3, 3, 3)))
    solid = lab == np.bincount(lab[lab > 0]).argmax()
    num = np.full(dim, -1)
    num[solid] = np.arange(solid.sum())
    I, J, D = [], [], []
    for d in np.array(np.meshgrid([-1, 0, 1], [-1, 0, 1], [-1, 0, 1])).reshape(3, -1).T:
        if tuple(d) <= (0, 0, 0):
            continue
        a = num[tuple(slice(max(0, -x), dim[i] - max(0, x)) for i, x in enumerate(d))]
        c = num[tuple(slice(max(0, x), dim[i] - max(0, -x)) for i, x in enumerate(d))]
        ok = (a >= 0) & (c >= 0)
        I.append(a[ok]), J.append(c[ok]), D.append(np.full(ok.sum(), np.linalg.norm(d) * size))
    N = solid.sum()
    G = sparse.csr_matrix((np.concatenate(D), (np.concatenate(I), np.concatenate(J))), (N, N))
    centre = (np.argwhere(solid) - 1.5) * size + low
    tree = cKDTree(centre)
    print("vnitřek", N, "buněk")
    near = tree.query(v)[1]
    names = b.bones[1:]
    W = np.zeros((len(v), len(b.bones)))
    for i, x in enumerate(names):
        a, c = b.head[x], b.tail[x]
        seg = a + (c - a) * np.linspace(0.04, 0.96, max(2, int(np.linalg.norm(c - a) / size)))[:, None]
        dist = dijkstra(G, False, np.unique(tree.query(seg)[1]), min_only=True)[near]
        # délka mimo tělo a přesná vzdálenost od kosti zjemní schody mřížky
        t = np.clip(((v - a) @ (c - a)) / max(1e-9, (c - a) @ (c - a)), 0, 1)
        real = np.linalg.norm(v - a - t[:, None] * (c - a), axis=1)
        W[:, i + 1] = 1.0 / np.maximum(np.maximum(dist, real), size * 0.5) ** power
    W /= W.sum(1, keepdims=True)
    W[W < 0.06] = 0
    E = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    _, same = np.unique(np.round(v, 6), axis=0, return_inverse=True)      # švy textur drží pohromadě
    same = same.ravel()
    k = same.max() + 1
    A = sparse.csr_matrix((np.ones(len(E)), (same[E[:, 0]], same[E[:, 1]])), (k, k))
    A = ((A + A.T) > 0).astype(float) + sparse.eye(k)
    A = sparse.diags(1 / np.asarray(A.sum(1)).ravel()) @ A
    X = np.zeros((k, W.shape[1]))
    X[same] = W
    for _ in range(10):
        X = A @ X
    # Volné kusy (řetězy, úlomky) nemají ohýbat, drží celé u jedné polohy.
    part = sparse.csgraph.connected_components(A)[1]
    for p in np.flatnonzero(np.bincount(part) < k * 0.004):
        X[part == p] = X[part == p].mean(0)
    W = X[same]
    return W / W.sum(1, keepdims=True)


def _png(im, size, q=None):
    o = io.BytesIO()
    im = im.convert("RGB")
    if im.width > size:
        im = im.resize((size, size), Image.LANCZOS)
    im.save(o, "JPEG", quality=q) if q else im.save(o, "PNG")
    return o.getvalue()


def save(path, v, f, uv, mat, b, W, clips, tex=2048, glow=None, weapons=None):
    """glow(barva 0..1 HxWx3) vrátí svítící část textury, třeba lávu."""
    top = np.argsort(-W, 1)[:, :4]
    tw = np.take_along_axis(W, top, 1)
    tw /= tw.sum(1, keepdims=True)
    g = Glb()
    _, same = np.unique(np.round(v, 6), axis=0, return_inverse=True)
    same = same.ravel()
    q = np.zeros((same.max() + 1, 3))
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3):
        np.add.at(q, same[f[:, i]], fn)
    n = unit(q[same])
    prim = {"attributes": {"POSITION": g.acc(v.astype("f4"), "VEC3", True), "NORMAL": g.acc(n.astype("f4"), "VEC3"),
                           "TEXCOORD_0": g.acc((uv * [1, -1] + [0, 1]).astype("f4"), "VEC2"),
                           "JOINTS_0": g.acc(top.astype("u2"), "VEC4"), "WEIGHTS_0": g.acc(tw.astype("f4"), "VEC4")},
            "indices": g.acc(f.astype("u4").ravel(), "SCALAR"), "material": 0}
    images = []

    def image(im, q=92):
        data = _png(im, tex, q)
        g.b += b"\0" * (-len(g.b) % 4)
        g.j["bufferViews"].append({"buffer": 0, "byteOffset": len(g.b), "byteLength": len(data)})
        g.b += data
        images.append({"bufferView": len(g.j["bufferViews"]) - 1, "mimeType": "image/jpeg"})
        return {"index": len(images) - 1}
    pbr = {"baseColorTexture": image(mat.baseColorTexture), "roughnessFactor": 1.0, "metallicFactor": 1.0}
    if mat.metallicRoughnessTexture is not None:
        pbr["metallicRoughnessTexture"] = image(matte(mat.metallicRoughnessTexture))
    else:
        pbr["metallicFactor"] = 0.0
    M = {"name": "postava", "pbrMetallicRoughness": pbr, "doubleSided": True}
    if mat.normalTexture is not None:
        M["normalTexture"] = image(mat.normalTexture, 95)
    M2 = []
    if weapons:                                              # zbraně mají barvy ve vrcholech a materiál hry
        at, faces, base = {k: [] for k in ("v", "n", "uv", "uv2", "c", "j")}, [], 0
        for x, d in weapons.items():
            for k in ("n", "uv", "uv2", "c"):
                at[k].append(d[k])
            at["v"].append(d["v"] + b.head[x])
            at["j"].append(np.tile([b.bones.index(x), 0, 0, 0], (len(d["v"]), 1)))
            faces.append(d["f"] + base)
            base += len(d["v"])
        at = {k: np.vstack(q) for k, q in at.items()}
        M2 = [{"name": "Zbran", "primitives": [{"attributes": {
            "POSITION": g.acc(at["v"].astype("f4"), "VEC3", True), "NORMAL": g.acc(at["n"].astype("f4"), "VEC3"), "TEXCOORD_0": g.acc(at["uv"].astype("f4"), "VEC2"),
            "TEXCOORD_1": g.acc(at["uv2"].astype("f4"), "VEC2"), "COLOR_0": g.acc(at["c"].astype("f4"), "VEC4"), "JOINTS_0": g.acc(at["j"].astype("u2"), "VEC4"),
            "WEIGHTS_0": g.acc(np.tile([1, 0, 0, 0], (base, 1)).astype("f4"), "VEC4")}, "indices": g.acc(np.vstack(faces).astype("u4").ravel(), "SCALAR"), "material": 1}]}]
    if glow:
        c = np.asarray(mat.baseColorTexture.convert("RGB"), dtype=np.float32) / 255
        M["emissiveTexture"] = image(Image.fromarray((np.clip(glow(c), 0, 1) * 255).astype("u1")))
        M["emissiveFactor"] = [1, 1, 1]
    nodes = [{"name": x, "translation": (b.head[x] - (b.head[b.parent[x]] if b.parent[x] else 0)).tolist()} for x in b.bones]
    for i, x in enumerate(b.bones):
        if b.parent[x]:
            nodes[b.bones.index(b.parent[x])].setdefault("children", []).append(i)
    ib = np.tile(np.eye(4), (len(b.bones), 1, 1))
    for i, x in enumerate(b.bones):
        ib[i, 3, :3] = -b.head[x]
    k = len(b.bones)
    nodes.append({"name": "Telo", "mesh": 0, "skin": 0})
    if M2:
        nodes.append({"name": "Zbran", "mesh": 1, "skin": 0})
    g.j.update(nodes=nodes, meshes=[{"primitives": [prim], "name": "Telo"}] + M2, materials=[M] + [{"name": "postava"}] * len(M2), images=images, textures=[{"source": i} for i in range(len(images))],
               skins=[{"joints": list(range(k)), "skeleton": 0, "inverseBindMatrices": g.acc(ib.astype("f4").reshape(-1, 16), "MAT4")}],
               scenes=[{"nodes": [0, k] + [k + 1] * len(M2)}], scene=0, animations=[])
    for name, (t, rot, hip) in clips.items():
        ti = g.acc(t.astype("f4"), "SCALAR", True)
        a = {"name": name, "samplers": [], "channels": []}
        for x, r in list(rot.items()) + [("pelvis", None)]:
            a["channels"].append({"sampler": len(a["samplers"]), "target": {"node": b.bones.index(x), "path": "translation" if r is None else "rotation"}})
            a["samplers"].append({"input": ti, "output": g.acc((hip + b.head["pelvis"]).astype("f4"), "VEC3") if r is None else g.acc(r.astype("f4"), "VEC4")})
        g.j["animations"].append(a)
    g.write(path)
    print(path, len(v), "vrcholů", len(f), "trojúhelníků,", len(g.b) // 1024, "kB")


def matte(im, low=0.62, metal=0.5):
    """Kámen a kůra se nemají lesknout jako plech."""
    a = np.array(im.convert("RGB"))
    a[..., 1] = np.maximum(a[..., 1], int(low * 255))
    a[..., 2] = (a[..., 2] * metal).astype("u1")
    return Image.fromarray(a)


def show(path, out, height=2.0, spin=0.0, b=None, wide=1.1, shift=0.0):
    """Zepředu a z boku s mřížkou po desetině výšky, pro zadání kloubů."""
    from PIL import ImageDraw
    v, f, uv, mat = load(path, height, spin)
    v[:, 0] -= shift
    tx = np.asarray(mat.baseColorTexture.convert("RGB"))
    h, w = tx.shape[:2]
    S = 900
    k = S / (height * wide)
    pic = Image.new("RGB", (S * 2, S), (40, 40, 46))
    rng = np.random.default_rng(0)
    tri = v[f]
    area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
    pick = rng.choice(len(f), 3000000, p=area / area.sum())
    r = np.sort(rng.random((len(pick), 2)), 1)
    bc = np.stack([r[:, 0], r[:, 1] - r[:, 0], 1 - r[:, 1]], 1)[..., None]
    p = (tri[pick] * bc).sum(1)
    t = (uv[f][pick] * bc).sum(1)
    c = tx[np.clip(((1 - t[:, 1]) * h).astype(int), 0, h - 1), np.clip((t[:, 0] * w).astype(int), 0, w - 1)]
    for i, (x, z) in enumerate([(p[:, 0], p[:, 2]), (-p[:, 2], p[:, 0])]):
        a = np.array(pic.crop((i * S, 0, i * S + S, S)))
        o = np.argsort(z)
        X, Y = np.clip((x * k + S / 2).astype(int), 0, S - 1)[o], np.clip((S - 30 - p[:, 1] * k).astype(int), 0, S - 1)[o]
        a[Y, X] = c[o]
        pic.paste(Image.fromarray(a), (i * S, 0))
        d = ImageDraw.Draw(pic)
        for j in range(-10, 21):
            q = j * height / 20
            d.line([(i * S, S - 30 - 2 * q * k), (i * S + S, S - 30 - 2 * q * k)], fill=(90, 140, 90) if j % 5 else (230, 230, 90))
            d.line([(i * S + S / 2 + q * k, 0), (i * S + S / 2 + q * k, S)], fill=(90, 90, 150) if j % 5 else (230, 230, 90))
        if b:
            for n in b.bones[1:]:
                e = lambda q: (i * S + S / 2 + (q[0] if i == 0 else -q[2]) * k, S - 30 - q[1] * k)
                d.line([e(b.head[n]), e(b.tail[n])], fill=(255, 0, 255), width=4)
                x, y = e(b.head[n])
                d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(0, 255, 255))
    pic.save(out)


def cape(v, W, b, top, bottom, back, tint=None, color=None, bones=4):
    """Plášť dostane vlastní kosti plast_0 až 3, hra s nimi vlní. Patří k němu všechno za rovinou z = back
    (dvojice: nahoře, dole), případně jen místa, kde color(barva) dá 1."""
    y = np.linspace(top, bottom, bones + 1)
    for i in range(bones):
        b._add("plast_%d" % i, "spine_03" if i == 0 else "plast_%d" % (i - 1), (0, y[i], np.interp(i, [0, bones], back) - 0.04))
    s = np.clip((top - v[:, 1]) / (top - bottom), 0, 1)
    edge = back[0] + (back[1] - back[0]) * s
    own = np.clip((edge - v[:, 2]) / 0.06 + 0.5, 0, 1) * np.clip((top - v[:, 1]) / 0.12, 0, 1)
    if color:
        own = own * np.clip(color(tint), 0, 1)
    at = np.clip(s * bones - 0.5, 0, bones - 1)
    C = np.maximum(0, 1 - np.abs(at[:, None] - np.arange(bones)))
    return np.hstack([W * (1 - own[:, None]), C * own[:, None]])


def skirt(v, W, b, top, bottom, follow=0.62, depth=0.0):
    """Dlouhá suknice nebo roucho: mezi nohama se netrhá, dolů jde s oběma stehny plynule, lýtka ji netahají."""
    y = np.clip((top - v[:, 1]) / (top - bottom), 0, 1)
    own = np.clip((top - v[:, 1]) / (0.12 * top), 0, 1) * np.clip((v[:, 1] - bottom) / 0.03 + 0.5, 0, 1)
    arms = W[:, [b.bones.index(x + s) for x in ("upperarm_", "lowerarm_", "hand_", "middle_01_") for s in "lr"]].sum(1)
    own = own * np.clip(1 - arms * 3, 0, 1)
    side = np.clip(v[:, 0] / (2.2 * abs(b.head["thigh_l"][0])) * 0.5 + 0.5, 0, 1)
    side = side * side * (3 - 2 * side)
    S = np.zeros_like(W)
    leg = follow * np.clip(y * 2.0, 0, 1)
    S[:, b.bones.index("thigh_l")], S[:, b.bones.index("thigh_r")] = leg * side, leg * (1 - side)
    S[:, b.bones.index("pelvis")] = 1 - leg
    return W * (1 - own[:, None]) + S * own[:, None]


# ---------- Jednotlivé postavy ----------

KLOUBY = {
    "lekron": {"pelvis": (0, 2.55, -0.1), "spine_01": (0, 2.95, -0.1), "spine_02": (0, 3.4, -0.15), "spine_03": (0, 3.85, -0.25), "neck_01": (0, 4.45, -0.1), "head": (0, 4.75, 0.05),
               "tail_head": (0, 5.4, 0.15), "clavicle": (0.2, 4.35, -0.2), "upperarm": (0.97, 4.15, -0.3), "lowerarm": (1.47, 3.2, -0.25), "hand": (1.75, 2.6, -0.1), "middle_01": (1.82, 2.1, 0.0),
               "tail_middle_01_l": (1.78, 1.7, 0.05), "tail_middle_01_r": (-1.78, 1.7, 0.05),
               "thigh": (0.55, 2.35, -0.3), "calf": (0.7, 1.35, -0.3), "foot": (0.76, 0.5, -0.4), "ball": (0.87, 0.18, 0.3), "tail_ball_l": (0.9, 0.12, 0.65), "tail_ball_r": (-0.9, 0.12, 0.65)},
    # zadáno při výšce 2, přepočte se
    "rosnar": {"pelvis": (0, 0.95, 0), "spine_01": (0, 1.07, 0), "spine_02": (0, 1.22, -0.02), "spine_03": (0, 1.38, -0.07), "neck_01": (0, 1.52, -0.05), "head": (0, 1.64, 0.05),
               "tail_head": (0, 1.9, 0.12), "clavicle": (0.06, 1.5, -0.05), "upperarm": (0.33, 1.42, -0.12), "lowerarm": (0.5, 1.19, -0.08), "hand": (0.64, 0.95, 0.0), "middle_01": (0.7, 0.79, 0.04),
               "tail_middle_01_l": (0.69, 0.68, 0.06), "tail_middle_01_r": (-0.69, 0.68, 0.06),
               "thigh": (0.2, 0.86, 0.0), "calf": (0.22, 0.51, 0.05), "foot": (0.235, 0.14, -0.06), "ball": (0.27, 0.04, 0.14), "tail_ball_l": (0.28, 0.03, 0.24), "tail_ball_r": (-0.28, 0.03, 0.24)}}
JAS = {"lekron": (1.25, 1.1), "rosnar": (1.7, 1.2)}
VYSKA = {"lekron": 5.6, "rosnar": 2.35}
PLAST = {}                                                  # kdo má plášť a kde visí, viz cape()
SUKNE = {}                                                  # roucha a dlouhé kabáty: odkud kam sahají, viz skirt()
POSUN = {}                                                  # o kolik posunout síť, aby osa těla byla v nule


def hero(who, height, x0, trunk, arm, leg, bright=(1.1, 1.1), robe=None, cloak=None, **extra):
    """Postava zadaná při výšce 2 podle obrázku z ukaz. trunk: šest kloubů (y, z) od pánve k hlavě a temeno.
    arm: klíční kost, rameno, loket, zápěstí, klouby prstů, špičky. leg: kyčel, koleno, kotník, bříško, špička. x0: osa těla."""
    k = height / 2.0
    d = {n: (0, y, z) for n, (y, z) in zip(["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "tail_head"], trunk)}
    d.update(zip(["clavicle", "upperarm", "lowerarm", "hand", "middle_01"], arm))
    d.update(zip(["thigh", "calf", "foot", "ball"], leg))
    for n, p in (("middle_01", arm[5]), ("ball", leg[4])):
        d["tail_%s_l" % n], d["tail_%s_r" % n] = p, (-p[0], p[1], p[2])
    d.update(extra)
    KLOUBY[who] = {n: tuple(q * k for q in p) for n, p in d.items()}
    VYSKA[who], POSUN[who], JAS[who] = height, x0 * k, bright
    if robe:
        SUKNE[who] = {"top": robe[0] * k, "bottom": robe[1] * k, **({"follow": robe[2]} if len(robe) > 2 else {})}
    if cloak:
        PLAST[who] = {n: (p if callable(p) else tuple(q * k for q in p) if isinstance(p, tuple) else p * k) for n, p in cloak.items()}


KLOUBY["rosnar"] = {k: tuple(x * VYSKA["rosnar"] / 2.0 for x in v) for k, v in KLOUBY["rosnar"].items()}
hero("bastin", 2.15, 0.115, [(1.0, .04), (1.12, .04), (1.27, .03), (1.42, .02), (1.66, .02), (1.75, .05), (2.0, .06)],
     [(.05, 1.6, .02), (.27, 1.56, .0), (.375, 1.27, .0), (.435, 1.04, .11), (.45, .93, .15), (.44, .86, .16)],
     [(.15, .93, .03), (.2, .53, .03), (.26, .12, -.03), (.28, .04, .14), (.29, .03, .23)], cloak={"top": 1.3, "bottom": .32, "back": (-.115, -.125), "color": lambda c: (c[:, 0] / (c[:, 1:].max(1) + .02) - 1.7) / .4})


def lava(c):
    """Žhavé praskliny a výheň: výrazně červená až oranžová místa textury."""
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    m = np.clip((r - 1.9 * np.maximum(g, b * 1.3) - 0.1) / 0.2, 0, 1)
    m = np.maximum(m, np.clip((r - 0.55) / 0.2, 0, 1) * (r > 2.2 * b) * (r > 1.25 * g))
    return m[..., None] * np.stack([0.35 + r, 0.06 + g * 1.1, b * 0.4], -1)


def brighter(im, k, sat=1.0):
    a = np.asarray(im.convert("RGB"), dtype=np.float32) / 255
    grey = a.mean(-1, keepdims=True)
    a = np.clip(grey + (a - grey) * sat, 0, 1)
    return Image.fromarray((np.clip(1 - np.exp(-a * k), 0, 1) * 255).astype("u1"))


def make(who, src, out, photo=None):
    import boj
    import pohyby
    v, f, uv, mat = load(src, VYSKA[who])
    tx = np.asarray(mat.baseColorTexture.convert("RGB"), dtype=np.float32) / 255
    tint = tx[np.clip(((1 - uv[:, 1]) * tx.shape[0]).astype(int), 0, tx.shape[0] - 1), np.clip((uv[:, 0] * tx.shape[1]).astype(int), 0, tx.shape[1] - 1)]
    if photo:
        import obraz
        mat.baseColorTexture = obraz.paint(v, f, uv, mat, photo, VYSKA[who])
    v[:, 0] -= POSUN.get(who, 0.0)
    b = Kostra(KLOUBY[who])
    W = weights(v, f, b)
    if who in SUKNE:
        W = skirt(v, W, b, **SUKNE[who])
    if who in PLAST:
        W = cape(v, W, b, tint=tint, **PLAST[who])
    weapons = None
    if hasattr(boj, who.replace("-", "_")):
        weapons = boj.arm(b, who)
        W = np.hstack([W, np.zeros((len(W), len(b.bones) - W.shape[1]))])
        clips = getattr(boj, who.replace("-", "_"))(b)
    else:
        clips = getattr(pohyby, who)(b)
    glow = lava if who == "lekron" else None
    if glow:
        c = np.asarray(mat.baseColorTexture.convert("RGB"), dtype=np.float32) / 255
        hot = glow(c)
    mat.baseColorTexture = brighter(mat.baseColorTexture, *JAS.get(who, (2.2, 1.15)))
    save(out, v, f, uv, mat, b, W, clips, glow=(lambda _c: hot) if glow else None, weapons=weapons)


if __name__ == "__main__":
    if sys.argv[1] == "ukaz":
        who = sys.argv[4] if len(sys.argv) > 4 else None
        show(sys.argv[2], sys.argv[3], VYSKA.get(who, 2.0), b=Kostra(KLOUBY[who]) if who else None, shift=POSUN.get(who, 0.0))
    else:
        make(*sys.argv[1:5])
