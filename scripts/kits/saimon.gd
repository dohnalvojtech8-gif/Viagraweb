extends Kit
## Saimon: po schopnosti vystřelí při dalším útoku z obou pistolí (stav 1).

var _run := 0.0


func passive_text() -> String:
	return "Další útok vystřelí dvakrát" if state else "Dvojí výstřel získáš použitím schopnosti"


func before_cast(slot: String) -> void:
	super(slot)
	state = 1


func attack(target: Unit, amount: float) -> void:
	super(target, amount)
	if state == 1:
		state = 0
		later(0.12, func() -> void:
			if is_instance_valid(target) and target.can_be_hit():
				game.add_spell(HomingShot.new(hero, target, amount * hero.data["P"]["part"])))


func q(p: Vector2) -> void:
	var s := hero.skill("Q")
	line("Q", p, {"kind": "bullet"}, func(u: Unit) -> void:
		game.show_fx("impact", [u, color("Q")])
		hit(u, val("Q", "damage"), "Q")
		var next: Unit = null
		var near: float = s["bounce_range"]
		for other in foes(u.pos, s["bounce_range"]):
			var d := other.pos.distance_to(u.pos) - (200.0 if other.kind == Unit.Kind.HERO else 0.0)
			if other != u and d < near:
				near = d
				next = other
		if next:
			var hop := LineShot.new(hero, u.pos, (next.pos - u.pos).normalized(), s, {"kind": "bullet", "color": color("Q")}, func(v: Unit) -> void:
				game.show_fx("impact", [v, color("Q")])
				hit(v, val("Q", "damage") * s["bounce"], "Q"))
			hop.hit[u] = true
			game.add_spell(hop))


func w(_p: Vector2) -> void:
	var s := hero.skill("W")
	_run = s["time"]
	hero.add_boost("W", "speed", s["speed_up"], _run)
	hero.add_boost("W", "rate", val("W", "rate"), _run)
	game.show_fx("aura", [hero, _run, color("W")])


func fires_on_move() -> bool:
	return _run > 0.0


func may_attack() -> bool:
	return hero.boost("storm") <= 0.0


## Nejbližší stěna nebo stavba, nejraději ve směru, kam hráč míří.
func _anchor(p: Vector2) -> Vector2:
	var reach: float = hero.skill("E")["range"]
	var dir := heading(p)
	for turn: float in [0.0, 0.25, -0.25, 0.5, -0.5, 0.8, -0.8, 1.2, -1.2]:
		var way := dir.rotated(turn)
		var d := 160.0
		while d <= reach:
			var at := hero.pos + way * d
			if game.resolve_position(at, 10.0).distance_to(at) > 20.0:
				return game.resolve_position(hero.pos + way * (d - 40.0), hero.radius)
			d += 40.0
	return Vector2.INF


func has_target(slot: String, p: Vector2) -> bool:
	return _anchor(p) != Vector2.INF if slot == "E" else super(slot, p)


func aim(slot: String, p: Vector2) -> Vector2:
	if slot == "E":
		var a := _anchor(p)
		return a if a != Vector2.INF else hero.pos
	return super(slot, p)


func e(p: Vector2) -> void:
	var to := aim("E", p)
	game.show_fx("beam", [hero.pos, to, color("E"), 14.0])
	dash(to, hero.skill("E")["speed"])


func r(_p: Vector2) -> void:
	var s := hero.skill("R")
	hero.add_boost("R", "storm", 1.0, s["duration"])
	hero.add_boost("R", "speed", -s["drag"], s["duration"])
	var z := zone("R", hero.pos, {"kind": "storm"})
	z.follow = hero
	var amount := val("R", "damage") / z.ticks
	z.on_pulse = func(u: Unit) -> void:
		game.show_fx("tracer", [hero, u, color("R")])
		hit(u, amount, "R")
	game.add_spell(z)


func tick(delta: float) -> void:
	super(delta)
	_run = maxf(0.0, _run - delta)


func reset() -> void:
	super()
	_run = 0.0
