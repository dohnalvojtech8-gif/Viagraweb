class_name HeroSelect
extends Control
## Příprava zápasu: vlevo můj tým, vpravo soupeři, uprostřed výběr ze šestnácti hrdinů.
## Na každém z deseti míst může být člověk, počítač, nebo nikdo.

signal confirmed
signal back

const GOLD := Color(0.85, 0.68, 0.36)
const CELL := Color(0.075, 0.07, 0.13)
const DIM := Color(0.68, 0.66, 0.78)
const TEAM := [Color(0.45, 0.78, 1.0), Color(1.0, 0.45, 0.4)]
const SIDE := 380.0

var match_: MatchSetup
var title_font: FontFile = load("res://assets/fonts/cinzel.ttf")
var _font: Font
var _hot: Array[Dictionary] = []
var _tip_slot := ""
var _voice := AudioStreamPlayer.new()
var _heard := ""                         ## hrdina, který se už po vybrání ohlásil


func _ready() -> void:
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_voice)
	_heard = mine()["hero"]


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()
		_greet()


## Vybraný hrdina se ohlásí svou větou. Hlídá výsledek, takže platí i pro připojeného hráče.
func _greet() -> void:
	var id: String = mine()["hero"]
	if id == _heard:
		return
	_heard = id
	var path := "res://assets/zvuky/%s/hlas/vyber.ogg" % id
	_voice.stop()
	if id != "" and ResourceLoader.exists(path):
		_voice.stream = load(path)
		_voice.play()


func mine() -> Dictionary:
	return match_.slots[match_.me]


# --- Akce ---

func pick(id: String) -> void:
	if Net.guesting():
		Net.wish("hero", id)
	else:
		match_.pick(match_.me, id)
		Net.share()


func pick_extra(id: String) -> void:
	if Net.guesting():
		Net.wish("extra", id)
	else:
		match_.pick_extra(match_.me, id)
		Net.share()


func go_to(i: int) -> void:
	if match_.slots[i]["who"] == MatchSetup.Who.HUMAN:
		return
	if Net.guesting():
		Net.wish("place", i)
	else:
		match_.move(match_.me, i)
		Net.share()


## Kdo hraje na volných místech, určuje jen ten, kdo hru založil.
func toggle(i: int) -> void:
	var s := match_.slots[i]
	if s["who"] != MatchSetup.Who.HUMAN and not Net.guesting():
		s["who"] = MatchSetup.Who.EMPTY if s["who"] == MatchSetup.Who.BOT else MatchSetup.Who.BOT
		s["hero"] = ""
		Net.share()


func fill_team(team: int) -> void:
	if Net.guesting():
		return
	var who := MatchSetup.Who.EMPTY if match_.count(MatchSetup.Who.BOT, team) > 0 else MatchSetup.Who.BOT
	for i in 10:
		if MatchSetup.team_of(i) == team and match_.slots[i]["who"] != MatchSetup.Who.HUMAN:
			match_.slots[i]["who"] = who
			match_.slots[i]["hero"] = ""
	Net.share()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		for h in _hot:
			if (h["rect"] as Rect2).has_point(event.position):
				(h["call"] as Callable).call()
				return


func rect_of(id: String) -> Rect2:
	for h in _hot:
		if h["id"] == id:
			return h["rect"]
	return Rect2()


# --- Kreslení ---

func _on(rect: Rect2, id: String, call_: Callable) -> bool:
	_hot.append({"rect": rect, "id": id, "call": call_})
	return rect.has_point(get_local_mouse_position())


func _text(text: String, at: Vector2, font_size: int, color: Color, align := -1, font: Font = null) -> void:
	var f := font if font else _font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(f, at - Vector2(w * 0.5 * (align + 1), 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _box(r: Rect2, fill: Color, edge := Color(0, 0, 0, 0), width := 1.0) -> void:
	draw_rect(r, fill)
	draw_rect(r, edge, false, width)


func _draw() -> void:
	if match_ == null:
		return
	_hot.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.028, 0.024, 0.055))
	var c := size.x * 0.5
	_text("Vyber si hrdinu", Vector2(c, 62), 42, Color(0.96, 0.92, 1.0), 0, title_font)
	_draw_team(MatchSetup.team_of(match_.me), 34.0)
	_draw_team(1 - MatchSetup.team_of(match_.me), size.x - 34.0 - SIDE)
	_draw_hero(Rect2(34.0 + SIDE + 30.0, 92, size.x - 2.0 * (64.0 + SIDE), 470))
	_draw_grid(Rect2(34.0 + SIDE + 30.0, 580, size.x - 2.0 * (64.0 + SIDE), size.y - 580 - 122))
	_draw_extras(Rect2(34.0 + SIDE + 30.0, size.y - 104.0, 0, 0))
	var y := size.y - 92.0
	var go := Rect2(size.x - 34 - SIDE, y, SIDE, 66)
	var over := false
	if Net.guesting():
		_box(go, CELL, Color(GOLD, 0.5))
		_text("Zápas spustí hostitel", go.get_center() + Vector2(0, 8), 22, DIM, 0)
	else:
		over = _on(go, "go", func() -> void: confirmed.emit())
		_box(go, Color(0.36, 0.18, 0.62).lightened(0.12 if over else 0.0), GOLD, 2.0)
		_text("Do boje", go.get_center() + Vector2(0, 11), 32, Color.WHITE, 0, title_font)
	if Net.hosting():
		_text("Kód pro ostatní: " + Net.code, Vector2(size.x - 34, 62), 26, Color(1.0, 0.88, 0.62), 1)
	if Net.online():
		_text("Lidí v místnosti: %d" % match_.count(MatchSetup.Who.HUMAN), Vector2(34, 62), 22, Color(0.55, 1.0, 0.65))
	var out := Rect2(34, y + 8, 180, 50)
	over = _on(out, "back", func() -> void: back.emit())
	_box(out, CELL.lightened(0.1 if over else 0.0), Color(GOLD, 0.5))
	_text("Zpět", out.get_center() + Vector2(0, 8), 22, Color.WHITE, 0, title_font)


func _draw_team(team: int, x: float) -> void:
	var mine_ := team == MatchSetup.team_of(match_.me)
	_text("Můj tým" if mine_ else "Soupeři", Vector2(x, 116), 28, TEAM[team], -1, title_font)
	for role in 5:
		var i := team * 5 + role
		var s := match_.slots[i]
		var r := Rect2(x, 136 + role * 148, SIDE, 136)
		var me := i == match_.me
		_box(r, Color(0.1, 0.13, 0.12) if me else CELL, Color(0.45, 0.95, 0.55) if me else Color(TEAM[team], 0.4), 2.0 if me else 1.0)
		var at := r.position + Vector2(66, 68)
		draw_circle(at, 50, Color(0.03, 0.025, 0.06))
		if s["hero"] != "" and s["who"] != MatchSetup.Who.EMPTY:
			Art.round_face(self, s["hero"], at, 48.0)
		else:
			_text("?" if s["who"] == MatchSetup.Who.BOT else "–", at + Vector2(0, 14), 40, Color(1, 1, 1, 0.25), 0)
		draw_arc(at, 50, 0, TAU, 48, TEAM[team] if s["who"] != MatchSetup.Who.EMPTY else Color(1, 1, 1, 0.15), 2.5, true)
		var tx := x + 134
		_text(MatchSetup.role_of(i), Vector2(tx, r.position.y + 32), 18, Color(1.0, 0.88, 0.62))
		var who: String = ["Počítač", s["name"] if s["name"] != "" else "Ty", "Nikdo"][s["who"]]
		_text(who, Vector2(tx, r.position.y + 58), 22, Color(0.55, 1.0, 0.65) if me else (Color.WHITE if s["who"] != MatchSetup.Who.EMPTY else Color(1, 1, 1, 0.4)))
		if s["who"] == MatchSetup.Who.HUMAN:
			_text(HeroData.of(s["hero"])["name"] if s["hero"] != "" else "vybírá…", Vector2(tx, r.position.y + 84), 18, DIM)
			continue
		var over := false
		if not Net.guesting():
			var a := Rect2(tx, r.end.y - 50, 104, 36)
			over = _on(a, "slot_%d" % i, toggle.bind(i))
			_box(a, CELL.lightened(0.16 if over else 0.06), Color(GOLD, 0.45))
			_text("Vynechat" if s["who"] == MatchSetup.Who.BOT else "Počítač", a.get_center() + Vector2(0, 6), 16, Color.WHITE, 0)
		var b := Rect2(tx + 112, r.end.y - 50, 118, 36)
		over = _on(b, "go_%d" % i, go_to.bind(i))
		_box(b, CELL.lightened(0.16 if over else 0.06), Color(GOLD, 0.45))
		_text("Hrát tady", b.get_center() + Vector2(0, 6), 16, Color.WHITE, 0)
	if Net.guesting():
		return
	var all := Rect2(x + SIDE - 214, 90, 214, 36)
	var hot := _on(all, "team_%d" % team, fill_team.bind(team))
	_box(all, CELL.lightened(0.12 if hot else 0.03), Color(GOLD, 0.45))
	_text("Vypnout počítače" if match_.count(MatchSetup.Who.BOT, team) > 0 else "Doplnit počítače", all.get_center() + Vector2(0, 6), 16, Color.WHITE, 0)


func _draw_hero(r: Rect2) -> void:
	var id: String = mine()["hero"]
	_box(r, CELL)
	if id == "":
		_text("Vyber hrdinu dole", r.get_center(), 28, DIM, 0)
		return
	var d := HeroData.of(id)
	var pic := Art.card(id)
	if pic:
		var ratio := pic.get_size()
		var h := ratio.x * r.size.y / r.size.x
		draw_texture_rect_region(pic, r, Rect2(0, (ratio.y - h) * 0.35, ratio.x, h))
	# Spodek obrázku ztmavne, aby se dal číst text.
	var low := r.position.y + 190
	draw_polygon(PackedVector2Array([Vector2(r.position.x, low), Vector2(r.end.x, low), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([Color(0.02, 0.015, 0.05, 0.0), Color(0.02, 0.015, 0.05, 0.0), Color(0.02, 0.015, 0.05, 0.97), Color(0.02, 0.015, 0.05, 0.97)]))
	draw_rect(r, Color(GOLD, 0.7), false, 2.0)
	var x := r.position.x + 26
	for o: Vector2 in [Vector2(2, 3), Vector2.ZERO]:
		_text(d["name"], Vector2(x, r.end.y - 182) + o, 52, Color(0, 0, 0, 0.8) if o != Vector2.ZERO else Color.WHITE, -1, title_font)
	var phase: Array = HeroData.PHASES[d["phase"]]
	_text("%s, %s. Nejsilnější: %s." % [d["role"], d["title"], phase[3]], Vector2(x, r.end.y - 152), 19, Color(1.0, 0.88, 0.62))
	_text(d["play"], Vector2(x, r.end.y - 126), 18, Color(0.92, 0.91, 0.97))
	_tip_slot = "Q" if _tip_slot == "" else _tip_slot
	for i in 5:
		var slot: String = ["P", "Q", "W", "E", "R"][i]
		var box := Rect2(x + i * 82, r.end.y - 104, 70, 70)
		if box.has_point(get_local_mouse_position()):
			_tip_slot = slot
		if slot == "P":
			draw_rect(box, Color(0.1, 0.08, 0.16))
			Art.round_face(self, id, box.get_center(), 32)
		else:
			var icon := Art.skill(id, slot)
			draw_rect(box, (d[slot]["color"] as Color).darkened(0.75))
			if icon:
				draw_texture_rect(icon, box, false)
		draw_rect(box, GOLD if slot == _tip_slot else Color(GOLD, 0.35), false, 2.5 if slot == _tip_slot else 1.0)
		_text(slot if slot != "P" else "Pasivní", Vector2(box.get_center().x, box.end.y + 20), 15, DIM, 0)
	var tx := x + 5 * 82 + 14
	_text(d[_tip_slot]["name"], Vector2(tx, r.end.y - 84), 22, Color(1.0, 0.9, 0.7), -1, title_font)
	draw_multiline_string(_font, Vector2(tx, r.end.y - 58), d[_tip_slot]["text"], HORIZONTAL_ALIGNMENT_LEFT, r.end.x - tx - 24, 17, 3, Color(0.93, 0.92, 0.98))


## Osm doplňkových schopností, dvě vybrané mají zlatý okraj a písmeno.
func _draw_extras(r: Rect2) -> void:
	var two := match_.extras_of(match_.me)
	var x := r.position.x + 6
	_text("Na D a F", Vector2(x, r.position.y + 26), 18, Color(1.0, 0.88, 0.62))
	var seen := ""
	for i in Extras.ALL.size():
		var id: String = Extras.ALL.keys()[i]
		var box := Rect2(x + 104 + i * 74, r.position.y, 64, 64)
		var at := two.find(id)
		if _on(box, "extra_" + id, pick_extra.bind(id)):
			seen = id
		var pic := Art.extra(id)
		if pic:
			draw_texture_rect(pic, box, false, Color.WHITE if at >= 0 else Color(0.55, 0.55, 0.6))
		draw_rect(box, GOLD if at >= 0 else Color(GOLD, 0.3), false, 2.5 if at >= 0 else 1.0)
		if at >= 0:
			draw_rect(Rect2(box.position, Vector2(24, 24)), Color(0.05, 0.03, 0.1, 0.9))
			_text("DF"[at], box.position + Vector2(12, 18), 16, Color.WHITE, 0)
	if seen == "":
		seen = two[0]
	var t: String = Extras.ALL[seen]["text"]
	if t.contains("%d"):
		t = t % roundi(Extras.ALL[seen]["base"] + Extras.ALL[seen]["level"])
	var tx := x + 104 + 8 * 74 + 12
	_text(Extras.ALL[seen]["name"], Vector2(tx, r.position.y + 18), 18, Color(1.0, 0.9, 0.7))
	draw_multiline_string(_font, Vector2(tx, r.position.y + 40), t.replace("%%", "%"), HORIZONTAL_ALIGNMENT_LEFT, 300, 15, 3, Color(0.88, 0.87, 0.94))


func _draw_grid(r: Rect2) -> void:
	var w := r.size.x / 5.0
	var rows := 0
	for role: String in Hero.ROLES:
		rows = maxi(rows, HeroData.BY_ROLE[role].size())
	for col in 5:
		var role: String = Hero.ROLES[col]
		_text(role, Vector2(r.position.x + (col + 0.5) * w, r.position.y + 22), 18, Color(1.0, 0.88, 0.62), 0)
		var side := minf(92.0, (r.size.y - 50.0) / rows - 12.0)
		for row in HeroData.BY_ROLE[role].size():
			var id: String = HeroData.BY_ROLE[role][row]
			var cell := Rect2(r.position.x + col * w + 6, r.position.y + 36 + row * (side + 12.0), w - 12, side + 4)
			var chosen: bool = mine()["hero"] == id
			var blocked := match_.held(match_.me, id)
			var over := _on(cell, "hero_" + id, pick.bind(id))
			_box(cell, Color(0.2, 0.13, 0.32) if chosen else CELL.lightened(0.09 if over else 0.0), GOLD if chosen else Color(GOLD, 0.28), 2.5 if chosen else 1.0)
			var face := Rect2(cell.position + Vector2(5, 5), Vector2(side - 6, side - 6))
			var pic := Art.face(id)
			if pic:
				draw_texture_rect(pic, face, false, Color(0.35, 0.35, 0.4) if blocked else Color.WHITE)
			_text(HeroData.of(id)["name"], Vector2(face.end.x + 10, cell.get_center().y + 6), 18, DIM if blocked else Color.WHITE)
