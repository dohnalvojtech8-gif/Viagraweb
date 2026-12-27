"""Zvuky Rosnara: dřevo, kořeny a hlína. python3 rosnar.py <cílová složka>"""
import sys, os, numpy as np, soundfile as sf
from zdroje import *

Z = {}
def zvuk(f):
    Z[f.__name__] = f
    return f

def praskot(n, delka, seed, hloubka=-4):
    """Hromada různých prasklých větví rozesetá v čase."""
    g = np.random.default_rng(seed)
    z = [(164472, .5), (144890, .5), (319230, .4), (319231, .4), (354102, .5), (183453, .6), (109359, .6), (378292, .6)]
    v = []
    for i in range(n):
        c, d = z[g.integers(len(z))]
        v.append((g.random() ** 1.6 * delka, vyska(kus(c, d, int(g.integers(3))), hloubka + g.uniform(-4, 3)), -g.uniform(0, 9)))
    return sloz(*v)

def vrzani(delka, hloubka, seed=0, od=None):
    """Napínané dřevo."""
    c, k = [(95264, 1), (164494, 0), (260219, 0), (95264, 0), (323556, 0)][seed % 5]
    x = pod(vyska(kus(c, min(delka * 1.2, 1.6), k, odstup=.8), hloubka), 2600)      # bez pískání, jen dřevo
    return konce(x[:int(delka * R)], .02, .15)

def krok(i):
    return hotovo(sloz(
        (0, vyska(kus(422854, .3, i), -3), 0),
        (0, vyska(kus(422745, .3, i), -2), -7),
        (.0, dunivy(95, 48, .22, 18), -5),
        (.02, pod(vyska(kus(164494, .25, i), -4), 1800), -12),
        (.03, vyska(kus(235754, .3), -2 + i), -16)), -3)
for i in range(4):
    Z[f"krok{i + 1}"] = (lambda i=i: krok(i))

def svih(i):
    return hotovo(prostor(sloz(
        (0, vyska(kus([402181, 402189, 60021][i], .45), -5), 0),
        (.02, vrzani(.3, -4, 1), -13)), .5, .08), -4)
for i in range(3):
    Z[f"svih{i + 1}"] = (lambda i=i: svih(i))

def rana(i):
    return hotovo(prostor(sloz(
        (0, vyska(kus([209393, 209490, 210897][i], .35), -4), 0),
        (0, vyska(kus([183453, 109359, 164472][i], .5), -5), -3),
        (0, dunivy(140, 46, .35, 12), -2),
        (.015, vyska(kus(422854, .3, i), -5), -8),
        (.03, praskot(3, .16, i), -10)), .7, .1), -1, 1.8)
for i in range(3):
    Z[f"rana{i + 1}"] = (lambda i=i: rana(i))

def zasah(i):
    """Rána do dřevěného těla."""
    return hotovo(prostor(sloz(
        (0, vyska(kus([256857, 183453][i], .4, i), -4), 0),
        (0, dunivy(120, 55, .28, 14), -3),
        (.01, praskot(4, .2, 20 + i, -2), -5),
        (.05, vyska(kus(411070, .4, i), -3), -14)), .6, .1), -2, 1.6)
for i in range(2):
    Z[f"zasah{i + 1}"] = (lambda i=i: zasah(i))

@zvuk
def q_hod():
    """Úponek vyletí: švih, plazení kořene, slizké odlepení."""
    plaz = obal(vyska(kus(378297, .7), -7), [(0, .2), (.08, 1), (.45, .5), (.7, 0)])
    return hotovo(prostor(sloz(
        (0, vyska(kus(425704, .5), -4), 0),
        (.0, vyska(kus(148972, .35), -4), -7),
        (.03, plaz, -5),
        (.03, praskot(5, .28, 5), -9),
        (0, dunivy(110, 50, .3, 12), -8)), .8, .12), -2, 1.4)

@zvuk
def q_chyt():
    """Úponek se omotá kolem těla: prásknutí biče a utažení."""
    return hotovo(prostor(sloz(
        (0, vyska(kus(394099, .5), -3), -1),
        (0, vyska(kus(361030, .5), -4), -4),
        (0, dunivy(150, 45, .45, 9), -1),
        (.03, praskot(6, .3, 8, -5), -5),
        (.12, vrzani(.8, -7, 0), -6),
        (.22, vrzani(.6, -5, 3), -9)), 1.0, .14), -1, 1.9)

@zvuk
def q_skok():
    """Přitáhne se k cíli."""
    return hotovo(prostor(sloz(
        (0, obal(vyska(kus(425701, 1.0), -2), [(0, .3), (.25, 1), (.5, .2), (.9, 0)]), 0),
        (0, vrzani(.35, 2, 1), -8),
        (.3, vyska(kus(422854, .35, 1), -5), -3),
        (.3, dunivy(130, 44, .4, 10), -1),
        (.31, praskot(5, .2, 31), -7)), .8, .12), -1.5, 1.6)

@zvuk
def w_ostny():
    """Hlína se roztrhne a vyletí ostny."""
    hlina = pod(vyska(kus(434430, 1.6), -5), 900)
    return hotovo(prostor(sloz(
        (0, hlina, -2),
        (0, dunivy(120, 36, .8, 5), 0),
        (0, praskot(18, .5, 11, -4), -3),
        (.02, vyska(kus(204110, .9, 0), -5), -9),
        (.03, vyska(kus(259559, .3, 0), -3), -10),
        (.10, vyska(kus(259559, .3, 1), -5), -12),
        (.35, vyska(kus(422854, .4, 2), -6), -12),
        (.3, vyska(kus(411070, 1.2, 1), -5), -15),
        (.4, vrzani(.9, -8, 0), -12)), 1.4, .16), -.5, 2.2)

@zvuk
def w_bodnuti():
    return hotovo(sloz((0, vyska(kus(411743, .35), -3), 0), (0, vyska(kus(361030, .3), 1), -6), (0, kus(319231, .3), -8)), -4)

@zvuk
def e_spojeni():
    """Kořen propojí dva soupeře: energie a napnutí."""
    e = pod(vyska(kus(413219, 1.1), -5), 5000)
    return hotovo(prostor(sloz(
        (0, e, -3),
        (0, vyska(kus(402189, .4), -6), -5),
        (.05, praskot(10, .4, 41, -3), -5),
        (.02, dunivy(100, 48, .5, 8), -3),
        (.15, vrzani(1.0, -9, 0), -5),
        (.25, vrzani(.8, -6, 2), -9)), 1.2, .15), -1, 1.7)

@zvuk
def e_napeti():
    """Praská, jak se od sebe vzdalují."""
    x = sloz((0, vrzani(.5, -6, 1), -6), (.18, vrzani(.5, -3, 3), -5), (.34, vrzani(.4, 0, 4), -4), (.1, praskot(8, .5, 51, 0), -9))
    return hotovo(obal(x, [(0, .25), (.6, 1), (2, 1)]), -5)

@zvuk
def e_prasknuti():
    """Pouto se přetrhne."""
    return hotovo(prostor(sloz(
        (0, vyska(kus(183453, .8), -4), 0),
        (0, vyska(kus(395423, .5), -4), -3),
        (0, dunivy(170, 40, .7, 6), 0),
        (0, vyska(kus(394099, .4), -2), -5),
        (0, pod(vyska(kus(413220, 1.6), -4), 4200), -6),
        (.03, praskot(14, .5, 61, -2), -4)), 1.6, .18), -.5, 2.4)

@zvuk
def r_zahrada():
    """Země duní, květy se derou ven a otevřou se s rykem."""
    ryk = pod(vyska(kus(326743, 2.6, 0, 0.0), -5), 3800)
    ryk2 = pod(vyska(kus(429124, 1.6, 0, 0.1), -9), 2600)
    zem = pod(vyska(kus(397952, 5, 0, .7), -4), 700)
    return hotovo(prostor(sloz(
        (0, obal(zem, [(0, .4), (.25, 1), (2.2, .55), (4.5, 0)]), -2),
        (0, dunivy(75, 30, 1.6, 2.2), -1),
        (0, praskot(30, .8, 71, -7), -4),
        (.05, vrzani(1.4, -11, 0), -6),
        (.22, obal(ryk, [(0, .2), (.12, 1), (.9, .7), (2.8, 0)]), 0),
        (.26, ryk2, -3),
        (.2, vyska(kus(365844, .8), -9), -8),
        (.15, vyska(kus(411070, 1.5, 0), -6), -14)), 2.2, .2), -.5, 2.2)

@zvuk
def r_kousnuti():
    """Čelisti květu sklapnou."""
    return hotovo(prostor(sloz(
        (0, vyska(kus(249811, .5), -6), 0),
        (0, vyska(kus(336627, .35), -8), -5),
        (0, vyska(kus(360942, .6), -6), -4),
        (0, dunivy(150, 40, .5, 8), 0),
        (.02, vyska(kus(328816, .7), -5), -7),
        (.05, pod(vyska(kus(410343, 1.2, 0), -6), 2600), -6)), 1.2, .15), -.5, 2.2)

@zvuk
def les():
    """Klid v kaňonu: vítr v listí."""
    n = int(8 * R)
    a = nahravka(432056); b = nahravka(405135); 
    f = lambda x: np.resize(x, n)
    return konce(f(pod(a, 900)) * .5 / (np.std(a) * 10) + f(nad(b, 500)) * .25 / (np.std(b) * 10), .5, .5)

if __name__ == "__main__":
    cil = sys.argv[1]
    os.makedirs(cil, exist_ok=True)
    for n, f in Z.items():
        x = f()
        sf.write(f"{cil}/{n}.wav", x.astype(np.float32), R)
        e = np.abs(x)
        print(n.ljust(12), f"{len(x) / R:.2f}s", "".join(str(int(9 * min(1, e[i:i + 2205].max()))) for i in range(0, min(len(x), R * 4), 2205)))
