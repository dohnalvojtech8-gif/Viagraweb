extends Node
## Zkoušky bez hráče. Spouští se jen z příkazové řádky:
##   godot --headless --path . -- --dev --sim=1      zápas dvou botů
##   godot --headless --path . -- --dev --check      kontrola pravidel
##   godot --path . -- --dev --input                 myš a klávesy (potřebuje okno)
##   godot --path . --write-movie /tmp/v.avi --fixed-fps 30 -- --dev --video=1  krátká ukázka
##   godot --path . -- --dev --shots=/tmp/obrazky    snímky ze hry

var main: Node3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sim="):
			_simulate(int(a.trim_prefix("--sim=")))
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


func _new_game() -> Game:
	var g := Game.new()
	main.add_child(g)
	g.setup(true)
	g.running = false
	return g


func _simulate(seed_: int) -> void:
	var g := _new_game()
	var a := g.heroes[0] as DarkHorn
	var b := g.heroes[1] as DarkHorn
	g.controllers = [Bot.new(g, a, b, seed_ * 2), Bot.new(g, b, a, seed_ * 2 + 1)]
	# Modrý hraje jako zkušenější hráč, rudý jako soupeř ve hře.
	(g.controllers[0] as Bot).skill = 0.9
	g.running = true
	var step := 1.0 / 60.0
	var most := 0
	var away := [0, 0]
	while g.running and g.time < 2700.0:
		g.tick(step)
		for i in 2:
			if not g.heroes[i].alive or g.controllers[i].retreating:
				away[i] += 1
		most = maxi(most, g.units.size())
		if int(g.time) % 300 == 0 and int(g.time - step) % 300 != 0:
			print("  %2d min: úroveň %d/%d, miniony %d/%d, zabití %d/%d, věže %d/%d" % [int(g.time) / 60, a.level, b.level,
				a.minion_kills, b.minion_kills, a.kills, b.kills, _towers(g, 0), _towers(g, 1)])
	print("SIM %d: vítěz %d, čas %.1f min, úroveň %d/%d, zlato %d/%d, nejvíc jednotek %d" % [seed_, g.winner, g.time / 60.0,
		a.level, b.level, roundi(a.gold), roundi(b.gold), most])
	print("  mimo linii (s): ", away[0] / 60, " / ", away[1] / 60, ", smrti ", a.deaths, "/", b.deaths)
	get_tree().quit(0 if g.winner >= 0 else 1)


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
	var g := _new_game()
	g._next_wave = INF
	var a := g.heroes[0] as DarkHorn
	var b := g.heroes[1] as DarkHorn

	_place(a, Vector2.ZERO)
	a.order_move(Vector2(330, 0))
	_run(g, 1.05)
	_expect("Pohyb 330 jednotek za sekundu", a.pos.distance_to(Vector2(330, 0)) < 2.0, str(a.pos))
	a.order_move(Vector2(-3000, 0))
	_run(g, 12.0)
	_expect("Obejde vlastní věž", a.pos.distance_to(Vector2(-3000, 0)) < 5.0, str(a.pos))
	a.order_move(Vector2(0, 5000))
	_run(g, 14.0)
	_expect("Nevyjde z mapy", LaneMap.walk_distance(a.pos) < 1.0, str(a.pos))

	_place(a, Vector2.ZERO)
	a.order_stop()
	var m := _dummy(g, Vector2(400, 0))
	m.hp = 60.0
	a.gold = 0.0
	a.order_attack(m)
	_run(g, 0.9)
	_expect("Útok ubere 50", is_equal_approx(m.hp, 10.0), str(m.hp))
	_run(g, 1.6)
	_expect("Last hit dá zlato", a.gold == 60.0 and a.minion_kills == 1, str(a.gold))
	_expect("Zkušenosti za miniona poblíž", a.xp == 90.0, str(a.xp))
	var m2 := _dummy(g, Vector2(300, 0))
	g.deal(null, m2, 9999.0)
	_expect("Bez last hitu jen zkušenosti", a.gold == 60.0 and a.xp == 180.0, "%s %s" % [a.gold, a.xp])

	_expect("R se na 1. úrovni naučit nedá", not a.can_rank_up("R"))
	a.gain_xp(20000.0)
	_expect("Nejvyšší úroveň je 18", a.level == 18 and a.points == 18, str(a.level))
	_expect("Životy na 18. úrovni", is_equal_approx(a.max_hp, 540.0 + 95.0 * 17), str(a.max_hp))
	for s: String in ["Q", "W", "E", "R"]:
		for i in 6:
			a.rank_up(s)
	_expect("Stupně schopností 5/5/5/3", a.ranks == {"Q": 5, "W": 5, "E": 5, "R": 3} and a.points == 0, str(a.ranks))
	a.ranks = {"Q": 1, "W": 1, "E": 1, "R": 1}

	var t := _dummy(g, Vector2(600, 0))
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
	_expect("Q odpálí značku", is_equal_approx(t.hp, 5000.0 - 80.0 - a.mark_damage()), str(t.hp))
	t.hp = 5000.0
	var side := _dummy(g, Vector2(600, 250))
	side.hp = 700.0
	a.order_cast("R", t.pos)
	_run(g, 1.3)
	_expect("R stáhne ke středu", side.pos.distance_to(Vector2(600, 0)) < 120.0, str(side.pos))
	_run(g, 0.5)
	_expect("R ubere 200", is_equal_approx(t.hp, 4800.0), str(t.hp))
	var from := a.pos
	a.order_cast("E", a.pos + Vector2(0, 400))
	_expect("E skryje", a.untargetable)
	_run(g, 0.6)
	_expect("E přenese", not a.untargetable and absf(a.pos.distance_to(from) - 400.0) < 5.0, str(a.pos))

	var outer := g.structures[6]
	_expect("Druhá věž je chráněná první", g.structures[7].invulnerable and not outer.invulnerable)
	_expect("Jádro je chráněné", g.cores[1].invulnerable)
	_place(b, Vector2(7650, 0))
	b.hp = 1.0
	a.gold = 0.0
	g.deal(a, b, 5.0)
	_expect("First blood dá 300 + 100", not b.alive and a.kills == 1 and a.gold == 400.0, str(a.gold))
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
		paid.append(a.gold)
	_expect("Double až penta kill a nová série", paid == [350.0, 400.0, 450.0, 600.0, 300.0, 300.0], str(paid))
	b.alive = true
	b.hp = b.max_hp
	_place(a, Vector2(1200, 0))
	a.hp = a.max_hp
	_run(g, 2.0)
	_expect("Věž střílí na hrdinu", a.hp < a.max_hp - 100.0, str(a.hp))
	for u in g.units.duplicate():
		if u is Minion:
			g.units.erase(u)
	_place(a, Vector2.ZERO)
	_place(b, Vector2(1190, 0))
	_expect("Soupeř v dohledu je vidět", g.sees(0, b) and g.sees(1, a))
	_place(b, Vector2(1210, 0))
	_expect("Soupeř za dohledem není vidět", not g.sees(0, b))
	b.items = ["Meč"] as Array[String]
	_run(g, 0.05)
	_expect("Neviděnému soupeři se předměty neodkryjí", b.seen_items.is_empty())
	_place(b, Vector2(1100, 0))
	_run(g, 0.05)
	_expect("Viděnému soupeři se předměty odkryjí", b.seen_items == b.items)
	_place(b, Vector2(4000, 0))
	b.order_stop()
	b.items.append("Štít")
	_run(g, 0.05)
	_expect("Po zmizení zůstanou poslední viděné", b.seen_items == (["Meč"] as Array[String]), str(b.seen_items))
	_place(a, Vector2.ZERO)
	_place(b, Vector2(1210, 0))
	_expect("Věže jsou vidět vždy", g.sees(0, g.structures[8]))
	print("Hotovo, chyb: %d" % _failed)
	get_tree().quit(1 if _failed else 0)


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
	return main.camera.unproject_position(LaneMap.to_world(p))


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
	var a := g.heroes[0] as DarkHorn
	var b := g.heroes[1] as DarkHorn
	_expect("Tlačítko Hrát spustí zápas", g.running and not main.menu.visible)
	g.controllers.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_place(a, Vector2(-900, 0))
	await _wait(0.8)
	await _mouse(_screen(Vector2(-600, 200)), MOUSE_BUTTON_RIGHT)
	_expect("Pravé tlačítko určí cíl pohybu", a.dest.distance_to(Vector2(-600, 200)) < 40.0, str(a.dest))
	await _wait(1.6)
	_expect("Hrdina dojde na místo", a.pos.distance_to(a.dest) < 5.0, str(a.pos))
	await _mouse(main.hud._rank_rect("Q").get_center(), MOUSE_BUTTON_LEFT)
	_expect("Kliknutí na + naučí Q", a.ranks["Q"] == 1 and a.points == 0)
	a.gain_xp(300.0)
	await _key(KEY_W, true, true)
	await _key(KEY_W, false, true)
	_expect("Ctrl+W naučí W", a.ranks["W"] == 1)
	_place(b, Vector2(-100, 200))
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
	main.camera.snap_to(LaneMap.to_world(Vector2(3000, 0)))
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
	_place(b, a.pos + Vector2(300, 0))
	await _wait(0.2)
	_expect("Viděný soupeř je na mapě i minimapě", b.visible and map.shows(b))
	_place(b, Vector2(6000, 300))
	b.order_stop()
	await _wait(0.2)
	_expect("Skrytý soupeř není nikde", not b.visible and not map.shows(b) and map.shows(a))
	var before := a.dest
	await _mouse(map.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	_expect("Klik na minimapu hrdinu nikam nepošle", a.dest == before)
	for s in g.structures.duplicate():
		if s.team == 1:
			s.invulnerable = false
			g.deal(a, s, 99999.0)
	await _wait(3.2)
	_expect("Zničené jádro ukončí zápas", g.winner == 0 and main.menu.visible)
	print("Hotovo, chyb: %d" % _failed)
	get_tree().quit(1 if _failed else 0)


# --- Ukázka ---

## Souboj na 9. úrovni uprostřed linie, pro stejné číslo vždy stejný.
func _stage(g: Game, seed_: int) -> void:
	var a := g.heroes[0] as DarkHorn
	var b := g.heroes[1] as DarkHorn
	g.controllers = [Bot.new(g, a, b, seed_ * 2), Bot.new(g, b, a, seed_ * 2 + 1)]
	for c: Bot in g.controllers:
		c.skill = 0.8
	for i in 56 * 60:
		g.tick(1.0 / 60.0)
	for h: DarkHorn in [a, b]:
		while h.level < 9:
			h.gain_xp(100.0)
		h.hp = h.max_hp
		h.last_kill_time = -1000.0


## Najde souboj, ve kterém se pořád něco děje.
func _find_fight(first: int) -> void:
	for seed_ in range(first, first + 25):
		var g := _new_game()
		_stage(g, seed_)
		var a := g.heroes[0]
		var b := g.heroes[1]
		var kills := [a.kills, b.kills]
		var log_ := []
		var calm := 0.0
		var longest := 0.0
		var before := a.hp + b.hp
		for i in 18 * 60:
			g.tick(1.0 / 60.0)
			var now := a.hp + b.hp
			calm = 0.0 if now < before - 40.0 else calm + 1.0 / 60.0
			longest = maxf(longest, calm)
			before = now
			if a.kills + b.kills > kills[0] + kills[1] + log_.size():
				log_.append("%.1f %s" % [i / 60.0, "modrý" if a.kills > kills[0] else "rudý"])
		print("SOUBOJ %d: nejdelší klid %.1f s, zabití %s, životy %d/%d" % [seed_, longest, log_, a.hp, b.hp])
		g.free()
	get_tree().quit()


func _video(seed_: int) -> void:
	await get_tree().process_frame
	main.build()
	main.start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.camera.edge_pan = false
	main.player.set_process(false)
	_stage(main.game, seed_)
	main.camera.snap_to(main.game.player.visual_position())
	await _wait(18.0)
	get_tree().quit()


# --- Snímky ---

func _snap(dir: String, name_: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name_])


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
	var g: Game = main.game
	var a := g.heroes[0] as DarkHorn
	var b := g.heroes[1] as DarkHorn
	# Hodiny posouvá zkouška sama, vykreslují se jen snímky, které chceme vidět.
	g.running = false
	var pilot := Bot.new(g, a, b, 8)
	g.controllers.append(pilot)
	var advance := func(seconds: float) -> void:
		for i in int(seconds * 60.0):
			g.tick(1.0 / 60.0)
	advance.call(4.0)
	main.camera.snap_to(a.visual_position())
	await _snap(dir, "1-zakladna")
	advance.call(62.0)
	main.camera.snap_to(a.visual_position())
	await _snap(dir, "2-linie")
	advance.call(25.0)
	main.camera.snap_to(a.visual_position())
	await _snap(dir, "2b-minimapa")
	main.hud.scoreboard.visible = true
	await _snap(dir, "2c-tabulka")
	main.hud.scoreboard.visible = false
	g.controllers.clear()
	for h: DarkHorn in [a, b]:
		h.gain_xp(4000.0)
		for i in 3:
			for s: String in ["R", "Q", "W", "E"]:
				h.rank_up(s)
		h.hp = h.max_hp
		h.order_stop()
	_place(a, Vector2(-350, 150))
	_place(b, Vector2(330, -40))
	main.camera.snap_to(LaneMap.to_world(Vector2(0, 0)))
	main.camera.locked = false
	a.order_cast("W", b.pos)
	advance.call(0.9)
	await _snap(dir, "3-w")
	a.order_cast("Q", b.pos)
	advance.call(0.40)
	await _snap(dir, "4-q")
	a.order_cast("R", b.pos + Vector2(60, 60))
	advance.call(0.8)
	await get_tree().create_timer(0.1).timeout
	await _snap(dir, "5-r")
	_place(a, Vector2(1150, 120))
	main.camera.locked = true
	main.camera.snap_to(a.visual_position())
	a.cooldowns["Q"] = 0.0
	g.running = true
	main.player.aiming = "Q"
	await _snap(dir, "6-vez")
	main.menu.show_end(true, a, g.time)
	await _snap(dir, "7-konec")
	get_tree().quit()
