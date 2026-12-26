class_name Extras
## Osm doplňkových schopností na D a F. Názvy a obnovy [S] v balanc-hry.md, síly [N].

const ALL := {
	"skok": {"name": "Skok prostorem", "cooldown": 300.0, "range": 400.0, "color": Color(0.7, 0.5, 1.0), "icon": "leap",
		"text": "Okamžitý přesun o 400."},
	"ozvena": {"name": "Návrat ozvěny", "cooldown": 300.0, "back": 3.0, "color": Color(1.0, 0.8, 0.45), "icon": "clock",
		"text": "Vrátí tě na místo, kde jsi byl před 3 sekundami."},
	"stit": {"name": "Černý štít", "cooldown": 240.0, "base": 100.0, "level": 20.0, "time": 2.0, "color": Color(0.45, 0.45, 0.75), "icon": "shield",
		"text": "Na 2 sekundy dostaneš štít za %d."},
	"tiha": {"name": "Tíha", "cooldown": 210.0, "range": 650.0, "slow": 0.4, "time": 2.5, "color": Color(0.35, 0.6, 1.0), "icon": "depth", "foe": true,
		"text": "Zpomalí jednoho soupeře o 40 % na 2,5 sekundy."},
	"zar": {"name": "Žár jádra", "cooldown": 180.0, "range": 600.0, "base": 60.0, "level": 18.0, "time": 5.0, "color": Color(1.0, 0.45, 0.15), "icon": "volcano", "foe": true,
		"text": "Zapálí jednoho soupeře, za 5 sekund mu ubere %d životů."},
	"obnova": {"name": "Obnova", "cooldown": 240.0, "radius": 800.0, "base": 70.0, "level": 14.0, "color": Color(0.4, 1.0, 0.55), "icon": "heal",
		"text": "Vyléčí tebe a spojence do 800 o %d životů."},
	"proud": {"name": "Proud", "cooldown": 120.0, "speed": 0.25, "time": 4.0, "color": Color(0.3, 0.95, 0.95), "icon": "charge",
		"text": "Na 4 sekundy jsi o 25 % rychlejší."},
	"lov": {"name": "Lov", "cooldown": 60.0, "range": 500.0, "base": 400.0, "level": 40.0, "color": Color(1.0, 0.8, 0.3), "icon": "claws",
		"text": "Zraní miniona nebo příšeru za %d."},
}

const FOR_ROLE := {
	"Toplaner": ["skok", "stit"], "Jungler": ["skok", "lov"], "Midlaner": ["skok", "zar"],
	"AD carry": ["skok", "obnova"], "Support": ["skok", "tiha"],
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
static func use(id: String, h: Hero, p: Vector2) -> bool:
	var g := h.game
	var d: Dictionary = ALL[id]
	var color: Color = d["color"]
	match id:
		"skok", "ozvena":
			var to: Vector2 = h.pos + (p - h.pos).limit_length(d.get("range", 0.0))
			if id == "ozvena":
				to = h.trail[0] if not h.trail.is_empty() else h.pos
			h.cancel_windup()
			h.dash_left = 0.0
			g.show_fx("shadow_burst", [h.pos])
			h.pos = g.resolve_position(to, h.radius)
			h.prev_pos = h.pos
			h.has_dest = false
			g.show_fx("shadow_burst", [h.pos])
		"stit":
			h.add_shield(power(id, h), d["time"], "D")
		"proud":
			h.add_boost("D", "speed", d["speed"], d["time"])
			g.show_fx("aura", [h, d["time"], color])
		"obnova":
			g.show_fx("ring", [h.pos, d["radius"], color])
			for a in h.kit.allies(h.pos, d["radius"]):
				h.kit.heal(a, power(id, h))
		_:
			var u := target(id, h, p)
			if u == null:
				return false
			g.show_fx("impact", [u, color])
			if id == "tiha":
				u.apply_slow(d["slow"], d["time"])
				g.show_fx("ring", [u.pos, 130.0, color])
			elif id == "zar":
				u.add_burn(h, power(id, h) / d["time"], d["time"], "D")
			else:
				g.deal(h, u, power(id, h), "D")
	return true
