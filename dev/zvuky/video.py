"""Ozvučí záběry z dev/ukazka.gd: snímky + události = mp4. python3 video.py <snímky> <zvuky> <hlasy> <výstup> [záběry]"""
import sys, glob, json, subprocess, numpy as np, soundfile as sf
from zdroje import *

SNIMKY, ZVUKY, HLASY, VEN = sys.argv[1:5]
# Efekty zapsala sama hra (<záběr>.json: snímek, zvuk, dB), takže sedí na snímek přesně. Ručně jsou jen hlášky.
HLASKY = {"beh2": [(8, "pohyb")], "boj": [(58, "utok")], "q2": [(6, "q")], "w2": [(40, "vyber")], "e2": [(4, "e")], "r2": [(2, "r")]}
if HLASY == "-":                       # jen efekty, bez hlasu
    HLASKY = {}
FILM = sys.argv[5].split(",") if len(sys.argv) > 5 else ["beh2", "boj", "rana", "q2", "w2", "e2", "r2"]


def nacti(cesta):
    x, r = sf.read(cesta + ".wav")
    assert r == R, cesta
    return x


efekty, hlas = np.zeros(120 * R), np.zeros(120 * R)
seznam, start = [], 0
for jmeno in FILM:
    f = sorted(glob.glob(f"{SNIMKY}/{jmeno}/*.jpg"))
    seznam += f
    for kdy, z, db in json.load(open(f"{SNIMKY}/{jmeno}.json")):
        if 0 <= kdy < len(f):
            x = nacti(f"{ZVUKY}/{z}")
            i = int((start + kdy) / 30 * R)
            efekty[i:i + len(x)] += x * 10 ** (db / 20)
    for kdy, z in HLASKY.get(jmeno, []):
        x = nacti(f"{HLASY}/{z}")
        i = int((start + kdy) / 30 * R)
        hlas[i:i + len(x)] += x
    start += len(f)
delka = int(start / 30 * R)
# Efekty se pod hlasem na chvíli ztiší, aby bylo rozumět.
from scipy.ndimage import uniform_filter1d
tise = 1 - .5 * np.clip(uniform_filter1d(np.abs(hlas), R // 6) * 14, 0, 1)
mix = (efekty * .75 * tise + hlas * .8)[:delka]
mix = np.tanh(mix * 1.5)
mix *= .92 / np.abs(mix).max()
mix = konce(mix, .3, .5)
sf.write("/tmp/mix.wav", mix.astype(np.float32), R)
open("/tmp/mix.txt", "w").writelines(f"file '{f}'\nduration {1 / 30:.6f}\n" for f in seznam)
subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-r", "30", "-i", "/tmp/mix.txt", "-i", "/tmp/mix.wav", "-r", "30",
    "-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-maxrate", "7M", "-bufsize", "14M", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "256k", "-shortest", "-movflags", "+faststart", VEN], check=True)
