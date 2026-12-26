class_name Game
extends Node3D
## Průběh zápasu: vlny minionů, poškození, odměny, konec hry.

signal match_over(winner: int)
signal floating_text(text: String, world: Vector3, color: Color, big: bool)
signal impact(strength: float)             ## otřes kamery
signal announcement(text: String, color: Color)

const BLUE := 0
const RED := 1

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
var _next_wave := Balance.FIRST_WAVE
var _spawn_queue: Array = []
var _flip := false


func setup(is_headless: bool) -> void:
	headless = is_headless
	fx = Fx.new()
	fx.game = self
	add_child(fx)
	for team: int in [BLUE, RED]:
		_build_side(team)
		var h := DarkHorn.new()
		h.setup(self, team, LaneMap.spawn_point(team))
		h.configure()
		if not headless:
			Models.dress_hero(h)
		add_child(h)
		units.append(h)
		heroes.append(h)


func _build_side(team: int) -> void:
	var side := -LaneMap.dir(team)
	var built: Array[Structure] = []
	for i in Balance.TOWERS.size():
		var d: Dictionary = Balance.TOWERS[i]
		var t := Structure.new()
		t.setup(self, team, Vector2(side * d["s"], d["l"]))
		t.configure_tower(i)
		if i > 0:
			t.guards = [built[mini(i - 1, 2)]] as Array[Structure]
		built.append(t)
	var core := Structure.new()
	core.setup(self, team, Vector2(side * Balance.CORE_S, 0.0))
	core.configure_core()
	core.guards = [built[3], built[4]] as Array[Structure]
	cores[team] = core
	built.append(core)
	for s in built:
		if not headless:
			Models.dress_structure(s)
		add_child(s)
		units.append(s)
		structures.append(s)


func _physics_process(delta: float) -> void:
	if running:
		tick(delta)


func _process(_delta: float) -> void:
	for s in spells:
		s.render()


func tick(delta: float) -> void:
	time += delta
	for u in units:
		u.prev_pos = u.pos
	for c in controllers:
		c.tick(delta)
	_tick_waves(delta)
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


# --- Výhled ---

## Vidí tým danou jednotku? Vlastní a stavby vždy, soupeře jen v dohledu někoho ze svých.
func sees(team: int, u: Unit) -> bool:
	if u.team == team or u.is_structure():
		return true
	for ally in units:
		if ally.team == team and ally.alive:
			var reach := ally.vision()
			if ally.pos.distance_squared_to(u.pos) <= reach * reach:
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
				_spawn_minion(team, item["type"], item["offset"])


func _queue_wave() -> void:
	var wait := 0.0
	var types := ["melee", "siege", "caster"]
	for t: String in types:
		if t == "siege" and (wave + 1) % Balance.SIEGE_EVERY != 0:
			continue
		for i: int in Balance.MINIONS[t]["count"]:
			_spawn_queue.append({"type": t, "wait": wait, "offset": [0.0, -110.0, 110.0][i]})
			wait += 0.55


func _spawn_minion(team: int, type: String, offset: float) -> void:
	var m := Minion.new()
	m.setup(self, team, Vector2(-LaneMap.dir(team) * 6350.0, offset))
	m.configure(type, wave, offset)
	if not headless:
		Models.dress_minion(m)
	add_child(m)
	units.append(m)


# --- Pohyb ---

## Posune bod mimo stavby a zpět na místo, kde se dá chodit.
func resolve_position(p: Vector2, r: float) -> Vector2:
	var out := LaneMap.clamp_walk(p)
	for s in structures:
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
	for s in structures:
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


## Miniony se navzájem jemně odtlačují, aby nestály v sobě.
func _separate(delta: float) -> void:
	var n := units.size()
	for i in n:
		var a := units[i]
		if a.kind != Unit.Kind.MINION:
			continue
		for j in range(i + 1, n):
			var b := units[j]
			if b.kind != Unit.Kind.MINION:
				continue
			var d := b.pos - a.pos
			var gap := (a.radius + b.radius) * 0.95
			if absf(d.x) > gap or absf(d.y) > gap:
				continue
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
	victim.hp -= amount
	if not headless:
		victim.flinch(source, amount / victim.max_hp)
		_shake_for(source, victim, amount, tag)
	var hero := source as Hero
	if hero:
		victim.last_hero = hero
		victim.last_hero_time = time
		if victim.kind == Unit.Kind.HERO:
			_call_for_help(hero, victim)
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
		Unit.Kind.TOWER:
			for h in heroes:
				if h.team != victim.team:
					_give_gold(h, Balance.TOWER_GOLD, victim)
					h.gain_xp(Balance.TOWER_XP)
			units.erase(victim)
			fx.collapse(victim)
			if player and victim.pos.distance_to(player.pos) < 2500.0:
				impact.emit(0.45)
			announcement.emit("Rudá věž padla" if victim.team == RED else "Naše věž padla", _team_color(1 - victim.team))
		Unit.Kind.CORE:
			units.erase(victim)
			fx.collapse(victim)
			running = false
			winner = 1 - victim.team
			match_over.emit(winner)
		Unit.Kind.HERO:
			_reward_hero_kill(hero, victim as Hero)


func _team_color(team: int) -> Color:
	return Color(0.55, 0.85, 1.0) if team == BLUE else Color(1.0, 0.5, 0.45)


func _reward_minion(killer: Hero, m: Minion) -> void:
	# Zlato jen za last hit.
	if killer:
		killer.minion_kills += 1
		_give_gold(killer, m.gold, m)
	# Zkušenosti si rozdělí hrdinové poblíž.
	var near: Array[Hero] = []
	for h in heroes:
		if h.team != m.team and h.alive and h.pos.distance_to(m.pos) <= Balance.XP_RADIUS:
			near.append(h)
	for h in near:
		h.gain_xp(m.xp / near.size())


func _reward_hero_kill(killer: Hero, victim: Hero) -> void:
	if killer == null and time - victim.last_hero_time <= Balance.KILL_CREDIT_TIME:
		killer = victim.last_hero
	if player == null or sees(player.team, victim):
		fx.hero_death(victim)
	if killer:
		killer.kills += 1
		killer.gain_xp(Balance.HERO_KILL_XP + Balance.HERO_KILL_XP_PER_LEVEL * victim.level)
	if player:
		var mine := victim.team == player.team
		announcement.emit("Padl jsi" if mine else "Soupeř padl", _team_color(1 - victim.team))
	if killer:
		_give_gold(killer, Balance.HERO_KILL_GOLD + _kill_bonus(killer), victim)


## Bonus za first blood a za sérii zabití rychle po sobě.
func _kill_bonus(killer: Hero) -> float:
	var bonus := 0.0
	if not first_blood_taken:
		first_blood_taken = true
		bonus += Balance.FIRST_BLOOD_GOLD
		announcement.emit("First blood", _team_color(killer.team))
	var limit := Balance.PENTA_TIME if killer.streak == 4 else Balance.STREAK_TIME
	killer.streak = killer.streak + 1 if time - killer.last_kill_time <= limit else 1
	killer.last_kill_time = time
	if killer.streak > 1:
		bonus += Balance.STREAK_GOLD[killer.streak - 1]
		announcement.emit(["Double kill", "Triple kill", "Quadra kill", "Penta kill"][killer.streak - 2], _team_color(killer.team))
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
