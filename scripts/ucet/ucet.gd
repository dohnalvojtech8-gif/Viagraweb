class_name Ucet
extends Node
## Účet hráče: založení, ověření e-mailu a přihlášení přes Firebase Authentication.
## Každý požadavek vrací zprávu pro hráče, prázdný text znamená, že se povedl.

## Veřejný klíč projektu Firebase. Není tajný, smí být ve hře. Prázdný = přihlášení je vypnuté.
const KEY := ""
const FILE := "user://ucet.cfg"
const NICK_MIN := 3
const PASSWORD_MIN := 8
const OFFLINE := "Nejde se připojit k internetu. Zkontroluj připojení a zkus to znovu."

## Zkoušky si adresy a klíč přesměrují na napodobeninu.
static var key := KEY
static var accounts_url := "https://identitytoolkit.googleapis.com/v1/accounts"
static var token_url := "https://securetoken.googleapis.com/v1/token"

static var inside := false       ## hráč prošel přihlášením
static var verified := false
static var nick := ""
static var email := ""
static var _id := ""             ## krátkodobý průkaz, platí hodinu
static var _refresh := ""        ## z něj se dělá nový průkaz

var remember := true
var offline := false             ## poslední požadavek selhal kvůli spojení


static func turned_on() -> bool:
	return key != ""


# --- Co hráč dělá ---

func register(new_email: String, new_nick: String, password: String) -> String:
	new_nick = Net.clean_name(new_nick)
	var trouble := check_new(new_email, new_nick, password)
	if trouble != "":
		return trouble
	var r := await _account(":signUp", {"email": new_email.strip_edges(), "password": password, "returnSecureToken": true})
	if r.has("trouble"):
		return r["trouble"]
	_accept(r)
	email = new_email.strip_edges()
	nick = new_nick
	verified = false
	# Účet už existuje. Když se nepovede zbytek, hráč ho dokončí tlačítkem Poslat znovu.
	await _save_nick()
	return await send_verification()


func login(old_email: String, password: String) -> String:
	if old_email.strip_edges() == "" or password == "":
		return "Vyplň e-mail i heslo."
	var r := await _account(":signInWithPassword", {"email": old_email.strip_edges(), "password": password, "returnSecureToken": true})
	if r.has("trouble"):
		return r["trouble"]
	_accept(r)
	email = old_email.strip_edges()
	return await refresh_state()


## Přihlášení z minula. Bez internetu pustí hráče dál pod uloženým nickem.
func resume() -> bool:
	if not _load():
		return false
	var trouble := await _renew()
	if trouble == "":
		trouble = await refresh_state()
	if offline:
		inside = nick != ""
		return inside
	if trouble != "":
		sign_out()
		return false
	return inside


## Zjistí nick a jestli už hráč klikl na odkaz v e-mailu.
func refresh_state() -> String:
	var r := await _with_id(":lookup", {})
	if r.has("trouble"):
		return r["trouble"]
	var users: Array = r.get("users", [])
	if users.is_empty():
		return "Účet už neexistuje."
	verified = users[0].get("emailVerified", false)
	email = users[0].get("email", email)
	var called: String = Net.clean_name(users[0].get("displayName", ""))
	if called != "":
		nick = called
	elif nick != "":
		await _save_nick()
	else:
		nick = Net.clean_name(email.get_slice("@", 0))
	inside = verified
	if inside:
		_store()
	return ""


func send_verification() -> String:
	var r := await _with_id(":sendOobCode", {"requestType": "VERIFY_EMAIL"})
	return r.get("trouble", "")


func forgot(old_email: String) -> String:
	if old_email.strip_edges() == "":
		return "Napiš nahoře svůj e-mail a klikni znovu."
	var r := await _account(":sendOobCode", {"requestType": "PASSWORD_RESET", "email": old_email.strip_edges()})
	# Jestli účet existuje, neprozrazujeme.
	return "" if r.get("code", "") == "EMAIL_NOT_FOUND" else r.get("trouble", "")


## Zruší neověřený účet, aby si hráč mohl opravit překlep v e-mailu.
func discard() -> String:
	var r := await _with_id(":delete", {})
	if r.has("trouble") and r.get("code", "") != "USER_NOT_FOUND":
		return r["trouble"]
	sign_out()
	return ""


static func sign_out() -> void:
	inside = false
	verified = false
	nick = ""
	email = ""
	_id = ""
	_refresh = ""
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


static func check_new(new_email: String, new_nick: String, password: String) -> String:
	var parts := new_email.strip_edges().split("@")
	if parts.size() != 2 or parts[0] == "" or not parts[1].contains(".") or " " in new_email.strip_edges():
		return "E-mail nevypadá správně."
	if new_nick.length() < NICK_MIN:
		return "Nick musí mít aspoň %d znaky." % NICK_MIN
	if password.length() < PASSWORD_MIN:
		return "Heslo musí mít aspoň %d znaků." % PASSWORD_MIN
	return ""


# --- Spojení s Firebase ---

func _save_nick() -> void:
	await _with_id(":update", {"displayName": nick, "returnSecureToken": false})


func _accept(r: Dictionary) -> void:
	_id = r.get("idToken", "")
	_refresh = r.get("refreshToken", "")


## Požadavek za přihlášeného hráče. Prošlý průkaz jednou obnoví.
func _with_id(what: String, body: Dictionary) -> Dictionary:
	body["idToken"] = _id
	var r := await _account(what, body)
	if r.get("code", "") in ["TOKEN_EXPIRED", "INVALID_ID_TOKEN"]:
		var trouble := await _renew()
		if trouble != "":
			return {"trouble": trouble}
		body["idToken"] = _id
		r = await _account(what, body)
	return r


func _renew() -> String:
	var form := "grant_type=refresh_token&refresh_token=" + _refresh.uri_encode()
	var r := await _send(token_url, "application/x-www-form-urlencoded", form)
	if r.has("trouble"):
		return r["trouble"]
	_id = r.get("id_token", "")
	_refresh = r.get("refresh_token", _refresh)
	return ""


func _account(what: String, body: Dictionary) -> Dictionary:
	return await _send(accounts_url + what, "application/json", JSON.stringify(body))


func _send(url: String, kind: String, body: String) -> Dictionary:
	offline = false
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var head := PackedStringArray(["Content-Type: " + kind, "X-Firebase-Locale: cs"])
	if http.request(url + "?key=" + key.uri_encode(), head, HTTPClient.METHOD_POST, body) != OK:
		http.queue_free()
		offline = true
		return {"trouble": OFFLINE}
	var answer: Array = await http.request_completed
	http.queue_free()
	if answer[0] != HTTPRequest.RESULT_SUCCESS:
		offline = true
		return {"trouble": OFFLINE}
	var data: Variant = JSON.parse_string((answer[3] as PackedByteArray).get_string_from_utf8())
	if answer[1] == 200 and data is Dictionary:
		return data
	var code := ""
	if data is Dictionary and data.get("error") is Dictionary:
		# Firebase za kód někdy přidá vysvětlení: "WEAK_PASSWORD : Password should be…"
		code = str(data["error"].get("message", "")).get_slice(" ", 0)
	# Porucha na straně služby není důvod hráče odhlásit.
	offline = answer[1] >= 500
	return {"trouble": explain(code), "code": code}


static func explain(code: String) -> String:
	match code:
		"EMAIL_EXISTS": return "Tenhle e-mail už účet má. Zkus se přihlásit."
		"INVALID_EMAIL", "MISSING_EMAIL": return "E-mail nevypadá správně."
		"INVALID_LOGIN_CREDENTIALS", "INVALID_PASSWORD", "EMAIL_NOT_FOUND": return "E-mail nebo heslo nesedí."
		"WEAK_PASSWORD", "PASSWORD_DOES_NOT_MEET_REQUIREMENTS": return "Heslo je moc slabé, zkus delší."
		"TOO_MANY_ATTEMPTS_TRY_LATER": return "Moc pokusů za sebou. Počkej chvíli a zkus to znovu."
		"RESET_PASSWORD_EXCEED_LIMIT", "QUOTA_EXCEEDED": return "Dnes už další e-mail poslat nejde. Zkus to zítra."
		"USER_DISABLED": return "Tenhle účet je zablokovaný."
		"USER_NOT_FOUND", "TOKEN_EXPIRED", "INVALID_ID_TOKEN", "INVALID_REFRESH_TOKEN": return "Přihlášení vypršelo, přihlas se znovu."
	return "Něco se nepovedlo, zkus to za chvíli." + (" (%s)" % code if code != "" else "")


# --- Uložené přihlášení ---

## Soubor jde přečíst jen na počítači, kde vznikl. Heslo se neukládá nikdy.
static func _lock() -> String:
	return "5v5" + OS.get_unique_id()


func _store() -> void:
	if not remember:
		if FileAccess.file_exists(FILE):
			DirAccess.remove_absolute(FILE)
		return
	var f := ConfigFile.new()
	f.set_value("ucet", "obnova", _refresh)
	f.set_value("ucet", "nick", nick)
	f.set_value("ucet", "email", email)
	f.save_encrypted_pass(FILE, _lock())


func _load() -> bool:
	var f := ConfigFile.new()
	if not FileAccess.file_exists(FILE) or f.load_encrypted_pass(FILE, _lock()) != OK:
		return false
	_refresh = f.get_value("ucet", "obnova", "")
	nick = f.get_value("ucet", "nick", "")
	email = f.get_value("ucet", "email", "")
	return _refresh != ""
