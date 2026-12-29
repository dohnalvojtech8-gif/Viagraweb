class_name Rift
extends Spell
## Díra ve světě: dvě spojené díry. Střely a schopnosti vletí jednou a vyletí druhou, hrdinové neprojdou.

const HOLE := 130.0

var a: Vector2
var b: Vector2
var life := 6.0
var bonus := 0.0               ## o kolik zesílí schopnosti a střely toho, kdo ji otevřel
var _passed := {}


func _init(c: Unit, from: Vector2, to: Vector2, time: float, new_look: Dictionary) -> void:
	caster = c
	a = from
	b = to
	life = time
	look = new_look
	look["radius"] = HOLE


func motion() -> Dictionary:
	return {"at": a, "to": b, "life": life, "rift": true}


func tick(delta: float) -> void:
	life -= delta
	done = life <= (-0.5 if game.remote else 0.0)
	for s in game.spells:
		if s == self or s.frozen or s.done or _passed.has(s):
			continue
		for way: Array in [[a, b], [b, a]]:
			if _goes_in(s, way[0], way[1]):
				_passed[s] = true
				_move(s, way[1])
				break


func _goes_in(s: Spell, hole: Vector2, out: Vector2) -> bool:
	if s is LineShot:
		var shot := s as LineShot
		return Geometry2D.get_closest_point_to_segment(hole, shot.prev, shot.pos).distance_to(hole) <= HOLE + shot.width * 0.5
	if s is HomingShot:
		# Střela útoku letí za svým cílem, dírou proletí, jen když jí to zkrátí cestu.
		var shot := s as HomingShot
		return shot.pos.distance_to(hole) <= HOLE and is_instance_valid(shot.target) and shot.target.pos.distance_to(out) < shot.target.pos.distance_to(hole) - 100.0
	return s is Zone and not s is Drift and (s as Zone).follow == null and (s as Zone).age < 0.1 and (s as Zone).center.distance_to(hole) <= HOLE


func _move(s: Spell, to: Vector2) -> void:
	if s is Zone:
		(s as Zone).center = to
		if s.node:
			s.node.position = Vector3(to.x * 0.01, s.node.position.y, to.y * 0.01)
	else:
		s.set("pos", to)
		s.set("prev", to)
	if is_instance_valid(s.caster) and s.caster == caster:
		s.mult *= 1.0 + bonus
	if not game.headless:
		game.fx.ring(to, HOLE, look["color"])


func place() -> Vector2:
	return a
