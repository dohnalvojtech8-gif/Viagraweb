class_name Bot
extends RefCounted
## Počítačem řízený hráč na libovolné pozici a s libovolným hrdinou. Na linii se drží za svými
## miniony, jungler čistí tábory a chodí pomáhat, o výtrysky a Lekrona se hraje týmově.
## Schopnosti řeší BotSkills, nákupy BotShop.

const THINK := 0.2
const SKILL_ORDER := ["Q", "W", "E", "Q", "Q", "R", "Q", "W", "Q", "W", "R", "W", "W", "E", "E", "R", "E", "E"]

var game: Game
var hero: Hero
var foe: Hero                  ## soupeř, kterého teď řeší, nejbližší viditelný
var lane := "mid"
var plan: TeamPlan
var skills: BotSkills
var fearless := false          ## neustupuje, jen pro zkoušky
var solo := false              ## hraje jen za sebe: nejde za týmem, nečeká na pomoc
var rng := RandomNumberGenerator.new()
var retreating := false
var skill := 0.4               ## 0 až 1: jak často trefuje last hity a míří přesně
var _ranged := true
var _wait := 0.0
var _ignored := {}             ## miniony, u kterých last hit nezkusí
var _spell_pause := 0.0
var _sway := 0.0
var _dodges := {}              ## schopnosti soupeře: uhne jim, nebo si nevšimne
var _step_left := 0.0
var _commit := 0.0             ## jak dlouho ještě jde naplno po soupeři
var _step := Vector2.ZERO
var _shopped := false          ## při téhle zastávce už nakoupil
var _gank: Hero                ## komu jde jungler na linii ublížit
var _gank_left := 0.0
var _gank_rest := 0.0


func _init(g: Game, h: Hero, seed_: int) -> void:
	game = g
	hero = h
	plan = g.plans[h.team]
	rng.seed = seed_
	_ranged = h.attack_range > 300.0
	skills = BotSkills.new(self)


func tick(delta: float) -> void:
	_spell_pause = maxf(0.0, _spell_pause - delta)
	_step_left -= delta
	_commit = maxf(0.0, _commit - delta)
	_gank_left -= delta
	_gank_rest -= delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = THINK
	_spend_points()
	_shop()
	if not hero.alive:
		retreating = false
		_commit = 0.0
		return
	if hero.untargetable or hero.cast_left > 0.0 or hero.dash_left > 0.0 or hero.stun_left > 0.0:
		return
	skills.answer()
	_decide()


func _shop() -> void:
	if not hero.can_shop():
		_shopped = false
	elif not _shopped:
		_shopped = true
		BotShop.visit(hero)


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


func _choose_foe() -> void:
	foe = null
	var best := 1500.0
	for h in game.heroes:
		if h.team == hero.team or not h.can_be_hit() or not game.sees(hero.team, h):
			continue
		var d := h.pos.distance_to(hero.pos) + 500.0 * h.hp / h.max_hp
		# Tým se soustředí na toho, koho už někdo zraňuje.
		if not solo and h.hurt_by.keys().any(func(m: Hero) -> bool: return m != hero and game.time - h.hurt_by[m] < 1.5):
			d -= 400.0
		if d < best:
			best = d
			foe = h


## Místo o kus blíž vlastní základně.
func _back(distance: float) -> Vector2:
	if Arena.lane_distance(lane, hero.pos) < 700.0:
		return Arena.lane_point(lane, hero.team, Arena.along(lane, hero.team, hero.pos) - distance)
	return hero.pos + (Arena.core_point(hero.team) - hero.pos).limit_length(distance)


func forward() -> Vector2:
	var s := Arena.along(lane, hero.team, hero.pos)
	return (Arena.lane_point(lane, hero.team, s + 200.0) - Arena.lane_point(lane, hero.team, s)).normalized()


func _decide() -> void:
	lane = plan.lane_for(hero.role) if not solo else TeamPlan.LANE_OF[hero.role]
	_choose_foe()
	var health := hero.hp / hero.max_hp
	var low := 0.3
	if hero.boost("rate") > 0.0 or hero.deathless_left > 0.0:
		low = 0.18
	elif foes_at(hero.pos, 950.0) > friends_at(hero.pos, 950.0):
		low = 0.45
	if health < low and not fearless:
		retreating = true
	elif health > 0.85:
		retreating = false
	if health < 0.55 and hero.potion_left <= 0.0 and not hero.at_spawn():
		hero.use_item(hero.items.find("lektvar"))
	var foe_near := foe != null and hero.edge_distance(foe) < 900.0
	if _dodge():
		return
	if skills.protect():
		return
	if hero.at_spawn() and health < 0.95:
		hero.order_stop()
		return
	if _go_home(foe_near):
		return
	if retreating:
		if foe_near and skills.escape(foe, _back(600.0)):
			return
		if foe_near and _finish_foe():
			return
		hero.order_move(Arena.spawn_point(hero.team))
		return

	var tower := _enemy_tower_near()
	if tower and (tower.attack_target == hero or not _covered(tower)):
		hero.order_move(hero.pos + (hero.pos - tower.pos).normalized() * 200.0 + (_back(450.0) - hero.pos))
		return
	if foe_near and _finish_foe():
		return
	if foe_near and (_commit > 0.0 or _wants_fight()):
		_fight()
		return
	if _minions_hit_me() and _commit <= 0.0:
		hero.order_move(_back(450.0))
		return
	if foe_near and _spell_pause <= 0.0 and skills.poke(foe):
		_spell_pause = rng.randf_range(0.6, 1.8)
		return
	if hero.windup_left > 0.0:
		return
	if _pick_coin():
		return
	if not solo and _help_mate():
		return
	if not solo and plan.joins(hero.role) and _team_goal():
		return
	if hero.role == "Jungler" and (solo or plan.goal != TeamPlan.Goal.GROUP or not (plan.push or game.time > 1500.0)) and _jungle_work():
		return
	if skills.idle():
		return
	if _farms() and hero.attack_cd <= 0.35 and (hero.hp > hero.max_hp * 0.5 or foe == null) and _last_hit():
		return
	# Mezi útoky nestojí na místě.
	if _ranged and hero.attack_cd > 0.35 and (foe_near or _minions_near() > 0):
		_strafe(foe_near)
		return
	if tower == null:
		tower = _pushable_tower()
	if tower and _covered(tower):
		hero.order_attack(tower)
		return
	if _fell_tree():
		return
	if _farms() and _clear_wave():
		return
	if foe_near and hero.in_attack_range(foe) and safe_at(hero.pos) and _minions_near() < 3 and health > foe.hp / foe.max_hp - 0.1 and rng.randf() < 0.3 + 0.5 * skill:
		hero.order_attack(foe)
		return
	_hold_position()


## Support nechává miniony svému střelci, dokud je poblíž.
func _farms() -> bool:
	return hero.role != "Support" or friends_at(hero.pos, 1400.0) < 2


## Návrat na základnu: doléčit se, nebo utratit zlato za další kus výbavy.
func _go_home(foe_near: bool) -> bool:
	if hero.at_spawn():
		return false
	var calm := not foe_near and foes_at(hero.pos, 1700.0) == 0 and game.time - hero.hurt_time > 3.0
	if hero.recall_left > 0.0:
		if calm:
			return true
		hero.order_stop()
		return false
	if not calm or _commit > 0.0 or hero.pos.distance_to(Arena.spawn_point(hero.team)) < 2500.0 or not safe_at(hero.pos):
		return false
	if not solo and plan.goal in [TeamPlan.Goal.VENT, TeamPlan.Goal.LEKRON, TeamPlan.Goal.DEFEND] and not retreating:
		return false
	var spare := -BotShop.missing(hero)
	if retreating or (spare >= 0.0 and (hero.hp < hero.max_hp * 0.6 or spare > 300.0)):
		hero.order_recall()
		return hero.recall_left > 0.0
	return false


func _pick_coin() -> bool:
	if Items.sum(hero.items, "coins") <= 0.0:
		return false
	for s in game.spells:
		if s is Trap and s.caster == hero and s.look["kind"] == "coin" and s.place().distance_to(hero.pos) < 750.0 and safe_at(s.place()):
			if foe != null and foe.pos.distance_to(s.place()) < 450.0 and hero.hp < hero.max_hp * 0.6:
				continue
			hero.order_move(s.place())
			return true
	return false


# --- Týmové cíle ---

## Síla hrdinů týmu poblíž místa, i s tímhle hrdinou. Zraněný se počítá méně.
func _force(team: int, at: Vector2, r: float) -> float:
	var sum := 0.0
	for h in game.heroes:
		if h.team == team and h.alive and (h == hero or (h.pos.distance_to(at) < r and game.sees(hero.team, h))):
			sum += strength(h) * (0.3 + 0.7 * h.hp / h.max_hp)
	return sum


## Přidá se ke spoluhráči, který poblíž bojuje, když spolu nebudou v menšině.
func _help_mate() -> bool:
	if hero.hp < hero.max_hp * 0.55:
		return false
	for m in game.heroes:
		if m == hero or m.team != hero.team or not m.alive or game.time - m.hurt_time > 1.5:
			continue
		if m.pos.distance_to(hero.pos) > (2800.0 if hero.role in ["Jungler", "Support", "Midlaner"] else 1800.0):
			continue
		for u: Hero in m.hurt_by:
			if game.time - m.hurt_by[u] > 1.5 or not u.can_be_hit() or not game.sees(hero.team, u) or not safe_at(u.pos):
				continue
			if _force(hero.team, u.pos, 1300.0) < _force(1 - hero.team, u.pos, 1300.0):
				continue
			foe = u
			if hero.pos.distance_to(u.pos) < 900.0:
				_commit = maxf(_commit, 2.5)
				_fight()
			else:
				hero.order_move(u.pos)
			return true
	return false


func _team_goal() -> bool:
	var j := game.jungle
	match plan.goal:
		TeamPlan.Goal.VENT:
			if hero.hp < hero.max_hp * 0.4:
				return false
			if foe != null and hero.in_attack_range(foe) and hero.attack_cd <= 0.0:
				hero.order_attack(foe)
				return true
			var at := j.vent_pos + _spread(260.0)
			if hero.pos.distance_to(at) > 60.0:
				hero.order_move(at)
			return true
		TeamPlan.Goal.LEKRON:
			var giant := j.lekron()
			if giant == null:
				return false
			var spot := giant.pos + Arena.forward(hero.team).rotated(PI + (Hero.ROLES.find(hero.role) - 2) * 0.35) * 680.0
			# Nejdřív se tým sejde, pak začne.
			if giant.hp >= giant.max_hp and friends_at(giant.pos, 1500.0) < mini(3, plan.alive(hero.team)):
				hero.order_move(spot)
			else:
				_hit_monster(giant)
			return true
		TeamPlan.Goal.DEFEND:
			if foe != null and foe.pos.distance_to(Arena.core_point(hero.team)) < 3300.0:
				_fight()
			else:
				hero.order_move(Arena.core_point(hero.team) + Arena.forward(hero.team) * 900.0 + _spread(300.0))
			return true
	return false


func _spread(r: float) -> Vector2:
	return Vector2.from_angle(TAU * Hero.ROLES.find(hero.role) / 5.0 + hero.team * 0.6) * r


func friends_at(p: Vector2, r: float) -> int:
	var n := 0
	for h in game.heroes:
		if h.team == hero.team and h.alive and h.pos.distance_to(p) < r:
			n += 1
	return n


# --- Džungle ---

func _jungle_work() -> bool:
	# Rozdělaný tábor se dočistí.
	for c in game.jungle.camps:
		if game.time - hero.last_fight.get(c["id"], -100.0) < 5.0 and c["type"] != "lekron" and not c["monsters"].is_empty():
			_hit_camp(c)
			return true
	if _gank_left > 0.0 and _gank != null and _gank.can_be_hit() and game.sees(hero.team, _gank) and safe_at(_gank.pos):
		foe = _gank
		if hero.pos.distance_to(_gank.pos) < 800.0:
			_commit = maxf(_commit, 3.0)
			_fight()
		else:
			hero.order_move(_gank.pos)
		return true
	_gank_left = 0.0
	if _gank_rest <= 0.0 and hero.level >= 3 and hero.hp > hero.max_hp * 0.6 and _look_for_gank():
		return true
	var best := {}
	var near := INF
	for c in game.jungle.camps:
		if c["type"] == "lekron" or c["side"] == 1 - hero.team:
			continue
		if not game.jungle.is_up(c) and c["next"] - game.time > 12.0:
			continue
		var d := hero.pos.distance_to(c["pos"])
		if d < near:
			near = d
			best = c
	if best.is_empty():
		return false
	if hero.hp < hero.max_hp * 0.4 and foe == null and near > 600.0:
		retreating = true
		return false
	_hit_camp(best)
	return true


func _look_for_gank() -> bool:
	var best := 5200.0
	for h in game.heroes:
		if h.team == hero.team or not h.can_be_hit() or not game.sees(hero.team, h) or not safe_at(h.pos):
			continue
		var d := hero.pos.distance_to(h.pos) + 2500.0 * h.hp / h.max_hp
		if d < best and friends_at(h.pos, 1300.0) > 0:
			best = d
			_gank = h
	if best >= 5200.0:
		return false
	_gank_left = 18.0
	_gank_rest = 70.0
	return true


func _hit_camp(c: Dictionary) -> void:
	var target: Monster
	for m: Monster in c["monsters"]:
		if m.can_be_hit() and (target == null or m.hp < target.hp):
			target = m
	if target == null or not game.sees(hero.team, target):
		if hero.pos.distance_to(c["pos"]) > 150.0:
			hero.order_move(c["pos"])
		return
	_hit_monster(target)


func _hit_monster(m: Monster) -> void:
	if hero.attack_cd > 0.1 and hero.pos.distance_to(m.pos) < 900.0 and skills.spend_on(m):
		return
	hero.order_attack(m)


## Obrátily se na hrdinu miniony? Aspoň dva, dokud mu to vadí.
func _minions_hit_me() -> bool:
	if hero.level >= 9:
		return false
	var n := 0
	for u in game.units:
		if u.team != hero.team and u.kind == Unit.Kind.MINION and u.attack_target == hero:
			n += 1
	return n >= 2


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


func safe_at(p: Vector2) -> bool:
	for s in _standing_towers(1 - hero.team):
		if s.kind == Unit.Kind.TOWER and p.distance_to(s.pos) < s.attack_range + s.radius + 80.0:
			return false
	return true


func _finish_foe() -> bool:
	if not safe_at(foe.pos):
		return false
	var total := hero.damage * (1.0 if _ranged else 2.0) + skills.burst()
	# S převahou jde do souboje dřív, než stačí jedno kombo.
	if hero.hp > foe.hp * 1.15:
		total *= 1.2 + 0.8 * skill
	if total < foe.hp + foe.shield():
		return false
	if skills.fight(foe):
		return true
	if hero.in_attack_range(foe) or (not _ranged and hero.edge_distance(foe) < 400.0):
		hero.order_attack(foe)
		return true
	return false


func foes_at(p: Vector2, r: float) -> int:
	var n := 0
	for h in game.heroes:
		if h.team != hero.team and h.alive and game.sees(hero.team, h) and h.pos.distance_to(p) < r:
			n += 1
	return n


## Pustí se do souboje, když má dost silné kombo a není na tom hůř.
func _wants_fight() -> bool:
	if not safe_at(foe.pos) or hero.hp / hero.max_hp < 0.45:
		return false
	var edge := hero.hp / hero.max_hp - foe.hp / foe.max_hp
	# Náskok ve výbavě a úrovních se pozná: silnější hráč jde do souboje ochotněji.
	var lead := strength(hero) / strength(foe) - 1.0
	var mates := friends_at(foe.pos, 1300.0)
	var them := foes_at(foe.pos, 1000.0)
	if mates > them:
		edge += 0.15
	if skills.ready_hits() < 2 or edge + lead * 0.5 < -0.15:
		return false
	if rng.randf() > 0.06 + 0.1 * skill + maxf(0.0, edge) * 0.4 + clampf(lead, 0.0, 0.5) * 0.4:
		return false
	# Do přesily jde jen s velkým náskokem.
	if mates < them and lead < 0.35 * (them - mates):
		return false
	_commit = rng.randf_range(4.0, 6.0)
	return true


static func strength(h: Hero) -> float:
	var worth := 0.0
	for id: String in h.items:
		worth += Items.ALL[id]["price"]
	return 1.0 + 0.09 * (h.level - 1) + worth / 9000.0


## Celý souboj: přiblížit, spojit schopnosti, mezi útoky kroužit kolem soupeře.
func _fight() -> void:
	if not safe_at(foe.pos) or (hero.hp / hero.max_hp < foe.hp / foe.max_hp - 0.3 and not fearless):
		_commit = 0.0
		return
	if hero.windup_left > 0.0:
		return
	if skills.fight(foe):
		return
	if hero.attack_cd <= 0.2 or not _ranged:
		hero.order_attack(foe)
		return
	if _step_left <= 0.0:
		_step_left = rng.randf_range(0.4, 0.9)
		_step.y = -_step.y if rng.randf() < 0.6 else _step.y
	var out := (hero.pos - foe.pos).normalized()
	var spin := 0.8 if _step.y > 0.0 else -0.8
	var p := foe.pos + out.rotated(spin) * hero.attack_range * 0.8
	hero.order_move(p if safe_at(p) else _back(200.0))


## Počká si na miniona, který už skoro padá, a dá mu poslední ránu.
func _last_hit() -> bool:
	var next: Unit = null
	for u in game.units:
		if u.team == hero.team or u.kind != Unit.Kind.MINION or hero.edge_distance(u) > hero.reach() + 420.0:
			continue
		if u.hp > hero.damage * 2.6 or not safe_at(u.pos - forward() * minf(hero.reach(), 500.0)):
			continue
		if not _ignored.has(u.id):
			_ignored[u.id] = rng.randf() < 0.5 * (1.0 - skill)
		if not _ignored[u.id] and (next == null or u.hp < next.hp):
			next = u
	if next == null:
		return false
	# Střela letí a ostatní miniony mezitím také ubírají.
	if next.hp <= hero.damage * 1.05 + 22.0:
		hero.order_attack(next)
	elif not hero.in_attack_range(next):
		hero.order_move(next.pos + (hero.pos - next.pos).normalized() * (hero.reach() + next.radius + hero.radius - 30.0))
	else:
		return false
	return true


## Liořin strom roste, tak ho pokácí, dokud je u něj klid.
func _fell_tree() -> bool:
	if hero.hp < hero.max_hp * 0.55:
		return false
	for u in game.units:
		if u is GuardTree and u.team != hero.team and u.seen[hero.team] and u.pos.distance_to(hero.pos) < 1100.0 and safe_at(u.pos) and foes_at(u.pos, 900.0) < friends_at(u.pos, 900.0) + 1:
			hero.order_attack(u)
			return true
	return false


## Od 6. úrovně pomáhá čistit vlny, aby zápas někam vedl.
func _clear_wave() -> bool:
	if hero.level < 5 and foe != null:
		return false
	var close: Array[Unit] = []
	for u in game.units:
		if u.team != hero.team and u.kind == Unit.Kind.MINION and hero.edge_distance(u) < maxf(hero.attack_range, 350.0) + 60.0:
			close.append(u)
	if close.size() >= 3 and _spell_pause <= 0.0 and rng.randf() < 0.3 and skills.spend_on(close[1]):
		_spell_pause = 1.5
		return true
	for u in close:
		if (u.hp > hero.damage * 2.6 or hero.level >= 9) and safe_at(hero.pos):
			hero.order_attack(u)
			return true
	return false


## Uhne schopnosti, která na něj letí nebo pod ním leží.
func _dodge() -> bool:
	if hero.deathless_left > 0.5:
		return false
	for s in game.spells:
		if s.caster == null or not is_instance_valid(s.caster) or s.caster.team == hero.team:
			continue
		var away := Vector2.ZERO
		if s is Zone:
			var z := s as Zone
			if z.follow != null or hero.pos.distance_to(z.center) > z.radius + 90.0:
				continue
			away = (hero.pos - z.center).normalized() if hero.pos.distance_to(z.center) > 5.0 else -Arena.forward(hero.team)
		elif s is LineShot:
			var bolt := s as LineShot
			var rel := hero.pos - bolt.pos
			if rel.dot(bolt.direction) < 0.0 or rel.length() > bolt.reach - bolt.travelled + 100.0 or absf(bolt.direction.cross(rel)) > bolt.width + 95.0:
				continue
			away = bolt.direction.orthogonal() * signf(bolt.direction.orthogonal().dot(rel) + 0.01)
		else:
			continue
		if not _dodges.has(s.id):
			_dodges[s.id] = rng.randf() < 0.3 + 0.6 * skill
		if not _dodges[s.id]:
			continue
		var out := skills.slot_for("away")
		if out != "" and s is Zone and (s as Zone).delay >= 0.5 and hero.hero_id != "vandal":
			hero.order_cast(out, hero.pos + away * 500.0)
		else:
			hero.order_move(hero.pos + away * 320.0)
		return true
	if game.spells.is_empty():
		_dodges.clear()
	return false


## Krátké úkroky mezi útoky: do stran, k soupeři s převahou, od něj se ztrátou.
func _strafe(foe_near: bool) -> void:
	var ahead := forward()
	if _step_left <= 0.0:
		_step_left = rng.randf_range(0.35, 0.8)
		var press := 0.0
		if foe_near:
			press = 110.0 if hero.hp / hero.max_hp > foe.hp / foe.max_hp else -130.0
			if hero.edge_distance(foe) < 330.0:
				press = -170.0
			elif hero.edge_distance(foe) < foe.reach() + 80.0:
				press = minf(press, 0.0)
		var side := (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(130.0, 260.0)
		_step = Vector2(press + rng.randf_range(-60.0, 60.0), side)
		if Arena.lane_distance(lane, hero.pos + ahead.orthogonal() * side) > 420.0:
			_step.y = -side
	var p := hero.pos + ahead * _step.x + ahead.orthogonal() * _step.y
	if safe_at(p) or _wave_under_tower():
		hero.order_move(p)


func _hold_position() -> void:
	# Čelo vlny je nejpokročilejší vlastní minion.
	var front := -INF
	for u in game.units:
		if u.team == hero.team and u.kind == Unit.Kind.MINION and (u as Minion).lane == lane:
			front = maxf(front, Arena.along(lane, hero.team, u.pos))
	var home := 1200.0
	for tier in 3:
		var t := game.tower(hero.team, lane, tier)
		if t.alive:
			home = Arena.along(lane, hero.team, t.pos) - 150.0
			break
	var want := home
	var behind := 330.0 if _ranged else 170.0
	if hero.role == "Support" and _ranged:
		behind = 430.0
	if front > -INF:
		want = maxf(front - behind, home)
	if foe != null and foe.level > hero.level + 1:
		want -= 120.0
	if hero.hp < hero.max_hp * 0.55 and foe != null:
		want -= 250.0
	if rng.randf() < 0.12:
		_sway = rng.randf_range(-260.0, 260.0)
	var p := Arena.lane_point(lane, hero.team, want, _sway)
	while not safe_at(p) and want > home and not _wave_under_tower():
		want -= 100.0
		p = Arena.lane_point(lane, hero.team, want, _sway)
	if hero.pos.distance_to(p) > 90.0:
		hero.order_move(p)


func _wave_under_tower() -> bool:
	var t := _pushable_tower()
	return t != null and _covered(t)
