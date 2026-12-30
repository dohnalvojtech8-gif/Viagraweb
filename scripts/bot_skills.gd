class_name BotSkills
extends RefCounted
## Kdy a kam počítačem řízený hráč sešle schopnosti. Řídí se značkou "use" v HeroData.

const PIERCE := ["gromar", "ishara", "vandal", "liora", "naela"]   ## jejich střely projdou miniony
const HARD := ["stun", "air", "fear"]

var bot: Bot
var game: Game
var hero: Hero


func _init(b: Bot) -> void:
	bot = b
	game = b.game
	hero = b.hero


func use_of(slot: String) -> String:
	return hero.skill(slot)["use"]


func slot_for(use: String) -> String:
	for s: String in Hero.SLOTS:
		if use_of(s) == use and hero.can_cast(s):
			return s
	return ""


func cast(slot: String, at: Vector2) -> bool:
	if hero.hero_id == "rosnar" and slot == "Q" and hero.recast("Q"):
		# Přitáhnout se vyplatí jen za hrdinou a tam, kde to bot ustojí.
		var held: Unit = hero.kit.holding()
		if not held is Hero or bot.retreating or not bot.safe_at(held.pos):
			return false
	if hero.kit.bot_holds(slot):
		return false
	return hero.order_cast(slot, at)


## Kolik schopnost přibližně ubere jednomu soupeři.
func expected(slot: String) -> float:
	var s := hero.skill(slot)
	var out := hero.value(slot, "damage")
	if s.has("hits"):
		out *= s["hits"] * 0.7
	if s.has("again") and hero.hero_id == "ishara":
		out += hero.value(slot, "again") * 0.6
	return out * (0.7 if s["aim"] in ["line", "circle"] else 1.0)


func burst() -> float:
	var out := 0.0
	for s: String in Hero.SLOTS:
		if hero.can_cast(s) and hero.skill(s).has("damage"):
			out += expected(s)
	return out * (1.0 + Items.sum(hero.items, "ability"))


func ready_hits() -> int:
	var n := 0
	for s: String in Hero.SLOTS:
		if hero.can_cast(s) and use_of(s) in ["hit", "ult", "engage", "ultself", "power"]:
			n += 1
	return n


func aim_at(foe: Unit, slot: String) -> Vector2:
	var s := hero.skill(slot)
	var delay: float = s.get("cast", 0.0) + s.get("delay", 0.0)
	if s["aim"] == "line" and s.has("speed"):
		delay += hero.pos.distance_to(foe.pos) / s["speed"]
	var velocity := (foe.pos - foe.prev_pos) * 60.0 if foe.dash_left <= 0.0 else Vector2.ZERO
	var error := Vector2(bot.rng.randfn(), bot.rng.randfn()) * 90.0 * (1.0 - bot.skill)
	return foe.pos + velocity * minf(delay, 0.9) * 0.7 + error


## Dosáhne schopnost na soupeře?
func reaches(slot: String, foe: Unit) -> bool:
	var s := hero.skill(slot)
	var d := hero.pos.distance_to(foe.pos)
	match s["aim"]:
		"line":
			return d < s["range"] * 0.92 and (hero.hero_id in PIERCE or slot == "R" or clear_shot(foe))
		"circle":
			return d < s["range"] + s["radius"] * 0.4
		"cone":
			return d < s["range"] - 25.0
		"foe":
			return hero.edge_distance(foe) < s["range"]
		"self":
			return d < s.get("radius", 400.0) * 0.8
		"dash":
			return d < s["range"] + 60.0
	return false


func clear_shot(foe: Unit) -> bool:
	for u in game.units:
		if u.team == hero.team or u == foe or not u.kind in [Unit.Kind.MINION, Unit.Kind.MONSTER]:
			continue
		var c := Geometry2D.get_closest_point_to_segment(u.pos, hero.pos, foe.pos)
		if c.distance_to(u.pos) < u.radius + 75.0:
			return false
	return true


func hurt_lately(h: Hero, seconds := 2.0) -> bool:
	return game.time - h.hurt_time < seconds


## Doplňkové schopnosti na D a F.
func extra(id: String, at: Vector2, to := Vector2.INF) -> bool:
	var i := hero.extras.find(id)
	return i >= 0 and hero.extra_cd[i] <= 0.0 and hero.order_extra(i, at, to)


## Hodně soupeřových střel letí k botovi, vyplatí se je zastavit a poslat zpátky.
func _incoming() -> int:
	var n := 0
	for s in game.spells:
		if s is LineShot and not s.frozen and s.caster.team != hero.team and s.power > 0.0:
			if s.place().distance_to(hero.pos) < 320.0 and (hero.pos - s.place()).dot((s as LineShot).direction) > 0.0:
				n += 1
	return n


## Orsekova smlouva: zlato dá, jen když by ho cena v životech ohrozila.
func answer() -> void:
	if hero.offer.is_empty() or hero.offer["left"] > 1.6:
		return
	hero.order_answer(hero.hp - hero.offer["price"] < hero.max_hp * 0.35)


## Pomoc spojencům a záchrana sebe. Zkouší se vždy, v boji i mimo něj.
func protect() -> bool:
	if hurt_lately(hero, 1.0) and hero.hp < hero.max_hp * 0.35 and bot.foes_at(hero.pos, 900.0) > 0:
		if extra("dluh", hero.pos) or extra("obnova", hero.pos):
			return true
	for s: String in Hero.SLOTS:
		if not hero.can_cast(s):
			continue
		match use_of(s):
			"help":
				var a := _weakest(hero.skill(s)["range"], 0.75)
				if a and cast(s, a.pos):
					return true
			"helpult":
				var a := hero.kit.ally_at(s, hero.pos)
				if a and a != hero and hurt_lately(a) and a.hp < a.max_hp * 0.75 and bot.foes_at(a.pos, 900.0) > 0 and cast(s, a.pos):
					return true
			"save":
				var a := _weakest(hero.skill(s)["range"], 0.25)
				if a and bot.foes_at(a.pos, 900.0) > 0 and cast(s, a.pos):
					return true
			"helpjump":
				var a := _weakest(hero.skill(s)["range"], 0.6, true)
				if a and not bot.retreating and bot.foes_at(a.pos, 800.0) > 0 and bot.safe_at(a.pos) and cast(s, a.pos):
					return true
			"swap":
				var a := _weakest(hero.skill(s)["range"], 0.22, true)
				if a and hero.hp > hero.max_hp * 0.7 and bot.foes_at(a.pos, 600.0) > bot.foes_at(hero.pos, 600.0) and cast(s, a.pos):
					return true
			"guard":
				if hurt_lately(hero, 1.0) and hero.hp < hero.max_hp * 0.7 and cast(s, hero.pos):
					return true
			"last":
				if hurt_lately(hero, 1.0) and hero.hp < hero.max_hp * 0.65 and bot.foes_at(hero.pos, 700.0) > 0 and cast(s, hero.pos):
					return true
	return false


func _weakest(reach: float, below: float, others := false) -> Hero:
	var best: Hero = null
	for a in game.heroes:
		if a.team != hero.team or not a.alive or a.untargetable or (others and a == hero) or not hurt_lately(a):
			continue
		if a.pos.distance_to(hero.pos) > reach or a.hp > a.max_hp * below:
			continue
		if best == null or a.hp / a.max_hp < best.hp / best.max_hp:
			best = a
	return best


## Útěk před soupeřem: přesun, neviditelnost, zeď za zády.
func escape(foe: Hero, home: Vector2) -> bool:
	if hero.edge_distance(foe) > 750.0:
		return false
	if hero.hp < hero.max_hp * 0.25 and hurt_lately(hero, 1.0) and hero.edge_distance(foe) < 500.0:
		if extra("proud", home) or extra("naklon", foe.pos, foe.pos * 2.0 - hero.pos) or extra("skok", home) or extra("ozvena", home):
			return true
	for s: String in Hero.SLOTS:
		if not hero.can_cast(s):
			continue
		match use_of(s):
			"away":
				# Zpětný ráz odhazuje na opačnou stranu, než kam se míří.
				if cast(s, hero.pos * 2.0 - home if hero.hero_id == "vandal" else home):
					return true
			"stealth":
				if cast(s, hero.pos):
					return true
			"wall":
				if hero.pos.distance_to(foe.pos) > 250.0 and cast(s, hero.pos.lerp(foe.pos, 0.55)):
					return true
			"screen":
				if foe.projectile_speed > 0.0 and cast(s, foe.pos):
					return true
			"engage":
				if hero.skill(s)["aim"] == "dash" and hero.hero_id != "taron" and cast(s, home):
					return true
			"hit":
				var k := hero.skill(s)
				if (k.has("stun") or k.has("root") or k.has("air") or k.has("slow")) and reaches(s, foe) and cast(s, aim_at(foe, s)):
					return true
	return false


## Jeden krok souboje. Vrátí true, když něco seslal.
func fight(foe: Hero) -> bool:
	var d := hero.pos.distance_to(foe.pos)
	var close := hero.in_attack_range(foe)
	if foe.hp < foe.max_hp * 0.45 and foe.hp > hero.damage and extra("sazka", foe.pos):
		return true
	if not close and foe.hp < foe.max_hp * 0.6 and extra("naklon", foe.pos, hero.pos):
		return true
	if _incoming() > 0 and extra("cas", hero.pos, foe.pos):
		return true
	for s: String in ["R", "W", "E", "Q"]:
		if not hero.can_cast(s):
			continue
		match use_of(s):
			"plant":
				if cast(s, hero.pos.lerp(foe.pos, 0.3)):
					return true
			"ult":
				if hero.hero_id == "taron":
					# Záznam se vyplatí, až když je co zopakovat.
					if close and hero.kit.recorded() >= 2 and cast(s, foe.pos):
						return true
					continue
				if hero.hero_id == "kiril" and d < 600.0 and foe.hp < foe.max_hp * 0.8 and cast(s, foe.pos):
					return true
				var many := bot.foes_at(foe.pos, 500.0) >= 2
				if reaches(s, foe) and (foe.hp < foe.max_hp * 0.7 or many) and foe.hp > hero.damage * 1.5 and cast(s, aim_at(foe, s)):
					return true
			"ultself", "power":
				if close and foe.hp > hero.damage * 2.0 and cast(s, foe.pos):
					return true
			"engage":
				if s == "E" and hero.hero_id == "taron" and hero.kit.state == 1:
					continue
				if not close and reaches(s, foe) and bot.safe_at(foe.pos) and cast(s, aim_at(foe, s)):
					return true
				if hero.hero_id == "murgan" and close and cast(s, foe.pos):
					return true
			"stealth":
				if d > 500.0 and d < 1300.0 and cast(s, hero.pos):
					return true
			"hit":
				if reaches(s, foe) and cast(s, aim_at(foe, s)):
					return true
			"trap":
				if d < hero.skill(s)["range"] and cast(s, foe.pos.lerp(hero.pos, 0.3)):
					return true
			"screen":
				if foe.projectile_speed > 0.0 and d < 900.0 and cast(s, foe.pos):
					return true
			"wall":
				# Zeď za ustupujícího soupeře.
				var away := (foe.pos - foe.prev_pos).dot(foe.pos - hero.pos) > 0.0
				if away and d < 500.0 and foe.hp < foe.max_hp * 0.6 and cast(s, foe.pos + (foe.pos - hero.pos).normalized() * 170.0):
					return true
			"switch":
				if hero.kit.state & 1 == 0 and close and cast(s, hero.pos):
					return true
	return false


## Obtěžování na dálku mimo skutečný souboj.
func poke(foe: Hero) -> bool:
	for s: String in Hero.SLOTS:
		if use_of(s) != "hit" or not hero.can_cast(s) or not reaches(s, foe):
			continue
		var marked := hero.hero_id == "dark-horn" and foe.mark_left > 0.0 and s == "Q"
		if marked or bot.rng.randf() < 0.05 + 0.18 * bot.skill:
			return cast(s, aim_at(foe, s))
	return false


## Schopnosti na bestie a vlny minionů.
func spend_on(target: Unit) -> bool:
	if target.kind == Unit.Kind.MONSTER and target.hp <= Extras.power("lov", hero) and target.max_hp > 800.0 and extra("lov", target.pos):
		return true
	for s: String in Hero.SLOTS:
		if not hero.can_cast(s):
			continue
		var use := use_of(s)
		if use == "hit" and target.pos.distance_to(hero.pos) < hero.skill(s)["range"] * 0.85 and cast(s, target.pos):
			return true
		if use == "guard" and hero.hp < hero.max_hp * 0.6 and hurt_lately(hero) and cast(s, hero.pos):
			return true
		if use == "power" and hero.in_attack_range(target) and cast(s, hero.pos):
			return true
	return false


## Volná chvíle: rozhlédnout se, položit past, přehodit zbraň.
func idle() -> bool:
	for s: String in Hero.SLOTS:
		if not hero.can_cast(s):
			continue
		match use_of(s):
			"plant":
				# Strom patří před vlastní věž, kde ho má kdo hlídat.
				if bot.rng.randf() < 0.05 and not hero.at_spawn() and bot.foes_at(hero.pos, 1500.0) == 0 and hero.pos.distance_to(Arena.core_point(hero.team)) > 2500.0:
					return cast(s, hero.pos + bot.forward() * 200.0)
			"scout":
				if bot.rng.randf() < 0.04:
					return cast(s, hero.pos + bot.forward() * 1400.0)
			"trap":
				if bot.rng.randf() < 0.03:
					return cast(s, hero.pos + bot.forward() * bot.rng.randf_range(250.0, 600.0))
			"switch":
				if hero.kit.state & 1 == 1 and not hero.in_combat() and cast(s, hero.pos):
					return true
	return false
