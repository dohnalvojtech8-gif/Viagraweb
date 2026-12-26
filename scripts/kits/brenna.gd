extends Kit
## Brenna: útoky ji rozžhavují, Q přepíná čepele (0) a kladivo (1), R vykove obří zbraň (+2).

var heat := 0.0
var _hammer := false
var _temper := 0.0
var _master := 0.0


func passive_text() -> String:
	return "Žár %d ze 100%s" % [roundi(heat), ", poškození +10 %" if _hot() else ""]


func _hot() -> bool:
	return heat >= hero.data["P"]["hot"]


func power(_tag: String) -> float:
	return hero.data["P"]["bonus"] if _hot() else 0.0


func on_hit(target: Unit, amount: float) -> void:
	heat = minf(100.0, heat + hero.data["P"]["per_attack"])
	if _master > 0.0:
		game.show_fx("ring", [target.pos, 220.0, color("R")])
		for u in foes(target.pos, 220.0):
			if u != target:
				game.deal(hero, u, amount * hero.skill("R")["splash"], "")


func rate_bonus() -> float:
	return val("Q", "rate") if hero.ranks["Q"] > 0 and not _hammer else 0.0


func damage_bonus() -> float:
	return (val("Q", "power") if hero.ranks["Q"] > 0 and _hammer else 0.0) + (val("R", "power") if _master > 0.0 else 0.0)


func range_bonus() -> float:
	return hero.skill("R")["reach"] if _master > 0.0 else 0.0


func q(_p: Vector2) -> void:
	_hammer = not _hammer
	game.show_fx("ring", [hero.pos, 140.0, color("Q")])


func w(_p: Vector2) -> void:
	_temper = hero.skill("W")["time"]
	game.show_fx("aura", [hero, _temper, color("W")])


func e(p: Vector2) -> void:
	line("E", p, {"kind": "chain"}, func(u: Unit) -> void:
		game.show_fx("impact", [u, color("E")])
		hit(u, val("E", "damage"), "E")
		var stop := u.pos + (hero.pos - u.pos).normalized() * (hero.radius + u.radius + 15.0)
		dash(stop, 1700.0))


func r(_p: Vector2) -> void:
	_master = hero.skill("R")["time"]
	heat = 100.0
	game.show_fx("volcano", [hero.pos, 220.0])


func taken(amount: float, _source: Unit) -> float:
	return amount * (1.0 - val("W", "less")) if _temper > 0.0 else amount


func tick(delta: float) -> void:
	super(delta)
	_temper = maxf(0.0, _temper - delta)
	_master = maxf(0.0, _master - delta)
	if not hero.in_combat(3.0):
		heat = maxf(0.0, heat - hero.data["P"]["cool"] * delta)
	state = (1 if _hammer else 0) + (2 if _master > 0.0 else 0) + (4 if _hot() else 0)


func reset() -> void:
	super()
	heat = 0.0
	_master = 0.0
	_temper = 0.0
