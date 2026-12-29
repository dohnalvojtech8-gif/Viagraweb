"""Kontrola kostry a pohybů bez hry: python3 nahled.py postava.glb obr.png klid,beh,uder,smrt [vyska]"""
import json
import struct
import sys
import io
import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation as R, Slerp

TYPES = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def main(path, out, names, height=2.3, wide=1.9, S=300, cols=6):
    raw = open(path, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    j, b = json.loads(raw[20:20 + n]), raw[28 + n:]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        k = WIDE[a["type"]]
        return np.frombuffer(b, TYPES[a["componentType"]], a["count"] * k, at).reshape(-1, k)
    p = j["meshes"][0]["primitives"][0]
    at = p["attributes"]
    v, uv, J, W = acc(at["POSITION"]), acc(at["TEXCOORD_0"]), acc(at["JOINTS_0"]), acc(at["WEIGHTS_0"])
    f = acc(p["indices"]).reshape(-1, 3)
    view = j["bufferViews"][j["images"][0]["bufferView"]]
    tx = np.asarray(Image.open(io.BytesIO(b[view.get("byteOffset", 0):][:view["byteLength"]])).convert("RGB"))
    nodes, joints = j["nodes"], j["skins"][0]["joints"]
    up = {c: i for i, x in enumerate(nodes) for c in x.get("children", [])}
    rest = np.array([x.get("translation", (0, 0, 0)) for x in nodes], float)
    bind = acc(j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4)[:, 3, :3]
    rng = np.random.default_rng(1)
    tri = v[f]
    area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
    pick = rng.choice(len(f), 260000, p=area / area.sum())
    r = np.sort(rng.random((len(pick), 2)), 1)
    bc = np.stack([r[:, 0], r[:, 1] - r[:, 0], 1 - r[:, 1]], 1)[..., None]
    t = (uv[f][pick] * bc).sum(1)
    h, w = tx.shape[:2]
    c = tx[(t[:, 1] % 1 * (h - 1)).astype(int), (t[:, 0] % 1 * (w - 1)).astype(int)]
    n = np.cross(tri[pick, 1] - tri[pick, 0], tri[pick, 2] - tri[pick, 0])
    arms = None
    if len(j["meshes"]) > 1:
        q = j["meshes"][1]["primitives"][0]["attributes"]
        af = acc(j["meshes"][1]["primitives"][0]["indices"]).reshape(-1, 3)
        ap = acc(q["POSITION"])[af]
        size = np.linalg.norm(np.cross(ap[:, 1] - ap[:, 0], ap[:, 2] - ap[:, 0]), axis=1)
        w3 = rng.choice(len(af), 30000, p=size / size.sum())
        r3 = np.sort(rng.random((len(w3), 2)), 1)
        b3 = np.stack([r3[:, 0], r3[:, 1] - r3[:, 0], 1 - r3[:, 1]], 1)[..., None]
        arms = (ap[w3] * b3).sum(1), acc(q["JOINTS_0"])[af[w3, 0], 0], (np.clip(acc(q["COLOR_0"])[af[w3, 0], :3], 0, 1) ** 0.45 * 255 + 40).clip(0, 255)
    sheet = Image.new("RGB", (S * 2 * cols // 2, S * len(names)), (40, 40, 46))
    k = S / (height * wide)
    for row, name in enumerate(names):
        a = next(x for x in j["animations"] if x["name"] == name)
        end = max(acc(s["input"]).max() for s in a["samplers"])
        for col in range(cols):
            q, move = {}, rest.copy()
            now = end * col / (cols - 1 if name in ("uder", "smrt", "zasah") else cols)
            for ch in a["channels"]:
                s = a["samplers"][ch["sampler"]]
                ti, val = acc(s["input"])[:, 0], acc(s["output"])
                if ch["target"]["path"] == "rotation":
                    q[ch["target"]["node"]] = Slerp(ti, R.from_quat(val))(min(now, ti[-1]))
                else:
                    move[ch["target"]["node"]] = [np.interp(now, ti, val[:, i]) for i in range(3)]
            G, P = {}, {}
            for i in joints:
                g, o = (G[up[i]], P[up[i]]) if i in up else (R.identity(), np.zeros(3))
                P[i], G[i] = o + g.apply(move[i]), g * q.get(i, R.identity())
            V = np.zeros((len(v), 3))
            for x in range(4):
                for i in np.unique(J[:, x]):
                    m = J[:, x] == i
                    V[m] += W[m, x:x + 1] * (G[joints[i]].apply(v[m] + bind[i]) + P[joints[i]])
            tr = V[f][pick]
            pt, nn = (tr * bc).sum(1), np.cross(tr[:, 1] - tr[:, 0], tr[:, 2] - tr[:, 0])
            nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
            lit = (0.45 + 0.75 * np.clip(nn @ np.array([0.5, 0.7, 0.45]), 0, 1))[:, None]
            col3 = c * lit * 1.5
            if arms is not None:
                av = np.zeros((len(arms[0]), 3))
                for i in np.unique(arms[1]):
                    m = arms[1] == i
                    av[m] = G[joints[i]].apply(arms[0][m] + bind[i]) + P[joints[i]]
                pt, col3 = np.vstack([pt, av]), np.vstack([col3, arms[2]])
            # pohled zepředu zboku
            sx, sz = pt[:, 0] * 0.55 - pt[:, 2] * 0.835, pt[:, 0] * 0.835 + pt[:, 2] * 0.55
            sy = pt[:, 1] * 0.95 - sz * 0.25
            o = np.argsort(sz * 0.95 + pt[:, 1] * 0.25)
            pic = np.full((S, S, 3), 46, "u1")
            X, Y = np.clip((sx * k + S / 2).astype(int), 0, S - 1)[o], np.clip((S * 0.75 - sy * k).astype(int), 0, S - 1)[o]
            pic[Y, X] = np.clip(col3, 0, 255).astype("u1")[o]
            sheet.paste(Image.fromarray(pic), (col * S, row * S))
    sheet.save(out)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3].split(","), *[float(x) for x in sys.argv[4:]])
