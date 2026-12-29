class_name NetPack
extends RefCounted
## Převod stavu zápasu na malé zprávy. Hrdinové, ostatní jednotky a stavby mají pevný úsporný tvar,
## protože se posílají mnohokrát za sekundu.

enum Kind { HEROES = 1, UNITS, STRUCTURES, TABLE, MINE }

const FLAGS := ["untargetable", "stun_left", "air_left", "root_left", "fear_left", "mummy_left", "stealth_left",
	"deathless_left", "mark_left", "slow_left", "dash_left", "blue_left", "red_left", "duel_left"]
const MINIONS := ["melee", "caster", "siege"]
const MONSTERS := ["small", "blue", "red", "wanderer", "lekron"]
const CHUNK := 64                ## kolik jednotek se vejde do jedné zprávy, která projde i přes Epic


static func start(kind: Kind, time: float) -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.put_u8(kind)
	b.put_float(time)
	return b


static func put_place(b: StreamPeerBuffer, u: Unit) -> void:
	b.put_16(roundi(u.pos.x))
	b.put_16(roundi(u.pos.y))
	b.put_u8(posmod(roundi(u.facing.angle() / TAU * 256.0), 256))


static func get_place(b: StreamPeerBuffer) -> Array:
	var p := Vector2(b.get_16(), b.get_16())
	return [p, Vector2.from_angle(b.get_u8() / 256.0 * TAU)]


static func small(v: float) -> int:
	return clampi(ceili(v), 0, 65535)


static func hundredths(v: float) -> int:
	return clampi(ceili(v * 100.0), 0, 255)


# --- Hrdinové ---

static func heroes(g: Game, team: int) -> PackedByteArray:
	var b := start(Kind.HEROES, g.time)
	for i in g.heroes.size():
		var h := g.heroes[i]
		if h.team != team and not h.seen[team]:
			continue
		b.put_u8(i)
		put_place(b, h)
		b.put_u16(small(h.hp))
		b.put_u16(small(h.max_hp))
		b.put_u16(small(h.shield()))
		b.put_u8(h.level)
		var flags := 0
		for k in FLAGS.size():
			if h.get(FLAGS[k]):
				flags |= 1 << k
		if h.alive:
			flags |= 1 << 20
		if h.boost("storm") > 0.0:
			flags |= 1 << 21
		if h.shields.all(func(s: Dictionary) -> bool: return s["tag"] == "P"):
			flags |= 1 << 22
		b.put_u32(flags)
		b.put_u8(h.kit.state)
		b.put_u8(hundredths(h.windup_left))
		b.put_u8(Hero.SLOTS.find(h.cast_slot) + 1 if h.cast_left > 0.0 else 0)
		b.put_u8(hundredths(h.recall_left * 0.1))
		b.put_u8(h.swings % 256)
		b.put_u16(small(h.speed()))
		b.put_u8(clampi(roundi(h.attack_rate() * 50.0), 0, 255))
	return b.data_array


static func read_heroes(b: StreamPeerBuffer, g: Game, time: float, me: int) -> void:
	while b.get_available_bytes() > 0:
		var h := g.heroes[b.get_u8()]
		var place := get_place(b)
		var hp := float(b.get_u16())
		h.max_hp = b.get_u16()
		var guard := b.get_u16()
		h.level = b.get_u8()
		var flags := b.get_u32()
		for k in FLAGS.size():
			var on := flags & (1 << k) != 0
			if FLAGS[k] == "untargetable":
				h.untargetable = on
			else:
				# Zbytky časů počítá hostitel, tady stačí vědět, že účinek trvá.
				h.set(FLAGS[k], 0.3 if on else 0.0)
		h.duel = h if h.duel_left > 0.0 else null
		h.shields.clear()
		if guard > 0:
			h.shields.append({"amount": float(guard), "left": 1.0, "tag": "P" if flags & (1 << 22) else ""})
		h.boosts.clear()
		if flags & (1 << 21):
			h.boosts.append({"tag": "R", "stat": "storm", "value": 1.0, "left": 1.0})
		h.kit.state = b.get_u8()
		h.windup_left = b.get_u8() * 0.01
		var slot := b.get_u8()
		h.cast_slot = Hero.SLOTS[slot - 1] if slot else ""
		h.cast_left = 0.1 if slot else 0.0
		h.recall_left = b.get_u8() * 0.1
		var swings := b.get_u8()
		if swings != h.swings and h.pose and h.net_seen > time - 1.0:
			h.pose.kick()
		h.swings = swings
		h.net_speed = b.get_u16()
		h.net_rate = b.get_u8() / 50.0
		var alive := flags & (1 << 20) != 0
		if alive != h.alive:
			h.alive = alive
			h.net_places.clear()
		_take(g, h, time, place, hp, me)


# --- Miniony a příšery ---

static func units(g: Game, team: int) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	var b: StreamPeerBuffer
	var n := 0
	for u in g.units:
		if not (u is Minion or u is Monster or u is GuardTree) or not u.seen[team]:
			continue
		if n % CHUNK == 0:
			b = start(Kind.UNITS, g.time)
		b.put_u16(u.id)
		var flags := 0
		if u is Minion:
			var m := u as Minion
			b.put_u8(MINIONS.find(m.type) + 3 * Arena.LANES.find(m.lane) + 9 * m.team)
		elif u is GuardTree:
			b.put_u8(200 + g.heroes.find((u as GuardTree).planter))
		else:
			b.put_u8(100 + (u as Monster).camp["id"])
			flags = 8 if (u as Monster).awake else 0
		put_place(b, u)
		b.put_u16(small(u.hp))
		b.put_u16(small(u.max_hp))
		flags |= (1 if u.stun_left > 0.0 else 0) | (2 if u.air_left > 0.0 else 0) | (4 if u.mark_left > 0.0 else 0)
		b.put_u8(flags)
		b.put_u8(hundredths(u.windup_left))
		n += 1
		if n % CHUNK == 0:
			out.append(b.data_array)
	if n % CHUNK != 0:
		out.append(b.data_array)
	return out


static func read_units(b: StreamPeerBuffer, g: Game, time: float, me: int, gone: Dictionary) -> void:
	while b.get_available_bytes() > 0:
		var id := b.get_u16()
		var what := b.get_u8()
		var place := get_place(b)
		var hp := float(b.get_u16())
		var most := float(b.get_u16())
		var flags := b.get_u8()
		var wind := b.get_u8() * 0.01
		if gone.has(id):
			continue
		var u: Unit = g.by_id.get(id)
		if u == null:
			u = _create(g, id, what, place[0])
		u.max_hp = most
		u.stun_left = 0.3 if flags & 1 else 0.0
		u.air_left = 0.3 if flags & 2 else 0.0
		u.mark_left = 0.3 if flags & 4 else 0.0
		u.windup_left = wind
		if u is Monster:
			(u as Monster).awake = flags & 8 != 0
			u.invulnerable = not (u as Monster).awake
		_take(g, u, time, place, hp, me)


static func _create(g: Game, id: int, what: int, at: Vector2) -> Unit:
	var out: Unit
	if what < 100:
		var m := Minion.new()
		m.setup(g, what / 9, at)
		m.lane = Arena.LANES[(what % 9) / 3]
		m.configure(MINIONS[what % 3], 0, 0.0)
		out = m
	elif what >= 200:
		var t := GuardTree.new()
		var h := g.heroes[what - 200]
		t.setup(g, h.team, at)
		t.configure(h, 1.0, 0.0)
		out = t
	else:
		var camp: Dictionary = g.jungle.camps[what - 100]
		var m := Monster.new()
		m.setup(g, Game.NEUTRAL, at)
		m.configure(camp["type"], at, 0.0)
		m.camp = camp
		camp["monsters"].append(m)
		out = m
	out.id = id
	g.add_unit(out)
	return out


## Nová poloha se zařadí do fronty, hra ji ukáže s malým zpožděním a mezi polohami plynule přechází.
static func _take(g: Game, u: Unit, time: float, place: Array, hp: float, me: int) -> void:
	if hp < u.hp - 1.0 and u.alive and not g.headless:
		u.flinch(null, (u.hp - hp) / u.max_hp)
	u.hp = hp
	if not u.net_places.is_empty() and time - u.net_places.back()[0] > 0.6:
		u.net_places.clear()
	if u.net_places.is_empty():
		u.pos = place[0]
		u.prev_pos = place[0]
		u.facing = place[1]
	if u.net_places.is_empty() or time > u.net_places.back()[0]:
		u.net_places.append([time, place[0], place[1]])
	if u.net_places.size() > 8:
		u.net_places.pop_front()
	u.net_seen = maxf(u.net_seen, time)
	u.seen[me] = true


# --- Stavby ---

static func structures(g: Game) -> PackedByteArray:
	var b := start(Kind.STRUCTURES, g.time)
	for s in g.structures:
		b.put_u16(small(s.hp) if s.alive else 0)
		b.put_u8(hundredths(s.windup_left))
	return b.data_array


static func read_structures(b: StreamPeerBuffer, g: Game) -> void:
	for s in g.structures:
		var hp := float(b.get_u16())
		s.windup_left = b.get_u8() * 0.01
		if s.alive and hp > 0.0:
			if hp < s.hp - 1.0 and not g.headless:
				s.flinch(null, 0.0)
			s.hp = hp


# --- Tabulka: skóre, předměty, řeka a Lekron ---

static func table(g: Game, team: int) -> PackedByteArray:
	var rows := []
	for h in g.heroes:
		var ours := h.team == team
		rows.append([h.level, h.kills, h.deaths, h.assists, h.minion_kills, h.alive, snappedf(maxf(0.0, h.respawn_left), 0.1),
			_short(h.items if ours else h.seen_items)])
	var j := g.jungle
	var shown := []
	for r in g.reveals:
		if r["team"] == team:
			shown.append([r["pos"], r["radius"], r["until"]])
	var b := start(Kind.TABLE, g.time)
	b.put_data(var_to_bytes([rows, j.vent, j.vent_holder, j.vent_count, j.vent_next, j.vent_progress, g.vent_power, g.forge_left,
		j.lekron_camp["next"], shown]))
	return b.data_array


static func _short(items: Array[String]) -> PackedByteArray:
	var out := PackedByteArray()
	for id: String in items:
		out.append(Items.ALL.keys().find(id))
	return out


static func _long(items: PackedByteArray) -> Array[String]:
	var out: Array[String] = []
	for i in items:
		out.append(Items.ALL.keys()[i])
	return out


static func read_table(b: StreamPeerBuffer, g: Game, me: int) -> void:
	var d: Array = bytes_to_var(b.get_data(b.get_available_bytes())[1])
	for i in g.heroes.size():
		var h := g.heroes[i]
		var row: Array = d[0][i]
		h.level = row[0]
		h.kills = row[1]
		h.deaths = row[2]
		h.assists = row[3]
		h.minion_kills = row[4]
		h.alive = row[5]
		h.respawn_left = row[6]
		if h.team == me:
			h.items = _long(row[7])
		else:
			h.seen_items = _long(row[7])
	var j := g.jungle
	j.vent = d[1]
	j.vent_holder = d[2]
	j.vent_count = d[3]
	j.vent_next = d[4]
	j.vent_progress = d[5]
	g.vent_power = d[6]
	g.forge_left = d[7]
	j.lekron_camp["next"] = d[8]
	g.reveals.clear()
	for r: Array in d[9]:
		g.reveals.append({"team": me, "pos": r[0], "radius": r[1], "until": r[2]})


# --- Co vidí jen hráč sám ---

static func mine(g: Game, h: Hero) -> PackedByteArray:
	var b := start(Kind.MINE, g.time)
	b.put_float(h.gold)
	b.put_float(h.xp)
	b.put_u8(h.points)
	var again := 0
	for i in 4:
		var s: String = Hero.SLOTS[i]
		b.put_u8(h.ranks[s])
		b.put_float(h.cooldowns[s])
		b.put_float(h.cooldown_max[s])
		if h.kit.recast(s):
			again |= 1 << i
	b.put_u8(again)
	for i in 2:
		b.put_float(h.extra_cd[i])
	b.put_u8(h.potions)
	for v: float in [h.potion_left, h.blue_left, h.red_left, h.recall_left, h.damage + h.kit.damage_bonus(), h.armor(), h.resist(), h.reach()]:
		b.put_float(v)
	b.put_data(var_to_bytes([_short(h.items), h.kit.passive_text(), h.debt,
		[h.offer["from"].id, h.offer["gold"], h.offer["price"], h.offer["left"]] if not h.offer.is_empty() else []]))
	return b.data_array


static func read_mine(b: StreamPeerBuffer, h: Hero) -> void:
	h.gold = b.get_float()
	h.xp = b.get_float()
	h.points = b.get_u8()
	for s: String in Hero.SLOTS:
		h.ranks[s] = b.get_u8()
		h.cooldowns[s] = b.get_float()
		h.cooldown_max[s] = b.get_float()
	h.net_again = b.get_u8()
	for i in 2:
		h.extra_cd[i] = b.get_float()
	h.potions = b.get_u8()
	h.potion_left = b.get_float()
	h.blue_left = b.get_float()
	h.red_left = b.get_float()
	h.recall_left = b.get_float()
	h.damage = b.get_float()
	h.net_armor = b.get_float()
	h.net_resist = b.get_float()
	h.attack_range = b.get_float()
	var rest: Array = bytes_to_var(b.get_data(b.get_available_bytes())[1])
	h.items = _long(rest[0])
	h.net_passive = rest[1]
	h.debt = rest[2]
	var o: Array = rest[3]
	h.offer = {} if o.is_empty() else {"from": h.game.by_id.get(o[0]), "gold": o[1], "price": o[2], "left": o[3]}


# --- Události ---

## Jednotky se v události nahradí svým číslem.
static func plain(v: Variant) -> Variant:
	if v is Unit:
		return {"@": (v as Unit).id}
	if v is Array:
		return (v as Array).map(plain)
	return v


## Vrátí null, když jednotka z události tady (už) není.
static func alive_args(g: Game, args: Array) -> Variant:
	var out := []
	for a: Variant in args:
		if a is Dictionary and (a as Dictionary).has("@"):
			var u: Unit = g.by_id.get(a["@"])
			if u == null or not is_instance_valid(u):
				return null
			out.append(u)
		else:
			out.append(a)
	return out
