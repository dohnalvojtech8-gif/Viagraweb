class_name Minimap
extends Control
## Minimapa vpravo dole. Spojenci jsou vidět vždy, soupeři jen na odkrytých místech.

const SIDE := 330.0
const REACH := 7500.0          ## od středu mapy k okraji minimapy, v herních jednotkách
const GOLD := Color(0.85, 0.68, 0.36)
const TEAM := [Color(0.35, 0.72, 1.0), Color(1.0, 0.32, 0.27)]

var game: Game
var hero: Hero
var camera: CameraRig
var _known := {}               ## které tábory byly naposledy plné


func setup(g: Game, h: Hero, fog: Texture2D) -> void:
	game = g
	hero = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_priority = 20
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -SIDE - 16.0
	offset_top = -SIDE - 16.0
	offset_right = -16.0
	offset_bottom = -16.0
	var back := ColorRect.new()
	back.show_behind_parent = true
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/minimap.gdshader")
	m.set_shader_parameter("fog", fog)
	m.set_shader_parameter("terrain", load(Nav.TERRAIN))
	m.set_shader_parameter("reach", REACH)
	back.material = m
	add_child(back)


func _process(_delta: float) -> void:
	queue_redraw()


func to_map(p: Vector2) -> Vector2:
	return Vector2.ONE * SIDE * 0.5 + p * (SIDE * 0.5 / REACH)


## Místo na bojišti pod daným bodem obrazovky.
func to_place(screen: Vector2) -> Vector2:
	var q := (screen - get_global_rect().position).clamp(Vector2.ZERO, Vector2(SIDE, SIDE))
	return (q - Vector2.ONE * SIDE * 0.5) * (REACH / (SIDE * 0.5))


func shows(u: Unit) -> bool:
	return u.alive and game.sees(hero.team, u) and not (u.team != hero.team and u is Hero and _decoy_of(u as Hero))


## Falešná stopa hrdiny. Dokud běží, je na minimapě soupeřů místo něj.
func _decoy_of(h: Hero) -> Decoy:
	for s in game.spells:
		if s is Decoy and s.caster == h and not s.done:
			return s as Decoy
	return null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(1.0), GOLD, false, 2.0)
	_draw_jungle()
	for kind: Unit.Kind in [Unit.Kind.TOWER, Unit.Kind.CORE, Unit.Kind.TREE, Unit.Kind.MINION]:
		for u in game.units:
			if u.kind == kind and shows(u):
				_draw_unit(u)
	for h in game.heroes:
		if h != hero and shows(h):
			_draw_hero(h, 10.0)
	if hero.alive:
		_draw_hero(hero, 12.0)
	for s in game.spells:
		if s is Decoy and s.caster.alive:
			# Vlastní tým vidí stopu průhledně, soupeři ji nerozeznají od hrdiny.
			_draw_face(s.caster as Hero, to_map(s.place()), 10.0, 0.45 if s.caster.team == hero.team else 1.0)
	_draw_view()


## Tábory svítí, když jsou bestie doma. Kde teď nevidíme, platí poslední známý stav.
func _draw_jungle() -> void:
	var j := game.jungle
	for c in j.camps:
		var type: String = c["type"]
		var id: int = c["id"]
		var here: Vector2 = c["pos"]
		if type != "wanderer" and (game.can_see_place(hero.team, here) or game.time < Balance.CAMPS_START + 1.0):
			_known[id] = j.is_up(c)
		if type == "wanderer":
			for m: Monster in c["monsters"]:
				if shows(m):
					draw_circle(to_map(m.pos), 4.5, Color(0, 0, 0, 0.8))
					draw_circle(to_map(m.pos), 3.2, Color(0.6, 1.0, 0.7))
			continue
		var p := to_map(here)
		var up: bool = _known.get(id, false)
		if type == "lekron":
			_gem(p, 10.0, Color(1.0, 0.5, 0.15) if up else Color(0.42, 0.33, 0.30))
			continue
		var color := Color(0.95, 0.82, 0.45)
		if type == "blue":
			color = Color(0.45, 0.65, 1.0)
		elif type == "red":
			color = Color(1.0, 0.4, 0.4)
		_gem(p, 3.8 if type == "small" else 6.0, color if up else Color(0.36, 0.34, 0.38))
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	var v := to_map(j.vent_pos)
	var on := j.vent != Jungle.Vent.QUIET
	draw_circle(v, 9.0, Color(0, 0, 0, 0.8))
	draw_circle(v, 7.0, Color(0.7, 0.4, 1.0) if on else Color(0.34, 0.27, 0.42))
	draw_circle(v, 3.0, Color(0.05, 0.0, 0.1))
	if on:
		draw_arc(v, 11.0 + beat * 5.0, 0, TAU, 28, Color(0.8, 0.55, 1.0, 1.0 - beat * 0.6), 2.0, true)


func _gem(p: Vector2, r: float, color: Color) -> void:
	for k: Array in [[r + 1.8, Color(0, 0, 0, 0.8)], [r, color]]:
		var s: float = k[0]
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), k[1])


## Výřez, který je právě vidět na obrazovce.
func _draw_view() -> void:
	if camera == null:
		return
	var screen := get_viewport_rect().size
	var pts := PackedVector2Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1), Vector2.ZERO]:
		pts.append(to_map(camera.ground_point(corner * screen)).clamp(Vector2.ZERO, Vector2(SIDE, SIDE)))
	draw_polyline(pts, Color(1, 1, 1, 0.75), 1.5, true)


func _draw_unit(u: Unit) -> void:
	var p := to_map(Arena.to_logic(u.visual_position()))
	var color: Color = TEAM[u.team]
	match u.kind:
		Unit.Kind.MINION:
			draw_circle(p, 2.8, Color(0, 0, 0, 0.8))
			draw_circle(p, 2.0, color)
		Unit.Kind.TOWER:
			draw_rect(Rect2(p - Vector2(4, 5.5), Vector2(8, 11)), Color(0, 0, 0, 0.85))
			draw_rect(Rect2(p - Vector2(2.8, 4.3), Vector2(5.6, 8.6)), color)
		Unit.Kind.TREE:
			draw_circle(p, 6.0, Color(0, 0, 0, 0.85))
			draw_circle(p, 4.6, color)
			draw_circle(p, 2.4, Color(0.75, 1.0, 0.45))
		Unit.Kind.CORE:
			draw_circle(p, 10.5, Color(0, 0, 0, 0.85))
			draw_circle(p, 8.5, color)
			draw_circle(p, 5.0, Color(0.08, 0.02, 0.14))


func _draw_hero(h: Hero, r: float) -> void:
	_draw_face(h, to_map(Arena.to_logic(h.visual_position())), r)


func _draw_face(h: Hero, p: Vector2, r: float, strength := 1.0) -> void:
	if strength < 1.0:
		draw_arc(p, r + 1.0, 0, TAU, 28, Color(TEAM[h.team], strength), 2.5, true)
		draw_arc(p, r * 0.45, 0, TAU, 20, Color(TEAM[h.team], strength), 2.0, true)
		return
	draw_circle(p, r + 3.0, Color(0, 0, 0, 0.85))
	Art.round_face(self, h.hero_id, p, r)
	draw_arc(p, r + 1.0, 0, TAU, 28, Color(0.4, 0.95, 0.5) if h == hero else TEAM[h.team], 2.5, true)
