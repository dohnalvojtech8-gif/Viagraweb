"""Z čisté řeči udělá hlas postavy. python3 hlasy.py <čistá řeč> <cíl> pro Rosnara,
python3 hlasy.py vsichni <pracovní složka> <assets/zvuky> [hrdinové...] pro ostatní; řeč dělá ZONOS3-Mini (Apache 2.0)."""
import sys, os, glob, json, subprocess, numpy as np, soundfile as sf, librosa
from scipy.ndimage import uniform_filter1d
from zdroje import *


HLOUBKA, DRSNOST = float(os.environ.get('HLOUBKA', 2)), float(os.environ.get('DRSNOST', .08))


def rosnar(x):
    """Stará ožilá rostlina: hlubší, s vrzáním dřeva v každé slabice."""
    x, _ = librosa.effects.trim(x, top_db=38, frame_length=1024, hop_length=256)
    x = x / np.abs(x).max()
    dolu = librosa.effects.time_stretch(vyska(x, -HLOUBKA), rate=2 ** (HLOUBKA / 14))        # hlubší i větší tělo, tempo skoro stejné
    n = len(dolu)
    ob = uniform_filter1d(np.abs(dolu), int(.02 * R)) ** .8
    ob /= ob.max()
    spodek = pod(librosa.effects.pitch_shift(dolu, sr=R, n_steps=-7), 700)[:n]
    drevo = np.resize(nad(vyska(kus(95264, 1.6, 1, odstup=.8), -5), 200), n)
    drevo = drevo / (np.std(drevo) * 6)
    # Drsnost: hlas se láme jako praskající kůra.
    t = np.arange(n) / R
    chrapot = 1 - DRSNOST * (.5 + .5 * np.sign(np.sin(2 * np.pi * 31 * t + 2.2 * np.sin(2 * np.pi * 3.1 * t))))
    y = dolu * uniform_filter1d(chrapot, 160) + spodek * .32 + drevo * ob * .09 + .5 * nad(dolu, 1800)
    y = drt(y / np.abs(y).max(), 1.25)
    y = y + .15 * pod(y, 200)
    y = prostor(konce(y, .005, .06), .7, .06, 3200)
    return hotovo(y, -1.5)


def _telo(x, dolu, tah=14.0):
    """Ořízne ticho a posune hlas o tolik půltónů, že se s ním trochu zvětší i tělo. Kladné číslo dolů."""
    x, _ = librosa.effects.trim(x, top_db=38, frame_length=1024, hop_length=256)
    x = x / np.abs(x).max()
    return librosa.effects.time_stretch(vyska(x, -dolu), rate=2 ** (dolu / tah)) if dolu else x


def _spodek(x, pultony, strop):
    return pod(librosa.effects.pitch_shift(x, sr=R, n_steps=pultony), strop)[:len(x)]


def _chrapot(n, f, sila):
    t = np.arange(n) / R
    return uniform_filter1d(1 - sila * (.5 + .5 * np.sign(np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * 2.7 * t)))), 160)


def _konec(y, delka, podil, tma):
    y = y / np.abs(y).max()
    return hotovo(prostor(konce(y, .005, .06), delka, podil, tma), -1.5)


def cisty(x):
    """Člověk bez kouzla: jen kousek prostoru."""
    y = _telo(x, 0)
    return _konec(y + .15 * nad(y, 2500), .5, .04, 4500)


def stary(x):
    """Starý hlas: malé zadrhávání, méně spodku."""
    y = _telo(x, .5)
    y = y * _chrapot(len(y), 23, .06)
    return _konec(nad(y, 130) + .25 * nad(y, 2200), .6, .05, 3800)


def stin(x):
    """Dark Horn: pod hlasem jde o oktávu níž druhý, tichý."""
    y = _telo(x, 1.5)
    return _konec(y + .3 * _spodek(y, -12, 900) + .3 * nad(y, 2200), 1.0, .09, 2600)


def obr(x):
    """Velký chlap v plechu: široký hrudník."""
    y = _telo(x, 2)
    y = drt(y / np.abs(y).max(), 1.2)
    return _konec(y + .3 * _spodek(y, -5, 500) + .25 * pod(y, 220) + .35 * nad(y, 2000), .6, .05, 3000)


def kamen(x):
    """Hora: nejhlubší, v slabikách drhne kámen."""
    y = _telo(x, 3)
    y = drt(y * _chrapot(len(y), 27, .12), 1.3)
    return _konec(y + .4 * _spodek(y, -7, 600) + .5 * nad(y, 1700), .9, .07, 2600)


def zar(x):
    """Výheň: v hlase praská."""
    y = _telo(x, .5)
    y = drt(y / np.abs(y).max(), 1.5)
    return _konec(y * _chrapot(len(y), 47, .05) + .3 * nad(y, 2500), .5, .05, 4200)


def voda(x):
    """Hlubina: hlas se zlehka vlní a za ním jde druhý, o kousek pozadu."""
    y = _telo(x, 0)
    t = np.arange(len(y))
    vlna = np.interp(t - 300 - 90 * np.sin(2 * np.pi * .9 * t / R), t, y, left=0)
    return _konec(y + .3 * pod(vlna, 3500), 1.1, .1, 3600)


def ozvena(x):
    """Rozbitý čas: slovo se jednou tiše vrátí."""
    y = _telo(x, 0)
    d = int(.19 * R)
    z = np.concatenate([y, np.zeros(2 * d)])
    z[d:d + len(y)] += .2 * pod(y, 2600)
    z[2 * d:2 * d + len(y)] += .07 * pod(y, 1600)
    return _konec(z, .8, .06, 4000)


def zvire(x):
    """Napůl zvíře: pod slovy tiché vrčení, jen když mluví."""
    y = _telo(x, 1.5)
    vrceni = pod(y, 900) * _chrapot(len(y), 36, .7)
    return _konec(drt(y / np.abs(y).max(), 1.25) + .3 * vrceni + .3 * nad(y, 2000), .6, .05, 3400)


def vsichni(prace, cil, jen=()):
    """Vybrané nahrávky z namluv.py upraví podle hlasky.json a uloží rovnou do hry jako OGG."""
    plan = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hlasky.json")))
    for kdo, h in plan.items():
        if kdo == "_" or (jen and kdo not in jen) or not os.path.exists(f"{prace}/{kdo}/vyber.json"):
            continue
        os.makedirs(f"{cil}/{kdo}/hlas", exist_ok=True)
        for klic, v in json.load(open(f"{prace}/{kdo}/vyber.json")).items():
            x, _ = librosa.load(v["soubor"], sr=R)
            y = globals()[h["uprava"]](x)
            wav = f"{prace}/{kdo}/{klic}.wav"
            sf.write(wav, y.astype(np.float32), R)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", f"{cil}/{kdo}/hlas/{klic}.ogg"], check=True)
        print(kdo, "hotovo")


if __name__ == "__main__" and sys.argv[1] == "vsichni":
    vsichni(sys.argv[2], sys.argv[3], sys.argv[4:])
elif __name__ == "__main__":
    os.makedirs(sys.argv[2], exist_ok=True)
    for f in sorted(glob.glob(sys.argv[1])):
        x, r = librosa.load(f, sr=R)
        y = rosnar(x)
        sf.write(f"{sys.argv[2]}/{os.path.basename(f)[2:]}", y.astype(np.float32), R)
        print(os.path.basename(f), round(len(y) / R, 2))
