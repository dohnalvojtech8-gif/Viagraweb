class_name Hud
extends Control
## Ukazatele životů, spodní panel, skóre a hlášení. Vše se kreslí jedním průchodem.

const GOLD := Color(0.85, 0.68, 0.36)
const PANEL := Color(0.035, 0.03, 0.07, 0.88)
const SLOT := 84.0
const SPECIAL := ["First blood", "Double kill", "Triple kill", "Quadra kill", "Penta kill"]
const TIPS := {
	"P": ["Dvojí proud", "Modrá schopnost soupeře označí. Rudý výboj značku odpálí a přidá poškození."],
	"Q": ["Rudý výboj", "Výboj z pravé ruky zraní prvního soupeře v cestě a odpálí na něm modrou značku."],
	"W": ["Modrá tíha", "Pole těžké gravitace zraňuje, zpomaluje a označuje soupeře."],
	"E": ["Pohlcení", "Stíny tě na chvíli skryjí a přenesou o kus dál. Přitom tě nejde zasáhnout."],
	"R": ["Zatmění", "Temná koule stáhne soupeře ke svému středu a vybuchne."],
}
const COLORS := {"Q": Color(1.0, 0.25, 0.32), "W": Color(0.3, 0.62, 1.0), "E": Color(0.55, 0.35, 0.9), "R": Color(0.85, 0.5, 1.0)}

var game: Game
var hero: DarkHorn
var camera: CameraRig
var fog: Texture2D
var minimap: Minimap
var scoreboard: Scoreboard
var title_font: FontFile = load("res://assets/fonts/cinzel.ttf")
var portrait: Texture2D = load("res://assets/dark-horn-portret.jpg")
var _font: Font
var _bold := FontVariation.new()
var _texts: Array[Dictionary] = []
var _news: Array[Dictionary] = []
var _refused := {"Q": 0.0, "W": 0.0, "E": 0.0, "R": 0.0}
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
	return Rect2(b.x - 150.0 + i * (SLOT + 12.0), b.y - 140.0, SLOT, SLOT)


func _rank_rect(slot: String) -> Rect2:
	var r := slot_rect(slot)
	return Rect2(r.position + Vector2(22, -50), Vector2(40, 34))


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
	if not hero.alive:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.0, 0.08, 0.35))
		_label("Vrátíš se za %d s" % ceili(hero.respawn_left), Vector2(size.x * 0.5, size.y * 0.4), 44, Color(0.95, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER, title_font)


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
		var color: Color = [Color(0.3, 0.68, 1.0), Color(0.95, 0.27, 0.22), Color(0.92, 0.72, 0.3)][u.team]
		var id := u.get_instance_id()
		var shown: float = lerpf(_shown_hp.get(id, u.hp), u.hp, 0.12)
		_shown_hp[id] = shown
		match u.kind:
			Unit.Kind.MINION:
				_bar(p, 62, 7, u, color, shown)
			Unit.Kind.HERO:
				if u == hero:
					color = Color(0.32, 0.85, 0.42)
				_bar(p, 128, 15, u, color, shown, 100.0)
				var h := u as Hero
				var box := Rect2(p.x - 64 - 27, p.y - 5, 25, 24)
				draw_rect(box, Color(0.04, 0.03, 0.08, 0.95))
				draw_rect(box, GOLD, false, 1.5)
				_label(str(h.level), box.get_center() + Vector2(0, 6), 16, Color.WHITE)
				_label(h.role if h != hero else "Ty", p + Vector2(0, -7), 14, Color(1, 1, 1, 0.8))
				var dot := 0
				for b: Array in [[h.blue_left, Color(0.35, 0.65, 1.0)], [h.red_left, Color(1.0, 0.35, 0.3)]]:
					if b[0] > 0.0:
						draw_circle(p + Vector2(74 + dot * 14, 8), 6.0, Color(0, 0, 0, 0.8))
						draw_circle(p + Vector2(74 + dot * 14, 8), 4.5, b[1])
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
			_:
				_bar(p, 150, 13, u, color if not u.invulnerable else color.darkened(0.45), shown, 1000.0)
				if u.invulnerable:
					_label("chráněno", p + Vector2(0, -6), 14, Color(0.8, 0.8, 0.9, 0.8))
		if u.mark_left > 0.0:
			var m := p + Vector2(0, -20 if u.kind != Unit.Kind.HERO else -28)
			var s := 9.0
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s), m + Vector2(s * 0.7, 0), m + Vector2(0, s), m + Vector2(-s * 0.7, 0)]), Color(0.45, 0.8, 1.0))


func _bar(p: Vector2, w: float, h: float, u: Unit, color: Color, shown: float, notch := 0.0) -> void:
	var r := Rect2(p.x - w * 0.5, p.y, w, h)
	draw_rect(r.grow(2.0), Color(0.02, 0.02, 0.04, 0.9))
	draw_rect(Rect2(r.position, Vector2(w * clampf(shown / u.max_hp, 0, 1), h)), Color(1, 0.95, 0.85, 0.75))
	var fill := Rect2(r.position, Vector2(w * clampf(u.hp / u.max_hp, 0, 1), h))
	draw_rect(fill, color)
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, h * 0.4)), Color(1, 1, 1, 0.16))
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
	var frame := Rect2(b.x - 310, b.y - 156, 660, 162)
	draw_rect(frame, PANEL)
	draw_rect(frame, Color(GOLD, 0.8), false, 2.0)
	# Portrét, úroveň a zkušenosti
	var pc := Vector2(b.x - 236, b.y - 82)
	draw_circle(pc, 60, Color(0.1, 0.08, 0.16))
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 40:
		var o := Vector2.from_angle(TAU * i / 40.0)
		pts.append(pc + o * 54)
		uvs.append(Vector2(0.5, 0.5) + o * 0.5)
	draw_colored_polygon(pts, Color.WHITE, uvs, portrait)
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
	# Životy
	var bar := Rect2(b.x - 150, b.y - 42, 372, 28)
	draw_rect(bar, Color(0.05, 0.08, 0.06))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * hero.hp / hero.max_hp, bar.size.y)), Color(0.18, 0.62, 0.3))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * hero.hp / hero.max_hp, 11)), Color(1, 1, 1, 0.14))
	draw_rect(bar, Color(0, 0, 0, 0.8), false, 2.0)
	_label("%d / %d" % [ceili(hero.hp), roundi(hero.max_hp)], bar.get_center() + Vector2(0, 7), 19, Color.WHITE)
	# Zlato, zabité miniony, útok
	var x := b.x + 246
	_label("Zlato", Vector2(x, b.y - 122), 15, Color(0.75, 0.72, 0.8), HORIZONTAL_ALIGNMENT_LEFT)
	_label(str(roundi(hero.gold)), Vector2(x, b.y - 99), 24, Color(1.0, 0.82, 0.35), HORIZONTAL_ALIGNMENT_LEFT)
	_label("Miniony", Vector2(x, b.y - 74), 15, Color(0.75, 0.72, 0.8), HORIZONTAL_ALIGNMENT_LEFT)
	_label(str(hero.minion_kills), Vector2(x, b.y - 51), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_label("Útok %d" % roundi(hero.damage), Vector2(x, b.y - 20), 17, Color(0.9, 0.85, 0.8), HORIZONTAL_ALIGNMENT_LEFT)

	var bx := b.x - 296.0
	for buff: Array in [["Obnova", hero.blue_left, Color(0.35, 0.62, 1.0)], ["Zpomalení", hero.red_left, Color(1.0, 0.35, 0.3)]]:
		if buff[1] > 0.0:
			var chip := Rect2(bx, b.y - 192, 128, 30)
			draw_rect(chip, PANEL)
			draw_rect(Rect2(chip.position, Vector2(chip.size.x * buff[1] / Balance.BUFF_TIME, chip.size.y)), Color(buff[2], 0.35))
			draw_rect(chip, buff[2], false, 1.5)
			_label("%s %d" % [buff[0], ceili(buff[1])], chip.get_center() + Vector2(0, 6), 16, Color.WHITE)
			bx += 138.0

	var mouse := get_viewport().get_mouse_position()
	for s: String in Hero.SLOTS:
		if slot_rect(s).has_point(mouse):
			_draw_tip(s)
	if mouse.distance_to(pc) < 60.0:
		_draw_tip("P")


func _draw_slot(s: String) -> void:
	var r := slot_rect(s)
	var learned: bool = hero.ranks[s] > 0
	var ready: bool = learned and hero.cooldowns[s] <= 0.0
	var color: Color = COLORS[s]
	draw_rect(r, color.darkened(0.78))
	_icon(s, r.get_center() - Vector2(0, 3), color if learned else Color(0.35, 0.33, 0.4))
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
	var n: int = Balance.ABILITIES[s]["ranks"]
	for i in n:
		var at := Vector2(r.get_center().x + (i - (n - 1) * 0.5) * 14.0, r.end.y - 9)
		draw_circle(at, 4.0, Color(0, 0, 0, 0.7))
		draw_circle(at, 3.0, GOLD if i < hero.ranks[s] else Color(0.25, 0.23, 0.3))
	if hero.can_rank_up(s):
		var plus := _rank_rect(s)
		var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
		draw_rect(plus, Color(0.35, 0.24, 0.06, 0.95))
		draw_rect(plus, GOLD * pulse, false, 2.5)
		_label("+", plus.get_center() + Vector2(0, 10), 30, Color(1.0, 0.9, 0.6))


func _icon(s: String, c: Vector2, color: Color) -> void:
	var bright := color.lightened(0.45)
	match s:
		"Q":
			draw_colored_polygon(PackedVector2Array([c + Vector2(26, -26), c + Vector2(8, 10), c + Vector2(-28, 26), c + Vector2(-8, -8)]), color)
			draw_line(c + Vector2(-20, 20), c + Vector2(24, -24), bright, 4.0, true)
		"W":
			for i in 3:
				draw_arc(c + Vector2(0, 4), 10.0 + i * 9.0, i * 1.1, i * 1.1 + 4.4, 28, color if i else bright, 4.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -28), c + Vector2(9, -28), c + Vector2(0, -8)]), bright)
		"E":
			draw_circle(c + Vector2(-13, 4), 13, color.darkened(0.4))
			draw_circle(c + Vector2(13, 4), 13, color)
			draw_line(c + Vector2(-22, -20), c + Vector2(12, -20), bright, 4.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(10, -29), c + Vector2(26, -20), c + Vector2(10, -11)]), bright)
		"R":
			draw_circle(c, 27, color)
			draw_circle(c, 22, Color(0.02, 0.0, 0.04))
			draw_arc(c, 25, PI * 0.6, PI * 1.4, 24, Color(1.0, 0.25, 0.35) if hero.ranks[s] > 0 else color, 5.0, true)
			draw_arc(c, 25, -PI * 0.4, PI * 0.4, 24, Color(0.3, 0.6, 1.0) if hero.ranks[s] > 0 else color, 5.0, true)


func _tip_numbers(s: String) -> String:
	if s == "P":
		return "Odpálení značky: %d poškození" % roundi(hero.mark_damage())
	var rank := maxi(1, hero.ranks[s])
	var a: Dictionary = Balance.ABILITIES[s]
	var out := ""
	if a.has("damage"):
		out = "Poškození %d" % roundi(Balance.ability(s, "damage", rank))
	if a.has("slow"):
		out += ", zpomalení %d %%" % roundi(Balance.ability(s, "slow", rank) * 100)
	if out != "":
		out += ", "
	return out + ("obnova %s s" % String.num(Balance.ability(s, "cooldown", rank), 1).replace(".", ","))


func _draw_tip(s: String) -> void:
	var tip: Array = TIPS[s]
	var b := _bottom()
	var w := 460.0
	var body := _font.get_multiline_string_size(tip[1], HORIZONTAL_ALIGNMENT_LEFT, w - 36, 18)
	var h := body.y + 92.0
	var r := Rect2(b.x - 150, b.y - 222 - h, w, h)
	draw_rect(r, Color(0.03, 0.025, 0.06, 0.96))
	draw_rect(r, GOLD, false, 2.0)
	_label(tip[0], r.position + Vector2(18, 32), 22, Color(1.0, 0.9, 0.7), HORIZONTAL_ALIGNMENT_LEFT, title_font)
	draw_multiline_string(_font, r.position + Vector2(18, 60), tip[1], HORIZONTAL_ALIGNMENT_LEFT, w - 36, 18, -1, Color(0.88, 0.87, 0.93))
	_label(_tip_numbers(s), r.position + Vector2(18, h - 16), 18, Color(0.7, 0.82, 1.0), HORIZONTAL_ALIGNMENT_LEFT)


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
