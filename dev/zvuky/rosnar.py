"""Zvuky Rosnara: dřevo, kořeny a napnutá lana. python3 rosnar.py <cílová složka>
Každý zvuk začíná rovnou úderem a dozní do ticha. Žádné ruchy na pozadí, žádný dlouhý dozvuk."""
import sys, os, numpy as np, soundfile as sf
from zdroje import *

Z = {}


def zvuk(f):
    Z[f.__name__] = f
    return f


def krok(i):
    return hotovo(sloz((0, bouchnuti(105, 52, .13, .4), 0), (0, drevo(150 + 14 * i, .1, i, .4), -9)), -3)


def rana(i):
    return hotovo(misto(sloz(
        (0, bouchnuti(190, 52, .26, 1.2), 0),
        (0, cista([209393, 209490, 210897][i], .2, 0, -4), -3),
        (0, drevo([210, 236, 188][i], .2, i), -5),
        (.018, drevo([520, 470, 560][i], .09, 7 + i), -11)), .2, .07), -1, 1.25)


def zasah(i):
    return hotovo(misto(sloz(
        (0, bouchnuti(150, 60, .2, .8), -1),
        (0, drevo([265, 300][i], .22, 11 + i), 0),
        (0, cista([256857, 183453][i], .18, i, -3), -4)), .18, .06), -2, 1.2)


for i in range(4):
    Z[f"krok{i + 1}"] = (lambda i=i: krok(i))
for i in range(3):
    Z[f"rana{i + 1}"] = (lambda i=i: rana(i))
for i in range(2):
    Z[f"zasah{i + 1}"] = (lambda i=i: zasah(i))


@zvuk
def svih():
    return hotovo(fuk(.13, 300, 800, 3), -9)


@zvuk
def q_hod():
    """Úponek vyletí z ruky."""
    return hotovo(sloz(
        (0, bouchnuti(150, 70, .14, .6), -2),
        (0, struna(95, 210, .3, .99, .35, 1), 0),
        (0, drevo(330, .1, 3), -6),
        (.0, fuk(.16, 350, 1300, 1), -9)), -2, 1.15)


@zvuk
def q_chyt():
    """Plácne o tělo a utáhne se."""
    return hotovo(misto(sloz(
        (0, bouchnuti(210, 50, .32, 1.4), 0),
        (0, cista(394099, .16, 0, -3), -2),
        (0, drevo(280, .16, 5), -5),
        (.07, struna(82, 150, .32, .992, .3, 2), -5),
        (.10, drevo(410, .08, 6), -10), (.17, drevo(520, .07, 7), -12)), .22, .08), -1, 1.3)


@zvuk
def q_skok():
    """Přitažení: napnuté lano povolí a Rosnar vystřelí."""
    return hotovo(sloz(
        (0, struna(170, 70, .34, .992, .4, 4), 0),
        (0, bouchnuti(130, 62, .18, .7), -3),
        (0, fuk(.24, 300, 900, 5), -10)), -2, 1.15)


@zvuk
def w_ostny():
    """Jeden těžký úder a tři ostny rychle za sebou."""
    v = [(0, bouchnuti(150, 38, .5, 1.6), 0), (0, cista(434430, .22, 0, -4), -9)]
    for i, (t, f) in enumerate([(0, 240), (.045, 300), (.085, 270), (.125, 350)]):
        v += [(t, drevo(f, .15, 30 + i, 1.4), -3 - i), (t, bouchnuti(260, 110, .07, .5), -7 - i)]
    return hotovo(misto(sloz(*v), .26, .08), -.5, 1.35)


@zvuk
def w_bodnuti():
    return hotovo(sloz((0, drevo(620, .07, 41, 1.4), 0), (0, bouchnuti(240, 120, .06, .5), -3)), -5)


@zvuk
def e_spojeni():
    """Kořen se mezi nimi napne jako struna."""
    return hotovo(misto(sloz(
        (0, bouchnuti(170, 58, .24, 1.0), -1),
        (0, drevo(250, .14, 51), -4),
        (0, struna(62, 124, .55, .996, .4, 6), 0),
        (.05, struna(93, 186, .5, .995, .3, 7), -6)), .24, .08), -1, 1.2)


@zvuk
def e_napeti():
    """Tři krátká zapraštění, každé výš."""
    return hotovo(sloz((0, drevo(260, .1, 61), -4), (.11, drevo(330, .1, 62), -2), (.2, drevo(420, .09, 63), 0)), -6)


@zvuk
def e_prasknuti():
    """Lano praskne: ostrá rána, švihnutí dolů, hluboký dopad."""
    return hotovo(misto(sloz(
        (0, cista(183453, .22, 0, -2), 0),
        (0, bouchnuti(240, 42, .5, 1.7), 0),
        (0, struna(260, 60, .4, .99, .8, 8), -4),
        (0, drevo(380, .14, 71, 1.6), -3),
        (.05, drevo(300, .1, 72), -9)), .28, .1), -.5, 1.4)


@zvuk
def r_zahrada():
    """Země se zvedne a květy zařvou."""
    ryk = cista(326743, 1.1, 0, -5, -26)
    v = [(0, bouchnuti(130, 29, 1.0, 1.8), 0), (.04, obal(pod(ryk, 3000), [(0, .3), (.1, 1), (.6, .7), (1.1, 0)]), -2)]
    for i, (t, f) in enumerate([(0, 170), (.07, 215), (.13, 190), (.2, 260)]):
        v.append((t, drevo(f, .2, 80 + i, 1.2), -4 - i))
    return hotovo(misto(sloz(*v), .3, .1), -.5, 1.35)


@zvuk
def r_kousnuti():
    """Čelisti sklapnou."""
    return hotovo(misto(sloz(
        (0, bouchnuti(200, 46, .3, 1.5), 0),
        (0, drevo(190, .16, 91, 1.6), -2), (.028, drevo(330, .1, 92, 1.6), -3),
        (0, cista(249811, .16, 0, -4), -4)), .22, .08), -.5, 1.35)


if __name__ == "__main__":
    cil = sys.argv[1]
    os.makedirs(cil, exist_ok=True)
    for n, f in Z.items():
        x = f()
        sf.write(f"{cil}/{n}.wav", x.astype(np.float32), R)
        e = np.abs(x)
        spicka = 1000 * np.argmax(e > .7 * e.max()) / R
        konec = 20 * np.log10(np.sqrt((x[-int(.03 * R):] ** 2).mean()) + 1e-9)
        print(n.ljust(12), f"{len(x) / R:.2f}s špička {spicka:5.1f} ms, konec {konec:4.0f} dB", "".join(str(int(9 * min(1, e[i:i + 882].max()))) for i in range(0, len(x), 882)))
