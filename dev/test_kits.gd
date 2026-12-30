extends Node
## Zkouška každé schopnosti a každého předmětu: godot --headless --path . -- --dev --kits
## Hrdina stojí proti soupeři s obrovskými životy, porovnává se skutečný účinek s čísly v HeroData.

var g: Game
var h: Hero                    ## zkoušený hrdina
var foe: Hero
var foe2: Hero
var pal: Hero
var _failed := 0


func _ready() -> void:
	for id: String in HeroData.HEROES:
		_setup(id)
		call("_" + id.replace("-", "_"))
		_drop()
	_items()
	_phases()
	_extras()
	print("Hotovo, chyb: %d" % _failed)
	get_tree().quit(1 if _failed else 0)


func _expect(name_: String, ok: bool, detail: Variant = "") -> void:
	print(("OK    " if ok else "CHYBA ") + name_ + ("" if ok else "  " + str(detail)))
	if not ok:
		_failed += 1


func _drop() -> void:
	remove_child(g)
	g.free()


func _setup(id: String) -> void:
	var who := MatchSetup.fresh()
	var role: int = Hero.ROLES.find(HeroData.of(id)["role"])
	for i in 10:
		who.slots[i]["who"] = MatchSetup.Who.EMPTY
	var other := (role + 1) % 5
	for i: int in [role, other, 5, 6]:
		who.slots[i]["who"] = MatchSetup.Who.BOT
	who.slots[role]["hero"] = id
	who.slots[other]["hero"] = "vandal" if id != "vandal" else "saimon"
	who.slots[5]["hero"] = "dark-horn"
	who.slots[6]["hero"] = "naela"
	g = Game.new()
	add_child(g)
	g.setup(true, who)
	g._next_wave = INF
	h = g.hero_of(0, Hero.ROLES[role])
	pal = g.hero_of(0, Hero.ROLES[other])
	foe = g.hero_of(1, Hero.ROLES[0])
	foe2 = g.hero_of(1, Hero.ROLES[1])
	for x: Hero in [foe, foe2]:
		x.data = x.data.duplicate(true)
		x.data["regen"] = 0.0
		x.data["regen_level"] = 0.0
	for s: String in Hero.SLOTS:
		h.ranks[s] = 1
	_reset()


func _m(s: float, l := 0.0) -> Vector2:
	return Arena.forward(0) * s + Vector2.ONE * sqrt(0.5) * l


func _put(u: Unit, at: Vector2) -> void:
	u.pos = at
	u.prev_pos = at


## Všechny vrátí na výchozí místa a doplní životy.
func _reset(gap := 300.0) -> void:
	for x: Hero in [h, pal, foe, foe2]:
		x.alive = true
		x.untargetable = false
		x.clear_effects()
		x.order_stop()
		x.cast_left = 0.0
		x.cast_slot = ""
		x.queued_slot = ""
		x.max_hp = 100000.0 if x != h else x.max_hp
		x.hp = x.max_hp
		x.attack_cd = 0.0
	for s: String in Hero.SLOTS:
		h.cooldowns[s] = 0.0
	for s in g.spells.duplicate():
		g.end_spell(s)
	_put(h, Vector2.ZERO)
	_put(pal, _m(-250, 200))
	_put(foe, _m(gap))
	_put(foe2, Arena.spawn_point(1))
	h.facing = Arena.forward(0)
	g.look()


func _run(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		g.tick(1.0 / 60.0)


func _lost(u: Unit) -> float:
	return u.max_hp - u.hp


func _close(a: float, b: float, part := 0.02) -> bool:
	return absf(a - b) <= maxf(1.0, absf(b) * part)


## Sešle schopnost na místo a po dané době porovná poškození.
func _cast(slot: String, at: Vector2, wait: float, want := -1.0) -> void:
	want *= 1.0 + h.phase_bonus()
	var name_: String = "%s %s %s" % [h.hero_name, slot, h.data[slot]["name"]]
	var ok := h.order_cast(slot, at)
	_expect(name_ + ": sešle se", ok)
	_run(wait)
	if want >= 0.0:
		_expect(name_ + ": poškození %d" % want, _close(_lost(foe), want), _lost(foe))
	_expect(name_ + ": obnova běží", h.cooldowns[slot] > 0.0, h.cooldowns[slot])


func _v(slot: String, key: String) -> float:
	return h.value(slot, key)


# --- Hrdinové ---

func _dark_horn() -> void:
	_cast("Q", foe.pos, 0.8, 80)
	_reset(500)
	_cast("W", foe.pos, 3.0, 60)
	_reset(500)
	var bolt := LineShot.new(foe, foe.pos, -Arena.forward(0), {"speed": 600.0, "width": 40.0, "range": 900.0}, {"kind": "x"}, func(u: Unit) -> void: g.deal(foe, u, 200.0, "Q"))
	bolt.power = 200.0
	_cast("R", foe.pos, 0.35)
	g.add_spell(bolt)
	_run(0.5)
	_expect("Dark Horn R spolkne střelu", not g.spells.has(bolt) and h.hp == h.max_hp)
	_expect("Dark Horn R zpomalí", is_equal_approx(foe.slow_amount, 0.3) and foe.slow_left > 0.0)
	_run(2.8)
	_expect("Dark Horn R: 180 + 60 % z 200", _close(_lost(foe), 300 * (1.0 + h.phase_bonus())), _lost(foe))
	_reset()
	_cast("E", _m(0, 400), 0.7)
	_expect("Dark Horn E přenese", h.pos.distance_to(_m(0, 400)) < 10.0, h.pos)


func _naela() -> void:
	_cast("Q", foe.pos, 0.7, 75)
	_reset(500)
	_cast("W", foe.pos, 1.0, 65)
	_expect("Naela W vyhodí", foe.air_left > 0.0, foe.air_left)
	_reset(500)
	h.kit.state = 0
	h.cooldowns["Q"] = 0.0
	_cast("R", foe.pos, 0.8)
	_expect("Naela R: jen oni dva", foe.duel == h and h.duel == foe and not g.can_harm(pal, foe) and not g.can_harm(foe2, h) and g.can_harm(h, foe))
	_run(3.0)
	_expect("Naela R: poškození 220", _close(_lost(foe), 220.0, 0.12) and h.duel == null and g.can_harm(pal, foe), _lost(foe))
	_reset()
	h.kit.state = 2
	_cast("Q", foe.pos, 0.7, 75 * 1.35)
	_cast("E", _m(0, 400), 0.6)
	_expect("Naela E přenese", h.pos.distance_to(_m(0, 400)) < 10.0, h.pos)


func _nymera() -> void:
	_cast("Q", foe.pos, 0.8, 70)
	_expect("Nymera: Příliv za schopnost a zásah", h.kit.state == 20, h.kit.state)
	_reset(400)
	_cast("W", h.pos, 0.1)
	_expect("Nymera W štítí", h.shield() >= 60.0, h.shield())
	_reset(500)
	_cast("E", foe.pos, 1.4, 55)
	_expect("Nymera E zpomalí", foe.slow_left > 0.0)
	_reset(300)
	h.kit.tide = 30.0
	h.kit._sync()
	_expect("Nymera R bez Přílivu nejde", not h.order_cast("R", h.pos))
	h.kit.tide = 80.0
	h.kit.streams = 0
	h.kit._sync()
	_cast("R", h.pos, 0.8, 90)
	_expect("Nymera R promění v draka", h.kit.is_beast() and h.skill("Q")["name"] == "Příboj" and h.radius == 80.0 and h.reach() == 350.0)
	_reset(300)
	_cast("Q", foe.pos, 0.6, 80)
	_expect("Nymera Příboj odstrčí", foe.pos.length() > 380.0, foe.pos.length())
	_reset(400)
	_cast("E", _m(0, 400), 0.7)
	_expect("Nymera skluz přenese", h.pos.distance_to(_m(0, 400)) < 30.0 and not h.untargetable, h.pos)
	_reset(400)
	var before := foe.pos.length()
	_expect("Nymera R podruhé sešle proud", h.order_cast("R", foe.pos))
	_run(1.2)
	_expect("Nymera proud zraní, odnese a vrátí ji", _lost(foe) > 100.0 and foe.pos.length() > before + 200.0 and not h.kit.is_beast() and h.radius == 55.0, _lost(foe))
	_reset(400)
	h.kit.tide = 80.0
	h.kit._sync()
	_cast("R", h.pos, 0.8)
	_run(15.0)
	_expect("Nymera se bez Přílivu vrátí", not h.kit.is_beast() and h.kit.state == 0, h.kit.state)


func _ishara() -> void:
	h.kit.state = 0
	_cast("Q", foe.pos, 0.35)
	_run(3.4)
	_expect("Ishara ve dne pálí", _close(_lost(foe), 70 + 36), _lost(foe))
	_reset()
	_cast("Q", foe.pos, 0.5, 70)
	_expect("Ishara v noci zpomaluje", foe.slow_left > 0.0 and is_equal_approx(foe.slow_amount, 0.2))
	_reset(500)
	h.kit.state = 1
	_cast("W", foe.pos, 3.1, 65)
	_reset()
	_cast("E", h.pos, 0.2)
	g.look()
	_expect("Ishara E zneviditelní", h.stealth_left > 0.5 and not g.sees(1, h) and g.sees(0, h))
	_reset(500)
	h.kit.state = 1
	_cast("R", foe.pos, 6.5)
	_expect("Ishara R: obě rány", _lost(foe) >= 280 and _lost(foe) <= 292, _lost(foe))


func _bastin() -> void:
	_reset(200)
	_cast("Q", foe.pos, 0.4, 70)
	_reset(350)
	_cast("E", foe.pos, 0.6, 60)
	_expect("Bastin E odhodí", foe.pos.distance_to(_m(610)) < 30.0, foe.pos.length())
	_reset()
	h.hp = h.max_hp * 0.5
	var before := h.hp
	_cast("W", h.pos, 0.1)
	before = h.hp
	g.deal(foe, h, 100.0)
	_run(0.1)
	_expect("Bastin W vrací 20 %, pasivka brání", _close(before - h.hp, 100 * 0.875 * 0.8, 0.05), before - h.hp)
	_reset()
	_cast("R", h.pos, 0.1)
	h.max_hp = 5000.0
	h.hp = 5000.0
	for i in 4:
		g.deal(foe, h, 50.0, "W")
	g.deal(foe, h, 100.0, "Q")
	_expect("Bastin R zmenší poškození o 20 %", _close(5000.0 - h.hp, 240, 0.03), 5000.0 - h.hp)
	_run(3.8)
	_expect("Bastin R ještě čeká", _lost(foe) == 0.0)
	_run(0.9)
	_expect("Bastin R vrátí 60 % a rázovou vlnu", _close(_lost(foe), (100 + 300 * 0.6) * (1.0 + h.phase_bonus()), 0.03), _lost(foe))
	h.refresh_stats()


func _gromar() -> void:
	_run(8.5)
	_expect("Gromarův kamenný štít", _close(h.shield(), h.max_hp * 0.08), h.shield())
	_reset()
	_cast("Q", foe.pos, 0.8, 65)
	_expect("Gromar Q zpomalí", foe.slow_left > 0.0)
	_reset(400)
	_cast("W", _m(200), 0.4)
	h.order_move(_m(400))
	_run(1.5)
	_expect("Gromarova zeď nepustí", h.pos.dot(Arena.forward(0)) < 200.0 or absf(h.pos.dot(Vector2.ONE * sqrt(0.5))) > 200.0, h.pos)
	_reset(400)
	_cast("E", foe.pos, 0.7, 60)
	_expect("Gromar E odtlačí", foe.pos.length() > 650.0, foe.pos.length())
	_reset(300)
	_cast("R", h.pos, 0.6)
	_expect("Gromar R vyhodí", foe.air_left > 0.0 and _lost(foe) >= 160)
	_run(4.2)
	_expect("Gromar R pálí", _close(_lost(foe), 160 + 80, 0.05), _lost(foe))


func _brenna() -> void:
	_reset(200)
	_expect("Brenna s čepelemi útočí rychleji", is_equal_approx(h.attack_rate(), 0.2))
	_cast("Q", h.pos, 0.1)
	_expect("Brenna s kladivem má větší útok", is_equal_approx(h.attack_damage(foe), h.damage + 12) and h.kit.state & 1 == 1)
	_reset(500)
	_cast("E", foe.pos, 0.8, 60)
	_expect("Brennu řetěz přitáhne", h.edge_distance(foe) < 40.0, h.edge_distance(foe))
	_reset()
	_cast("W", h.pos, 0.1)
	var before := h.hp
	g.deal(foe, h, 100.0)
	_expect("Brenna W zmenší poškození", _close(before - h.hp, 75), before - h.hp)
	_cast("R", h.pos, 0.1)
	_expect("Brenna R má větší dosah a žár", is_equal_approx(h.reach(), 240) and is_equal_approx(h.kit.power(""), 0.1))
	_reset(250)
	foe2.pos = _m(400)
	h.order_attack(foe)
	_run(0.8)
	_expect("Brenna R zasáhne i okolí", _lost(foe2) > 10.0, _lost(foe2))


func _kiril() -> void:
	_reset(180)
	_cast("Q", foe.pos, 0.6, 65 * 1.3)
	_reset()
	_cast("W", h.pos, 0.2)
	g.look()
	_expect("Kiril W zneviditelní", not g.sees(1, h))
	h.stealth_left = 0.0
	_reset(450)
	h.kit.state = 0
	h.kit._idle = -100.0
	_cast("E", foe.pos, 0.35)
	_expect("Kiril E doskočí", h.edge_distance(foe) < 60.0 and _lost(foe) >= 60, [h.edge_distance(foe), _lost(foe)])
	foe.hp = 1.0
	g.deal(h, foe, 5.0)
	_expect("Kiril E se po zabití obnoví", is_equal_approx(h.cooldowns["E"], 2.0))
	_reset(300)
	_put(foe2, _m(600))
	_cast("R", _m(100), 0.4)
	_expect("Kiril R: první vlna 120", _close(_lost(foe), 120 * (1.0 + h.phase_bonus())), _lost(foe))
	_expect("Kiril R zpomalí", foe.slow_left > 0.0 and is_equal_approx(foe.slow_amount, 0.15))
	_run(0.8)
	g.look()
	_expect("Kiril ve vodě není vidět a je rychlejší", not g.sees(1, h) and is_equal_approx(h.speed(), 345 * 1.2), h.speed())
	h.order_attack(foe)
	_run(1.2)
	g.look()
	_expect("Kiril se po útoku ukáže", g.sees(1, h))


func _taron() -> void:
	_reset(200)
	_cast("Q", foe.pos, 0.4, 70)
	_reset()
	h.hp = 300.0
	g.deal(foe, h, 100.0)
	_cast("W", h.pos, 0.1)
	_expect("Taron W vrátí 35 %", _close(h.hp, 235, 0.02), h.hp)
	_reset()
	_cast("E", _m(0, 400), 0.4)
	_expect("Taron E přenese", h.pos.distance_to(_m(0, 400)) < 10.0)
	_expect("Taron E jde stisknout znovu", h.can_cast("E"))
	h.order_cast("E", Vector2.ZERO)
	_run(0.4)
	_expect("Taron se vrátí", h.pos.length() < 10.0, h.pos)
	_reset(200)
	_run(4.2)
	h.order_cast("Q", foe.pos)
	_run(0.4)
	_put(h, _m(0, 900))
	_run(1.0)
	var before := _lost(foe)
	_cast("R", h.pos, 4.6)
	_expect("Taron R zopakuje Sek za 50 %", _close(before, 70 * (1.0 + h.phase_bonus())) and _close(_lost(foe) - before, 35 * (1.0 + h.phase_bonus())), [before, _lost(foe)])
	_reset(200)
	h.kit._attacks = 0
	for i in 3:
		h.kit.on_hit(foe, 100.0)
	_run(0.4)
	_expect("Taronův dvojník zopakuje třetí útok", _close(_lost(foe), 40), _lost(foe))


func _murgan() -> void:
	_reset(180)
	_cast("Q", foe.pos, 0.6, 60)
	_reset()
	_cast("W", h.pos, 0.1)
	g.look()
	_expect("Murgan W ho schová", not g.sees(1, h))
	_reset(400)
	_cast("E", foe.pos, 0.45, 60)
	_expect("Murgan E vyhodí", foe.air_left > 0.0)
	_reset(400)
	_cast("R", foe.pos, 1.2, 150)
	_expect("Murgan R omráčí", foe.stun_left > 0.0)
	_run(1.0)
	_expect("Jáma nikoho nedrží uvnitř", g.pits.size() == 1 and foe.pos.distance_to(_m(400)) >= 320.0, foe.pos.distance_to(_m(400)))
	h.order_move(_m(900))
	var closest := INF
	for i in 300:
		g.tick(1.0 / 60.0)
		closest = minf(closest, h.pos.distance_to(_m(400)))
	_expect("Jáma jde jen obejít", closest >= 280.0 and h.pos.distance_to(_m(900)) < 60.0, [closest, h.pos])
	h.cooldowns["R"] = 0.0
	_expect("U věže jáma nevznikne", not g.pit_allowed(g.tower(1, "mid", 0).pos + Vector2(200, 200), 280.0))
	_expect("V základně jáma nevznikne", not g.pit_allowed(Arena.spawn_point(0), 280.0))
	_run(60.0)
	_expect("Jáma po minutě zmizí", g.pits.is_empty() and g.nav.is_clear(_m(100), _m(700)))
	_reset(300)
	foe.hp = foe.max_hp * 0.3
	_run(0.3)
	_expect("Murgan cítí zraněné", is_equal_approx(h.speed(), 345 * 1.15), h.speed())


func _vandal() -> void:
	foe2.pos = _m(600)
	_cast("Q", foe.pos, 0.8, 60)
	_expect("Vandal Q projde oběma", _close(_lost(foe2), 0.0, 0.0) or _lost(foe2) >= 59, _lost(foe2))
	_reset(600)
	_cast("W", foe.pos + _m(180), 0.9, 50)
	_expect("Vandal W přitáhne", foe.pos.length() > 700.0, foe.pos.length())
	_reset(300)
	_cast("E", foe.pos, 0.6, 40)
	_expect("Vandala E odhodí dozadu", h.pos.distance_to(_m(-450)) < 10.0, h.pos)
	_reset(700)
	var ok := h.order_cast("R", _m(200), _m(700))
	_run(0.35)
	_expect("Vandal R: díra zraní", ok and _close(_lost(foe), 120 * (1.0 + h.phase_bonus())), _lost(foe))
	_put(foe, _m(1300))
	foe.hp = foe.max_hp
	h.order_cast("Q", _m(500))
	_run(1.0)
	_expect("Vandalovo Q proletí dírou a zesílí", _close(_lost(foe), 60 * 1.25 * (1.0 + h.phase_bonus())), _lost(foe))
	h.cooldowns["W"] = 0.0
	foe.hp = foe.max_hp
	_put(foe, _m(700))
	h.order_cast("W", _m(200))
	_run(1.5)
	_expect("Vandalovo W se otevře u druhé díry", _close(_lost(foe), 50 * 1.25 * (1.0 + h.phase_bonus())), _lost(foe))
	_run(6.0)
	_reset()
	h.kit.state = 0
	for i in 4:
		h.kit.on_hit(foe, 0.0)
	_expect("Vandalův čtvrtý výstřel vybuchne", _close(_lost(foe), 25), _lost(foe))


func _saimon() -> void:
	_put(foe2, _m(550))
	g.look()
	_cast("Q", foe.pos, 0.9, 60)
	_expect("Saimon Q se odrazí", _close(_lost(foe2), 42), _lost(foe2))
	_reset(400)
	h.kit.state = 1
	h.order_attack(foe)
	_run(0.8)
	h.order_stop()
	_expect("Saimon vystřelí z obou pistolí", _close(_lost(foe), 55 * 1.5), _lost(foe))
	_reset(400)
	h.kit.state = 0
	_cast("W", h.pos, 0.05)
	h.kit.state = 0
	h.order_move(_m(0, 1000))
	_run(1.2)
	_expect("Saimon W střílí za běhu", _lost(foe) >= 55 and h.pos.length() > 300.0, [_lost(foe), h.pos.length()])
	_reset(300)
	_cast("R", h.pos, 3.3, 270)
	_reset()
	var wall := g.tower(0, "mid", 0).pos
	_put(h, wall + _m(500))
	_cast("E", wall, 0.6)
	_expect("Saimon se přitáhne k věži", h.pos.distance_to(wall) < 330.0, h.pos.distance_to(wall))


func _liora() -> void:
	_run(3.2)
	_expect("Liora stojí a má větší dosah", is_equal_approx(h.reach(), 725), h.reach())
	_reset(400)
	_cast("Q", foe.pos, 0.7, 60)
	_reset()
	_cast("W", _m(2500, 0), 0.3)
	g.look()
	_expect("Liora W odkryje mapu", g.can_see_place(0, _m(1500)))
	_reset(900)
	_cast("E", _m(500), 1.0)
	_put(foe, _m(500))
	_run(0.1)
	_expect("Liora E přikove", foe.root_left > 0.5 and _close(_lost(foe), 50), [foe.root_left, _lost(foe)])
	foe.order_move(_m(1500))
	_run(0.3)
	_expect("Přikovaný se nehne", foe.pos.distance_to(_m(500)) < 5.0)
	_reset(500)
	_cast("R", _m(300), 0.6)
	var tree := g.units.back() as GuardTree
	_expect("Liora zasadí strom", tree != null and tree.max_hp == 900.0 and h.cooldowns["R"] > 149.0 and not h.can_cast("R"))
	_run(0.5)
	_expect("Strom střílí za 40", _close(_lost(foe), 40), _lost(foe))
	tree.age = 600.0
	_run(0.1)
	_expect("Strom časem dosáhne na 1100", is_equal_approx(tree.attack_range, 1100.0), tree.attack_range)
	var gold := foe.gold
	g.deal(foe, tree, 5000.0)
	_expect("Za pokácení je 100 zlata", _close(foe.gold - gold, 100) and not g.units.has(tree) and h.cooldowns["R"] == 150.0, [foe.gold - gold, h.cooldowns["R"]])
	h.cooldowns["R"] = 0.0
	_put(h, Arena.core_point(1) - _m(1500))
	_expect("U soupeřovy základny strom nevyroste", not h.order_cast("R", h.pos))


func _ramona() -> void:
	_cast("Q", foe.pos, 0.6, 60)
	_expect("Ramona Q zpomalí", foe.slow_left > 0.0)
	_reset()
	pal.hp -= 1000.0
	_cast("W", pal.pos, 0.3)
	_expect("Ramona W léčí a dá štít", _close(_lost(pal), 950, 0.005) and _close(pal.shield(), 50), [_lost(pal), pal.shield()])
	_reset()
	_cast("E", foe.pos, 0.6)
	_expect("Ramona E omráčí na mumii", foe.stun_left > 0.5 and foe.mummy_left > 0.5)
	pal.role = "AD carry"
	_reset()
	pal.hp -= 1000.0
	_cast("R", pal.pos, 1.3)
	_expect("Ramona R posílí střelce", _close(pal.shield(), 150) and is_equal_approx(pal.boost("speed"), 0.1) and _lost(pal) < 985, [pal.shield(), _lost(pal)])


func _dexa() -> void:
	_reset(200)
	_cast("Q", foe.pos, 0.4, 60)
	_expect("Dexa Q omráčí", foe.stun_left > 0.3)
	_reset(700)
	_cast("W", foe.pos, 0.3)
	g.add_spell(HomingShot.new(foe, h, 100.0))
	_run(0.8)
	_expect("Dexina hradba zastaví střelu", h.hp == h.max_hp, h.hp)
	_reset()
	_put(pal, _m(-500))
	_cast("E", pal.pos, 0.6)
	_expect("Dexa E skočí ke spojenci a dá štíty", h.pos.distance_to(pal.pos) < 160.0 and _close(pal.shield(), 60) and _close(h.shield(), 60), h.pos.distance_to(pal.pos))
	_reset(300)
	_cast("R", h.pos, 0.5, 130)
	_expect("Dexa R omráčí a chrání", foe.stun_left > 0.5 and is_equal_approx(pal.boost("guard"), 0.3))
	_reset()
	_put(pal, _m(-200))
	h.facing = Arena.forward(0)
	g.deal(foe, pal, 100.0)
	_expect("Spojenec za Dexou má o 10 % menší poškození", _close(_lost(pal), 90), _lost(pal))


func _orsek() -> void:
	_cast("Q", foe.pos, 0.6, 65)
	_reset()
	h.gold = 0.0
	pal.hp -= 1000.0
	_cast("W", pal.pos, 0.3)
	_expect("Orsek W dá štít a sobě zlato", _close(pal.shield(), 60) and h.gold >= 10.0, [pal.shield(), h.gold])
	_run(3.0)
	_expect("Půjčka vyléčí, když štít vydrží", _close(_lost(pal), 960, 0.007), _lost(pal))
	_reset()
	var here := pal.pos
	_cast("E", pal.pos, 0.4)
	_expect("Orsek si vymění místo", h.pos.distance_to(here) < 30.0 and pal.pos.length() < 30.0, h.pos)
	_reset()
	foe.gold = 500.0
	h.gold = 0.0
	_cast("R", foe.pos, 0.3)
	_expect("Orsek nabídne smlouvu", not foe.offer.is_empty())
	foe.order_answer(true)
	_expect("Soupeř zaplatí 150 zlata", _close(foe.gold, 350, 0.01) and h.gold >= 150.0 and _lost(foe) == 0.0, [foe.gold, h.gold])
	_reset()
	_cast("R", foe.pos, 2.8)
	_expect("Kdo nevybere, ztratí 220 životů", _close(_lost(foe), 220, 0.001) and foe.offer.is_empty(), _lost(foe))
	_reset()
	foe.gold = 0.0
	_cast("R", foe.pos, 0.3)
	foe.order_answer(true)
	_expect("Bez zlata platí životy", _close(_lost(foe), 220, 0.001), _lost(foe))


func _rosnar() -> void:
	_run(0.1)
	_cast("Q", foe.pos, 0.7, 60)
	_expect("Rosnar Q znehybní", foe.root_left > 0.3, foe.root_left)
	_expect("Rosnar se může přitáhnout", h.recast("Q") and h.order_cast("Q", foe.pos))
	_run(0.8)
	_expect("Rosnar se přitáhl", h.pos.distance_to(foe.pos) < h.radius + foe.radius + 40.0 and not h.recast("Q") and h.cooldowns["Q"] > 5.0, h.pos.distance_to(foe.pos))
	_reset()
	_cast("Q", foe.pos, 2.4)
	_expect("Po 1,5 s už se přitáhnout nejde", not h.order_cast("Q", foe.pos))
	_reset(200)
	_run(0.1)
	_expect("Rosnar má dvoje ostny", h.kit.charges("W") == 2, h.kit.charges("W"))
	_cast("W", h.pos, 0.4, 50)
	_expect("Rosnar W zpomalí o polovinu", is_equal_approx(foe.slow_amount, 0.5) and foe.slow_left > 0.9, [foe.slow_amount, foe.slow_left])
	_expect("Druhé ostny hned", h.order_cast("W", h.pos) and h.kit.charges("W") <= 1)
	_run(0.3)
	_expect("Třetí ostny až po obnově", h.kit.charges("W") == 0 and not h.can_cast("W"), h.kit.charges("W"))
	_run(12.0)
	_expect("Ostny se samy doplňují", h.kit.charges("W") == 1 and h.cooldowns["W"] > 0.0, [h.kit.charges("W"), h.cooldowns["W"]])
	_reset()
	_expect("Rosnar E chce dva soupeře", not h.order_cast("E", foe.pos))
	_put(foe2, _m(300, 200))
	g.look()
	_cast("E", foe.pos, 0.5)
	_expect("Svázaní sami od sebe netrpí", _lost(foe) == 0.0, _lost(foe))
	_put(foe2, _m(300, 620))
	_run(0.4)
	_expect("Svázaní se trhnou k sobě", foe.pos.distance_to(foe2.pos) < 220.0 and _close(_lost(foe), 50.0 * (1.0 + h.phase_bonus())) and _close(_lost(foe2), 50.0 * (1.0 + h.phase_bonus())), [foe.pos.distance_to(foe2.pos), _lost(foe)])
	_reset()
	h.kit.reset()
	_expect("Zahrada bez ostnů nevykvete", not h.order_cast("R", h.pos))
	h.kit.state = 2
	h.order_cast("W", h.pos)
	_run(0.3)
	_put(h, _m(0, 300))
	h.order_cast("W", h.pos)
	_run(0.3)
	var before := _lost(foe)
	_cast("R", h.pos, 1.0)
	_expect("Zahrada: první květ celý, druhý poloviční", _close(_lost(foe) - before, 150.0 * (1.0 + h.phase_bonus())) and foe.root_left > 0.1, [_lost(foe) - before, foe.root_left])
	_reset()
	var last := h.respawn_left
	g.deal(foe, h, 9999999.0)
	last = h.respawn_left
	_put(pal, h.pos)
	_run(3.2)
	_expect("Semínko zkrátí oživení o 30 %", absf(h.respawn_left - (last * 0.7 - 3.2)) < 0.1, [last, h.respawn_left])


# --- Předměty ---

func _give(who: Hero, list: Array) -> void:
	who.items.assign(list)
	who.refresh_stats()


func _items() -> void:
	_setup("taron")
	h.gold = 100000.0
	_expect("Mimo základnu se nekoupí", not h.buy("hrot"))
	_put(h, Arena.spawn_point(0))
	for id: String in Items.ALL:
		h.items.clear()
		h.potions = 0
		h.gold = 100000.0
		var before := [h.max_hp, h.damage, h.base_speed]
		var ok := h.buy(id) and id in h.items and is_equal_approx(h.gold, 100000.0 - Items.ALL[id]["price"])
		var at := h.items.find(id)
		ok = ok and h.sell(at) and h.items.is_empty() and is_equal_approx(h.gold, 100000.0 - Items.ALL[id]["price"] + floorf(Items.ALL[id]["price"] * 0.6))
		h.refresh_stats()
		_expect("Koupit a prodat: %s" % Items.ALL[id]["name"], ok and Items.describe(id).size() > 0, h.gold)
	h.items.clear()
	h.gold = 3000.0
	h.buy("hrot")
	h.buy("hnev")
	_expect("Základní předmět se započte do ceny", h.items == (["hnev"] as Array[String]) and is_equal_approx(h.gold, 200.0), [h.items, h.gold])
	h.gold = 100000.0
	_expect("Stejný velký předmět podruhé nejde", not h.buy("hnev"))
	h.buy("boty")
	h.buy("boty-vetru")
	_expect("Jen jedny boty", not h.buy("kovane-boty") and "boty-vetru" in h.items)
	for i in 7:
		h.buy("lektvar")
	_expect("Lektvarů nejvýš pět na jednom místě", h.potions == 5 and h.items.size() == 3, h.potions)
	for id: String in ["krystal", "plat", "plast", "stripek"]:
		h.buy(id)
	_expect("Nejvýš šest předmětů", h.items.size() == 6, h.items)
	_expect("Povýšit jde i s plným inventářem", h.buy("hradba") and h.items.size() == 6)
	_put(h, Vector2.ZERO)
	h.hp = 200.0
	h.use_item(h.items.find("lektvar"))
	_run(12.1)
	_expect("Lektvar léčí 120 za 12 s", _close(h.hp, 200 + 120 + 2.6 * 12.1, 0.05), h.hp)

	_setup_fight()
	_give(foe, ["hradba"])
	foe.max_hp = 100000.0
	foe.hp = foe.max_hp
	g.deal(h, foe, 160.0)
	_expect("60 armoru zmenší útok na 62,5 %", _close(_lost(foe), 100), _lost(foe))
	foe.hp = foe.max_hp
	g.deal(h, foe, 100.0, "Q")
	_expect("Armor nebrání schopnostem", _close(_lost(foe), 100), _lost(foe))
	_give(foe, ["zavoj"])
	_give(h, ["klic"])
	foe.max_hp = 100000.0
	foe.hp = foe.max_hp
	g.deal(h, foe, 100.0, "Q")
	_expect("Magic resist proti Klíči prázdnoty", _close(_lost(foe), 100 * 1.2 / 1.39), _lost(foe))
	_give(foe, [])
	foe.max_hp = 100000.0
	foe.hp = foe.max_hp
	_give(h, ["hnev"])
	h.hp = 100.0
	g.deal(h, foe, 100.0)
	_expect("Kovářův hněv vrací 12 % útoků", _close(h.hp, 112), h.hp)
	_give(h, ["srdce-hvezdy"])
	h.hp = 100.0
	g.deal(h, foe, 100.0, "Q")
	_expect("Srdce hvězdy vrací 10 % ze schopností", _close(h.hp, 113.8), h.hp)
	_give(h, ["rozparac"])
	foe.hp = 1000.0
	g.strike(h, foe, 50.0)
	_expect("Rozpárač ubere 3 % životů", _close(foe.hp, 920), foe.hp)
	_give(h, ["kolo", "rozsudek"])
	foe.hp = foe.max_hp
	for i in 1000:
		g.deal(h, foe, 10.0)
	_expect("Kritické zásahy vychází na 50 % za dvojnásobek", _close(_lost(foe), 15000, 0.06), _lost(foe))
	_give(h, [])
	_give(foe, ["krunyr"])
	h.hp = h.max_hp
	foe.max_hp = 100000.0
	foe.hp = foe.max_hp
	g.deal(h, foe, 150.0)
	_expect("Trnový krunýř vrátí 15 %", _close(_lost(h), 15), _lost(h))
	_give(foe, ["stit"])
	foe.max_hp = 100000.0
	foe.hp = foe.max_hp
	_put(foe, _m(200))
	h.order_cast("Q", foe.pos)
	_run(0.4)
	_expect("Štít prázdnoty zruší schopnost", _lost(foe) == 0.0 and foe.ward_cd > 39.0, _lost(foe))
	h.cooldowns["Q"] = 0.0
	h.order_cast("Q", foe.pos)
	_run(0.4)
	_run(1.0)
	h.cooldowns["Q"] = 0.0
	h.order_cast("Q", foe.pos)
	_run(0.4)
	_expect("Druhou schopnost už ne", _lost(foe) > 0.0, _lost(foe))
	_give(foe, ["kotva"])
	_run(0.3)
	_expect("Kotva tíhy zpomalí okolí", is_equal_approx(h.speed(), 345 * 0.9), h.speed())
	_give(foe, [])
	_give(pal, ["roh", "svetlo"])
	_run(0.3)
	_expect("Roh stáda dá spojencům armor a rychlost", is_equal_approx(h.armor(), 10.0) and is_equal_approx(h.speed(), 345 * 1.05), [h.armor(), h.speed()])
	foe.hp = foe.max_hp
	g.deal(h, foe, 100.0)
	_expect("Světlo Solvarisu dá +6 % poškození", _close(_lost(foe), 106), _lost(foe))
	# Mince
	pal.gold = 0.0
	_put(pal, _m(-300))
	for i in 2:
		var m := Minion.new()
		m.setup(g, 1, _m(-200))
		m.configure("melee", 0, 0.0)
		g.add_unit(m)
		g.deal(h, m, 9999.0)
	var coins := g.spells.filter(func(s: Spell) -> bool: return s is Trap)
	_expect("Z každého druhého miniona padne mince", coins.size() == 1, coins.size())
	_put(pal, _m(-200))
	_run(0.5)
	_expect("Support minci sebere", pal.gold >= 20.0, pal.gold)
	# Návrat
	_put(h, _m(-500))
	h.order_recall()
	_run(4.0)
	g.deal(foe, h, 10.0)
	_run(4.5)
	_expect("Rána návrat přeruší", h.pos.distance_to(_m(-500)) < 50.0, h.pos)
	h.order_recall()
	_run(8.1)
	_expect("Návrat trvá 8 s", h.at_spawn(), h.pos)
	_drop()


func _setup_fight() -> void:
	_drop()
	_setup("taron")


func _phases() -> void:
	for d: Array in [["kiril", 1, 1.06], ["kiril", 7, 1.0], ["taron", 7, 1.06], ["taron", 13, 1.0], ["vandal", 13, 1.12], ["vandal", 6, 1.0]]:
		_setup(d[0])
		h.level = d[1]
		foe.level = d[1]
		g.deal(h, foe, 1000.0, "Q")
		_expect("%s na úrovni %d má ×%.2f" % d, _close(_lost(foe), 1000 * d[2], 0.001), _lost(foe))
		_drop()


	for d: Array in [[8, 7, 1.0], [9, 6, 1.15], [18, 7, 1.25], [7, 10, 0.85]]:
		_setup("gromar")
		h.level = d[0]
		foe.level = d[1]
		var expected: float = 1000.0 * (1.0 + h.phase_bonus()) * d[2]
		g.deal(h, foe, 1000.0, "Q")
		_expect("Úroveň %d proti %d" % [d[0], d[1]], _close(_lost(foe), expected, 0.001), [_lost(foe), expected])
		_drop()


func _extras() -> void:
	_setup("taron")
	var go := func(id: String, at: Vector2) -> bool:
		h.extras[0] = id
		h.extra_cd[0] = 0.0
		return h.order_extra(0, at)
	_expect("Skok prostorem", go.call("skok", _m(0, 900)) and h.pos.distance_to(_m(0, 400)) < 5.0 and h.extra_cd[0] == 300.0, h.pos)
	_expect("Během obnovy znovu nejde", not h.order_extra(0, Vector2.ZERO))
	_reset()
	h.trail.clear()
	h.order_move(_m(0, 2000))
	_run(4.0)
	var now := h.pos
	go.call("ozvena", Vector2.ZERO)
	_expect("Návrat ozvěny o 3 s zpět", absf(h.pos.distance_to(now) - 3.0 * 345.0) < 60.0, h.pos.distance_to(now))
	_reset()
	_expect("Dluh se spustí", go.call("dluh", h.pos))
	h.max_hp = 1000.0
	h.hp = 1000.0
	g.deal(foe, h, 400.0)
	_expect("Dluh zatím životy nebere", h.hp == 1000.0 and h.debt == 400.0)
	_run(3.1)
	h.forgive()
	_run(5.2)
	_expect("Dluh se splatí, asistence odpustí půlku", h.hp > 780.0 and h.hp < 860.0 and h.debt == 0.0, [h.hp, h.debt])
	go.call("dluh", h.pos)
	h.hp = 100.0
	g.deal(foe, h, 900.0)
	_run(4.0)
	_expect("Na dluh se dá umřít a zabití patří soupeři", not h.alive and foe.kills == 1, [h.alive, foe.kills])
	h.refresh_stats()
	_reset()
	_expect("Sázka označí", go.call("sazka", foe.pos) and h.bet_on == foe and h.extra_cd[0] == 150.0)
	g.deal(h, foe, 100.0, "Q")
	var plain := 100.0 * (1.0 + h.phase_bonus())
	_expect("Sázka přidá 8 %", _close(_lost(foe), 100.0 * (1.08 + h.phase_bonus()), 0.005), [_lost(foe), plain])
	_run(10.1)
	_expect("Prohraná Sázka má 300 s", h.bet_on == null and h.extra_cd[0] > 289.0 and h.extra_cd[0] <= 291.0, h.extra_cd[0])
	go.call("sazka", foe.pos)
	g.deal(pal, foe, 9999999.0)
	_expect("Sázka je po pádu soupeře hned zpátky", h.extra_cd[0] == 0.0)
	_reset(700)
	var bolt := LineShot.new(foe, _m(400), -Arena.forward(0), {"speed": 600.0, "width": 40.0, "range": 900.0}, {"kind": "x"}, func(u: Unit) -> void: g.deal(foe, u, 200.0, "Q"))
	g.add_spell(bolt)
	h.extras[0] = "cas"
	h.extra_cd[0] = 0.0
	_expect("Zastavený čas se sešle", h.order_extra(0, _m(300), _m(600)))
	_run(1.5)
	_expect("Střela stojí", bolt.frozen and h.hp == h.max_hp and bolt.pos.distance_to(_m(400)) < 30.0, bolt.pos)
	_run(1.5)
	_expect("Střela letí zpátky a zraní soupeře", _close(_lost(foe), 200.0 * (1.0 + h.phase_bonus()), 0.03) and h.hp == h.max_hp, _lost(foe))
	_reset(300)
	h.extras[0] = "naklon"
	h.extra_cd[0] = 0.0
	h.order_extra(0, _m(300), _m(300, 500))
	_run(1.0)
	_expect("Náklon unáší do strany", foe.pos.distance_to(_m(300, 180)) < 15.0, foe.pos)
	_reset()
	h.extras[0] = "stopa"
	h.extra_cd[0] = 0.0
	h.order_extra(0, Arena.lane_point("top", 0, 3000.0), Arena.lane_point("top", 0, 5000.0))
	var trace: Spell = g.spells.back()
	var from := trace.place()
	_run(3.0)
	_expect("Falešná stopa běží", trace is Decoy and from.distance_to(trace.place()) > 700.0, from.distance_to(trace.place()))
	_run(5.1)
	_expect("Falešná stopa po 8 s zmizí", not g.spells.has(trace))
	_reset()
	pal.hp -= 1000.0
	go.call("obnova", h.pos)
	_expect("Obnova léčí i spojence", _close(_lost(pal), 916), _lost(pal))
	go.call("proud", h.pos)
	_expect("Proud zrychlí", is_equal_approx(h.speed(), 345 * 1.25), h.speed())
	_reset()
	_expect("Lov na hrdinu nejde", not go.call("lov", foe.pos) and h.extra_cd[0] == 0.0)
	var m := Minion.new()
	m.setup(g, 1, _m(200, 100))
	m.configure("siege", 0, 0.0)
	g.add_unit(m)
	g.look()
	_expect("Lov zraní miniona", go.call("lov", m.pos) and _close(_lost(m), 440), _lost(m))
	_drop()
