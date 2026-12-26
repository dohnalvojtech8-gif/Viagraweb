extends Kit
## Dark Horn: W soupeře označí modře, Q značku odpálí.

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _blink := 0.0


func mark_damage() -> float:
	return hero.passive_value()


func passive_text() -> String:
	return "Odpálení značky: %d poškození" % roundi(mark_damage())


func q(p: Vector2) -> void:
	line("Q", p, {"kind": "red_bolt"}, func(u: Unit) -> void:
		game.show_fx("red_impact", [u])
		if hit(u, val("Q", "damage"), "Q") and u.mark_left > 0.0 and u.mark_owner == hero:
			u.mark_left = 0.0
			game.show_fx("mark_burst", [u])
			game.deal(hero, u, mark_damage(), "P"))


func w(p: Vector2) -> void:
	var z := zone("W", aim("W", p), {"kind": "blue_field"})
	var amount := val("W", "damage") / z.ticks
	var slow := val("W", "slow")
	z.on_stay = func(u: Unit, _d: float) -> void:
		if z.age >= z.delay:
			u.apply_slow(slow, 0.25)
	z.on_pulse = func(u: Unit) -> void:
		if hit(u, amount, "W"):
			u.mark_left = hero.data["P"]["time"]
			u.mark_owner = hero
	game.add_spell(z)


func e(p: Vector2) -> void:
	_from = hero.pos
	_to = game.resolve_position(aim("E", p), hero.radius)
	_blink = hero.skill("E")["hidden"]
	hero.order_stop()
	hero.untargetable = true
	game.show_fx("shadow_burst", [hero.pos])


func r(p: Vector2) -> void:
	var s := hero.skill("R")
	var z := zone("R", aim("R", p), {"kind": "eclipse", "time": s["pull_time"]})
	z.delay = s["pull_time"]
	var amount := val("R", "damage")
	z.on_stay = func(u: Unit, delta: float) -> void:
		if u.movable() and z.age < z.delay:
			u.pos = game.resolve_position(u.pos + (z.center - u.pos).limit_length(s["pull_speed"] * delta), u.radius)
	z.on_start = func() -> void: game.show_fx("eclipse_burst", [z.center, z.radius])
	z.on_pulse = func(u: Unit) -> void: hit(u, amount, "R")
	game.add_spell(z)


func tick(delta: float) -> void:
	super(delta)
	if _blink <= 0.0:
		return
	_blink -= delta
	var total: float = hero.skill("E")["hidden"]
	hero.pos = _from.lerp(_to, smoothstep(0.0, 1.0, 1.0 - maxf(_blink, 0.0) / total))
	if _blink <= 0.0:
		hero.untargetable = false
		game.show_fx("shadow_burst", [hero.pos])


func reset() -> void:
	super()
	_blink = 0.0
