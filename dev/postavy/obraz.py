"""Vrátí postavě z trellis.cpp detail z původního obrázku: najde kameru, ze které byl obrázek, promítne ho na model
a zbytek textury (záda, boky) barevně srovná podle něj. Bez toho jsou obličeje a látky rozmazané.
  python3 obraz.py model.glb obrazek.png nahled.png"""
import sys
import cv2
import numpy as np
from PIL import Image
from scipy.optimize import minimize
from scipy.ndimage import distance_transform_edt
from scipy.spatial import cKDTree
import prevod
from telo import unit

S = 1024


def turn(p, c):
    """Otočí model tak, jak na něj kouká kamera: c[4] kolem svislé osy, c[5] shora."""
    a, b = c[4], c[5]
    q = p @ np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
    m = np.array([0, 1.0, 0])
    return (q - m) @ np.array([[1, 0, 0], [0, np.cos(b), np.sin(b)], [0, -np.sin(b), np.cos(b)]]) + m


def camera(p, c):
    """Bod modelu na obrazovku; c = měřítko, posun x, posun y, 1/vzdálenost kamery."""
    k = c[0] / (1 - p[:, 2] * c[3])
    return np.stack([c[1] + p[:, 0] * k, c[2] - (p[:, 1] - 1.0) * k], 1)


def sample(v, f, n, seed=0):
    rng = np.random.default_rng(seed)
    t = v[f]
    a = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1)
    i = rng.choice(len(f), n, p=a / a.sum())
    r = np.sort(rng.random((n, 2)), 1)
    b = np.stack([r[:, 0], r[:, 1] - r[:, 0], 1 - r[:, 1]], 1)[..., None]
    return i, b


def fit(p, mask, yaw=0.0):
    """Kamera, při které se obrys modelu kryje s obrysem na obrázku."""
    q = cv2.resize(mask.astype("u1") * 255, (256, 256), interpolation=cv2.INTER_AREA) > 127
    away, within = distance_transform_edt(~q), distance_transform_edt(q)
    ys, xs = np.nonzero(q)

    def cost(c):
        xy = camera(turn(p, c), c) / 4
        m = np.zeros((256, 256), bool)
        ij = np.clip(xy.astype(int), 0, 255)
        m[ij[:, 1], ij[:, 0]] = True
        m = cv2.morphologyEx(m.astype("u1"), cv2.MORPH_CLOSE, np.ones((3, 3))) > 0
        return (away * (m & ~q)).sum() + (within * (q & ~m)).sum() + 0.3 * (m ^ q).sum()
    h = (ys.max() - ys.min()) * 4
    best = None
    for far, az in ((0.05, yaw), (0.2, yaw), (0.2, yaw - 0.25), (0.2, yaw + 0.25)) if yaw else ((0.05, 0.0), (0.2, 0.0), (0.3, 0.0)):
        x0 = [h / 2.0, (xs.max() + xs.min()) * 2, (ys.max() + ys.min()) * 2, far, az, 0.0]
        r = minimize(cost, x0, method="Nelder-Mead", options={"initial_simplex": np.array([x0] + [np.add(x0, d) for d in ([12, 0, 0, 0, 0, 0], [0, 8, 0, 0, 0, 0], [0, 0, 8, 0, 0, 0], [0, 0, 0, 0.05, 0, 0], [0, 0, 0, 0, 0.06, 0], [0, 0, 0, 0, 0, 0.05])]), "maxiter": 420, "xatol": 0.02, "fatol": 0.5})
        if best is None or r.fun < best.fun:
            best = r
    print("kamera", np.round(best.x, 3), "nesoulad", round(best.fun))
    return best.x


def texels(uv, f, w, h):
    """Pro každý bod textury číslo trojúhelníku a poloha v něm."""
    face, bar = np.full((h, w), -1, np.int32), np.zeros((h, w, 3), np.float32)
    P = uv[f] * [w, -h] + [0, h] - 0.5
    lo, hi = np.floor(P.min(1)).astype(int), np.ceil(P.max(1)).astype(int)
    lo, hi = np.maximum(lo, 0), np.minimum(hi, [w - 1, h - 1])
    for i, (a, b, c) in enumerate(P):
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-9:
            continue
        x, y = np.arange(lo[i, 0], hi[i, 0] + 1), np.arange(lo[i, 1], hi[i, 1] + 1)[:, None]
        u = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / d
        t = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / d
        s = 1 - u - t
        ok = (u > -0.02) & (t > -0.02) & (s > -0.02)
        sl = np.s_[lo[i, 1]:hi[i, 1] + 1, lo[i, 0]:hi[i, 0] + 1]
        face[sl][ok] = i
        bar[sl][ok] = np.stack(np.broadcast_arrays(u, t, s), -1)[ok]
    return face, bar


def draw(xy, z, col, size=S):
    img, o = np.zeros((size, size, 3), np.uint8), np.argsort(z)
    ij = np.clip(xy.astype(int), 0, size - 1)[o]
    img[ij[:, 1], ij[:, 0]] = col[o]
    return img


def paint(v, f, uv, mat, photo, height, check=None, yaw=0.0, mirror=None, mirror_to=9.0):
    """Vrátí novou základní texturu."""
    v = v * (2.0 / height)
    src = Image.open(photo).convert("RGBA").resize((S, S), Image.LANCZOS)
    pic, mask = np.asarray(src)[..., :3].copy(), np.asarray(src)[..., 3] > 128
    old = np.asarray(mat.baseColorTexture.convert("RGB"))
    h, w = old.shape[:2]
    i, b = sample(v, f, 2500000)
    p, t = (v[f[i]] * b).sum(1), (uv[f[i]] * b).sum(1)
    col = old[np.clip(((1 - t[:, 1]) * h).astype(int), 0, h - 1), np.clip((t[:, 0] * w).astype(int), 0, w - 1)]
    c = fit(p[:60000], mask, yaw)
    p = turn(p, c)
    xy = camera(p, c)
    ij = np.clip(xy.astype(int), 0, S - 1)
    deep = np.full((S, S), -9.0, np.float32)
    np.maximum.at(deep, (ij[:, 1], ij[:, 0]), p[:, 2].astype("f4"))
    mine = draw(xy, p[:, 2], col)
    got = deep > -9
    # Drobné odchylky tvaru dorovná posun po obrázku.
    a, e = pic.copy(), mine.copy()
    a[~mask], e[~got] = 128, 128
    g = lambda x: cv2.createCLAHE(3.0, (8, 8)).apply(cv2.cvtColor(x, cv2.COLOR_RGB2GRAY))
    flow = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    flow.setVariationalRefinementAlpha(40.0)
    move = flow.calc(g(e), g(a), None)
    move = cv2.GaussianBlur(np.clip(move, -14, 14), (0, 0), 5)

    face, bar = texels(uv, f, w, h)
    at = np.argwhere(face >= 0)
    F, B = face[at[:, 0], at[:, 1]], bar[at[:, 0], at[:, 1]][..., None]
    P = (v[f[F]] * B).sum(1)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    N = np.zeros_like(v)
    for k in range(3):
        np.add.at(N, f[:, k], n)
    N = unit((unit(N)[f[F]] * B).sum(1))
    top = cv2.dilate(deep, np.ones((3, 3)))
    inside = distance_transform_edt(mask).astype("f4")

    def look(P, N, loose):
        """Barva z obrázku pro body P a jak moc se jí dá věřit."""
        P, N = turn(P, c), turn(N, [0, 0, 0, 0, c[4], c[5]]) - turn(np.zeros((1, 3)), [0, 0, 0, 0, c[4], c[5]])
        q = camera(P, c)
        qi = np.clip(q.astype(int), 0, S - 1)
        seen = P[:, 2] > top[qi[:, 1], qi[:, 0]] - loose
        flat = np.clip(((N * unit(np.array([0, 1.0, 1 / max(c[3], 1e-3)]) - P)).sum(1) - 0.2) / 0.5, 0, 1)
        at_ = (q + move[qi[:, 1], qi[:, 0]]).astype("f4")
        get = lambda im, x: cv2.remap(im, x[None, :, 0], x[None, :, 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)[0]
        cut = [at_[k:k + 30000] for k in range(0, len(at_), 30000)]                 # remap neumí delší řádek
        return np.vstack([get(pic, x) for x in cut]).astype("f4"), flat * seen * np.clip((np.concatenate([get(inside, x) for x in cut]) - 2) / 4, 0, 1)
    new, W = look(P, N, 0.035)
    if mirror is not None:                                   # zvířata: odvrácený bok dostane zrcadlově totéž
        m = np.array([-1, 1, 1])
        new2, W2 = look(P * m + [2 * mirror, 0, 0], N * m, 0.09)
        W2 = W2 * (1 - W) * np.clip((mirror_to - P[:, 2]) / 0.15, 0, 1)
        new = (new * W[:, None] + new2 * W2[:, None]) / np.maximum(W + W2, 1e-6)[:, None]
        W = W + W2
    mine_at = old[at[:, 0], at[:, 1]].astype("f4")

    # Neviděná místa: poměr barev podle nejbližších viděných míst podobné barvy.
    good = np.flatnonzero(W > 0.8)
    rng = np.random.default_rng(1)
    good = rng.choice(good, min(len(good), 60000), replace=False)
    key = lambda k: np.hstack([P[k] * 1.2, mine_at[k] / 255 * 2.4])
    near_at = rng.choice(len(P), min(len(P), 160000), replace=False)
    dist, idx = cKDTree(key(good)).query(key(near_at), k=160)
    ratio = (np.log((new[good] + 12) / (mine_at[good] + 12)))[idx].mean(1)
    back = cKDTree(key(near_at)).query(key(np.arange(len(P))), k=4, workers=2)[1]
    ratio = ratio[cKDTree(P[near_at]).query(P[near_at], k=30, workers=2)[1]].mean(1)              # bez flíčků
    ratio = ratio[back].mean(1)
    light = ratio.mean(1, keepdims=True)
    fix = np.exp(np.clip(light, -0.5, 0.7) + (ratio - light) * 0.7)                              # stín z obrázku na záda nepatří celý
    rest = (mine_at + 12) * fix - 12
    out = old.copy()
    W = W[:, None]
    full = np.clip(rest * (1 - W) + new * W, 0, 255).astype("u1")
    out[at[:, 0], at[:, 1]] = full
    # okraje ostrůvků textury se protáhnou ven
    hole = (face < 0).astype("u1")
    _, lab = cv2.distanceTransformWithLabels(hole, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    first = np.zeros(lab.max() + 1, np.int64)
    zero = np.flatnonzero(hole.ravel() == 0)
    first[lab.ravel()[zero]] = zero
    out = out.reshape(-1, 3)[first[lab.ravel()]].reshape(h, w, 3)
    print("z obrázku %.0f %% povrchu" % (100 * (W > 0.5).mean()))
    if check:
        c2 = out[np.clip(((1 - t[:, 1]) * h).astype(int), 0, h - 1), np.clip((t[:, 0] * w).astype(int), 0, w - 1)]
        r = [camera(p @ np.array([[np.cos(z), 0, -np.sin(z)], [0, 1, 0], [np.sin(z), 0, np.cos(z)]]), c) for z in (0, 0.8, np.pi)]
        d = [(p @ np.array([[np.cos(z), 0, -np.sin(z)], [0, 1, 0], [np.sin(z), 0, np.cos(z)]]))[:, 2] for z in (0, 0.8, np.pi)]
        size = 640                                           # menší obrázek, ať mezi body neprosvítá vnitřek
        dr = lambda q_, z_, c_: draw(q_ * size / S, z_, c_, size)
        pic = np.asarray(Image.fromarray(pic).resize((size, size), Image.LANCZOS))
        Image.fromarray(np.vstack([np.hstack([pic, dr(r[0], d[0], col), dr(r[2], d[2], col)]), np.hstack([dr(r[0], d[0], c2), dr(r[1], d[1], c2), dr(r[2], d[2], c2)])])).save(check)
    return Image.fromarray(out)


if __name__ == "__main__":
    v, f, uv, mat = prevod.load(sys.argv[1], 2.0)
    paint(v, f, uv, mat, sys.argv[2], 2.0, sys.argv[3], *[float(x) for x in sys.argv[4:]])
