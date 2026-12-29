extends Kit
## Dexa: spojenci těsně za ní dostávají menší poškození (počítá Game).

func passive_text() -> String:
	return "Spojenci za tebou dostávají o 10 % menší poškození"


func covers(ally: Hero) -> bool:
	var p: Dictionary = hero.data["P"]
	return ally != hero and hero.alive and ally.pos.distance_to(hero.pos) <= p["radius"] and (ally.pos - hero.pos).dot(hero.facing) < 0.0


func q(p: Vector2) -> void:
	var s := hero.skill("Q")
	game.show_fx("arc", [hero.pos, heading(p), s["range"], s["angle"], color("Q")])
	for u in in_cone("Q", p):
		if hit(u, val("Q", "damage"), "Q"):
			u.apply_stun(val("Q", "stun"))


func w(p: Vector2) -> void:
	var at := hero.pos + heading(p) * maxf(140.0, hero.pos.distance_to(aim("W", p)))
	game.add_spell(Barrier.new(hero, at, heading(p).orthogonal(), hero.skill("W")["radius"], val("W", "time"), false, {"kind": "light_wall", "color": color("W")}))


func e(p: Vector2) -> void:
	var a := ally_at("E", p)
	if a == null:
		return
	var s := hero.skill("E")
	dash(a.pos + (hero.pos - a.pos).normalized() * (a.radius + hero.radius), s["speed"], Callable(), func() -> void:
		for h: Hero in [a, hero]:
			if h.alive:
				h.add_shield(val("E", "shield"), s["time"], "E")
		help(a))


func r(_p: Vector2) -> void:
	var s := hero.skill("R")
	game.show_fx("sunburst", [hero.pos, s["radius"], color("R")])
	for u in foes(hero.pos, s["radius"]):
		if hit(u, val("R", "damage"), "R"):
			u.apply_stun(val("R", "stun"))
	for a in allies(hero.pos, s["radius"]):
		a.add_boost("dexa", "guard", s["less"], s["time"])
		help(a)
		game.show_fx("aura", [a, s["time"], color("R")])
