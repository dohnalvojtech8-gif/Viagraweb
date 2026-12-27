"""Zbraně a boj hrdinů převedených z obrázků. Tělo se hýbe podle nahrávek skutečných lidí, zbraň drží pevně v dlani.
  python3 boj.py zbrane        jednou vyjme zbraně ze starých postav do zbrane/*.npz"""
import glob
import json
import os
import struct
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R
from telo import unit, turn, frames
from zaznamy import cut, bake, finish, chain, hit, world
from pohyby import z, run, slow

HERE = os.path.dirname(os.path.abspath(__file__))
WEAPON = ("zbran", "zbran_l", "kladivo", "cepel", "cepel_l", "sip", "perly")


# ---------- Zbraně ze starých postav ----------

def extract():
    os.makedirs(HERE + "/zbrane", exist_ok=True)
    for path in sorted(glob.glob(HERE + "/../../assets/postavy/*.glb")):
        raw = open(path, "rb").read()
        n = struct.unpack("<I", raw[12:16])[0]
        j, b = json.loads(raw[20:20 + n]), raw[28 + n:]
        p = j["meshes"][0]["primitives"][0]
        if "COLOR_0" not in p["attributes"]:
            continue

        def acc(i):
            a = j["accessors"][i]
            v = j["bufferViews"][a["bufferView"]]
            k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
            return np.frombuffer(b, {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]], a["count"] * k, v.get("byteOffset", 0)).reshape(-1, k)
        names = [j["nodes"][i]["name"] for i in j["skins"][0]["joints"]]
        bind = -acc(j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4)[:, 3, :3]
        at = {k: acc(i) for k, i in p["attributes"].items()}
        main = at["JOINTS_0"][np.arange(len(at["JOINTS_0"])), at["WEIGHTS_0"].argmax(1)]
        f = acc(p["indices"]).reshape(-1, 3)
        out = {}
        for x in WEAPON:
            if x not in names:
                continue
            i = names.index(x)
            keep = f[(main[f] == i).all(1)]
            if len(keep) == 0:
                continue
            use, new = np.unique(keep, return_inverse=True)
            pos = at["POSITION"][use] - bind[i]
            out.update({x + ":f": new.reshape(-1, 3), x + ":v": pos, x + ":n": at["NORMAL"][use], x + ":uv": at["TEXCOORD_0"][use], x + ":uv2": at["TEXCOORD_1"][use], x + ":c": at["COLOR_0"][use]})
        if out:
            who = os.path.basename(path)[:-4]
            np.savez_compressed(f"{HERE}/zbrane/{who}.npz", **out)
            print(who, {k[:-2]: len(v) for k, v in out.items() if k.endswith(":v")})


def pieces(who):
    path = f"{HERE}/zbrane/{who}.npz"
    if not os.path.exists(path):
        return {}
    d = np.load(path)
    return {x: {k: d[f"{x}:{k}"] for k in ("f", "v", "n", "uv", "uv2", "c")} for x in WEAPON if x + ":v" in d}


# ---------- Držení ----------

def palm(b, s):
    """Střed sevřené dlaně."""
    return b.head["hand_" + s] * 0.42 + b.head["middle_01_" + s] * 0.58


def arm(b, who):
    """Přidá kosti zbraní. Zbraň míří osou y k palci, z je ven z hřbetu ruky."""
    have = pieces(who)
    for s, x in (("r", "zbran"), ("l", "zbran_l")):
        b._add(x, "hand_" + s, palm(b, s))
        b.tail[x] = b.head[x] + [0, 0.1, 0]
    for x in ("kladivo", "cepel", "cepel_l", "sip", "perly"):
        if x in have:
            p = {"cepel_l": "zbran_l", "perly": "spine_03"}.get(x, "zbran")
            b._add(x, p, b.head[p])
            b.tail[x] = b.head[x] + [0, 0.1, 0]
    return have


def grip_axes(b, s):
    """V klidové poloze: osa rukojeti jde napříč dlaní k palci (dopředu), prsty ji obejmou."""
    fingers = unit(b.head["middle_01_" + s] - b.head["hand_" + s])
    thumb = np.array([0, 0, 1.0])
    thumb = unit(thumb - fingers * (thumb @ fingers))
    return thumb, fingers


def fist(b, G, s, k=1.25):
    """Prsty se sevřou kolem rukojeti."""
    thumb, fingers = grip_axes(b, s)
    q = 1.0 if s == "l" else -1.0
    G["middle_01_" + s] = G["hand_" + s] * R.from_rotvec(thumb * -k * q)


def hold(b, G, s, tilt=0.0, roll=0.0):
    """Zbraň v dlani: tilt ji sklopí ve směru prstů, roll otočí kolem její osy."""
    thumb, fingers = grip_axes(b, s)
    y = unit(thumb * np.cos(tilt) + fingers * np.sin(tilt))
    A = R.from_matrix(np.stack([np.cross(y, fingers), y, unit(np.cross(np.cross(y, fingers), y))], -1)) if abs(tilt) > 1e-6 else frames(y, fingers)
    G["zbran" if s == "r" else "zbran_l"] = G["hand_" + s] * A * R.from_rotvec([0, roll, 0])
    fist(b, G, s)


def reach(b, G, hip, s, goal, elbow=(0.5, -0.6, -0.4), across=None):
    """Dlaň sáhne na místo goal (k×3). across: kam míří palcová strana ruky."""
    up, lo, ha = "upperarm_" + s, "lowerarm_" + s, "hand_" + s
    q = 1 if s == "l" else -1
    k = len(hip)
    goal = np.broadcast_to(np.asarray(goal, float), (k, 3))
    l1, l2 = np.linalg.norm(b.head[lo] - b.head[up]), np.linalg.norm(b.head[ha] - b.head[lo])
    mid = palm(b, s) - b.head[ha]
    thumb, _ = grip_axes(b, s)
    hint = G["spine_03"].apply(np.array(elbow, float) * [q, 1, 1])
    for _ in range(3):
        P = chain(b, G, hip, "pelvis", "spine_01", "spine_02", "spine_03", "clavicle_" + s, up)
        d = goal - G[ha].apply(np.tile(mid, (k, 1))) - P
        L = np.clip(np.linalg.norm(d, axis=1, keepdims=True), abs(l1 - l2) + 0.02, (l1 + l2) * 0.985)
        u = unit(d)
        bend = unit(hint - u * (hint * u).sum(1, keepdims=True))
        c = np.clip((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1)
        e = P + u * l1 * c + bend * l1 * np.sqrt(1 - c * c)
        G[up] = R.concatenate([turn(p, w) for p, w in zip(G[up].apply(unit(b.head[lo] - b.head[up])), unit(e - P))]) * G[up]
        G[lo] = R.concatenate([turn(p, w) for p, w in zip(G[lo].apply(unit(b.head[ha] - b.head[lo])), unit(P + u * L - e))]) * G[lo]
        G[ha] = G[lo]
        if across is not None:
            want = np.broadcast_to(np.asarray(across, float), (k, 3))
            G[ha] = R.concatenate([turn(p, w) for p, w in zip(G[ha].apply(thumb), unit(want))]) * G[ha]
    G["middle_01_" + s] = G[ha]


def place(b, G, hip, *way):
    return chain(b, G, hip, "pelvis", *way)


def hand_at(b, G, hip, s):
    ch = ("spine_01", "spine_02", "spine_03", "clavicle_" + s, "upperarm_" + s, "lowerarm_" + s, "hand_" + s, "zbran" if s == "r" else "zbran_l")
    return place(b, G, hip, *ch)


def two_hands(b, G, hip, low=-0.34, tilt=0.0, main="r"):
    """Druhá ruka drží násadu níž (záporné low) nebo výš než ta hlavní."""
    other = "l" if main == "r" else "r"
    bone = "zbran" if main == "r" else "zbran_l"
    hold(b, G, main, tilt)
    at = hand_at(b, G, hip, main)
    shaft = G[bone].apply(np.tile([0, 1.0, 0], (len(hip), 1)))
    reach(b, G, hip, other, at + shaft * low, across=shaft)
    fist(b, G, other)
    # konec: hlavní ruka drží přesně na násadě, i když druhá nedosáhla


def with_grip(b, clip, how):
    """Přepočte hotový pohyb tak, aby ruce držely zbraň. how(b, t, G, hip) upraví otočení."""
    t, G, hip = world(b, clip)
    own = how(b, t, G, hip) or ()
    for x in b.bones:                                      # co visí na zbrani, jde s ní
        if x in own:
            continue
        if b.parent[x] in ("zbran", "zbran_l"):
            G[x] = G[b.parent[x]]
        elif x == "perly":
            G[x] = G["spine_03"]
    return finish(b, t, G, hip)


def one(b, name, s, e, k=1.0, look=None, **kw):
    """Jednorázový pohyb z nahrávky od s do e, otočený tak, aby na začátku (nebo v čase look) mířil dopředu."""
    rec = z(name)
    return slow(bake(b, rec, cut(rec, s, e, turn_to=rec.heading(int((s if look is None else look) * 120))), **kw), k)


def common(b, idle, walk=("127_06", 0, 1.43, 0.55, 0.85), fall=("90_18", 0.5, 2.3), **kw):
    """Klid, běh, smrt a zásah, které má každý."""
    out = {"klid": run(b, *idle[:5], **{**kw, **(idle[5] if len(idle) > 5 else {})}), "beh": run(b, *walk, **kw), "smrt": one(b, *fall)}
    out["zasah"] = hit(b, out["klid"], length=1.0, power=2.2, freq=1.35, damp=3.8)
    out["navrat"] = out["klid"]
    return out


# ---------- Hrdinové ----------

def bastin(b):
    """Obouruční kladivo: těžké údery shora a z boku."""
    out = common(b, ("137_41", 2.8, 9.0, 3.0, 5.0), wide=0.1)
    out["uder1"] = one(b, "02_07", 8.9, 10.7, 0.62)
    out["uder2"] = one(b, "02_07", 14.4, 16.0, 0.68)
    out["kouzlo"] = one(b, "02_07", 1.6, 3.1, 0.62)
    out["velke"] = one(b, "79_01", 1.0, 3.2, 0.8)

    def carry(b, t, G, hip):                                # v klidu a za běhu kladivo šikmo před tělem
        ch, F = place(b, G, hip, "spine_01", "spine_02", "spine_03"), G["spine_03"]
        reach(b, G, hip, "r", ch + F.apply([-0.3, -0.48, 0.42]), across=F.apply([0.72, 0.62, 0.36]))
        two_hands(b, G, hip, 0.42)
    return armed(b, out, lambda b, t, G, hip: two_hands(b, G, hip, -0.3), carry)


def armed(b, out, fight, rest=None):
    """Na údery drží zbraň podle fight, na klid, běh a zásah podle rest."""
    for x, c in list(out.items()):
        out[x] = with_grip(b, c, rest if rest and x in ("klid", "beh", "navrat", "zasah") else fight)
    return out


def swords(*sides, tilt=0.35):
    """Čepel v každé uvedené ruce, míří dopředu od palce."""
    return lambda b, t, G, hip: [hold(b, G, s, tilt) for s in sides]


def kiril(b):
    """Dvě čepele, nízký postoj, rychlé seky."""
    out = common(b, ("137_41", 2.8, 9.0, 3.0, 5.0, {"hunch": 0.22}), wide=0.12)
    out["uder1"] = one(b, "02_09", 3.0, 4.5, 0.5)
    out["uder2"] = one(b, "02_08", 4.3, 5.6, 0.5)
    out["kouzlo"] = one(b, "02_09", 1.3, 2.9, 0.5)
    out["velke"] = one(b, "02_09", 4.3, 6.4, 0.6)
    return armed(b, out, swords("r", "l"))


def brenna(b):
    """Kladivo, nebo dvě čepele: obojí drží v pravé, druhou čepel v levé."""
    out = common(b, ("137_41", 2.8, 9.0, 3.0, 5.0), wide=0.06)
    out["uder1"] = one(b, "02_09", 3.0, 4.5, 0.52)
    out["uder2"] = one(b, "02_07", 8.9, 10.6, 0.58)
    out["kouzlo"] = one(b, "113_24", 1.0, 2.6, 0.6)
    out["velke"] = one(b, "79_01", 1.0, 3.2, 0.75)
    return armed(b, out, swords("r", "l", tilt=0.2))


def spear(b, t, G, hip):
    hold(b, G, "r", 0.0)


def naela(b):
    """Vodní oštěp: nese ho svisle u boku, hází nadhozem."""
    out = common(b, ("137_23", 0.0, 9.0, 3.0, 5.0), walk=("09_01", 0, 1.2, 0.5, 0.9))
    out["uder1"] = one(b, "113_24", 1.0, 2.5, 0.55)
    out["uder2"] = one(b, "02_08", 4.3, 5.6, 0.55)
    out["kouzlo"] = one(b, "124_01", 2.2, 4.1, 0.55)
    out["velke"] = one(b, "120_03", 1.7, 3.5, 0.8)

    def upright(b, t, G, hip):
        ch, F = place(b, G, hip, "spine_01", "spine_02", "spine_03"), G["spine_03"]
        reach(b, G, hip, "r", ch + F.apply([-0.4, -0.12, 0.26]), across=[0.05, 1.0, 0.12])
        hold(b, G, "r", 0.0)
    return armed(b, out, spear, upright)


def ishara(b):
    """Mágyně dne a noci: klidný postoj, široká gesta."""
    out = common(b, ("137_23", 0.0, 9.0, 3.0, 5.0), walk=("09_01", 0, 1.2, 0.5, 0.9))
    out["uder1"], out["uder2"] = one(b, "113_24", 1.0, 2.5, 0.55), one(b, "143_23", 0.5, 1.8, 0.6)
    out["kouzlo"], out["velke"] = one(b, "124_01", 2.2, 4.1, 0.55), one(b, "120_03", 1.7, 3.5, 0.8)
    return armed(b, out, orbs)


def orbs(b, t, G, hip):
    """Kouzlo se vznáší nad dlaní."""
    for s in "rl":
        G["zbran" if s == "r" else "zbran_l"] = R.from_quat(np.tile([0, 0, 0, 1.0], (len(t), 1)))


def dark_horn(b):
    out = common(b, ("137_41", 2.8, 9.0, 3.0, 5.0, {"hunch": 0.18}), wide=0.14)
    out["uder1"], out["uder2"] = one(b, "113_24", 1.0, 2.5, 0.55), one(b, "143_23", 0.5, 1.8, 0.6)
    out["kouzlo"], out["velke"] = one(b, "124_01", 2.2, 4.1, 0.55), one(b, "120_03", 1.7, 3.5, 0.8)
    return armed(b, out, orbs)


def pulse(t, *at):
    p = t / t[-1]
    return sum(np.exp(-((p - x) / 0.13) ** 2) * (p > x) + np.exp(-((p - x) / 0.025) ** 2) * (p <= x) for x in at)[:, None]


def aimed(b, G, bone, d, up=(0, 1, 0)):
    k = len(d)
    G[bone] = frames(unit(d), np.broadcast_to(np.asarray(up, float), (k, 3)))


def vandal(b):
    """Dělo u boku oběma rukama, po výstřelu kopne."""
    out = common(b, ("137_41", 2.8, 9.0, 3.0, 5.0))
    still = out["klid"]
    for x, length in (("uder1", 0.75), ("uder2", 0.75), ("kouzlo", 0.8), ("velke", 1.0)):
        out[x] = piece(still, length)

    def gun(low, shoot):
        def f(b, t, G, hip):
            ch, F = place(b, G, hip, "spine_01", "spine_02", "spine_03"), G["spine_03"]
            k = pulse(t, 0.4) if shoot else np.zeros((len(t), 1))
            d = F.apply(np.array([0.0, -0.05 - low, 1.0]) + k * [0, 0.35, 0])
            g = ch + F.apply(np.array([-0.26, -0.3 - low * 0.2, 0.2]) - k * [0, 0, 0.16])
            reach(b, G, hip, "r", g, across=F.apply([0, 1.0, 0.4]), elbow=(0.7, -0.4, -0.6))
            aimed(b, G, "zbran", d)
            reach(b, G, hip, "l", g + unit(d) * 0.5 + F.apply([0.13, 0.13, 0]), across=F.apply([1.0, 0, 0]), elbow=(0.9, -0.3, 0.1))
            fist(b, G, "r")
            fist(b, G, "l", 0.7)
        return f
    for x, c in list(out.items()):
        if x != "smrt":
            out[x] = with_grip(b, c, gun({"beh": 0.35, "klid": 0.12, "navrat": 0.12}.get(x, 0.0), x in ("uder1", "uder2", "kouzlo", "velke")))
        else:
            out[x] = with_grip(b, c, spear)
    return out


def piece(clip, length, fps=30):
    """Kousek smyčky jako základ pro pohyb, který celý dělají ruce."""
    k = int(length * fps) + 1
    return np.linspace(0, length, k), {x: r[:k] for x, r in clip[1].items()}, clip[2][:k]


def saimon(b):
    """Dvě pistole: střílí střídavě, za běhu je má u boků."""
    out = common(b, ("139_02", 0.0, 7.5, 3.0, 5.0))
    still = out["klid"]
    for x, length in (("uder1", 0.7), ("uder2", 0.7), ("kouzlo", 0.7), ("velke", 0.8)):
        out[x] = piece(still, length)

    def guns(b, t, G, hip):
        ch, F = place(b, G, hip, "spine_01", "spine_02", "spine_03"), G["spine_03"]
        for s, at, x in (("r", (0.4,), -0.18), ("l", (0.72,), 0.2)):
            k = pulse(t, *at)
            reach(b, G, hip, s, ch + F.apply(np.array([x, 0.02, 0.6]) - k * [0, -0.1, 0.14]), across=F.apply([0, 1.0, 0.1]), elbow=(0.5, -0.7, -0.2))
            aimed(b, G, "zbran" if s == "r" else "zbran_l", F.apply(np.array([0.0, 0.02, 1.0]) + k * [0, 0.8, 0]))
            fist(b, G, s)

    def low(b, t, G, hip):
        for s in "rl":
            hold(b, G, s, 0.5)
    return armed(b, out, guns, low) | {"smrt": with_grip(b, one(b, "90_18", 0.5, 2.3), low)}


def shield(b, t, G, hip):
    """Štít před tělem, meč v pravé."""
    ch, F = place(b, G, hip, "spine_01", "spine_02", "spine_03"), G["spine_03"]
    reach(b, G, hip, "l", ch + F.apply([0.24, -0.16, 0.36]), across=F.apply([-0.2, 1.0, 0.1]), elbow=(0.9, -0.4, 0.0))
    k = len(t)
    G["zbran_l"] = frames(unit(F.apply(np.tile([0, 1.0, 0.12], (k, 1)))), F.apply(np.tile([0.28, 0, 1.0], (k, 1))))
    fist(b, G, "l")
    hold(b, G, "r", 0.3)


def dexa(b):
    out = common(b, ("137_41", 2.8, 9.0, 3.0, 5.0), walk=("09_01", 0, 1.2, 0.5, 0.9))
    out["uder1"], out["uder2"] = one(b, "02_09", 3.0, 4.5, 0.55), one(b, "02_08", 4.3, 5.6, 0.55)
    out["kouzlo"], out["velke"] = one(b, "02_08", 6.4, 8.4, 0.5), one(b, "02_09", 1.3, 2.9, 0.6)
    return armed(b, out, shield)


def orsek(b):
    """Obchodník s holí v levé, pravou nabízí."""
    out = common(b, ("139_02", 0.0, 7.5, 3.0, 5.0))
    out["uder1"], out["uder2"] = one(b, "113_24", 1.0, 2.5, 0.55), one(b, "113_24", 1.0, 2.5, 0.55)
    out["kouzlo"], out["velke"] = one(b, "124_01", 2.2, 4.1, 0.55), one(b, "120_03", 1.7, 3.5, 0.8)

    def staff(b, t, G, hip):
        ch, F = place(b, G, hip, "spine_01", "spine_02", "spine_03"), G["spine_03"]
        reach(b, G, hip, "l", ch + F.apply([0.44, -0.16, 0.26]), across=[0.0, 1.0, 0.1], elbow=(0.7, -0.5, -0.5))
        hold(b, G, "l", 0.0)
        orbs_right(b, t, G, hip)
    return armed(b, out, staff)


def orbs_right(b, t, G, hip):
    G["zbran"] = R.from_quat(np.tile([0, 0, 0, 1.0], (len(t), 1)))


def taron(b):
    """Dlouhý meč oběma rukama: široké seky, za běhu ho nese u boku."""
    out = common(b, ("137_41", 2.8, 9.0, 3.0, 5.0), wide=0.06)
    out["uder1"], out["uder2"] = one(b, "02_07", 8.9, 10.7, 0.52), one(b, "02_09", 3.0, 4.5, 0.52)
    out["kouzlo"], out["velke"] = one(b, "02_07", 14.4, 16.0, 0.55), one(b, "120_03", 1.7, 3.5, 0.75)

    def carry(b, t, G, hip):
        ch, F = place(b, G, hip, "spine_01", "spine_02", "spine_03"), G["spine_03"]
        reach(b, G, hip, "r", ch + F.apply([-0.2, -0.42, 0.36]), across=F.apply([0.25, 0.72, 0.64]))
        two_hands(b, G, hip, -0.2)
    return armed(b, out, lambda b, t, G, hip: two_hands(b, G, hip, -0.2), carry)


def murgan(b):
    """Jezevec: shrbený, ruce daleko od těla, seká drápy a vrhá se vpřed."""
    way = {"wide": 0.2, "grip": 0.5}
    out = common(b, ("137_41", 2.8, 9.0, 3.0, 5.0, {"hunch": 0.36, "wide": 0.28}), **way)
    out["beh"] = slow(run(b, "127_06", 0, 1.43, 0.55, 0.85, hunch=0.22, **way), 1.12)
    out["uder1"], out["uder2"] = one(b, "113_13", 1.5, 2.75, 0.95, look=2.05, **way), one(b, "120_02", 4.3, 5.35, 0.95, **way)
    out["kouzlo"], out["velke"] = one(b, "120_02", 5.62, 6.6, 1.0, **way), one(b, "56_02", 20.6, 22.9, 0.9, **way)
    return out


def gromar(b):
    """Hora: pomalá těžká chůze, údery pěstí, dupnutí a úder oběma rukama do země."""
    way = {"wide": 0.24, "grip": 1.3}
    out = common(b, ("137_41", 2.8, 9.0, 3.0, 5.0, {"hunch": 0.12}), walk=("09_01", 0, 1.2, 0.5, 0.9), **way)
    out["klid"] = slow(out["klid"], 1.25)
    out["navrat"] = out["klid"]
    out["uder1"], out["uder2"] = one(b, "113_13", 1.5, 2.75, 1.1, look=2.05, **way), one(b, "02_07", 8.9, 10.7, 0.8, **way)
    out["kouzlo"], out["velke"] = one(b, "79_01", 1.0, 3.2, 0.7, **way), one(b, "56_02", 20.6, 22.9, 1.0, **way)
    return out


def liora(b):
    """Dlouhý luk: natočená bokem natáhne tětivu ke tváři a pustí. Mimo boj drží šíp nasazený a luk dole."""
    out = common(b, ("139_02", 0.0, 7.5, 3.0, 5.0))
    still = out["klid"]
    for x, length in (("uder1", 0.8), ("uder2", 0.8), ("kouzlo", 0.85), ("velke", 0.9)):
        out[x] = piece(still, length)
    TOP = ("clavicle", "upperarm", "lowerarm", "hand", "middle_01")

    def bow(shoot, low):
        def f(b, t, G, hip):
            n, p = len(t), t / t[-1]
            ease = lambda a, c: np.clip((p - a) / (c - a), 0, 1) ** 2 * (3 - 2 * np.clip((p - a) / (c - a), 0, 1))
            up = ease(0, 0.16) * (1 - ease(0.72, 1)) if shoot else np.zeros(n)
            draw = ease(0.08, 0.36) * (p < 0.4) if shoot else np.zeros(n)
            loose = np.where(p >= 0.4, np.exp(-(p - 0.4) / 0.12), 0) if shoot else np.zeros(n)
            for x in b.bones:                               # hrudník bokem, levé rameno k cíli
                a = {"spine_01": 0.25, "spine_02": 0.6, "spine_03": 1.0}.get(x, 1.0 if x[:-2] in TOP else 0)
                if a:
                    G[x] = R.from_rotvec(np.stack([0 * up, -(0.35 + 0.6 * up) * a, 0 * up], -1)) * G[x]
            u = up[:, None]
            aim = unit(np.array([0.25, -0.75, 0.75]) * (1 - u) + np.array([0, 0.03, 1.0]) * u) if not low else np.tile(unit(np.array([0.1, -0.6, 0.8])), (n, 1))
            limb = unit(np.array([0.75, 0.6, 0.3]) * (1 - u) + np.array([0.12, 1.0, 0.0]) * u)
            ch = place(b, G, hip, "spine_01", "spine_02", "spine_03")
            grip = ch + np.array([0.14, -0.42, 0.42]) * (1 - u) + np.array([0.06, 0.13, 0.72]) * u + loose[:, None] * [0.02, 0.0, 0.05]
            reach(b, G, hip, "l", grip, across=limb, elbow=(0.9, -0.3, 0.0))
            side = unit(np.cross(limb, aim))
            G["zbran_l"] = R.from_matrix(np.stack([side, np.cross(aim, side), aim], -1))
            fist(b, G, "l")
            back = (0.24 + 0.4 * draw + 0.44 * loose)[:, None]
            reach(b, G, hip, "r", grip - aim * back, across=np.cross(aim, side), elbow=(0.9, 0.1, -0.5))
            fist(b, G, "r", 0.9)
            # šíp jde od prstů pravé ruky přes luk
            tip = hand_at(b, G, hip, "l") + aim * 0.06 - hand_at(b, G, hip, "r")
            G["sip"] = frames(unit(tip), np.cross(aim, side))
            G["zbran"] = G["hand_r"]
            return ("sip",)
        return f
    for x, c in list(out.items()):
        out[x] = with_grip(b, c, bow(x in ("uder1", "uder2", "kouzlo", "velke"), x == "beh")) if x != "smrt" else with_grip(b, c, swords("l"))
    return out


if __name__ == "__main__":
    if sys.argv[1] == "zbrane":
        extract()
