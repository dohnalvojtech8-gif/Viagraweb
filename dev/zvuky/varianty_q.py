"""Tři odlišné zvuky Rosnarova Q ze skutečných nahrávek (Freesound přes FSD50K, CC0), skoro bez úprav.
python3 varianty_q.py <snímky q2> <q2.json> <složka na zvuky> <výstup.mp4>   (nahrávky v ZDROJE)"""
import sys, os, glob, json, subprocess
from PIL import Image, ImageDraw, ImageFont
from zdroje import *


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


bic, sekera = spicka(394099, 0, 1), spicka(386224, 0, .3)
sip = spicka(249160, 10.38, .1)
VERZE = {
    1: ("BIČ", {
        "q_hod": vrstvy((rez(391952, 0, .27, -3, .03), 0, -4)),
        "q_chyt": vrstvy((rez(394099, bic - .004, .35, 0, .25), 0, 0), (rez(330247, .5, .85), .2, -9)),
        "q_skok": vrstvy((rez(367182, 0, .6, 2), 0, -2), (rez(386223, 0, .3, -4), .33, -5))}),
    2: ("DŘEVO", {
        "q_hod": vrstvy((rez(254871, 2.5, .3, -2, .04), 0, -3)),
        "q_chyt": vrstvy((rez(386224, sekera - .004, .45), 0, 0), (rez(159645, .7, .7, -3), .18, -14)),
        "q_skok": vrstvy((rez(144890, 1.06, .4), 0, 0), (rez(378292, 1.0, .5, -2), .1, -6), (rez(177045, .03, .4, -3), .33, -3))}),
    3: ("LUK A ŠÍP", {
        "q_hod": vrstvy((rez(394178, .03, .4), 0, 0)),
        "q_chyt": vrstvy((rez(249160, sip - .004, .3), 0, 0), (rez(330247, .5, .6, -4), .2, -11)),
        "q_skok": vrstvy((rez(330247, .75, .4, 3), 0, -3), (rez(394180, 0, .5, -4), .05, -2), (rez(249160, sip - .004, .25, -5), .33, -4))}),
}

if __name__ == "__main__":
    snimky, udalosti, ven, film = sys.argv[1:5]
    f = sorted(glob.glob(snimky + "/*.jpg"))
    kdy = {z.split("/")[1]: k for k, z, _ in json.load(open(udalosti))}
    klip = len(f) / 30
    zvuk = np.zeros(int(klip * 6 * R) + R)
    seznam = []
    pismo = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 90)
    male = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 34)
    for c, (nazev, casti) in VERZE.items():
        os.makedirs(f"{ven}/{c}", exist_ok=True)
        cisla = Image.new("RGBA", Image.open(f[0]).size)
        d = ImageDraw.Draw(cisla)
        d.text((50, 30), str(c), font=pismo, fill="white", stroke_width=5, stroke_fill="black")
        d.text((125, 78), nazev, font=male, fill="white", stroke_width=3, stroke_fill="black")
        for i, s in enumerate(f):
            im = Image.open(s).convert("RGB")
            im.paste(cisla, (0, 0), cisla)
            im.save(f"{ven}/{c}/{i:03}.jpg", quality=93)
        for z, x in casti.items():
            x = hlasite(x, {"q_hod": -15, "q_chyt": -8, "q_skok": -12}[z]) * .9
            sf.write(f"{ven}/{c}/{z}.wav", x.astype(np.float32), R)
            for opak in 0, 1:
                i = int((((c - 1) * 2 + opak) * klip + kdy[z] / 30) * R)
                zvuk[i:i + len(x)] += x
        seznam += [f"{ven}/{c}/{i:03}.jpg" for i in range(len(f))] * 2
    zvuk = zvuk[:int(klip * 6 * R)]
    sf.write(f"{ven}/mix.wav", (zvuk / np.abs(zvuk).max() * .9).astype(np.float32), R)
    open(f"{ven}/s.txt", "w").writelines(f"file '{os.path.abspath(s)}'\nduration {1 / 30:.6f}\n" for s in seznam)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-r", "30", "-i", f"{ven}/s.txt", "-i", f"{ven}/mix.wav", "-r", "30",
        "-c:v", "libx264", "-preset", "veryfast", "-crf", "22", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "256k", "-shortest", "-movflags", "+faststart", film], check=True)
