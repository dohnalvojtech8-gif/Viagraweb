extends Kit
## Liora: když stojí, roste jí dosah.

var _still := 0.0
var _traps: Array[Trap] = []


func passive_text() -> String:
	return "Dosah +%d" % roundi(_still)


func range_bonus() -> float:
	return _still


func tick(delta: float) -> void:
	super(delta)
	var p: Dictionary = hero.data["P"]
	if hero.pos.distance_squared_to(hero.prev_pos) > 0.5:
		_still = maxf(0.0, _still - 400.0 * delta)
	else:
		_still = minf(p["most"], _still + p["per_second"] * delta)
	state = 1 if _still >= p["most"] else 0


func q(p: Vector2) -> void:
	var s := hero.skill("Q")
	var struck := {}
	for i in [-1, 0, 1]:
		var shot := LineShot.new(hero, hero.pos, heading(p).rotated(deg_to_rad(s["spread"]) * i), s, {"kind": "arrow", "color": color("Q")}, func(u: Unit) -> void:
			game.show_fx("impact", [u, color("Q")])
			if not struck.has(u):
				struck[u] = true
				hit(u, val("Q", "damage"), "Q"))
		game.add_spell(shot)


func w(p: Vector2) -> void:
	var at := aim("W", p)
	var s := hero.skill("W")
	game.reveals.append({"team": hero.team, "pos": at, "radius": s["radius"], "until": game.time + val("W", "time")})
	game.add_spell(Trap.new(hero, at, 0.0, val("W", "time"), {"kind": "seed", "color": color("W")}, func(_u: Unit) -> bool: return false))


func e(p: Vector2) -> void:
	var s := hero.skill("E")
	var t := Trap.new(hero, aim("E", p), s["radius"], s["life"], {"kind": "trap", "color": color("E"), "hidden": true}, Callable())
	t.arm = s["arm"]
	t.on_step = func(u: Unit) -> bool:
		if not t.hits(u):
			return false
		game.show_fx("roots", [u.pos, 120.0, color("E")])
		if hit(u, val("E", "damage"), "E"):
			u.apply_root(val("E", "root"))
		return true
	_traps = _traps.filter(func(x: Trap) -> bool: return not x.done)
	if _traps.size() >= s["most"]:
		_traps.pop_front().life = 0.0
	_traps.append(t)
	game.add_spell(t)


func r(p: Vector2) -> void:
	var z := zone("R", aim("R", p), {"kind": "rain"})
	var amount := val("R", "damage") / z.ticks
	z.on_pulse = func(u: Unit) -> void: hit(u, amount, "R")
	game.add_spell(z)
