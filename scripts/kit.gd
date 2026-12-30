class_name Kit
extends RefCounted
## Schopnosti jednoho hrdiny. Každý hrdina má vlastního potomka ve složce kits.

const ALL := {
	"dark-horn": preload("res://scripts/kits/dark_horn.gd"), "naela": preload("res://scripts/kits/naela.gd"),
	"ishara": preload("res://scripts/kits/ishara.gd"), "bastin": preload("res://scripts/kits/bastin.gd"),
	"gromar": preload("res://scripts/kits/gromar.gd"), "brenna": preload("res://scripts/kits/brenna.gd"),
	"kiril": preload("res://scripts/kits/kiril.gd"), "taron": preload("res://scripts/kits/taron.gd"),
	"murgan": preload("res://scripts/kits/murgan.gd"), "vandal": preload("res://scripts/kits/vandal.gd"),
	"saimon": preload("res://scripts/kits/saimon.gd"), "liora": preload("res://scripts/kits/liora.gd"),
	"ramona": preload("res://scripts/kits/ramona.gd"), "dexa": preload("res://scripts/kits/dexa.gd"),
	"orsek": preload("res://scripts/kits/orsek.gd"), "rosnar": preload("res://scripts/kits/rosnar.gd"),
	"nymera": preload("res://scripts/kits/nymera.gd"),
}

var hero: Hero
var game: Game
var state := 0                  ## stav pro vzhled a ukazatele (nabití, zbraň, den a noc)
var _later: Array[Dictionary] = []


static func create(h: Hero) -> Kit:
	var k: Kit = ALL[h.hero_id].new()
	k.hero = h
	k.game = h.game
	return k


# --- Co může potomek změnit ---

## Provede schopnost. Vrátí false, když se obnova nemá spustit.
func use(slot: String, p: Vector2) -> bool:
	before_cast(slot)
	match slot:
		"Q": q(p)
		"W": w(p)
		"E": e(p)
		"R": r(p)
	return true


func before_cast(_slot: String) -> void:
	if hero.stealth_left > 0.0:
		hero.stealth_left = 0.0


func q(_p: Vector2) -> void: pass
func w(_p: Vector2) -> void: pass
func e(_p: Vector2) -> void: pass
func r(_p: Vector2) -> void: pass


## Popis schopnosti. Hrdina s proměnou tu vrací schopnosti své současné podoby.
func skill(slot: String) -> Dictionary:
	return hero.data[slot]


func art_id() -> String:
	return hero.hero_id


## Vlastní zdroj od 0 do 1 pro ukazatel, bez zdroje -1.
func meter() -> float:
	return -1.0


## Má na schopnost dost zdroje?
func affordable(_slot: String) -> bool:
	return true


## Kdy počítač druhé stisknutí ještě zdržuje.
func bot_holds(_slot: String) -> bool:
	return false


## Druhé stisknutí během obnovy (návrat, další označení).
func recast(_slot: String) -> bool:
	return false


## Kolik použití je nastřádáno, u běžných schopností -1.
func charges(_slot: String) -> int:
	return -1


func tick(delta: float) -> void:
	for l in _later.duplicate():
		l["wait"] -= delta
		if l["wait"] <= 0.0:
			_later.erase(l)
			(l["call"] as Callable).call()


func reset() -> void:
	_later.clear()


## Vypuštění základního útoku.
func attack(target: Unit, amount: float) -> void:
	if hero.projectile_speed <= 0.0:
		game.show_fx("swing", [hero, target.pos, color("P")])
		game.strike(hero, target, amount)
	else:
		game.add_spell(HomingShot.new(hero, target, amount))


## Základní útok právě zasáhl.
func on_hit(_target: Unit, _amount: float) -> void: pass
func on_ability_hit(_u: Unit, _slot: String) -> void: pass
func on_felled() -> void: pass
func on_kill(_victim: Unit) -> void: pass
## Schopnost soupeře právě zasáhla, poškození je ještě bez obrany.
func on_struck(_source: Hero, _slot: String, _amount: float) -> void: pass
func on_dealt(_victim: Unit, _amount: float) -> void: pass


## Poškození, které hrdina dává (podíl navíc), a které dostává (výsledek).
func power(_tag: String) -> float:
	return 0.0


func taken(amount: float, _source: Unit) -> float:
	return amount


func damage_bonus() -> float: return 0.0
func speed_bonus() -> float: return 0.0
func rate_bonus() -> float: return 0.0
func range_bonus() -> float: return 0.0
func fires_on_move() -> bool: return false
func may_attack() -> bool: return true


## Krátký text k pasivní schopnosti v nápovědě.
func passive_text() -> String:
	return ""


# --- Pomůcky ---

func val(slot: String, key: String) -> float:
	return hero.value(slot, key)


func color(slot: String) -> Color:
	return hero.data["color"] if slot == "P" else skill(slot)["color"]


func later(seconds: float, call_: Callable) -> void:
	_later.append({"wait": seconds, "call": call_})


## Kam schopnost dopadne při míření na bod p.
func aim(slot: String, p: Vector2) -> Vector2:
	var s := hero.skill(slot)
	var reach: float = s.get("range", 0.0)
	match s["aim"]:
		"line", "cone":
			return hero.pos + heading(p) * reach
		"ally":
			var a := ally_at(slot, p)
			return a.pos if a else hero.pos
		"foe":
			var f := foe_at(slot, p)
			return f.pos if f else hero.pos + (p - hero.pos).limit_length(reach)
		"self":
			return hero.pos
	return hero.pos + (p - hero.pos).limit_length(reach)


func heading(p: Vector2) -> Vector2:
	var d := p - hero.pos
	return d.normalized() if d.length() > 1.0 else hero.facing


## Schopnosti na někoho určitého se bez cíle vůbec nesešlou.
func has_target(slot: String, p: Vector2) -> bool:
	match hero.skill(slot)["aim"]:
		"ally": return ally_at(slot, p) != null
		"foe": return foe_at(slot, p) != null
	return true


func ally_at(slot: String, p: Vector2) -> Hero:
	var s := hero.skill(slot)
	var best: Hero = null
	var near := INF
	for h in game.heroes:
		if h.team != hero.team or not h.alive or h.untargetable or (h == hero and s.get("others", false)):
			continue
		if h.pos.distance_to(hero.pos) > s["range"] + 60.0:
			continue
		var d := h.pos.distance_to(p)
		if d < near:
			near = d
			best = h
	return best


func foe_at(slot: String, p: Vector2) -> Hero:
	var best: Hero = null
	var near := INF
	for h in game.heroes:
		if h.team == hero.team or not game.can_harm(hero, h) or not game.sees(hero.team, h):
			continue
		if hero.edge_distance(h) > hero.skill(slot)["range"]:
			continue
		var d := h.pos.distance_to(p)
		if d < near:
			near = d
			best = h
	return best


func foes(at: Vector2, r: float) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in game.units:
		if u.team != hero.team and not u.is_structure() and u.pos.distance_to(at) <= r + u.radius and game.can_harm(hero, u):
			out.append(u)
	return out


func foe_heroes(at: Vector2, r: float) -> Array[Hero]:
	var out: Array[Hero] = []
	for h in game.heroes:
		if h.team != hero.team and h.pos.distance_to(at) <= r + h.radius and game.can_harm(hero, h):
			out.append(h)
	return out


func allies(at: Vector2, r: float) -> Array[Hero]:
	var out: Array[Hero] = []
	for h in game.heroes:
		if h.team == hero.team and h.alive and h.pos.distance_to(at) <= r:
			out.append(h)
	return out


func nearest_foe(r: float) -> Unit:
	var best: Unit = null
	var near := INF
	for u in foes(hero.pos, r):
		if not game.sees(hero.team, u) or u.kind == Unit.Kind.MONSTER:
			continue
		var d := hero.pos.distance_to(u.pos) - (600.0 if u.kind == Unit.Kind.HERO else 0.0)
		if d < near:
			near = d
			best = u
	return best


func in_cone(slot: String, p: Vector2) -> Array[Unit]:
	var s := hero.skill(slot)
	return in_cone_from(hero.pos, heading(p), s["range"], s["angle"])


## Soupeři ve výseči z libovolného místa.
func in_cone_from(at: Vector2, dir: Vector2, reach: float, angle: float) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in foes(at, reach):
		var to := u.pos - at
		if to.length() < hero.radius + u.radius + 20.0 or absf(dir.angle_to(to)) <= deg_to_rad(angle * 0.5):
			out.append(u)
	return out


## Zásah schopností. Vrátí false, když ho zrušil Štít prázdnoty nebo cíl nejde zasáhnout.
func hit(u: Unit, amount: float, slot: String) -> bool:
	if not is_instance_valid(u) or not game.can_harm(hero, u) or game.warded(hero, u, slot):
		return false
	if amount > 0.0:
		game.deal(hero, u, amount, slot)
	if u.alive:
		on_ability_hit(u, slot)
	return u.alive


func push(u: Unit, dir: Vector2, distance: float, time := 0.25) -> void:
	if u.movable():
		u.cancel_windup()
		u.start_dash(u.pos + dir * distance, time)


## Zranění mimo běžné poškození se počítá do asistencí stejně jako rána.
func mark_fight(foe: Hero) -> void:
	foe.last_hero = hero
	foe.last_hero_time = game.time
	foe.hurt_by[hero] = game.time


func help(ally: Hero) -> void:
	if ally != hero:
		ally.helped_by[hero] = game.time


func heal(ally: Hero, amount: float) -> void:
	ally.hp = minf(ally.max_hp, ally.hp + amount)
	game.show_fx("heal", [ally, amount])


func line(slot: String, p: Vector2, look: Dictionary, on_hit_: Callable, most := 1) -> LineShot:
	var shot := LineShot.new(hero, hero.pos, heading(p), hero.skill(slot), look, on_hit_)
	shot.most = most
	shot.power = val(slot, "damage") if hero.skill(slot).has("damage") else 0.0
	look["color"] = look.get("color", color(slot))
	game.add_spell(shot)
	return shot


func zone(slot: String, at: Vector2, look: Dictionary) -> Zone:
	var s := hero.skill(slot)
	look["color"] = look.get("color", color(slot))
	var z := Zone.new(hero, at, s["radius"], look)
	z.delay = s.get("delay", 0.0)
	z.duration = val(slot, "duration")
	z.ticks = s.get("ticks", 1)
	z.power = val(slot, "damage") if s.has("damage") else 0.0
	return z


## Skok nebo výpad k bodu danou rychlostí. Prvního soupeře v cestě předá on_first.
func dash(to: Vector2, speed: float, on_first := Callable(), on_end := Callable()) -> void:
	hero.cancel_windup()
	hero.has_dest = false
	var time := hero.pos.distance_to(to) / speed
	var step := Callable()
	if on_first.is_valid():
		step = func(a: Vector2, b: Vector2) -> void:
			for u in foes(b, hero.radius + 20.0):
				if u.kind == Unit.Kind.MONSTER or u.kind == Unit.Kind.HERO or u.kind == Unit.Kind.MINION:
					hero.dash_left = 0.0
					hero.pos = game.resolve_position(a, hero.radius)
					on_first.call(u)
					return
	hero.start_dash(to, time, on_end, step)
	game.show_fx("trail", [hero, time, color("P")])
