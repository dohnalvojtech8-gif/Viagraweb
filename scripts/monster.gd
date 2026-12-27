class_name Monster
extends Unit
## Bestie z táborů, poutník a Lekron. Nikoho si nevšímá, dokud ji někdo nezraní.

var type := "small"
var camp: Dictionary
var home := Vector2.ZERO
var gold := 0.0
var xp := 0.0
var awake := true              ## Lekron do 20. minuty spí
var returning := false
var _stroll := Vector2.INF
var _time := 0.0
var _slam := 0.0
var pose: MonsterPose


func configure(t: String, at: Vector2, minutes: float) -> void:
	var d: Dictionary = Balance.MONSTERS[t]
	kind = Kind.MONSTER
	type = t
	home = at
	var grow := 0.0 if t in ["wanderer", "lekron"] else minutes
	max_hp = d["hp"] * (1.0 + Balance.CAMP_HP_PER_MINUTE * grow)
	hp = max_hp
	damage = d["damage"] * (1.0 + Balance.CAMP_DMG_PER_MINUTE * grow)
	attack_period = d["period"]
	attack_windup = 0.7 if t == "lekron" else 0.35
	attack_range = d["range"]
	radius = d["radius"]
	base_speed = d["speed"]
	gold = d["gold"]
	xp = d["xp"]
	height = {"small": 1.1, "blue": 2.5, "red": 2.5, "wanderer": 1.3, "lekron": 5.2}[t]


func provoke(by: Hero) -> void:
	if returning or damage <= 0.0:
		return
	for m: Monster in camp["monsters"]:
		if m.alive and (m.attack_target == null or m.windup_left <= 0.0 and m.edge_distance(by) < m.edge_distance(m.attack_target)):
			m.attack_target = by


func tick(delta: float) -> void:
	super(delta)
	if not awake or not alive or controlled(delta):
		return
	if type == "wanderer":
		_wander(delta)
		return
	if returning:
		hp = minf(max_hp, hp + max_hp * 0.25 * delta)
		if walk_to(home, delta):
			returning = false
			hp = max_hp
			facing = Vector2.DOWN
		return
	if attack_target == null:
		returning = windup_left <= 0.0 and (hp < max_hp or pos.distance_to(home) > 5.0)
		return
	var t := attack_target
	if not game.can_harm(self, t) or t.stealth_left > 0.0 or t.pos.distance_to(home) > Balance.CAMP_LEASH:
		attack_target = _other_target()
		return
	if windup_left > 0.0:
		return
	if in_attack_range(t):
		try_attack(t)
	elif base_speed > 0.0:
		walk_to(t.pos, delta)


func _other_target() -> Unit:
	for h in game.heroes:
		if game.can_harm(self, h) and h.stealth_left <= 0.0 and h.pos.distance_to(home) < Balance.CAMP_LEASH and game.time - h.last_fight.get(camp["id"], -100.0) < 4.0:
			return h
	return null


## Poutník pomalu obchází svůj kus řeky.
func _wander(delta: float) -> void:
	if _stroll == Vector2.INF or walk_to(_stroll, delta):
		_stroll = home + Vector2.ONE.normalized() * game.rng.randf_range(-650.0, 650.0) + Vector2(1, -1).normalized() * game.rng.randf_range(-180.0, 180.0)


## Lekron udeří do země a zraní všechny kolem.
func _release_attack(target: Unit) -> void:
	if type != "lekron":
		super(target)
		return
	_slam = 1.0
	game.show_fx("slam", [pos, Balance.LEKRON_SLAM])
	for h in game.heroes:
		if game.can_harm(self, h) and h.pos.distance_to(pos) < Balance.LEKRON_SLAM + h.radius:
			game.deal(self, h, damage)


func animate(delta: float) -> void:
	if model == null:
		return
	if pose:
		pose.animate(delta)
		return
	_time += delta
	var body: Node3D = model.get_node("Body")
	var moving := pos.distance_squared_to(prev_pos) > 0.05
	var lunge := 1.0 - windup_left / attack_windup if windup_left > 0.0 else 0.0
	var k := 1.0 - exp(-20.0 * delta)
	if type == "lekron":
		var up := lunge if awake else 0.0
		for side: String in ["ArmL", "ArmR"]:
			var arm: Node3D = body.get_node(side)
			arm.rotation.x = lerpf(arm.rotation.x, 0.15 + up * 2.3 + sin(_time * 1.2) * 0.05, k * 0.6)
		body.rotation.x = lerpf(body.rotation.x, (0.18 if awake else -0.35) * (1.0 if windup_left > 0.0 or not awake else 0.0), k * 0.3)
		body.position.y = sin(_time * 1.2) * 0.05 - (0.0 if awake else 0.7)
		return
	body.position.y = absf(sin(_time * 9.0)) * 0.08 if moving else sin(_time * 2.0) * 0.02
	body.rotation.z = sin(_time * 9.0) * 0.05 if moving else 0.0
	body.position.z = lerpf(body.position.z, -0.45 * lunge if lunge > 0.5 else 0.2 * lunge, k)
	body.rotation.x = lerpf(body.rotation.x, 0.3 * lunge if lunge < 0.5 else -0.25 * lunge, k)
