class_name Hud
extends Control
## Ukazatele životů, spodní panel, skóre a hlášení. Vše se kreslí jedním průchodem.

const GOLD := Color(0.85, 0.68, 0.36)
const PANEL := Color(0.035, 0.03, 0.07, 0.88)
const SLOT := 84.0
const ITEM := 50.0
const MINE := Color(0.1, 0.95, 0.12)      ## moje postava
const FRIEND := Color(0.08, 0.5, 1.0)     ## spoluhráči
const FOE := Color(1.0, 0.07, 0.04)       ## soupeři
const WILD := Color(1.0, 0.68, 0.12)      ## džungle
const LOW := Color(1.0, 0.5, 0.0)         ## můj tým pod 25 % životů
const DYING := Color(0.85, 0.0, 0.42)     ## můj tým pod 5 % životů, jiná červená než soupeř
const SPECIAL := ["First blood", "Double kill", "Triple kill", "Quadra kill", "Penta kill"]
var game: Game
var hero: Hero
var camera: CameraRig
var fog: Texture2D
var minimap: Minimap
var scoreboard: Scoreboard
var shop: Shop
var title_font: FontFile = load("res://assets/fonts/cinzel.ttf")
var _font: Font
var _bold := FontVariation.new()
var _texts: Array[Dictionary] = []
var _news: Array[Dictionary] = []
var _refused := {"Q": 0.0, "W": 0.0, "E": 0.0, "R": 0.0, "D": 0.0, "F": 0.0}
var _shown_hp := {}


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_bold.base_font = title_font
	_bold.variation_opentype = {"wght": 800}
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_priority = 20
	minimap = Minimap.new()
	add_child(minimap)
	minimap.setup(game, hero, fog)
	minimap.camera = camera
	scoreboard = Scoreboard.new()
	add_child(scoreboard)
	scoreboard.setup(game, hero)
	shop = Shop.new()
	add_child(shop)
	shop.setup(game, hero)
	game.floating_text.connect(_on_text)
	game.announcement.connect(_on_news)


func _on_text(text: String, world: Vector3, color: Color, big: bool) -> void:
	_texts.append({"text": text, "at": world, "color": color, "big": big, "age": 0.0,
		"drift": Vector2(randf_range(-26, 26), 0)})


func _on_news(text: String, color: Color) -> void:
	_news.append({"text": text, "color": color, "age": 0.0})
	if _news.size() > 3:
		_news.pop_front()


func over_minimap(p: Vector2) -> bool:
	return minimap.get_global_rect().has_point(p)


func refuse(slot: String) -> void:
	_refused[slot] = 0.25


func _process(delta: float) -> void:
	for list: Array in [_texts, _news]:
		for t: Dictionary in list.duplicate():
			t["age"] += delta
			if t["age"] > (1.0 if list == _texts else 2.8):
				list.erase(t)
	for s: String in _refused:
		_refused[s] = maxf(0.0, _refused[s] - delta)
	queue_redraw()


func _bottom() -> Vector2:
	return Vector2(size.x * 0.5, size.y - 18.0)


func slot_rect(slot: String) -> Rect2:
	var i := Hero.SLOTS.find(slot)
	var b := _bottom()
	return Rect2(b.x - 210.0 + i * (SLOT + 12.0), b.y - 140.0, SLOT, SLOT)


func _rank_rect(slot: String) -> Rect2:
	var r := slot_rect(slot)
	return Rect2(r.position + Vector2(SLOT * 0.5 - 29, -68), Vector2(58, 56))


func extra_rect(i: int) -> Rect2:
	var b := _bottom()
	return Rect2(b.x + 182.0, b.y - 140.0 + i * 60.0, 50, 50)


func item_rect(i: int) -> Rect2:
	var b := _bottom()
	return Rect2(b.x + 244.0 + (i % 3) * (ITEM + 6.0), b.y - 142.0 + (i / 3) * (ITEM + 6.0), ITEM, ITEM)


func item_at(p: Vector2) -> int:
	for i in Hero.ITEM_SLOTS:
		if item_rect(i).has_point(p):
			return i
	return -1


func gold_rect() -> Rect2:
	var b := _bottom()
	return Rect2(b.x + 244.0, b.y - 28.0, 162, 30)


func over_gold(p: Vector2) -> bool:
	return gold_rect().has_point(p)


func rank_button_at(p: Vector2) -> String:
	for s: String in Hero.SLOTS:
		if hero.can_rank_up(s) and _rank_rect(s).has_point(p):
			return s
	return ""


func _label(text: String, at: Vector2, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER, font: Font = null) -> void:
	var f := font if font else _font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := at.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	var p := Vector2(x, at.y)
	draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(4, font_size / 5), Color(0, 0, 0, 0.8 * color.a))
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	if camera == null:
		return
	_draw_bars()
	_draw_texts()
	if hero == null:
		return
	_draw_top()
	_draw_panel()
	_draw_news()
	_draw_offer()
	if not hero.alive:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.0, 0.08, 0.35))
		_label("Vrátíš se za %d s" % ceili(hero.respawn_left), Vector2(size.x * 0.5, size.y * 0.4 if not shop.visible else 26.0), 44, Color(0.95, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER, title_font)


# --- Ukazatele nad jednotkami ---

func _draw_bars() -> void:
	for u in game.units:
		if not u.alive or u.untargetable or not u.visible:
			continue
		var head := u.visual_position() + Vector3(0, u.height + 0.35, 0)
		if camera.is_position_behind(head):
			continue
		var p := camera.unproject_position(head)
		if p.x < -120 or p.y < -40 or p.x > size.x + 120 or p.y > size.y + 40:
			continue
		var color := WILD if u.team > 1 else (FRIEND if u.team == hero.team else FOE)
		var id := u.get_instance_id()
		var shown: float = lerpf(_shown_hp.get(id, u.hp), u.hp, 0.12)
		_shown_hp[id] = shown
		match u.kind:
			Unit.Kind.MINION:
				_bar(p, 62, 7, u, color, shown)
			Unit.Kind.HERO:
				var h := u as Hero
				var me := h == hero
				if h.team == hero.team:
					color = _health_color(h, MINE if me else FRIEND)
				var w := 150.0 if me else 128.0
				var tall := 18.0 if me else 15.0
				_bar(p, w, tall, u, color, shown, 100.0, GOLD if me else Color.BLACK)
				var box := Rect2(p.x - w * 0.5 - 30, p.y - 5, 25, tall + 10)
				draw_rect(box.grow(2.0), Color.BLACK)
				draw_rect(box, Color(0.04, 0.03, 0.08))
				draw_rect(box, GOLD if me else color, false, 2.0)
				_label(str(h.level), box.get_center() + Vector2(0, 6), 16, Color.WHITE)
				if me:
					# Šipka nad mojí postavou
					var tip := p + Vector2(0, -26 + sin(game.time * 4.0) * 3.0)
					draw_colored_polygon(PackedVector2Array([tip + Vector2(-13, -15), tip + Vector2(13, -15), tip + Vector2(0, 3)]), Color.BLACK)
					draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, -13), tip + Vector2(9, -13), tip + Vector2(0, -1)]), MINE)
				var state := _state_of(h)
				if state != "":
					_label(state, p + Vector2(0, -8 if not me else -46), 17, Color(1.0, 0.85, 0.4))
				else:
					_label("" if me else (h.player_name if h.player_name != "" else h.hero_name), p + Vector2(0, -7), 14, Color(1, 1, 1, 0.8))
				var dot := 0
				for b: Array in [[h.blue_left, Color(0.35, 0.65, 1.0)], [h.red_left, Color(1.0, 0.35, 0.3)]]:
					if b[0] > 0.0:
						draw_circle(p + Vector2(w * 0.5 + 12 + dot * 14, 8), 6.0, Color(0, 0, 0, 0.8))
						draw_circle(p + Vector2(w * 0.5 + 12 + dot * 14, 8), 4.5, b[1])
						dot += 1
			Unit.Kind.MONSTER:
				var m := u as Monster
				if not m.awake:
					_label("Lekron spí", p, 16, Color(1.0, 0.75, 0.5, 0.8))
				elif m.type == "lekron":
					_bar(p, 220, 15, u, Color(1.0, 0.5, 0.15), shown, 1000.0)
					_label("Lekron", p + Vector2(0, -7), 17, Color(1.0, 0.8, 0.55))
				elif m.type == "small":
					_bar(p, 58, 6, u, color, shown)
				else:
					_bar(p, 110, 10, u, color, shown, 250.0)
			Unit.Kind.TREE:
				_bar(p, 120, 11, u, color, shown, 500.0)
			_:
				_bar(p, 150, 13, u, color if not u.invulnerable else color.darkened(0.45), shown, 1000.0)
				if u.invulnerable:
					_label("chráněno", p + Vector2(0, -6), 14, Color(0.8, 0.8, 0.9, 0.8))
		if u.mark_left > 0.0:
			var m := p + Vector2(0, -20 if u.kind != Unit.Kind.HERO else -28)
			var s := 9.0
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s), m + Vector2(s * 0.7, 0), m + Vector2(0, s), m + Vector2(-s * 0.7, 0)]), Color(0.45, 0.8, 1.0))


## Co hrdinu právě drží, jedním slovem nad ukazatelem životů.
func _state_of(h: Hero) -> String:
	if h.mummy_left > 0.0:
		return "Mumie"
	if h.air_left > 0.0:
		return "Ve vzduchu"
	if h.stun_left > 0.0:
		return "Omráčení"
	if h.fear_left > 0.0:
		return "Panika"
	if h.root_left > 0.0:
		return "Přikován"
	if h.duel != null:
		return "V hlubině"
	if h.debt_left > 0.0:
		return "Dluží"
	if h.deathless_left > 0.0:
		return "Nesmrtelnost"
	if h.stealth_left > 0.0:
		return "Neviditelnost"
	if h.recall_left > 0.0:
		return "Návrat"
	return ""


## Barva životů mého týmu: pod čtvrtinou oranžová, pod 5 % bliká jiná červená.
func _health_color(h: Hero, full: Color) -> Color:
	var part := h.hp / h.max_hp
	if part < 0.05:
		return DYING.lerp(Color(1.0, 0.55, 0.8), 0.35 + 0.35 * sin(game.time * 14.0))
	return LOW if part < 0.25 else full


func _bar(p: Vector2, w: float, h: float, u: Unit, color: Color, shown: float, notch := 0.0, frame := Color.BLACK) -> void:
	var r := Rect2(p.x - w * 0.5, p.y, w, h)
	if frame != Color.BLACK:
		draw_rect(r.grow(6.0), Color.BLACK)
		draw_rect(r.grow(4.5), frame)
	draw_rect(r.grow(3.0 if h > 8.0 else 2.0), Color.BLACK)
	draw_rect(r, Color(0.09, 0.09, 0.12))
	draw_rect(Rect2(r.position, Vector2(w * clampf(shown / u.max_hp, 0, 1), h)), Color(1, 0.95, 0.85, 0.75))
	var fill := Rect2(r.position, Vector2(w * clampf(u.hp / u.max_hp, 0, 1), h))
	draw_rect(fill, color)
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, h * 0.4)), Color(1, 1, 1, 0.2))
	var guard := u.shield()
	if guard > 0.0:
		var sw := minf(w, w * guard / u.max_hp)
		draw_rect(Rect2(minf(fill.end.x, r.end.x - sw), r.position.y, sw, h), Color(0.88, 0.93, 1.0, 0.85))
	if notch > 0.0:
		var v := notch
		while v < u.max_hp:
			var x := r.position.x + w * v / u.max_hp
			draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y + h * 0.6), Color(0, 0, 0, 0.55), 1.0)
			v += notch


func _draw_texts() -> void:
	for t in _texts:
		if camera.is_position_behind(t["at"]):
			continue
		var k: float = t["age"]
		var p: Vector2 = camera.unproject_position(t["at"]) + (t["drift"] as Vector2) + Vector2(0, -20.0 - 62.0 * (1.0 - pow(1.0 - k, 2.5)))
		var c: Color = t["color"]
		c.a = 1.0 - smoothstep(0.6, 1.0, k)
		_label(t["text"], p, int((28 if t["big"] else 21) * (1.0 + 0.35 * maxf(0.0, 1.0 - k * 8.0))), c)


# --- Panely ---

func _draw_top() -> void:
	var c := size.x * 0.5
	draw_rect(Rect2(c - 170, 0, 340, 50), PANEL)
	draw_line(Vector2(c - 170, 50), Vector2(c + 170, 50), GOLD, 2.0)
	_label("%d:%02d" % [int(game.time) / 60, int(game.time) % 60], Vector2(c, 35), 26, Color(0.95, 0.92, 0.85))
	_label(str(_team_kills(hero.team)), Vector2(c - 105, 36), 30, Color(0.45, 0.78, 1.0))
	_label(str(_team_kills(1 - hero.team)), Vector2(c + 105, 36), 30, Color(1.0, 0.42, 0.38))
	_label("%d FPS" % Engine.get_frames_per_second(), Vector2(size.x - 14, 24), 15, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_RIGHT)
	var cam := "Kamera zamčená (Z)" if camera.locked else "Kamera volná (Z zamkne, mezerník vrátí)"
	_label(cam, Vector2(size.x - 14, 46), 15, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_RIGHT)
	if hero.at_spawn() and hero.alive and game.time < 90.0 and hero.items.is_empty():
		_label("Klávesou P otevřeš obchod, máš %d zlata" % int(hero.gold), Vector2(c, 128), 24, Color(1.0, 0.85, 0.45))
	if game.time < Balance.FIRST_WAVE:
		_label("Miniony vyrazí za %d s" % ceili(Balance.FIRST_WAVE - game.time), Vector2(c, 92), 22, Color(0.9, 0.88, 1.0))


	_draw_goals(c)


func _team_kills(team: int) -> int:
	var n := 0
	for h in game.heroes:
		if h.team == team:
			n += h.kills
	return n


func _clock(seconds: float) -> String:
	var s := maxi(0, ceili(seconds))
	return "%d:%02d" % [s / 60, s % 60]


## Pod hodinami: kdy bude výtrysk a Lekron, kdo vstřebává a která posílení běží.
func _draw_goals(c: float) -> void:
	var j := game.jungle
	var vent := "Výtrysky skončily"
	if j.vent == Jungle.Vent.OPEN:
		vent = "Výtrysk je otevřený"
	elif j.vent_wait() < INF:
		vent = "Výtrysk za " + _clock(j.vent_wait())
	var giant := "Lekron je vzhůru"
	if j.lekron() == null:
		giant = "Lekron za " + _clock(j.lekron_camp["next"] - game.time)
	draw_rect(Rect2(c - 520, 0, 344, 34), Color(PANEL, 0.7))
	draw_rect(Rect2(c + 176, 0, 344, 34), Color(PANEL, 0.7))
	_label(vent, Vector2(c - 348, 23), 17, Color(0.83, 0.68, 1.0))
	_label(giant, Vector2(c + 348, 23), 17, Color(1.0, 0.72, 0.45))
	for side: int in [-1, 1]:
		var team := hero.team if side < 0 else 1 - hero.team
		var x := c + side * 186.0
		for i: int in game.vent_power[team]:
			draw_circle(Vector2(x + side * i * 20, 50), 8, Color(0.05, 0.0, 0.1))
			draw_arc(Vector2(x + side * i * 20, 50), 7, 0, TAU, 20, Color(0.75, 0.5, 1.0), 2.5, true)
		if game.forge_left[team] > 0.0:
			_label("Výheň " + _clock(game.forge_left[team]), Vector2(x + side * 120, 57), 17, Color(1.0, 0.65, 0.3))
	if j.vent == Jungle.Vent.OPEN and (hero.pos.distance_to(j.vent_pos) < 2200.0 or j.vent_holder >= 0):
		var r := Rect2(c - 190, 112, 380, 16)
		draw_rect(r.grow(3.0), Color(0.02, 0.01, 0.05, 0.9))
		for side: int in [-1, 1]:
			var team := hero.team if side < 0 else 1 - hero.team
			var w: float = 190.0 * j.vent_progress[team] / Balance.VENT_CAPTURE
			draw_rect(Rect2(c - 190 if side < 0 else c + 190 - w, 112, w, 16), Color(0.35, 0.7, 1.0) if team == 0 else Color(1.0, 0.35, 0.3))
		draw_line(Vector2(c, 110), Vector2(c, 130), Hud.GOLD, 2.0)
		var who := "Stoupněte si do kruhu"
		if j.vent_holder == 2:
			who = "V kruhu jsou oba týmy, vstřebávání stojí"
		elif j.vent_holder >= 0:
			who = "Váš tým vstřebává hmotu" if j.vent_holder == hero.team else "Soupeři vstřebávají hmotu"
		_label(who, Vector2(c, 154), 18, Color(0.9, 0.82, 1.0))


func _draw_panel() -> void:
	var b := _bottom()
	var frame := Rect2(b.x - 370, b.y - 156, 792, 162)
	draw_rect(frame, PANEL)
	draw_rect(frame, Color(GOLD, 0.8), false, 2.0)
	_draw_stats(b)
	# Portrét, úroveň a zkušenosti
	var pc := Vector2(b.x - 294, b.y - 82)
	draw_circle(pc, 60, Color(0.1, 0.08, 0.16))
	Art.round_face(self, hero.hero_id, pc, 54.0)
	draw_arc(pc, 59, 0, TAU, 48, Color(0.2, 0.16, 0.3), 6.0, true)
	var need := Balance.xp_to_next(hero.level)
	var part := 1.0 if hero.level >= Balance.MAX_LEVEL else hero.xp / need
	if part > 0.005:
		draw_arc(pc, 59, -PI / 2, -PI / 2 + TAU * part, 48, Color(0.72, 0.45, 1.0), 6.0, true)
	draw_circle(pc + Vector2(42, 42), 19, Color(0.05, 0.04, 0.1))
	draw_arc(pc + Vector2(42, 42), 19, 0, TAU, 32, GOLD, 2.0, true)
	_label(str(hero.level), pc + Vector2(42, 49), 20, Color.WHITE)

	for s: String in Hero.SLOTS:
		_draw_slot(s)
	# Životy a štít
	var bar := Rect2(b.x - 210, b.y - 42, 372, 28)
	draw_rect(bar, Color(0.05, 0.08, 0.06))
	var full := bar.size.x * hero.hp / hero.max_hp
	draw_rect(Rect2(bar.position, Vector2(full, bar.size.y)), _health_color(hero, Color(0.07, 0.68, 0.1)))
	draw_rect(Rect2(bar.position, Vector2(full, 11)), Color(1, 1, 1, 0.14))
	var guard := hero.shield()
	if guard > 0.0:
		var sw := minf(bar.size.x, bar.size.x * guard / hero.max_hp)
		draw_rect(Rect2(minf(bar.position.x + full, bar.end.x - sw), bar.position.y, sw, bar.size.y), Color(0.85, 0.91, 1.0, 0.8))
	draw_rect(bar, Color(0, 0, 0, 0.8), false, 2.0)
	_label("%d / %d%s" % [ceili(hero.hp), roundi(hero.max_hp), "  +%d" % roundi(guard) if guard > 0.0 else ""], bar.get_center() + Vector2(0, 7), 19, Color.WHITE)
	var meter := hero.kit.meter()
	if meter >= 0.0:
		# Vlastní zdroj hrdiny (Příliv) pod životy.
		var tide := Rect2(bar.position.x, bar.end.y + 3, bar.size.x, 10)
		draw_rect(tide, Color(0.03, 0.07, 0.1))
		draw_rect(Rect2(tide.position, Vector2(tide.size.x * meter, tide.size.y)), hero.data["color"])
		draw_rect(tide, Color(0, 0, 0, 0.8), false, 1.5)
	_draw_extras()
	_draw_items()

	var bx := b.x - 360.0
	for buff: Array in [["Obnova", hero.blue_left, Color(0.35, 0.62, 1.0)], ["Zpomalení", hero.red_left, Color(1.0, 0.35, 0.3)]]:
		if buff[1] > 0.0:
			var chip := Rect2(bx, b.y - 192, 128, 30)
			draw_rect(chip, PANEL)
			draw_rect(Rect2(chip.position, Vector2(chip.size.x * buff[1] / Balance.BUFF_TIME, chip.size.y)), Color(buff[2], 0.35))
			draw_rect(chip, buff[2], false, 1.5)
			_label("%s %d" % [buff[0], ceili(buff[1])], chip.get_center() + Vector2(0, 6), 16, Color.WHITE)
			bx += 138.0
	if hero.debt > 0.5:
		var chip := Rect2(bx, b.y - 192, 128, 30)
		draw_rect(chip, PANEL)
		draw_rect(chip, Extras.ALL["dluh"]["color"], false, 1.5)
		_label("Dluh %d" % ceili(hero.debt), chip.get_center() + Vector2(0, 6), 16, Color(1.0, 0.6, 0.65))
	if hero.recall_left > 0.0:
		var r := Rect2(b.x - 170, b.y - 268, 340, 18)
		draw_rect(r.grow(3.0), Color(0.02, 0.01, 0.05, 0.9))
		draw_rect(Rect2(r.position, Vector2(r.size.x * (1.0 - hero.recall_left / Balance.RECALL_TIME), r.size.y)), Color(0.4, 0.7, 1.0))
		draw_rect(r, GOLD, false, 1.5)
		_label("Návrat na základnu za %d s" % ceili(hero.recall_left), Vector2(b.x, b.y - 280), 20, Color(0.85, 0.92, 1.0))
	if shop.visible:
		return
	var mouse := get_viewport().get_mouse_position()
	for s: String in Hero.SLOTS:
		if slot_rect(s).has_point(mouse):
			_draw_tip(s)
	if mouse.distance_to(pc) < 60.0:
		_draw_tip("P")
	for i in 2:
		if extra_rect(i).has_point(mouse):
			var id := hero.extras[i]
			_tip_box(Extras.ALL[id]["name"], "Klávesa " + "DF"[i], Extras.describe(id, hero), "Obnova %d s" % Extras.ALL[id]["cooldown"], _bottom().x - 100)
	var at := item_at(mouse)
	if at >= 0 and at < hero.items.size():
		_draw_item_tip(hero.items[at])


## Orsekova smlouva: dvě tlačítka a ubíhající čas.
func _offer_rect(choice: int) -> Rect2:
	return Rect2(size.x * 0.5 + (-250 if choice == 1 else 10), size.y * 0.62, 240, 62)


## 1 = zlato, 0 = životy, -1 = vedle.
func offer_choice_at(p: Vector2) -> int:
	if hero.offer.is_empty():
		return -1
	for choice in 2:
		if _offer_rect(choice).has_point(p):
			return choice
	return -1


func _draw_offer() -> void:
	var o := hero.offer
	if o.is_empty() or not hero.alive:
		return
	var c := Vector2(size.x * 0.5, size.y * 0.62)
	var box := Rect2(c.x - 270, c.y - 62, 540, 146)
	draw_rect(box, Color(0.05, 0.03, 0.09, 0.93))
	draw_rect(box, GOLD, false, 2.0)
	_label("Orsekova smlouva", c + Vector2(0, -34), 26, Color(1.0, 0.9, 0.7), HORIZONTAL_ALIGNMENT_CENTER, title_font)
	_label("Vyber si. Kdo nevybere, platí životy.", c + Vector2(0, -12), 16, Color(0.8, 0.78, 0.88))
	var rich: bool = hero.gold >= o["gold"]
	for row: Array in [[1, "G", "%d zlata" % roundi(o["gold"]), Color(1.0, 0.8, 0.3) if rich else Color(0.45, 0.42, 0.4)], [0, "H", "%d životů" % roundi(o["price"]), Color(1.0, 0.35, 0.35)]]:
		var r := _offer_rect(row[0])
		var over := r.has_point(get_viewport().get_mouse_position())
		draw_rect(r, Color(row[3], 0.35 if over else 0.18))
		draw_rect(r, row[3], false, 2.0)
		_label(row[1], r.position + Vector2(26, 40), 24, Color.WHITE)
		_label(row[2], r.get_center() + Vector2(14, 9), 24, row[3])
	var left: float = clampf(o["left"] / 2.5, 0.0, 1.0)
	draw_rect(Rect2(box.position.x, box.end.y - 7, box.size.x * left, 7), Color(0.85, 0.65, 1.0))


## Hodnoty hrdiny i s předměty.
func _draw_stats(b: Vector2) -> void:
	var r := Rect2(b.x - 540, b.y - 128, 164, 134)
	draw_rect(r, Color(PANEL, 0.75))
	draw_rect(r, Color(GOLD, 0.4), false, 1.0)
	var rows := [
		["Útok", "%d" % roundi(hero.damage + hero.kit.damage_bonus())],
		["Schopnosti", "+%d %%" % roundi(Items.sum(hero.items, "ability") * 100.0)],
		["Armor", "%d" % roundi(hero.armor())],
		["Magic resist", "%d" % roundi(hero.resist())],
		["Rychlost", "%d" % roundi(hero.speed())],
		["Miniony", "%d" % hero.minion_kills],
	]
	for i in rows.size():
		_label(rows[i][0], r.position + Vector2(10, 22 + i * 20.5), 15, Color(0.72, 0.7, 0.8), HORIZONTAL_ALIGNMENT_LEFT)
		_label(rows[i][1], Vector2(r.end.x - 10, r.position.y + 22 + i * 20.5), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_extras() -> void:
	for i in 2:
		var r := extra_rect(i)
		var id := hero.extras[i]
		var pic := Art.extra(id)
		if pic:
			draw_texture_rect(pic, r, false)
		var left := hero.extra_cd[i]
		if left > 0.0:
			draw_rect(r, Color(0.0, 0.0, 0.02, 0.7))
			_label(str(ceili(left)), r.get_center() + Vector2(0, 8), 20, Color.WHITE)
		var key: String = "DF"[i]
		draw_rect(r, Color(1, 0.2, 0.2) if _refused[key] > 0.0 else (GOLD if left <= 0.0 else Color(0.3, 0.27, 0.38)), false, 2.0)
		_label(key, r.position + Vector2(5, 15), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)


func _draw_items() -> void:
	for i in Hero.ITEM_SLOTS:
		var r := item_rect(i)
		draw_rect(r, Color(0.07, 0.06, 0.12))
		if i < hero.items.size():
			var id := hero.items[i]
			Art.item_box(self, id, r)
			if id == "lektvar":
				if hero.potion_left > 0.0:
					draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * hero.potion_left / Items.POTION_TIME)), Color(0.0, 0.0, 0.02, 0.6))
				_label("×%d" % hero.potions, r.end - Vector2(4, 5), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
			elif id == "stit" and hero.ward_cd > 0.0:
				draw_rect(r, Color(0.0, 0.0, 0.02, 0.65))
				_label(str(ceili(hero.ward_cd)), r.get_center() + Vector2(0, 8), 22, Color.WHITE)
		else:
			draw_rect(r, Color(1, 1, 1, 0.12), false, 1.0)
		_label(str(i + 1), r.position + Vector2(4, 14), 12, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT)
	var g := gold_rect()
	var hot := g.has_point(get_viewport().get_mouse_position())
	draw_rect(g, Color(0.3, 0.22, 0.08) if hot or shop.visible else Color(0.13, 0.1, 0.07))
	draw_rect(g, GOLD if hero.can_shop() else Color(GOLD, 0.45), false, 1.5)
	_label("%d" % int(hero.gold), Vector2(g.position.x + 12, g.end.y - 8), 21, Color(1.0, 0.82, 0.35), HORIZONTAL_ALIGNMENT_LEFT)
	_label("Obchod P", Vector2(g.end.x - 9, g.end.y - 9), 15, Color(0.95, 0.9, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_slot(s: String) -> void:
	var r := slot_rect(s)
	var learned: bool = hero.ranks[s] > 0
	var ready: bool = learned and hero.cooldowns[s] <= 0.0
	var color: Color = hero.kit.color(s)
	var charges := hero.kit.charges(s) if learned else -1
	var again := learned and hero.recast(s)
	ready = (ready and hero.kit.affordable(s)) or again
	draw_rect(r, color.darkened(0.78))
	var pic := Art.skill(hero.kit.art_id(), s)
	if pic:
		draw_texture_rect(pic, r, false, Color.WHITE if learned else Color(0.3, 0.3, 0.36))
	if learned and not ready:
		var part: float = hero.cooldowns[s] / maxf(hero.cooldown_max[s], 0.01)
		var pts := PackedVector2Array([r.get_center()])
		var steps := maxi(2, int(40 * part))
		for i in steps + 1:
			var o := Vector2.from_angle(-PI / 2 - TAU * part * (1.0 - float(i) / steps))
			var k := (SLOT * 0.5) / maxf(absf(o.x), absf(o.y))
			pts.append(r.get_center() + o * k)
		if part > 0.02:
			draw_colored_polygon(pts, Color(0.0, 0.0, 0.02, 0.72))
		var left: float = hero.cooldowns[s]
		_label(str(ceili(left)) if left >= 1.0 else "%.1f" % left, r.get_center() + Vector2(0, 11), 32, Color.WHITE)
	var edge := color if ready else Color(0.3, 0.27, 0.38)
	if _refused[s] > 0.0:
		edge = Color(1, 0.2, 0.2)
	draw_rect(r, edge, false, 3.0 if _refused[s] > 0.0 else 2.0)
	_label(s, r.position + Vector2(7, 18), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	var n := HeroData.ranks(s)
	for i in n:
		var at := Vector2(r.get_center().x + (i - (n - 1) * 0.5) * 14.0, r.end.y - 9)
		draw_circle(at, 4.0, Color(0, 0, 0, 0.7))
		draw_circle(at, 3.0, GOLD if i < hero.ranks[s] else Color(0.25, 0.23, 0.3))
	if charges >= 0:
		# Kolik použití je nastřádáno a jak daleko je další.
		var at := Vector2(r.end.x - 14, r.position.y + 14)
		draw_circle(at, 13.0, Color.BLACK)
		if hero.cooldowns[s] > 0.0:
			draw_arc(at, 11.0, -PI / 2, -PI / 2 + TAU * (1.0 - hero.cooldowns[s] / maxf(hero.cooldown_max[s], 0.01)), 24, color, 3.0, true)
		_label(str(charges), at + Vector2(0, 6), 17, Color.WHITE if charges > 0 else Color(0.6, 0.6, 0.65))
	elif again:
		_label("znovu", Vector2(r.get_center().x, r.position.y + 18), 15, Color(1.0, 0.95, 0.6))
	if hero.can_rank_up(s):
		_draw_rank_arrow(_rank_rect(s))


## Šipka nahoru v rámečku: schopnost jde vylepšit kliknutím nebo přes Ctrl.
func _draw_rank_arrow(r: Rect2) -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	var over := r.has_point(get_local_mouse_position())
	draw_rect(r.grow(8.0), Color(1.0, 0.75, 0.2, 0.10 + 0.16 * pulse))
	draw_rect(r.grow(3.0), Color.BLACK)
	draw_rect(r, Color(0.5, 0.33, 0.04) if over else Color(0.26, 0.16, 0.03))
	draw_rect(r.grow(-1.5), Color(1.0, 0.8, 0.28).lerp(Color.WHITE, 0.35 * pulse), false, 3.5)
	var c := r.get_center() + Vector2(0, -2.0 * pulse)
	for part: Array in [[2.5, Color.BLACK], [0.0, Color(1.0, 0.9, 0.35).lerp(Color.WHITE, 0.4 if over else 0.0)]]:
		var k: float = part[0]
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -19 - k * 1.4), c + Vector2(18 + k * 1.6, 2 + k), c + Vector2(-18 - k * 1.6, 2 + k)]), part[1])
		draw_rect(Rect2(c + Vector2(-7.5 - k, 1), Vector2(15 + k * 2, 17 + k)), part[1])


const NUMBERS := [
	["damage", "Poškození %s", 1.0], ["again", "podruhé %s", 1.0], ["heal", "léčení %s", 1.0], ["shield", "štít %s", 1.0],
	["slow", "zpomalení %s %%", 100.0], ["stun", "omráčení %s s", 1.0], ["air", "ve vzduchu %s s", 1.0], ["root", "přikování %s s", 1.0],
	["fear", "panika %s s", 1.0], ["burn", "oheň %s za sekundu", 1.0], ["regen", "léčení %s za sekundu", 1.0], ["back", "vrátí %s %%", 100.0],
	["less", "poškození menší o %s %%", 100.0], ["rate", "rychlost útoku +%s %%", 100.0], ["power", "útok +%s", 1.0], ["time", "trvá %s s", 1.0],
	["duration", "trvá %s s", 1.0], ["most", "z pohlceného nejvýš +%s", 1.0], ["part", "síla %s %%", 100.0], ["bonus", "zesílí o %s %%", 100.0],
	["hp", "životy stromu %s", 1.0], ["gold", "%s zlata", 1.0], ["price", "nebo %s životů", 1.0],
]


## Čísla schopnosti na současném stupni. Poškození už počítá s předměty.
func _tip_numbers(s: String) -> String:
	if s == "P":
		return hero.passive_text()
	var skill := hero.skill(s)
	var out: Array[String] = []
	for n: Array in NUMBERS:
		var key: String = n[0]
		if not skill.has(key) or (key == "power" and hero.hero_id == "ramona") or (key in ["duration", "most", "part"] and not skill[key] is Array):
			continue
		var v := hero.value(s, key) * float(n[2])
		if key in ["damage", "again", "burn"]:
			v *= 1.0 + Items.sum(hero.items, "ability")
		out.append(n[1] % String.num(v, 0 if v >= 10.0 else 1).replace(".", ","))
	out.append("obnova %s s" % String.num(hero.value(s, "cooldown"), 1).replace(".", ","))
	var text := ", ".join(out)
	return text.left(1).to_upper() + text.substr(1)


func _draw_tip(s: String) -> void:
	var skill := hero.skill(s)
	_tip_box(skill["name"], "" if s == "P" else "Klávesa " + s, skill["text"], _tip_numbers(s), _bottom().x - 210)


func _draw_item_tip(id: String) -> void:
	_tip_box(Items.ALL[id]["name"], Items.KINDS[Items.ALL[id]["kind"]], "\n".join(Items.describe(id)), "Vypít klávesou %d" % (hero.items.find(id) + 1) if id == "lektvar" else "", _bottom().x + 60)


func _tip_box(title: String, small: String, text: String, foot: String, x: float) -> void:
	var w := 470.0
	var body := _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w - 36, 18).y
	var under := _font.get_multiline_string_size(foot, HORIZONTAL_ALIGNMENT_LEFT, w - 36, 17).y if foot != "" else -12.0
	var h := body + under + 72.0
	var r := Rect2(x, _bottom().y - 214 - h, w, h)
	draw_rect(r, Color(0.03, 0.025, 0.06, 0.96))
	draw_rect(r, GOLD, false, 2.0)
	_label(title, r.position + Vector2(18, 32), 22, Color(1.0, 0.9, 0.7), HORIZONTAL_ALIGNMENT_LEFT, title_font)
	_label(small, Vector2(r.end.x - 16, r.position.y + 30), 15, Color(0.7, 0.68, 0.78), HORIZONTAL_ALIGNMENT_RIGHT)
	draw_multiline_string(_font, r.position + Vector2(18, 60), text, HORIZONTAL_ALIGNMENT_LEFT, w - 36, 18, -1, Color(0.88, 0.87, 0.93))
	if foot != "":
		draw_multiline_string(_font, r.position + Vector2(18, 72 + body), foot, HORIZONTAL_ALIGNMENT_LEFT, w - 36, 17, -1, Color(0.7, 0.82, 1.0))


func _draw_news() -> void:
	var y := size.y * 0.2
	for n in _news:
		var age: float = n["age"]
		var special: bool = n["text"] in SPECIAL
		var a := smoothstep(0.0, 0.1, age) * (1.0 - smoothstep(2.3, 2.8, age))
		var font_size := 74 if special else 44
		# Hlášení přiletí zvětšené a dosedne.
		var pop := 1.0 + 0.7 * pow(maxf(0.0, 1.0 - age * 5.0), 2.0)
		var w := _bold.get_string_size(n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var mid := Vector2(size.x * 0.5, y)
		var band := font_size * 0.72
		var dark := Color(0.02, 0.01, 0.05, 0.78 * a)
		for side: float in [-1.0, 1.0]:
			var edge := mid.x + side * (w * 0.5 + 190.0)
			draw_polygon(PackedVector2Array([Vector2(mid.x, y - band), Vector2(edge, y - band), Vector2(edge, y + band), Vector2(mid.x, y + band)]),
				PackedColorArray([dark, Color(dark, 0.0), Color(dark, 0.0), dark]))
		var c: Color = GOLD.lightened(0.35) if special else (n["color"] as Color).lightened(0.25)
		c.a = a
		draw_set_transform(mid, 0.0, Vector2.ONE * pop)
		var at := Vector2(-w * 0.5, font_size * 0.35)
		draw_string(_bold, at + Vector2(2, 3), n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.8 * a))
		draw_string(_bold, at, n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)
		draw_set_transform(Vector2.ZERO)
		y += band * 2.0 + 12.0
