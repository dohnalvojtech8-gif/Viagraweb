class_name Extras
## Deset doplňkových schopností na D a F. Všechna čísla jsou schválená v balanc-hry.md.

const ALL := {
	"skok": {"name": "Skok prostorem", "cooldown": 300.0, "range": 400.0, "color": Color(0.7, 0.5, 1.0), "icon": "leap",
		"text": "Okamžitý přesun o 400."},
	"ozvena": {"name": "Návrat ozvěny", "cooldown": 300.0, "back": 3.0, "color": Color(1.0, 0.8, 0.45), "icon": "clock",
		"text": "Vrátí tě na místo, kde jsi byl před 3 sekundami."},
	"obnova": {"name": "Obnova", "cooldown": 240.0, "radius": 800.0, "base": 70.0, "level": 14.0, "color": Color(0.4, 1.0, 0.55), "icon": "heal",
		"text": "Vyléčí tebe a spojence do 800 o %d životů."},
	"proud": {"name": "Proud", "cooldown": 120.0, "speed": 0.25, "time": 4.0, "color": Color(0.3, 0.95, 0.95), "icon": "charge",
		"text": "Na 4 sekundy jsi o 25 % rychlejší."},
	"lov": {"name": "Lov", "cooldown": 60.0, "range": 500.0, "base": 400.0, "level": 40.0, "color": Color(1.0, 0.8, 0.3), "icon": "claws",
		"text": "Zraní miniona nebo příšeru za %d.", "one": true},
	"cas": {"name": "Zastavený čas střel", "cooldown": 240.0, "range": 700.0, "radius": 350.0, "time": 2.0, "color": Color(0.6, 0.85, 1.0), "icon": "frozen",
		"text": "Střely v kruhu na 2 s zamrznou, pak letí, kam chceš, a zraňují tvoje soupeře. Stiskni na místě a pusť ve směru.", "two": true},
	"naklon": {"name": "Náklon", "cooldown": 210.0, "range": 600.0, "radius": 400.0, "time": 3.0, "speed": 180.0, "color": Color(0.35, 0.6, 1.0), "icon": "tilt",
		"text": "Zem se na 3 s nakloní a všechny uvnitř unáší, i tvoje lidi. Stiskni na místě a pusť ve směru.", "two": true},
	"stopa": {"name": "Falešná stopa", "cooldown": 180.0, "time": 8.0, "color": Color(0.7, 0.6, 1.0), "icon": "decoy",
		"text": "Na 8 s zmizíš soupeřům z minimapy a jinde na ní běží tvoje falešná ikona. Místo vyber i na minimapě, směr puštěním.", "two": true},
	"sazka": {"name": "Sázka", "cooldown": 150.0, "lost": 150.0, "range": 650.0, "bonus": 0.08, "time": 10.0, "color": Color(1.0, 0.75, 0.25), "icon": "bet", "foe": true, "one": true,
		"text": "Označeného soupeře zraňuješ o 8 % víc. Když do 10 s padne, máš Sázku hned zpátky, jinak až za 300 s."},
	"dluh": {"name": "Dluh", "cooldown": 300.0, "time": 3.0, "pay": 5.0, "color": Color(0.9, 0.35, 0.45), "icon": "debt",
		"text": "3 s ti neubývají životy. Co utržíš, pak 5 s splácíš a můžeš na to umřít. Zabití nebo asistence odpustí půlku."},
}

const FOR_ROLE := {
	"Toplaner": ["skok", "dluh"], "Jungler": ["skok", "lov"], "Midlaner": ["skok", "sazka"],
	"AD carry": ["skok", "obnova"], "Support": ["skok", "naklon"],
}


static func power(id: String, h: Hero) -> float:
	var d: Dictionary = ALL[id]
	return d.get("base", 0.0) + d.get("level", 0.0) * h.level


static func describe(id: String, h: Hero) -> String:
	var t: String = ALL[id]["text"]
	return t % roundi(power(id, h)) if t.contains("%d") else t.replace("%%", "%")


## Soupeř nebo příšera nejblíž kurzoru, na kterou schopnost dosáhne.
static func target(id: String, h: Hero, p: Vector2) -> Unit:
	var best: Unit = null
	var near := 350.0
	for u in h.game.units:
		if u.team == h.team or not h.game.can_harm(h, u) or not h.game.sees(h.team, u) or h.edge_distance(u) > ALL[id]["range"]:
			continue
		if (u.kind == Unit.Kind.HERO) != ALL[id].get("foe", false) or u.is_structure():
			continue
		var d := u.pos.distance_to(p)
		if d < near:
			near = d
			best = u
	return best


## Vrátí false, když není na koho ji použít.
## Druhý bod mají schopnosti kladené tažením, určuje směr.
static func use(id: String, h: Hero, p: Vector2, to := Vector2.INF) -> bool:
	var g := h.game
	var d: Dictionary = ALL[id]
	var color: Color = d["color"]
	match id:
		"skok", "ozvena":
			var goal: Vector2 = h.pos + (p - h.pos).limit_length(d.get("range", 0.0))
			if id == "ozvena":
				goal = h.trail[0] if not h.trail.is_empty() else h.pos
			h.cancel_windup()
			h.dash_left = 0.0
			g.show_fx("shadow_burst", [h.pos])
			h.pos = g.resolve_position(goal, h.radius)
			h.prev_pos = h.pos
			h.has_dest = false
			g.show_fx("shadow_burst", [h.pos])
		"proud":
			h.add_boost("D", "speed", d["speed"], d["time"])
			g.show_fx("aura", [h, d["time"], color])
		"obnova":
			g.show_fx("ring", [h.pos, d["radius"], color])
			for a in h.kit.allies(h.pos, d["radius"]):
				h.kit.heal(a, power(id, h))
		"cas":
			var at := h.pos + (p - h.pos).limit_length(d["range"])
			g.add_spell(TimeStop.new(h, at, direction(h, p, to), d["radius"], d["time"], {"kind": "time_stop", "color": color}))
		"naklon":
			var at := h.pos + (p - h.pos).limit_length(d["range"])
			var tilt := Drift.new(h, at, d["radius"], {"kind": "tilt", "color": color})
			tilt.duration = d["time"]
			tilt.direction = direction(h, p, to)
			tilt.pace = d["speed"]
			g.add_spell(tilt)
		"stopa":
			g.add_spell(Decoy.new(h, Nav.clamp_walk(p), direction(h, p, to), h.speed(), d["time"], {"kind": "decoy", "color": color}))
		"dluh":
			h.debt_left = d["time"]
			g.show_fx("debt", [h, d["time"], color])
		_:
			var u := target(id, h, p)
			if u == null:
				return false
			g.show_fx("impact", [u, color])
			if id == "sazka":
				h.bet_on = u as Hero
				h.bet_left = d["time"]
				g.show_fx("bet", [u, d["time"], color])
			else:
				g.deal(h, u, power(id, h), "D")
	return true


## Kam schopnost míří: puštění klávesy, a když se myš nehnula, směrem od hrdiny.
static func direction(h: Hero, p: Vector2, to: Vector2) -> Vector2:
	if to.is_finite() and to.distance_to(p) > 80.0:
		return (to - p).normalized()
	return (p - h.pos).normalized() if p.distance_to(h.pos) > 1.0 else h.facing
