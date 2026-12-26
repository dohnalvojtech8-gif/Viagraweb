class_name Hero
extends Unit
## Hrdina: rozkazy, úrovně, body do schopností, obnova a oživení.

const SLOTS := ["Q", "W", "E", "R"]
const ROLES := ["Toplaner", "Jungler", "Midlaner", "AD carry", "Support"]
const ITEM_SLOTS := 6

var hero_name := ""
var role := "Midlaner"
var items: Array[String] = []        ## předměty; obchod ve hře zatím není
var seen_items: Array[String] = []   ## co měl, když ho soupeři naposledy viděli
var level := 1
var xp := 0.0
var points := 1
var ranks := {"Q": 0, "W": 0, "E": 0, "R": 0}
var cooldowns := {"Q": 0.0, "W": 0.0, "E": 0.0, "R": 0.0}
var cooldown_max := {"Q": 1.0, "W": 1.0, "E": 1.0, "R": 1.0}
var gold := 0.0
var minion_kills := 0
var kills := 0
var deaths := 0
var assists := 0
var streak := 0                ## zabití rychle po sobě
var last_kill_time := -1000.0
var respawn_left := 0.0
var blue_left := 0.0           ## posílení z velkých táborů
var red_left := 0.0
var hurt_by := {}              ## kdo ho nedávno zranil, kvůli asistencím
var last_fight := {}           ## kdy naposledy zranil který tábor

var has_dest := false
var dest := Vector2.ZERO
var cast_left := 0.0
var cast_slot := ""
var cast_point := Vector2.ZERO
var queued_slot := ""
var queued_point := Vector2.ZERO


# --- Rozkazy ---

func order_move(p: Vector2) -> void:
	attack_target = null
	cancel_windup()
	dest = game.resolve_position(p, radius)
	has_dest = true


func order_attack(u: Unit) -> void:
	if attack_target == u:
		return
	if windup_target != u:
		cancel_windup()
	attack_target = u
	has_dest = false


func order_stop() -> void:
	attack_target = null
	has_dest = false
	cancel_windup()


func order_cast(slot: String, p: Vector2) -> bool:
	if not can_cast(slot):
		return false
	if cast_left > 0.0 or untargetable:
		queued_slot = slot
		queued_point = p
		return true
	_begin_cast(slot, p)
	return true


func can_cast(slot: String) -> bool:
	return alive and ranks[slot] > 0 and cooldowns[slot] <= 0.0


func _begin_cast(slot: String, p: Vector2) -> void:
	cancel_windup()
	cast_slot = slot
	cast_point = p
	cast_left = Balance.ABILITIES[slot]["cast"]
	face(p)
	cooldown_max[slot] = Balance.ability(slot, "cooldown", ranks[slot])
	cooldowns[slot] = cooldown_max[slot]
	if cast_left <= 0.0:
		_finish_cast()


func _finish_cast() -> void:
	var slot := cast_slot
	cast_slot = ""
	cast_left = 0.0
	perform(slot, cast_point)


## Přepíše konkrétní hrdina.
func perform(_slot: String, _p: Vector2) -> void:
	pass


# --- Úrovně ---

func max_rank_now(slot: String) -> int:
	if slot == "R":
		var n := 0
		for l: int in Balance.R_LEVELS:
			if level >= l:
				n += 1
		return n
	return mini(5, ceili(level / 2.0))


func can_rank_up(slot: String) -> bool:
	return points > 0 and ranks[slot] < max_rank_now(slot)


func rank_up(slot: String) -> bool:
	if not can_rank_up(slot):
		return false
	ranks[slot] += 1
	points -= 1
	return true


func gain_xp(amount: float) -> void:
	if level >= Balance.MAX_LEVEL:
		return
	xp += amount
	while level < Balance.MAX_LEVEL and xp >= Balance.xp_to_next(level):
		xp -= Balance.xp_to_next(level)
		level += 1
		points += 1
		_apply_level()
		game.on_level_up(self)
	if level >= Balance.MAX_LEVEL:
		xp = 0.0


func _apply_level() -> void:
	pass


func regen() -> float:
	return 0.0


# --- Průběh ---

func tick(delta: float) -> void:
	if not alive:
		respawn_left -= delta
		if respawn_left <= 0.0:
			_respawn()
	blue_left = maxf(0.0, blue_left - delta)
	red_left = maxf(0.0, red_left - delta)
	var haste := 1.0 + (Balance.BLUE_COOLDOWN if blue_left > 0.0 else 0.0)
	for s: String in SLOTS:
		cooldowns[s] = maxf(0.0, cooldowns[s] - delta * haste)
	if not alive:
		return
	if seen_items != items and game.sees(1 - team, self):
		seen_items = items.duplicate()
	super(delta)
	var heal := regen()
	if pos.distance_to(Arena.spawn_point(team)) < 700.0:
		heal += max_hp * Balance.BASE_HEAL
	hp = minf(max_hp, hp + heal * delta)
	if untargetable:
		return
	if cast_left > 0.0:
		cast_left -= delta
		if cast_left <= 0.0:
			_finish_cast()
		return
	if queued_slot != "":
		var q := queued_slot
		queued_slot = ""
		if can_cast(q):
			_begin_cast(q, queued_point)
			return
	_follow_orders(delta)


func _follow_orders(delta: float) -> void:
	if attack_target != null and not (is_instance_valid(attack_target) and attack_target.can_be_hit() and game.sees(team, attack_target)):
		attack_target = null
	if attack_target != null:
		if windup_left > 0.0:
			return
		if in_attack_range(attack_target):
			try_attack(attack_target)
		else:
			walk_to(attack_target.pos, delta)
	elif has_dest:
		if walk_to(dest, delta):
			has_dest = false


func on_death(_killer: Unit) -> void:
	deaths += 1
	blue_left = 0.0
	red_left = 0.0
	respawn_left = Balance.RESPAWN_BASE + Balance.RESPAWN_PER_LEVEL * level
	order_stop()
	cast_left = 0.0
	cast_slot = ""
	queued_slot = ""
	untargetable = false


func _respawn() -> void:
	alive = true
	hp = max_hp
	slow_left = 0.0
	mark_left = 0.0
	pos = Arena.spawn_point(team)
	prev_pos = pos
	facing = Arena.forward(team)
	game.on_respawn(self)
