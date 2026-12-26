class_name Trap
extends Spell
## Číhá na zemi, dokud na ni nestoupne soupeř nebo dokud nevyprší. Používají ji i mince.

var center: Vector2
var radius := 100.0
var arm := 0.0
var life := 60.0
var on_step: Callable           ## vrátí true, když má past zmizet
var hidden := true              ## soupeř ji nevidí
var age := 0.0


func _init(c: Unit, at: Vector2, size: float, time: float, new_look: Dictionary, step_call: Callable) -> void:
	caster = c
	center = at
	radius = size
	life = time
	look = new_look
	look["radius"] = size
	on_step = step_call


func motion() -> Dictionary:
	return {"at": center, "life": life}


func tick(delta: float) -> void:
	age += delta
	done = age >= life + (0.5 if game.remote else 0.0)
	if game.remote or done or age < arm:
		return
	for u in game.units:
		if u.pos.distance_squared_to(center) <= (radius + u.radius) * (radius + u.radius) and u.can_be_hit() and on_step.call(u):
			done = true
			return


func place() -> Vector2:
	return center
