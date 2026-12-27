extends Kit
## Rosnar: úponkem si někoho přidrží, dva soupeře k sobě přiváže a z ostnů mu vyroste zahrada.
## state je počet nastřádaných ostnů, hodnota W v cooldowns je čas do dalšího.

var _held: Unit                         ## koho právě drží úponek
var _hold := 0.0
var _leash: Bond
var _grown := false                     ## ostny se už naučil, začíná s plnou zásobou
var _patches: Array[Dictionary] = []    ## kde nedávno rostly ostny


func passive_text() -> String:
	return "Oživení kratší o %d %%" % roundi(hero.data["P"]["part"] * 100.0)


func charges(slot: String) -> int:
	return state if slot == "W" else -1


func recast(slot: String) -> bool:
	match slot:
		"Q": return holding() != null
		"W": return state > 0
	return false


## Koho drží úponek, dokud se k němu jde přitáhnout.
func holding() -> Unit:
	return _held if _hold > 0.0 and is_instance_valid(_held) and _held.alive and not _held.untargetable else null


func has_target(slot: String, p: Vector2) -> bool:
	match slot:
		"E": return _pair(p).size() == 2
		"R": return game.remote or not _patches.is_empty()    # o ostnech ví jen hostitel zápasu
	return super(slot, p)


func use(slot: String, p: Vector2) -> bool:
	if slot == "Q" and hero.cooldowns["Q"] > 0.0:
		_pull()
		return false
	if slot == "W":
		if state <= 0:
			return false
		state -= 1
		super(slot, p)
		return hero.cooldowns["W"] <= 0.0
	return super(slot, p)


func tick(delta: float) -> void:
	super(delta)
	_hold -= delta
	if not _grown and hero.ranks["W"] > 0:
		_grown = true
		state = hero.skill("W")["charges"]
	if _grown and state < hero.skill("W")["charges"] and hero.cooldowns["W"] <= 0.0:
		state += 1
		if state < hero.skill("W")["charges"]:
			hero.start_cooldown("W")
	_patches = _patches.filter(func(x: Dictionary) -> bool: return x["until"] > game.time)


func reset() -> void:
	super()
	_held = null
	_hold = 0.0
	_patches.clear()
	_plant()


## Semínko: když u něj spojenec chvíli vydrží, Rosnar se vrátí dřív.
func _plant() -> void:
	var p: Dictionary = hero.data["P"]
	var whole := hero.respawn_left
	var stay := {}
	var seed_ := Trap.new(hero, hero.pos, p["radius"], whole, {"kind": "seedling", "color": color("P")}, Callable())
	seed_.on_step = func(u: Unit) -> bool:
		if u.team != hero.team or u == hero or not u is Hero:
			return false
		var s: Array = stay.get(u, [game.time, game.time])
		if game.time - s[1] > 0.1:
			s[0] = game.time
		s[1] = game.time
		stay[u] = s
		if s[1] - s[0] < p["time"]:
			return false
		hero.respawn_left -= whole * p["part"]
		game.show_fx("bloom", [seed_.center, color("P")])
		return true
	game.add_spell(seed_)


func q(p: Vector2) -> void:
	line("Q", p, {"kind": "vine"}, func(u: Unit) -> void:
		game.show_fx("vine_hit", [u, color("Q"), val("Q", "root")])
		if hit(u, val("Q", "damage"), "Q"):
			u.apply_root(val("Q", "root"))
			_held = u
			_hold = hero.skill("Q")["window"]
			_leash = Bond.new(hero, hero, u, _hold, {"kind": "vine_bond", "color": color("Q")})
			game.add_spell(_leash))


func _pull() -> void:
	# Cíl mohl během napřažení zmizet, pak se nestane nic.
	if not is_instance_valid(_held) or not _held.alive or _held.untargetable:
		return
	var gap := hero.radius + _held.radius + 20.0
	var way := hero.pos - _held.pos
	game.show_fx("pull", [hero])
	dash(_held.pos + way.normalized() * minf(gap, way.length()), hero.skill("Q")["pull"], Callable(), func() -> void:
		if _leash:
			_leash.life = 0.0)
	_held = null
	_hold = 0.0


func w(_p: Vector2) -> void:
	var s := hero.skill("W")
	var pricked := {}
	var z := zone("W", hero.pos, {"kind": "thorns", "keep": s["keep"]})
	z.ticks = 0
	z.on_stay = func(u: Unit, _delta: float) -> void:
		if not pricked.has(u):
			pricked[u] = true
			game.show_fx("thorn_prick", [u, color("W")])
			if hit(u, val("W", "damage"), "W"):
				u.apply_slow(s["slow"], s["slow_time"])
	game.add_spell(z)
	game.add_spell(Trap.new(hero, hero.pos, s["radius"], s["keep"], {"kind": "stub", "color": color("W")}, func(_u: Unit) -> bool: return false))
	_patches.append({"pos": hero.pos, "until": game.time + s["keep"]})


## Soupeř nejblíž kurzoru a druhý, který je nejblíž k němu.
func _pair(p: Vector2) -> Array[Hero]:
	var out: Array[Hero] = []
	var first := foe_at("E", p)
	if first == null:
		return out
	out.append(first)
	var second: Hero = null
	for h in game.heroes:
		if h == first or h.team == hero.team or not game.can_harm(hero, h) or not game.sees(hero.team, h) or hero.edge_distance(h) > hero.skill("E")["range"]:
			continue
		if second == null or h.pos.distance_to(first.pos) < second.pos.distance_to(first.pos):
			second = h
	if second:
		out.append(second)
	return out


func e(p: Vector2) -> void:
	var two := _pair(p)
	if two.size() < 2:
		hero.cooldowns["E"] = 0.0
		return
	var s := hero.skill("E")
	var b := Bond.new(hero, two[0], two[1], s["time"], {"kind": "root_bond", "color": color("E"), "apart": s["apart"]})
	b.reach = s["apart"]
	b.on_snap = func() -> void:
		var mid := (two[0].pos + two[1].pos) * 0.5
		game.show_fx("root_snap", [two[0].pos, two[1].pos, color("E")])
		for u in two:
			var side := (u.pos - mid).normalized()
			if hit(u, val("E", "damage"), "E"):
				u.cancel_windup()
				u.start_dash(mid + side * (u.radius + 15.0), 0.25)
	game.add_spell(b)


func r(_p: Vector2) -> void:
	var s := hero.skill("R")
	var caught := {}
	for i in _patches.size():
		var at: Vector2 = _patches[i]["pos"]
		game.add_spell(Trap.new(hero, at, 0.0, s["life"], {"kind": "flower", "color": color("R")}, func(_u: Unit) -> bool: return false))
		later(s["delay"] + 0.15 * i, _lash.bind(at, caught))
	_patches.clear()


## Úponek z květu po nejbližším soupeři. Dalším zásahem už jen za polovic a bez přikování.
func _lash(at: Vector2, caught: Dictionary) -> void:
	var s := hero.skill("R")
	var best: Hero = null
	for h in foe_heroes(at, s["radius"]):
		if game.sees(hero.team, h) and (best == null or h.pos.distance_to(at) < best.pos.distance_to(at)):
			best = h
	if best == null:
		return
	game.show_fx("lash", [at, best, color("R")])
	var again := caught.has(best)
	caught[best] = true
	if hit(best, val("R", "damage") * (s["next"] if again else 1.0), "R") and not again:
		best.apply_root(val("R", "root"))
