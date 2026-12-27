extends Kit
## Kiril: první útok ze zálohy zraní víc, R zaplaví okolí a schová ho ve vodě.

var _idle := 100.0
var _leap: Hero
var _leap_left := 0.0
var _sea: Zone                        ## Potopa
var _shown := 0.0                     ## po útoku je na okamžik vidět


func passive_text() -> String:
	return "Útok ze zálohy +%d poškození%s" % [roundi(hero.passive_value()), ", připraven" if state else ""]


func on_hit(target: Unit, _amount: float) -> void:
	if state == 1:
		game.show_fx("impact", [target, color("P")])
		game.deal(hero, target, hero.passive_value(), "P")
	_idle = 0.0
	state = 0


func q(p: Vector2) -> void:
	var s := hero.skill("Q")
	var amount := val("Q", "damage") * 0.5
	var dir := heading(p)
	var cut := func(second: bool) -> void:
		if not hero.alive:
			return
		game.show_fx("arc", [hero.pos, dir if not second else dir.rotated(0.15), s["range"], s["angle"], color("Q")])
		for u in in_cone("Q", hero.pos + dir * 100.0):
			var alone := second and u.kind == Unit.Kind.HERO and game.friends_near(u, s["alone_radius"]) == 0
			hit(u, amount * (1.0 + s["alone"] if alone else 1.0), "Q")
	cut.call(false)
	later(0.18, cut.bind(true))


func w(_p: Vector2) -> void:
	hero.stealth_left = val("W", "time")
	hero.add_boost("W", "speed", hero.skill("W")["speed_up"], hero.stealth_left)
	state = 1
	game.show_fx("puddle", [hero.pos, color("W")])


func e(p: Vector2) -> void:
	var foe := foe_at("E", p)
	if foe == null:
		return
	var stop := foe.pos + (hero.pos - foe.pos).normalized() * (hero.radius + foe.radius + 10.0)
	dash(stop, hero.skill("E")["speed"], Callable(), func() -> void:
		if hero.alive and is_instance_valid(foe) and hero.edge_distance(foe) < 200.0:
			game.show_fx("impact", [foe, color("E")])
			hit(foe, val("E", "damage"), "E")
			hero.order_attack(foe))
	_leap = foe
	_leap_left = hero.skill("E")["reset"]


func r(p: Vector2) -> void:
	var s := hero.skill("R")
	var slow: float = s["slow"]
	var amount := val("R", "damage")
	var z := zone("R", aim("R", p), {"kind": "flood"})
	z.on_pulse = func(u: Unit) -> void: hit(u, amount, "R")
	z.on_stay = func(u: Unit, _d: float) -> void: u.apply_slow(slow, 0.25)
	_sea = z
	_shown = 0.0
	game.reveals.append({"team": hero.team, "pos": z.center, "radius": z.radius, "until": game.time + z.duration})
	game.add_spell(z)


func _in_water() -> bool:
	return _sea != null and not _sea.done and hero.pos.distance_to(_sea.center) <= _sea.radius


func speed_bonus() -> float:
	return hero.skill("R")["speed_up"] if _in_water() else 0.0


func attack(target: Unit, amount: float) -> void:
	_shown = hero.skill("R")["shown"]
	super(target, amount)


func before_cast(slot: String) -> void:
	super(slot)
	_shown = hero.skill("R")["shown"]


func on_kill(victim: Unit) -> void:
	if victim == _leap and _leap_left > 0.0:
		hero.cooldowns["E"] = 0.0


func tick(delta: float) -> void:
	super(delta)
	_idle += delta
	if _idle >= hero.data["P"]["wait"]:
		state = 1
	_leap_left = maxf(0.0, _leap_left - delta)
	_shown = maxf(0.0, _shown - delta)
	if _in_water() and _shown <= 0.0:
		hero.stealth_left = maxf(hero.stealth_left, 0.15)


func reset() -> void:
	super()
	_sea = null
