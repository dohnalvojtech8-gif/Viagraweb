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


## Kde budou obě díry. Bez tažení je první těsně před Vandalem a druhá u kurzoru.
func holes(p: Vector2, to: Vector2) -> Array[Vector2]:
	var s := hero.skill("R")
	var a := aim("R", p)
	var b := to
	if not to.is_finite() or to.distance_to(p) < 150.0:
		b = a
		a = hero.pos + heading(p) * minf(260.0, hero.pos.distance_to(a) * 0.4)
	return [a, a + (b - a).limit_length(s["apart"])]


func r(p: Vector2) -> void:
	var s := hero.skill("R")
	var at := holes(p, hero.cast_to)
	var rift := Rift.new(hero, at[0], at[1], val("R", "time"), {"kind": "rift", "color": color("R")})
	rift.bonus = val("R", "bonus")
	game.add_spell(rift)
	for hole in at:
		game.show_fx("blast", [hole, s["radius"], color("R")])
		for u in foes(hole, s["radius"]):
			hit(u, val("R", "damage"), "R")
