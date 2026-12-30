class_name Hero
extends Unit
## Hrdina: rozkazy, úrovně, předměty, návrat, obnova a oživení. Co umí jeho schopnosti, řeší Kit.

const SLOTS := ["Q", "W", "E", "R"]
const ROLES := ["Toplaner", "Jungler", "Midlaner", "AD carry", "Support"]
const ITEM_SLOTS := Items.SLOTS

var hero_id := ""
var data: Dictionary
var kit: Kit
var pose: HeroPose
var hero_name := ""
var player_name := ""                ## jméno člověka, u počítače prázdné
var role := "Midlaner"
var items: Array[String] = []
var seen_items: Array[String] = []   ## co měl, když ho soupeři naposledy viděli
var potions := 0
var potion_left := 0.0
var ward_cd := 0.0                   ## Štít prázdnoty
var ward_block := {}                 ## kterou schopnost štít právě ruší
var recall_left := 0.0
var level := 1
var xp := 0.0
var points := 1
var ranks := {"Q": 0, "W": 0, "E": 0, "R": 0}
var cooldowns := {"Q": 0.0, "W": 0.0, "E": 0.0, "R": 0.0}
var cooldown_max := {"Q": 1.0, "W": 1.0, "E": 1.0, "R": 1.0}
var extras: Array[String] = ["skok", "sazka"]   ## doplňkové schopnosti na D a F
var extra_cd: Array[float] = [0.0, 0.0]
var trail: Array[Vector2] = []                ## kde byl v posledních 3 s, po desetinách
var _trail_wait := 0.0
var gold := 0.0
var minion_kills := 0
var kills := 0
var deaths := 0
var assists := 0
var streak := 0                ## zabití rychle po sobě
var spree := 0                 ## zabití bez smrti
var last_spree := 0            ## kolik jich měl, než padl
var last_kill_time := -1000.0
var respawn_left := 0.0
var blue_left := 0.0           ## posílení z velkých táborů
var red_left := 0.0
var hurt_by := {}              ## kdo ho nedávno zranil, kvůli asistencím
var helped_by := {}            ## kdo mu nedávno pomohl štítem nebo léčením
var last_fight := {}           ## kdy naposledy zranil který tábor
var fight_time := -100.0       ## kdy naposledy dal nebo dostal ránu od hrdiny
var hurt_time := -100.0        ## kdy naposledy dostal jakoukoli ránu
var coin_count := 0
var attack_taken := 0.0         ## kolik ho zranily útoky a kolik schopnosti, kvůli volbě obrany
var ability_taken := 0.0
var debt := 0.0                      ## Dluh: kolik ještě zbývá zaplatit
var debt_left := 0.0                 ## jak dlouho se dluží, pak se splácí
var debt_to: Unit                    ## kdo zranil naposledy, tomu patří zabití
var _debt_rate := 0.0
var bet_on: Hero                     ## Sázka: komu dává víc
var bet_left := 0.0
var offer := {}                      ## Orsekova smlouva: from, gold, price, left
var loan := 0.0                      ## Půjčka: kolik vyléčí štít, který vydržel

# Jen online, u připojeného hráče: hotové hodnoty od hostitele.
var swings := 0                      ## kolikrát zaútočil, kvůli pohybu ruky
var net_speed := 300.0
var net_rate := 0.0
var net_armor := 0.0
var net_resist := 0.0
var net_again := 0                   ## které schopnosti jdou stisknout podruhé
var net_passive := ""

var has_dest := false
var dest := Vector2.ZERO
var cast_left := 0.0
var cast_slot := ""
var cast_point := Vector2.ZERO
var cast_to := Vector2.INF             ## druhý bod u schopností, které se kladou tažením
var queued_to := Vector2.INF
var queued_slot := ""
var queued_point := Vector2.ZERO


func configure(new_id: String) -> void:
	hero_id = new_id
	data = HeroData.of(new_id)
	kind = Kind.HERO
	hero_name = data["name"]
	radius = data["radius"]
	height = data["height"]
	attack_windup = data["windup"]
	attack_period = data["period"]
	projectile_speed = data["shot"]
	kit = Kit.create(self)
	gold = Balance.START_GOLD
	refresh_stats()
	hp = max_hp


# --- Hodnoty ---

## Přepočítá hodnoty po nové úrovni nebo koupi. Přibylé životy se rovnou doplní.
func refresh_stats() -> void:
	if game.remote:
		return
	var before := max_hp
	var up := level - 1
	max_hp = data["hp"] + data["hp_level"] * up + Items.sum(items, "hp")
	hp = clampf(hp + maxf(0.0, max_hp - before), 0.0, max_hp)
	damage = data["attack"] + data["attack_level"] * up + Items.sum(items, "attack")
	base_speed = data["speed"] + Items.sum(items, "speed")
	attack_range = data["range"]


func skill(slot: String) -> Dictionary:
	return kit.skill(slot)


## Číslo schopnosti na současném stupni, před naučením na prvním.
func value(slot: String, key: String) -> float:
	return HeroData.value(skill(slot), key, slot, maxi(1, ranks.get(slot, 1)))


func passive_value() -> float:
	return data["P"]["base"] + data["P"]["level"] * (level - 1)


func speed() -> float:
	if game.remote:
		return net_speed
	var k := 1.0 + boost("speed") + Items.sum(items, "move") + kit.speed_bonus()
	if game.has_aura(self, "guard"):
		k += Items.AURA_MOVE
	return base_speed * k * (1.0 - (slow_amount if slow_left > 0.0 else 0.0)) * (1.0 - game.drag_on(self))


func attack_rate() -> float:
	if game.remote:
		return net_rate
	return super() + Items.sum(items, "rate") + kit.rate_bonus()


func in_attack_range(other: Unit) -> bool:
	return edge_distance(other) <= attack_range + kit.range_bonus()


## Jde schopnost stisknout podruhé, i když se obnovuje?
func recast(slot: String) -> bool:
	return net_again & (1 << SLOTS.find(slot)) != 0 if game.remote else kit.recast(slot)


func passive_text() -> String:
	return net_passive if game.remote else kit.passive_text()


func reach() -> float:
	return attack_range + kit.range_bonus()


func armor() -> float:
	if game.remote:
		return net_armor
	return Items.sum(items, "armor") + (Items.AURA_GUARD if game.has_aura(self, "guard") else 0.0)


func resist() -> float:
	if game.remote:
		return net_resist
	return Items.sum(items, "resist") + (Items.AURA_GUARD if game.has_aura(self, "guard") else 0.0)


func attack_damage(_target: Unit) -> float:
	return damage + kit.damage_bonus()


func in_combat(seconds := 5.0) -> bool:
	return game.time - maxf(fight_time, hurt_time) < seconds


func at_spawn() -> bool:
	return pos.distance_to(Arena.spawn_point(team)) < Balance.SHOP_RADIUS


var auto_attack := true          ## po útoku pokračovat dál; hráč to vypíná v nabídce

# --- Rozkazy ---

func order_move(p: Vector2) -> void:
	recall_left = 0.0
	attack_target = null
	if not kit.fires_on_move():
		cancel_windup()
	dest = game.resolve_position(p, radius)
	has_dest = true
	_tell("move", [p])


func order_attack(u: Unit) -> void:
	recall_left = 0.0
	if attack_target == u:
		_tell("attack", _attack_args(u))
		return
	if windup_target != u:
		cancel_windup()
	attack_target = u
	has_dest = false
	_tell("attack", _attack_args(u))


func _attack_args(u: Unit) -> Array:
	return [u.id] if auto_attack else [u.id, "once"]


func order_stop() -> void:
	recall_left = 0.0
	attack_target = null
	has_dest = false
	cancel_windup()
	_tell("stop", [])


## Připojený hráč o sobě nerozhoduje, rozkaz pošle hostiteli zápasu.
func _tell(what: String, args: Array) -> void:
	if game.remote:
		game.guest.order(what, args)


## Druhý bod mají jen schopnosti kladené tažením: stisk je první místo, puštění druhé.
func order_cast(slot: String, p: Vector2, to := Vector2.INF) -> bool:
	if not can_cast(slot) or not kit.has_target(slot, p):
		return false
	if game.remote:
		_tell("cast", [slot, p, to] if to.is_finite() else [slot, p])
		return true
	recall_left = 0.0
	if cast_left > 0.0 or untargetable or dash_left > 0.0 or stun_left > 0.0:
		queued_slot = slot
		queued_point = p
		queued_to = to
		return true
	_begin_cast(slot, p, to)
	return true


## Doplňková schopnost na D (0) nebo F (1).
func order_extra(i: int, p: Vector2, to := Vector2.INF) -> bool:
	if not alive or extra_cd[i] > 0.0 or untargetable or stun_left > 0.0 or fear_left > 0.0:
		return false
	if game.remote:
		_tell("extra", [i, p, to] if to.is_finite() else [i, p])
		return not Extras.ALL[extras[i]].has("one") or Extras.target(extras[i], self, p) != null
	if not Extras.use(extras[i], self, p, to):
		return false
	recall_left = 0.0
	extra_cd[i] = Extras.ALL[extras[i]]["cooldown"]
	return true


## Odpověď na Orsekovu smlouvu.
func order_answer(pay_gold: bool) -> void:
	if offer.is_empty() or not alive:
		return
	_tell("answer", [1 if pay_gold else 0])
	if not game.remote:
		_settle(pay_gold)


func _settle(pay_gold: bool) -> void:
	var o := offer
	offer = {}
	var from: Hero = o["from"]
	if pay_gold and gold >= o["gold"]:
		gold -= o["gold"]
		game.give_gold(from, o["gold"], self)
		game.show_fx("contract_paid", [self, from, true])
	else:
		game.show_fx("contract_paid", [self, from, false])
		from.kit.mark_fight(self)
		game.collect(self, o["price"], from)


## Sázka vyšla, spell je hned zpátky.
func win_bet() -> void:
	bet_on = null
	var i := extras.find("sazka")
	if i >= 0:
		extra_cd[i] = 0.0


## Zabití nebo asistence odpustí polovinu dluhu.
func forgive() -> void:
	debt *= 0.5
	_debt_rate *= 0.5


func _tick_deals(delta: float) -> void:
	if bet_on:
		bet_left -= delta
		if bet_left <= 0.0:
			bet_on = null
			var i := extras.find("sazka")
			if i >= 0:
				extra_cd[i] += Extras.ALL["sazka"]["lost"]
	if not alive:
		return
	if not offer.is_empty():
		offer["left"] -= delta
		if offer["left"] <= 0.0:
			_settle(false)
	if debt_left > 0.0:
		debt_left -= delta
		if debt_left <= 0.0:
			debt_left = 0.0
			_debt_rate = debt / Extras.ALL["dluh"]["pay"]
	elif debt > 0.0:
		var part := minf(debt, _debt_rate * delta)
		debt -= part
		if debt < 0.01:
			debt = 0.0
		game.collect(self, part, debt_to if is_instance_valid(debt_to) else null)


func order_recall() -> void:
	if not alive or untargetable or recall_left > 0.0 or stun_left > 0.0:
		return
	if game.remote:
		_tell("recall", [])
		return
	order_stop()
	recall_left = Balance.RECALL_TIME


func can_cast(slot: String) -> bool:
	return alive and ranks[slot] > 0 and (cooldowns[slot] <= 0.0 or recast(slot))


func _begin_cast(slot: String, p: Vector2, to := Vector2.INF) -> void:
	cancel_windup()
	cast_slot = slot
	cast_point = p
	cast_to = to
	cast_left = skill(slot).get("cast", 0.0)
	if p.distance_to(pos) > 1.0 and skill(slot)["aim"] != "self":
		face(p)
	if cast_left <= 0.0:
		_finish_cast()


func _finish_cast() -> void:
	var slot := cast_slot
	cast_slot = ""
	cast_left = 0.0
	if kit.use(slot, cast_point):
		game.show_fx("cast_line", [self, slot])
		start_cooldown(slot)


func start_cooldown(slot: String) -> void:
	cooldown_max[slot] = value(slot, "cooldown")
	cooldowns[slot] = cooldown_max[slot]


# --- Obchod ---

## Přání hráče. Online o nich rozhoduje hostitel zápasu, proto jdou přes order.
## Připojený hráč vidí výsledek hned, za okamžik ho potvrdí nebo opraví zpráva od hostitele.
func order_buy(id_: String) -> bool:
	_tell("buy", [id_])
	return buy(id_)


func order_sell(place: int) -> bool:
	_tell("sell", [place])
	return sell(place)


func can_shop() -> bool:
	return not alive or at_spawn()


func buy(id_: String) -> bool:
	if not can_shop() or not Items.ALL.has(id_) or Items.problem(id_, items, potions, gold) != "":
		return false
	var d: Dictionary = Items.ALL[id_]
	gold -= Items.cost(id_, items)
	if id_ == "lektvar":
		potions += 1
		if "lektvar" not in items:
			items.append(id_)
	else:
		var at := items.find(d.get("from", ""))
		if at >= 0:
			items[at] = id_
		else:
			items.append(id_)
	refresh_stats()
	return true


func sell(place: int) -> bool:
	if not can_shop() or place < 0 or place >= items.size():
		return false
	var id_ := items[place]
	gold += floorf(Items.ALL[id_]["price"] * Items.SELL)
	if id_ == "lektvar" and potions > 1:
		potions -= 1
	else:
		if id_ == "lektvar":
			potions = 0
		items.remove_at(place)
	refresh_stats()
	return true


func use_item(place: int) -> bool:
	if not alive or place < 0 or place >= items.size() or items[place] != "lektvar" or potion_left > 0.0 or hp >= max_hp:
		return false
	if game.remote:
		_tell("use", [place])
		return true
	potions -= 1
	potion_left = Items.POTION_TIME
	if potions <= 0:
		items.remove_at(place)
	return true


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
	_tell("rank", [slot])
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
		refresh_stats()
		game.on_level_up(self)
	if level >= Balance.MAX_LEVEL:
		xp = 0.0


## Bonus k poškození ve fázi zápasu, ve které je hrdina silný.
func phase_bonus() -> float:
	var p: Array = HeroData.PHASES[data["phase"]]
	return p[2] if level >= p[0] and level <= p[1] else 0.0


# --- Průběh ---

func tick(delta: float) -> void:
	if not alive:
		respawn_left -= delta
		if respawn_left <= 0.0:
			_respawn()
	blue_left = maxf(0.0, blue_left - delta)
	red_left = maxf(0.0, red_left - delta)
	ward_cd = maxf(0.0, ward_cd - delta)
	var haste := 1.0 + (Balance.BLUE_COOLDOWN if blue_left > 0.0 else 0.0) + Items.sum(items, "haste")
	for s: String in SLOTS:
		cooldowns[s] = maxf(0.0, cooldowns[s] - delta * haste)
	for i in 2:
		extra_cd[i] = maxf(0.0, extra_cd[i] - delta)
	_tick_deals(delta)
	if game.time >= Balance.INCOME_START:
		gold += Balance.INCOME * delta
	if not alive:
		return
	if seen_items != items and seen[1 - team]:
		seen_items = items.duplicate()
	super(delta)
	if not alive:
		return
	kit.tick(delta)
	_trail_wait -= delta
	if _trail_wait <= 0.0:
		_trail_wait += 0.1
		trail.append(pos)
		if trail.size() > 30:
			trail.pop_front()
	_heal_over_time(delta)
	if controlled(delta):
		if stun_left > 0.0 or fear_left > 0.0:
			recall_left = 0.0
			if cast_left > 0.0:
				# Přerušená schopnost se neztratí, jen se musí seslat znovu.
				cast_left = 0.0
				cast_slot = ""
		return
	if untargetable:
		return
	if recall_left > 0.0:
		recall_left -= delta
		if recall_left <= 0.0:
			game.show_fx("shadow_burst", [pos])
			pos = Arena.spawn_point(team)
			prev_pos = pos
			game.show_fx("arrive", [pos])
		return
	if cast_left > 0.0:
		cast_left -= delta
		if cast_left <= 0.0:
			_finish_cast()
		return
	if queued_slot != "":
		var q := queued_slot
		queued_slot = ""
		if can_cast(q) and kit.has_target(q, queued_point):
			_begin_cast(q, queued_point, queued_to)
			return
	_follow_orders(delta)


func _heal_over_time(delta: float) -> void:
	var heal: float = data["regen"] + data["regen_level"] * (level - 1) + boost("regen")
	if at_spawn():
		heal += max_hp * Balance.BASE_HEAL
	if potion_left > 0.0:
		potion_left -= delta
		heal += Items.POTION_HEAL / Items.POTION_TIME
	if not in_combat():
		heal += max_hp * Items.sum(items, "rest_heal")
	hp = minf(max_hp, hp + heal * delta)


func _follow_orders(delta: float) -> void:
	if attack_target != null and not (is_instance_valid(attack_target) and game.can_harm(self, attack_target) and game.sees(team, attack_target)):
		attack_target = null
	var running := kit.fires_on_move()
	if attack_target != null:
		if windup_left > 0.0:
			return
		if in_attack_range(attack_target):
			if kit.may_attack():
				try_attack(attack_target)
		else:
			walk_to(attack_target.pos, delta)
	elif has_dest:
		if running and auto_attack and windup_left <= 0.0 and attack_cd <= 0.0 and kit.may_attack():
			var near := kit.nearest_foe(reach() + radius)
			if near:
				try_attack(near)
		if walk_to(dest, delta):
			has_dest = false


func _release_attack(target: Unit) -> void:
	stealth_left = 0.0
	kit.attack(target, attack_damage(target))
	swings += 1
	if not auto_attack and target == attack_target:
		attack_target = null                 # jedno kliknutí, jeden útok
	if pose:
		pose.kick()


func on_shield_end(s: Dictionary) -> void:
	if s["tag"] == "loan" and s["amount"] > 0.0:
		kit.heal(self, loan)


func on_death(_killer: Unit) -> void:
	deaths += 1
	trail.clear()
	last_spree = spree
	spree = 0
	blue_left = 0.0
	red_left = 0.0
	respawn_left = Balance.RESPAWN_BASE + Balance.RESPAWN_PER_LEVEL * level
	order_stop()
	cast_left = 0.0
	cast_slot = ""
	queued_slot = ""
	potion_left = 0.0
	untargetable = false
	debt = 0.0
	debt_left = 0.0
	offer = {}
	clear_effects()
	kit.reset()


func _respawn() -> void:
	alive = true
	hp = max_hp
	clear_effects()
	pos = Arena.spawn_point(team)
	prev_pos = pos
	facing = Arena.forward(team)
	game.on_respawn(self)


func animate(delta: float) -> void:
	if pose:
		pose.animate(delta)
