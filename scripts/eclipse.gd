class_name Eclipse
extends Spell
## R: temná koule stahuje soupeře ke svému středu a pak vybuchne.

var center: Vector2
var amount: float
var age := 0.0


func _init(c: DarkHorn, at: Vector2, dmg: float) -> void:
	caster = c
	center = at
	amount = dmg


func start() -> void:
	node = game.fx.eclipse(center)


func tick(delta: float) -> void:
	var a: Dictionary = Balance.ABILITIES["R"]
	age += delta
	for u in game.units.duplicate():
		if u.team == caster.team or u.is_structure() or not u.can_be_hit():
			continue
		if u.pos.distance_to(center) > a["radius"] + u.radius * 0.5:
			continue
		if age >= a["pull_time"]:
			game.deal(caster, u, amount, "R")
		else:
			var to: Vector2 = center - u.pos
			u.pos = game.resolve_position(u.pos + to.limit_length(a["pull_speed"] * delta), u.radius)
	if age >= a["pull_time"]:
		done = true
		game.fx.eclipse_burst(center)


func place() -> Vector2:
	return center
