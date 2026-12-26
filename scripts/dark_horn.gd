class_name DarkHorn
extends Hero
## Dark Horn: Q Rudý výboj, W Modrá tíha, E Pohlcení, R Zatmění.
## Pasivní Dvojí proud: W soupeře označí modře, Q značku odpálí.

var blink_left := 0.0
var _blink_from := Vector2.ZERO
var _blink_to := Vector2.ZERO
var _time := 0.0
var _lean := 0.0
var _death := 0.0
var _recoil := 0.0
var _side := 0.0
var _trail := 0.0


func configure() -> void:
	kind = Kind.HERO
	hero_name = "Dark Horn"
	radius = 55.0
	height = 2.75
	attack_range = Balance.DH_RANGE
	attack_period = Balance.DH_ATTACK_PERIOD
	attack_windup = Balance.DH_ATTACK_WINDUP
	projectile_speed = 1500.0
	base_speed = Balance.DH_SPEED
	max_hp = Balance.DH_HP
	hp = max_hp
	damage = Balance.DH_ATTACK


func _apply_level() -> void:
	var new_max := Balance.DH_HP + Balance.DH_HP_PER_LEVEL * (level - 1)
	hp += new_max - max_hp
	max_hp = new_max
	damage = Balance.DH_ATTACK + Balance.DH_ATTACK_PER_LEVEL * (level - 1)


func regen() -> float:
	return Balance.DH_REGEN + Balance.DH_REGEN_PER_LEVEL * (level - 1)


func mark_damage() -> float:
	return Balance.DH_MARK_DAMAGE + Balance.DH_MARK_PER_LEVEL * (level - 1)


func aim(slot: String, p: Vector2) -> Vector2:
	var reach: float = Balance.ABILITIES[slot]["range"]
	if slot == "Q":
		var d := p - pos
		return pos + (d.normalized() if d.length() > 1.0 else facing) * reach
	return pos + (p - pos).limit_length(reach)


func _release_attack(target: Unit) -> void:
	super(target)
	_recoil = 0.55


func perform(slot: String, p: Vector2) -> void:
	_recoil = 1.0
	var a: Dictionary = Balance.ABILITIES[slot]
	var target := aim(slot, p)
	match slot:
		"Q":
			game.add_spell(RedBolt.new(self, pos, (target - pos).normalized(),
				Balance.ability("Q", "damage", ranks["Q"])))
		"W":
			game.add_spell(BlueField.new(self, target,
				Balance.ability("W", "damage", ranks["W"]), Balance.ability("W", "slow", ranks["W"])))
		"E":
			_blink_from = pos
			_blink_to = game.resolve_position(target, radius)
			blink_left = a["hidden"]
			untargetable = true
			order_stop()
			game.fx.shadow_burst(pos)
		"R":
			game.add_spell(Eclipse.new(self, target, Balance.ability("R", "damage", ranks["R"])))


## Odpálí modrou značku. Volá se před zásahem Q.
func detonate(u: Unit) -> void:
	if u.mark_left > 0.0 and u.mark_owner == self:
		u.mark_left = 0.0
		game.fx.mark_burst(u)
		game.deal(self, u, mark_damage(), "mark")


func tick(delta: float) -> void:
	super(delta)
	if blink_left > 0.0:
		blink_left -= delta
		var total: float = Balance.ABILITIES["E"]["hidden"]
		_trail -= delta
		if _trail <= 0.0:
			_trail = 0.07
			game.fx.shadow_trail(pos)
		pos = _blink_from.lerp(_blink_to, smoothstep(0.0, 1.0, 1.0 - blink_left / total))
		if blink_left <= 0.0:
			pos = _blink_to
			untargetable = false
			game.fx.shadow_burst(pos)


func on_death(killer: Unit) -> void:
	super(killer)
	blink_left = 0.0


func animate(delta: float) -> void:
	if model == null:
		return
	_time += delta
	_death = move_toward(_death, 0.0 if alive else 1.0, delta * 1.6)
	model.visible = _death < 1.0 and not untargetable
	var shadow: Node3D = get_node("ShadowForm")
	shadow.visible = untargetable
	if shadow.visible:
		shadow.rotation.y += delta * 14.0
	var body: Node3D = model.get_node("Body")
	var moving := alive and pos.distance_squared_to(prev_pos) > 0.5
	_lean = lerpf(_lean, 1.0 if moving else 0.0, 1.0 - exp(-9.0 * delta))
	# Náklon do strany při změně směru, kopnutí po výstřelu.
	var step := pos - prev_pos
	var across := facing.cross(step.normalized()) if moving else 0.0
	var turn := wrapf(atan2(-facing.x, -facing.y) - model.rotation.y, -PI, PI)
	_side = lerpf(_side, clampf(turn * 0.7 + across * 0.3, -0.5, 0.5), 1.0 - exp(-12.0 * delta))
	_recoil = move_toward(_recoil, 0.0, delta * 3.6)
	var kick := _recoil * _recoil
	body.position.z = kick * 0.3
	body.position.y = 0.32 + sin(_time * 2.1) * 0.07 - _death * 1.6
	body.rotation.x = -0.34 * _lean - _death * 0.9 + kick * 0.3
	body.rotation.z = sin(_time * 1.3) * 0.025 + _side
	# Pravá ruka vrhá červenou, levá modrou, R spojí obě.
	var right := 0.0
	var left := 0.0
	if windup_left > 0.0:
		right = 1.0
	match cast_slot:
		"Q": right = 1.0
		"W": left = 1.0
		"R":
			right = 1.0
			left = 1.0
	# Trup se natočí za rukou, která sesílá.
	body.rotation.y = lerpf(body.rotation.y, (right - left) * 0.55 - kick * 0.4 * (1.0 if right >= left else -1.0), 1.0 - exp(-18.0 * delta))
	var k := 1.0 - exp(-26.0 * delta)
	var arm_r: Node3D = body.get_node("ArmR")
	var arm_l: Node3D = body.get_node("ArmL")
	arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.45 + right * 1.5 + kick * 0.9 - _lean * 0.8, k)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.45 + left * 1.5 - _lean * 0.8, k)
	arm_r.get_node("Glow").scale = Vector3.ONE * (1.0 + right * 1.5 + sin(_time * 9.0) * 0.08)
	arm_l.get_node("Glow").scale = Vector3.ONE * (1.0 + left * 1.5 + cos(_time * 8.0) * 0.08)
	var i := 0
	for wisp: Node3D in body.get_node("Wisps").get_children():
		wisp.rotation.x = sin(_time * 2.6 + i * 1.7) * 0.16 + _lean * 0.55
		wisp.rotation.z = cos(_time * 2.1 + i * 2.3) * 0.16
		i += 1
