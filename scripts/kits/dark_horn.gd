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
	var z := zone("R", aim("R", p), {"kind": "hungry_eclipse"})
	var slow: float = s["slow"]
	var amount := val("R", "damage")
	var most := val("R", "most")
	var eaten := [0.0]
	z.ticks = 0
	z.on_stay = func(u: Unit, _d: float) -> void: u.apply_slow(slow, 0.25)
	z.on_tick = func(_d: float) -> void:
		for x: Spell in game.spells.duplicate():
			if x.done or x.frozen or not is_instance_valid(x.caster) or x.caster.team == hero.team or x.place().distance_to(z.center) > z.radius:
				continue
			if x is LineShot:
				eaten[0] += x.power * x.mult
			elif x is Zone and (x as Zone).follow == null and not x is Drift:
				eaten[0] += (x as Zone).rest() * x.mult
			else:
				continue
			game.show_fx("devour", [x.place(), z.center, x.look.get("color", color("R"))])
			game.end_spell(x)
	z.on_done = func() -> void:
		game.show_fx("eclipse_burst", [z.center, z.radius])
		for u in foes(z.center, z.radius):
			hit(u, amount + minf(most, eaten[0] * s["part"]), "R")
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
