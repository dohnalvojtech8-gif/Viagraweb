class_name Minion
extends Unit
## Minion jde po linii, útočí na nejbližšího soupeře a na chvíli se obrátí proti
## hrdinovi, který poblíž zraní jeho hrdinu.

const SIGHT := 650.0

var type := "melee"
var lane := "mid"
var ahead := Vector2.ZERO        ## kam po linii právě míří
var empowered := false
var lane_offset := 0.0
var gold := 0.0
var xp := 0.0
var aggro: Hero
var aggro_left := 0.0
var _think := 0.0
var _walk := 0.0
var pose: VojakPose


func configure(t: String, wave: int, offset: float) -> void:
	var d: Dictionary = Balance.MINIONS[t]
	kind = Kind.MINION
	type = t
	lane_offset = offset
	max_hp = d["hp"] * (1.0 + Balance.MINION_HP_PER_WAVE * wave)
	hp = max_hp
	damage = d["damage"] * (1.0 + Balance.MINION_DMG_PER_WAVE * wave)
	attack_period = d["period"]
	attack_windup = 0.3
	attack_range = d["range"]
	radius = d["radius"]
	gold = d["gold"]
	xp = d["xp"]
	base_speed = Balance.MINION_SPEED
	projectile_speed = 0.0 if t == "melee" else 900.0
	height = {"melee": 1.25, "caster": 1.35, "siege": 1.6}[t]


func provoke(hero: Hero) -> void:
	aggro = hero
	aggro_left = 2.0
	_think = 0.0


func tick(delta: float) -> void:
	super(delta)
	if not alive or controlled(delta):
		return
	aggro_left = maxf(0.0, aggro_left - delta)
	_think -= delta
	if _think <= 0.0 or attack_target == null or not game.can_harm(self, attack_target) or not attack_target.seen[team]:
		_think = 0.3
		_choose_target()
	if windup_left > 0.0:
		return
	if attack_target:
		if in_attack_range(attack_target):
			try_attack(attack_target)
		else:
			step_towards(attack_target.pos, delta)
		return
	step_towards(ahead, delta)


## Lekronova výheň přidá minionům životy, po vyprchání zase zmizí.
func empower(on: bool) -> void:
	if on == empowered:
		return
	empowered = on
	var k := 1.0 + Balance.FORGE_MINION_HP
	max_hp = max_hp * k if on else max_hp / k
	hp = hp * k if on else hp / k


func _choose_target() -> void:
	var walked := Arena.along(lane, team, pos)
	ahead = Arena.lane_point(lane, team, walked + 450.0, lane_offset)
	# V soupeřově základně hledá cíl i dál od linie.
	var sight := SIGHT if walked < Arena.lane_length(lane) - 2600.0 else 1000.0
	if aggro_left > 0.0 and game.sees(team, aggro) and game.can_harm(self, aggro) and edge_distance(aggro) < SIGHT:
		attack_target = aggro
		return
	var best: Unit = null
	var best_score := INF
	for u in game.units:
		if u.team == team or u.kind == Kind.MONSTER or not u.seen[team] or not game.can_harm(self, u):
			continue
		var d := edge_distance(u)
		if d > sight:
			continue
		# Za hrdinou do lesa neběží.
		if u.kind == Kind.HERO and d > attack_range and Arena.lane_distance(lane, u.pos) > Arena.LANE_HALF:
			continue
		# Přednost mají miniony, potom stavby, hrdinové až nakonec.
		var score := d
		if u.is_structure():
			score += 1000.0
		elif u.kind == Kind.HERO:
			score += 2000.0
		if u == attack_target:
			score -= 120.0
		if score < best_score:
			best_score = score
			best = u
	attack_target = best


func animate(delta: float) -> void:
	if model == null:
		return
	if pose:
		pose.animate(delta)
		return
	var moving := pos.distance_squared_to(prev_pos) > 0.5
	_walk += delta * (11.0 if moving else 0.0)
	var body: Node3D = model.get_node("Body")
	body.position.y = absf(sin(_walk)) * 0.07
	body.rotation.z = sin(_walk) * 0.06
	var lunge := 0.0
	if windup_left > 0.0:
		lunge = 1.0 - windup_left / attack_windup
	# Bojovník se napřáhne dozadu a pak vyrazí, střelec se zakloní.
	var swing := (0.35 * sin(lunge * PI) if lunge < 0.6 else -0.7 * lunge) if type == "melee" else 0.3 * lunge
	body.rotation.x = lerpf(body.rotation.x, swing, 1.0 - exp(-24.0 * delta))
	body.position.z = lerpf(body.position.z, -0.38 * lunge if type == "melee" and lunge > 0.6 else 0.0, 1.0 - exp(-20.0 * delta))
