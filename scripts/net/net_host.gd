class_name NetHost
extends RefCounted
## Hostitel: u něj zápas doopravdy běží. Ostatním posílá, co jejich tým vidí, a přijímá od nich rozkazy.

const BUDGET := 1000            ## nejvíc bajtů událostí v jedné zprávě, přes Epic projde 1170

var game: Game
var net: Node
var seats := {}                 ## číslo spojení -> hrdina
var _step := 0


func _init(g: Game, n: Node) -> void:
	game = g
	net = n
	g.hosting = true


## Volá se po každém kroku hry, 60krát za sekundu.
func tick() -> void:
	_step += 1
	if _step % 3 != 0:
		return
	var teams := {}
	for id: int in seats:
		teams[seats[id].team] = true
	var packs := {0: [], 1: []}
	for team: int in teams:
		packs[team].append(NetPack.heroes(game, team))
		if _step % 6 == 0:
			packs[team].append_array(NetPack.units(game, team))
			packs[team].append(NetPack.structures(game))
		if _step % 21 == 0:
			packs[team].append(NetPack.table(game, team))
	var events := game.outbox
	game.outbox = []
	for id: int in seats:
		var h: Hero = seats[id]
		for p: PackedByteArray in packs[h.team]:
			net.send_state(id, p)
		if _step % 6 == 3:
			net.send_state(id, NetPack.mine(game, h))
		_send_events(id, h, events)


func _send_events(id: int, h: Hero, events: Array) -> void:
	var batch := []
	var size := 0
	for e: Array in events:
		var out := _for_player(e, h)
		if out.is_empty():
			continue
		var weight := var_to_bytes(out).size()
		if size + weight > BUDGET and not batch.is_empty():
			net.send_events(id, game.time, batch)
			batch = []
			size = 0
		batch.append(out)
		size += weight
	if not batch.is_empty():
		net.send_events(id, game.time, batch)


## Událost upravená pro jednoho hráče, prázdná, když se ho netýká nebo ji nemůže vidět.
func _for_player(e: Array, h: Hero) -> Array:
	match e[0]:
		"fx":
			var args: Array = e[2]
			for a: Variant in args:
				if typeof(a) == TYPE_OBJECT and not is_instance_valid(a):
					return []
			if e[1] == "spark" and not args[1] is Hero:
				return []           # odehraje si sám, až střela doletí
			if args[0] is Unit:
				if not (args[0] as Unit).seen[h.team]:
					return []
			elif args[0] is Vector2 and not game.can_see_place(h.team, args[0]):
				return []
			return ["fx", e[1], NetPack.plain(args)]
		"say":
			return ["say", e[1], e[2]] if e[3] < 0 or e[3] == h.team else []
		"spell":
			var s: Spell = e[4]
			if s is Trap and s.caster.team != h.team:
				return []
			if not is_instance_valid(s.caster):
				return []
			if s is HomingShot:
				var t := (s as HomingShot).target
				if not is_instance_valid(t) or not (s.caster.seen[h.team] and t.seen[h.team]):
					return []
				return ["shot", s.caster.id, t.id]
			if s is Decoy:
				return ["spell", s.id, s.caster.id, e[2], e[3]]
			if s.caster.team != h.team and not s.caster.seen[h.team] and not game.can_see_place(h.team, e[3]["at"]):
				return []
			return ["spell", s.id, s.caster.id, e[2], e[3]]
		"end":
			return [] if e[2] is HomingShot else ["end", e[1]]
		"hit":
			return e if e[1] == h.id or e[2] == h.id else []
		"gold":
			return e if e[1] == h.id else []
	return e


## Rozkaz od hráče. Nic se nebere na slovo: platí jen pro jeho hrdinu a jen v mezích pravidel.
func order(id: int, what: String, args: Array) -> void:
	var h: Hero = seats.get(id)
	if h == null or not game.running:
		return
	var p := Vector2.ZERO
	var to := Vector2.INF
	var points := 0
	var n := 0
	var text := ""
	for a: Variant in args:
		if a is Vector2 and (a as Vector2).is_finite():
			points += 1
			if points == 1:
				p = (a as Vector2).limit_length(20000.0)
			else:
				to = (a as Vector2).limit_length(20000.0)
		elif a is int:
			n = a
		elif a is String:
			text = a
	match what:
		"move": h.order_move(p)
		"attack":
			var u: Unit = game.by_id.get(n)
			if u != null and u.team != h.team and game.sees(h.team, u):
				h.auto_attack = text != "once"
				h.order_attack(u)
		"stop": h.order_stop()
		"recall": h.order_recall()
		"cast":
			if text in Hero.SLOTS:
				h.order_cast(text, p, to)
		"extra":
			if n in [0, 1]:
				h.order_extra(n, p, to)
		"answer": h.order_answer(n == 1)
		"rank":
			if text in Hero.SLOTS:
				h.rank_up(text)
		"buy": h.order_buy(text)
		"sell": h.order_sell(n)
		"use": h.use_item(n)


## Za hráče, který odešel, hraje dál počítač.
func leave(id: int) -> void:
	var h: Hero = seats.get(id)
	seats.erase(id)
	if h == null:
		return
	var bot := Bot.new(game, h, randi())
	bot.skill = 0.5
	game.controllers.append(bot)
	game.announce("%s odešel, hraje za něj počítač" % h.player_name, Color(1.0, 0.8, 0.5))


## Hráč se vrátil do rozehraného zápasu.
func join(id: int, h: Hero) -> void:
	for c: Variant in game.controllers.duplicate():
		if c is Bot and (c as Bot).hero == h:
			game.controllers.erase(c)
	h.order_stop()
	seats[id] = h
	var fallen := []
	for s in game.structures:
		if not s.alive:
			fallen.append(["dead", s.id])
	if not fallen.is_empty():
		net.send_events(id, game.time, fallen)
