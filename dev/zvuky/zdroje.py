"""Nástroje na skládání zvuků ze skutečných nahrávek (Freesound přes FSD50K, jen CC0)."""
import os, numpy as np, soundfile as sf
from scipy.signal import resample_poly, butter, sosfilt, fftconvolve
from fractions import Fraction

R = 44100
KDE = os.environ.get("ZDROJE", "/tmp/zv/k")
_pamet = {}


def nahravka(cislo):
    """Celá nahrávka mono, 44,1 kHz, špička 1."""
    if cislo not in _pamet:
        x, r = sf.read(f"{KDE}/{cislo}.wav", always_2d=True)
        x = x.mean(1)
        if r != R:
            f = Fraction(R, r)
            x = resample_poly(x, f.numerator, f.denominator)
        x = x - x.mean()
        _pamet[cislo] = x / (np.abs(x).max() + 1e-9)
    return _pamet[cislo]


def _obalka(x, n=441):
    m = len(x) // n
    return np.sqrt((x[:m * n].reshape(m, n) ** 2).mean(1) + 1e-12)


def udery(x, odstup=0.12, prah=0.18):
    """Začátky výrazných ran v nahrávce, od nejsilnější."""
    e = _obalka(x)
    out = []
    for i in np.argsort(-e):
        if e[i] < e.max() * prah:
            break
        if all(abs(i - j) > odstup * 100 for j in out):
            out.append(int(i))
    zac = []
    for i in out:
        j = i
        while j > 0 and i - j < 8 and e[j - 1] < e[j] * 1.02 and e[j] > e[i] * 0.12:
            j -= 1
        zac.append(max(0, (j - 1) * 441))
    return zac


def kus(cislo, delka, poradi=0, od=None, odstup=0.15):
    """Výřez: poradi-tá nejsilnější rána, nebo přesný začátek od (vteřiny)."""
    x = nahravka(cislo)
    if od is None:
        u = udery(x, odstup)
        z = u[poradi % len(u)]
    else:
        z = int(od * R)
    y = x[z:z + int(delka * R)].copy()
    y /= np.abs(y).max() + 1e-9
    return konce(y, 0.003, min(0.35, len(y) / R * 0.4))


def konce(x, nabeh=0.005, dobeh=0.1):
    x = x.copy()
    a, b = min(len(x), int(nabeh * R)), min(len(x), int(dobeh * R))
    if a: x[:a] *= np.linspace(0, 1, a)
    if b: x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def vyska(x, pultony):
    """Posun výšky i délky, jako zpomalený pás."""
    k = 2 ** (pultony / 12)
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def pod(x, f, rad=2): return sosfilt(butter(rad, f, "low", fs=R, output="sos"), x)
def nad(x, f, rad=2): return sosfilt(butter(rad, f, "high", fs=R, output="sos"), x)


def drt(x, sila):
    return np.tanh(x * sila) / np.tanh(sila)


def dunivy(f0, f1, delka, tah=6.0):
    """Hluboký úder pod nahrávky, který je cítit v břiše."""
    t = np.arange(int(delka * R)) / R
    f = f1 + (f0 - f1) * np.exp(-t * 18)
    return np.sin(2 * np.pi * np.cumsum(f) / R) * np.exp(-t * tah)


def obal(x, body):
    """Hlasitost podle bodů (čas, síla)."""
    t = np.arange(len(x)) / R
    return x * np.interp(t, [b[0] for b in body], [b[1] for b in body])


def sloz(*vrstvy, delka=None):
    """Vrstvy (čas, zvuk, dB) do jednoho zvuku."""
    konec = max(int(t * R) + len(x) for t, x, _ in vrstvy)
    y = np.zeros(konec)
    for t, x, db in vrstvy:
        i = int(t * R)
        y[i:i + len(x)] += x * 10 ** (db / 20)
    return y if delka is None else konce(y[:int(delka * R)], 0, 0.2)


def prostor(x, delka=1.2, podil=0.18, tma=3500, seed=3):
    """Dozvuk otevřené krajiny."""
    g = np.random.default_rng(seed)
    n = int(delka * R)
    h = g.standard_normal(n) * np.exp(-np.arange(n) / R * 6.9 / delka)
    h[:int(0.012 * R)] = 0
    h = nad(pod(h, tma), 180)
    h /= np.sqrt((h ** 2).sum())
    mokry = fftconvolve(x, h)
    return np.concatenate([x, np.zeros(n - 1)]) + mokry * podil * 1.6


def hotovo(x, spicka=-1.0, sila=1.0):
    x = nad(x, 32)
    x = x / (np.abs(x).max() + 1e-9)
    if sila > 1: x = drt(x, sila)
    e = np.where(np.abs(x) > 0.002)[0]
    x = x[:e[-1] + 1] if len(e) else x
    return konce(x / np.abs(x).max() * 10 ** (spicka / 20), 0.002, 0.03)
