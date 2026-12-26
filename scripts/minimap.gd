class_name Minimap
extends Control
## Minimapa vpravo dole. Spojenci jsou vidět vždy, soupeři jen na odkrytých místech.

const SIDE := 280.0
const REACH := 6350.0          ## od středu mapy k okraji minimapy, v herních jednotkách
const GOLD := Color(0.85, 0.68, 0.36)
const TEAM := [Color(0.35, 0.72, 1.0), Color(1.0, 0.32, 0.27)]

var game: Game
var hero: Hero
var portrait: Texture2D = load("res://assets/dark-horn-portret.jpg")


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
	m.set_shader_parameter("reach", REACH)
	back.material = m
	add_child(back)


func _process(_delta: float) -> void:
	queue_redraw()


## Místo na minimapě. Otočení odpovídá kameře: modrá vlevo dole, rudá vpravo nahoře.
func to_map(p: Vector2) -> Vector2:
	var q := Vector2(p.x + p.y, p.y - p.x) * sqrt(0.5)
	return Vector2.ONE * SIDE * 0.5 + q * (SIDE * 0.5 / REACH)


func shows(u: Unit) -> bool:
	return u.alive and (u.team == hero.team or game.sees(hero.team, u))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(1.0), GOLD, false, 2.0)
	for kind: Unit.Kind in [Unit.Kind.TOWER, Unit.Kind.CORE, Unit.Kind.MINION]:
		for u in game.units:
			if u.kind == kind and shows(u):
				_draw_unit(u)
	for h in game.heroes:
		if h != hero and shows(h):
			_draw_hero(h, 11.0)
	if hero.alive:
		_draw_hero(hero, 13.0)


func _draw_unit(u: Unit) -> void:
	var p := to_map(LaneMap.to_logic(u.visual_position()))
	var color: Color = TEAM[u.team]
	match u.kind:
		Unit.Kind.MINION:
			draw_circle(p, 3.4, Color(0, 0, 0, 0.8))
			draw_circle(p, 2.4, color)
		Unit.Kind.TOWER:
			draw_rect(Rect2(p - Vector2(5, 7), Vector2(10, 14)), Color(0, 0, 0, 0.85))
			draw_rect(Rect2(p - Vector2(3.5, 5.5), Vector2(7, 11)), color)
		Unit.Kind.CORE:
			draw_circle(p, 10.5, Color(0, 0, 0, 0.85))
			draw_circle(p, 8.5, color)
			draw_circle(p, 5.0, Color(0.08, 0.02, 0.14))


func _draw_hero(h: Hero, r: float) -> void:
	var p := to_map(LaneMap.to_logic(h.visual_position()))
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 24:
		var o := Vector2.from_angle(TAU * i / 24.0)
		pts.append(p + o * r)
		uvs.append(Vector2(0.5, 0.5) + o * 0.46)
	draw_circle(p, r + 3.5, Color(0, 0, 0, 0.85))
	draw_colored_polygon(pts, Color.WHITE, uvs, portrait)
	draw_arc(p, r + 1.0, 0, TAU, 28, Color(0.4, 0.95, 0.5) if h == hero else TEAM[h.team], 2.5, true)
