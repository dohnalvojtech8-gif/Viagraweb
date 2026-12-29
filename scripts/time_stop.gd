class_name TimeStop
extends Spell
## Zastavený čas: střely v kruhu na chvíli zamrznou a pak letí jinam a za jiného.

const SLOWEST := 1000.0        ## vypuštěné střely letí aspoň takhle rychle
const SHORTEST := 1000.0       ## a aspoň takhle daleko

var center: Vector2
var direction: Vector2
var radius := 350.0
var life := 2.0
var _caught: Array[Spell] = []


func _init(c: Unit, at: Vector2, dir: Vector2, size: float, time: float, new_look: Dictionary) -> void:
	caster = c
	center = at
	direction = dir
	radius = size
	life = time
	look = new_look
	look["radius"] = size


func motion() -> Dictionary:
	return {"at": center, "dir": direction, "life": life, "stop": true}


func tick(delta: float) -> void:
	life -= delta
	for s in game.spells:
		if s.frozen or s.released or not (s is LineShot or s is HomingShot) or s.place().distance_to(center) > radius:
			continue
		if is_instance_valid(s.caster) and s.caster.is_structure():
			continue
		s.frozen = true
		s.set("prev", s.place())
		_caught.append(s)
	if life <= 0.0:
		done = true
		_release()


func _release() -> void:
	for s in _caught:
		if s.done or not game.spells.has(s):
			continue
		if game.remote:
			# Nové střely pošle hostitel. Střely útoků nemají číslo, ty zmizí rovnou tady.
			if s is HomingShot:
				game.end_spell(s)
			continue
		var hero := caster as Hero
		var ours := is_instance_valid(s.caster) and s.caster.team == caster.team
		var next: LineShot
		if s is HomingShot:
			var amount := (s as HomingShot).amount
			var by: Unit = s.caster if ours else caster
			next = _shot((s as HomingShot).speed, 40.0, SHORTEST, s.look, func(u: Unit) -> void: game.deal(by, u, amount))
		else:
			var old := s as LineShot
			next = _shot(old.speed, old.width, maxf(SHORTEST, old.reach - old.travelled), s.look, old.on_hit)
			next.most = old.most
			next.heroes_only = old.heroes_only
			next.on_end = old.on_end
			next.power = old.power
			if not ours:
				next.credit = hero
		next.pos = s.place()
		next.prev = next.pos
		next.mult = s.mult
		next.released = true
		game.end_spell(s)
		game.add_spell(next)


func _shot(speed: float, width: float, reach: float, old_look: Dictionary, call_: Callable) -> LineShot:
	return LineShot.new(caster, center, direction, {"speed": maxf(SLOWEST, speed), "width": width, "range": reach}, old_look.duplicate(), call_)


func place() -> Vector2:
	return center
