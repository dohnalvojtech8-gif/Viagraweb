extends Kit
## Orsek: za pomoc spojenci dostane zlato, půjčený štít se vrátí jako léčení.

var _paid := -100.0


func passive_text() -> String:
	return "%d zlata, nejvýš jednou za 6 s" % roundi(hero.data["P"]["gold"])


func help(ally: Hero) -> void:
	super(ally)
	if ally != hero and game.time - _paid >= hero.data["P"]["wait"]:
		_paid = game.time
		game.give_gold(hero, hero.data["P"]["gold"], hero)


func q(p: Vector2) -> void:
	line("Q", p, {"kind": "pearl"}, func(u: Unit) -> void:
		game.show_fx("impact", [u, color("Q")])
		if hit(u, val("Q", "damage"), "Q"):
			u.apply_slow(val("Q", "slow"), hero.skill("Q")["slow_time"]))


func w(p: Vector2) -> void:
	var a := ally_at("W", p)
	if a == null:
		return
	var time: float = hero.skill("W")["time"]
	a.add_shield(val("W", "shield"), time, "loan")
	help(a)
	a.loan = val("W", "heal")


func e(p: Vector2) -> void:
	var a := ally_at("E", p)
	if a == null:
		return
	var here := hero.pos
	var there := a.pos
	for pair: Array in [[hero, there], [a, here]]:
		var h: Hero = pair[0]
		h.dash_left = 0.0
		h.has_dest = false
		game.show_fx("shadow_burst", [h.pos])
		h.pos = game.resolve_position(pair[1], h.radius)
		h.prev_pos = h.pos
	help(a)


func r(p: Vector2) -> void:
	var foe := foe_at("R", p)
	if foe == null or game.warded(hero, foe, "R"):
		return
	var time: float = hero.skill("R")["time"]
	foe.offer = {"from": hero, "gold": roundf(val("R", "gold")), "price": roundf(val("R", "price")), "left": time}
	game.show_fx("contract", [foe, time, color("R")])
