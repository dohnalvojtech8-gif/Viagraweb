extends Node
## Snímky nových ultimátek a spellů: CO=dark-horn,cas godot --path . --fixed-fps 60 -- --dev --novinky=/tmp/nov
## Jména: osm hrdinů, cas, naklon, stopa, sazka, dluh. Bez CO všechny.

const ALL := ["dark-horn", "vandal", "bastin", "kiril", "taron", "murgan", "liora", "orsek", "cas", "naklon", "sazka", "dluh"]
const WHEN := {"dark-horn": [0.5, 1.6, 2.9, 3.35], "vandal": [0.35, 0.9, 1.5, 2.2], "bastin": [0.6, 2.2, 3.9, 4.15], "kiril": [0.35, 0.8, 2.0, 3.0], "taron": [0.3, 1.0, 2.0, 2.8],
	"murgan": [0.7, 1.2, 1.7, 3.0], "liora": [0.5, 1.0, 2.0, 3.0], "orsek": [0.4, 1.4, 2.62, 2.9], "cas": [0.2, 1.0, 1.9, 2.25], "naklon": [0.2, 0.8, 1.8, 2.8], "sazka": [0.2, 1.0, 1.6, 2.4], "dluh": [0.12, 0.8, 2.0, 3.1]}

var dir := ""
var main: Node3D
var g: Game


func _m(s: float, l := 0.0) -> Vector2:
	return Arena.forward(0) * s + Vector2.ONE * sqrt(0.5) * l


func _put(u: Unit, at: Vector2) -> void:
	u.pos = at
	u.prev_pos = at


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await get_tree().physics_frame


func _ready() -> void:
	await get_tree().process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var res := OS.get_environment("RES").split_floats("x")
	DisplayServer.window_set_size(Vector2i(int(res[0]), int(res[1])) if res.size() == 2 else Vector2i(960, 540))
	var want := OS.get_environment("CO")
	var list: Array = want.split(",") if want != "" else ALL
	var who := MatchSetup.fresh()
	var heroes: Array = list.map(func(x: String) -> String: return x.trim_prefix("fx-")).filter(func(x: String) -> bool: return HeroData.HEROES.has(x))
	for x: String in heroes:
		who.slots[Hero.ROLES.find(HeroData.of(x)["role"])]["hero"] = x
	who.slots[5]["hero"] = "gromar"
	who.slots[6]["hero"] = "taron"
	main.who = who
	main.open()
	main.build()
	g = main.game
	g.controllers.clear()
	g._next_wave = INF
	main.start()
	main.camera.edge_pan = false
	for x: String in list:
		if Balance.MONSTERS.has(x):
			await _beast(x)
		elif x.begins_with("fx-"):
			await _kit(x)
		else:
			await _film(x)
	print("Hotovo")
	get_tree().quit()


func _film(what: String) -> void:
	RenderingServer.render_loop_enabled = false
	var h := g.heroes[2]
	for o in g.heroes:
		if o.hero_id == what and o.team == 0:
			h = o
	for s in g.spells.duplicate():
		g.end_spell(s)
	for o in g.heroes:
		o.max_hp = 9000.0
		o.hp = 9000.0
		o.alive = true
		o.clear_effects()
		o.order_stop()
		_put(o, Arena.spawn_point(o.team))
	h.level = 16
	for s: String in Hero.SLOTS:
		h.ranks[s] = 3
		h.cooldowns[s] = 0.0
	var foe := g.heroes[5]
	var foe2 := g.heroes[7]
	var place: Vector2 = _m(0) if what != "murgan" else _m(200)
	var at := func(s: float, l := 0.0) -> Vector2: return place + _m(s, l)
	_put(h, at.call(-150))
	_put(foe, at.call(200))
	_put(foe2, at.call(280, 200))
	main.camera.hero = h
	main.camera.snap_to(h.visual_position())
	g.look()
	if what == "taron":
		h.order_cast("Q", foe.pos)
		await _wait(0.4)
		h.order_move(at.call(-100, -400))
		await _wait(1.4)
		h.order_attack(foe)
		await _wait(1.8)
	RenderingServer.render_loop_enabled = true
	await _wait(0.1)
	var bolt := func(from: Unit, to: Vector2) -> void:
		var shot := LineShot.new(from, from.pos, (to - from.pos).normalized(), {"speed": 900.0, "width": 50.0, "range": 1200.0}, {"kind": "spear", "color": Color(0.3, 0.7, 1.0)}, func(u: Unit) -> void: g.deal(from, u, 200.0, "Q"))
		shot.power = 200.0
		g.add_spell(shot)
	match what:
		"dark-horn": h.order_cast("R", at.call(150))
		"vandal": h.order_cast("R", at.call(-50, -350), at.call(300, 300))
		"bastin": h.order_cast("R", h.pos)
		"cas":
			bolt.call(foe, h.pos)
			bolt.call(foe2, h.pos)
			await _wait(0.1)
			Extras.use("cas", h, at.call(50), at.call(400))
		"naklon": Extras.use("naklon", h, at.call(200), at.call(200, 400))
		"sazka": Extras.use("sazka", h, foe.pos)
		"dluh": Extras.use("dluh", h, h.pos)
		_: print(what, " ", h.order_cast("R", at.call(150) if what != "murgan" else at.call(200)))
	var now := 0.0
	var k := 0
	for t: float in WHEN[what]:
		if what in ["dark-horn", "bastin"] and k < 3:
			for i in 2:
				bolt.call([foe, foe2][i], h.pos if what == "bastin" else at.call(150))
		if what == "vandal" and k == 1:
			h.order_cast("Q", at.call(-50, -350))
		RenderingServer.render_loop_enabled = true
		await _wait(t - now)
		now = t
		get_viewport().get_texture().get_image().save_jpg("%s/%s-%d.jpg" % [dir, what, k], 0.85)
		k += 1
	RenderingServer.render_loop_enabled = false


## Bestie zblízka: klid, běh za hrdinou, úder, zásah a smrt.
func _beast(type: String) -> void:
	RenderingServer.render_loop_enabled = false
	var h := g.heroes[2]
	h.max_hp = 9000.0
	h.hp = 9000.0
	var m := Monster.new()
	m.setup(g, -1, _m(0))
	m.configure(type, _m(0), 10.0)
	m.camp = {"id": 99, "type": type, "side": 0, "pos": _m(0), "monsters": [m] as Array[Monster], "next": INF}
	m.facing = Vector2(0.9, 0.4)
	g.add_unit(m)
	_put(h, _m(-330, 60))
	main.hud.visible = false
	main.camera.locked = false
	main.camera.distance = 9.0
	main.camera._want = 9.0
	main.camera.snap_to(m.visual_position())
	g.look()
	var k := 0
	for step: Array in [[0.4, ""], [0.5, "hit"], [0.25, ""], [0.15, ""], [0.15, ""], [0.3, "run"], [0.5, ""], [0.1, ""], [0.1, ""], [0.1, ""], [0.9, "hit"], [0.0, "kill"], [0.3, ""], [0.3, ""], [0.6, ""], [1.0, ""]]:
		if step[1] == "hit":
			g.deal(h, m, 60.0)
		elif step[1] == "run":
			h.order_move(_m(-700, 500))
		elif step[1] == "kill":
			g.deal(h, m, 99999.0)
		RenderingServer.render_loop_enabled = true
		await _wait(step[0])
		if is_instance_valid(m):
			main.camera.snap_to(m.visual_position())
		await _wait(0.06)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s-%d.jpg" % [dir, type, k], 0.85)
		k += 1
	RenderingServer.render_loop_enabled = false


## Běžné schopnosti jednoho hrdiny: ke každé pár snímků po seslání.
func _kit(what: String) -> void:
	RenderingServer.render_loop_enabled = false
	var id := what.trim_prefix("fx-")
	var h := g.heroes[0]
	for o in g.heroes:
		if o.hero_id == id and o.team == 0:
			h = o
	var foe := g.heroes[5]
	var foe2 := g.heroes[7]
	main.hud.visible = false
	main.camera.locked = false
	main.camera.distance = 15.0
	main.camera._want = 15.0
	var k := 0
	for slot: String in (OS.get_environment("SLOT") if OS.has_environment("SLOT") else "QWER"):
		for s in g.spells.duplicate():
			g.end_spell(s)
		for o in g.heroes:
			o.max_hp = 9000.0
			o.hp = 9000.0
			o.alive = true
			o.clear_effects()
			o.order_stop()
			_put(o, Arena.spawn_point(o.team))
		h.level = 16
		for s: String in Hero.SLOTS:
			h.ranks[s] = 3
			h.cooldowns[s] = 0.0
		var close: bool = HeroData.of(id)["range"] < 300.0
		_put(h, _m(-150))
		_put(foe, _m(60 if close else 300))
		_put(foe2, _m(130 if close else 420, 160))
		main.camera.snap_to(Arena.to_world(_m(80)))
		g.look()
		await _wait(1.2)
		RenderingServer.render_loop_enabled = true
		await _wait(0.1)
		print(slot, " ", h.order_cast(slot, foe.pos))
		for wait: float in [0.3, 0.17, 0.34]:
			await _wait(wait)
			get_viewport().get_texture().get_image().save_jpg("%s/%s-%d.jpg" % [dir, what, k], 0.85)
			k += 1
		RenderingServer.render_loop_enabled = false
