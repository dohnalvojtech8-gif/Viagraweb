extends Kit
## Vandal: každý čtvrtý výstřel vybuchne. Stav je počet nabitých výstřelů.

func passive_text() -> String:
	return "Výbuch za %d poškození, za %d výstřely" % [roundi(hero.passive_value()), hero.data["P"]["every"] - state]


func on_hit(target: Unit, _amount: float) -> void:
	state += 1
	if state < hero.data["P"]["every"]:
		return
	state = 0
	var radius: float = hero.data["P"]["radius"]
	game.show_fx("blast", [target.pos, radius, color("P")])
	for u in foes(target.pos, radius):
		game.deal(hero, u, hero.passive_value(), "P")


func q(p: Vector2) -> void:
	line("Q", p, {"kind": "shell"}, func(u: Unit) -> void:
		game.show_fx("impact", [u, color("Q")])
		hit(u, val("Q", "damage"), "Q"), 99)


func w(p: Vector2) -> void:
	var s := hero.skill("W")
	var z := zone("W", aim("W", p), {"kind": "eclipse", "time": s["pull_time"]})
	z.delay = s["pull_time"]
	z.on_stay = func(u: Unit, delta: float) -> void:
		if u.movable() and z.age < z.delay:
			u.pos = game.resolve_position(u.pos + (z.center - u.pos).limit_length(s["pull_speed"] * delta), u.radius)
	z.on_start = func() -> void: game.show_fx("blast", [z.center, z.radius, color("W")])
	z.on_pulse = func(u: Unit) -> void: hit(u, val("W", "damage"), "W")
	game.add_spell(z)


func e(p: Vector2) -> void:
	var s := hero.skill("E")
	var dir := heading(p)
	game.show_fx("arc", [hero.pos, dir, s["range"], s["angle"], color("E")])
	for u in in_cone("E", p):
		hit(u, val("E", "damage"), "E")
	dash(hero.pos - dir * s["back"], s["speed"])
	hero.face(hero.pos + dir * 100.0)


func r(p: Vector2) -> void:
	var s := hero.skill("R")
	var shot := line("R", p, {"kind": "cannon"}, func(u: Unit) -> void:
		game.show_fx("blast", [u.pos, s["radius"], color("R")])
		var at := u.pos
		hit(u, val("R", "damage"), "R")
		for other in foes(at, s["radius"]):
			if other != u:
				hit(other, val("R", "damage") * s["splash"], "R"))
	shot.heroes_only = true
