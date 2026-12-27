class_name GuardTree
extends Unit
## Liořin Věčný strom: stojí na místě, střílí po soupeřích a s časem dosáhne dál. Dá se pokácet.

var planter: Hero
var age := 0.0
var _grown := 1.0


func configure(h: Hero, hp_: float, damage_: float) -> void:
	var s: Dictionary = HeroData.of("liora")["R"]
	planter = h
	kind = Kind.TREE
	max_hp = hp_
	hp = hp_
	damage = damage_
	radius = 70.0
	height = 4.2
	attack_period = s["period"]
	attack_windup = 0.25
	attack_range = s["reach"]
	projectile_speed = 1300.0


func tick(delta: float) -> void:
	super(delta)
	if not alive:
		return
	age += delta
	var s: Dictionary = planter.data["R"]
	attack_range = minf(s["reach_most"], s["reach"] + s["reach_minute"] * floorf(age / 60.0))
	if not _valid(attack_target):
		_choose_target()
	if attack_target:
		try_attack(attack_target)


func _valid(u: Unit) -> bool:
	return u != null and is_instance_valid(u) and game.can_harm(self, u) and u.seen[team] and in_attack_range(u)


func _choose_target() -> void:
	attack_target = null
	var best := INF
	for u in game.units:
		if u.team == team or u.kind == Kind.MONSTER or u.is_structure() or not _valid(u):
			continue
		var score := edge_distance(u) - (2000.0 if u.kind == Kind.HERO else 0.0)
		if score < best:
			best = score
			attack_target = u


func on_death(_killer: Unit) -> void:
	game.uproot(self)


func animate(delta: float) -> void:
	if model == null:
		return
	_grown = lerpf(_grown, 1.0 + 0.35 * clampf((attack_range - 500.0) / 700.0, 0.0, 1.0), delta)
	model.scale = Vector3.ONE * _grown
