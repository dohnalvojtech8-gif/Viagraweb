"""Obrázky pro efekty: kouř, jiskry, lístky, praskliny, proudění a kůra. Vše spočítané, bez cizích předloh."""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/efekty")


def noise(n, k, octaves=5, seed=0, gain=0.55):
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n] / n
    out, a, tot = np.zeros((n, n)), 1.0, 0
    for o in range(octaves):
        q = k * 2 ** o
        if q > n // 2:
            break
        out += a * map_coordinates(r.random((q, q)), [y * q, x * q], order=3, mode="grid-wrap")
        tot += a
        a *= gain
    return out / tot


def warp(img, dx, dy):
    y, x = np.mgrid[0:img.shape[0], 0:img.shape[1]].astype(float)
    return map_coordinates(img, [y + dy, x + dx], order=1, mode="grid-wrap")


def norm(a):
    return (a - a.min()) / (a.max() - a.min())


def save(name, *ch):
    Image.fromarray((np.clip(np.stack(ch, -1), 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/{name}.png")


def smoke(cell=192, grid=5):
    """Oblak z mnoha chomáčů, které se rozpínají a trhají: grid×grid snímků.
    RG = kam je povrch natočený, B = zastínění, A = hustota."""
    n = cell
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    r = np.random.default_rng(3)
    k = 46
    ang, far = r.uniform(0, 2 * np.pi, k), np.sqrt(r.uniform(0, 1, k))
    size, depth, turn = r.uniform(0.13, 0.27, k), r.uniform(-0.3, 0.3, k), r.uniform(-0.5, 0.5, k)
    big, fine = noise(n, 4, 5, 2) - 0.5, noise(n, 9, 4, 6) - 0.5
    sheet = np.zeros((n * grid, n * grid, 4))
    for i in range(grid * grid):
        t = i / (grid * grid - 1)
        grow = 0.36 + 0.4 * t ** 0.55
        X, Y = x + warp(big, 20 * t, -46 * t) * 0.32, y + warp(big, 60 + 40 * t, 30 * t) * 0.32
        h, dens = np.full((n, n), -1.0), np.zeros((n, n))
        for j in range(k):
            a = ang[j] + turn[j] * t
            cx, cy = np.cos(a) * far[j] * grow, np.sin(a) * far[j] * grow
            R = size[j] * (0.8 + 0.75 * t)
            d2 = ((X - cx) ** 2 + (Y - cy) ** 2) / R ** 2
            h = np.maximum(h, np.where(d2 < 1, np.sqrt(np.clip(1 - d2, 0, 1)) * R + depth[j] * (1 - far[j]) * 0.6, -1))
            dens += np.clip(1 - d2, 0, 1) ** 1.2
        tear = warp(fine, -30 * t, 25 * t) * 1.0 + big * 0.8
        d = np.clip((1 - np.exp(-dens * 2.4)) - (0.05 + 0.75 * t ** 1.6) * (0.42 + tear * 2.1), 0, 1)
        solid = gaussian_filter(np.where(h > -1, h, -0.15), 2.2) + fine * 0.05
        gy, gx = np.gradient(solid)
        nx, ny = -gx * 34, -gy * 34
        l = np.sqrt(nx ** 2 + ny ** 2 + 1)
        shade = np.clip(0.62 + (solid - gaussian_filter(solid, 11)) * 3.2, 0.12, 1)
        c = np.stack([nx / l * 0.5 + 0.5, ny / l * 0.5 + 0.5, shade, np.clip(gaussian_filter(d, 0.8) * np.clip((1 - np.hypot(x, y)) * 7, 0, 1), 0, 1)], -1)
        j, m = divmod(i, grid)
        sheet[j * n:(j + 1) * n, m * n:(m + 1) * n] = c
    save("dym", *[sheet[..., q] for q in range(4)])


def cracks(n=1024):
    """R = tenké praskliny, G = široká záře kolem nich, B = vyhozená hlína."""
    r = np.random.default_rng(8)
    img = np.zeros((n, n))

    def walk(px, py, a, w, l):
        while l > 0 and w > 0.5:
            a += r.normal(0, 0.17)
            a += 0.12 * np.sin(np.arctan2(py - n / 2, px - n / 2) - a)     # drží se směru od středu
            for _ in range(5):
                px += np.cos(a) * 1.6
                py += np.sin(a) * 1.6
                R = int(w) + 2
                ix, iy = int(px), int(py)
                if not (R < ix < n - R - 1 and R < iy < n - R - 1):
                    return
                yy, xx = np.mgrid[iy - R:iy + R + 1, ix - R:ix + R + 1]
                img[iy - R:iy + R + 1, ix - R:ix + R + 1] = np.maximum(img[iy - R:iy + R + 1, ix - R:ix + R + 1], np.clip(w + 0.5 - np.hypot(xx - px, yy - py), 0, 1))
            l -= 8
            w *= 0.985
            if r.random() < 0.05:
                walk(px, py, a + r.choice([-1, 1]) * r.uniform(0.5, 1.1), w * 0.7, l * 0.6)
    for i in range(13):
        a = 2 * np.pi * (i + r.uniform(-0.3, 0.3)) / 13
        walk(n / 2 + np.cos(a) * 60, n / 2 + np.sin(a) * 60, a, r.uniform(5, 9), r.uniform(330, 470))
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    rr = np.hypot(x, y)
    glow = norm(gaussian_filter(img, 10) + 0.6 * gaussian_filter(img, 28))
    dirt = np.clip(1.2 - rr * 1.25 + (noise(n, 14, 5, 5) - 0.5) * 1.6, 0, 1) * np.clip((1 - rr) * 5, 0, 1)
    save("praskliny", img, np.clip(glow * 1.4, 0, 1), dirt)


def flow(n=512):
    """R = proudící vlákna, G = mraky, B = zrna. Navazuje na sebe."""
    a = noise(n, 4, 5, 11)
    ridge = 1 - np.abs(noise(n, 5, 4, 12) - 0.5) * 9
    ridge = warp(np.clip(ridge, 0, 1), (a - 0.5) * 90, (noise(n, 4, 4, 13) - 0.5) * 90)
    save("proud", ridge, norm(a), norm(noise(n, 40, 3, 14)))


def bark(n=512):
    """Kůra podél svislé osy: RGB barva, zvlášť normála."""
    y, x = np.mgrid[0:n, 0:n] / n
    f = np.zeros((n, n))
    r = np.random.default_rng(21)
    for o, (kx, ky, a) in enumerate([(14, 2, 1.0), (28, 4, 0.55), (60, 10, 0.3), (120, 40, 0.16)]):
        g = r.random((ky, kx))
        wob = (noise(n, 3, 3, 30 + o) - 0.5) * 0.12
        f += a * (1 - np.abs(map_coordinates(g, [y * ky, (x + wob) * kx], order=3, mode="grid-wrap") - 0.5) * 2.2)
    f = norm(f) ** 1.5
    h = gaussian_filter(f, 0.8, mode="wrap")
    dx, dy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 7, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 7
    l = np.sqrt(dx ** 2 + dy ** 2 + 1)
    moss = np.clip((noise(n, 5, 5, 33) - 0.56) * 9, 0, 1)[..., None]
    c = np.array([0.075, 0.05, 0.035]) * (1 - f[..., None]) + np.array([0.46, 0.35, 0.25]) * f[..., None]
    c = c * (1 - moss * 0.75) + np.array([0.2, 0.29, 0.07]) * (0.35 + f[..., None]) * moss * 0.75
    save("kura", c[..., 0] ** 0.8, c[..., 1] ** 0.8, c[..., 2] ** 0.8, f)
    save("kura-n", -dx / l * 0.5 + 0.5, -dy / l * 0.5 + 0.5, 1 / l)


def sprites(n=128):
    """4×2 obrázky částic: záře, jiskra, hvězda, kroužek, lístek, okvětní lístek, tříska, hrouda."""
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    r = np.hypot(x, y)
    soft = np.clip(1 - r, 0, 1)
    one = np.ones_like(x)
    out = []
    add = lambda c, a: out.append(np.dstack([np.broadcast_to(np.asarray(q, float), (n, n)) if np.ndim(q) == 0 else q for q in c] + [np.clip(a, 0, 1)]))
    add((one, one, one), soft ** 2.4 + np.clip(1 - r * 3.5, 0, 1))
    add((one, one, one), np.clip(1 - np.abs(x) * (7 + 14 * np.abs(y)), 0, 1) * np.clip(1 - np.abs(y), 0, 1) ** 0.6)
    ang = np.arctan2(y, x)
    ray = sum(np.clip(np.cos((ang - a) * k), 0, 1) ** p for a, k, p in ((0.3, 4, 60), (1.1, 6, 90), (2.0, 5, 50)))
    add((one, one, one), np.clip(soft ** 1.5 * ray * 0.9 + soft ** 4 * 1.6, 0, 1))
    add((one, one, one), np.exp(-((r - 0.74) / 0.06) ** 2) + 0.35 * np.clip((r / 0.74) ** 5, 0, 1) * (r < 0.74))
    leaf = np.abs(x) < 0.42 * np.sin(np.clip((y + 0.92) / 1.84, 0, 1) * np.pi) ** 0.8 * (1 - 0.25 * y)
    vein = np.exp(-(x / 0.035) ** 2) + 0.6 * np.clip(np.cos((np.abs(x) * 5 + y * 9) * 3) - 0.8, 0, 1) * 5
    g = 0.65 + 0.35 * np.clip(x * 3, -1, 1)
    for col, vc in (((0.2, 0.33, 0.07), (0.45, 0.55, 0.2)), ((0.62, 0.03, 0.09), (0.95, 0.25, 0.35))):
        v = np.clip(vein, 0, 1) * 0.6
        add([(c * g * (1 - v) + q * v) for c, q in zip(col, vc)], gaussian_filter(leaf.astype(float), 0.8))
    chip = (np.abs(x + 0.1 * np.sin(y * 9)) < 0.2 * (1 - np.abs(y) ** 2.5)) & (np.abs(y) < 0.95)
    q = norm(noise(n, 12, 3, 40) + x * 0.5)
    add((0.2 + 0.38 * q, 0.13 + 0.28 * q, 0.08 + 0.18 * q), gaussian_filter(chip.astype(float), 0.8))
    lump = r < 0.62 + (noise(n, 4, 3, 41) - 0.5) * 0.9
    q = np.clip(norm(noise(n, 8, 4, 42)) * 0.6 + (-y - x) * 0.3 + 0.3, 0, 1)
    add((0.09 + 0.24 * q, 0.065 + 0.18 * q, 0.05 + 0.13 * q), gaussian_filter(lump.astype(float), 0.8))
    s = np.vstack([np.hstack(out[:4]), np.hstack(out[4:])])
    save("castice", *[s[..., c] for c in range(4)])


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    smoke()
    cracks()
    flow()
    bark()
    sprites()
