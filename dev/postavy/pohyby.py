"""Pohyby postav vybrané z nahrávek. Kořen nahrávek: proměnná MOCAP (github.com/una-dinosauria/cmu-mocap, složka data)."""
import os
from zaznamy import *

SRC = os.environ.get("MOCAP", "/tmp/cmu/bvh")
_z = {}


def z(name):
    if name not in _z:
        _z[name] = Zaznam(f"{SRC}/{name}.bvh")
    return _z[name]


def run(b, name, a, c, low, high, **kw):
    d, s, e = best_loop(z(name), a, c, low, high)
    print("smyčka", name, round(d, 2), round(s, 2), round(e, 2))
    return bake(b, z(name), cut(z(name), s, e, loop=True), **kw)


def rosnar(b):
    """Dravec z kořenů: shrbený, ruce od těla, útočí drápy."""
    out = {"klid": run(b, "137_41", 2.8, 9.0, 3.0, 5.0, hunch=0.3, wide=0.22, grip=0.35),
           "beh": run(b, "127_06", 0, 1.43, 0.55, 0.85, hunch=0.05, wide=0.16, grip=0.35)}
    for name, (f, s, e) in {"uder1": ("113_13", 1.5, 2.75), "uder2": ("120_02", 4.3, 5.35), "kouzlo": ("120_02", 5.62, 6.6), "velke": ("56_02", 20.6, 22.9), "smrt": ("90_18", 0.5, 2.3)}.items():
        out[name] = bake(b, z(f), cut(z(f), s, e, turn_to=z(f).heading(int((s if name != "uder1" else 2.05) * 120))), **({} if name == "smrt" else {"wide": 0.1, "grip": 0.35}))
    out["zasah"] = hit(b, out["klid"], length=1.0, power=2.6, freq=1.35, damp=3.6)
    out["navrat"] = out["klid"]
    return out


def slow(clip, k):
    return clip[0] * k, clip[1], clip[2]


def lekron(b):
    """Kamenný obr: těžký krok, údery oběma pěstmi do země."""
    far = {"hunch": 0.12, "wide": 0.3, "grip": 0.9}
    out = {"klid": slow(run(b, "137_41", 2.8, 9.0, 3.0, 5.0, **far), 1.2),
           "chuze": slow(run(b, "137_42", 1.0, 6.0, 0.9, 1.7, **far), 1.6)}
    for name, (f, s, e, k) in {"uder": ("120_02", 5.5, 6.75, 1.0), "smrt": ("90_16", 1.9, 4.6, 1.2)}.items():
        out[name] = slow(bake(b, z(f), cut(z(f), s, e, turn_to=z(f).heading(int(s * 120))), **({} if name == "smrt" else {"wide": 0.15, "grip": 1.1})), k)
    out["zasah"] = hit(b, out["klid"], length=0.9, power=1.7)
    return out
