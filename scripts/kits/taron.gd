extends Kit
## Taron: každý třetí útok zopakuje dvojník, E se dá vrátit.

var _attacks := 0
var _lost: Array = []             ## [čas, kolik životů]
var _origin := Vector2.ZERO
var _return_left := 0.0


func passive_text() -> String:
	return "Ozvěna za %d útoky" % (hero.data["P"]["every"] - _attacks)


func on_hit(target: Unit, amount: float) -> void:
	_attacks += 1
	if _attacks < hero.data["P"]["every"]:
		return
	_attacks = 0
	later(0.2, func() -> void:
		if is_instance_valid(target) and game.can_harm(hero, target):
			game.show_fx("echo", [hero, target.pos])
			game.deal(hero, target, amount * hero.data["P"]["part"], ""))


func taken(amount: float, _source: Unit) -> float:
	_lost.append([game.time, amount])
	return amount


func q(p: Vector2) -> void:
	var s := hero.skill("Q")
	game.show_fx("arc", [hero.pos, heading(p), s["range"], s["angle"], color("Q")])
	for u in in_cone("Q", p):
		hit(u, val("Q", "damage"), "Q")


func w(_p: Vector2) -> void:
	var sum := 0.0
	for l: Array in _lost:
		if game.time - l[0] <= hero.skill("W")["time"]:
			sum += l[1]
	_lost.clear()
	heal(hero, sum * val("W", "back"))
	game.show_fx("ring", [hero.pos, 180.0, color("W")])


func recast(slot: String) -> bool:
	return slot == "E" and _return_left > 0.0


func use(slot: String, p: Vector2) -> bool:
	if slot == "E" and _return_left > 0.0:
		_return_left = 0.0
		state = 0
		dash(_origin, 2200.0)
		return false
	return super(slot, p)


func e(p: Vector2) -> void:
	_origin = hero.pos
	_return_left = hero.skill("E")["back_time"]
	state = 1
	game.show_fx("ghost", [hero, hero.pos, _return_left])
	dash(aim("E", p), hero.skill("E")["speed"])


func r(_p: Vector2) -> void:
	var s := hero.skill("R")
	game.show_fx("ring", [hero.pos, s["radius"], color("R")])
	for i: int in s["hits"]:
		later(i * s["gap"], func() -> void:
			if not hero.alive:
				return
			var list: Array = foe_heroes(hero.pos, s["radius"])
			if list.is_empty():
				list = foes(hero.pos, s["radius"])
			if list.is_empty():
				return
			var u: Unit = list[i % list.size()]
			game.show_fx("echo", [hero, u.pos])
			hit(u, val("R", "damage"), "R"))


func tick(delta: float) -> void:
	super(delta)
	if _return_left > 0.0:
		_return_left -= delta
		if _return_left <= 0.0:
			state = 0
	while not _lost.is_empty() and game.time - _lost[0][0] > 3.0:
		_lost.pop_front()


func reset() -> void:
	super()
	_return_left = 0.0
	_lost.clear()
	state = 0
