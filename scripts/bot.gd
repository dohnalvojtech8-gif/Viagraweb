class_name Bot
extends RefCounted
## Jednoduchý počítačem ovládaný soupeř: drží se za svými miniony, dává last hity,
## občas zaútočí schopnostmi a s málo životy ustupuje.

const THINK := 0.2
const SKILL_ORDER := ["Q", "W", "E", "Q", "Q", "R", "Q", "W", "Q", "W", "R", "W", "W", "E", "E", "R", "E", "E"]

var game: Game
var hero: DarkHorn
var foe: Hero
var rng := RandomNumberGenerator.new()
var retreating := false
var skill := 0.4               ## 0 až 1: jak často trefuje last hity a míří přesně
var _wait := 0.0
var _ignored := {}             ## miniony, u kterých last hit nezkusí
var _spell_pause := 0.0
var _sway := 0.0
var _dodges := {}              ## schopnosti soupeře: uhne jim, nebo si nevšimne
var _step_left := 0.0
var _commit := 0.0             ## jak dlouho ještě jde naplno po soupeři
var _step := Vector2.ZERO


func _init(g: Game, h: DarkHorn, f: Hero, seed_: int) -> void:
	game = g
	hero = h
	foe = f
	rng.seed = seed_


func tick(delta: float) -> void:
	_spell_pause = maxf(0.0, _spell_pause - delta)
	_step_left -= delta
	_commit = maxf(0.0, _commit - delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = THINK
	_spend_points()
	if not hero.alive:
		retreating = false
		return
	if hero.untargetable or hero.cast_left > 0.0:
		return
	_decide()


func _spend_points() -> void:
	while hero.points > 0:
		var spent := false
		var wanted: String = SKILL_ORDER[clampi(hero.level - hero.points, 0, 17)]
		for s: String in [wanted, "R", "Q", "W", "E"]:
			if hero.rank_up(s):
				spent = true
				break
		if not spent:
			return


func _decide() -> void:
	var forward := LaneMap.dir(hero.team)
	var health := hero.hp / hero.max_hp
	if health < 0.25:
		retreating = true
	elif health > 0.8:
		retreating = false
	var foe_near := foe.can_be_hit() and game.sees(hero.team, foe) and hero.edge_distance(foe) < 900.0
	if _dodge():
		return
	if retreating:
		if foe_near and hero.can_cast("E") and hero.edge_distance(foe) < 650.0:
			hero.order_cast("E", hero.pos - Vector2(forward * 600.0, 0.0))
			return
		if foe_near and _finish_foe():
			return
		hero.order_move(LaneMap.spawn_point(hero.team))
		return

	var tower := _enemy_tower_near()
	if tower and (tower.attack_target == hero or not _covered(tower)):
		hero.order_move(hero.pos - Vector2(forward * 450.0, 0.0))
		return
	if foe_near and _finish_foe():
		return
	if foe_near and (_commit > 0.0 or _wants_fight()):
		_fight(forward)
		return
	if foe_near and _poke_foe():
		return
	if hero.windup_left > 0.0:
		return
	# Mezi útoky nestojí na místě.
	if hero.attack_cd > 0.35 and (foe_near or _minions_near() > 0):
		_strafe(forward, foe_near)
		return
	if _last_hit():
		return
	if tower == null:
		tower = _pushable_tower()
	if tower and _covered(tower):
		hero.order_attack(tower)
		return
	if _clear_wave():
		return
	if foe_near and hero.in_attack_range(foe) and _safe_at(hero.pos) and _minions_near() < 4 and rng.randf() < 0.3 + 0.5 * skill:
		hero.order_attack(foe)
		return
	_hold_position(forward)


## Kolik minionů by se na hrdinu obrátilo, kdyby zaútočil na soupeře.
func _minions_near() -> int:
	var n := 0
	for u in game.units:
		if u.team != hero.team and u.kind == Unit.Kind.MINION and u.pos.distance_to(hero.pos) < 550.0:
			n += 1
	return n


func _standing_towers(team: int) -> Array[Structure]:
	var out: Array[Structure] = []
	for s in game.structures:
		if s.team == team and s.alive:
			out.append(s)
	return out


func _enemy_tower_near() -> Structure:
	for s in _standing_towers(1 - hero.team):
		if s.kind == Unit.Kind.TOWER and s.edge_distance(hero) < s.attack_range + 40.0:
			return s
	return null


func _pushable_tower() -> Structure:
	for s in _standing_towers(1 - hero.team):
		if not s.invulnerable and s.edge_distance(hero) < 1100.0:
			return s
	return null


## Stojí pod věží aspoň dva naši miniony, kteří na sebe berou rány?
func _covered(s: Structure) -> bool:
	if s.kind == Unit.Kind.CORE:
		return true
	var n := 0
	for u in game.units:
		if u.team == hero.team and u.kind == Unit.Kind.MINION and s.edge_distance(u) < s.attack_range:
			n += 1
	return n >= 2


func _safe_at(p: Vector2) -> bool:
	for s in _standing_towers(1 - hero.team):
		if s.kind == Unit.Kind.TOWER and p.distance_to(s.pos) < s.attack_range + s.radius + 80.0:
			return false
	return true


func _aim_at_foe(speed: float, delay: float) -> Vector2:
	var velocity := (foe.pos - foe.prev_pos) * 60.0
	var time := delay + hero.pos.distance_to(foe.pos) / speed
	var error := Vector2(rng.randfn(), rng.randfn()) * 90.0 * (1.0 - skill)
	return foe.pos + velocity * time * 0.7 + error


func _finish_foe() -> bool:
	if not _safe_at(foe.pos):
		return false
	var total := hero.damage
	for s: String in ["Q", "W", "R"]:
		if hero.can_cast(s):
			total += Balance.ability(s, "damage", hero.ranks[s]) * (0.7 if s == "W" else 1.0)
	# S převahou jde do souboje dřív, než stačí jedno kombo.
	if hero.hp > foe.hp * 1.15:
		total *= 1.2 + 0.8 * skill
	if total < foe.hp:
		return false
	for s: String in ["R", "W", "Q"]:
		var reach: float = Balance.ABILITIES[s]["range"]
		if hero.can_cast(s) and hero.pos.distance_to(foe.pos) < reach:
			hero.order_cast(s, _aim_at_foe(1900.0 if s == "Q" else 99999.0, 0.3))
			return true
	if hero.in_attack_range(foe):
		hero.order_attack(foe)
		return true
	return false


## Pustí se do souboje, když má dost silné kombo a není na tom hůř.
func _wants_fight() -> bool:
	if not _safe_at(foe.pos) or hero.hp / hero.max_hp < 0.45:
		return false
	var ready := 0
	for s: String in ["Q", "W", "R"]:
		if hero.can_cast(s):
			ready += 1
	var edge := hero.hp / hero.max_hp - foe.hp / foe.max_hp
	if ready < 2 or edge < -0.15 or rng.randf() > 0.06 + 0.1 * skill + maxf(0.0, edge) * 0.4:
		return false
	_commit = rng.randf_range(4.0, 6.0)
	return true


## Celý souboj: přiblížit, spojit schopnosti, mezi útoky kroužit kolem soupeře.
func _fight(forward: float) -> void:
	if not _safe_at(foe.pos) or hero.hp / hero.max_hp < foe.hp / foe.max_hp - 0.3:
		_commit = 0.0
		return
	if hero.windup_left > 0.0:
		return
	var d := hero.pos.distance_to(foe.pos)
	if d > 640.0 and hero.can_cast("E"):
		var side := (foe.pos - hero.pos).normalized().orthogonal() * rng.randf_range(-160.0, 160.0)
		hero.order_cast("E", foe.pos + (hero.pos - foe.pos).normalized() * 330.0 + side)
	elif hero.can_cast("W") and d < 800.0:
		hero.order_cast("W", _aim_at_foe(99999.0, 0.4))
	elif hero.can_cast("R") and d < 680.0 and foe.hp < foe.max_hp * 0.75:
		hero.order_cast("R", _aim_at_foe(99999.0, 0.4))
	elif hero.can_cast("Q") and _clear_shot():
		hero.order_cast("Q", _aim_at_foe(1900.0, 0.22))
	elif hero.attack_cd <= 0.2:
		hero.order_attack(foe)
	else:
		if _step_left <= 0.0:
			_step_left = rng.randf_range(0.4, 0.9)
			_step.y = -_step.y if rng.randf() < 0.6 else _step.y
		var out := (hero.pos - foe.pos).normalized()
		var spin := 0.8 if _step.y > 0.0 else -0.8
		var p := foe.pos + out.rotated(spin) * 430.0
		hero.order_move(p if _safe_at(p) else hero.pos - Vector2(forward * 200.0, 0.0))


func _poke_foe() -> bool:
	if _spell_pause > 0.0:
		return false
	var d := hero.pos.distance_to(foe.pos)
	if hero.can_cast("Q") and d < 900.0 and (foe.mark_left > 0.0 or rng.randf() < 0.05 + 0.2 * skill) and _clear_shot():
		_spell_pause = rng.randf_range(0.8, 2.0)
		hero.order_cast("Q", _aim_at_foe(1900.0, 0.22))
		return true
	if hero.can_cast("W") and d < 800.0 and rng.randf() < 0.03 + 0.15 * skill:
		_spell_pause = 0.5
		hero.order_cast("W", _aim_at_foe(99999.0, 0.5))
		return true
	return false


func _clear_shot() -> bool:
	for u in game.units:
		if u.team == hero.team or u.kind != Unit.Kind.MINION:
			continue
		var c := Geometry2D.get_closest_point_to_segment(u.pos, hero.pos, foe.pos)
		if c.distance_to(u.pos) < u.radius + 75.0:
			return false
	return true


func _last_hit() -> bool:
	for u in game.units:
		if u.team == hero.team or u.kind != Unit.Kind.MINION or hero.edge_distance(u) > hero.attack_range + 160.0:
			continue
		if u.hp > hero.damage * 1.2 or not _safe_at(u.pos + Vector2(-LaneMap.dir(hero.team) * 500.0, 0.0)):
			continue
		var id := u.get_instance_id()
		if not _ignored.has(id):
			_ignored[id] = rng.randf() < 0.5 * (1.0 - skill)
		if not _ignored[id]:
			hero.order_attack(u)
			return true
	return false


## Od 6. úrovně pomáhá čistit vlny, aby zápas někam vedl.
func _clear_wave() -> bool:
	if hero.level < 5:
		return false
	var close: Array[Unit] = []
	for u in game.units:
		if u.team != hero.team and u.kind == Unit.Kind.MINION and hero.edge_distance(u) < hero.attack_range + 60.0:
			close.append(u)
	if close.size() >= 3 and hero.can_cast("W") and _spell_pause <= 0.0 and rng.randf() < 0.3:
		_spell_pause = 1.5
		hero.order_cast("W", close[1].pos)
		return true
	for u in close:
		if (u.hp > hero.damage * 2.2 or hero.level >= 9) and _safe_at(hero.pos):
			hero.order_attack(u)
			return true
	return false


## Uhne schopnosti, která na něj letí nebo pod ním leží.
func _dodge() -> bool:
	for s in game.spells:
		if s.caster == null or not is_instance_valid(s.caster) or s.caster.team == hero.team:
			continue
		var away := Vector2.ZERO
		if s is BlueField or s is Eclipse:
			var center: Vector2 = s.center
			var reach: float = Balance.ABILITIES["W" if s is BlueField else "R"]["radius"] + 90.0
			if hero.pos.distance_to(center) > reach:
				continue
			away = (hero.pos - center).normalized() if hero.pos.distance_to(center) > 5.0 else Vector2(-LaneMap.dir(hero.team), 0.0)
		elif s is RedBolt:
			var bolt := s as RedBolt
			var rel := hero.pos - bolt.pos
			if rel.dot(bolt.direction) < 0.0 or absf(bolt.direction.cross(rel)) > 160.0:
				continue
			away = bolt.direction.orthogonal() * signf(bolt.direction.orthogonal().dot(rel) + 0.01)
		else:
			continue
		if not _dodges.has(s):
			_dodges[s] = rng.randf() < 0.3 + 0.6 * skill
		if not _dodges[s]:
			continue
		if s is Eclipse and hero.can_cast("E"):
			hero.order_cast("E", hero.pos + away * 500.0)
		else:
			hero.order_move(hero.pos + away * 320.0)
		return true
	if game.spells.is_empty():
		_dodges.clear()
	return false


## Krátké úkroky mezi útoky: do stran, k soupeři s převahou, od něj se ztrátou.
func _strafe(forward: float, foe_near: bool) -> void:
	if _step_left <= 0.0:
		_step_left = rng.randf_range(0.35, 0.8)
		var press := 0.0
		if foe_near:
			press = 110.0 if hero.hp / hero.max_hp > foe.hp / foe.max_hp else -130.0
			if hero.edge_distance(foe) < 330.0:
				press = -170.0
		_step = Vector2(forward * (press + rng.randf_range(-60.0, 60.0)), (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(130.0, 260.0))
		if absf(hero.pos.y + _step.y) > 480.0:
			_step.y = -_step.y
	var p := hero.pos + _step
	if _safe_at(p) or _wave_under_tower():
		hero.order_move(p)


func _hold_position(forward: float) -> void:
	# Čelo vlny je nejpokročilejší vlastní minion.
	var front := -INF
	for u in game.units:
		if u.team == hero.team and u.kind == Unit.Kind.MINION:
			front = maxf(front, u.pos.x * forward)
	var home: float = -Balance.CORE_S + 500.0
	for s in _standing_towers(hero.team):
		if s.kind == Unit.Kind.TOWER:
			home = maxf(home, s.pos.x * forward - 150.0)
	var want := home
	if front > -INF:
		want = maxf(front - 330.0, home)
	if foe.alive and foe.level > hero.level + 1:
		want -= 120.0
	if rng.randf() < 0.12:
		_sway = rng.randf_range(-260.0, 260.0)
	var p := Vector2(want * forward, _sway)
	while not _safe_at(p) and want > home and not _wave_under_tower():
		want -= 100.0
		p.x = want * forward
	if hero.pos.distance_to(p) > 90.0:
		hero.order_move(p)


func _wave_under_tower() -> bool:
	var t := _pushable_tower()
	return t != null and _covered(t)
