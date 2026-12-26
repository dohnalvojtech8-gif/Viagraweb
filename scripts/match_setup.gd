class_name MatchSetup
extends RefCounted
## Kdo v zápase hraje: deset míst, na každém člověk, počítač, nebo nikdo.
## Místo číslo i patří týmu i / 5 a pozici i % 5.

enum Who { BOT, HUMAN, EMPTY }

var slots: Array[Dictionary] = []
var me := 2


static func fresh() -> MatchSetup:
	var m := MatchSetup.new()
	for i in 10:
		m.slots.append({"who": Who.BOT, "hero": "", "name": "", "peer": 0, "extras": []})
	m.slots[2]["who"] = Who.HUMAN
	m.slots[2]["hero"] = "dark-horn"
	return m


static func team_of(i: int) -> int:
	return i / 5


static func role_of(i: int) -> String:
	return Hero.ROLES[i % 5]


## Přesune člověka na jiné místo. Kdo tam byl, jde na jeho.
func move(from: int, to: int) -> void:
	var a := slots[from]
	slots[from] = slots[to]
	slots[to] = a
	if slots[from]["who"] == Who.HUMAN:
		pass
	else:
		slots[from]["hero"] = ""
	if me == from:
		me = to
	elif me == to:
		me = from


## Má hrdinu už někdo jiný ze stejného týmu?
func taken(hero_id: String, i: int) -> bool:
	for j in 10:
		if j != i and team_of(j) == team_of(i) and slots[j]["who"] != Who.EMPTY and slots[j]["hero"] == hero_id:
			return true
	return false


## Doplní hrdiny tam, kde si nikdo nevybral. Ve stejném týmu se hrdinové neopakují.
func fill(rng: RandomNumberGenerator) -> void:
	for i in 10:
		if slots[i]["extras"].size() != 2:
			slots[i]["extras"] = Extras.FOR_ROLE[role_of(i)].duplicate()
		if slots[i]["who"] == Who.EMPTY or slots[i]["hero"] != "":
			continue
		var own: Array = HeroData.BY_ROLE[role_of(i)]
		var free: Array = own.filter(func(id: String) -> bool: return not taken(id, i))
		if free.is_empty():
			free = HeroData.HEROES.keys().filter(func(id: String) -> bool: return not taken(id, i))
		slots[i]["hero"] = free[rng.randi() % free.size()]


func count(who: Who, team := -1) -> int:
	var n := 0
	for i in 10:
		if slots[i]["who"] == who and (team < 0 or team_of(i) == team):
			n += 1
	return n
