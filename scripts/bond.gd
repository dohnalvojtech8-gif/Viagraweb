class_name Bond
extends Spell
## Pouto mezi dvěma postavami. Když se vzdálí víc než reach, trhne jimi a skončí.

var a: Unit
var b: Unit
var life := 1.0
var reach := INF
var on_snap: Callable


func _init(c: Unit, first: Unit, second: Unit, time: float, new_look: Dictionary) -> void:
	caster = c
	a = first
	b = second
	life = time
	look = new_look


func motion() -> Dictionary:
	return {"at": place(), "bond": [a.id, b.id], "life": life}


func whole() -> bool:
	return is_instance_valid(a) and is_instance_valid(b) and a.alive and b.alive and not a.untargetable and not b.untargetable


func tick(delta: float) -> void:
	life -= delta
	if game.remote:
		done = life <= -0.5 or not whole()
		return
	done = life <= 0.0 or not caster.alive or not whole()
	if not done and a.pos.distance_to(b.pos) > reach:
		done = true
		if on_snap.is_valid():
			on_snap.call()


func render() -> void:
	if node and whole():
		game.fx.stretch(node, a.visual_position(), b.visual_position())


func place() -> Vector2:
	return (a.pos + b.pos) * 0.5 if is_instance_valid(a) and is_instance_valid(b) else Vector2.ZERO
