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


def cista(cislo, delka, poradi=0, vys=0.0, prah=-30.0):
    """Rána z nahrávky bez šumu: začne přesně úderem, šum se odečte a doznění spadne do úplného ticha."""
    from scipy.signal import stft, istft
    x = nahravka(cislo)
    _, _, S = stft(x, R, nperseg=1024, noverlap=768)
    M = np.abs(S)
    sum_ = np.percentile(M, 25, axis=1, keepdims=True) * 3.0
    mask = np.clip(1 - (sum_ / (M + 1e-9)) ** 2, 0, 1)
    k = np.ones((3, 3)) / 9
    mask = fftconvolve(np.pad(mask, 1, mode="edge"), k, "valid")
    y = istft(S * mask, R, nperseg=1024, noverlap=768)[1]
    u = udery(x, 0.15)
    z = u[poradi % len(u)]
    y = y[z:z + int((delka + 0.15) * R)]
    y = y / (np.abs(y).max() + 1e-9)
    if vys:
        y = vyska(y, vys)
    # začátek: první vzorek, který přesáhne pětinu špičky, dva milisekundy před ním střih
    i = max(0, int(np.argmax(np.abs(y) > 0.2)) - 88)
    y = y[i:i + int(delka * R)]
    e = np.maximum.accumulate(np.abs(y)[::-1])[::-1]                    # obálka shora, pustí jen ránu a její doznění
    e = np.convolve(e, np.ones(400) / 400, "same")
    y = y * np.clip((20 * np.log10(e + 1e-9) - prah) / 14, 0, 1) ** 1.5
    return konce(y / (np.abs(y).max() + 1e-9), 0.001, min(0.12, delka * 0.4))


def drevo(f, delka=0.22, seed=0, tvrdost=1.0):
    """Klepnutí do dřeva: pár tlumených tónů, žádný šum."""
    g = np.random.default_rng(seed)
    t = np.arange(int(delka * R)) / R
    y = np.zeros(len(t))
    for i, (k, a) in enumerate([(1, 1), (2.41, .62), (3.9, .4 * tvrdost), (5.6, .28 * tvrdost), (8.2, .16 * tvrdost), (11.3, .1 * tvrdost)]):
        y += a * np.sin(2 * np.pi * f * k * g.uniform(.96, 1.04) * t + g.uniform(0, .4)) * np.exp(-t * (16 + 13 * i) * (1 + .3 * g.random()))
    return konce(y / np.abs(y).max(), .0006, .04)


def struna(f0, f1, delka, tlum=.994, jas=.5, seed=0):
    """Napnuté lano nebo kořen, výška jede z f0 na f1."""
    n = int(delka * R)
    f = f0 * (f1 / f0) ** (np.arange(n) / n)
    p = int(R / f0)
    g = np.random.default_rng(seed)
    b = pod(g.uniform(-1, 1, p * 3), 900 + 5000 * jas)[-p:]
    z = np.zeros(int(n * max(f0, f1) / f0) + p + 2)
    z[:p] = b
    for i in range(p, len(z)):
        z[i] = tlum * .5 * (z[i - p] + z[i - p - 1 if i > p else 0])
    y = np.interp(np.cumsum(f / f0), np.arange(len(z)), z)
    return konce(y / (np.abs(y).max() + 1e-9), .001, delka * .4)


def bouchnuti(f0, f1, delka, sila=1.0):
    """Plný úder: hloubka s krátkým klepnutím na začátku, dozní do ticha."""
    t = np.arange(int(delka * R)) / R
    f = f1 + (f0 - f1) * np.exp(-t * 28)
    y = np.sin(2 * np.pi * np.cumsum(f) / R) * np.exp(-t * 4.6 / delka)
    y = np.tanh(y * (1 + sila)) / np.tanh(1 + sila)
    return konce(y, .0008, delka * .3)


def fuk(delka=.14, f0=350, f1=1100, seed=0):
    """Krátké švihnutí, úzké a tiché, ať nesyčí."""
    n = int(delka * R)
    t = np.linspace(0, 1, n)
    x = pod(nad(np.random.default_rng(seed).standard_normal(n + 2000), 200), 1400, 3)[2000:]
    nos = np.sin(2 * np.pi * np.cumsum(f0 + (f1 - f0) * t) / R)
    y = (x / np.abs(x).max() * .6 + nos * .25) * np.sin(np.pi * t ** 1.8) ** 2
    return y / np.abs(y).max()


def misto(x, delka=.28, podil=.1):
    """Pár odrazů místo šumivého dozvuku."""
    y = np.concatenate([x, np.zeros(int(delka * R))])
    for i, (d, a) in enumerate([(.031, .8), (.053, .6), (.079, .45), (.113, .3), (.171, .18)]):
        k = int(d * R)
        y[k:k + len(x)] += pod(x, 2600 - 350 * i) * a * podil * 2
    return y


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
    x = x[e[0]:e[-1] + 1] if len(e) else x                               # žádné ticho před zvukem
    return konce(x / np.abs(x).max() * 10 ** (spicka / 20), 0.002, 0.03)


# ---------- Skutečné nahrávky skoro bez úprav (tak to Vojtěch chce) ----------

def rez(cislo, od, delka, vys=0.0, dobeh=.08):
    """Kousek nahrávky, jak je. Nic než střih, výška a hladký konec."""
    od = max(0, od)
    y = nahravka(cislo)[int(od * R):int((od + delka) * R)].copy()
    y = konce(y / np.abs(y).max(), .002, dobeh)
    return vyska(y, vys) if vys else y


def vrstvy(*v):
    """(zvuk, začátek, hlasitost v dB)"""
    out = np.zeros(int(max(z + len(x) / R for x, z, _ in v) * R) + 1)
    for x, z, db in v:
        i = int(z * R)
        out[i:i + len(x)] += x * 10 ** (db / 20)
    return out


def hlasite(x, cil):
    """Vyrovná hlasitost podle nejsilnějších 50 ms, špičky měkce zaoblí."""
    e = np.sqrt(np.convolve(x ** 2, np.ones(2205) / 2205, "same").max())
    return np.tanh(x * 10 ** (cil / 20) / e)


def spicka(cislo, od, delka):
    x = nahravka(cislo)[int(od * R):int((od + delka) * R)]
    return od + np.argmax(np.abs(x)) / R
