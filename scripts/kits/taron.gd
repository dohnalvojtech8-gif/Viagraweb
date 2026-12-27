extends Kit
## Taron: každý třetí útok zopakuje dvojník, E se dá vrátit.

var _attacks := 0
var _lost: Array = []             ## [čas, kolik životů]
var _origin := Vector2.ZERO
var _return_left := 0.0
var _tape := PackedVector2Array()   ## kudy šel poslední 4 s
var _deeds: Array = []              ## [čas, co udělal]
var _tape_wait := 0.0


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


func attack(target: Unit, amount: float) -> void:
	super(target, amount)
	_remember(func(at: Vector2, part: float) -> void:
		var u := target if is_instance_valid(target) and game.can_harm(hero, target) else null
		if u == null or u.pos.distance_to(at) > hero.reach() + hero.radius + u.radius + 60.0:
			var near := foes(at, hero.reach() + hero.radius)
			u = near[0] if not near.is_empty() else null
		if u:
			game.show_fx("echo", [hero, u.pos])
			game.deal(hero, u, amount * part, ""))


func q(p: Vector2) -> void:
	var dir := heading(p)
	var amount := val("Q", "damage")
	_cut(hero.pos, dir, amount)
	_remember(func(at: Vector2, part: float) -> void: _cut(at, dir, amount * part))


func _cut(at: Vector2, dir: Vector2, amount: float) -> void:
	var s := hero.skill("Q")
	game.show_fx("arc", [at, dir, s["range"], s["angle"], color("Q")])
	for u in in_cone_from(at, dir, s["range"], s["angle"]):
		hit(u, amount, "Q")


## Kolik toho dvojník může zopakovat.
func recorded() -> int:
	return _deeds.size()


## Zapíše, co právě udělal, ať to dvojník může zopakovat jinde a slaběji.
func _remember(deed: Callable) -> void:
	_deeds.append([game.time, deed])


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
	var part := val("R", "part")
	var start: float = game.time - (_tape.size() - 1) * Replay.STEP
	var double := Replay.new(hero, _tape.duplicate(), {"kind": "replay", "color": color("R")})
	for d: Array in _deeds:
		if d[0] >= start:
			double.deeds.append([d[0] - start, (d[1] as Callable).bind(part)])
	game.show_fx("ring", [_tape[0], 160.0, color("R")])
	game.add_spell(double)


func tick(delta: float) -> void:
	super(delta)
	var long: float = hero.skill("R")["time"]
	_tape_wait -= delta
	if _tape.is_empty() or _tape_wait <= 0.0:
		_tape_wait += Replay.STEP
		_tape.append(hero.pos)
		if _tape.size() > roundi(long / Replay.STEP) + 1:
			_tape.remove_at(0)
	while not _deeds.is_empty() and game.time - _deeds[0][0] > long:
		_deeds.pop_front()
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
	_tape.clear()
	_deeds.clear()
	_tape_wait = 0.0
	state = 0
