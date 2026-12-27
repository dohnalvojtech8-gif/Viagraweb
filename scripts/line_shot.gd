class_name LineShot
extends Spell
## Přímá střela. Podle nastavení zasáhne prvního, první dva nebo všechny v cestě.

var pos: Vector2
var prev: Vector2
var direction: Vector2
var speed := 1500.0
var width := 60.0
var reach := 1000.0
var most := 1                  ## kolik cílů zasáhne, pak zmizí
var heroes_only := false
var on_hit: Callable           ## dostane zasaženou jednotku
var on_end: Callable           ## dostane místo, kde střela skončila
var hit := {}
var travelled := 0.0


func _init(c: Unit, from: Vector2, dir: Vector2, s: Dictionary, new_look: Dictionary, hit_call: Callable) -> void:
	caster = c
	pos = from
	prev = from
	direction = dir
	speed = s["speed"]
	width = s["width"]
	reach = s["range"]
	look = new_look
	on_hit = hit_call


func motion() -> Dictionary:
	return {"at": pos, "dir": direction, "speed": speed, "reach": reach}


func tick(delta: float) -> void:
	prev = pos
	pos += direction * speed * delta
	travelled += speed * delta
	if not game.remote:
		_collide()
	if travelled >= reach:
		done = true
	if done and on_end.is_valid() and not game.remote:
		on_end.call(pos)


func _collide() -> void:
	if game.screened(prev, pos, caster.team):
		done = true
		return
	var found: Array = []
	for u in game.units:
		if hit.has(u) or not hits(u) or (heroes_only and u.kind != Unit.Kind.HERO):
			continue
		var c := Geometry2D.get_closest_point_to_segment(u.pos, prev, pos)
		if c.distance_to(u.pos) <= u.radius + width:
			found.append([prev.distance_to(c), u])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for f: Array in found:
		hit[f[1]] = true
		on_hit.call(f[1])
		if hit.size() >= most:
			pos = (f[1] as Unit).pos
			done = true
			return


func render() -> void:
	if node:
		node.position = Arena.to_world(prev.lerp(pos, Engine.get_physics_interpolation_fraction()), 1.1)
		if node.has_node("Vine"):
			(node.get_node("Vine") as Node3D).scale.z = maxf(0.05, travelled * 0.01) / Fx.VINE


func place() -> Vector2:
	return pos
