"""Epické syntetické efekty pro všechny hrdiny: údery, zásahy, kroky a zvuky kouzel.
Hluboké dunění, dopad a šum s dozvukem. Žádné zvonění ani tóny kovu. Vše spočítané v kódu.
Spuštění: python3 epicke_efekty.py (zapíše do assets/zvuky/<hrdina>/)."""
import os
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

R = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/zvuky")

# Živel: hloubka dunění, jas šumu a výška kroku
ZIVLY = {
    "oheň":    dict(boom=44, jas=2600, krok=120),
    "led":     dict(boom=58, jas=4200, krok=150),
    "voda":    dict(boom=50, jas=3000, krok=135),
    "příroda": dict(boom=38, jas=1600, krok=100),
    "temno":   dict(boom=32, jas=900,  krok=85),
    "kov":     dict(boom=52, jas=3800, krok=140),
}
HRDINOVE = {
    "dark-horn": "temno", "bastin": "oheň", "brenna": "kov", "dexa": "kov", "gromar": "příroda",
    "ishara": "voda", "kiril": "temno", "liora": "příroda", "murgan": "příroda", "naela": "voda",
    "nymera": "voda", "orsek": "voda", "ramona": "příroda", "rosnar": "příroda", "saimon": "kov",
    "taron": "kov", "vandal": "oheň",
}
# Rosnar má skutečné nahrávky (dev/zvuky/rosnar.py), proto ho generátor nepřepisuje.
HRDINOVE.pop("rosnar", None)


def obalka(n, utok, dozvuk, tvar=3.0):
    t = np.arange(n) / R
    return np.minimum(1.0, t / max(utok, 1e-4)) * np.exp(-tvar * t / dozvuk)


def normuj(x, sila=0.95):
    return x / (np.abs(x).max() + 1e-9) * sila


def sum_(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def filtr(x, typ, fr, rad=2):
    return sosfilt(butter(rad, fr, btype=typ, fs=R, output="sos"), x)


def sum_hluk(n, seed=0):
    return np.random.default_rng(seed).standard_normal(n)


def braam(n, f):
    """Hluboký pilovitý tón s pádem výšky, jako těžké dunění z filmu."""
    t = np.arange(n) / R
    f_t = f * (1 + 1.6 * np.exp(-t * 3.0))
    faze = 2 * np.pi * np.cumsum(f_t) / R
    pila = sum(np.sin(k * faze) / k for k in range(1, 9))
    return filtr(pila, "low", 420) * obalka(n, 0.01, n / R, 1.2)


def ran(boom, jas, dozvuk=0.9, seed=0):
    """Epický dopad: dunění, prasknutí šumu a dlouhý rozmazaný dozvuk. Bez zvonění."""
    n = int(R * dozvuk)
    t = np.arange(n) / R
    dunem = braam(n, boom)
    prask = filtr(sum_hluk(n, seed), "high", jas) * obalka(n, 0.001, 0.12, 1.0) * 0.7
    dozvuk_sum = filtr(sum_hluk(n, seed + 1), "low", 800) * obalka(n, 0.02, dozvuk, 2.0) * 0.25
    return normuj(sum_(dunem, prask, dozvuk_sum))


def zasah(boom, jas):
    """Těžký náraz do těla: krátký tupý úder a šum, žádný dlouhý ocas."""
    n = int(R * 0.4)
    t = np.arange(n) / R
    thud = np.sin(2 * np.pi * (boom * 1.4 * np.exp(-t * 12)) * t) * obalka(n, 0.001, 0.28, 4.0)
    snap = filtr(sum_hluk(n, 3), "band", [jas * 0.6, 6000]) * obalka(n, 0.001, 0.06, 2.0)
    return normuj(sum_(thud, snap * 0.6), 0.9)


def krok(boom, jas, seed):
    """Těžký krok: krátké dunění a drť kamene."""
    n = int(R * 0.28)
    t = np.arange(n) / R
    body = np.sin(2 * np.pi * (boom * 2.0 * np.exp(-t * 16)) * t) * obalka(n, 0.001, 0.18, 4.0)
    drt = filtr(sum_hluk(n, seed), "band", [jas * 0.3, jas * 1.1]) * obalka(n, 0.001, 0.09, 3.0)
    return normuj(sum_(body, drt * 0.7), 0.8)


def kouzlo(boom, jas, dozvuk=1.4, seed=0):
    """Kouzlo: vzestupný vítr a rostoucí tlak, pak dopad a dunění na konci."""
    n = int(R * dozvuk)
    t = np.arange(n) / R
    vitr = filtr(sum_hluk(n, seed), "high", jas * 0.4) * np.minimum(1, (t / dozvuk) ** 2) * 0.35
    tlak = braam(n, boom * 0.7) * np.minimum(1, (t / dozvuk) ** 3) * 0.6
    z = int(n * 0.72)
    dopad = np.zeros(n)
    dopad[z:] = ran(boom, jas, (n - z) / R, seed + 5)[:n - z]
    return normuj(sum_(vitr, tlak, dopad), 0.95)


def uloz(hrdina, jmeno, x):
    slozka = os.path.join(OUT, hrdina)
    os.makedirs(slozka, exist_ok=True)
    sf.write(os.path.join(slozka, jmeno + ".wav"), x.astype(np.float32), R, subtype="PCM_16")


def main():
    for hrdina, zivel in HRDINOVE.items():
        z = ZIVLY[zivel]
        for i in range(3):
            uloz(hrdina, f"rana{i + 1}", ran(z["boom"] * (1 + 0.06 * i), z["jas"], 0.7 + 0.1 * i, seed=10 + i))
        for i in range(2):
            uloz(hrdina, f"zasah{i + 1}", zasah(z["boom"] * (1 + 0.1 * i), z["jas"]))
        for i in range(4):
            uloz(hrdina, f"krok{i + 1}", krok(z["krok"] * (0.92 + 0.05 * i), z["jas"], 100 + i))
        for slot, k, dozv in [("q", 1.0, 1.2), ("w", 0.85, 1.3), ("e", 1.15, 1.4), ("r", 0.7, 2.0)]:
            uloz(hrdina, f"kouzlo_{slot}", kouzlo(z["boom"] * k, z["jas"], dozv, seed=200))
    print("Hotovo:", len(HRDINOVE), "hrdinů")


if __name__ == "__main__":
    main()
