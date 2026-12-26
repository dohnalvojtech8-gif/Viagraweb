class_name BlueField
extends Spell
## W: pole těžké gravitace. Zraňuje postupně, zpomaluje a označuje.

var center: Vector2
var amount: float
var slow: float
var age := 0.0
var _ticks_done := 0


func _init(c: DarkHorn, at: Vector2, dmg: float, slow_by: float) -> void:
	caster = c
	center = at
	amount = dmg
	slow = slow_by


func start() -> void:
	node = game.fx.blue_field(center)


func tick(delta: float) -> void:
	var a: Dictionary = Balance.ABILITIES["W"]
	age += delta
	var active: float = age - a["delay"]
	if active < 0.0:
		return
	var interval: float = a["duration"] / a["ticks"]
	var pulse := false
	if _ticks_done < a["ticks"] and active >= _ticks_done * interval:
		_ticks_done += 1
		pulse = true
	for u in game.units.duplicate():
		if u.team == caster.team or u.is_structure() or not u.can_be_hit():
			continue
		if u.pos.distance_to(center) > a["radius"] + u.radius * 0.5:
			continue
		u.apply_slow(slow, 0.25)
		if pulse:
			u.mark_left = Balance.DH_MARK_TIME
			u.mark_owner = caster
			game.deal(caster, u, amount / a["ticks"], "W")
	if active >= a["duration"]:
		done = true


func place() -> Vector2:
	return center
