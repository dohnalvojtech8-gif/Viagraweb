class_name Structure
extends Unit
## Věž nebo jádro. Zranit jde, až když padly stavby před ní.

var guards: Array[Structure] = []       ## musí padnout všechny
var any_guard: Array[Structure] = []    ## stačí, když padne jedna
var lane := ""
var tier := 0
var focus: Hero                ## hrdina, který poblíž zranil našeho hrdinu
var ramp := 0.0
var _last_shot_at: Unit
var _spin := 0.0


func configure_tower(index: int) -> void:
	var d: Dictionary = Balance.TOWERS[index]
	kind = Kind.TOWER
	tier = index
	max_hp = d["hp"]
	hp = max_hp
	damage = d["damage"]
	attack_range = Balance.TOWER_RANGE
	attack_period = Balance.TOWER_PERIOD
	attack_windup = 0.25
	projectile_speed = 1300.0
	radius = 110.0
	height = 5.2


func configure_core() -> void:
	kind = Kind.CORE
	max_hp = Balance.CORE_HP
	hp = max_hp
	radius = 230.0
	height = 4.4
	attack_range = 0.0


## Zranit jde, až když padly stavby před ní.
func refresh_guard() -> void:
	invulnerable = guards.any(func(g: Structure) -> bool: return g.alive)
	if not any_guard.is_empty():
		invulnerable = invulnerable or any_guard.all(func(g: Structure) -> bool: return g.alive)


func tick(delta: float) -> void:
	refresh_guard()
	super(delta)
	if kind == Kind.CORE:
		return
	_choose_target()
	if attack_target:
		try_attack(attack_target)


func _valid(u: Unit) -> bool:
	return u != null and is_instance_valid(u) and game.can_harm(self, u) and u.seen[team] and in_attack_range(u)


func _choose_target() -> void:
	if focus != null and not _valid(focus):
		focus = null
	if focus != null:
		attack_target = focus
		return
	if _valid(attack_target):
		return
	attack_target = null
	var best := INF
	for u in game.units:
		if u.team == team or u.kind == Kind.MONSTER or u.is_structure() or not _valid(u):
			continue
		var score := edge_distance(u) + (5000.0 if u.kind == Kind.HERO else 0.0)
		if score < best:
			best = score
			attack_target = u


func attack_damage(target: Unit) -> float:
	if target.kind != Kind.HERO:
		ramp = 0.0
		_last_shot_at = target
		return damage
	ramp = minf(ramp + Balance.TOWER_HERO_RAMP, Balance.TOWER_HERO_RAMP_MAX) if target == _last_shot_at else 0.0
	_last_shot_at = target
	return damage * (1.0 + ramp)


func animate(delta: float) -> void:
	if model == null or not alive:
		return
	_spin += delta
	var crystal: Node3D = model.get_node_or_null("Crystal")
	if crystal:
		crystal.rotation.y = _spin * 0.8
		crystal.position.y = crystal.get_meta("y") + sin(_spin * 1.6) * 0.09
		var s := 1.0 + (0.25 * (1.0 - windup_left / attack_windup) if windup_left > 0.0 else 0.0)
		crystal.scale = Vector3.ONE * s
