"""Povrchy země: dlažba, lesní zem, hlína a skála. Barva + výška, normála + zastínění, vše navazuje."""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/povrchy")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(4)
yy, xx = np.mgrid[0:N, 0:N] / N


def noise(scale, octaves=5, seed=0, gain=0.55):
    r = np.random.default_rng(seed)
    out, a, tot = np.zeros((N, N)), 1.0, 0
    for o in range(octaves):
        k = scale * 2 ** o
        if k > N // 2:
            break
        g = r.random((k, k))
        out += a * map_coordinates(g, [yy * k, xx * k], order=3, mode="grid-wrap")
        tot += a
        a *= gain
    out /= tot
    return np.clip((out - out.mean()) / out.std() * 0.2 + 0.5, 0, 1)


def cells(k, jitter=0.75, seed=1, warp=0.0):
    r = np.random.default_rng(seed)
    pts = r.random((k, k, 2)) * jitter + (1 - jitter) / 2
    X = xx * k + (noise(8, 3, seed + 50) - 0.5) * warp
    Y = yy * k + (noise(8, 3, seed + 51) - 0.5) * warp
    ix, iy = np.floor(X).astype(int), np.floor(Y).astype(int)
    d1, d2, cid = np.full((N, N), 9.0), np.full((N, N), 9.0), np.zeros((N, N), int)
    for j in range(-2, 3):
        for i in range(-2, 3):
            gx, gy = ix + i, iy + j
            q = pts[gy % k, gx % k]
            d = np.hypot(gx + q[..., 0] - X, gy + q[..., 1] - Y)
            m = d < d1
            d2 = np.where(m, d1, np.minimum(d2, d))
            cid = np.where(m, (gy % k) * k + gx % k, cid)
            d1 = np.minimum(d1, d)
    return d2 - d1, cid


def mix(a, b, k):
    return a * (1 - k[..., None]) + b * k[..., None]


def save(name, col, h, strength, rough):
    h = np.clip(h, 0, 1)
    f = lambda a, s: gaussian_filter(a, s, mode="wrap")
    s = f(h, 0.7)
    dx = (np.roll(s, -1, 1) - np.roll(s, 1, 1)) * strength
    dy = (np.roll(s, -1, 0) - np.roll(s, 1, 0)) * strength
    n = np.stack([-dx, -dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    ao = np.clip(1 - (f(h, 9) - h) * 1.7 - (f(h, 3) - h) * 1.5, 0.25, 1.15)
    light = np.clip(1 + (n[..., 0] * -0.35 + n[..., 1] * -0.45), 0.6, 1.4)
    col = np.clip(col * (ao * light)[..., None], 0, 1)
    Image.fromarray((np.dstack([col, h]) * 255).astype("u1")).save(f"{OUT}/{name}.png")
    Image.fromarray((np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, np.clip(rough, 0, 1)]) * 255).astype("u1")).save(f"{OUT}/{name}-n.png")


# Dlažba: velké opotřebené kameny, praskliny, mech ve spárách
e, cid = cells(7, 0.8, 3, 0.7)
r = np.random.default_rng(9)
lvl, hue = r.random(49)[cid], r.random(49)[cid]
big, mid, fine = noise(5, 6, 1), noise(24, 5, 2), noise(110, 3, 3)
stone = np.clip((e - 0.05) / 0.16, 0, 1) ** 0.6
ce, _ = cells(11, 0.95, 21, 2.2)
crack = np.clip(1 - ce / 0.028, 0, 1) * (noise(4, 2, 77) > 0.52) * (stone > 0.8)
chips = np.clip((mid - 0.66) * 6, 0, 1)
h = stone * (0.62 + 0.22 * lvl + 0.16 * (mid - 0.5) + 0.05 * (fine - 0.5)) - crack * 0.22 - chips * 0.1 + 0.08
base = np.array([0.47, 0.475, 0.5]) * (0.72 + 0.5 * lvl[..., None])
base = mix(base, base * [1.12, 1.0, 0.86], hue)
base = base * (0.72 + 0.4 * big + 0.28 * (fine - 0.5))[..., None]
soil = np.array([0.17, 0.15, 0.13]) * (0.7 + 0.6 * fine)[..., None]
moss = np.array([0.2, 0.27, 0.1]) * (0.6 + 0.8 * fine)[..., None]
col = mix(soil, base, stone)
mk = np.clip((big - 0.47) * 7, 0, 1) * np.clip(1.15 - stone * 0.95 + (mid - 0.5) * 1.6, 0, 1)
col = mix(col, moss, mk * 0.85)
col = mix(col, col * 0.35, crack)
save("dlazba", col, h, 9, 0.95 - 0.35 * stone + 0.2 * mk)

# Lesní zem: trsy trávy, listí, hlína
b1, b2, f1 = noise(6, 6, 11), noise(40, 4, 12), noise(160, 2, 13)
blades = np.zeros((N, N))
tone = np.zeros((N, N))
for i in range(15000):
    x, y, a, L = r.random() * N, r.random() * N, r.normal(-1.57, 0.7), r.uniform(9, 26)
    t = np.linspace(0, 1, int(L * 1.4))
    px, py = (x + np.cos(a) * t * L + t * t * r.normal(0, 4)).astype(int) % N, (y + np.sin(a) * t * L).astype(int) % N
    z = 0.35 + 0.65 * i / 15000
    hh = z * (0.35 + 0.65 * t)
    for o in (0, 1):
        q = (px + o) % N
        up = hh > blades[py, q]
        blades[py[up], q[up]] = hh[up]
        tone[py[up], q[up]] = (0.45 + 0.75 * t[up]) * (0.75 + 0.5 * ((i * 7919) % 97) / 97)
grass = np.array([0.24, 0.36, 0.13]) * tone[..., None]
grass = mix(grass, grass * [1.35, 1.1, 0.7], np.clip((b1 - 0.5) * 3, 0, 1))
soil = np.array([0.21, 0.17, 0.125]) * (0.6 + 0.8 * b2)[..., None]
cover = np.clip((blades > 0.1) * np.clip((b1 - 0.28) * 5, 0, 1), 0, 1)
save("lesni-zem", mix(soil, grass, cover), 0.25 * b2 + 0.6 * blades * cover, 5, np.full((N, N), 0.92))

# Hlína s kamínky
e, cid = cells(26, 0.95, 31, 0.5)
pick = r.random(26 * 26)[cid]
sz = 0.1 + 0.35 * r.random(26 * 26)[cid]
peb = np.clip((e - sz) * 5, 0, 1) ** 0.5 * (pick > 0.72)
soil = np.array([0.34, 0.27, 0.2]) * (0.55 + 0.55 * noise(7, 6, 32) + 0.4 * (noise(60, 4, 33) - 0.5))[..., None]
pc = np.array([0.44, 0.42, 0.4]) * (0.6 + 0.7 * r.random(26 * 26)[cid])[..., None]
save("hlina", mix(soil, pc, np.clip(peb * 2, 0, 1)), 0.35 * noise(9, 6, 32) + 0.15 * noise(70, 3, 34) + 0.45 * peb, 8, 0.93 - 0.2 * peb)

# Skála
e, cid = cells(5, 0.95, 41, 1.6)
f, c2 = cells(13, 0.95, 42, 1.4)
lv = r.random(25)[cid] * 0.5 + r.random(169)[c2] * 0.25
h = 0.2 + lv + 0.25 * (noise(6, 7, 43, 0.65) - 0.5) - np.clip(1 - e / 0.05, 0, 1) * 0.25 - np.clip(1 - f / 0.04, 0, 1) * 0.1
col = np.array([0.42, 0.41, 0.43]) * (0.55 + 0.7 * h)[..., None]
save("skala", col, h, 10, np.full((N, N), 0.85))
