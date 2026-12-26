class_name TeamPlan
extends RefCounted
## Společný záměr počítačem řízených hráčů jednoho týmu.

enum Goal { LANES, VENT, LEKRON, GROUP, DEFEND }

const LANE_OF := {"Toplaner": "top", "Jungler": "mid", "Midlaner": "mid", "AD carry": "bot", "Support": "bot"}

var game: Game
var team := 0
var goal := Goal.LANES
var lane := "mid"              ## kam se jde ve skupině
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
	if invaders >= 1 and game.time > 600.0:
		goal = Goal.DEFEND
	elif j.vent != Jungle.Vent.QUIET:
		goal = Goal.VENT
	elif _wants_lekron():
		goal = Goal.LEKRON
	elif game.time > 1020.0:
		goal = Goal.GROUP
		if _keep <= 0.0:
			_keep = 75.0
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
	if goal == Goal.GROUP and (role != "Toplaner" or game.time > 1500.0):
		return lane
	return LANE_OF[role]


func joins(role: String) -> bool:
	match goal:
		Goal.VENT: return role != "Toplaner"
		Goal.LEKRON, Goal.DEFEND: return true
	return false
