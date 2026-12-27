class_name Uvod
extends Control
## Úvodní obrazovka: všichni hrdinové, přihlášení, nový účet a ověření e-mailu.

signal done

const GOLD := Color("#e6bf74")
const PALE := Color("#f0d8a4")
const TEXT := Color("#e9e0cf")
const DIM := Color("#b5aa94")
const BAD := Color("#ff9a80")
const GOOD := Color("#a8e6a1")
const WIDE := 372.0

var account := Ucet.new()
var title_font := FontVariation.new()
var _box: VBoxContainer
var _note: Label
var _busy := false
var _email := ""                  ## přenáší se mezi obrazovkami
var _nick := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(account)
	title_font.base_font = load("res://assets/fonts/cinzel.ttf")
	title_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 650}
	var art := TextureRect.new()
	art.texture = load("res://assets/uvod/vsichni-hrdinove.jpg")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	var holder := MarginContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	holder.add_theme_constant_override("margin_left", 51)
	add_child(holder)
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var s := _frame(Color(0.045, 0.05, 0.1, 0.95), Color("#a9854c"), 2)
	s.content_margin_left = 36
	s.content_margin_right = 36
	s.content_margin_top = 34
	s.content_margin_bottom = 30
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 26
	panel.add_theme_stylebox_override("panel", s)
	holder.add_child(panel)
	_box = VBoxContainer.new()
	_box.custom_minimum_size.x = WIDE
	_box.add_theme_constant_override("separation", 9)
	panel.add_child(_box)
	_start()


func _start() -> void:
	_page("Přihlášení")
	_line("Přihlašuji…", 21, TEXT, true)
	if await account.resume():
		_enter()
	elif Ucet.email != "" and not Ucet.verified:
		show_verify()
	else:
		show_login()


func _enter() -> void:
	Menu._remember(Ucet.nick)
	done.emit()


# --- Obrazovky ---

func show_login(message := "", color := BAD) -> void:
	_page("Přihlášení")
	var mail := _field("E-mail", _email)
	var password := _field("Heslo", "", true)
	var keep := CheckBox.new()
	keep.text = "Neodhlašovat mě"
	keep.button_pressed = account.remember
	keep.add_theme_font_size_override("font_size", 20)
	for c: String in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		keep.add_theme_color_override(c, TEXT)
	_box.add_child(keep)
	_space(6)
	var go := func() -> void:
		_email = mail.text
		account.remember = keep.button_pressed
		if await _try(account.login.bind(mail.text, password.text)):
			if Ucet.inside:
				_enter()
			else:
				show_verify("Nejdřív potvrď svůj e-mail.", BAD)
	_button("Přihlásit se", go, true)
	_link("Zapomenuté heslo", func() -> void:
		if await _try(account.forgot.bind(mail.text)):
			_say("Pokud na tenhle e-mail máme účet, poslali jsme na něj odkaz pro nové heslo.", GOOD))
	_say_place(message, color)
	_line("nebo", 19, DIM, true)
	_button("Vytvořit účet", func() -> void:
		_email = mail.text
		show_register())
	_enter_key([mail, password], go)
	(password if _email != "" else mail).grab_focus()


func show_register() -> void:
	_page("Vytvořit účet")
	var mail := _field("E-mail", _email)
	var called := _field("Nick", _nick)
	called.max_length = Net.NAME_LENGTH
	_line("Tak tě uvidí ostatní hráči.", 18, DIM)
	var password := _field("Heslo", "", true)
	_line("Aspoň %d znaků." % Ucet.PASSWORD_MIN, 18, DIM)
	_space(6)
	var go := func() -> void:
		_email = mail.text
		_nick = called.text
		if await _try(account.register.bind(mail.text, called.text, password.text)):
			show_verify()
		elif Ucet.email != "":
			# Účet vznikl, jen neodešel e-mail.
			show_verify(_note.text, BAD)
	_button("Vytvořit účet", go, true)
	_say_place()
	_link("Už mám účet, přihlásit se", func() -> void:
		_email = mail.text
		show_login())
	_enter_key([mail, called, password], go)
	mail.grab_focus()


func show_verify(message := "", color := BAD) -> void:
	_page("Ověř svůj e-mail")
	_line("Na adresu", 21, TEXT, true)
	_line(Ucet.email, 21, Color.WHITE, true)
	_line("jsme poslali odkaz. Klikni na něj a vrať se do hry.", 21, TEXT, true)
	_space(6)
	_button("Mám ověřeno", func() -> void:
		if await _try(account.refresh_state):
			if Ucet.inside:
				_enter()
			else:
				_say("E-mail ještě není potvrzený. Klikni na odkaz, který v něm je.", BAD), true)
	_button("Poslat znovu", func() -> void:
		if await _try(account.send_verification):
			_say("Poslali jsme nový e-mail.", GOOD))
	_say_place(message, color)
	_link("Změnit e-mail", func() -> void:
		_email = Ucet.email
		_nick = Ucet.nick
		if await _try(account.discard):
			show_register())
	_link("Přihlásit se jiným účtem", func() -> void:
		Ucet.sign_out()
		show_login())
	_line("Nepřišel? Podívej se i do spamu.", 18, DIM, true)


# --- Stavebnice ---

## Provede požadavek a po dobu čekání nepustí další. Vrací, jestli se povedl.
func _try(what: Callable) -> bool:
	if _busy:
		return false
	_busy = true
	_say("Chvilku strpení…", DIM)
	var trouble: String = await what.call()
	_busy = false
	_say(trouble, BAD)
	return trouble == ""


func _page(title: String) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var l := _line(title, 32, PALE, true)
	l.add_theme_font_override("font", title_font)
	_space(6)


func _line(text: String, font_size: int, color: Color, middle := false) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if middle:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)
	return l


func _space(height: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = height
	_box.add_child(c)


func _say_place(message := "", color := BAD) -> void:
	_note = _line("", 19, color, true)
	_say(message, color)


func _say(text: String, color: Color) -> void:
	_note.text = text
	_note.visible = text != ""
	_note.add_theme_color_override("font_color", color)


func _field(caption: String, text: String, secret := false) -> LineEdit:
	_line(caption, 20, Color("#cfc4ae"))
	var e := LineEdit.new()
	e.text = text
	e.secret = secret
	e.max_length = 128
	e.custom_minimum_size.y = 56
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", 22)
	for state: String in ["normal", "focus"]:
		var s := _frame(Color(0.02, 0.025, 0.05), Color("#e8c27a") if state == "focus" else Color("#6d5c40"), 2)
		s.content_margin_left = 16
		s.content_margin_right = 16
		e.add_theme_stylebox_override(state, s)
	if not secret:
		_box.add_child(e)
		return e
	var row := HBoxContainer.new()
	row.add_child(e)
	var show := Button.new()
	show.text = "Ukázat"
	show.flat = true
	show.focus_mode = Control.FOCUS_NONE
	show.custom_minimum_size.x = 88
	show.add_theme_font_size_override("font_size", 19)
	show.add_theme_color_override("font_color", GOLD)
	show.pressed.connect(func() -> void:
		e.secret = not e.secret
		show.text = "Ukázat" if e.secret else "Skrýt")
	row.add_child(show)
	_box.add_child(row)
	return e


func _enter_key(fields: Array[LineEdit], go: Callable) -> void:
	for e in fields:
		e.text_submitted.connect(func(_text: String) -> void: go.call())


func _button(text: String, action: Callable, first := false) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 64
	b.add_theme_font_override("font", title_font)
	b.add_theme_font_size_override("font_size", 25)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color("#1a1206") if first else PALE)
	for state: String in ["normal", "hover", "pressed"]:
		var fill := Color("#c89a50") if first else Color(0.05, 0.055, 0.11)
		b.add_theme_stylebox_override(state, _frame(fill.lightened(0.15) if state == "hover" else fill, Color("#f4dda5") if first else Color("#8c7145"), 2))
	b.add_theme_stylebox_override("focus", _frame(Color.TRANSPARENT, Color.WHITE, 2))
	b.pressed.connect(action)
	_box.add_child(b)


func _link(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", GOLD)
	b.pressed.connect(action)
	_box.add_child(b)


func _frame(fill: Color, line: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = line
	s.set_border_width_all(width)
	return s
