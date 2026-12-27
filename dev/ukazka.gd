extends Node
## Krátké video přímo ze hry po záběrech. Snímky ukládá do složky, mezi záběry se nekreslí.
##   KDE=/tmp/uk ZABERY=q,q2 godot --path . --fixed-fps 30 -- --dev --ukazka
## Bez ZABERY natočí všechny. Potom: ffmpeg -framerate 30 -i %05d.jpg ...

const LIST := ["obr", "chuze", "uder", "uder2", "beh", "beh2", "boj", "rana", "q", "q2", "w", "w2", "e", "e2", "r", "r2"]
const NAMES := {"obr": "Lekron", "chuze": "Lekron: chůze", "uder": "Lekron: úder do země", "uder2": "Lekron: úder do země", "beh": "Rosnar: běh", "beh2": "Rosnar: běh",
	"boj": "Rosnar: útok", "rana": "Rosnar: zásah", "q": "Q  Úponek", "q2": "Q  Úponek", "w": "W  Ostny", "w2": "W  Ostny", "e": "E  Svázaní", "e2": "E  Svázaní", "r": "R  Hladová zahrada", "r2": "R  Hladová zahrada"}

var main: Node3D
var g: Game
var cam: Camera3D
var label: Label
var ros: Hero
var foe: Hero
var foe2: Hero
var giant: Monster
var dir := "/tmp/uk"
var aim: Callable                    ## vrátí [oko, cíl, zorný úhel] v čase záběru
var _shake := 0.0
var _full := {}
var rate := 30.0                    ## stejné jako --fixed-fps, na zkoušku stačí RATE=8


func _ready() -> void:
	main = get_parent().main
	if OS.has_environment("RATE"):
		rate = float(OS.get_environment("RATE"))
	if OS.has_environment("KDE"):
		dir = OS.get_environment("KDE")
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	RenderingServer.render_loop_enabled = false      # jen s --fixed-fps, zapíná se na každý záběr
	seed(5)
	var who := MatchSetup.fresh()
	for x: Array in [[0, "gromar"], [1, "kiril"], [2, "dark-horn"], [3, "vandal"], [4, "rosnar"], [5, "bastin"], [6, "taron"], [7, "naela"], [8, "liora"], [9, "dexa"]]:
		who.slots[x[0]]["hero"] = x[1]
	main.who = who
	main.open()
	main.build()
	g = main.game
	g.controllers.clear()
	g._next_wave = INF
	main.start()
	main.player.set_process(false)
	main.hud.visible = false
	main.camera.edge_pan = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for s in g.structures:
		s.attack_cd = INF                       # věže do záběrů nestřílejí
	g.reveals.append({"team": 0, "pos": Vector2.ZERO, "radius": 16000.0, "until": 1e9})
	ros = g.heroes[4]
	foe = g.heroes[5]
	foe2 = g.heroes[9]
	giant = g.jungle.lekron_camp["monsters"][0]
	for h in g.heroes:
		h.level = 18
		h.refresh_stats()
		h.max_hp *= 3.0
		h.hp = h.max_hp
	for slot: String in Hero.SLOTS:
		ros.ranks[slot] = 3
	for w: WorldEnvironment in main.find_children("*", "WorldEnvironment", true, false):
		w.environment.background_mode = Environment.BG_SKY      # shora obloha vidět není, zblízka ano
	cam = Camera3D.new()
	cam.near = 0.2
	cam.far = 200.0
	add_child(cam)
	cam.current = true
	g.impact.connect(func(a: float) -> void: _shake = minf(_shake + a, 0.5))
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	label = Label.new()
	label.add_theme_font_override("font", load("res://assets/fonts/cinzel.ttf"))
	label.add_theme_font_size_override("font_size", 44)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 8)
	label.position = Vector2(60, 970)
	layer.add_child(label)
	if OS.has_environment("MERIT"):
		await _measure()
		return
	var want := OS.get_environment("ZABERY").split(",", false)
	for x in LIST:
		if want.is_empty() or x in want:
			await call("_" + x)
	print("Ukázka hotová")
	get_tree().quit()


func _process(delta: float) -> void:
	_shake *= exp(-7.0 * delta)


## Rozestaví scénu a chvíli počká, než se všechno usadí.
func _stage(at: Dictionary, settle := 0.6) -> void:
	for h in g.heroes:
		h.alive = true
		h.hp = h.max_hp
		h.clear_effects()
		h.order_stop()
		_put(h, at.get(h, Arena.spawn_point(h.team)))
		for s: String in Hero.SLOTS:
			h.cooldowns[s] = 0.0
	ros.kit.state = 2
	g.look()
	await _wait(settle)


func _put(u: Unit, p: Vector2) -> void:
	u.pos = p
	u.prev_pos = p


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _m(s: float, l := 0.0) -> Vector2:
	return Arena.forward(0) * s + Vector2.ONE * sqrt(0.5) * l


## Bez grafické karty je nejdražší les: na záběr zůstanou jen rostliny u scény a v zorném poli.
func _thin(seconds: float) -> void:
	var views := [aim.call(0.0), aim.call(seconds * 0.5), aim.call(seconds)]
	var look: Array[Vector2] = []
	var eye: Array[Vector2] = []
	var goal: Array[Vector2] = []
	for v: Array in views:
		eye.append(Vector2(v[0].x, v[0].z))
		goal.append(Vector2(v[1].x, v[1].z))
		look.append((Vector2(v[1].x, v[1].z) - eye[-1]).normalized())
	for l: DirectionalLight3D in main.find_children("*", "DirectionalLight3D", true, false):
		l.directional_shadow_max_distance = 38.0
	var close: bool = views[0][2] != 42.0 or (views[0][0] as Vector3).y < 8.0
	for i: MultiMeshInstance3D in main.find_children("*", "MultiMeshInstance3D", true, false):
		if not _full.has(i):
			_full[i] = i.multimesh
		var all: MultiMesh = _full[i]
		var keep := PackedInt32Array()
		var base := i.global_transform
		for k in all.instance_count:
			var at := base * all.get_instance_transform(k).origin
			var p := Vector2(at.x, at.z)
			for n in 3:
				var d := p - eye[n]
				if (close and d.length() < 7.0) or p.distance_to(goal[n]) < (13.0 if close else 21.0) or (close and d.length() < 52.0 and d.normalized().dot(look[n]) > 0.83):
					keep.append(k)
					break
		var m := MultiMesh.new()
		m.transform_format = all.transform_format
		m.use_colors = all.use_colors
		m.use_custom_data = all.use_custom_data
		m.mesh = all.mesh
		m.instance_count = keep.size()
		for k in keep.size():
			m.set_instance_transform(k, all.get_instance_transform(keep[k]))
			if all.use_colors:
				m.set_instance_color(k, all.get_instance_color(keep[k]))
			if all.use_custom_data:
				m.set_instance_custom_data(k, all.get_instance_custom_data(keep[k]))
		i.multimesh = m


## Natočí záběr. cues: čas a co se má stát.
func _film(id: String, seconds: float, cues := []) -> void:
	label.text = NAMES[id]
	var from := cues.duplicate()
	DirAccess.make_dir_recursive_absolute("%s/%s" % [dir, id])
	_thin(seconds)
	var count := int(seconds * rate)
	Zvuk.logging = true                          # zvuky se neztratí, zapíše se jejich snímek a video.py je položí přesně tam
	var heard := []
	for i in count + 4:
		var t := i / rate
		while not from.is_empty() and from[0][0] <= t:
			(from.pop_front()[1] as Callable).call()
		RenderingServer.render_loop_enabled = true
		Zvuk.log_to.clear()
		await get_tree().process_frame
		var a: Array = aim.call(t)
		cam.fov = a[2]
		var jitter := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _shake
		cam.look_at_from_position((a[0] as Vector3) + jitter, (a[1] as Vector3) + jitter)
		await RenderingServer.frame_post_draw
		for x: Array in Zvuk.log_to:
			heard.append([i - 4, x[0], x[1]])
		if i >= 4:
			get_viewport().get_texture().get_image().save_jpg("%s/%s/%05d.jpg" % [dir, id, i - 4], 0.93)
	RenderingServer.render_loop_enabled = false
	var f := FileAccess.open("%s/%s.json" % [dir, id], FileAccess.WRITE)
	f.store_string(JSON.stringify(heard))
	f.close()
	await _wait(3.5)


## Běžná herní kamera.
func _game_view(what: Callable) -> void:
	aim = func(_t: float) -> Array:
		var p: Vector3 = what.call()
		var back := Vector3(0, sin(deg_to_rad(55.0)), cos(deg_to_rad(55.0))) * 19.0
		return [p + Vector3(0, 0.6, 0) + back, p + Vector3(0, 0.6, 0), 42.0]


## Zblízka: angle kolem cíle, výška oka, vzdálenost, spin za sekundu.
func _close(what: Callable, angle: float, up: float, far: float, look_up: float, spin := 0.0, fov := 38.0) -> void:
	aim = func(t: float) -> Array:
		var p: Vector3 = what.call()
		var a := angle + spin * t
		return [p + Vector3(sin(a) * far, up, cos(a) * far), p + Vector3(0, look_up, 0), fov]


func _dir(v: Vector2) -> float:
	return atan2(v.x, v.y)


func _wake() -> void:
	giant.awake = true
	giant.returning = false
	giant.home = Arena.at(Arena.LEKRON)
	giant.max_hp = 1e6
	giant.hp = 1e6
	giant.base_speed = 0.0
	_put(giant, giant.home)
	giant.facing = Vector2.DOWN


func _obr() -> void:
	_wake()
	await _stage({})
	await _wait(2.0)
	_close(func() -> Vector3: return giant.visual_position(), 0.5, 1.7, 9.0, 3.1, -0.2)
	await _film("obr", 4.0)


func _chuze() -> void:
	_wake()
	await _stage({})
	_put(giant, Arena.at(Arena.LEKRON) + Vector2(-330, -330))
	giant.home = giant.pos + Vector2(1300, 1300)
	giant.facing = Vector2(1, 1).normalized()
	giant.base_speed = 235.0
	giant.returning = true
	await _wait(0.5)
	_close(func() -> Vector3: return giant.visual_position(), _dir(Vector2(1, 1)) + 0.45, 2.0, 10.0, 2.8, -0.12)
	await _film("chuze", 4.0)
	giant.returning = false


func _fight() -> Dictionary:
	var h := Arena.at(Arena.LEKRON)
	return {g.heroes[0]: h + Vector2(60, 420), g.heroes[2]: h + Vector2(420, 430), ros: h + Vector2(-380, 380)}


func _uder() -> void:
	_wake()
	await _stage(_fight())
	giant.facing = Vector2.DOWN
	giant.attack_target = g.heroes[0]
	_game_view(func() -> Vector3: return Arena.to_world(Arena.at(Arena.LEKRON) + Vector2(0, 260)))
	await _film("uder", 4.2)
	giant.attack_target = null


func _uder2() -> void:
	_wake()
	await _stage(_fight())
	giant.attack_target = g.heroes[0]
	_close(func() -> Vector3: return giant.visual_position(), -0.65, 2.2, 10.0, 2.4, 0.1, 45.0)
	await _film("uder2", 3.2)
	giant.attack_target = null


func _beh() -> void:
	await _stage({ros: _m(-900, -100)})
	ros.order_move(_m(900, 100))
	_game_view(func() -> Vector3: return ros.visual_position())
	await _wait(0.4)
	await _film("beh", 2.8)


func _beh2() -> void:
	await _stage({ros: _m(-900, -100)})
	ros.order_move(_m(900, 100))
	await _wait(0.4)
	_close(func() -> Vector3: return ros.visual_position(), _dir(_m(1)) + 0.9, 1.5, 4.6, 1.35, -0.18)
	await _film("beh2", 3.5)


func _boj() -> void:
	await _stage({ros: _m(-70), foe: _m(90)})
	ros.order_attack(foe)
	_close(func() -> Vector3: return Arena.to_world(_m(0)), _dir(_m(1, -0.75)), 1.9, 5.4, 1.5, 0.1)
	await _film("boj", 3.8)


func _rana() -> void:
	await _stage({ros: _m(-70), foe: _m(90)})
	var max_hp := ros.max_hp
	ros.max_hp = 1800.0
	ros.hp = 1800.0
	ros.facing = _m(1)
	foe.order_attack(ros)
	_close(func() -> Vector3: return Arena.to_world(_m(-40)), _dir(_m(0.25, 1)), 1.8, 5.0, 1.5, -0.1)
	await _film("rana", 3.4)
	ros.max_hp = max_hp


func _cast(slot: String, p: Vector2) -> Callable:
	return func() -> void: ros.order_cast(slot, p)


func _q() -> void:
	await _stage({ros: _m(-320), foe: _m(280)})
	_game_view(func() -> Vector3: return Arena.to_world(_m(0)))
	await _film("q", 2.8, [[0.4, _cast("Q", foe.pos)], [1.6, _cast("Q", foe.pos)]])


func _q2() -> void:
	await _stage({ros: _m(-320), foe: _m(280)})
	_close(func() -> Vector3: return Arena.to_world(_m(60)), _dir(_m(-0.55, -1)), 2.3, 8.0, 1.2, 0.12, 42.0)
	await _film("q2", 2.8, [[0.4, _cast("Q", foe.pos)], [1.6, _cast("Q", foe.pos)]])


func _w() -> void:
	await _stage({ros: _m(0), foe: _m(150, 40), foe2: _m(-60, 170)})
	_game_view(func() -> Vector3: return Arena.to_world(_m(0)))
	await _film("w", 3.4, [[0.4, _cast("W", ros.pos)]])


func _w2() -> void:
	await _stage({ros: _m(0), foe: _m(150, 40), foe2: _m(-60, 170)})
	_close(func() -> Vector3: return Arena.to_world(_m(0)), -2.0, 3.0, 7.5, 1.0, -0.15, 44.0)
	await _film("w2", 3.0, [[0.3, _cast("W", ros.pos)]])


func _pair() -> Dictionary:
	return {ros: _m(-330), foe: _m(120, 150), foe2: _m(120, -150)}


func _apart() -> void:
	foe.order_move(_m(330, 700))
	foe2.order_move(_m(330, -700))


func _e() -> void:
	await _stage(_pair())
	_game_view(func() -> Vector3: return Arena.to_world(_m(20)))
	await _film("e", 3.6, [[0.4, _cast("E", foe.pos)], [1.6, _apart]])


func _e2() -> void:
	await _stage(_pair())
	_close(func() -> Vector3: return Arena.to_world(_m(120)), _dir(_m(-1, 0.25)), 2.6, 7.6, 1.0, 0.1, 46.0)
	await _film("e2", 3.0, [[0.3, _cast("E", foe.pos)], [1.4, _apart]])


## Zahrada potřebuje ostny z předchozích vteřin.
func _garden() -> void:
	await _stage({ros: _m(-120, -260)}, 0.3)
	ros.order_cast("W", ros.pos)
	await _wait(0.6)
	_put(ros, _m(-60, 260))
	ros.order_cast("W", ros.pos)
	await _wait(3.3)
	_put(ros, _m(-330))
	_put(foe, _m(260, 130))
	_put(foe2, _m(230, -190))
	g.look()
	await _wait(0.4)


func _r() -> void:
	await _garden()
	_game_view(func() -> Vector3: return Arena.to_world(_m(0)))
	await _film("r", 4.0, [[0.4, _cast("R", ros.pos)]])


func _r2() -> void:
	await _garden()
	_close(func() -> Vector3: return Arena.to_world(_m(0, 60)), _dir(_m(-0.4, 1)), 3.6, 10.5, 1.6, -0.1, 46.0)
	await _film("r2", 3.6, [[0.3, _cast("R", ros.pos)]])


## Co stojí nejvíc času při kreslení bez grafické karty.
func _measure() -> void:
	await _stage({ros: _m(-60), foe: _m(60)})
	_close(func() -> Vector3: return Arena.to_world(_m(-10)), 0.5, 1.8, 5.2, 1.4)
	_thin(1.0)
	var e: Environment = main.find_children("*", "WorldEnvironment", true, false)[0].environment
	var world: Node3D = main.find_children("*", "World", true, false)[0]
	var steps := {"nic": func() -> void: pass, "ssao": func() -> void: e.ssao_enabled = false, "glow": func() -> void: e.glow_enabled = false,
		"stiny": func() -> void:
			for l: Light3D in main.find_children("*", "Light3D", true, false):
				l.shadow_enabled = false,
		"svetla": func() -> void:
			for l: Light3D in main.find_children("*", "OmniLight3D", true, false):
				l.visible = false,
		"hrdinove": func() -> void:
			for h in g.heroes:
				h.visible = h == ros or h == foe,
		"mlha": func() -> void:
			for f in main.find_children("*", "SubViewport", true, false):
				(f as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED,
		"mm": func() -> void:
			for f in world.find_children("*", "MultiMeshInstance3D", true, false):
				f.visible = false,
		"svet": func() -> void: world.visible = false}
	RenderingServer.render_loop_enabled = true
	for x: String in steps:
		(steps[x] as Callable).call()
		var t0 := 0
		for i in 4:
			if i == 2:
				t0 = Time.get_ticks_msec()
			await get_tree().process_frame
			var a: Array = aim.call(0.0)
			cam.look_at_from_position(a[0], a[1])
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image()
		print("MERIT ", x, " ", (Time.get_ticks_msec() - t0) / 2, " prvku ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " volani ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
