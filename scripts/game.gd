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
var remote := false                     ## hra běží jinde, tady se jen ukazuje
var outbox: Array = []                  ## události pro ostatní hráče online
var hosting := false
var guest: NetGuest                     ## spojení s hostitelem, když hra běží jinde
var watching := BLUE                    ## za který tým se díváme
var by_id := {}
var _next_id := 1
var _next_spell := 1
var barriers: Array[Barrier] = []
var pits: Array[Pit] = []
var by_spell: Spell                     ## střela nebo plocha, která právě zasahuje
var _auras := {}
var _aura_wait := 0.0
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


## Postaví bojiště a hrdiny podle obsazení. Bez něj hraje všech deset míst počítač.
func setup(is_headless: bool, who: MatchSetup = null) -> void:
	headless = is_headless
	if who == null:
		who = MatchSetup.fresh()
		who.slots[2]["hero"] = ""
	who.fill(rng)
	fx = Fx.new()
	fx.game = self
	add_child(fx)
	nav = Nav.new()
	for team: int in [BLUE, RED]:
		_build_side(team)
		plans.append(TeamPlan.new(self, team))
	_map_structures()
	jungle = Jungle.new(self)
	for i in who.slots.size():
		var place := who.slots[i]
		if place["who"] == MatchSetup.Who.EMPTY:
			continue
		var team := MatchSetup.team_of(i)
		var h := Hero.new()
		h.setup(self, team, Arena.spawn_point(team) + Vector2.from_angle(TAU * (i % 5) / 5.0) * 170.0)
		h.role = MatchSetup.role_of(i)
		h.player_name = place["name"]
		h.extras.assign(place["extras"])
		h.configure(place["hero"])
		heroes.append(h)
		add_unit(h)
	look()


func player_team() -> int:
	return player.team if player else watching


func hero_of(team: int, role: String) -> Hero:
	for h in heroes:
		if h.team == team and h.role == role:
			return h
	return null


func add_unit(u: Unit) -> void:
	if u.id == 0:
		u.id = _next_id
		_next_id += 1
	by_id[u.id] = u
	if not headless:
		dress(u)
		if player:
			_look_at(u)
			u.visible = u.seen[player.team]
	add_child(u)
	units.append(u)


func dress(u: Unit) -> void:
	if u is Hero:
		KostraPose.dress(u as Hero)
	elif u is Minion:
		Models.dress_minion(u as Minion)
	elif u is Monster:
		Models.dress_monster(u as Monster)
	elif u is Structure:
		Models.dress_structure(u as Structure)
	elif u is GuardTree:
		UltFx.dress_tree(u as GuardTree)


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
			# Pasti a mince vidí jen tým, kterému patří.
			s.node.visible = fx.shown(s.place()) and s.node.get_meta("owner_only", player_team()) == player_team()


func tick(delta: float) -> void:
	time += delta
	if remote:
		guest.tick(delta)
		_tick_spells(delta)
		return
	_tick_auras(delta)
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
	_tick_spells(delta)
	_separate(delta)
	_look -= 1
	if _look <= 0:
		_look = 6
		look()


func _tick_spells(delta: float) -> void:
	for s: Spell in spells.duplicate():
		if not s.done and not s.frozen:
			s.tick(delta)
		if s.done:
			end_spell(s)


func end_spell(s: Spell) -> void:
	if not spells.has(s):
		return
	s.done = true
	s.cleanup()
	spells.erase(s)
	if s is Barrier:
		barriers.erase(s)
	elif s is Pit and pits.has(s):
		pits.erase(s)
		_block_pit(s as Pit, false)
	if hosting:
		outbox.append(["end", s.id, s])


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
		u.seen[team] = u.team == team or (u.is_structure() and u.kind != Unit.Kind.TREE) or (u.stealth_left <= 0.0 and can_see_place(team, u.pos))


## Keř schová všechno uvnitř před tím, kdo v něm nestojí. Přes zeď není vidět.
func can_see_place(team: int, p: Vector2) -> bool:
	var brush := Arena.brush_at(p)
	for ally in units:
		if ally.team == team and ally.alive:
			var reach := ally.vision()
			if ally.pos.distance_squared_to(p) <= reach * reach:
				if brush >= 0 and Arena.brush_at(ally.pos) != brush:
					continue
				if not Arena.sight_blocked(ally.pos, p):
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
	announce("%s tým získal Lekronovu výheň" % ["Modrý", "Rudý"][team], Color(1.0, 0.6, 0.25))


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


# --- Předměty a účinky na tým ---

func _tick_auras(delta: float) -> void:
	_aura_wait -= delta
	if _aura_wait > 0.0:
		return
	_aura_wait = 0.25
	_auras.clear()
	for h in heroes:
		if not h.alive:
			continue
		for id: String in h.items:
			var aura: String = Items.ALL[id].get("aura", "")
			if aura != "":
				for a in heroes:
					if a.team == h.team and a.pos.distance_to(h.pos) <= Items.AURA_RADIUS:
						_auras[[a, aura]] = true
			if id == "kotva":
				for a in heroes:
					if a.team != h.team and a.pos.distance_to(h.pos) <= Items.DRAG_RADIUS + a.radius:
						_auras[[a, "drag"]] = true


func has_aura(h: Hero, aura: String) -> bool:
	return _auras.has([h, aura])


func drag_on(h: Hero) -> float:
	return Items.ALL["kotva"]["drag"] if _auras.has([h, "drag"]) else 0.0


## Může zdroj cíl zranit? Při Utopení jen ti dva navzájem.
func can_harm(source: Unit, victim: Unit) -> bool:
	if not victim.can_be_hit():
		return false
	if victim.duel != null and source != null and source != victim.duel:
		return false
	return source == null or source.duel == null or source.duel == victim


func friends_near(u: Unit, r: float) -> int:
	var n := 0
	for other in units:
		if other != u and other.team == u.team and other.alive and not other.is_structure() and other.pos.distance_to(u.pos) <= r:
			n += 1
	return n


## Štít prázdnoty zruší jednu celou schopnost, i když zasahuje víckrát.
func warded(source: Hero, victim: Unit, slot: String) -> bool:
	var h := victim as Hero
	if h == null or not Items.sum(h.items, "ward"):
		return false
	if h.ward_block.get("source") == source and h.ward_block.get("slot") == slot and time < h.ward_block["until"]:
		return true
	if h.ward_cd > 0.0:
		return false
	h.ward_cd = Items.sum(h.items, "ward")
	h.ward_block = {"source": source, "slot": slot, "until": time + 1.0}
	show_fx("ring", [h.pos, 140.0, Color(0.6, 0.6, 1.0)])
	return true


## Zastaví střelu týmu světelná zeď soupeře?
func screened(a: Vector2, b: Vector2, team: int) -> bool:
	for w in barriers:
		if not w.solid and w.caster.team != team and w.cut(a, b):
			return true
	return false


## Efekt, který mají vidět i ostatní hráči online.
func show_fx(effect: String, args: Array) -> void:
	if hosting:
		outbox.append(["fx", effect, args])
	if not headless:
		fx.callv(effect, args)


func announce(text: String, color: Color, team := -1) -> void:
	if hosting:
		outbox.append(["say", text, color, team])
	if team < 0 or team == player_team():
		announcement.emit(text, color)


# --- Pohyb ---

func _tile(p: Vector2) -> Vector2i:
	return Vector2i((p / 1000.0).floor())


## Do každého čtverce mapy zapíše stavby, které mohou v okolí překážet.
func _map_structures() -> void:
	_near.clear()
	var all: Array[Unit] = []
	all.assign(structures)
	all.append_array(units.filter(func(u: Unit) -> bool: return u is GuardTree))
	for s in all:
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
	for w in barriers:
		if w.solid:
			out = w.push_out(out, r)
	for h in pits:
		out = h.push_out(out, r)
	for s: Unit in standing_near(out):
		if not is_instance_valid(s) or not s.alive:
			continue
		var gap := s.radius + r
		var d := out - s.pos
		if d.length_squared() < gap * gap:
			out = s.pos + (d.normalized() if d.length() > 0.1 else Vector2.UP) * gap
	return out


func open_pit(p: Pit) -> void:
	pits.append(p)
	_block_pit(p, true)


func _block_pit(p: Pit, solid: bool) -> void:
	nav.block(p.center, p.radius, solid)
	if not solid:
		for other in pits:
			nav.block(other.center, other.radius, true)


## Jáma nesmí být u věží ani v základně a nesmí nikde úplně zavřít cestu.
func pit_allowed(at: Vector2, r: float) -> bool:
	for team in 2:
		if at.distance_to(Arena.core_point(team)) < Balance.PIT_FROM_CORE or at.distance_to(Arena.spawn_point(team)) < Balance.PIT_FROM_CORE:
			return false
	for u in units:
		if u.is_structure() and u.alive and u.pos.distance_to(at) < r + u.radius + Balance.PIT_FROM_TOWER:
			return false
	for p in pits:
		if p.center.distance_to(at) < p.radius + r + 200.0:
			return false
	return nav.way_around(at, r)


# --- Věčný strom ---

func plant(h: Hero, at: Vector2) -> GuardTree:
	var t := GuardTree.new()
	t.setup(self, h.team, at)
	t.configure(h, h.value("R", "hp"), h.value("R", "damage"))
	add_unit(t)
	nav.block(t.pos, t.radius, true)
	_map_structures()
	for u in units:
		if u != t and u.alive and u.movable():
			u.pos = resolve_position(u.pos, u.radius)
	return t


func uproot(t: GuardTree) -> void:
	nav.block(t.pos, t.radius, false)
	units.erase(t)
	_map_structures()


## Směr k cíli, který obejde stavbu stojící v cestě.
func steer(u: Unit, target: Vector2) -> Vector2:
	var to := target - u.pos
	var dist := to.length()
	var heading := to / maxf(dist, 0.001)
	for s: Unit in standing_near(u.pos):
		if not is_instance_valid(s) or not s.alive or s == u.attack_target:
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
	if s.id == 0:
		s.id = _next_spell
		_next_spell += 1
	spells.append(s)
	if s is Barrier:
		barriers.append(s)
	if hosting:
		outbox.append(["spell", s.id, s.look, s.motion(), s])
	if not headless:
		s.start()


func fire_homing(from: Unit, target: Unit, amount: float) -> void:
	add_spell(HomingShot.new(from, target, amount))


## Základní útok včetně účinků, které spouští.
func strike(source: Unit, victim: Unit, amount: float) -> void:
	show_fx("spark", [victim, source])
	var hero := source as Hero
	if hero == null:
		deal(source, victim, amount)
		return
	var bite := Items.sum(hero.items, "bite")
	if bite > 0.0 and victim is Hero:
		amount += victim.hp * bite
	deal(hero, victim, amount)
	if victim.alive:
		hero.kit.on_hit(victim, amount)


## Zranění. tag: "" základní útok, Q W E R P schopnost, "thorn" vrácené poškození.
func deal(source: Unit, victim: Unit, amount: float, tag := "") -> void:
	if not can_harm(source, victim):
		return
	if by_spell:
		if by_spell.credit:
			source = by_spell.credit
		amount *= by_spell.mult
	var hero := source as Hero
	var target := victim as Hero
	var ability := tag != "" and tag != "thorn"
	amount = boosted(source, victim, amount, tag)
	var crit := false
	if hero and tag != "thorn":
		var k := 1.0 + hero.phase_bonus() + hero.boost("power") + hero.kit.power(tag)
		if ability:
			k += Items.sum(hero.items, "ability")
		if has_aura(hero, "power"):
			k += Items.AURA_POWER
		if target and hero.bet_on == target:
			k += Extras.ALL["sazka"]["bonus"]
		amount *= k
		if tag == "" and not victim.is_structure():
			crit = rng.randf() < Items.sum(hero.items, "crit")
			if crit:
				amount *= Items.CRIT_POWER + Items.sum(hero.items, "crit_power")
				if target:
					amount *= 1.0 - minf(0.5, Items.sum(target.items, "crit_less"))
	if target:
		if ability:
			target.ability_taken += amount
		else:
			target.attack_taken += amount
		if hero:
			amount *= lead(hero, target)
			if tag in Hero.SLOTS:
				target.kit.on_struck(hero, tag, amount)
		amount = _defend(hero, target, amount, ability, tag)
	for s in victim.shields:
		var eaten := minf(s["amount"], amount)
		s["amount"] -= eaten
		amount -= eaten
	if victim.deathless_left > 0.0:
		amount = minf(amount, maxf(0.0, victim.hp - 1.0))
	if target and target.debt_left > 0.0:
		target.debt += amount
		target.debt_to = source
	else:
		victim.hp -= amount
	if not headless:
		victim.flinch(source, amount / victim.max_hp)
		_shake_for(source, victim, amount, tag)
	if target:
		target.hurt_time = time
		target.recall_left = 0.0
	if hero:
		victim.last_hero = hero
		victim.last_hero_time = time
		if target:
			target.hurt_by[hero] = time
			target.fight_time = time
			hero.fight_time = time
			_call_for_help(hero, victim)
		elif victim is Monster:
			hero.last_fight[(victim as Monster).camp["id"]] = time
			(victim as Monster).provoke(hero)
		if tag == "" and hero.red_left > 0.0:
			victim.apply_slow(Balance.RED_SLOW, Balance.RED_SLOW_TIME)
		if hero.alive and tag != "thorn" and not victim.is_structure():
			hero.hp = minf(hero.max_hp, hero.hp + amount * Items.sum(hero.items, "spellsteal" if ability else "lifesteal"))
		hero.kit.on_dealt(victim, amount)
	elif source is GuardTree and target:
		var by := (source as GuardTree).planter
		target.last_hero = by
		target.last_hero_time = time
		target.hurt_by[by] = time
	_show_number(source, victim, amount, tag, crit)
	if victim.hp <= 0.0:
		_kill(source, victim)
	if target and hero and tag == "" and hero.alive:
		var back := Items.sum(target.items, "reflect")
		if back > 0.0:
			var spell := by_spell
			by_spell = null
			deal(target, hero, amount * back, "thorn")
			by_spell = spell


## Přímá ztráta životů, kterou nic nezmírní: splátka dluhu a cena Orsekovy smlouvy.
func collect(victim: Hero, amount: float, to: Unit) -> void:
	if not victim.alive:
		return
	if victim.deathless_left > 0.0:
		amount = minf(amount, maxf(0.0, victim.hp - 1.0))
	victim.hp -= amount
	victim.hurt_time = time
	if victim.hp <= 0.0:
		_kill(to, victim)


## Náskok v úrovních je v souboji hrdinů znát oběma směry.
static func lead(a: Hero, b: Hero) -> float:
	var up := a.level - b.level
	if absi(up) < Balance.LEAD_FROM:
		return 1.0
	return 1.0 + signf(up) * minf(Balance.LEAD_MOST, absi(up) * Balance.LEAD_PER_LEVEL)


## Obrana hrdiny: armor proti útokům, magic resist proti schopnostem, pak jeho vlastní schopnosti.
func _defend(source: Hero, h: Hero, amount: float, ability: bool, tag: String) -> float:
	if tag != "thorn":
		var guard := h.resist() if ability else h.armor()
		if source:
			if ability:
				guard = guard * (1.0 - Items.sum(source.items, "resist_part")) - Items.sum(source.items, "resist_flat")
			else:
				guard *= 1.0 - Items.sum(source.items, "armor_pierce")
		amount *= 100.0 / (100.0 + maxf(0.0, guard))
	for a in heroes:
		if a.team == h.team and a.hero_id == "dexa" and a.kit.covers(h):
			amount *= 1.0 - a.data["P"]["less"]
	amount *= 1.0 - minf(0.8, h.boost("guard"))
	return h.kit.taken(amount, source)


func _show_number(source: Unit, victim: Unit, amount: float, tag: String, crit: bool) -> void:
	if amount < 0.5:
		return
	if hosting and (source is Hero or victim is Hero) and not source is Minion:
		outbox.append(["hit", source.id if source else 0, victim.id, roundi(amount), tag, crit])
	if headless or player == null or not (source == player or (victim == player and not source is Minion)):
		return
	show_number(source, victim, amount, tag, crit)


## Zásah, o kterém poslal zprávu hostitel.
func show_hit(source: Unit, victim: Unit, amount: float, tag: String, crit: bool) -> void:
	if headless:
		return
	victim.flinch(source, amount / victim.max_hp)
	_shake_for(source, victim, amount, tag)
	if source == player or victim == player:
		show_number(source, victim, amount, tag, crit)


func show_number(source: Unit, victim: Unit, amount: float, tag: String, crit: bool) -> void:
	var color := Color(1, 1, 1)
	if tag in Hero.SLOTS and source is Hero:
		color = (source as Hero).kit.color(tag).lightened(0.25)
	elif tag == "D":
		color = Color(1.0, 0.7, 0.35)
	elif tag == "P":
		color = Color(0.86, 0.6, 1.0)
	elif crit:
		color = Color(1.0, 0.75, 0.2)
	if victim == player:
		color = Color(1.0, 0.25, 0.2)
	floating_text.emit(str(roundi(amount)) + ("!" if crit else ""), victim.visual_position() + Vector3(0, victim.height, 0), color, tag != "" or crit)


func _shake_for(source: Unit, victim: Unit, amount: float, tag: String) -> void:
	if player == null or (source != player and victim != player):
		return
	if victim == player:
		if not source is Minion:
			impact.emit(clampf(amount / player.max_hp * 1.1, 0.04, 0.3))
	elif tag in ["Q", "P", "R"] and amount > 25.0:
		impact.emit({"Q": 0.09, "P": 0.11, "R": 0.16}[tag])


func _call_for_help(attacker: Hero, victim: Unit) -> void:
	for u in units:
		if u.team != victim.team or not u.alive:
			continue
		if u is Minion and u.pos.distance_to(attacker.pos) < 500.0:
			(u as Minion).provoke(attacker)
		elif u is Structure and u.kind == Unit.Kind.TOWER and u.in_attack_range(attacker) and u.in_attack_range(victim):
			(u as Structure).focus = attacker


func _kill(source: Unit, victim: Unit) -> void:
	victim.hp = 0.0
	victim.alive = false
	victim.on_death(source)
	var hero := source as Hero
	if hero:
		hero.kit.on_kill(victim)
	if victim.kind != Unit.Kind.HERO:
		by_id.erase(victim.id)
		if hosting:
			outbox.append(["dead", victim.id])
	match victim.kind:
		Unit.Kind.MINION:
			_reward_minion(hero, victim as Minion)
			units.erase(victim)
			dispose(victim)
		Unit.Kind.TREE:
			var t := victim as GuardTree
			if hero:
				give_gold(hero, t.planter.data["R"]["bounty"], t)
			t.planter.kit.on_felled()
			dispose(victim)
		Unit.Kind.MONSTER:
			var m := victim as Monster
			units.erase(victim)
			if hero:
				give_gold(hero, m.gold, m)
				_share_xp(hero.team, m.pos, m.xp)
			jungle.on_kill(m, hero)
			dispose(victim)
		Unit.Kind.TOWER:
			for h in heroes:
				if h.team != victim.team:
					give_gold(h, Balance.TOWER_GOLD, victim)
					h.gain_xp(Balance.TOWER_XP)
			units.erase(victim)
			fall(victim as Structure)
			var where: String = {"top": "na horní linii", "mid": "na střední linii", "bot": "na dolní linii", "base": "u jádra"}[(victim as Structure).lane]
			for team in 2:
				announce("Padla %s věž %s" % ["naše" if team == victim.team else "soupeřova", where], team_color(1 - victim.team), team)
		Unit.Kind.CORE:
			units.erase(victim)
			fall(victim as Structure)
			if hosting:
				outbox.append(["over", 1 - victim.team])
			finish(1 - victim.team)
		Unit.Kind.HERO:
			_reward_hero_kill(hero, victim as Hero)


## Zbořená stavba přestane překážet a rozpadne se.
func fall(s: Structure) -> void:
	nav.block(s.pos, s.radius, false)
	_map_structures()
	fx.collapse(s)
	if player and s.pos.distance_to(player.pos) < 2500.0:
		impact.emit(0.45)


func finish(who: int) -> void:
	running = false
	winner = who
	match_over.emit(winner)


func team_color(team: int) -> Color:
	return Color(0.55, 0.85, 1.0) if team == BLUE else Color(1.0, 0.5, 0.45)


func _reward_minion(killer: Hero, m: Minion) -> void:
	_drop_coin(killer, m)
	# Zlato jen za last hit.
	if killer:
		killer.minion_kills += 1
		give_gold(killer, m.gold, m)
	_share_xp(1 - m.team, m.pos, m.xp)


## Mince pro supporta: z každého druhého miniona poblíž, kterého nedobil on sám.
func collector(team: int) -> Hero:
	var best: Hero = null
	for h in heroes:
		if h.team == team and Items.sum(h.items, "coins") > 0.0 and (best == null or h.role == "Support"):
			best = h
	return best


func _drop_coin(killer: Hero, m: Minion) -> void:
	var c := collector(1 - m.team)
	if c == null or c == killer or not c.alive or c.pos.distance_to(m.pos) > Balance.COIN_RADIUS:
		return
	c.coin_count += 1
	if c.coin_count % Balance.COIN_EVERY != 0:
		return
	var coin := Trap.new(c, m.pos, 60.0, Balance.COIN_TIME, {"kind": "coin", "team": c.team}, func(u: Unit) -> bool:
		if u != c:
			return false
		give_gold(c, Balance.COIN_GOLD, c)
		return true)
	coin.arm = 0.25
	add_spell(coin)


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
	show_fx("hero_death", [victim])
	for h in heroes:
		if h.bet_on == victim:
			h.win_bet()
	var bounty := _bounty(victim)
	if killer:
		show_fx("kill_line", [killer])
		killer.forgive()
		killer.kills += 1
		killer.spree += 1
		if killer.alive and killer.level - victim.level >= Balance.LEAD_FROM:
			killer.kit.heal(killer, killer.max_hp * Balance.LEAD_KILL_HEAL)
		killer.gain_xp(Balance.HERO_KILL_XP + Balance.HERO_KILL_XP_PER_LEVEL * victim.level)
	_reward_assists(killer, victim)
	victim.hurt_by.clear()
	for team in 2:
		announce("Spojenec padl" if victim.team == team else "Soupeř padl", team_color(1 - victim.team), team)
	if killer:
		give_gold(killer, Balance.HERO_KILL_GOLD + bounty + _kill_bonus(killer), victim)


func _bounty(victim: Hero) -> float:
	return minf(Balance.SPREE_MOST, maxf(0.0, victim.last_spree - Balance.SPREE_FROM + 1) * Balance.SPREE_GOLD)


## Asistenci má, kdo v posledních 10 s soupeře zranil, nebo pomohl tomu, kdo ho zabil.
func _reward_assists(killer: Hero, victim: Hero) -> void:
	var helpers: Array[Hero] = []
	for h in heroes:
		if h == killer or h.team == victim.team:
			continue
		var hurt: float = victim.hurt_by.get(h, -INF)
		var helped: float = killer.helped_by.get(h, -INF) if killer else -INF
		if time - maxf(hurt, helped) <= Balance.KILL_CREDIT_TIME:
			helpers.append(h)
	for h in helpers:
		h.assists += 1
		h.forgive()
		give_gold(h, Balance.ASSIST_GOLD / helpers.size(), victim)


## Bonus za first blood a za sérii zabití rychle po sobě.
func _kill_bonus(killer: Hero) -> float:
	var bonus := 0.0
	if not first_blood_taken:
		first_blood_taken = true
		bonus += Balance.FIRST_BLOOD_GOLD
		announce("First blood", team_color(killer.team))
	var limit := Balance.PENTA_TIME if killer.streak == 4 else Balance.STREAK_TIME
	killer.streak = killer.streak + 1 if time - killer.last_kill_time <= limit else 1
	killer.last_kill_time = time
	if killer.streak > 1:
		bonus += Balance.STREAK_GOLD[killer.streak - 1]
		announce(["Double kill", "Triple kill", "Quadra kill", "Penta kill"][killer.streak - 2], team_color(killer.team))
	if killer.streak == 5:
		killer.streak = 0
	return bonus


func give_gold(h: Hero, amount: float, from: Unit) -> void:
	h.gold += amount
	if hosting:
		outbox.append(["gold", h.id, from.id, roundi(amount)])
	if h == player and not headless:
		show_gold(amount, from)


func show_gold(amount: float, from: Unit) -> void:
	floating_text.emit("+%d zlata" % roundi(amount), from.visual_position() + Vector3(0, from.height * 0.6, 0), Color(1.0, 0.82, 0.3), true)


func on_level_up(h: Hero) -> void:
	show_fx("level_up", [h])


func on_respawn(h: Hero) -> void:
	show_fx("arrive", [h.pos])


func dispose(u: Unit) -> void:
	if headless or not u.visible:
		u.queue_free()
	else:
		fx.minion_death(u)
