extends Kit
## Murgan: ke zraněným běží rychleji, W ho schová pod zem (stav 1).

var _scent := false
var _sniff := 0.0


func passive_text() -> String:
	return "Cítíš zraněného soupeře, rychlost +15 %" if _scent else "Žádný zraněný soupeř poblíž"


func speed_bonus() -> float:
	return hero.data["P"]["speed_up"] if _scent else 0.0


func q(p: Vector2) -> void:
	var s := hero.skill("Q")
	var dir := heading(p)
	var cut := func(turn: float) -> void:
		if hero.alive:
			game.show_fx("arc", [hero.pos, dir.rotated(turn), s["range"], s["angle"], color("Q")])
			for u in in_cone("Q", hero.pos + dir * 100.0):
				hit(u, val("Q", "damage") * 0.5, "Q")
	cut.call(0.2)
	later(0.2, cut.bind(-0.2))


func w(_p: Vector2) -> void:
	hero.stealth_left = val("W", "time")
	hero.add_boost("W", "speed", hero.skill("W")["speed_up"], hero.stealth_left)
	game.show_fx("dig", [hero.pos])


func e(p: Vector2) -> void:
	dash(aim("E", p), hero.skill("E")["speed"], Callable(), func() -> void:
		if not hero.alive:
			return
		var s := hero.skill("E")
		game.show_fx("dig", [hero.pos])
		game.show_fx("ring", [hero.pos, s["radius"], color("E")])
		for u in foes(hero.pos, s["radius"]):
			if hit(u, val("E", "damage"), "E"):
				u.apply_air(val("E", "air")))


func r(_p: Vector2) -> void:
	var radius: float = hero.skill("R")["radius"]
	game.show_fx("roots", [hero.pos, radius, color("R")])
	for u in foes(hero.pos, radius):
		if hit(u, val("R", "damage"), "R"):
			u.apply_fear(val("R", "fear"), hero.pos)


func tick(delta: float) -> void:
	super(delta)
	state = 1 if hero.stealth_left > 0.0 else 0
	_sniff -= delta
	if _sniff > 0.0:
		return
	_sniff = 0.25
	_scent = false
	var p: Dictionary = hero.data["P"]
	for h in game.heroes:
		if h.team != hero.team and h.alive and h.hp < h.max_hp * p["below"] and h.pos.distance_to(hero.pos) < p["radius"]:
			_scent = true
