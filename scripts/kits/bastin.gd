extends Kit
## Bastin: čím méně životů, tím víc vydrží.

var _teeth := 0.0


func passive_text() -> String:
	return "Teď dostáváš o %d %% menší poškození" % roundi(_tough() * 100.0)


func _tough() -> float:
	return hero.data["P"]["most"] * (1.0 - hero.hp / hero.max_hp)


func taken(amount: float, _source: Unit) -> float:
	var out := amount * (1.0 - _tough())
	if _teeth > 0.0:
		var back := out * val("W", "back")
		later(0.0, func() -> void:
			if hero.alive:
				hero.hp = minf(hero.max_hp, hero.hp + back))
	return out


func q(p: Vector2) -> void:
	var s := hero.skill("Q")
	game.show_fx("arc", [hero.pos, heading(p), s["range"], s["angle"], color("Q")])
	for u in in_cone("Q", p):
		hit(u, val("Q", "damage"), "Q")


func w(_p: Vector2) -> void:
	_teeth = hero.skill("W")["time"]
	game.show_fx("aura", [hero, _teeth, color("W")])


func e(p: Vector2) -> void:
	var s := hero.skill("E")
	var dir := heading(p)
	dash(aim("E", p), s["speed"], func(u: Unit) -> void:
		game.show_fx("impact", [u, color("E")])
		if hit(u, val("E", "damage"), "E"):
			push(u, dir, s["push"]))


func r(_p: Vector2) -> void:
	hero.deathless_left = val("R", "time")
	game.show_fx("aura", [hero, hero.deathless_left, color("R")])
	game.show_fx("ring", [hero.pos, 260.0, color("R")])


func tick(delta: float) -> void:
	super(delta)
	_teeth = maxf(0.0, _teeth - delta)


func reset() -> void:
	super()
	_teeth = 0.0
