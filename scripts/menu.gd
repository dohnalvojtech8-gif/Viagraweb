class_name Menu
extends Control
## Úvodní obrazovka, pauza a konec zápasu.

signal play
signal resume
signal enter
signal restart
signal leave
signal sign_out

const CONTROLS := [
	["Pravé tlačítko myši", "pohyb, na soupeři útok"],
	["Q  W  E  R", "schopnosti; při podržení ukážou dosah, po puštění se sešlou"],
	["D  F", "dvě doplňkové schopnosti, které sis vybral"],
	["Ctrl + Q W E R", "vylepšit schopnost (nebo kliknout na šipku)"],
	["B", "návrat na základnu, trvá 8 sekund"],
	["P", "obchod (nebo kliknout na zlato), nakupuje se na základně"],
	["1 až 6", "použít předmět, třeba lektvar"],
	["Z", "zamknout nebo odemknout kameru"],
	["Mezerník", "vrátit pohled na hrdinu"],
	["Tab", "tabulka hráčů (stisknout, nebo podržet)"],
	["Minimapa", "levé tlačítko posune pohled, pravé pošle hrdinu"],
	["Kolečko myši", "přiblížit nebo oddálit"],
	["Esc", "pauza"],
]

var title_font: FontFile = load("res://assets/fonts/cinzel.ttf")
var _box: VBoxContainer
var _art: TextureRect
var _shade: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	_art = TextureRect.new()
	_art.texture = load("res://assets/dark-horn-wallpaper.jpg")
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.anchor_left = 0.55
	_art.anchor_right = 1.0
	_art.anchor_bottom = 1.0
	_art.clip_contents = true
	add_child(_art)
	var holder := MarginContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	holder.add_theme_constant_override("margin_left", 130)
	add_child(holder)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 16)
	holder.add_child(_box)


func _open(solid: bool) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_shade.color = Color(0.03, 0.025, 0.06, 1.0 if solid else 0.78)
	_art.visible = solid
	visible = true


func _text(text: String, font_size: int, color: Color, title := false) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if title:
		l.add_theme_font_override("font", title_font)
	_box.add_child(l)


func _button(text: String, action: Callable, first := false) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 62)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override("font", title_font)
	b.add_theme_font_size_override("font_size", 28)
	b.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.32, 0.16, 0.55) if first else Color(0.12, 0.1, 0.2)
		if state == "hover":
			s.bg_color = s.bg_color.lightened(0.15)
		s.border_color = Hud.GOLD
		s.set_border_width_all(2)
		s.set_corner_radius_all(4)
		b.add_theme_stylebox_override(state, s)
	b.pressed.connect(action)
	_box.add_child(b)


func _controls() -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 9)
	for row: Array in CONTROLS:
		for i in 2:
			var l := Label.new()
			l.text = row[i]
			l.add_theme_font_size_override("font_size", 20)
			l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55) if i == 0 else Color(0.85, 0.84, 0.92))
			g.add_child(l)
	_box.add_child(g)


func show_start() -> void:
	_open(true)
	_text("5v5", 110, Color(0.96, 0.92, 1.0), true)
	_text("Pět na pět, tři linie, džungle a šestnáct hrdinů.", 26, Color(0.75, 0.7, 0.9))
	_text("Znič rudé věže a za nimi rudé jádro.", 22, Color(0.85, 0.84, 0.92))
	_controls()
	_button("Vybrat hrdinu", func() -> void: play.emit(), true)
	_button("Hrát online", show_online)
	_attack_switch()
	if Ucet.inside:
		_button("Odhlásit se", func() -> void: sign_out.emit())
	_button("Konec", get_tree().quit)


## Založení hry pro ostatní, nebo připojení k někomu.
func show_online(note := "") -> void:
	_open(true)
	_text("Hrát online", 72, Color(0.96, 0.92, 1.0), true)
	_text(note if note != "" else "Zatím na stejné wifi. Přes internet to půjde, až bude hotový Epic.", 22,
		Color(1.0, 0.65, 0.5) if note != "" else Color(0.75, 0.7, 0.9))
	_text("Tvoje jméno", 22, Color(1.0, 0.85, 0.55))
	var called := _field(_name(), "Jak ti mají říkat", Net.NAME_LENGTH)
	_button("Založit hru", func() -> void:
		_remember(called.text)
		var trouble: String = Net.host_lan(called.text)
		if trouble != "":
			show_online(trouble)
		else:
			enter.emit(), true)
	_text("Kód od toho, kdo hru založil", 22, Color(1.0, 0.85, 0.55))
	var address := _field("", "Například 192.168.0.12", 64)
	_button("Připojit se", func() -> void:
		_remember(called.text)
		if address.text.strip_edges() == "":
			show_online("Napiš kód, který ti řekl hostitel.")
			return
		var trouble: String = Net.join_lan(called.text, address.text)
		if trouble != "":
			show_online(trouble)
		else:
			show_loading("Připojuju…")
			_button("Zrušit", func() -> void:
				Net.stop()
				show_online()))
	_button("Zpět", func() -> void:
		Net.stop()
		show_start())


func _field(text: String, hint: String, length: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint
	e.max_length = length
	e.custom_minimum_size = Vector2(420, 54)
	e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	e.add_theme_font_size_override("font_size", 24)
	_box.add_child(e)
	return e


static func _name() -> String:
	var f := ConfigFile.new()
	f.load("user://hrac.cfg")
	return f.get_value("hrac", "jmeno", "")


static func _remember(text: String) -> void:
	var f := ConfigFile.new()
	f.load("user://hrac.cfg")
	f.set_value("hrac", "jmeno", Net.clean_name(text))
	f.save("user://hrac.cfg")


## Nastavení hráče: má hrdina po útoku útočit dál?
static func auto_attack() -> bool:
	var f := ConfigFile.new()
	f.load("user://hrac.cfg")
	return f.get_value("hrac", "utoky", true)


func _attack_switch() -> void:
	var label := func() -> String:
		return "Automatické útoky: %s" % ("zapnuté" if auto_attack() else "vypnuté")
	_button(label.call(), func() -> void:
		var f := ConfigFile.new()
		f.load("user://hrac.cfg")
		f.set_value("hrac", "utoky", not auto_attack())
		f.save("user://hrac.cfg")
		(_box.get_child(_box.get_children().find_custom(func(c: Node) -> bool: return c is Button and c.text.begins_with("Automatické"))) as Button).text = label.call())


func show_loading(text := "Připravuju bojiště…") -> void:
	_open(true)
	_text(text, 48, Color(0.96, 0.92, 1.0), true)


func show_pause() -> void:
	_open(false)
	_text("Nabídka" if Net.online() else "Pauza", 72, Color(0.96, 0.92, 1.0), true)
	if Net.online():
		_text("Zápas běží dál. Když odejdeš, hraje za tebe počítač." if Net.guesting() else "Zápas běží dál. Když odejdeš, skončí všem.", 24, Color(1.0, 0.8, 0.5))
	_controls()
	_button("Pokračovat", func() -> void: resume.emit(), true)
	_attack_switch()
	if not Net.online():
		_button("Začít znovu", func() -> void: restart.emit())
	_button("Odejít ze zápasu" if Net.online() else "Do nabídky", func() -> void: leave.emit())
	_button("Konec", get_tree().quit)


func show_end(won: bool, h: Hero, time: float) -> void:
	_open(false)
	_text("Vítězství" if won else "Porážka", 96, Color(0.55, 0.85, 1.0) if won else Color(1.0, 0.45, 0.42), true)
	_text("Čas %d:%02d     Úroveň %d" % [int(time) / 60, int(time) % 60, h.level], 26, Color(0.9, 0.88, 0.96))
	_text("Zabití %d     Smrti %d     Asistence %d     Zabité miniony %d     Zlato %d" % [h.kills, h.deaths, h.assists, h.minion_kills, roundi(h.gold)], 26, Color(0.9, 0.88, 0.96))
	if Net.online():
		_button("Zpět do místnosti", func() -> void: leave.emit(), true)
	else:
		_button("Hrát znovu", func() -> void: restart.emit(), true)
		_button("Vybrat jiného hrdinu", func() -> void: leave.emit())
	_button("Konec", get_tree().quit)
