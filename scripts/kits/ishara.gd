extends Kit
## Ishara: po každé schopnosti se střídá den (0) a noc (1).

var _night := false


func passive_text() -> String:
	return "Teď je noc, schopnosti zpomalují" if state else "Teď je den, schopnosti pálí za %d" % roundi(hero.passive_value())


func before_cast(slot: String) -> void:
	super(slot)
	_night = state == 1
	state = 1 - state


func _touch(night: bool) -> Callable:
	var p: Dictionary = hero.data["P"]
	return func(u: Unit) -> void:
		if night:
			u.apply_slow(p["slow"], p["slow_time"])
		else:
			u.add_burn(hero, hero.passive_value() / p["time"], p["time"], "P")


func q(p: Vector2) -> void:
	var s := hero.skill("Q")
	var touch := _touch(_night)
	var to := aim("Q", p)
	game.show_fx("beam", [hero.pos, to, Color(0.5, 0.6, 1.0) if _night else color("Q"), s["width"]])
	for u in foes(hero.pos, s["range"]):
		if Geometry2D.get_closest_point_to_segment(u.pos, hero.pos, to).distance_to(u.pos) <= s["width"] + u.radius and hit(u, val("Q", "damage"), "Q"):
			touch.call(u)


func w(p: Vector2) -> void:
	var z := zone("W", aim("W", p), {"kind": "dusk"})
	var amount := val("W", "damage") / z.ticks
	var touch := _touch(_night)
	z.on_pulse = func(u: Unit) -> void:
		if hit(u, amount, "W"):
			touch.call(u)
	game.add_spell(z)


func e(_p: Vector2) -> void:
	hero.stealth_left = val("E", "time")
	hero.add_boost("E", "speed", hero.skill("E")["speed_up"], hero.stealth_left)
	game.show_fx("shadow_burst", [hero.pos])


func r(p: Vector2) -> void:
	var at := aim("R", p)
	for night: bool in [_night, not _night]:
		var second := night != _night
		var amount := val("R", "again" if second else "damage")
		var z := zone("R", at, {"kind": "moonfall" if night else "sunfall", "color": Color(0.5, 0.6, 1.0) if night else color("R")})
		if second:
			z.delay += hero.skill("R")["gap"]
		var touch := _touch(night)
		z.on_start = func() -> void: game.show_fx("blast", [at, z.radius, z.look["color"]])
		z.on_pulse = func(u: Unit) -> void:
			if hit(u, amount, "R"):
				touch.call(u)
		game.add_spell(z)
