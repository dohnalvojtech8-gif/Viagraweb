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


func _init(g: Game, h: DarkHorn, f: Hero, seed_: int) -> void:
	game = g
	hero = h
	foe = f
	rng.seed = seed_


func tick(delta: float) -> void:
	_spell_pause = maxf(0.0, _spell_pause - delta)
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
	if foe_near and (_finish_foe() or _poke_foe()):
		return
	if hero.windup_left > 0.0:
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
	if foe_near and hero.in_attack_range(foe) and _safe_at(hero.pos) and _minions_near() < 4 and rng.randf() < 0.15 + 0.5 * skill:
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
