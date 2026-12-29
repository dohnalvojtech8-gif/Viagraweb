extends Kit
## Bastin: čím méně životů, tím víc vydrží. R si pamatuje rány a hodí je zpátky (stav 1).

var _teeth := 0.0
var _mind := 0.0                       ## jak dlouho si ještě pamatuje rány
var _scars: Array[Dictionary] = []    ## from, slot, amount, time


func passive_text() -> String:
	return "Teď dostáváš o %d %% menší poškození" % roundi(_tough() * 100.0)


func _tough() -> float:
	return hero.data["P"]["most"] * (1.0 - hero.hp / hero.max_hp)


func taken(amount: float, _source: Unit) -> float:
	var out := amount * (1.0 - _tough())
	if _mind > 0.0:
		out *= 1.0 - hero.skill("R")["less"]
	if _teeth > 0.0:
		var back := out * val("W", "back")
		later(0.0, func() -> void:
			if hero.alive:
				hero.hp = minf(hero.max_hp, hero.hp + back))
	return out


func q(p: Vector2) -> void:
	var s := hero.skill("Q")
	game.show_fx("arc", [hero.pos, heading(p), s["range"], s["angle"], color("Q")])
	for u in in_cone("Q", p):
		hit(u, val("Q", "damage"), "Q")


func w(_p: Vector2) -> void:
	_teeth = hero.skill("W")["time"]
	game.show_fx("aura", [hero, _teeth, color("W")])


func e(p: Vector2) -> void:
	var s := hero.skill("E")
	var dir := heading(p)
	dash(aim("E", p), s["speed"], func(u: Unit) -> void:
		game.show_fx("impact", [u, color("E")])
		if hit(u, val("E", "damage"), "E"):
			push(u, dir, s["push"]))


func r(_p: Vector2) -> void:
	_scars.clear()
	_mind = hero.skill("R")["time"]
	state = 1
	game.show_fx("scars", [hero, _mind, color("R")])


## Dávky jedné schopnosti do vteřiny po sobě jsou jedna jizva.
func on_struck(source: Hero, slot: String, amount: float) -> void:
	if _mind <= 0.0:
		return
	for x in _scars:
		if x["from"] == source and x["slot"] == slot and game.time - x["time"] < 1.0:
			x["amount"] += amount
			x["time"] = game.time
			return
	if _scars.size() < hero.skill("R")["most"]:
		_scars.append({"from": source, "slot": slot, "amount": amount, "time": game.time})
		game.show_fx("scar", [hero, _scars.size(), color("R")])


func _throw_back() -> void:
	var s := hero.skill("R")
	state = 0
	game.show_fx("blast", [hero.pos, s["radius"], color("R")])
	for u in foes(hero.pos, s["radius"]):
		hit(u, val("R", "damage"), "R")
	for i in _scars.size():
		var x := _scars[i]
		var foe: Hero = x["from"]
		var amount: float = x["amount"] * val("R", "part")
		later(0.08 * i, func() -> void:
			if not foe.alive or not hero.alive:
				return
			var shot := LineShot.new(hero, hero.pos, heading(foe.pos), s, {"kind": "scar", "color": color("R")}, func(u: Unit) -> void:
				game.show_fx("impact", [u, color("R")])
				hit(u, amount, "R"))
			shot.heroes_only = true
			shot.power = amount
			game.add_spell(shot))
	_scars.clear()


func tick(delta: float) -> void:
	super(delta)
	_teeth = maxf(0.0, _teeth - delta)
	if _mind > 0.0:
		_mind -= delta
		if _mind <= 0.0:
			_throw_back()


func reset() -> void:
	super()
	_teeth = 0.0
	_mind = 0.0
	state = 0
	_scars.clear()
