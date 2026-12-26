class_name RedBolt
extends Spell
## Q: přímý výboj, zraní prvního zasaženého soupeře a odpálí modrou značku.

var pos: Vector2
var prev: Vector2
var direction: Vector2
var amount: float
var travelled := 0.0


func _init(c: DarkHorn, from: Vector2, dir: Vector2, dmg: float) -> void:
	caster = c
	pos = from
	prev = from
	direction = dir
	amount = dmg


func start() -> void:
	node = game.fx.red_bolt(direction, pos)


func tick(delta: float) -> void:
	var a: Dictionary = Balance.ABILITIES["Q"]
	prev = pos
	pos += direction * a["speed"] * delta
	travelled += a["speed"] * delta
	var hit: Unit = null
	var best := INF
	for u in game.units:
		if u.team == caster.team or u.is_structure() or not u.can_be_hit():
			continue
		var c := Geometry2D.get_closest_point_to_segment(u.pos, prev, pos)
		if c.distance_to(u.pos) <= u.radius + a["width"]:
			var along := prev.distance_to(c)
			if along < best:
				best = along
				hit = u
	if hit:
		done = true
		var hero := caster as DarkHorn
		game.fx.red_impact(hit)
		game.deal(hero, hit, amount, "Q")
		if hit.alive:
			hero.detonate(hit)
	elif travelled >= a["range"]:
		done = true


func render() -> void:
	if node:
		node.position = Arena.to_world(prev.lerp(pos, Engine.get_physics_interpolation_fraction()), 1.1)


func place() -> Vector2:
	return pos
