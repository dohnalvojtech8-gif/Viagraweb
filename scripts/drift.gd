class_name Drift
extends Zone
## Náklon: zem se nakloní a všechno uvnitř klouže jedním směrem, i vlastní lidé.

var direction := Vector2.RIGHT
var pace := 180.0


func motion() -> Dictionary:
	var m := super()
	m["dir"] = direction
	return m


func tick(delta: float) -> void:
	age += delta
	done = age >= duration
	if game.remote or done:
		return
	for u in game.units:
		if u.alive and u.movable() and not u.untargetable and u.dash_left <= 0.0 and u.pos.distance_to(center) <= radius + u.radius * 0.5:
			u.pos = game.resolve_position(u.pos + direction * pace * delta, u.radius)
