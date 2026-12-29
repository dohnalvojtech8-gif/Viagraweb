"""Porovná výpisy hostitele a připojeného hráče z dev/test_net.gd.
python3 dev/porovnej.py hostitel.txt hrac.txt"""
import re
import sys


def read(path):
    out, own = {}, {}
    now = None
    for line in open(path, encoding="utf8", errors="replace"):
        if line.startswith("STAV"):
            p = line[5:].split(" | ")
            now = int(p[0])
            out[now] = (p[1].split(), p[2], p[4].strip()[3:] + " | " + p[5].strip())
        elif line.startswith("   HRÁČ") and now is not None:
            own.setdefault(now, []).append(line.strip()[5:])
    return out, own


host, players = read(sys.argv[1])
guest, _ = read(sys.argv[2])
same = off = 0
for t in sorted(set(host) & set(guest)):
    problems = []
    for a, b in zip(host[t][0], guest[t][0]):
        # Jeden rozdíl v úrovni nebo skóre může být událost z poslední desetiny vteřiny.
        x, y = (list(map(int, re.split("[:/]", v)[:5])) for v in (a, b))
        if a.split("/")[-1] != b.split("/")[-1] or max(abs(i - j) for i, j in zip(x, y)) > 1:
            problems.append(f"{a} != {b}")
    if host[t][1] != guest[t][1]:
        problems.append(f"{host[t][1]} != {guest[t][1]}")
    me = guest[t][2]
    line = next((p for p in players.get(t, []) if p.split()[0] == me.split()[0]), "")
    if line:
        gold = [int(re.search(r"(-?\d+) zlata", v).group(1)) for v in (line, me)]
        pos = [tuple(map(int, re.search(r"\((-?\d+), (-?\d+)\)", v).groups())) for v in (line, me)]
        far = ((pos[0][0] - pos[1][0]) ** 2 + (pos[0][1] - pos[1][1]) ** 2) ** 0.5
        items = [re.search(r"\[.*\]", v).group(0) for v in (line, me)]
        if abs(gold[0] - gold[1]) > 90 or far > 150 or items[0] != items[1]:
            problems.append(f"HRÁČ {line}  !=  {me}")
    if problems:
        off += 1
        print(t, *problems, sep="\n   ")
    else:
        same += 1
print(f"Porovnáno {same + off} okamžiků, shoda {same}, rozdíl {off}")
