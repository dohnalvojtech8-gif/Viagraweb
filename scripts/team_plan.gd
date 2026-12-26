class_name TeamPlan
extends RefCounted
## Společný záměr počítačem řízených hráčů jednoho týmu.

enum Goal { LANES, VENT, LEKRON, GROUP, DEFEND }

const LANE_OF := {"Toplaner": "top", "Jungler": "mid", "Midlaner": "mid", "AD carry": "bot", "Support": "bot"}

var game: Game
var team := 0
var goal := Goal.LANES
var lane := "mid"              ## kam se jde ve skupině
var push := false              ## je víc našich naživu, jde se naplno na věže
var _vent_need := 2            ## kolik lidí stačí poslat k výtrysku
var _wait := 0.0
var _keep := 0.0               ## jak dlouho se linie skupiny nemění


func _init(g: Game, t: int) -> void:
	game = g
	team = t


func tick(delta: float) -> void:
	_wait -= delta
	_keep -= delta
	if _wait <= 0.0:
		_wait = 1.0
		_choose()


func alive(t: int) -> int:
	var n := 0
	for h in game.heroes:
		if h.team == t and h.alive:
			n += 1
	return n


func _choose() -> void:
	var core := Arena.core_point(team)
	var invaders := 0
	for h in game.heroes:
		if h.team != team and h.alive and game.sees(team, h) and h.pos.distance_to(core) < 3000.0:
			invaders += 1
	var j := game.jungle
	# Po vyhraném souboji jdou všichni naráz na nejslabší linii, než se soupeři oživí.
	var many := alive(team) - alive(1 - team) >= 2 and game.time > 480.0
	if many and not push:
		_keep = 0.0
	push = many
	if invaders >= 1 and game.time > 600.0:
		goal = Goal.DEFEND
	elif j.vent == Jungle.Vent.OPEN or (j.vent == Jungle.Vent.SHAKING and j.vent_wait() < 12.0):
		_vent_need = 2
		for h in game.heroes:
			if h.team != team and h.alive and game.sees(team, h) and h.pos.distance_to(j.vent_pos) < 2200.0:
				_vent_need += 1
		goal = Goal.VENT
	elif _wants_lekron():
		goal = Goal.LEKRON
	elif game.time > 840.0 or push:
		goal = Goal.GROUP
		if _keep <= 0.0:
			_keep = 60.0
			lane = _weakest_lane()
	else:
		goal = Goal.LANES


func _wants_lekron() -> bool:
	var giant := game.jungle.lekron()
	if giant == null or alive(team) < 3:
		return false
	if goal == Goal.LEKRON:
		return alive(team) >= 3
	var lead := alive(team) - alive(1 - team)
	return lead >= 2 or (giant.hp < giant.max_hp * 0.7 and lead >= 0) or (alive(team) == 5 and game.rng.randf() < 0.012)


## Linie, kde soupeři zbývá nejméně věží.
func _weakest_lane() -> String:
	var best := "mid"
	var least := INF
	for l: String in Arena.LANES:
		var hp := game.rng.randf_range(0.0, 1500.0)
		for tier in 3:
			var t := game.tower(1 - team, l, tier)
			if t.alive:
				hp += t.hp
		if hp < least:
			least = hp
			best = l
	return best


## Kterou linii teď hráč na dané pozici drží.
func lane_for(role: String) -> String:
	# Bez převahy zůstávají kraje a džungle na svém, aby tým nepřišel o zkušenosti a věže.
	if goal == Goal.GROUP and (push or game.time > 1500.0 or role in ["Midlaner", "Support"]):
		return lane
	return LANE_OF[role]


func joins(role: String) -> bool:
	match goal:
		Goal.VENT: return ["Jungler", "Support", "Midlaner", "AD carry", "Toplaner"].find(role) < _vent_need
		Goal.LEKRON, Goal.DEFEND: return true
	return false
