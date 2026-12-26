class_name Game
extends Node3D
## Průběh zápasu: vlny minionů, poškození, odměny, konec hry.

signal match_over(winner: int)
signal floating_text(text: String, world: Vector3, color: Color, big: bool)
signal impact(strength: float)             ## otřes kamery
signal announcement(text: String, color: Color)

const BLUE := 0
const RED := 1
const NEUTRAL := 2

var headless := false
var running := false
var winner := -1
var time := 0.0
var wave := 0
var units: Array[Unit] = []
var structures: Array[Structure] = []
var heroes: Array[Hero] = []
var cores: Array[Structure] = [null, null]
var spells: Array[Spell] = []
var controllers: Array = []
var player: Hero
var first_blood_taken := false
var fx: Fx
var nav: Nav
var jungle: Jungle
var plans: Array[TeamPlan] = []
var rng := RandomNumberGenerator.new()
var vent_power := [0, 0]                ## kolik výtrysků tým vstřebal
var forge_left := [0.0, 0.0]            ## Lekronova výheň
var reveals: Array[Dictionary] = []     ## odkryté kusy řeky: team, pos, radius, until
var _look := 0
var _near := {}                         ## stojící stavby podle čtverců mapy
var _next_wave := Balance.FIRST_WAVE
var _spawn_queue: Array = []
var _flip := false


func setup(is_headless: bool) -> void:
	headless = is_headless
	fx = Fx.new()
	fx.game = self
	add_child(fx)
	nav = Nav.new()
	for team: int in [BLUE, RED]:
		_build_side(team)
		plans.append(TeamPlan.new(self, team))
	_map_structures()
	jungle = Jungle.new(self)
	for team: int in [BLUE, RED]:
		for i in Hero.ROLES.size():
			var h := DarkHorn.new()
			h.setup(self, team, Arena.spawn_point(team) + Vector2.from_angle(TAU * i / 5.0) * 170.0)
			h.role = Hero.ROLES[i]
			h.configure()
			heroes.append(h)
			add_unit(h)
	look()


func hero_of(team: int, role: String) -> DarkHorn:
	for h in heroes:
		if h.team == team and h.role == role:
			return h as DarkHorn
	return null


func add_unit(u: Unit) -> void:
	if not headless:
		dress(u)
		if player:
			_look_at(u)
			u.visible = u.seen[player.team]
	add_child(u)
	units.append(u)


func dress(u: Unit) -> void:
	if u is DarkHorn:
		Models.dress_hero(u as DarkHorn)
	elif u is Minion:
		Models.dress_minion(u as Minion)
	elif u is Monster:
		Models.dress_monster(u as Monster)
	elif u is Structure:
		Models.dress_structure(u as Structure)


func _build_side(team: int) -> void:
	var third: Array[Structure] = []
	var base: Array[Structure] = []
	var before: Structure
	for d: Array in Arena.TOWERS:
		var t := Structure.new()
		t.setup(self, team, Arena.at(d[2], team))
		t.configure_tower(d[1])
		t.lane = d[0]
		if t.lane == "base":
			t.any_guard = third
			base.append(t)
		elif t.tier > 0:
			t.guards = [before] as Array[Structure]
		if t.tier == 2:
			third.append(t)
		before = t
		structures.append(t)
	var core := Structure.new()
	core.setup(self, team, Arena.core_point(team))
	core.configure_core()
	core.guards = base
	cores[team] = core
	structures.append(core)
	for s in structures:
		if s.team == team:
			nav.block(s.pos, s.radius, true)
			add_unit(s)


func tower(team: int, lane: String, tier: int) -> Structure:
	for s in structures:
		if s.team == team and s.lane == lane and s.tier == tier:
			return s
	return null


func _physics_process(delta: float) -> void:
	if running:
		tick(delta)


func _process(_delta: float) -> void:
	for s in spells:
		s.render()
		if s.node:
			s.node.visible = fx.shown(s.place())


func tick(delta: float) -> void:
	time += delta
	for u in units:
		u.prev_pos = u.pos
	for p in plans:
		p.tick(delta)
	for c in controllers:
		c.tick(delta)
	_tick_waves(delta)
	jungle.tick(delta)
	_tick_forge(delta)
	# Pořadí se střídá, aby žádný tým neměl výhodu prvního tahu.
	var order := units.duplicate()
	_flip = not _flip
	if _flip:
		order.reverse()
	for u: Unit in order:
		if u.alive or u.kind == Unit.Kind.HERO:
			u.tick(delta)
	var active := spells.duplicate()
	for s: Spell in active:
		s.tick(delta)
		if s.done:
			s.cleanup()
			spells.erase(s)
	_separate(delta)
	_look -= 1
	if _look <= 0:
		_look = 6
		look()


# --- Výhled ---

## Vidí tým danou jednotku? Vlastní a stavby vždy, ostatní jen v dohledu někoho ze svých.
func sees(team: int, u: Unit) -> bool:
	return u.seen[team]


## Desetkrát za sekundu se přepočítá, kdo koho vidí.
func look() -> void:
	reveals = reveals.filter(func(r: Dictionary) -> bool: return r["until"] > time)
	for u in units:
		_look_at(u)


func _look_at(u: Unit) -> void:
	for team in 2:
		u.seen[team] = u.team == team or u.is_structure() or can_see_place(team, u.pos)


func can_see_place(team: int, p: Vector2) -> bool:
	for ally in units:
		if ally.team == team and ally.alive:
			var reach := ally.vision()
			if ally.pos.distance_squared_to(p) <= reach * reach:
				return true
	for r in reveals:
		if r["team"] == team and p.distance_to(r["pos"]) <= r["radius"]:
			return true
	return false


# --- Vlny ---

func _tick_waves(delta: float) -> void:
	if time >= _next_wave:
		_next_wave += Balance.WAVE_EVERY
		_queue_wave()
		wave += 1
	for item: Dictionary in _spawn_queue.duplicate():
		item["wait"] -= delta
		if item["wait"] <= 0.0:
			_spawn_queue.erase(item)
			for team: int in [BLUE, RED]:
				for lane: String in Arena.LANES:
					_spawn_minion(team, lane, item["type"], item["offset"])


func _queue_wave() -> void:
	var wait := 0.0
	var types := ["melee", "siege", "caster"]
	for t: String in types:
		if t == "siege" and (wave + 1) % Balance.SIEGE_EVERY != 0:
			continue
		for i: int in Balance.MINIONS[t]["count"]:
			_spawn_queue.append({"type": t, "wait": wait, "offset": [0.0, -110.0, 110.0][i]})
			wait += 0.55


func _spawn_minion(team: int, lane: String, type: String, offset: float) -> void:
	var m := Minion.new()
	m.setup(self, team, Arena.lane_point(lane, team, 700.0, offset))
	m.lane = lane
	m.configure(type, wave, offset)
	if forge_left[team] > 0.0:
		m.empower(true)
	add_unit(m)


# --- Lekronova výheň ---

func light_forge(team: int) -> void:
	forge_left[team] = Balance.FORGE_TIME
	_empower_minions(team, true)
	announcement.emit("%s tým získal Lekronovu výheň" % ["Modrý", "Rudý"][team], Color(1.0, 0.6, 0.25))


func _tick_forge(delta: float) -> void:
	for team in 2:
		if forge_left[team] > 0.0:
			forge_left[team] -= delta
			if forge_left[team] <= 0.0:
				_empower_minions(team, false)


func _empower_minions(team: int, on: bool) -> void:
	for u in units:
		if u.team == team and u is Minion:
			(u as Minion).empower(on)


## Poškození po započtení výtrysků a Lekronovy výhně.
func boosted(source: Unit, victim: Unit, amount: float, tag: String) -> float:
	if source == null or source.team == NEUTRAL or source.is_structure():
		return amount
	var out := amount
	var is_hero := source.kind == Unit.Kind.HERO
	if is_hero:
		out *= 1.0 + Balance.VENT_DAMAGE * vent_power[source.team]
	if forge_left[source.team] > 0.0 and tag == "":
		out *= 1.0 + (Balance.FORGE_ATTACK if is_hero else Balance.FORGE_MINION_DMG)
		if victim.kind == Unit.Kind.TOWER:
			out *= 1.0 + Balance.FORGE_TOWER
	return out


# --- Pohyb ---

func _tile(p: Vector2) -> Vector2i:
	return Vector2i((p / 1000.0).floor())


## Do každého čtverce mapy zapíše stavby, které mohou v okolí překážet.
func _map_structures() -> void:
	_near.clear()
	for s in structures:
		if not s.alive:
			continue
		for y in [-1, 0, 1]:
			for x in [-1, 0, 1]:
				var t := _tile(s.pos) + Vector2i(x, y)
				if not _near.has(t):
					_near[t] = []
				_near[t].append(s)


func standing_near(p: Vector2) -> Array:
	return _near.get(_tile(p), [])


## Posune bod mimo stavby a zpět na místo, kde se dá chodit.
func resolve_position(p: Vector2, r: float) -> Vector2:
	var out := Nav.clamp_walk(p)
	for s: Structure in standing_near(out):
		if not s.alive:
			continue
		var gap := s.radius + r
		var d := out - s.pos
		if d.length_squared() < gap * gap:
			out = s.pos + (d.normalized() if d.length() > 0.1 else Vector2.UP) * gap
	return out


## Směr k cíli, který obejde stavbu stojící v cestě.
func steer(u: Unit, target: Vector2) -> Vector2:
	var to := target - u.pos
	var dist := to.length()
	var heading := to / maxf(dist, 0.001)
	for s: Structure in standing_near(u.pos):
		if not s.alive or s == u.attack_target:
			continue
		var gap := s.radius + u.radius + 12.0
		var rel := s.pos - u.pos
		var along := rel.dot(heading)
		if along <= 0.0 or along > minf(dist, 700.0):
			continue
		var side := heading.cross(rel)
		if absf(side) >= gap:
			continue
		var perp := Vector2(-heading.y, heading.x) * (-1.0 if side >= 0.0 else 1.0)
		var way := s.pos + perp * gap
		if u.pos.distance_to(s.pos) <= gap + 4.0:
			# Těsně u stavby: jít po tečně.
			var n := (u.pos - s.pos).normalized()
			var tangent := Vector2(-n.y, n.x)
			return tangent if tangent.dot(perp + heading * 0.2) > 0.0 else -tangent
		return (way - u.pos).normalized()
	return heading


## Miniony jedné linie a hrdinové se navzájem jemně odtlačují, aby nestáli v sobě.
func _separate(delta: float) -> void:
	var groups := {"top": [], "mid": [], "bot": [], "hero": []}
	for u in units:
		if u.kind == Unit.Kind.MINION:
			groups[(u as Minion).lane].append(u)
		elif u.kind == Unit.Kind.HERO and u.alive and not u.untargetable:
			groups["hero"].append(u)
	for list: Array in groups.values():
		list.sort_custom(func(a: Unit, b: Unit) -> bool: return a.pos.x < b.pos.x)
		for i in list.size():
			var a: Unit = list[i]
			for j in range(i + 1, list.size()):
				var b: Unit = list[j]
				var d := b.pos - a.pos
				if d.x > 130.0:
					break
				var gap := (a.radius + b.radius) * 0.95
				var dist := d.length()
				if dist >= gap:
					continue
				var push := (d / dist if dist > 0.1 else Vector2.UP) * minf((gap - dist) * 0.5, 160.0 * delta)
				a.pos = resolve_position(a.pos - push, a.radius)
				b.pos = resolve_position(b.pos + push, b.radius)


# --- Poškození a odměny ---

func add_spell(s: Spell) -> void:
	s.game = self
	spells.append(s)
	if not headless:
		s.start()


func fire_homing(from: Unit, target: Unit, amount: float) -> void:
	add_spell(HomingShot.new(from, target, amount))


func deal(source: Unit, victim: Unit, amount: float, tag := "") -> void:
	if not victim.can_be_hit():
		return
	amount = boosted(source, victim, amount, tag)
	victim.hp -= amount
	if not headless:
		victim.flinch(source, amount / victim.max_hp)
		_shake_for(source, victim, amount, tag)
	var hero := source as Hero
	if hero:
		victim.last_hero = hero
		victim.last_hero_time = time
		if victim.kind == Unit.Kind.HERO:
			(victim as Hero).hurt_by[hero] = time
			_call_for_help(hero, victim)
		elif victim is Monster:
			hero.last_fight[(victim as Monster).camp["id"]] = time
			(victim as Monster).provoke(hero)
		if tag == "" and hero.red_left > 0.0:
			victim.apply_slow(Balance.RED_SLOW, Balance.RED_SLOW_TIME)
	if not headless and player != null and (source == player or (victim == player and not source is Minion)):
		var color := Color(1, 1, 1)
		match tag:
			"Q": color = Color(1.0, 0.42, 0.42)
			"W": color = Color(0.5, 0.78, 1.0)
			"R", "mark": color = Color(0.86, 0.6, 1.0)
		if victim == player:
			color = Color(1.0, 0.25, 0.2)
		floating_text.emit(str(roundi(amount)), victim.visual_position() + Vector3(0, victim.height, 0), color, tag != "")
	if victim.hp <= 0.0:
		_kill(source, victim)


func _shake_for(source: Unit, victim: Unit, amount: float, tag: String) -> void:
	if player == null or (source != player and victim != player):
		return
	if victim == player:
		if not source is Minion:
			impact.emit(clampf(amount / player.max_hp * 1.1, 0.04, 0.3))
	elif tag in ["Q", "mark", "R"]:
		impact.emit({"Q": 0.09, "mark": 0.13, "R": 0.16}[tag])


func _call_for_help(attacker: Hero, victim: Unit) -> void:
	for u in units:
		if u.team != victim.team or not u.alive:
			continue
		if u is Minion and u.pos.distance_to(attacker.pos) < 500.0:
			(u as Minion).provoke(attacker)
		elif u is Structure and u.kind == Unit.Kind.TOWER and u.in_attack_range(attacker):
			(u as Structure).focus = attacker


func _kill(source: Unit, victim: Unit) -> void:
	victim.hp = 0.0
	victim.alive = false
	victim.on_death(source)
	var hero := source as Hero
	match victim.kind:
		Unit.Kind.MINION:
			_reward_minion(hero, victim as Minion)
			units.erase(victim)
			_dispose(victim)
		Unit.Kind.MONSTER:
			var m := victim as Monster
			units.erase(victim)
			if hero:
				_give_gold(hero, m.gold, m)
				_share_xp(hero.team, m.pos, m.xp)
			jungle.on_kill(m, hero)
			_dispose(victim)
		Unit.Kind.TOWER:
			nav.block(victim.pos, victim.radius, false)
			_map_structures()
			for h in heroes:
				if h.team != victim.team:
					_give_gold(h, Balance.TOWER_GOLD, victim)
					h.gain_xp(Balance.TOWER_XP)
			units.erase(victim)
			fx.collapse(victim)
			if player and victim.pos.distance_to(player.pos) < 2500.0:
				impact.emit(0.45)
			var whose := "naše" if player and victim.team == player.team else "soupeřova"
			var where: String = {"top": "na horní linii", "mid": "na střední linii", "bot": "na dolní linii", "base": "u jádra"}[(victim as Structure).lane]
			announcement.emit("Padla %s věž %s" % [whose, where], team_color(1 - victim.team))
		Unit.Kind.CORE:
			units.erase(victim)
			fx.collapse(victim)
			running = false
			winner = 1 - victim.team
			match_over.emit(winner)
		Unit.Kind.HERO:
			_reward_hero_kill(hero, victim as Hero)


func team_color(team: int) -> Color:
	return Color(0.55, 0.85, 1.0) if team == BLUE else Color(1.0, 0.5, 0.45)


func _reward_minion(killer: Hero, m: Minion) -> void:
	# Zlato jen za last hit.
	if killer:
		killer.minion_kills += 1
		_give_gold(killer, m.gold, m)
	_share_xp(1 - m.team, m.pos, m.xp)


## Zkušenosti si rozdělí hrdinové poblíž.
func _share_xp(team: int, at: Vector2, xp: float) -> void:
	var near: Array[Hero] = []
	for h in heroes:
		if h.team == team and h.alive and h.pos.distance_to(at) <= Balance.XP_RADIUS:
			near.append(h)
	for h in near:
		h.gain_xp(xp / near.size())


func _reward_hero_kill(killer: Hero, victim: Hero) -> void:
	if killer == null and time - victim.last_hero_time <= Balance.KILL_CREDIT_TIME:
		killer = victim.last_hero
	if player == null or sees(player.team, victim):
		fx.hero_death(victim)
	if killer:
		killer.kills += 1
		killer.gain_xp(Balance.HERO_KILL_XP + Balance.HERO_KILL_XP_PER_LEVEL * victim.level)
	for h: Hero in victim.hurt_by:
		if h != killer and h.team != victim.team and time - victim.hurt_by[h] <= Balance.KILL_CREDIT_TIME:
			h.assists += 1
	victim.hurt_by.clear()
	if player:
		var text := "Padl jsi" if victim == player else ("Spojenec padl" if victim.team == player.team else "Soupeř padl")
		announcement.emit(text, team_color(1 - victim.team))
	if killer:
		_give_gold(killer, Balance.HERO_KILL_GOLD + _kill_bonus(killer), victim)


## Bonus za first blood a za sérii zabití rychle po sobě.
func _kill_bonus(killer: Hero) -> float:
	var bonus := 0.0
	if not first_blood_taken:
		first_blood_taken = true
		bonus += Balance.FIRST_BLOOD_GOLD
		announcement.emit("First blood", team_color(killer.team))
	var limit := Balance.PENTA_TIME if killer.streak == 4 else Balance.STREAK_TIME
	killer.streak = killer.streak + 1 if time - killer.last_kill_time <= limit else 1
	killer.last_kill_time = time
	if killer.streak > 1:
		bonus += Balance.STREAK_GOLD[killer.streak - 1]
		announcement.emit(["Double kill", "Triple kill", "Quadra kill", "Penta kill"][killer.streak - 2], team_color(killer.team))
	if killer.streak == 5:
		killer.streak = 0
	return bonus


func _give_gold(h: Hero, amount: float, from: Unit) -> void:
	h.gold += amount
	if h == player and not headless:
		floating_text.emit("+%d zlata" % roundi(amount), from.visual_position() + Vector3(0, from.height * 0.6, 0), Color(1.0, 0.82, 0.3), true)


func on_level_up(h: Hero) -> void:
	if player == null or sees(player.team, h):
		fx.level_up(h)


func on_respawn(h: Hero) -> void:
	on_level_up(h)


func _dispose(u: Unit) -> void:
	if headless or not u.visible:
		u.queue_free()
	else:
		fx.minion_death(u)
