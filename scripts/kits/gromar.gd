extends Kit
## Gromar: mimo boj mu naroste kamenný štít.

func passive_text() -> String:
	return "Štít %d" % roundi(hero.max_hp * hero.data["P"]["part"])


func tick(delta: float) -> void:
	super(delta)
	var p: Dictionary = hero.data["P"]
	if not hero.in_combat(p["wait"]) and not hero.shields.any(func(s: Dictionary) -> bool: return s["tag"] == "P"):
		hero.add_shield(hero.max_hp * p["part"], 100000.0, "P")


func q(p: Vector2) -> void:
	line("Q", p, {"kind": "quake"}, func(u: Unit) -> void:
		if hit(u, val("Q", "damage"), "Q"):
			u.apply_slow(val("Q", "slow"), hero.skill("Q")["slow_time"]), 99)


func w(p: Vector2) -> void:
	var at := aim("W", p)
	game.add_spell(Barrier.new(hero, at, heading(p).orthogonal(), hero.skill("W")["radius"], val("W", "time"), true, {"kind": "stone_wall", "color": color("W")}))


func e(p: Vector2) -> void:
	var s := hero.skill("E")
	var dir := heading(p)
	dash(aim("E", p), s["speed"], func(u: Unit) -> void:
		game.show_fx("impact", [u, color("E")])
		if hit(u, val("E", "damage"), "E"):
			push(u, dir, s["push"], 0.35))


func r(_p: Vector2) -> void:
	var radius: float = hero.skill("R")["radius"]
	game.show_fx("volcano", [hero.pos, radius])
	for u in foes(hero.pos, radius):
		if hit(u, val("R", "damage"), "R"):
			u.apply_air(val("R", "air"))
	var z := zone("R", hero.pos, {"kind": "lava"})
	z.ticks = 8
	var amount := val("R", "burn") * z.duration / z.ticks
	z.on_pulse = func(u: Unit) -> void: hit(u, amount, "R")
	game.add_spell(z)
