extends Node
## Zkoušky bez hráče. Spouští se jen z příkazové řádky:
##   godot --headless --path . -- --dev --sim=1      celý zápas pěti botů proti pěti
##   godot --headless --path . -- --dev --bake       obrázek terénu (assets/teren.png) po změně tvaru mapy
##   godot --headless --path . -- --dev --check      kontrola pravidel
##   godot --path . -- --dev --input                 myš a klávesy (potřebuje okno)
##   godot --path . --write-movie /tmp/v.avi --fixed-fps 30 -- --dev --video=1  krátká ukázka
##   godot --path . -- --dev --shots=/tmp/obrazky    snímky ze hry

var main: Node3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sim="):
			_simulate(int(a.trim_prefix("--sim=")))
		elif a.begins_with("--lead="):
			_lead(int(a.trim_prefix("--lead=")))
		elif a == "--duels":
			_duels()
		elif a == "--trace":
			_trace()
		elif a == "--bake":
			_bake()
		elif a == "--kits":
			add_child(load("res://dev/test_kits.gd").new())
		elif a == "--icons":
			add_child(load("res://dev/item_icons.gd").new())
		elif a.begins_with("--look="):
			_gallery(a.trim_prefix("--look="))
		elif a.begins_with("--monsters="):
			_monsters(a.trim_prefix("--monsters="))
		elif a == "--duel":
			_duel()
		elif a.begins_with("--compare="):
			_compare(a.get_slice("=", 1))
		elif a == "--check":
			_check()
		elif a.begins_with("--shots="):
			_shots(a.trim_prefix("--shots="))
		elif a.begins_with("--find="):
			_find_fight(int(a.trim_prefix("--find=")))
		elif a.begins_with("--video="):
			_video(int(a.trim_prefix("--video=")))
		elif a == "--net-host" or a == "--net-join":
			add_child(load("res://dev/test_net.gd").new())
		elif a == "--ukazka":
			add_child(load("res://dev/ukazka.gd").new())
		elif a == "--input":
			_input_check()
		elif a.begins_with("--novinky="):
			var film: Node = load("res://dev/novinky.gd").new()
			film.dir = a.get_slice("=", 1)
			film.main = main
			add_child(film)
		elif a.begins_with("--effects="):
			_effects(a.get_slice("=", 1))


## Bez obsazení hrají náhodní hrdinové.
func _new_game(who: MatchSetup = null) -> Game:
	var g := Game.new()
	main.add_child(g)
	g.rng.seed = randi()
	g.setup(true, who)
	g.running = false
	return g


func _bake() -> void:
	const SIZE := 1024
	var raw := PackedByteArray()
	raw.resize(SIZE * SIZE * 4)
	for y in SIZE:
		for x in SIZE:
			var d := Arena.distances((Vector2(x + 0.5, y + 0.5) / SIZE - Vector2(0.5, 0.5)) * Arena.GROUND)
			var k := (y * SIZE + x) * 4
			for i in 4:
				raw[k + i] = clampi(roundi((d[i] / Nav.RANGE * 0.5 + 0.5) * 255.0), 0, 255)
	Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, raw).save_png(Nav.TERRAIN)
	print("Terén uložen")
	get_tree().quit()


func _simulate(seed_: int) -> void:
	seed(seed_)
	var who := MatchSetup.fresh()
	for s in who.slots:
		s["who"] = MatchSetup.Who.BOT
	var want := OS.get_environment("HERO")      # HERO=rosnar dá modrým určitého hrdinu
	if want != "":
		who.slots[Hero.ROLES.find(HeroData.of(want)["role"])]["hero"] = want
	var g := _new_game(who)
	g.rng.seed = seed_
	for i in g.heroes.size():
		var c := Bot.new(g, g.heroes[i], seed_ * 100 + i)
		c.skill = 0.5
		# SOLO=tým: hráči toho týmu hrají každý sám za sebe.
		c.solo = OS.get_environment("SOLO") == str(g.heroes[i].team) and OS.has_environment("SOLO")
		g.controllers.append(c)
	g.announcement.connect(func(text: String, _c: Color) -> void:
		if not text.begins_with("Padla") and not text.ends_with("padl") and not text.contains("kill"):
			print("  %5.1f %s" % [g.time / 60.0, text]))
	g.running = true
	# Poloviční počet kroků stačí a zkouška trvá polovinu času.
	var step := 1.0 / 30.0
	var most := 0
	var mark := 300.0
	var from := Time.get_ticks_msec()
	while g.running and g.time < 3600.0:
		g.tick(step)
		most = maxi(most, g.units.size())
		if g.time >= mark:
			mark += 300.0
			_report(g)
	_report(g)
	print("SIM %d: vítěz %d, čas %.1f min, výtrysky %s, nejvíc jednotek %d, krok %.2f ms" % [seed_, g.winner, g.time / 60.0,
		g.vent_power, most, (Time.get_ticks_msec() - from) / (g.time / step)])
	get_tree().quit(0 if g.winner >= 0 else 1)


func _report(g: Game) -> void:
	var line := "  %2d min, věže %d/%d:" % [int(g.time / 60.0), _towers(g, 0), _towers(g, 1)]
	for h in g.heroes:
		line += " %s%s L%d %d-%d-%d m%d z%d" % ["| " if h == g.heroes[5] else "", h.role.left(3), h.level, h.kills, h.deaths, h.assists, h.minion_kills, roundi(h.gold)]
	print(line)


func _towers(g: Game, team: int) -> int:
	var n := 0
	for s in g.structures:
		if s.team == team and s.alive:
			n += 1
	return n


var _failed := 0


func _expect(name_: String, ok: bool, detail := "") -> void:
	print(("OK    " if ok else "CHYBA ") + name_ + ("" if ok else "  " + detail))
	if not ok:
		_failed += 1


func _run(g: Game, seconds: float) -> void:
	for i in int(seconds * 60.0):
		g.tick(1.0 / 60.0)


## Bod na střední linii: s od řeky k rudé základně, l do strany.
func _m(s: float, l := 0.0) -> Vector2:
	return Arena.forward(0) * s + Vector2.ONE * sqrt(0.5) * l


func _dummy(g: Game, at: Vector2, type := "siege") -> Minion:
	var m := Minion.new()
	m.setup(g, 1, at)
	m.configure(type, 0, 0.0)
	m.base_speed = 0.0
	m.damage = 0.0
	g.add_child(m)
	g.units.append(m)
	return m


func _place(h: Hero, at: Vector2) -> void:
	h.pos = at
	h.prev_pos = at


func _check() -> void:
	var who := MatchSetup.fresh()
	for i: int in [2, 7]:
		who.slots[i]["hero"] = "dark-horn"
	who.slots[1]["hero"] = "kiril"
	var g := _new_game(who)
	g._next_wave = INF
	var a := g.hero_of(0, "Midlaner")
	var b := g.hero_of(1, "Midlaner")

	_place(a, Vector2.ZERO)
	a.order_move(_m(330))
	_run(g, 1.05)
	_expect("Pohyb 330 jednotek za sekundu", a.pos.distance_to(_m(330)) < 2.0, str(a.pos))
	a.order_move(_m(-3000))
	_run(g, 12.0)
	_expect("Obejde vlastní věž", a.pos.distance_to(_m(-3000)) < 5.0, str(a.pos))
	a.order_move(Vector2(-9900, 0))
	_run(g, 14.0)
	_expect("Nevyjde z mapy", Arena.distance(a.pos) < 1.0, str(a.pos))

	_place(a, Vector2.ZERO)
	a.order_stop()
	var m := _dummy(g, _m(400))
	m.hp = 60.0
	a.gold = 0.0
	a.order_attack(m)
	_run(g, 0.9)
	_expect("Útok ubere 50", is_equal_approx(m.hp, 10.0), str(m.hp))
	_run(g, 1.6)
	_expect("Last hit dá zlato", absf(a.gold - 60.0) < 20.0 and a.minion_kills == 1, str(a.gold))
	_expect("Zkušenosti za miniona poblíž", a.xp == 90.0, str(a.xp))
	var m2 := _dummy(g, _m(300))
	g.deal(null, m2, 9999.0)
	_expect("Bez last hitu jen zkušenosti", absf(a.gold - 60.0) < 20.0 and a.xp == 180.0, "%s %s" % [a.gold, a.xp])

	_expect("R se na 1. úrovni naučit nedá", not a.can_rank_up("R"))
	a.gain_xp(20000.0)
	_expect("Nejvyšší úroveň je 18", a.level == 18 and a.points == 18, str(a.level))
	_expect("Životy na 18. úrovni", is_equal_approx(a.max_hp, 540.0 + 95.0 * 17), str(a.max_hp))
	for s: String in ["Q", "W", "E", "R"]:
		for i in 6:
			a.rank_up(s)
	_expect("Stupně schopností 5/5/5/3", a.ranks == {"Q": 5, "W": 5, "E": 5, "R": 3} and a.points == 0, str(a.ranks))
	a.ranks = {"Q": 1, "W": 1, "E": 1, "R": 1}

	var t := _dummy(g, _m(600))
	t.max_hp = 5000.0
	t.hp = 5000.0
	a.order_cast("Q", t.pos)
	_run(g, 1.0)
	_expect("Q ubere 80", is_equal_approx(t.hp, 4920.0), str(t.hp))
	_expect("Q má obnovu 6 s", absf(a.cooldowns["Q"] - 5.23) < 0.05, str(a.cooldowns["Q"]))
	t.hp = 5000.0
	a.order_cast("W", t.pos)
	_run(g, 0.8)
	_expect("W zpomalí o 25 % a označí", is_equal_approx(t.slow_amount, 0.25) and t.slow_left > 0.0 and t.mark_left > 0.0)
	_run(g, 2.2)
	_expect("W ubere celkem 60", is_equal_approx(t.hp, 4940.0), str(t.hp))
	a.cooldowns["Q"] = 0.0
	t.hp = 5000.0
	a.order_cast("Q", t.pos)
	_run(g, 1.0)
	_expect("Q odpálí značku", is_equal_approx(t.hp, 5000.0 - 80.0 - a.kit.mark_damage()), str(t.hp))
	t.hp = 5000.0
	var side := _dummy(g, _m(600, 250))
	side.hp = 700.0
	a.order_cast("R", t.pos)
	_run(g, 1.3)
	_expect("R zpomalí o 30 %", side.slow_left > 0.0 and is_equal_approx(side.slow_amount, 0.3), str(side.slow_amount))
	_run(g, 2.2)
	_expect("R ubere 180", is_equal_approx(t.hp, 4820.0), str(t.hp))
	var from := a.pos
	a.order_cast("E", a.pos + _m(0, 400))
	_expect("E skryje", a.untargetable)
	_run(g, 0.6)
	_expect("E přenese", not a.untargetable and absf(a.pos.distance_to(from) - 400.0) < 5.0, str(a.pos))

	var outer := g.tower(1, "mid", 0)
	_expect("Druhá věž je chráněná první", g.tower(1, "mid", 1).invulnerable and not outer.invulnerable)
	_expect("Jádro je chráněné", g.cores[1].invulnerable)
	_place(b, Arena.spawn_point(1))
	b.hp = 1.0
	a.gold = 0.0
	g.deal(a, b, 5.0)
	_expect("First blood dá 300 + 100", not b.alive and a.kills == 1 and absf(a.gold - 400.0) < 20.0, str(a.gold))
	_run(g, 8.2)
	_expect("Soupeř se oživí", b.alive and b.hp == b.max_hp)
	# Série: druhé až čtvrté zabití do 10 s, páté do 30 s, pak se počítá znovu.
	a.last_kill_time = g.time
	var paid := []
	for wait: float in [9.0, 9.0, 9.0, 29.0, 1.0, 11.0]:
		g.time += wait
		b.alive = true
		b.hp = 1.0
		a.gold = 0.0
		g.deal(a, b, 5.0)
		paid.append(snappedf(a.gold, 10.0))
	_expect("Double až penta kill a nová série", paid == [350.0, 400.0, 450.0, 600.0, 300.0, 300.0], str(paid))
	b.alive = true
	b.hp = b.max_hp
	_place(a, _m(1000))
	a.hp = a.max_hp
	_run(g, 2.0)
	_expect("Věž střílí na hrdinu", a.hp < a.max_hp - 100.0, str(a.hp))
	for u in g.units.duplicate():
		if u is Minion:
			g.units.erase(u)
	_place(a, Vector2.ZERO)
	_place(b, _m(1190))
	g.look()
	_expect("Soupeř v dohledu je vidět", g.sees(0, b) and g.sees(1, a))
	_place(b, _m(1210))
	g.look()
	_expect("Soupeř za dohledem není vidět", not g.sees(0, b))
	b.items = ["hrot"] as Array[String]
	_run(g, 0.15)
	_expect("Neviděnému soupeři se předměty neodkryjí", b.seen_items.is_empty())
	_place(b, _m(1100))
	_run(g, 0.15)
	_expect("Viděnému soupeři se předměty odkryjí", b.seen_items == b.items)
	_place(b, _m(4000, 0))
	g.look()
	b.order_stop()
	b.items.append("plat")
	_run(g, 0.15)
	_expect("Po zmizení zůstanou poslední viděné", b.seen_items == (["hrot"] as Array[String]), str(b.seen_items))
	_place(a, Vector2.ZERO)
	_place(b, _m(1210))
	g.look()
	_expect("Věže jsou vidět vždy", g.sees(0, g.tower(1, "bot", 2)))
	_check_map(g)
	_check_jungle(g, a, b)
	print("Hotovo, chyb: %d" % _failed)
	get_tree().quit(1 if _failed else 0)


func _check_map(g: Game) -> void:
	var count := [0, 0]
	for s in g.structures:
		count[s.team] += 1
	_expect("11 věží a jádro na tým", count == [12, 12], str(count))
	# Do všech důležitých míst vede cesta z obou základen.
	var places := [Arena.at(Arena.VENT), Arena.at(Arena.LEKRON) + Vector2(400, 400)]
	for c in g.jungle.camps:
		places.append(c["pos"])
	for l: String in Arena.LANES:
		places.append(Arena.lane_point(l, 0, Arena.lane_length(l) * 0.5))
	var lost := 0
	for p: Vector2 in places:
		for team in 2:
			var from := Arena.spawn_point(team)
			var path := g.nav.path(from, p)
			var before := from
			for q in path:
				if not g.nav.is_clear(before, q) and before.distance_to(q) > 200.0:
					lost += 1
				before = q
			if path.size() < 2 and from.distance_to(p) > 4000.0:
				lost += 1
	_expect("Cesta vede do všech táborů, linií i k řece", lost == 0, str(lost))
	# Hrdina opravdu dojde lesem ze základny k modrému táboru.
	var h := g.hero_of(0, "Jungler")
	h.order_move(Arena.at(Vector2(0.200, 0.600)))
	_run(g, 24.0)
	_expect("Jungler dojde do tábora", h.pos.distance_to(h.dest) < 5.0, str(h.pos))
	_place(h, Arena.spawn_point(0))
	h.order_stop()
	var third := g.tower(0, "top", 2)
	var base := g.tower(0, "base", 3)
	_run(g, 0.1)
	var closed := base.invulnerable and third.invulnerable
	for tier in 3:
		var t := g.tower(0, "top", tier)
		t.invulnerable = false
		g.deal(null, t, 99999.0)
	_run(g, 0.1)
	_expect("Věže u jádra odkryje pád celé jedné linie", closed and not base.invulnerable and g.cores[0].invulnerable)
	# Miniony dojdou po všech liniích doprostřed.
	g._queue_wave()
	_run(g, 26.0)
	var walked := {}
	var stray := 0.0
	for u in g.units:
		if u is Minion and u.team == 0:
			walked[u.lane] = maxf(walked.get(u.lane, 0.0), Arena.along(u.lane, 0, u.pos))
			stray = maxf(stray, Arena.lane_distance(u.lane, u.pos))
	_expect("Miniony jdou po třech liniích", walked.size() == 3 and walked.values().min() > 6000.0 and stray < 500.0, "%s %s" % [walked, stray])
	for u in g.units.duplicate():
		if u is Minion:
			g.units.erase(u)


func _check_jungle(g: Game, a: Hero, b: Hero) -> void:
	var j := g.jungle
	for h in g.heroes:
		h.order_stop()
		_place(h, Arena.spawn_point(h.team))
	g.time = 89.9
	for c in j.camps:
		if c["type"] != "lekron":
			c["next"] = Balance.WANDERERS_START if c["type"] == "wanderer" else Balance.CAMPS_START
			for m: Monster in c["monsters"]:
				g.units.erase(m)
			c["monsters"].clear()
	_run(g, 0.3)
	var up := 0
	for c in j.camps:
		up += 1 if j.is_up(c) else 0
	_expect("V 1:30 se objeví 12 táborů", up == 12, str(up))
	var blue: Dictionary = j.camps[0]
	var beast: Monster = blue["monsters"][0]
	_place(a, blue["pos"] + Vector2(0, 300))
	a.red_left = 5.0
	g.look()
	a.order_attack(beast)
	_run(g, 2.5)
	_expect("Bestie se brání a rudé posílení ji zpomalí", beast.attack_target == a and is_equal_approx(beast.slow_amount, 0.1) and a.hp < a.max_hp, "%s %s" % [beast.slow_amount, a.hp])
	a.order_stop()
	_place(a, Arena.spawn_point(0))
	_run(g, 8.0)
	_expect("Když uteče, bestie se vrátí a uzdraví", beast.attack_target == null and beast.pos.distance_to(blue["pos"]) < 5.0 and beast.hp == beast.max_hp, "%s %s" % [beast.pos, beast.hp])
	a.gold = 0.0
	g.deal(a, beast, 99999.0)
	_expect("Modrý tábor dá posílení a zlato", a.blue_left == 90.0 and absf(a.gold - 100.0) < 20.0, "%s %s" % [a.blue_left, a.gold])
	a.cooldowns["R"] = 50.0
	_run(g, 10.0)
	_expect("Schopnosti se obnovují o 10 % rychleji", absf(a.cooldowns["R"] - 39.0) < 0.1, str(a.cooldowns["R"]))
	g.time = blue["next"] - 0.1
	_run(g, 0.3)
	_expect("Tábor se obnoví", j.is_up(blue))
	g.time = maxf(g.time, 210.1)
	_run(g, 0.2)
	var crab: Monster = j.camps[12]["monsters"][0]
	var spot := crab.pos
	g.deal(a, crab, 99999.0)
	g.look()
	_expect("Poutník odkryje kus řeky", g.can_see_place(0, spot) and not g.can_see_place(1, spot))
	# Výtrysk
	g.time = 329.9
	_run(g, 0.3)
	_expect("30 s předem se třese zem", j.vent == Jungle.Vent.SHAKING)
	g.time = 359.9
	_run(g, 0.3)
	_place(a, j.vent_pos)
	_run(g, 5.0)
	_place(b, j.vent_pos + Vector2(200, 0))
	var before: float = j.vent_progress[0]
	_run(g, 3.0)
	_expect("Soupeř v kruhu vstřebávání zastaví", j.vent == Jungle.Vent.OPEN and absf(j.vent_progress[0] - before) < 0.05 and before > 4.8, str(j.vent_progress))
	_place(b, Arena.spawn_point(1))
	_run(g, 10.3)
	_expect("Po 15 s tým výtrysk získá", g.vent_power == [1, 0] and j.vent == Jungle.Vent.QUIET, str(g.vent_power))
	_expect("Další výtrysk je v 11. minutě", j.vent_next == 660.0)
	b.hp = b.max_hp
	_expect("Tým má o 3 % větší poškození", is_equal_approx(g.boosted(a, b, 100.0, "Q"), 103.0))
	# Lekron
	_expect("Lekron do 20. minuty spí", j.lekron() == null)
	g.time = 1199.9
	_run(g, 0.3)
	var giant := j.lekron()
	_expect("Ve 20. minutě se probudí", giant != null and giant.can_be_hit())
	var m := Minion.new()
	m.setup(g, 0, Arena.spawn_point(0))
	m.configure("melee", 0, 0.0)
	m.base_speed = 0.0
	g.add_unit(m)
	_place(a, giant.pos + Vector2(500, 500))
	a.hp = a.max_hp
	g.look()
	a.order_attack(giant)
	_run(g, 3.0)
	_expect("Lekron se brání i střelcům", a.hp < a.max_hp - 90.0, str(a.hp))
	giant.hp = 1.0
	g.deal(a, giant, 5.0)
	var tower := g.tower(1, "mid", 0)
	_expect("Lekronova výheň zesílí miniony", is_equal_approx(m.max_hp, 470.0 * 1.2) and is_equal_approx(g.boosted(m, b, 100.0, ""), 115.0))
	_expect("A útoky na věže", is_equal_approx(g.boosted(a, tower, 100.0, ""), 100.0 * 1.03 * 1.04 * 1.10))
	_run(g, 120.5)
	_expect("Výheň po 2 minutách vyprchá", g.forge_left[0] <= 0.0 and is_equal_approx(m.max_hp, 470.0))


# --- Myš a klávesy ---

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _mouse(p: Vector2, button := MOUSE_BUTTON_NONE) -> void:
	# Události přicházejí v bodech okna, hra počítá v bodech plátna.
	var at := get_viewport().get_screen_transform() * p
	var m := InputEventMouseMotion.new()
	m.position = at
	Input.parse_input_event(m)
	Input.warp_mouse(at)
	await _wait(0.1)
	if button == MOUSE_BUTTON_NONE:
		return
	for down: bool in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = button
		b.position = at
		b.pressed = down
		Input.parse_input_event(b)
		await _wait(0.05)


func _key(code: Key, down: bool, ctrl := false) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.keycode = code
	k.pressed = down
	k.ctrl_pressed = ctrl
	Input.parse_input_event(k)
	await _wait(0.08)


func _screen(p: Vector2) -> Vector2:
	return main.camera.unproject_position(Arena.to_world(p))


func _input_check() -> void:
	await get_tree().process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(640, 360))
	main.open()
	await _wait(0.5)
	if _restarted:
		await _input_restarted()
		return
	await _press("Vybrat hrdinu")
	var pick: HeroSelect = main.select
	_expect("Tlačítko otevře výběr hrdiny", pick.visible and not main.menu.visible)
	await _mouse(pick.rect_of("hero_vandal").get_center(), MOUSE_BUTTON_LEFT)
	_expect("Kliknutí vybere hrdinu", pick.mine()["hero"] == "vandal", str(pick.mine()))
	await _mouse(pick.rect_of("hero_dark-horn").get_center(), MOUSE_BUTTON_LEFT)
	_expect("Výběr jde změnit", pick.mine()["hero"] == "dark-horn")
	await _mouse(pick.rect_of("extra_proud").get_center(), MOUSE_BUTTON_LEFT)
	await _mouse(pick.rect_of("extra_dluh").get_center(), MOUSE_BUTTON_LEFT)
	_expect("Kliknutí vybere D a F", pick.mine()["extras"] == ["proud", "dluh"], str(pick.mine()["extras"]))
	await _mouse(pick.rect_of("slot_5").get_center(), MOUSE_BUTTON_LEFT)
	_expect("Počítač jde vypnout", pick.match_.slots[5]["who"] == MatchSetup.Who.EMPTY)
	await _mouse(pick.rect_of("go").get_center(), MOUSE_BUTTON_LEFT)
	for i in 300:
		await _wait(0.1)
		if main.game and main.game.running:
			break
	var g: Game = main.game
	_expect("Do boje postaví zápas bez vypnutého počítače", g != null and g.heroes.size() == 9)
	var a := g.hero_of(0, "Midlaner")
	var b := g.hero_of(1, "Midlaner")
	_expect("Hraje vybraný hrdina", g.running and not main.menu.visible and a.hero_id == "dark-horn" and a.extras == (["proud", "dluh"] as Array[String]))
	g.controllers.clear()
	for h in g.heroes:
		h.order_stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _input_shop(a)
	_place(a, _m(-900))
	await _wait(0.8)
	await _mouse(_screen(_m(-600, 200)), MOUSE_BUTTON_RIGHT)
	_expect("Pravé tlačítko určí cíl pohybu", a.dest.distance_to(_m(-600, 200)) < 40.0, str(a.dest))
	await _wait(1.6)
	_expect("Hrdina dojde na místo", a.pos.distance_to(a.dest) < 5.0, str(a.pos))
	await _mouse(main.hud._rank_rect("Q").get_center(), MOUSE_BUTTON_LEFT)
	_expect("Kliknutí na šipku naučí Q", a.ranks["Q"] == 1 and a.points == 0)
	a.gain_xp(300.0)
	await _key(KEY_W, true, true)
	await _key(KEY_W, false, true)
	_expect("Ctrl+W naučí W", a.ranks["W"] == 1)
	var had := {"level": a.level, "points": a.points, "ranks": a.ranks.duplicate()}
	a.level = 11
	a.points = 4
	for key: Array in [[KEY_Q, "Q"], [KEY_W, "W"], [KEY_E, "E"], [KEY_R, "R"]]:
		var before: int = a.ranks[key[1]]
		await _key(key[0], true, true)
		await _key(key[0], false, true)
		_expect("Ctrl+%s vylepší %s a nesešle ho" % [key[1], key[1]], a.ranks[key[1]] == before + 1 and a.cooldowns[key[1]] == 0.0 and main.player.aiming == "")
	_expect("Bez bodů šipka zmizí", main.hud.rank_button_at(main.hud._rank_rect("Q").get_center()) == "")
	a.level = had["level"]
	a.points = had["points"]
	a.ranks = had["ranks"]
	_place(b, _m(-100, 200))
	b.order_stop()
	await _wait(0.3)
	await _mouse(_screen(b.pos))
	await _key(KEY_Q, true)
	_expect("Držené Q ukazuje dosah", main.player.aiming == "Q" and main.player._strip.visible and a.cooldowns["Q"] == 0.0)
	await _key(KEY_Q, false)
	await _wait(0.9)
	_expect("Puštěné Q zasáhne", is_equal_approx(roundf((b.max_hp - b.hp) / 80.0), 1.0), str(b.hp))
	b.hp = b.max_hp
	await _mouse(_screen(b.pos) - Vector2(0, 60), MOUSE_BUTTON_RIGHT)
	_expect("Pravé tlačítko na soupeři útočí", a.attack_target == b)
	await _wait(1.2)
	_expect("Základní útok zraní", b.hp < b.max_hp, str(b.hp))
	await _key(KEY_D, true)
	await _key(KEY_D, false)
	_expect("D zrychlí", a.extra_cd[0] > 100.0 and a.speed() > 400.0, str(a.speed()))
	await _key(KEY_F, true)
	await _key(KEY_F, false)
	_expect("F dá štít", a.extra_cd[1] > 200.0 and a.shield() > 100.0, str(a.shield()))
	await _key(KEY_TAB, true)
	_expect("Tab ukáže tabulku", main.hud.scoreboard.visible)
	await _wait(0.4)
	await _key(KEY_TAB, false)
	_expect("Po puštění podrženého Tab zmizí", not main.hud.scoreboard.visible)
	await _key(KEY_Y, true)
	await _key(KEY_Y, false)
	_expect("Z odemkne kameru", not main.camera.locked)
	main.camera.snap_to(Arena.to_world(_m(3000)))
	await _key(KEY_SPACE, true)
	await _wait(0.6)
	_expect("Mezerník vrátí pohled na hrdinu", main.camera._focus.distance_to(a.visual_position()) < 0.5)
	await _key(KEY_SPACE, false)
	await _key(KEY_ESCAPE, true)
	await _key(KEY_ESCAPE, false)
	var t := g.time
	await _wait(0.3)
	_expect("Esc zastaví hru", get_tree().paused and main.menu.visible and g.time == t)
	await _key(KEY_ESCAPE, true)
	await _key(KEY_ESCAPE, false)
	await _wait(0.2)
	_expect("Další Esc pokračuje", not get_tree().paused and g.time > t)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	b.hp = 1.0
	g.deal(a, b, 5.0)
	_expect("First blood se ohlásí", main.hud._news.any(func(n: Dictionary) -> bool: return n["text"] == "First blood"))
	b.respawn_left = 0.0
	await _wait(0.2)
	var map: Minimap = main.hud.minimap
	_place(b, a.pos + _m(300))
	await _wait(0.2)
	_expect("Viděný soupeř je na mapě i minimapě", b.visible and map.shows(b))
	_place(b, Arena.spawn_point(1))
	b.order_stop()
	await _wait(0.2)
	_expect("Skrytý soupeř není nikde", not b.visible and not map.shows(b) and map.shows(a))
	await _mouse(map.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	_expect("Pravé tlačítko na minimapě pošle hrdinu", a.has_dest and a.dest.length() < 100.0, str(a.dest))
	main.camera.locked = false
	await _mouse(map.get_global_rect().position + map.to_map(Arena.at(Arena.VENT)), MOUSE_BUTTON_LEFT)
	_expect("Levé tlačítko na minimapě přesune pohled", Arena.to_logic(main.camera._focus).distance_to(Arena.at(Arena.VENT)) < 60.0, str(main.camera._focus))
	for s in g.structures.duplicate():
		if s.team == 1:
			s.invulnerable = false
			g.deal(a, s, 99999.0)
	await _wait(3.2)
	_expect("Zničené jádro ukončí zápas", g.winner == 0 and main.menu.visible)
	_restarted = true
	_failed_before = _failed
	_press("Hrát znovu")


static var _restarted := false
static var _failed_before := 0


## Nový zápas po skončení starého běží ve znovu načtené scéně.
func _input_restarted() -> void:
	_failed = _failed_before
	for i in 300:
		await _wait(0.1)
		if main.game and main.game.running:
			break
	await _wait(1.0)
	var g: Game = main.game
	_expect("Hrát znovu spustí nový zápas se stejným hrdinou", g.running and g.time < 20.0 and g.player.hero_id == "dark-horn" and g.heroes.size() == 9)
	print("Hotovo, chyb: %d" % _failed)
	get_tree().quit(1 if _failed else 0)


func _press(text: String) -> void:
	for b in main.menu._box.get_children():
		if b is Button and b.text == text:
			await _mouse(b.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
			return
	_expect("Tlačítko %s" % text, false)


func _input_shop(a: Hero) -> void:
	var shop: Shop = main.hud.shop
	await _key(KEY_P, true)
	await _key(KEY_P, false)
	_expect("P otevře obchod", shop.visible)
	a.gold = 5000.0
	await _wait(0.3)
	await _mouse(shop.rect_of("ozvena").get_center(), MOUSE_BUTTON_LEFT)
	await _mouse(shop.rect_of("buy").get_center(), MOUSE_BUTTON_LEFT)
	_expect("Koupit přidá předmět a odečte zlato", a.items == (["ozvena"] as Array[String]) and absf(a.gold - 2400.0) < 60.0, "%s %s" % [a.items, a.gold])
	await _mouse(shop.rect_of("own_0").get_center(), MOUSE_BUTTON_LEFT)
	await _mouse(shop.rect_of("sell").get_center(), MOUSE_BUTTON_LEFT)
	_expect("Prodat vrátí 60 %", a.items.is_empty() and absf(a.gold - 3960.0) < 60.0, "%s %s" % [a.items, a.gold])
	a.order_buy("lektvar")
	await _key(KEY_ESCAPE, true)
	await _key(KEY_ESCAPE, false)
	_expect("Esc zavře obchod a hru nezastaví", not shop.visible and not get_tree().paused)
	_place(a, _m(-3000))
	a.hp = 200.0
	await _key(KEY_1, true)
	await _key(KEY_1, false)
	await _wait(1.0)
	_expect("1 vypije lektvar", a.potions == 0 and a.hp > 205.0, "%s %s" % [a.potions, a.hp])
	await _key(KEY_B, true)
	await _key(KEY_B, false)
	_expect("B začne návrat", a.recall_left > 7.0, str(a.recall_left))
	await _wait(8.3)
	_expect("Za 8 s je hrdina na základně", a.pos.distance_to(Arena.spawn_point(0)) < 600.0, str(a.pos))
	a.hp = a.max_hp


# --- Každá schopnost každého hrdiny ve hře s obrazem ---

func _effects(dir: String) -> void:
	await get_tree().process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720) if OS.get_environment("HERO") != "" else Vector2i(640, 360))
	var part := int(OS.get_environment("PART"))
	var who := MatchSetup.fresh()
	for i in 5:
		who.slots[i]["hero"] = HeroData.BY_ROLE[Hero.ROLES[i]][part]
		who.slots[i + 5]["hero"] = HeroData.BY_ROLE[Hero.ROLES[i]][(part + 1) % 3]
	var only := OS.get_environment("HERO")      # jen jeden hrdina, třeba HERO=rosnar
	if only != "":
		who.slots[Hero.ROLES.find(HeroData.of(only)["role"])]["hero"] = only
	main.who = who
	main.open()
	main.build()
	var g: Game = main.game
	g.controllers.clear()
	g._next_wave = INF
	main.start()
	main.camera.edge_pan = false
	for i in 5:
		if only != "" and g.heroes[i].hero_id != only:
			continue
		var h := g.heroes[i]
		main.camera.hero = h
		h.level = 18
		for slot: String in Hero.SLOTS:
			h.ranks[slot] = 3
		h.refresh_stats()
		for slot: String in Hero.SLOTS:
			if OS.has_environment("SLOT") and slot != OS.get_environment("SLOT"):
				continue
			for o in g.heroes:
				o.alive = true
				o.hp = o.max_hp
				o.order_stop()
				_place(o, Arena.spawn_point(o.team))
			var foe := g.heroes[5 + i]
			_place(h, _m(-150))
			_place(foe, _m(100))
			var pal := g.heroes[(i + 1) % 5]
			_place(pal, _m(-250, 150))
			pal.hp *= 0.5
			RenderingServer.render_loop_enabled = false
			if h.hero_id == "rosnar":
				_place(foe, _m(250 if slot != "W" else 60))
				_place(pal, _m(-350, 420))
				_place(g.heroes[5 + (i + 1) % 5], _m(80, -260))
				if slot == "R":
					g.look()
					await _wait(0.3)
					h.order_cast("W", h.pos)
					await _wait(1.0)
					_place(h, _m(-60, 260))
					h.order_cast("W", h.pos)
					await _wait(3.2)
			h.cooldowns[slot] = 0.0
			main.camera.snap_to(h.visual_position())
			g.look()
			RenderingServer.render_loop_enabled = true
			await _wait(0.25)
			var ok := h.order_cast(slot, foe.pos)
			_expect("%s %s jde seslat" % [h.hero_id, slot], ok)
			for k in 6 if only != "" else 3:
				if slot == "E" and k == 4 and only == "rosnar":     # roztáhnout, ať pouto trhne
					_place(foe, _m(420, 160))
				await _wait(0.18)
				get_viewport().get_texture().get_image().save_jpg("%s/%s-%s-%d.jpg" % [dir, h.hero_id, slot, k], 0.8)
			RenderingServer.render_loop_enabled = false      # mezi snímky se nekreslí, jen s --fixed-fps
			await _wait(1.6)
	print("Hotovo, chyb: %d" % _failed)
	get_tree().quit()


# --- Ukázka ---

func _all_bots(g: Game, seed_: int, skill := 0.7) -> void:
	seed(seed_)
	g.rng.seed = seed_
	g.controllers.clear()
	for i in g.heroes.size():
		var c := Bot.new(g, g.heroes[i], seed_ * 100 + i)
		c.skill = skill
		g.controllers.append(c)


func _skip(g: Game, until: float) -> void:
	while g.time < until and g.running:
		g.tick(1.0 / 60.0)


## Celý zápas bez obrazu vypíše, kdy a kde padlo hodně hrdinů naráz.
func _find_fight(seed_: int) -> void:
	var g := _new_game()
	_all_bots(g, seed_)
	g.running = true
	var log_: Array = []
	var before := 0
	while g.running and g.time < 1700.0:
		g.tick(1.0 / 60.0)
		var deaths := 0
		for h in g.heroes:
			deaths += h.deaths
		if deaths > before:
			before = deaths
			for h in g.heroes:
				if not h.alive and h.respawn_left > Balance.RESPAWN_BASE + Balance.RESPAWN_PER_LEVEL * h.level - 0.05:
					log_.append([g.time, Vector2i(h.pos), h.role, h.team])
	for l: Array in log_:
		print("%.1f %s %s %d" % l)
	get_tree().quit()


## Ukázka podle CLIPS, části oddělené čárkou: "od:do:role:tým" je kus zápasu z jednoho
## semínka, "prelet:sekundy" let nad mapou "vytrysk:sekundy" a "lekron:sekundy" připravené boje.
func _video(seed_: int) -> void:
	await get_tree().process_frame
	main.open()
	main.build()
	main.start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.camera.edge_pan = false
	main.player.set_process(false)
	var g: Game = main.game
	_all_bots(g, seed_)
	for clip: String in OS.get_environment("CLIPS").split(","):
		var part := clip.split(":")
		if part[0] == "prelet":
			await _fly_over(g, float(part[1]))
			continue
		if part[0] == "vytrysk":
			_stage_vent(g)
			await _wait(float(part[1]))
			continue
		if part[0] == "lekron":
			_stage_lekron(g)
			await _wait(float(part[1]))
			continue
		g.headless = true
		_skip(g, float(part[0]))
		g.headless = false
		for u in g.units:
			if u.model == null:
				g.dress(u)
		main.hud._news.clear()
		main.hud._texts.clear()
		if part.size() > 2:
			main.camera.hero = g.hero_of(int(part[3]), part[2])
			main.hud.hero = main.camera.hero
		main.camera.snap_to(main.camera.hero.visual_position())
		await _wait(float(part[1]) - float(part[0]))
	get_tree().quit()


## Let z modré základny přes Lekrona, střed a výtrysk do rudé základny.
func _fly_over(g: Game, seconds: float) -> void:
	_skip(g, 100.0)
	g.reveals.append({"team": 0, "pos": Vector2.ZERO, "radius": 16000.0, "until": g.time + seconds})
	main.hud.visible = false
	var curve := Curve2D.new()
	for u: Vector2 in [Arena.CORE, Vector2(0.235, 0.455), Arena.LEKRON, Vector2(0.5, 0.5), Arena.VENT, Vector2(0.772, 0.535), Vector2(Arena.CORE.y, Arena.CORE.x)]:
		curve.add_point(Arena.at(u))
	main.camera._want = 30.0
	main.camera.distance = 30.0
	var from := g.time
	while g.time < from + seconds:
		_look(curve.sample_baked(smoothstep(0.0, 1.0, (g.time - from) / seconds) * curve.get_baked_length()))
		await get_tree().process_frame
	main.camera._want = 19.0
	main.camera.distance = 19.0
	main.camera.locked = true
	main.hud.visible = true


func _stage_vent(g: Game) -> void:
	g.time = Balance.VENT_TIMES[0] - 1.5
	for h in g.heroes:
		h.gain_xp(4000.0)
		(g.controllers[g.heroes.find(h)] as Bot)._spend_points()
		if h.role in ["Jungler", "Midlaner", "Support"]:
			var from := 200.0 if h.team == 0 else 1000.0
			_place(h, g.jungle.vent_pos + Arena.forward(1 - h.team).rotated((Hero.ROLES.find(h.role) - 2) * 0.5) * from)
	main.camera.hero = g.hero_of(0, "Midlaner")
	_look(g.jungle.vent_pos + Vector2(0, 100))


func _stage_lekron(g: Game) -> void:
	var giant: Monster = g.jungle.lekron_camp["monsters"][0]
	for i in 5:
		var h := g.heroes[i]
		h.gain_xp(12000.0)
		(g.controllers[i] as Bot)._spend_points()
		_place(h, giant.pos + Vector2.from_angle(0.3 + i * 0.6) * 650.0)
	g.time = Balance.LEKRON_START
	g.jungle.vent_count = 3
	g.jungle.vent = Jungle.Vent.QUIET
	giant.hp = 3600.0
	g.jungle.lekron_camp["next"] = INF
	g.jungle._wake_lekron()
	g.plans[0].goal = TeamPlan.Goal.LEKRON
	g.plans[0]._wait = 60.0
	main.camera.hero = g.heroes[2]
	_look(giant.pos + Vector2(0, 250))


# --- Snímky ---

func _snap(dir: String, name_: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name_])


func _look(p: Vector2) -> void:
	main.camera.locked = false
	main.camera.snap_to(Arena.to_world(p))


func _shots(dir: String) -> void:
	seed(3)
	await get_tree().process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DirAccess.make_dir_recursive_absolute(dir)
	main.open()
	main.build()
	main.menu.show_start()
	await _snap(dir, "0-menu")
	main.start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.camera.edge_pan = false
	main.player.set_process(false)
	var g: Game = main.game
	# Hodiny posouvá zkouška sama, vykreslují se jen snímky, které chceme vidět.
	g.running = false
	_all_bots(g, 3)
	var advance := func(seconds: float) -> void:
		for i in int(seconds * 60.0):
			g.tick(1.0 / 60.0)
	advance.call(3.0)
	_look(g.player.pos)
	await _snap(dir, "1-zakladna")
	advance.call(90.0)
	_look(g.player.pos)
	await _snap(dir, "2-linie")
	print("Kreslení: volání %d, trojúhelníky %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	# Dál je vidět celá mapa, aby šly zkontrolovat všechny části.
	g.reveals.append({"team": 0, "pos": Vector2.ZERO, "radius": 16000.0, "until": INF})
	g.look()
	_look(g.jungle.camps[0]["pos"])
	await _snap(dir, "3-modry-tabor")
	_look(g.jungle.camps[9]["pos"])
	await _snap(dir, "3b-rudy-tabor")
	_look(g.jungle.camps[1]["pos"])
	await _snap(dir, "3c-maly-tabor")
	_look(Arena.at(Arena.LEKRON) + Vector2(0, 150))
	await _snap(dir, "4-lekron-spi")
	_look(g.tower(0, "top", 0).pos)
	await _snap(dir, "5-horni-linie")
	advance.call(120.0)
	_look(g.jungle.camps[12]["monsters"][0].pos if g.jungle.is_up(g.jungle.camps[12]) else Arena.at(Arena.WANDERERS[0]))
	await _snap(dir, "6-poutnik")
	g.time = 361.0
	advance.call(1.5)
	_look(Arena.at(Arena.VENT))
	await get_tree().create_timer(2.0).timeout
	await _snap(dir, "7-vytrysk")
	g.time = 1200.0
	advance.call(0.5)
	_look(Arena.at(Arena.LEKRON) + Vector2(0, 150))
	await get_tree().create_timer(1.0).timeout
	await _snap(dir, "8-lekron")
	main.hud.scoreboard.visible = true
	await _snap(dir, "9-tabulka")
	main.hud.scoreboard.visible = false
	# Celá mapa shora.
	main.hud.visible = false
	main.camera.set_process(false)
	main.camera.rotation = Vector3(-PI / 2, 0, 0)
	main.camera.far = 400.0
	main.camera.position = Vector3(0, 205, 0)
	await _snap(dir, "10-cela-mapa")
	get_tree().quit()


## Snímky oken a všech hrdinů zblízka, kvůli kontrole vzhledu. ONLY=menu,vyber,... vybere jen některé.
func _gallery(dir: String) -> void:
	var only := OS.get_environment("ONLY").split(",", false)
	var want := func(n: String) -> bool: return only.is_empty() or n in only
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(dir)
	main.open()
	if want.call("menu"):
		await _snap(dir, "menu")
	main.menu.visible = false
	main.select.visible = true
	if want.call("vyber"):
		main.select.pick("rosnar")
		main.select.go_to(1)
		await _snap(dir, "vyber")
	if want.call("online"):
		main.select.visible = false
		main.menu.show_online()
		await _snap(dir, "online")
		Net.host_lan("Hostitel")
		main.menu.enter.emit()
		main.who.slots[7].merge({"who": MatchSetup.Who.HUMAN, "name": "Kamarád", "hero": "kiril"}, true)
		main.who.slots[8]["who"] = MatchSetup.Who.EMPTY
		await _snap(dir, "mistnost")
		Net.stop()
	main.who = MatchSetup.fresh()
	main.select.match_ = main.who
	main.select.visible = false
	main.build()
	main.start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.camera.edge_pan = false
	main.player.set_process(false)
	var g: Game = main.game
	g.controllers.clear()
	var a := g.player
	a.buy("stripek")
	a.buy("lektvar")
	a.buy("lektvar")
	await _wait(0.3)
	if want.call("zakladna"):
		await _snap(dir, "zakladna")
	if want.call("obchod"):
		a.gold = 3450.0
		main.hud.shop.toggle()
		await _snap(dir, "obchod")
		main.hud.shop.toggle()
	# Všichni hrdinové v řadě, vždy v obou týmových barvách.
	for h in g.heroes.duplicate():
		h.queue_free()
		g.units.erase(h)
	g.heroes.clear()
	g.reveals.append({"team": 0, "pos": Vector2.ZERO, "radius": 16000.0, "until": INF})
	g.running = false
	main.hud.visible = false
	var ids := HeroData.HEROES.keys()
	for row in 3:
		if not want.call("postavy%d" % row):
			continue
		var made: Array[Hero] = []
		for i in 5:
			var h := Hero.new()
			h.setup(g, (i + row) % 2, Vector2((i - 2) * 260.0, 0))
			h.role = "Toplaner"
			h.configure(ids[row * 5 + i])
			h.facing = Vector2(0.25, 1).normalized()
			g.heroes.append(h)
			g.add_unit(h)
			h.seen = [true, true]
			made.append(h)
		main.camera.set_process(false)
		main.camera.position = Vector3(0, 4.2, 11.5)
		main.camera.rotation = Vector3(-0.27, 0, 0)
		await _wait(1.2)
		await _snap(dir, "postavy%d" % row)
		for h in made:
			g.heroes.erase(h)
			g.units.erase(h)
			h.queue_free()
	get_tree().quit()


## Co dělá střelec prvních pět minut, kvůli ladění počítačem řízených hráčů.
func _trace() -> void:
	var g := _new_game()
	_all_bots(g, 4, 0.5)
	g.running = true
	var h := g.hero_of(0, OS.get_environment("ROLE") if OS.has_environment("ROLE") else "AD carry")
	var b: Bot = g.controllers[g.heroes.find(h)]
	var next := 25.0
	while g.time < 300.0:
		g.tick(1.0 / 30.0)
		if g.time > next:
			next += 4.0
			var mine := -INF
			var theirs := INF
			for u in g.units:
				if u is Minion and (u as Minion).lane == b.lane:
					var s := Arena.along(b.lane, 0, u.pos)
					if u.team == 0: mine = maxf(mine, s)
					else: theirs = minf(theirs, s)
			print("%3d %s s=%d vlastní=%.0f cizí=%.0f hp=%d%% L%d m%d | ústup=%s návrat=%.0f commit=%.1f soupeř=%s cíl=%s jde=%s" % [g.time, h.hero_name, Arena.along(b.lane, 0, h.pos), mine, theirs, 100 * h.hp / h.max_hp, h.level, h.minion_kills,
				b.retreating, h.recall_left, b._commit, b.foe.hero_name if b.foe else "-", h.attack_target, h.has_dest])
	get_tree().quit()


## Jeden proti pěti: hrdina s náskokem úrovní a velkých předmětů proti celému týmu.
## LEVELS a ITEMS říkají o kolik, GAP jak daleko od sebe soupeři přicházejí (260 = naráz), vypíše se, kolik jich průměrně porazí, než padne.
func _lead(count: int) -> void:
	var only := OS.get_environment("HERO").split(",", false)
	var up := int(OS.get_environment("LEVELS"))
	var more := int(OS.get_environment("ITEMS"))
	var base := 10
	for id: String in HeroData.HEROES:
		var role: int = Hero.ROLES.find(HeroData.of(id)["role"])
		if role == 4 or (not only.is_empty() and id not in only):
			continue
		var kills := 0
		var wins := 0
		for n in count:
			var who := MatchSetup.fresh()
			for i in 5:
				who.slots[i]["who"] = MatchSetup.Who.EMPTY
				who.slots[i]["hero"] = ""
			who.slots[role]["who"] = MatchSetup.Who.BOT
			who.slots[role]["hero"] = id
			seed(n * 31 + role)
			var g := _new_game(who)
			g._next_wave = INF
			g.time = 700.0
			for h in g.heroes:
				var mine := h.team == 0
				while h.level < base + (up if mine else 0):
					h.gain_xp(100.0)
				h.items.assign((h.data["items"] as Array).slice(0, 2 + (more if mine else 0)))
				h.refresh_stats()
				h.hp = h.max_hp
				var bot := Bot.new(g, h, n * 100 + h.id)
				bot.skill = 0.85 if mine else 0.5
				bot.solo = true
				bot.fearless = mine
				bot._spend_points()
				g.controllers.append(bot)
				var i := Hero.ROLES.find(h.role)
				_place(h, Vector2.ZERO if mine else _m(700.0 + i * float(OS.get_environment("GAP")), (i - 2) * 150.0))
			g.look()
			g.running = true
			var me := g.heroes[0]
			var until := g.time + 90.0
			while g.time < until and me.alive and me.kills < 5:
				for c: Bot in g.controllers:
					c._commit = 5.0
					if c.hero != me and c.foe == null and me.alive:
						c.hero.order_move(me.pos)
				g.tick(1.0 / 30.0)
			kills += me.kills
			wins += 1 if me.kills >= 5 else 0
			main.remove_child(g)
			g.free()
		print("%-10s porazí průměrně %.1f z 5, všech pět v %d z %d" % [id, float(kills) / count, wins, count])
	get_tree().quit()


## Každý s každým jeden na jednoho. LEVEL a ITEMS platí pro oba, HERO vybere jen některé.
func _duels() -> void:
	var ids := HeroData.HEROES.keys()
	var only := OS.get_environment("HERO").split(",", false)
	for id: String in ids:
		if id not in only:
			continue
		var won := 0
		var lost := 0
		var line := ""
		for other: String in ids:
			if other == id:
				continue
			for n in 2:
				var who := MatchSetup.fresh()
				for i in 10:
					who.slots[i]["who"] = MatchSetup.Who.EMPTY
				who.slots[2] = {"who": MatchSetup.Who.BOT, "hero": id, "name": "", "peer": 0, "extras": []}
				who.slots[7] = {"who": MatchSetup.Who.BOT, "hero": other, "name": "", "peer": 0, "extras": []}
				seed(n * 7 + 1)
				var g := _new_game(who)
				g._next_wave = INF
				g.time = 700.0
				for h in g.heroes:
					while h.level < int(OS.get_environment("LEVEL")):
						h.gain_xp(100.0)
					h.items.assign((h.data["items"] as Array).slice(0, int(OS.get_environment("ITEMS"))))
					h.refresh_stats()
					h.hp = h.max_hp
					var bot := Bot.new(g, h, n * 100 + h.id)
					bot.skill = 0.7
					bot.solo = true
					bot.fearless = true
					bot._spend_points()
					g.controllers.append(bot)
					_place(h, _m(350.0 if h.team else -350.0))
				g.look()
				g.running = true
				var until := g.time + 40.0
				while g.time < until and g.heroes[0].alive and g.heroes[1].alive:
					for c: Bot in g.controllers:
						c._commit = 5.0
						if c.foe == null:
							c.hero.order_move(g.heroes[1 - c.hero.team].pos)
					g.tick(1.0 / 30.0)
				var a := g.heroes[0]
				var b := g.heroes[1]
				if a.alive and (not b.alive or a.hp / a.max_hp > b.hp / b.max_hp + 0.15):
					won += 1
				elif b.alive and (not a.alive or b.hp / b.max_hp > a.hp / a.max_hp + 0.15):
					lost += 1
					line += " " + other
				main.remove_child(g)
				g.free()
		print("%-10s výher %d, proher %d; prohrál s:%s" % [id, won, lost, line])
	get_tree().quit()


## Stejné záběry pro porovnání dvou verzí vzhledu.
func _compare(dir: String) -> void:
	seed(3)
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(dir)
	main.open()
	main.who.slots[2]["hero"] = "dark-horn"
	main.who.slots[5]["hero"] = "bastin"
	var cast := OS.get_environment("CAST").split(",", false)   # deset hrdinů pro týmový souboj
	for i in cast.size():
		main.who.slots[i]["hero"] = cast[i]
	main.build()
	main.start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.camera.edge_pan = false
	main.player.set_process(false)
	var g: Game = main.game
	g.running = false
	_all_bots(g, 3)
	for i in 50 * 60:
		g.tick(1.0 / 60.0)
	g.reveals.append({"team": 0, "pos": Vector2.ZERO, "radius": 16000.0, "until": INF})
	var horn := g.hero_of(0, "Midlaner")
	var smith: Hero
	for h in g.heroes:
		if h.team == 1 and (h.hero_id == "bastin" or smith == null):
			smith = h
	for h in g.heroes:
		if h != horn and h != smith:
			_place(h, Arena.core_point(h.team))
	var at := Arena.lane_point("mid", 0, Arena.lane_length("mid") * 0.5 - 900.0, 0.0)
	var spots := {"linie": at, "vez": g.tower(0, "mid", 0).pos + Vector2(250, 100), "dzungle": g.jungle.camps[1]["pos"], "reka": Arena.at(Vector2(0.5, 0.5)) + Vector2(350, 350), "rudy": g.jungle.camps[9]["pos"],
		"tymak": Arena.lane_point("mid", 0, Arena.lane_length("mid") * 0.5 - 820.0, 0.0), "zakladna": Arena.core_point(0) + Vector2(420, -420), "hradba": Arena.core_point(0) + Vector2(Arena.BASE_RADIUS - 250.0, 0).rotated(-0.36), "brana": Arena.lane_point("mid", 1, Arena.BASE_RADIUS + 150.0, 0.0), "kovarna": Arena.at(Arena.LEKRON) + Vector2(150, 150), "vytrysk": Arena.at(Arena.VENT) + Vector2(250, 330)}
	for name_: String in spots:
		if OS.get_environment("ONLY") != "" and not name_ in OS.get_environment("ONLY").split(","):
			continue
		var p: Vector2 = spots[name_]
		_place(horn, p + Vector2(-190, 90))
		_place(smith, p + Vector2(110, -60))
		horn.facing = (smith.pos - horn.pos).normalized()
		smith.facing = -horn.facing
		for h: Hero in [horn, smith]:
			h.hp = h.max_hp
			h.model.rotation.y = atan2(-h.facing.x, -h.facing.y)
		for i in 14:
			smith.windup_left = 0.3 - i * 0.012
			for h: Hero in [horn, smith]:
				h.prev_pos = h.pos
				h.pose.animate(1.0 / 60.0)
		if name_ == "tymak":
			_teamfight(g, p)
		g.look()
		main.camera.distance = 15.0 if name_ == "tymak" else 13.0 if name_ == "linie" else 17.0
		main.camera._want = main.camera.distance
		_look(p + Vector2(0, 40))
		await _snap(dir, name_)
	print("Kreslení: volání %d, trojúhelníky %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()


## Rozestaví všech deset hrdinů do souboje, každého s jiným zbytkem životů.
func _teamfight(g: Game, p: Vector2) -> void:
	var spots := [Vector2(-60, -190), Vector2(-420, -120), Vector2(-250, 60), Vector2(-480, 130), Vector2(-130, 250), Vector2(150, -230), Vector2(400, -170), Vector2(290, 20), Vector2(90, 60), Vector2(330, 230)]
	var life := [0.62, 0.21, 0.88, 1.0, 0.04, 0.55, 0.9, 0.34, 0.12, 0.72]
	for i in g.heroes.size():
		var h := g.heroes[i]
		_place(h, p + spots[i])
		h.facing = Vector2(1.0 if h.team == 0 else -1.0, 0.25 if i % 2 else -0.2).normalized()
		h.model.rotation.y = atan2(-h.facing.x, -h.facing.y)
		h.level = 9
		h.hp = h.max_hp * life[i]
		h.windup_left = 0.0
		for k in 20:
			h.prev_pos = h.pos
			if i % 3 != 0:
				h.windup_left = 0.3 - k * 0.013
			h.pose.animate(1.0 / 60.0)
	g.player.ranks = {"Q": 3, "W": 2, "E": 2, "R": 1}
	g.player.points = 1
	main.player.show_me()


## Krátká ukázka souboje dvou hrdinů a minionů na střední linii.
func _duel() -> void:
	seed(3)
	await get_tree().process_frame
	main.open()
	main.who.slots[2]["hero"] = "dark-horn"
	main.who.slots[5]["hero"] = "bastin"
	main.build()
	main.start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.camera.edge_pan = false
	main.player.set_process(false)
	var g: Game = main.game
	g.controllers.clear()
	g.headless = true
	for i in 47 * 60:
		g.tick(1.0 / 60.0)
	g.headless = false
	for u in g.units:
		if u.model == null:
			g.dress(u)
	g.reveals.append({"team": 0, "pos": Vector2.ZERO, "radius": 16000.0, "until": INF})
	var horn := g.hero_of(0, "Midlaner")
	var smith := g.hero_of(1, "Toplaner")
	for h: Hero in [horn, smith]:
		h.gain_xp(4000.0)
		for i in 9:
			h.rank_up(["R", "Q", "W", "E"][i % 4])
	var at := Arena.lane_point("mid", 0, Arena.lane_length("mid") * 0.5 - 500.0, 0.0)
	var way := (Vector2(1, -1)).normalized()
	_place(horn, at - way * 520.0)
	_place(smith, at + way * 480.0)
	main.camera.distance = 11.5
	main.camera._want = 11.5
	_look(at + Vector2(0, 40))
	var from := g.time
	var said := {}
	var step := 0
	while g.time < from + 13.0:
		var t := g.time - from
		_look(((horn.pos + smith.pos) * 0.5).lerp(at, 0.5) + Vector2(0, 40))
		step += 1
		if step % 12 == 0:
			if t < 1.6:
				horn.order_move(at - way * 250.0)
				smith.order_move(at + way * 200.0)
			else:
				horn.order_attack(smith)
				smith.order_attack(horn)
		for c: Array in [[2.4, horn, "Q", smith], [3.4, smith, "Q", horn], [4.6, horn, "W", smith], [5.6, smith, "W", horn], [6.4, horn, "Q", smith], [7.0, smith, "E", horn], [8.2, horn, "R", smith], [9.4, smith, "R", horn], [11.0, horn, "Q", smith]]:
			if t > c[0] and not said.has(c[0]):
				said[c[0]] = true
				(c[1] as Hero).order_cast(c[2], (c[3] as Hero).pos)
		await get_tree().process_frame
	get_tree().quit()


## Snímky všech příšer a obléhacího miniona zblízka, vedle nich hrdina kvůli měřítku.
func _monsters(dir: String) -> void:
	seed(3)
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(dir)
	main.open()
	main.who.slots[2]["hero"] = "dark-horn"
	main.build()
	main.start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.camera.edge_pan = false
	main.player.set_process(false)
	var g: Game = main.game
	g.running = false
	g.controllers.clear()
	for i in 400 * 60:
		g.tick(1.0 / 60.0)
		if i % 60 == 0 and ["small", "blue", "red", "wanderer", "lekron", "siege"].all(func(n: String) -> bool:
				return g.units.any(func(u: Unit) -> bool: return (u is Monster or u is Minion) and u.type == n)):
			break
	g.reveals.append({"team": 0, "pos": Vector2.ZERO, "radius": 16000.0, "until": INF})
	main.hud.visible = false
	var horn := g.hero_of(0, "Midlaner")
	for h in g.heroes:
		_place(h, Arena.core_point(h.team))
	var shown := {}
	for u in g.units:
		var t: String = u.type if u is Monster or u is Minion else ""
		if shown.has(t) or not t in ["small", "blue", "red", "wanderer", "lekron", "siege"]:
			continue
		shown[t] = true
		var p := u.pos
		if t == "siege":
			p = Arena.lane_point("mid", 0, Arena.lane_length("mid") * 0.5 - 900.0, 0.0)
			u.pos = p
			u.prev_pos = p
		elif t == "lekron":
			p = Arena.at(Arena.LEKRON) + Vector2(60, 180)
			u.pos = p
			u.prev_pos = p
		u.facing = Vector2(0.5, 0.86)
		for v in g.units:
			if v is Monster or v is Minion:
				if v != u and v.type == t and v.pos.distance_to(p) < 500.0:
					v.facing = Vector2(0.55, 0.85)
				v.model.rotation.y = atan2(-v.facing.x, -v.facing.y)
		_place(horn, p + Vector2(-380 if t == "lekron" else -260, 170 if t == "lekron" else 60))
		horn.facing = Vector2(0.85, 0.5)
		horn.model.rotation.y = atan2(-horn.facing.x, -horn.facing.y)
		for i in 20:
			horn.prev_pos = horn.pos
			horn.pose.animate(1.0 / 60.0)
		g.look()
		main.camera.distance = 14.5 if t == "lekron" else 8.5 if t in ["small", "siege", "wanderer"] else 9.5
		main.camera._want = main.camera.distance
		_look(p + Vector2(-60, 0))
		await _snap(dir, t)
	get_tree().quit()
