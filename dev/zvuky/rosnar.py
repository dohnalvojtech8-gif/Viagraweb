"""Rosnarovy zvuky ze skutečných nahrávek (Freesound přes FSD50K, jen CC0), skoro bez úprav. python3 rosnar.py <cíl>
Q je Vojtěchova volba „bič“ ze tří verzí. Čísla jsou nahrávky na freesound.org/s/<číslo>."""
import sys, os
from zdroje import *

ven = sys.argv[1]
os.makedirs(ven, exist_ok=True)


def uloz(jmeno, cil, *v):
    """cil: hlasitost nejsilnějších 50 ms v dB"""
    sf.write(f"{ven}/{jmeno}.wav", (hlasite(vrstvy(*v), cil) * .9).astype(np.float32), R)


def rana(cislo, od, delka, vys=0.0, dobeh=.1, hledej=.25):
    """Střih začíná přesně v nejsilnějším úderu, který je do hledej vteřin od začátku od."""
    return rez(cislo, spicka(cislo, od, hledej) - .004, delka, vys, dobeh)


# Q: bič
uloz("q_hod", -15, (rez(391952, 0, .27, -3, .03), 0, -4))
uloz("q_chyt", -8, (rana(394099, 0, .35, 0, .25, 1), 0, 0), (rez(330247, .5, .85), .2, -9))
uloz("q_skok", -12, (rez(367182, 0, .6, 2), 0, -2), (rez(386223, 0, .3, -4), .33, -5))
# W: trny prorazí zem. Dunivá rána v hlíně, praskání větví, dopad listí. Bodnutí je nůž do melounu.
uloz("w_ostny", -8, (rana(386007, .55, .5, -3, .3), 0, 0), (rana(144890, 1.0, .35), 0, -3), (rez(378292, 1.0, .55, -2, .2), .06, -5), (rez(422751, .03, .45, 0, .2), .2, -10))
uloz("w_bodnuti", -13, (rana(411743, .2, .22, -1), 0, 0))
# E: dvě liány šlehnou, omotají se a napnou. Prasknutí je větev a bič naráz.
uloz("e_spojeni", -10, (rana(394099, 0, .25, 2, .15, 1), 0, -2), (rana(394099, 0, .25, -2, .15, 1), .11, 0), (rez(330247, .5, .85, -2), .24, -6))
uloz("e_prasknuti", -7, (rana(164472, 0, .45, -1, .2), 0, 0), (rana(394099, 0, .3, 0, .2, 1), 0, -5), (rez(144945, .3, .4, -3, .2), .07, -7))
# R: květy vyrazí ze země a zavrčí. Kousnutí je zakousnutí do jablka, o dost hlubší.
uloz("r_zahrada", -8, (rana(386007, 3.8, .6, -5, .35), 0, 0), (rana(378292, .4, 1.0, -4, .3), .02, -5), (rez(341178, .55, 1.0, -5, .5), .4, -9))
uloz("r_kousnuti", -8, (rana(250106, .6, .4, -5, .15, .4), 0, 0), (rana(382650, .15, .3, -4), 0, -4), (rana(403643, 0, .3, -3), .03, -7))
# Útok drápy: pěst do dlaně a suché prasknutí. Zásah do Rosnara: sekera do dřeva, je to strom.
for i, (od, vys, prask) in enumerate([(.5, 0, 403643), (3.3, -1.5, 403644), (4.8, 1, 403645)], 1):
    uloz(f"rana{i}", -9, (rana(413292, od, .25, vys - 2), 0, 0), (rana(prask, 0, .25, vys), .004, -8))
for i, (od, vys) in enumerate([(3.0, 0), (5.9, -2)], 1):
    uloz(f"zasah{i}", -11, (rana(386222, od, .3, vys), 0, 0))
# Kroky: běh po hlíně, trochu hlubší, protože je těžký.
for i, od in enumerate([.45, .87, 1.27, 1.68], 1):
    uloz(f"krok{i}", -9, (rana(278926, od, .24, -3, .1, .2), 0, 0))
