extends Kit
## Nymera: v lidské podobě sbírá Příliv, v dračí ho spotřebovává. R ji promění a podruhé vrátí.
## Stav pro ukazatele a hru po síti: Příliv 0–100, k tomu 128 v dračí podobě.

const DRAGON := 128
const HUMAN_RADIUS := 55.0
const DRAGON_RADIUS := 80.0

var tide := 0.0
var beast := false
var streams := 0
var _streams_left := 0.0
var _shell := 0.0
var _shell_dir := Vector2.RIGHT
var _sure := false               ## po návratu se třemi proudy je další jehla širší a rychlejší
var _form_time := 0.0


func is_beast() -> bool:
	return state >= DRAGON


func _sync() -> void:
	state = int(tide) + (DRAGON if beast else 0)


func skill(slot: String) -> Dictionary:
	return hero.data["beast"][slot] if is_beast() and slot != "P" else hero.data[slot]


func art_id() -> String:
	return "nymera-drak" if is_beast() else "nymera"


func meter() -> float:
	return (state % DRAGON) / 100.0


func affordable(slot: String) -> bool:
	return slot != "R" or is_beast() or state % DRAGON >= int(hero.data["R"]["need"])


func has_target(slot: String, p: Vector2) -> bool:
	return affordable(slot) and super(slot, p)


func recast(slot: String) -> bool:
	return slot == "R" and is_beast()


## Počítač proud neplýtvá hned po proměně, nechá si ho na konec dračí podoby.
func bot_holds(slot: String) -> bool:
	return slot == "R" and is_beast() and (_form_time < 1.5 or tide > 30.0)


func passive_text() -> String:
	return "Příliv %d ze 100, proudy %d ze 3%s" % [state % DRAGON, streams, ", dračí podoba" if is_beast() else ""]


func before_cast(slot: String) -> void:
	super(slot)
	if slot == "R":
		return
	var p: Dictionary = hero.data["P"]
	tide = clampf(tide + (-p["spend"] if beast else p["cast"]), 0.0, 100.0)
	_sync()


func on_ability_hit(u: Unit, _slot: String) -> void:
	if u.kind != Unit.Kind.HERO:
		return
	var p: Dictionary = hero.data["P"]
	streams = mini(3, streams + 1)
	_streams_left = p["keep"]
	if not beast:
		tide = minf(100.0, tide + p["hit"])
		_sync()


## Spotřebuje tři proudy, pokud je má.
func _spend_streams() -> bool:
	if streams < 3:
		return false
	streams = 0
	return true


func q(p: Vector2) -> void:
	var amount := val("Q", "damage")
	if beast:
		var push_far: float = skill("Q")["push"]
		var dir := heading(p)
		line("Q", p, {"kind": "tide", "radius": skill("Q")["width"]}, func(u: Unit) -> void:
			game.show_fx("impact", [u, color("Q")])
			if hit(u, amount, "Q"):
				push(u, dir, push_far), 99)
		return
	var shot := line("Q", p, {"kind": "spear"}, func(u: Unit) -> void:
		game.show_fx("impact", [u, color("Q")])
		hit(u, amount, "Q"))
	if _sure:
		_sure = false
		shot.width *= 1.6
		shot.speed *= 1.25


func w(p: Vector2) -> void:
	var s := skill("W")
	if beast:
		_shell = s["time"]
		_shell_dir = heading(p)
		game.show_fx("aura", [hero, _shell, color("W")])
		return
	var ally := ally_at("W", p)
	if ally == null:
		return
	ally.add_shield(val("W", "shield"), s["time"], "pearl")
	help(ally)
	game.show_fx("aura", [ally, s["time"], color("W")])


func e(p: Vector2) -> void:
	var s := skill("E")
	if beast:
		var to := _clear_way(aim("E", p))
		hero.untargetable = true
		game.show_fx("puddle", [hero.pos, color("E")])
		dash(to, s["speed"], Callable(), func() -> void:
			hero.untargetable = false
			game.show_fx("puddle", [hero.pos, color("E")]))
		return
	var z := zone("E", aim("E", p), {"kind": "geyser"})
	var amount := val("E", "damage")
	var slow := val("E", "slow")
	var slow_time: float = s["slow_time"]
	z.on_start = func() -> void: game.show_fx("geyser", [z.center, z.radius, color("E")])
	z.on_pulse = func(u: Unit) -> void:
		if hit(u, amount, "E"):
			u.apply_slow(slow, slow_time)
	game.add_spell(z)


## Skluz pod vodou zdí neprojde: skončí těsně před ní.
func _clear_way(to: Vector2) -> Vector2:
	var from := hero.pos
	var steps := int(ceil(from.distance_to(to) / 25.0))
	var last := from
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps)
		if Arena.sight_blocked(last, p) or Arena.wall_distance(p) < HUMAN_RADIUS:
			break
		last = p
	return last


func r(p: Vector2) -> void:
	if beast:
		_current(p)
	else:
		_become_dragon()


## Proměna v draka: vlna kolem zpomalí, se třemi proudy je silnější a odhodí.
func _become_dragon() -> void:
	var s := skill("R")
	if tide < s["need"]:
		return
	var strong := _spend_streams()
	var amount: float = val("R", "damage") * (1.0 + (s["bonus"] if strong else 0.0))
	game.show_fx("geyser", [hero.pos, s["radius"], color("R")])
	game.show_fx("ring", [hero.pos, s["radius"], color("R")])
	for u in foes(hero.pos, s["radius"]):
		var away := (u.pos - hero.pos).normalized()
		if hit(u, amount, "R"):
			u.apply_slow(s["slow"], s["slow_time"])
			if strong:
				push(u, away, s["push"])
	tide -= s["cost"]
	beast = true
	_form_time = 0.0
	hero.radius = DRAGON_RADIUS
	_sync()


## Velký proud: odnese soupeře z cesty a Nymera se vrátí do lidské podoby.
func _current(p: Vector2) -> void:
	var s := skill("R")
	var amount := val("R", "damage")
	var far: float = s["push"]
	var dir := heading(p)
	line("R", p, {"kind": "tide", "radius": s["width"]}, func(u: Unit) -> void:
		game.show_fx("impact", [u, color("R")])
		if hit(u, amount, "R"):
			push(u, dir, far, 0.4), 99)
	_become_human()


func _become_human() -> void:
	if not beast:
		return
	if _spend_streams():
		_sure = true
	beast = false
	_shell = 0.0
	hero.radius = HUMAN_RADIUS
	_sync()
	game.show_fx("puddle", [hero.pos, color("R")])


## R se v dračí podobě stiskne znovu: nová obnova se nespouští.
func use(slot: String, p: Vector2) -> bool:
	var again := slot == "R" and beast
	super(slot, p)
	return not again


func range_bonus() -> float:
	return hero.data["P"]["dragon_range"] if is_beast() else 0.0


func damage_bonus() -> float:
	return hero.data["P"]["dragon_attack"] + hero.level * 2.0 if is_beast() else 0.0


func speed_bonus() -> float:
	return hero.data["P"]["dragon_speed"] if is_beast() else 0.0


func taken(amount: float, source: Unit) -> float:
	if not beast:
		return amount
	amount *= 1.0 - hero.data["P"]["dragon_less"]
	if _shell > 0.0 and is_instance_valid(source) and absf(_shell_dir.angle_to(source.pos - hero.pos)) < PI / 2.0:
		amount *= 1.0 - val("W", "less")
	return amount


func tick(delta: float) -> void:
	super(delta)
	_shell = maxf(0.0, _shell - delta)
	_streams_left = maxf(0.0, _streams_left - delta)
	if _streams_left <= 0.0:
		streams = 0
	if beast:
		_form_time += delta
		tide -= hero.data["P"]["drain"] * delta
		if tide <= 0.0:
			tide = 0.0
			_become_human()
	_sync()


func reset() -> void:
	super()
	tide = 0.0
	streams = 0
	_shell = 0.0
	_sure = false
	beast = false
	hero.untargetable = false
	hero.radius = HUMAN_RADIUS
	_sync()
