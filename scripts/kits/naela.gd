extends Kit
## Naela: každá třetí schopnost je silnější.

var _boosted := false


func passive_text() -> String:
	var left: int = hero.data["P"]["every"] - state
	return "Další schopnost bude silnější o 35 %" if left == 1 else "Silnější schopnost za %d" % left


func before_cast(slot: String) -> void:
	super(slot)
	state += 1
	_boosted = state >= hero.data["P"]["every"]
	if _boosted:
		state = 0
		game.show_fx("ring", [hero.pos, 170.0, color("P")])


func _amount(slot: String) -> float:
	return val(slot, "damage") * (1.0 + (hero.data["P"]["bonus"] if _boosted else 0.0))


func q(p: Vector2) -> void:
	var amount := _amount("Q")
	line("Q", p, {"kind": "spear"}, func(u: Unit) -> void:
		game.show_fx("impact", [u, color("Q")])
		hit(u, amount, "Q"), 2)


func w(p: Vector2) -> void:
	var z := zone("W", aim("W", p), {"kind": "geyser"})
	var amount := _amount("W")
	var air := val("W", "air")
	z.on_start = func() -> void: game.show_fx("geyser", [z.center, z.radius, color("W")])
	z.on_pulse = func(u: Unit) -> void:
		if hit(u, amount, "W"):
			u.apply_air(air)
	game.add_spell(z)


func e(p: Vector2) -> void:
	dash(aim("E", p), hero.skill("E")["speed"])


func r(p: Vector2) -> void:
	var foe := foe_at("R", p)
	if foe == null or game.warded(hero, foe, "R"):
		return
	var time := val("R", "time")
	hero.duel = foe
	hero.duel_left = time
	foe.duel = hero
	foe.duel_left = time
	foe.start_dash(hero.pos + (foe.pos - hero.pos).limit_length(260.0), 0.35)
	foe.add_burn(hero, _amount("R") / time, time, "R")
	var z := Zone.new(hero, hero.pos, 420.0, {"kind": "depth", "color": color("R")})
	z.follow = hero
	z.duration = time
	game.add_spell(z)
