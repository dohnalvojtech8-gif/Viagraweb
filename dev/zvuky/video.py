"""Ozvučí záběry z dev/ukazka.gd: snímky + události = mp4. python3 video.py <snímky> <zvuky> <hlasy> <výstup>"""
import sys, glob, subprocess, numpy as np, soundfile as sf
from zdroje import *

SNIMKY, ZVUKY, HLASY, VEN = sys.argv[1:5]
# Záběr: počet snímků (30 za vteřinu) a události (snímek, zvuk, dB). Hlasy začínají hvězdičkou.
def kroky(od, do, prvni, db=-9):
    return [(f, f"krok{k % 4 + 1}", db) for k, f in enumerate(np.arange(prvni, do, 9.7)) if f >= od]

FILM = [
    ("beh2", 105, kroky(0, 105, 5, -8) + [(8, "*pohyb", 0)]),
    ("boj", 114, [(0, "svih1", -8), (6, "rana1", -3), (44, "svih2", -8), (51, "rana2", -3), (90, "svih3", -8), (97, "rana3", -3), (58, "*utok", 0)]),
    ("rana", 102, [(0, "svih2", -12), (4, "zasah1", -3), (41, "svih1", -12), (47, "zasah2", -3), (83, "svih2", -12), (89, "zasah1", -3)]),
    ("q2", 84, [(10, "*q", 0), (14, "q_hod", -3), (22, "q_chyt", -2), (50, "q_skok", -3)]),
    ("q", 84, [(14, "q_hod", -4), (22, "q_chyt", -3), (50, "q_skok", -4)]),
    ("w2", 90, [(4, "svih3", -14), (7, "w_ostny", -1), (8, "w_bodnuti", -7), (32, "*vyber", 0)]),
    ("w", 102, [(10, "w_ostny", -2), (11, "w_bodnuti", -8)]),
    ("e2", 90, [(8, "*e", 0), (10, "e_spojeni", -3), (34, "e_napeti", -7), (46, "e_prasknuti", -1)]),
    ("e", 108, [(13, "e_spojeni", -4), (39, "e_napeti", -8), (52, "e_prasknuti", -2)]),
    ("r2", 108, [(2, "*r", 1), (11, "r_zahrada", -1), (25, "r_kousnuti", -4), (29, "r_kousnuti", -6)]),
    ("r", 120, [(14, "r_zahrada", -2), (28, "r_kousnuti", -5), (32, "r_kousnuti", -7), (66, "*zabiti", 0)]),
]

def nacti(n):
    x, _ = sf.read(f"{HLASY}/{n[1:]}.wav" if n[0] == "*" else f"{ZVUKY}/{n}.wav")
    return x

celkem = sum(n for _, n, _ in FILM)
delka = int((celkem / 30 + .5) * R)
efekty, hlas = np.zeros(delka + 8 * R), np.zeros(delka + 8 * R)
seznam, start = [], 0
for jmeno, n, udalosti in FILM:
    f = sorted(glob.glob(f"{SNIMKY}/{jmeno}/*.jpg"))
    assert len(f) == n, (jmeno, len(f))
    seznam += f
    for kdy, z, db in udalosti:
        x = nacti(z)
        i = int((start + kdy) / 30 * R)
        (hlas if z[0] == "*" else efekty)[i:i + len(x)] += x * 10 ** (db / 20)
    start += n
vitr = np.resize(nacti("les"), len(efekty))
# Efekty se pod hlasem na chvíli ztiší, aby bylo rozumět.
from scipy.ndimage import uniform_filter1d
tise = 1 - .5 * np.clip(uniform_filter1d(np.abs(hlas), R // 6) * 14, 0, 1)
mix = (efekty * .6 * tise + hlas * .85 + vitr * .5)[:delka]
mix = np.tanh(mix * 1.15) * .89
mix = konce(mix, .3, .5)
sf.write("/tmp/mix.wav", mix.astype(np.float32), R)
open("/tmp/mix.txt", "w").writelines(f"file '{f}'\nduration {1 / 30:.6f}\n" for f in seznam)
subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-r", "30", "-i", "/tmp/mix.txt", "-i", "/tmp/mix.wav", "-r", "30",
    "-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-maxrate", "7M", "-bufsize", "14M", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-af", "loudnorm=I=-16:TP=-1.5:LRA=14", "-ar", "44100", "-shortest", "-movflags", "+faststart", VEN], check=True)
