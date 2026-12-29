class_name HomingShot
extends Spell
## Střela základního útoku, letí za svým cílem.

var target: Unit
var amount := 0.0
var speed := 0.0
var pos := Vector2.ZERO
var prev := Vector2.ZERO
var from_height := 1.4


func _init(c: Unit, t: Unit, dmg: float) -> void:
	caster = c
	target = t
	amount = dmg
	speed = c.projectile_speed
	pos = c.pos
	prev = pos
	from_height = c.height * (0.88 if c.is_structure() else 0.55)
	look = {"kind": "orb"}


func motion() -> Dictionary:
	return {"at": pos, "target": target.id, "speed": speed}


func tick(delta: float) -> void:
	prev = pos
	if not is_instance_valid(target) or not target.can_be_hit():
		done = true
		return
	var d := target.pos - pos
	var step := speed * delta
	if d.length() <= step + target.radius * 0.5:
		done = true
		if not game.remote:
			var attacker: Unit = caster if is_instance_valid(caster) else null
			game.strike(attacker, target, amount * mult)
		elif not game.headless and is_instance_valid(caster) and not caster is Hero:
			game.fx.spark(target, caster)
		return
	pos += d.normalized() * step
	if not game.remote and is_instance_valid(caster) and not caster.is_structure() and game.screened(prev, pos, caster.team):
		done = true


func render() -> void:
	if node == null or not is_instance_valid(target):
		return
	var p := prev.lerp(pos, Engine.get_physics_interpolation_fraction())
	var h := lerpf(target.height * 0.5, from_height, clampf(p.distance_to(target.pos) / 600.0, 0.0, 1.0))
	node.position = Arena.to_world(p, h)
	var d := target.pos - p
	node.rotation.y = atan2(-d.x, -d.y)


func place() -> Vector2:
	return pos
