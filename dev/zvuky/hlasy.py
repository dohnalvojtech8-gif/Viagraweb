"""Z čisté řeči udělá hlas postavy. python3 hlasy.py <čistá řeč> <cíl>; řeč dělá ZONOS3-Mini (Apache 2.0)."""
import sys, os, glob, numpy as np, soundfile as sf, librosa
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


if __name__ == "__main__":
    os.makedirs(sys.argv[2], exist_ok=True)
    for f in sorted(glob.glob(sys.argv[1])):
        x, r = librosa.load(f, sr=R)
        y = rosnar(x)
        sf.write(f"{sys.argv[2]}/{os.path.basename(f)[2:]}", y.astype(np.float32), R)
        print(os.path.basename(f), round(len(y) / R, 2))
