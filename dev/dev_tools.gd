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
		elif a == "--bake":
			_bake()
		elif a == "--check":
			_check()
		elif a.begins_with("--shots="):
			_shots(a.trim_prefix("--shots="))
		elif a.begins_with("--find="):
			_find_fight(int(a.trim_prefix("--find=")))
		elif a.begins_with("--video="):
			_video(int(a.trim_prefix("--video=")))
		elif a == "--input":
			_input_check()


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
	var g := _new_game()
	g.rng.seed = seed_
	for i in g.heroes.size():
		var c := Bot.new(g, g.heroes[i], seed_ * 100 + i)
		c.skill = 0.5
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
	_expect("Q má obnovu 6 s", absf(a.cooldowns["Q"] - 5.0) < 0.05, str(a.cooldowns["Q"]))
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
	_expect("R stáhne ke středu", side.pos.distance_to(_m(600)) < 120.0, str(side.pos))
	_run(g, 0.5)
	_expect("R ubere 200", is_equal_approx(t.hp, 4800.0), str(t.hp))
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
	main.build()
	main.menu.show_start()
	main.game.fx.warm_up(main.game.player.pos)
	await _wait(2.0)
	var button: Button = main.menu._box.get_child(4)
	await _mouse(button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	var g: Game = main.game
	var a := g.hero_of(0, "Midlaner")
	var b := g.hero_of(1, "Midlaner")
	_expect("Tlačítko Hrát spustí zápas", g.running and not main.menu.visible)
	g.controllers.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_place(a, _m(-900))
	await _wait(0.8)
	await _mouse(_screen(_m(-600, 200)), MOUSE_BUTTON_RIGHT)
	_expect("Pravé tlačítko určí cíl pohybu", a.dest.distance_to(_m(-600, 200)) < 40.0, str(a.dest))
	await _wait(1.6)
	_expect("Hrdina dojde na místo", a.pos.distance_to(a.dest) < 5.0, str(a.pos))
	await _mouse(main.hud._rank_rect("Q").get_center(), MOUSE_BUTTON_LEFT)
	_expect("Kliknutí na + naučí Q", a.ranks["Q"] == 1 and a.points == 0)
	a.gain_xp(300.0)
	await _key(KEY_W, true, true)
	await _key(KEY_W, false, true)
	_expect("Ctrl+W naučí W", a.ranks["W"] == 1)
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
	_expect("Pravé tlačítko na minimapě pošle hrdinu", a.has_dest and a.dest.length() < 60.0, str(a.dest))
	main.camera.locked = false
	await _mouse(map.get_global_rect().position + map.to_map(Arena.at(Arena.VENT)), MOUSE_BUTTON_LEFT)
	_expect("Levé tlačítko na minimapě přesune pohled", Arena.to_logic(main.camera._focus).distance_to(Arena.at(Arena.VENT)) < 60.0, str(main.camera._focus))
	for s in g.structures.duplicate():
		if s.team == 1:
			s.invulnerable = false
			g.deal(a, s, 99999.0)
	await _wait(3.2)
	_expect("Zničené jádro ukončí zápas", g.winner == 0 and main.menu.visible)
	print("Hotovo, chyb: %d" % _failed)
	get_tree().quit(1 if _failed else 0)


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
