class_name Jungle
extends RefCounted
## Tábory, poutníci, výtrysky a Lekron: kdy se objeví a co za ně tým dostane.

enum Vent { QUIET, SHAKING, OPEN }

var game: Game
var camps: Array[Dictionary] = []      ## id, type, side, pos, monsters, next
var lekron_camp: Dictionary
var vent := Vent.QUIET
var vent_count := 0                    ## kolik výtrysků už někdo vstřebal
var vent_next: float = Balance.VENT_TIMES[0]
var vent_pos := Arena.at(Arena.VENT)
var vent_progress := [0.0, 0.0]
var vent_holder := -1                  ## kdo právě vstřebává, 2 = přetahují se
var vent_node: Node3D


func _init(g: Game) -> void:
	game = g
	for side in 2:
		for c: Array in Arena.CAMPS:
			var type: String = c[0]
			if side == 1:
				type = {"blue": "red", "red": "blue"}.get(type, type)
			_camp(type, side, Arena.at(c[1], side), Balance.CAMPS_START)
	for w: Vector2 in Arena.WANDERERS:
		_camp("wanderer", 2, Arena.at(w), Balance.WANDERERS_START)
	lekron_camp = _camp("lekron", 2, Arena.at(Arena.LEKRON), Balance.LEKRON_START)
	# Spící obr je v kovárně vidět od začátku.
	_spawn(lekron_camp)
	var giant: Monster = lekron_camp["monsters"][0]
	giant.awake = false
	giant.invulnerable = true


func _camp(type: String, side: int, at: Vector2, start: float) -> Dictionary:
	var c := {"id": camps.size(), "type": type, "side": side, "pos": at, "monsters": [] as Array[Monster], "next": start}
	camps.append(c)
	return c


func lekron() -> Monster:
	var list: Array = lekron_camp["monsters"]
	return list[0] if not list.is_empty() and list[0].awake else null


func is_up(c: Dictionary) -> bool:
	return not c["monsters"].is_empty() and c["monsters"][0].awake


func tick(delta: float) -> void:
	for c in camps:
		if c["next"] <= game.time:
			c["next"] = INF
			if c == lekron_camp:
				_wake_lekron()
			else:
				_spawn(c)
	_tick_vent(delta)


func _spawn(c: Dictionary) -> void:
	var type: String = c["type"]
	var n: int = Balance.MONSTERS[type]["count"]
	for i in n:
		var m := Monster.new()
		var at: Vector2 = c["pos"]
		if n > 1:
			at += Vector2.from_angle(TAU * i / n + 0.5) * 130.0
		m.setup(game, Game.NEUTRAL, at)
		m.configure(type, at, game.time / 60.0)
		m.camp = c
		c["monsters"].append(m)
		game.add_unit(m)


func _wake_lekron() -> void:
	if lekron_camp["monsters"].is_empty():
		_spawn(lekron_camp)
	var giant: Monster = lekron_camp["monsters"][0]
	giant.awake = true
	giant.invulnerable = false
	game.announce("Lekron se probudil", Color(1.0, 0.6, 0.25))
	game.show_fx("slam", [giant.pos, 700.0])


## Volá Game, když bestie padne. Killer může být null.
func on_kill(m: Monster, killer: Hero) -> void:
	var c := m.camp
	c["monsters"].erase(m)
	if c["monsters"].is_empty():
		c["next"] = game.time + {"wanderer": Balance.WANDERER_RESPAWN, "lekron": Balance.LEKRON_RESPAWN}.get(m.type, Balance.CAMP_RESPAWN)
	if killer == null:
		return
	match m.type:
		"blue":
			killer.blue_left = Balance.BUFF_TIME
		"red":
			killer.red_left = Balance.BUFF_TIME
		"wanderer":
			var along := Vector2.ONE.normalized() * 1300.0
			for k in [-1, 0, 1]:
				game.reveals.append({"team": killer.team, "pos": m.home + along * k, "radius": Balance.WANDERER_REVEAL_RADIUS,
					"until": game.time + Balance.WANDERER_REVEAL})
		"lekron":
			game.light_forge(killer.team)


func _tick_vent(delta: float) -> void:
	match vent:
		Vent.QUIET:
			if vent_count < Balance.VENT_TIMES.size() and game.time >= vent_next - Balance.VENT_WARNING:
				vent = Vent.SHAKING
				game.announce("Dole v řece se třese zem", Color(0.8, 0.6, 1.0))
		Vent.SHAKING:
			if game.time >= vent_next:
				vent = Vent.OPEN
				vent_progress = [0.0, 0.0]
				game.announce("Výtrysk je otevřený", Color(0.8, 0.6, 1.0))
				game.show_fx("eclipse_burst", [vent_pos, 340.0])
		Vent.OPEN:
			var inside := [0, 0]
			for h in game.heroes:
				if h.alive and h.pos.distance_to(vent_pos) <= Balance.VENT_RADIUS:
					inside[h.team] += 1
			vent_holder = -1
			if inside[0] > 0 and inside[1] > 0:
				vent_holder = 2
			elif inside[0] + inside[1] > 0:
				vent_holder = 0 if inside[0] > 0 else 1
				vent_progress[vent_holder] += delta
				if vent_progress[vent_holder] >= Balance.VENT_CAPTURE:
					_absorb(vent_holder)


func _absorb(team: int) -> void:
	game.vent_power[team] += 1
	vent_count += 1
	vent = Vent.QUIET
	vent_holder = -1
	if vent_count < Balance.VENT_TIMES.size():
		vent_next = maxf(Balance.VENT_TIMES[vent_count], game.time + Balance.VENT_WARNING)
	game.announce("%s tým vstřebal výtrysk" % ["Modrý", "Rudý"][team], game.team_color(team))
	game.show_fx("eclipse_burst", [vent_pos, 340.0])


## Kolik sekund zbývá do dalšího výtrysku, INF když už žádný nebude.
func vent_wait() -> float:
	return vent_next - game.time if vent_count < Balance.VENT_TIMES.size() else INF
