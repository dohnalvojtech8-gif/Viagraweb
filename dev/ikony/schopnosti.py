"""Obrázky schopností: python3 dev/ikony/schopnosti.py  (potřebuje Chromium v CHROMIUM a Pillow)
Čte id, ikonu a barvu z hero_data.gd, kreslí je jako SVG a ukládá do assets/schopnosti."""
import math, os, re, subprocess, tempfile
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def pol(cx, cy, r, a):
    return f"{cx + r * math.sin(a):.1f},{cy - r * math.cos(a):.1f}"


def star(cx, cy, n, r1, r2, turn=0.0):
    return "M" + " L".join(pol(cx, cy, r1 if i % 2 == 0 else r2, turn + math.pi * i / n) for i in range(2 * n)) + "Z"


def spiral(cx, cy, r, turns, start):
    return "M" + " L".join(pol(cx, cy, r * i / 40, start + turns * math.tau * i / 40) for i in range(3, 41))


# f = plocha, l = čára (tloušťka), d = tmavá plocha
def f(d): return f'<path d="{d}" fill="url(#g)"/>'
def l(d, w=5): return f'<path d="{d}" fill="none" stroke="url(#g)" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def d(p): return f'<path d="{p}" fill="#08040f"/>'
def c(x, y, r, dark=False): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{"#08040f" if dark else "url(#g)"}"/>'


SWORD = "M50 8 L57 20 V62 H43 V20Z M32 62 H68 V69 H32Z M46 69 H54 V86 H46Z"
SHIELD = "M50 12 C62 20 74 22 82 22 C82 52 74 76 50 90 C26 76 18 52 18 22 C26 22 38 20 50 12Z"
HEART = "M50 82 C20 60 14 44 20 32 C27 18 43 20 50 34 C57 20 73 18 80 32 C86 44 80 60 50 82Z"
ICON = {
    "bolt": f("M78 12 L40 46 L54 50 L20 88 L66 56 L50 51Z"),
    "vortex": "".join(l(spiral(50, 50, 38, 0.9, a), 5) for a in (0, 2.09, 4.19)) + c(50, 50, 8),
    "dash": f("M44 30 L84 50 L44 70 L52 50Z") + l("M14 36 H36 M8 50 H40 M14 64 H36", 5),
    "eclipse": c(50, 50, 34) + c(50, 50, 28, True) + l("M50 6 V12 M50 88 V94 M6 50 H12 M88 50 H94", 4),
    "spear": f("M86 14 L74 46 L66 38 L62 34 L54 26Z M60 34 L66 40 L24 82 L18 76Z") + l("M16 48 Q30 40 32 24 M52 84 Q60 70 76 68", 4),
    "geyser": f("M42 86 C46 60 40 44 50 14 C60 44 54 60 58 86Z") + l("M34 84 C34 60 24 50 20 34 M66 84 C66 60 76 50 80 34", 5) + l("M16 88 H84", 5),
    "depth": l("M12 26 Q22 18 32 26 T52 26 T72 26 T92 26", 5) + f("M50 88 L30 60 H43 V38 H57 V60 H70Z") + c(24, 52, 4) + c(78, 46, 5) + c(80, 66, 3),
    "beam": f("M12 78 L82 10 L90 18 L22 88Z") + f(star(74, 26, 8, 22, 9)),
    "shadow": f("M50 10 C72 10 78 32 76 54 L84 88 L68 78 L60 90 L50 78 L40 90 L32 78 L16 88 L24 54 C22 32 28 10 50 10Z") + d("M36 42 L46 47 L36 51Z M64 42 L54 47 L64 51Z"),
    "sunmoon": f(star(36, 40, 10, 30, 19)) + c(66, 64, 24) + c(58, 58, 20, True),
    "hammer": f("M22 18 H66 L74 26 V44 L66 52 H22Z M40 52 H50 V90 H40Z") + l("M82 20 L92 14 M84 35 H94 M82 50 L92 56", 5),
    "heal": f("M40 14 H60 V40 H86 V60 H60 V86 H40 V60 H14 V40 H40Z"),
    "charge": f("M58 16 L90 50 L58 84 V64 H38 V36 H58Z") + l("M12 34 H28 M8 50 H28 M12 66 H28", 6),
    "undying": f(HEART) + l("M50 34 L42 48 L56 56 L48 74", 4).replace("url(#g)", "#08040f") + l("M20 14 L28 22 M80 14 L72 22 M50 6 V16", 5),
    "quake": f("M8 64 L28 40 L40 56 L52 26 L66 54 L76 38 L92 64Z") + l("M12 78 H88 M24 90 H76", 5),
    "wall": f("M14 24 H46 V42 H14Z M52 24 H86 V42 H52Z M14 48 H30 V66 H14Z M36 48 H64 V66 H36Z M70 48 H86 V66 H70Z M14 72 H46 V88 H14Z M52 72 H86 V88 H52Z"),
    "volcano": f("M38 46 H62 L88 88 H12Z") + l("M50 38 V10 M38 36 C36 24 28 22 22 24 M62 36 C64 24 72 22 78 24", 6),
    "forge": f("M14 56 H58 C70 56 78 50 88 48 C84 62 72 68 62 70 V78 H72 V88 H28 V78 H38 V70 C24 70 16 64 14 56Z") + f("M30 14 H56 V32 H30Z M56 20 H88 V26 H56Z"),
    "shield": f(SHIELD) + d("M46 32 H54 V48 H68 V56 H54 V74 H46 V56 H32 V48 H46Z"),
    "chain": "".join(f'<rect x="-15" y="-9" width="30" height="18" rx="9" fill="none" stroke="url(#g)" stroke-width="6" transform="translate({x} {y}) rotate(-45)"/>' for x, y in ((24, 76), (42, 58), (60, 40))) + l("M68 32 L84 16 M84 16 Q94 30 82 38 M84 16 Q70 6 62 18", 6),
    "sword": f'<g transform="rotate(45 50 50)">{f(SWORD)}</g>' + l("M20 26 L30 34 M70 74 L80 82", 4),
    "slashes": f("M14 78 C34 66 58 40 80 10 C70 46 44 76 14 78Z M30 92 C52 82 74 58 90 32 C86 64 60 90 30 92Z"),
    "slash": f("M10 74 C44 72 74 48 86 12 C96 56 58 96 10 74Z"),
    "claws": "".join(f(f"M{x} 12 C{x - 4} 40 {x - 14} 66 {x - 26} 88 C{x - 6} 72 {x + 8} 42 {x} 12Z") for x in (42, 62, 82)),
    "leap": l("M14 80 C20 34 56 14 78 40", 7) + f("M88 56 L62 50 L82 28Z") + f(star(20, 84, 4, 12, 5)),
    "clock": l("M50 12 A38 38 0 1 1 49.9 12Z", 6) + l("M50 50 V26 M50 50 L68 60", 6) + c(50, 50, 6),
    "echoes": "".join(f'<g opacity="{o}" transform="translate({x} 0)">{f("M50 14 A11 11 0 1 1 49.9 14Z M34 88 C34 56 38 42 50 42 C62 42 66 56 66 88Z")}</g>' for x, o in ((-26, .35), (26, .35), (0, 1))),
    "burrow": f("M8 70 C26 70 28 44 50 44 C72 44 74 70 92 70 V88 H8Z") + f("M50 36 L36 18 H45 V6 H55 V18 H64Z"),
    "roots": l("M50 10 V44 C50 60 30 58 22 88 M50 44 C50 62 70 58 78 88 M50 40 V90 M50 30 C40 40 24 40 14 56 M50 30 C60 40 76 40 86 56", 6),
    "arrow": f("M88 12 L76 44 L56 24Z M62 30 L70 38 L26 82 L18 74Z M12 66 L26 70 L30 84 L16 90Z"),
    "recoil": f("M8 50 L36 26 V42 H56 V58 H36 V74Z") + f(star(76, 50, 7, 20, 9)),
    "cannon": c(60, 40, 24) + c(66, 34, 10, True) + l("M10 90 L34 66 M22 94 L40 76 M6 76 L26 58", 6),
    "bounce": l("M10 20 L48 72 L78 30", 6) + f("M90 14 L84 42 L66 28Z") + l("M30 84 H68", 6) + c(12, 20, 6),
    "guns": f("M10 26 H62 V40 H36 L30 62 H16 L22 40 H10Z") + f('M90 54 H38 V68 H64 L70 90 H84 L78 68 H90Z') + l("M70 24 L82 18 M72 34 H88", 5),
    "hook": l("M22 14 L44 36 M44 36 C64 40 84 56 72 76 C60 94 34 84 36 64", 7) + f("M26 70 L36 48 L48 68Z"),
    "storm": "".join(f(f"M{50 + 14 * math.sin(a):.0f} {50 - 14 * math.cos(a):.0f} L{pol(50, 50, 43, a - .12)} L{pol(50, 50, 43, a + .12)}Z") for a in [math.tau * i / 9 for i in range(9)]) + c(50, 50, 10),
    "arrows": "".join(f'<g transform="rotate({r} 50 95)">{f("M50 8 L60 30 H40Z M47 30 H53 V84 H47Z")}</g>' for r in (-26, 0, 26)),
    "eye": f("M6 50 C24 20 76 20 94 50 C76 80 24 80 6 50Z") + c(50, 50, 19, True) + c(50, 50, 10),
    "rain": "".join(f(f"M{x} {y} L{x + 9} {y - 18} H{x + 3} V{y - 40} H{x - 3} V{y - 18} H{x - 9}Z") for x, y in ((24, 60), (50, 82), (76, 56))) + l("M18 92 Q50 100 82 92", 4),
    "mummy": f("M50 8 C68 8 72 22 70 38 C78 50 74 72 64 92 H36 C26 72 22 50 30 38 C28 22 32 8 50 8Z") + l("M30 24 L70 34 M28 46 L72 54 M28 70 L68 62 M34 84 L64 78", 4).replace("url(#g)", "#08040f") + d("M40 26 H60 V32 H40Z"),
    "antlers": l("M46 88 C46 60 24 56 20 14 M54 88 C54 60 76 56 80 14 M24 38 L8 26 M29 52 L12 50 M76 38 L92 26 M71 52 L88 50", 7),
    "shieldbash": f'<g transform="translate(-12 0)">{f(SHIELD)}</g>' + l("M78 30 L92 22 M82 48 H96 M78 66 L92 74", 6),
    "sunburst": c(50, 50, 18) + "".join(f(f"M{pol(50, 50, 24, a - .16)} L{pol(50, 50, 45, a)} L{pol(50, 50, 24, a + .16)}Z") for a in [math.tau * i / 10 for i in range(10)]),
    "pearl": c(54, 46, 30) + c(50, 50, 24, True) + c(64, 34, 7) + l("M10 84 L26 70 M22 92 L36 80", 5),
    "vine": l("M8 88 C30 92 44 78 40 60 C36 42 52 34 62 40 C74 48 64 62 54 56", 8) + l("M40 60 C52 70 74 66 90 40", 6) + f("M90 40 L94 18 L76 34Z M24 88 L22 72 L34 82Z M42 50 L28 44 L40 38Z M70 60 L82 70 L80 54Z"),
    "thorns": f("M50 6 L60 90 H40Z M24 26 L42 90 H22Z M76 26 L78 90 H58Z M6 52 L22 90 H8Z M94 52 L92 90 H78Z") + l("M6 92 H94", 6),
    "bond": c(20, 26, 13) + c(80, 26, 13) + f("M8 74 C8 46 32 46 32 74Z M68 74 C68 46 92 46 92 74Z") + l("M30 58 C40 74 44 42 50 58 C56 74 60 42 70 58 M30 66 C40 50 44 82 50 66 C56 50 60 82 70 66", 5),
    "bloom": "".join(f'<g transform="rotate({r} 50 48)">{f("M50 4 C66 18 64 34 50 44 C36 34 34 18 50 4Z")}</g>' for r in range(0, 360, 60)) + c(50, 48, 17, True) + f("M38 44 L48 48 L40 52Z M62 44 L52 48 L60 52Z M42 57 L46 53 L50 58 L54 53 L58 57 L50 62Z") + l("M50 76 V96", 6),
    "scars": f("M50 6 C72 14 84 22 88 24 C88 56 76 78 50 94 C24 78 12 56 12 24 C24 22 36 14 50 6Z") + "".join(d(f"M{x} {y} L{x + 26} {y - 14} L{x + 5} {y + 5}Z") for x, y in ((26, 44), (46, 58), (32, 72), (52, 36))),
    "flood": l("M6 40 C18 26 28 26 38 38 C46 48 56 48 62 38 C70 24 84 24 94 38", 8) + l("M6 62 C18 48 28 48 38 60 C46 70 56 70 62 60 C70 46 84 46 94 60", 8) + l("M6 84 C18 70 28 70 38 82 C46 92 56 92 62 82 C70 68 84 68 94 82", 8) + f("M50 4 C58 16 60 20 56 26 C52 30 46 28 44 24 C42 18 46 12 50 4Z"),
    "pit": f("M4 46 L22 30 L38 36 L56 26 L74 34 L96 46 L80 62 L88 74 L62 80 L50 92 L36 80 L14 76 L20 60Z") + d("M20 48 L36 42 L56 38 L78 48 L70 60 L74 68 L52 74 L36 70 L28 60Z") + l("M36 14 V26 M50 6 V20 M66 12 V24", 6),
    "rift": f("M26 10 C44 28 44 72 26 90 C8 72 8 28 26 10Z M74 10 C92 28 92 72 74 90 C56 72 56 28 74 10Z") + d("M26 24 C35 36 35 64 26 76 C17 64 17 36 26 24Z M74 24 C83 36 83 64 74 76 C65 64 65 36 74 24Z") + l("M36 50 H62", 6) + f("M70 50 L56 40 V60Z"),
    "tree": f("M44 92 C46 74 46 66 44 56 H56 C54 66 54 74 56 92 L70 96 H30Z") + c(50, 28, 22) + c(28, 42, 16) + c(72, 42, 16) + l("M50 74 L34 58 M50 68 L66 56", 5) + c(42, 30, 4, True) + c(58, 24, 4, True) + c(70, 44, 3, True) + c(28, 44, 3, True),
    "contract": f("M20 8 H70 L84 22 V92 H20Z") + l("M32 30 H60 M32 44 H70 M32 58 H56", 5).replace("url(#g)", "#08040f") + c(66, 76, 15, True) + c(66, 76, 9),
    "frozen": l("M50 6 V94 M12 28 L88 72 M88 28 L12 72", 6) + l("M38 14 L50 26 L62 14 M38 86 L50 74 L62 86 M12 42 L27 37 L23 21 M88 58 L73 63 L77 79 M88 42 L73 37 L77 21 M12 58 L27 63 L23 79", 5) + c(50, 50, 9),
    "tilt": f("M6 74 L88 34 L94 46 L12 86Z") + c(42, 38, 13) + l("M60 26 L84 14 M84 14 L72 10 M84 14 L80 26", 6) + l("M16 94 H88", 5),
    "decoy": l("M18 86 C30 60 14 48 34 34", 6) + "".join(f(f'M{x} {y} a7 11 {r} 1 0 1 0Z') for x, y, r in ((52, 88, 10), (66, 72, 10), (56, 54, 10), (72, 40, 10))) + f("M78 4 C90 4 96 12 96 20 C96 30 78 42 78 42 C78 42 60 30 60 20 C60 12 66 4 78 4Z") + c(78, 20, 7, True),
    "bet": f(star(50, 50, 24, 44, 40)) + c(50, 50, 31, True) + f("M50 26 L58 44 L76 50 L58 56 L50 74 L42 56 L24 50 L42 44Z"),
    "debt": f("M24 6 H76 V14 C76 34 60 42 56 50 C60 58 76 66 76 86 V94 H24 V86 C24 66 40 58 44 50 C40 42 24 34 24 14Z") + d("M34 16 H66 C64 30 54 36 50 46 C46 36 36 30 34 16Z") + f("M42 24 H58 L50 38Z") + d("M50 60 C56 68 64 72 66 84 H34 C36 72 44 68 50 60Z") + f("M50 74 L60 84 H40Z"),
    "swap": f("M14 38 H62 V22 L90 45 L62 60 V50 H14Z M86 66 H38 V56 L10 74 L38 94 V80 H86Z"),
}


def main():
    text = open(os.path.join(ROOT, "scripts/hero_data.gd"), encoding="utf8").read()
    jobs, hero = [], ""
    for line in text.splitlines():
        m = re.match(r'\t"([a-z-]+)": \{$', line)
        if m:
            hero = m.group(1)
        m = re.match(r'\t\t\t?"([QWER])": \{', line)
        if m:
            slot = m.group(1).lower()
            form = "-drak" if line.startswith("\t\t\t") else ""
        m = re.search(r'"icon": "(\w+)", "color": Color\(([\d., ]+)\)', line)
        if m:
            jobs.append((f"{hero}{form}-{slot}", m.group(1), [round(float(v) * 255) for v in m.group(2).split(",")]))
    assert len(jobs) == 72, len(jobs)
    for line in open(os.path.join(ROOT, "scripts/extras.gd"), encoding="utf8"):
        m = re.match(r'\t"(\w+)": \{"name".*"color": Color\(([\d., ]+)\), "icon": "(\w+)"', line)
        if m:
            jobs.append((f"spell-{m.group(1)}", m.group(3), [round(float(v) * 255) for v in m.group(2).split(",")]))
    cells = ""
    for i, (_, icon, (r, g, b)) in enumerate(jobs):
        light = ",".join(str(round(v + (255 - v) * .8)) for v in (r, g, b))
        cells += f'''<svg width="128" height="128" viewBox="0 0 100 100" style="float:left">
<defs><radialGradient id="b{i}" cx=".5" cy=".4" r=".75"><stop offset="0" stop-color="rgb({r*.55:.0f},{g*.55:.0f},{b*.55:.0f})"/><stop offset="1" stop-color="rgb({r*.07+4:.0f},{g*.07+3:.0f},{b*.07+9:.0f})"/></radialGradient>
<linearGradient id="g{i}" gradientUnits="userSpaceOnUse" x1="20" y1="8" x2="70" y2="92"><stop offset="0" stop-color="rgb({light})"/><stop offset="1" stop-color="rgb({r},{g},{b})"/></linearGradient>
<filter id="s{i}" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="5"/></filter></defs>
<rect width="100" height="100" fill="url(#b{i})"/><g transform="translate(11 9) scale(.78)">
<g filter="url(#s{i})" opacity=".95">{ICON[icon]}</g><g transform="translate(1.5 2.5)" opacity=".55" filter="url(#s{i})" style="filter:brightness(0) blur(1px)">{ICON[icon]}</g>{ICON[icon]}</g></svg>'''.replace("url(#g)", f"url(#g{i})")
    with tempfile.TemporaryDirectory() as tmp:
        page, shot = tmp + "/list.html", tmp + "/list.png"
        with open(page, "w", encoding="utf8") as file:
            file.write(f'<!DOCTYPE html><meta charset="utf8"><body style="margin:0;background:#000">{cells}</body>')
        subprocess.run([os.environ.get("CHROMIUM", "/opt/pw-browsers/chromium"), "--headless", "--no-sandbox", "--hide-scrollbars",
                        "--window-size=1280,1200", f"--screenshot={shot}", "file://" + page], check=True, capture_output=True)
        sheet = Image.open(shot).convert("RGB")
    out = os.path.join(ROOT, "assets/schopnosti")
    os.makedirs(out, exist_ok=True)
    for i, (name, _, _) in enumerate(jobs):
        x, y = i % 10 * 128, i // 10 * 128
        sheet.crop((x, y, x + 128, y + 128)).save(f"{out}/{name}.png")
    sheet.save("/tmp/schopnosti.png")


main()
