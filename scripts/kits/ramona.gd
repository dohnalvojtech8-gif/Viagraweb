extends Kit
## Ramona: poblíž spojenců běhá rychleji.

var _near := false
var _look := 0.0


func passive_text() -> String:
	return "Spojenec je poblíž, rychlost +8 %" if _near else "Poblíž není žádný spojenec"


func speed_bonus() -> float:
	return hero.data["P"]["speed_up"] if _near else 0.0


func tick(delta: float) -> void:
	super(delta)
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		_near = allies(hero.pos, hero.data["P"]["radius"]).size() > 1


func q(p: Vector2) -> void:
	line("Q", p, {"kind": "quake"}, func(u: Unit) -> void:
		game.show_fx("impact", [u, color("Q")])
		if hit(u, val("Q", "damage"), "Q"):
			u.apply_slow(val("Q", "slow"), hero.skill("Q")["slow_time"]))


func w(p: Vector2) -> void:
	var a := ally_at("W", p)
	if a == null:
		return
	heal(a, val("W", "heal"))
	a.add_shield(val("W", "shield"), hero.skill("W")["time"], "W")
	help(a)


func e(p: Vector2) -> void:
	line("E", p, {"kind": "curse"}, func(u: Unit) -> void:
		if hit(u, 0.0, "E"):
			u.apply_stun(val("E", "stun"))
			u.mummy_left = val("E", "stun")
			game.show_fx("ring", [u.pos, 120.0, color("E")]))


## Požehnání platí jejímu střelci. Když není poblíž, dostane ho vybraný spojenec.
func ally_at(slot: String, p: Vector2) -> Hero:
	if slot == "R":
		for h in game.heroes:
			if h.team == hero.team and h.role == "AD carry" and h.alive and h.pos.distance_to(hero.pos) <= hero.skill("R")["range"]:
				return h
	return super(slot, p)


func r(p: Vector2) -> void:
	var a := ally_at("R", p)
	if a == null:
		return
	var s := hero.skill("R")
	a.add_shield(val("R", "shield"), s["time"], "R")
	a.add_boost("ramona", "speed", s["speed_up"], s["time"])
	a.add_boost("ramona", "power", s["power"], s["time"])
	a.add_boost("ramona", "regen", val("R", "regen"), s["time"])
	help(a)
	game.show_fx("aura", [a, s["time"], color("R")])
	game.show_fx("ring", [a.pos, 220.0, color("R")])
