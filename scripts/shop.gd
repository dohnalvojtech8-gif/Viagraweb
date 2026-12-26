class_name Shop
extends Control
## Okno obchodu podle schválené předlohy: vlevo druhy, uprostřed předměty, vpravo podrobnosti.
## Prohlížet jde kdykoli, nakupovat jen na základně nebo po smrti.

const SIZE := Vector2(1500, 860)
const LEFT := 226.0
const RIGHT := 330.0
const HEAD := 128.0
const FOOT := 104.0
const CARD := Vector2(296, 112)
const GAP := 14.0
const GOLD := Color(0.85, 0.68, 0.36)
const BACK := Color(0.035, 0.05, 0.085, 0.97)
const CELL := Color(0.075, 0.095, 0.145)
const DIM := Color(0.66, 0.7, 0.8)
const RECOMMENDED := "best"

var game: Game
var hero: Hero
var title_font: FontFile = load("res://assets/fonts/cinzel.ttf")
var _font: Font
var _tab := RECOMMENDED
var _selected := ""
var _place := -1                ## vybrané místo v inventáři, kvůli prodeji
var _search: LineEdit
var _scroll := 0.0
var _message := ""
var _message_left := 0.0
var _good := false
var _hot: Array[Dictionary] = []   ## místa, na která jde kliknout: rect, call


func setup(g: Game, h: Hero) -> void:
	game = g
	hero = h
	_font = ThemeDB.fallback_font
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	clip_contents = false
	_search = LineEdit.new()
	_search.placeholder_text = "Hledat předmět…"
	_search.position = Vector2(SIZE.x - RIGHT - 262, 74)
	_search.size = Vector2(240, 38)
	_search.add_theme_font_size_override("font_size", 18)
	var look := StyleBoxFlat.new()
	look.bg_color = CELL
	look.border_color = Color(GOLD, 0.5)
	look.set_border_width_all(1)
	look.content_margin_left = 12
	_search.add_theme_stylebox_override("normal", look)
	_search.add_theme_stylebox_override("focus", look)
	_search.text_changed.connect(func(_t: String) -> void: _scroll = 0.0)
	_search.text_submitted.connect(func(_t: String) -> void: _search.release_focus())
	add_child(_search)
	_selected = hero.data["items"][0]


func toggle() -> void:
	visible = not visible
	_message_left = 0.0
	_search.release_focus()
	_search.text = ""


func covers(p: Vector2) -> bool:
	return visible and get_global_rect().has_point(p)


func _process(delta: float) -> void:
	if not visible:
		return
	position = ((get_parent_control().size - SIZE) * 0.5 - Vector2(0, 62)).max(Vector2.ZERO)
	_message_left -= delta
	queue_redraw()


## Předměty právě vybrané skupiny, nebo výsledek hledání.
func listed() -> Array:
	var ask := plain(_search.text.strip_edges())
	if ask != "":
		return Items.ALL.keys().filter(func(id: String) -> bool:
			return plain(Items.ALL[id]["name"]).contains(ask) or plain(Items.KINDS[Items.ALL[id]["kind"]]).contains(ask))
	if _tab == RECOMMENDED:
		var out := []
		for id: String in hero.data["items"]:
			var base: String = Items.ALL[id]["from"]
			if base not in out:
				out.append(base)
			out.append(id)
		out.append("lektvar")
		return out
	return Items.ALL.keys().filter(func(id: String) -> bool: return Items.ALL[id]["kind"] == _tab)


## Hledání nerozlišuje háčky, čárky a velikost písmen.
static func plain(text: String) -> String:
	var out := text.to_lower()
	const FROM := "áčďéěíňóřšťúůýž"
	const TO := "acdeeinorstuuyz"
	for i in FROM.length():
		out = out.replace(FROM[i], TO[i])
	return out


func _say(text: String, good: bool) -> void:
	_message = text
	_good = good
	_message_left = 3.0


func why_not(id: String) -> String:
	if not hero.can_shop():
		return "Nakupovat jde jen na základně. Vrať se klávesou B."
	return Items.problem(id, hero.items, hero.potions, hero.gold)


func buy_selected() -> void:
	var why := why_not(_selected)
	if why != "":
		_say(why, false)
	elif hero.order_buy(_selected):
		_say("Koupeno: %s" % Items.ALL[_selected]["name"], true)


func sell_selected() -> void:
	var place := _place if _place >= 0 and _place < hero.items.size() else hero.items.find(_selected)
	if place < 0:
		_say("Nejdřív dole vyber předmět, který chceš prodat", false)
	elif not hero.can_shop():
		_say("Prodávat jde jen na základně", false)
	else:
		var name_: String = Items.ALL[hero.items[place]]["name"]
		if hero.order_sell(place):
			_say("Prodáno: %s" % name_, true)
	_place = -1


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	accept_event()
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			_scroll -= 70.0
		MOUSE_BUTTON_WHEEL_DOWN:
			_scroll += 70.0
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
			_search.release_focus()
			for h in _hot:
				if (h["rect"] as Rect2).has_point(event.position):
					(h["call"] as Callable).call()
					# Pravým tlačítkem nebo dvojklikem se předmět rovnou koupí.
					if h.get("item", false) and (event.button_index == MOUSE_BUTTON_RIGHT or event.double_click):
						buy_selected()
					return


func rect_of(what: String) -> Rect2:
	for h in _hot:
		if h.get("id", "") == what:
			return Rect2(global_position + (h["rect"] as Rect2).position, (h["rect"] as Rect2).size)
	return Rect2()


# --- Kreslení ---

func _text(text: String, at: Vector2, font_size: int, color: Color, align := -1, font: Font = null) -> void:
	var f := font if font else _font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(f, at - Vector2(w * 0.5 * (align + 1), 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _wrap(text: String, at: Vector2, width: float, font_size: int, color: Color) -> float:
	draw_multiline_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1, color)
	return _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y


func _on(rect: Rect2, id: String, call_: Callable, is_item := false) -> bool:
	_hot.append({"rect": rect, "id": id, "call": call_, "item": is_item})
	return rect.has_point(get_local_mouse_position())


func _draw() -> void:
	_hot.clear()
	draw_rect(Rect2(Vector2.ZERO, SIZE).grow(5.0), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(Vector2.ZERO, SIZE), BACK)
	var x := LEFT
	var list := listed()
	var area := Rect2(LEFT, HEAD, SIZE.x - LEFT - RIGHT, SIZE.y - HEAD - FOOT)
	_draw_cards(list, area)
	# Pruhy přes okraje seznamu, aby karty při posouvání nepřečnívaly.
	draw_rect(Rect2(LEFT, 0, area.size.x, HEAD - 6), Color(BACK, 1.0))
	draw_rect(Rect2(LEFT, area.end.y, area.size.x, FOOT), Color(BACK, 1.0))
	draw_rect(Rect2(0, 0, SIZE.x, 58), Color(0.05, 0.075, 0.125))
	draw_rect(Rect2(Vector2.ZERO, SIZE), GOLD, false, 2.0)
	draw_rect(Rect2(Vector2.ZERO, SIZE).grow(-5.0), Color(GOLD, 0.3), false, 1.0)
	for v: float in [LEFT, SIZE.x - RIGHT]:
		draw_line(Vector2(v, 58), Vector2(v, SIZE.y), Color(GOLD, 0.35), 1.0)
	draw_line(Vector2(0, 58), Vector2(SIZE.x, 58), Color(GOLD, 0.6), 1.0)
	_draw_title()
	_text("Zlato", Vector2(x + 24, 100), 20, DIM)
	_text(str(int(hero.gold)), Vector2(x + 84, 102), 28, Color(1.0, 0.82, 0.35))
	if not hero.can_shop():
		_text("Jen na prohlížení, nakupuje se na základně", Vector2(x + 200, 100), 17, Color(1.0, 0.62, 0.45))
	_draw_tabs()
	_draw_detail()
	_draw_inventory()
	var close := Rect2(SIZE.x - 50, 12, 36, 36)
	var over := _on(close, "close", toggle)
	draw_rect(close, CELL.lightened(0.15 if over else 0.0))
	draw_rect(close, Color(GOLD, 0.6), false, 1.0)
	var c := close.get_center()
	draw_line(c - Vector2(8, 8), c + Vector2(8, 8), Color.WHITE, 2.5, true)
	draw_line(c + Vector2(-8, 8), c + Vector2(8, -8), Color.WHITE, 2.5, true)


func _draw_title() -> void:
	var c := SIZE.x * 0.5
	var pts := PackedVector2Array([Vector2(c - 190, 14), Vector2(c - 160, -26), Vector2(c + 160, -26), Vector2(c + 190, 14), Vector2(c + 160, 48), Vector2(c - 160, 48), Vector2(c - 190, 14)])
	draw_colored_polygon(pts.slice(0, 6), Color(0.05, 0.075, 0.125))
	draw_polyline(pts, GOLD, 2.5, true)
	for y: float in [-26.0, 48.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(c, y - 8), Vector2(c + 8, y), Vector2(c, y + 8), Vector2(c - 8, y)]), Color(0.45, 0.95, 0.95))
	_text("Obchod", Vector2(c, 25), 36, Color(0.95, 0.82, 0.55), 0, title_font)


func _draw_tabs() -> void:
	var y := 74.0
	for key: String in [RECOMMENDED] + Items.KINDS.keys():
		var r := Rect2(12, y, LEFT - 24, 50)
		var over := _on(r, "tab_" + key, func() -> void:
			_tab = key
			_search.text = ""
			_scroll = 0.0)
		var on := _tab == key and _search.text == ""
		var color: Color = Items.KIND_COLOR.get(key, Color(1.0, 0.8, 0.35))
		draw_rect(r, Color(0.2, 0.16, 0.09) if on else CELL.lightened(0.07 if over else 0.0))
		draw_rect(r, GOLD if on else Color(GOLD, 0.22), false, 2.0 if on else 1.0)
		var m := r.position + Vector2(24, 25)
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -9), m + Vector2(7, 0), m + Vector2(0, 9), m + Vector2(-7, 0)]), color)
		_text("Doporučené" if key == RECOMMENDED else Items.KINDS[key], r.position + Vector2(44, 32), 18, Color.WHITE if on else Color(0.85, 0.87, 0.93))
		y += 56.0


func _draw_cards(list: Array, area: Rect2) -> void:
	var rows := ceili(list.size() / 3.0)
	_scroll = clampf(_scroll, 0.0, maxf(0.0, rows * (CARD.y + GAP) + GAP - area.size.y))
	if list.is_empty():
		_text("Nic takového tu nemáme", area.get_center(), 20, DIM, 0)
	for i in list.size():
		var id: String = list[i]
		var d: Dictionary = Items.ALL[id]
		var r := Rect2(area.position + Vector2(GAP + (i % 3) * (CARD.x + GAP), 4.0 + (i / 3) * (CARD.y + GAP) - _scroll), CARD)
		if r.end.y < area.position.y or r.position.y > area.end.y:
			continue
		var over := _on(r.intersection(area), id, func() -> void:
			_selected = id
			_place = -1, true)
		var chosen := id == _selected
		var cost := Items.cost(id, hero.items)
		var able := hero.gold >= cost and Items.problem(id, hero.items, hero.potions, hero.gold) == ""
		draw_rect(r, Color(0.16, 0.14, 0.1) if chosen else CELL.lightened(0.06 if over else 0.0))
		draw_rect(r, GOLD if chosen else Color(GOLD, 0.25), false, 2.0 if chosen else 1.0)
		Art.item_box(self, id, Rect2(r.position + Vector2(12, 14), Vector2(84, 84)), Color.WHITE if able else Color(0.62, 0.62, 0.66))
		var tx := r.position.x + 108
		_text(d["name"], Vector2(tx, r.position.y + 30), 18, Color.WHITE)
		_text("%d zlata" % cost, Vector2(tx, r.position.y + 53), 17, Color(1.0, 0.82, 0.35) if able else Color(0.72, 0.62, 0.4))
		if id in hero.items:
			_text("máš", Vector2(r.end.x - 12, r.position.y + 53), 15, Color(0.5, 0.95, 0.6), 1)
		var chips := short_effects(id)
		for k in mini(2, chips.size()):
			_text(chips[k], Vector2(tx, r.position.y + 76 + k * 20), 15, Color(0.78, 0.83, 0.95))
	# Posuvník
	var all := rows * (CARD.y + GAP) + GAP
	if all > area.size.y:
		var h := area.size.y * area.size.y / all
		draw_rect(Rect2(area.end.x - 8, area.position.y + _scroll / all * area.size.y, 4, h), Color(GOLD, 0.6))


## Nejdůležitější účinky v pár slovech na kartu.
static func short_effects(id: String) -> Array[String]:
	const SHORT := {"ability": "Schopnosti +%d %%", "attack": "Útok +%d", "rate": "Rychlost útoku +%d %%", "crit": "Kritický zásah +%d %%",
		"armor": "Armor +%d", "resist": "Magic resist +%d", "hp": "Životy +%d", "speed": "Rychlost +%d", "resist_flat": "Ignoruje %d MR",
		"resist_part": "Ignoruje %d %% MR", "armor_pierce": "Ignoruje %d %% armoru", "lifesteal": "Léčení z útoků %d %%",
		"spellsteal": "Léčení ze schopností %d %%", "haste": "Rychlejší obnova %d %%", "drag": "Zpomaluje okolí o %d %%"}
	var out: Array[String] = []
	var d: Dictionary = Items.ALL[id]
	if d.has("coins"):
		out.append("Mince z minionů")
	for key: String in SHORT:
		if d.has(key):
			out.append(SHORT[key] % roundi(d[key] if key in Items.POINTS else d[key] * 100.0))
	if id == "lektvar":
		out.append("Léčí 120 životů")
	return out


func _draw_detail() -> void:
	var x := SIZE.x - RIGHT + 24
	var w := RIGHT - 48
	var c := SIZE.x - RIGHT * 0.5
	if _selected == "":
		return
	var d: Dictionary = Items.ALL[_selected]
	Art.item_box(self, _selected, Rect2(c - 62, 78, 124, 124))
	_text(d["name"], Vector2(c, 236), 24, Color.WHITE, 0)
	_text(Items.KINDS[d["kind"]], Vector2(c, 260), 16, Items.KIND_COLOR[d["kind"]].lightened(0.2), 0)
	var cost := Items.cost(_selected, hero.items)
	_text("Cena: %d zlata" % cost, Vector2(c, 286), 18, Color(1.0, 0.82, 0.35), 0)
	draw_line(Vector2(x, 302), Vector2(x + w, 302), Color(GOLD, 0.35), 1.0)
	var y := 330.0
	for t: String in Items.describe(_selected):
		draw_circle(Vector2(x + 5, y - 6), 3.5, Items.KIND_COLOR[d["kind"]])
		y += _wrap(t, Vector2(x + 18, y), w - 18, 17, Color(0.9, 0.92, 0.98)) + 10.0
	y += 6.0
	if d.has("from"):
		var base: String = d["from"]
		draw_line(Vector2(x, y - 14), Vector2(x + w, y - 14), Color(GOLD, 0.35), 1.0)
		_text("Skládá se z", Vector2(x, y + 12), 16, DIM)
		var r := Rect2(x, y + 24, 46, 46)
		_on(r, "base", func() -> void: _selected = base)
		Art.item_box(self, base, r)
		var has := base in hero.items
		_text(Items.ALL[base]["name"], Vector2(x + 58, y + 42), 16, Color.WHITE)
		_text("už máš, cena se odečetla" if has else "%d zlata + %d" % [Items.ALL[base]["price"], d["price"] - Items.ALL[base]["price"]], Vector2(x + 58, y + 63), 15, Color(0.5, 0.95, 0.6) if has else Color(1.0, 0.82, 0.35))
	else:
		var into := []
		for id: String in Items.ALL:
			if Items.ALL[id].get("from", "") == _selected:
				into.append(id)
		if not into.is_empty():
			draw_line(Vector2(x, y - 14), Vector2(x + w, y - 14), Color(GOLD, 0.35), 1.0)
			_text("Vylepšíš ho na", Vector2(x, y + 12), 16, DIM)
			for i in into.size():
				var r := Rect2(x + i * 58, y + 24, 48, 48)
				var id: String = into[i]
				_on(r, "into_" + id, func() -> void: _selected = id)
				Art.item_box(self, id, r)
	if _message_left > 0.0:
		_wrap(_message, Vector2(x, SIZE.y - 186), w, 17, Color(0.55, 1.0, 0.65) if _good else Color(1.0, 0.55, 0.45))
	var buy := Rect2(x, SIZE.y - 142, w, 58)
	var over := _on(buy, "buy", buy_selected)
	var ok := why_not(_selected) == ""
	draw_rect(buy, (Color(0.72, 0.5, 0.14) if ok else Color(0.22, 0.2, 0.18)).lightened(0.12 if over else 0.0))
	draw_rect(buy, Color(1.0, 0.85, 0.45) if ok else Color(GOLD, 0.4), false, 2.0)
	_text("Koupit", buy.get_center() + Vector2(0, 9), 26, Color.WHITE if ok else DIM, 0, title_font)
	var sell := Rect2(x, SIZE.y - 72, w, 44)
	over = _on(sell, "sell", sell_selected)
	draw_rect(sell, CELL.lightened(0.1 if over else 0.03))
	draw_rect(sell, Color(GOLD, 0.4), false, 1.0)
	_text("Prodat (60 %)", sell.get_center() + Vector2(0, 7), 18, Color(0.85, 0.87, 0.93), 0)


func _draw_inventory() -> void:
	var y := SIZE.y - FOOT + 18
	_text("Moje předměty", Vector2(LEFT + 24, y + 38), 18, DIM)
	for i in Hero.ITEM_SLOTS:
		var r := Rect2(LEFT + 190 + i * 82, y, 68, 68)
		draw_rect(r, Color(0.05, 0.06, 0.1))
		if i < hero.items.size():
			var id := hero.items[i]
			_on(r, "own_%d" % i, func() -> void:
				_selected = id
				_place = i)
			Art.item_box(self, id, r)
			if id == "lektvar":
				_text("×%d" % hero.potions, r.end - Vector2(5, 6), 18, Color.WHITE, 1)
		draw_rect(r, GOLD if i == _place else Color(GOLD, 0.35), false, 2.5 if i == _place else 1.0)
		_text(str(i + 1), r.position + Vector2(5, 16), 14, Color.WHITE)
