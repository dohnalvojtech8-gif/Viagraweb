extends Kit
## Kiril: první útok ze zálohy zraní víc, R odpočítává výbuch čepele.

var _idle := 100.0
var _leap: Hero
var _leap_left := 0.0
var _mark: Hero
var _mark_left := 0.0
var _mark_sum := 0.0
var _again := 0.0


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


func recast(slot: String) -> bool:
	return slot == "R" and _again > 0.0 and _mark == null


func r(p: Vector2) -> void:
	var foe := foe_at("R", p)
	if foe == null:
		return
	_again = 0.0
	game.show_fx("impact", [foe, color("R")])
	if hit(foe, val("R", "damage"), "R"):
		_mark = foe
		_mark_left = hero.skill("R")["time"]
		_mark_sum = 0.0
		game.show_fx("clock", [foe, _mark_left, color("R")])


func on_dealt(victim: Unit, amount: float) -> void:
	if victim == _mark:
		_mark_sum += amount


func on_kill(victim: Unit) -> void:
	if victim == _leap and _leap_left > 0.0:
		hero.cooldowns["E"] = 0.0


func tick(delta: float) -> void:
	super(delta)
	_idle += delta
	if _idle >= hero.data["P"]["wait"]:
		state = 1
	_leap_left = maxf(0.0, _leap_left - delta)
	_again = maxf(0.0, _again - delta)
	if _mark == null:
		return
	_mark_left -= delta
	if not _mark.alive:
		_mark = null
	elif _mark_left <= 0.0:
		var foe := _mark
		_mark = null
		game.show_fx("blast", [foe.pos, 180.0, color("R")])
		if game.can_harm(hero, foe):
			game.deal(hero, foe, _mark_sum * hero.skill("R")["part"], "P")
		if not foe.alive:
			_again = hero.skill("R")["again"]


func reset() -> void:
	super()
	_mark = null
	_again = 0.0
