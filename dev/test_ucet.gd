extends Node
## Zkouška účtů a úvodní obrazovky proti napodobenině Firebase:
##   python3 dev/falesna_firebase.py 9099 &
##   godot --headless --path . dev/test_ucet.tscn
## Se složkou navíc uloží snímky obrazovek (potřebuje okno):
##   godot --path . dev/test_ucet.tscn -- --shots=/tmp/obrazky

const SERVER := "http://127.0.0.1:9099"

var bad := 0
var shots := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	Ucet.sign_out()
	is_(Ucet.turned_on(), Ucet.KEY != "", "bez klíče je přihlášení vypnuté")
	Ucet.key = "zkouska"
	Ucet.accounts_url = SERVER + "/v1/accounts"
	Ucet.token_url = SERVER + "/token"
	await _rules()
	await _screens()
	Ucet.sign_out()
	print("UCTY: ", "vse v poradku" if bad == 0 else "%d chyb" % bad)
	get_tree().quit(bad)


func is_(got: Variant, want: Variant, what: String) -> void:
	if got != want:
		bad += 1
		printerr("CHYBA: %s: je %s, ma byt %s" % [what, got, want])


func _get_state(path: String) -> Dictionary:
	var h := HTTPRequest.new()
	add_child(h)
	h.request(SERVER + path)
	var r: Array = await h.request_completed
	h.queue_free()
	return JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())


func _rules() -> void:
	var u := Ucet.new()
	add_child(u)
	is_(await u.register("spatne", "Stín", "heslo123"), "E-mail nevypadá správně.", "spatny e-mail")
	is_(await u.register("a@b.cz", "ab", "heslo123"), "Nick musí mít aspoň 3 znaky.", "kratky nick")
	is_(await u.register("a@b.cz", "Stín", "kratke"), "Heslo musí mít aspoň 8 znaků.", "kratke heslo")
	is_(await u.register(" a@b.cz ", "StínZatmění", "heslo123"), "", "novy ucet")
	is_(Ucet.inside, false, "bez overeni dovnitr nesmi")
	is_(FileAccess.file_exists(Ucet.FILE), false, "neovereny ucet se neuklada")
	var state := await _get_state("/stav")
	is_(state["users"]["a@b.cz"]["displayName"], "StínZatmění", "nick je u uctu")
	is_(state["mails"], [["VERIFY_EMAIL", "a@b.cz", "cs"]], "cesky overovaci e-mail")
	is_(await u.register("a@b.cz", "Jiný", "heslo123"), Ucet.explain("EMAIL_EXISTS"), "obsazeny e-mail")
	Ucet.sign_out()
	is_(await u.login("a@b.cz", "spatneheslo"), "E-mail nebo heslo nesedí.", "spatne heslo")
	is_(await u.login("a@b.cz", "heslo123"), "", "prihlaseni bez overeni")
	is_(Ucet.inside, false, "neovereny zustava venku")
	await _get_state("/potvrd?email=a@b.cz")
	await _get_state("/propadni")
	is_(await u.refresh_state(), "", "propadly prukaz se obnovi")
	is_([Ucet.inside, Ucet.nick], [true, "StínZatmění"], "po overeni je uvnitr")
	# Nové spuštění hry: paměť je prázdná, zůstal jen soubor.
	Ucet.inside = false
	Ucet.nick = ""
	Ucet._refresh = ""
	is_(await u.resume(), true, "prihlaseni z minula")
	is_(Ucet.nick, "StínZatmění", "nick z minula")
	var address := Ucet.token_url
	Ucet.token_url = "http://127.0.0.1:9/token"
	Ucet.inside = false
	is_(await u.resume(), true, "bez internetu pusti ulozeneho hrace")
	Ucet.token_url = address
	u.remember = false
	is_(await u.login("a@b.cz", "heslo123"), "", "prihlaseni bez pamatovani")
	is_(FileAccess.file_exists(Ucet.FILE), false, "nepamatovat smaze soubor")
	is_(await u.forgot("nikdo@b.cz"), "", "neznamy e-mail se neprozradi")
	is_(await u.forgot("a@b.cz"), "", "zapomenute heslo")
	state = await _get_state("/stav")
	is_(state["mails"].back()[0], "PASSWORD_RESET", "e-mail s novym heslem")
	Ucet.sign_out()
	is_(await u.resume(), false, "po odhlaseni se neprihlasi")
	u.queue_free()


## Projde obrazovky tak, jak je bude klikat hráč.
func _screens() -> void:
	var s := Uvod.new()
	add_child(s)
	var entered := [false]
	s.done.connect(func() -> void: entered[0] = true)
	await _until(s, "Přihlásit se")
	await _shot("1-prihlaseni")
	await _click(s, "Přihlásit se")
	is_(s._note.text, "Vyplň e-mail i heslo.", "prazdne prihlaseni")
	await _shot("2-chyba")
	await _click(s, "Vytvořit účet")
	_fill(s, ["hrac@email.cz", "StínZatmění", "tajneheslo"])
	await _shot("3-novy-ucet")
	await _click(s, "Vytvořit účet")
	await _until(s, "Mám ověřeno")
	await _shot("4-overeni")
	await _click(s, "Změnit e-mail")
	await _until(s, "Už mám účet, přihlásit se")
	var state := await _get_state("/stav")
	is_(state["users"].has("hrac@email.cz"), false, "ucet s preklepem je pryc")
	_fill(s, ["hrac2@email.cz", "StínZatmění", "tajneheslo"])
	await _click(s, "Vytvořit účet")
	await _until(s, "Mám ověřeno")
	await _click(s, "Mám ověřeno")
	is_(entered[0], false, "bez kliknuti na odkaz nepusti")
	await _shot("5-neovereno")
	await _get_state("/potvrd?email=hrac2@email.cz")
	await _click(s, "Mám ověřeno")
	is_(entered[0], true, "po overeni pusti do hry")
	is_(Menu._name(), "StínZatmění", "nick se pouzije ve hre")
	s.queue_free()


func _fill(s: Uvod, texts: Array) -> void:
	var fields := s._box.find_children("*", "LineEdit", true, false)
	for i in texts.size():
		fields[i].text = texts[i]


func _button(s: Uvod, text: String) -> Button:
	for b: Button in s._box.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null


func _click(s: Uvod, text: String) -> void:
	_button(s, text).pressed.emit()
	await get_tree().process_frame
	while s._busy:
		await get_tree().process_frame


func _until(s: Uvod, text: String) -> void:
	for i in 600:
		if _button(s, text) != null and not s._busy:
			return
		await get_tree().process_frame
	is_(false, true, "obrazovka s tlacitkem " + text)


func _shot(called: String) -> void:
	if shots == "":
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [shots, called], 0.92)
