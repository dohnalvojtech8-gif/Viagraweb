class_name NetGuest
extends RefCounted
## Připojený hráč: hra tu jen ukazuje, co přišlo od hostitele, a posílá mu rozkazy.
## Všechno se ukazuje o DELAY později, aby pohyb byl plynulý, i když zprávy chodí nerovnoměrně.

const DELAY := 0.12
const FORGET := 0.45            ## po jaké době bez zprávy soupeř zmizí v mlze

var game: Game
var net: Node
var last_heard := 0.0           ## kdy naposledy něco přišlo, podle hodin počítače
var _events: Array = []         ## [čas, události] čeká na svůj okamžik
var _gone := {}                 ## padlé jednotky, opožděná zpráva je nesmí oživit
var _latest := 0.0
var _begun := false


func _init(g: Game, n: Node) -> void:
	game = g
	net = n
	g.remote = true
	g.guest = self
	last_heard = Time.get_ticks_msec() * 0.001


func state(data: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var kind := b.get_u8()
	var time := b.get_float()
	last_heard = Time.get_ticks_msec() * 0.001
	_latest = maxf(_latest, time)
	if not _begun:
		_begun = true
		game.time = time - DELAY
	# Zpráva, která přišla o hodně později, už neplatí.
	if time < _latest - 0.3:
		return
	var me := game.player.team
	match kind:
		NetPack.Kind.HEROES: NetPack.read_heroes(b, game, time, me)
		NetPack.Kind.UNITS: NetPack.read_units(b, game, time, me, _gone)
		NetPack.Kind.STRUCTURES: NetPack.read_structures(b, game)
		NetPack.Kind.TABLE: NetPack.read_table(b, game, me)
		NetPack.Kind.MINE: NetPack.read_mine(b, game.player)


func events(time: float, list: Array) -> void:
	last_heard = Time.get_ticks_msec() * 0.001
	_events.append([time, list])


func silence() -> float:
	return Time.get_ticks_msec() * 0.001 - last_heard


func order(what: String, args: Array) -> void:
	net.send_order(what, args)


func tick(delta: float) -> void:
	# Hodiny se drží kousek za hostitelem. Malý rozdíl se dorovná postupně, velký hned.
	var off := _latest - DELAY - game.time
	if absf(off) > 0.6:
		game.time += off
	else:
		game.time += clampf(off * 0.05, -delta * 0.5, delta * 0.5)
	while not _events.is_empty() and _events[0][0] <= game.time + 0.001:
		for e: Array in _events.pop_front()[1]:
			_play(e)
	var me := game.player.team
	for u in game.units:
		u.prev_pos = u.pos
		if u.is_structure():
			continue
		_walk(u)
		u.windup_left = maxf(0.0, u.windup_left - delta)
		if u.team != me and u.seen[me] and game.time - u.net_seen > FORGET - DELAY:
			u.seen[me] = false
			u.net_places.clear()
	for h in game.heroes:
		h.respawn_left = maxf(0.0, h.respawn_left - delta)
	var p := game.player
	for s: String in Hero.SLOTS:
		p.cooldowns[s] = maxf(0.0, p.cooldowns[s] - delta)
	for s in game.structures:
		s.refresh_guard()
	if p.attack_target != null and (not is_instance_valid(p.attack_target) or not p.attack_target.alive or not game.sees(me, p.attack_target)):
		p.attack_target = null


func _walk(u: Unit) -> void:
	var list: Array = u.net_places
	if list.is_empty():
		return
	while list.size() > 1 and list[1][0] <= game.time:
		list.pop_front()
	var a: Array = list[0]
	if list.size() == 1 or game.time <= a[0]:
		u.pos = a[1]
		u.facing = a[2]
		return
	var b: Array = list[1]
	if (a[1] as Vector2).distance_to(b[1]) > 400.0:
		# Skok nebo oživení: rovnou na nové místo.
		u.pos = b[1]
		u.prev_pos = u.pos
	else:
		u.pos = (a[1] as Vector2).lerp(b[1], (game.time - a[0]) / (b[0] - a[0]))
	u.facing = b[2]


func _play(e: Array) -> void:
	match e[0]:
		"fx":
			var args: Variant = NetPack.alive_args(game, e[2])
			if args != null and not game.headless:
				game.fx.callv(e[1], args)
		"say": game.announcement.emit(e[1], e[2])
		"shot":
			var from: Unit = game.by_id.get(e[1])
			var to: Unit = game.by_id.get(e[2])
			if from != null and to != null:
				game.add_spell(HomingShot.new(from, to, 0.0))
		"spell":
			var caster: Unit = game.by_id.get(e[2])
			if caster != null:
				var s := Spell.rebuild(caster, e[3], e[4])
				s.id = e[1]
				game.add_spell(s)
		"end":
			for s: Spell in game.spells.duplicate():
				if s.id == e[1] and not s is HomingShot:
					game.end_spell(s)
		"hit":
			var victim: Unit = game.by_id.get(e[2])
			if victim != null:
				game.show_hit(game.by_id.get(e[1]), victim, e[3], e[4], e[5])
		"gold":
			var from: Unit = game.by_id.get(e[2])
			if from != null and not game.headless:
				game.show_gold(e[3], from)
		"dead": _bury(e[1])
		"over": game.finish(e[1])


func _bury(id: int) -> void:
	_gone[id] = true
	var u: Unit = game.by_id.get(id)
	if u == null:
		return
	game.by_id.erase(id)
	u.alive = false
	u.hp = 0.0
	game.units.erase(u)
	if u is Structure:
		game.fall(u as Structure)
		return
	if u is Monster:
		(u as Monster).camp["monsters"].erase(u)
	game.dispose(u)
