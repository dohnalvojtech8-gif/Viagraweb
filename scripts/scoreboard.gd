class_name Scoreboard
extends Control
## Tabulka hráčů na klávesu Tab: vlevo můj tým, vpravo soupeři, řádky podle pozic.

const ROW := 92.0
const HEAD := 74.0
const HALF := 740.0
const PAD := 18.0
const ITEM := 38.0
# Vzdálenosti sloupců od vnějšího okraje, pro pravý tým zrcadlově.
const COL_PORTRAIT := 52.0
const COL_NAME := 102.0
const COL_SCORE := 300.0
const COL_MINIONS := 392.0
const COL_ITEMS := 436.0
const TEAM := [Color(0.45, 0.78, 1.0), Color(1.0, 0.42, 0.38)]
const DIM := Color(0.68, 0.66, 0.76)

var game: Game
var hero: Hero
var title_font: FontFile = load("res://assets/fonts/cinzel.ttf")
var portrait: Texture2D = load("res://assets/dark-horn-portret.jpg")
var _font: Font


func setup(g: Game, h: Hero) -> void:
	game = g
	hero = h
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## Hrdina týmu na dané pozici, nebo null, když ji zatím nikdo nehraje.
func player_at(team: int, role: String) -> Hero:
	for h in game.heroes:
		if h.team == team and h.role == role:
			return h
	return null


## U soupeře předměty z chvíle, kdy byl naposledy vidět.
func known_items(h: Hero) -> Array:
	return h.items if h.team == hero.team else h.seen_items


func _text(text: String, at: Vector2, font_size: int, color: Color, align := 0, font: Font = null) -> void:
	var f := font if font else _font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(f, at - Vector2(w * 0.5 * (align + 1), 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	var c := size.x * 0.5
	var h := HEAD + ROW * Hero.ROLES.size() + PAD
	var top := maxf(70.0, size.y * 0.44 - h * 0.5)
	var frame := Rect2(c - HALF, top, HALF * 2.0, h)
	draw_rect(frame, Color(0.03, 0.025, 0.06, 0.95))
	draw_rect(frame, Hud.GOLD, false, 2.0)
	for side: int in [-1, 1]:
		var team := hero.team if side < 0 else 1 - hero.team
		var x := func(offset: float) -> float: return c + side * (HALF - offset)
		_text("Můj tým" if side < 0 else "Soupeři", Vector2(x.call(PAD + 6.0), top + 46), 28, TEAM[team], side, title_font)
		_text("Skóre", Vector2(x.call(COL_SCORE), top + 46), 16, DIM)
		_text("Miniony", Vector2(x.call(COL_MINIONS), top + 46), 16, DIM)
		_text("Předměty", Vector2(x.call(COL_ITEMS + ITEM * 1.5 + 4.0), top + 46), 16, DIM)
	for i in Hero.ROLES.size():
		var role: String = Hero.ROLES[i]
		var y := top + HEAD + ROW * i
		draw_line(Vector2(c - HALF + PAD, y), Vector2(c + HALF - PAD, y), Color(Hud.GOLD, 0.25), 1.0)
		_text(role, Vector2(c, y + ROW * 0.5 + 7), 20, Color(1.0, 0.88, 0.62))
		for side: int in [-1, 1]:
			_draw_player(player_at(hero.team if side < 0 else 1 - hero.team, role), side, c, y)


func _draw_player(h: Hero, side: int, c: float, y: float) -> void:
	var x := func(offset: float) -> float: return c + side * (HALF - offset)
	var mid := y + ROW * 0.5
	var at := Vector2(x.call(COL_PORTRAIT), mid)
	if h == null:
		draw_arc(at, 30, 0, TAU, 40, Color(1, 1, 1, 0.12), 2.0, true)
		_text("zatím neobsazeno", Vector2(x.call(COL_NAME), mid + 6), 17, Color(1, 1, 1, 0.28), side)
		return
	if h == hero:
		draw_rect(Rect2(c - HALF + 3, y + 2, HALF - 80, ROW - 4), Color(0.4, 0.95, 0.5, 0.07))
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 40:
		var o := Vector2.from_angle(TAU * i / 40.0)
		pts.append(at + o * 30)
		uvs.append(Vector2(0.5, 0.5) + o * 0.5)
	draw_colored_polygon(pts, Color.WHITE if h.alive else Color(0.3, 0.3, 0.34), uvs, portrait)
	draw_arc(at, 31, 0, TAU, 40, TEAM[h.team], 2.5, true)
	if not h.alive:
		_text(str(ceili(h.respawn_left)), at + Vector2(0, 9), 26, Color.WHITE)
	var badge := at + Vector2(-side * 23, 23)
	draw_circle(badge, 14, Color(0.05, 0.04, 0.1))
	draw_arc(badge, 14, 0, TAU, 28, Hud.GOLD, 1.5, true)
	_text(str(h.level), badge + Vector2(0, 6), 16, Color.WHITE)
	_text(h.hero_name, Vector2(x.call(COL_NAME), mid + 7), 21, Color.WHITE, side)
	_text("%d-%d-%d" % [h.kills, h.deaths, h.assists], Vector2(x.call(COL_SCORE), mid + 8), 24, Color.WHITE)
	_text(str(h.minion_kills), Vector2(x.call(COL_MINIONS), mid + 8), 22, Color(0.9, 0.88, 0.8))
	var items := known_items(h)
	for i in Hero.ITEM_SLOTS:
		var ix: float = x.call(COL_ITEMS + (i % 3 + 0.5) * (ITEM + 4.0))
		var slot := Rect2(ix - ITEM * 0.5, mid - ITEM - 2.0 + (i / 3) * (ITEM + 4.0), ITEM, ITEM)
		draw_rect(slot, Color(0.1, 0.09, 0.16))
		draw_rect(slot, Color(1, 1, 1, 0.16), false, 1.0)
		if i < items.size():
			# Obchod ještě není, předmět se zatím ukáže prvním písmenem.
			_text(str(items[i]).left(1), slot.get_center() + Vector2(0, 8), 22, Hud.GOLD)
