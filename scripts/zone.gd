class_name Zone
extends Spell
## Plocha na zemi: po zpoždění působí v pravidelných dávkách na všechny soupeře uvnitř.

var center: Vector2
var radius := 200.0
var delay := 0.0
var duration := 0.0
var ticks := 1
var age := 0.0
var follow: Unit                ## plocha se drží jednotky
var on_pulse: Callable          ## dostane zasaženou jednotku, jednou za dávku
var on_stay: Callable           ## dostane jednotku a delta, pořád
var on_start: Callable
var on_done: Callable
var on_tick: Callable           ## dostane delta, pořád, i když uvnitř nikdo není
var _pulses := 0
var _begun := false


func _init(c: Unit, at: Vector2, size: float, new_look: Dictionary) -> void:
	caster = c
	center = at
	radius = size
	look = new_look
	look["radius"] = size


func motion() -> Dictionary:
	return {"at": center, "follow": follow.id if follow else 0, "life": delay + duration}


func inside() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in game.units:
		if u.pos.distance_to(center) <= radius + u.radius * 0.5 and hits(u):
			out.append(u)
	return out


func tick(delta: float) -> void:
	age += delta
	if follow:
		if is_instance_valid(follow) and follow.alive:
			center = follow.pos
		else:
			done = true
			return
	if game.remote:
		done = age > delay + duration + 0.5
		return
	if on_tick.is_valid():
		on_tick.call(delta)
	if on_stay.is_valid():
		for u in inside():
			on_stay.call(u, delta)
	var active := age - delay
	if active < 0.0:
		return
	if not _begun:
		_begun = true
		if on_start.is_valid():
			on_start.call()
	if _pulses < ticks and active >= _pulses * duration / ticks:
		_pulses += 1
		if on_pulse.is_valid():
			for u in inside():
				if u.alive:
					deliver(on_pulse, u)
	if active >= duration:
		done = true
		if on_done.is_valid():
			on_done.call()


## Kolik poškození ještě zbývá.
func rest() -> float:
	return power * (ticks - _pulses) / ticks


func render() -> void:
	if node and follow and is_instance_valid(follow):
		node.position = follow.visual_position()


func place() -> Vector2:
	return center
