extends Node
## Online hra: místnost, do které se hráči připojí, a spojení během zápasu.
## Zápas počítá hostitel. Cestu mezi počítači obstará libovolný MultiplayerPeer:
## místní síť nebo Epic.

signal lobby_changed
signal joined
signal match_begins
signal everyone_ready
signal closed(reason: String)

enum Mode { OFF, HOST, GUEST }

const PORT := 24555
const NAME_LENGTH := 16
const BUILD_WAIT := 60.0        ## jak dlouho hostitel čeká, než se všem postaví bojiště
const LOST := 12.0              ## po jaké době ticha je spojení ztracené

var mode := Mode.OFF
var way := ""                   ## "lan" nebo "epic"
var code := ""                  ## co hostitel řekne ostatním, aby se připojili
var my_name := ""
var in_match := false
var host: NetHost
var guest: NetGuest
var _token := ""                ## podle něj hostitel pozná vracejícího se hráče
var _heard := {}                ## číslo spojení -> kdy se naposledy ozvalo
var _built := {}
var _seats := {}                ## token -> místo v rozehraném zápase
var _tokens := {}               ## číslo spojení -> token
var _beat := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_token = str(randi()) + str(Time.get_ticks_usec())
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: stop("Nepodařilo se připojit. Zkontroluj kód a jestli hostitel hru už založil."))
	multiplayer.server_disconnected.connect(func() -> void: stop("Hostitel hru ukončil."))


func online() -> bool:
	return mode != Mode.OFF


func hosting() -> bool:
	return mode == Mode.HOST


func guesting() -> bool:
	return mode == Mode.GUEST


static func clean_name(text: String) -> String:
	var out := ""
	for c in text.strip_edges():
		if c.unicode_at(0) >= 32:
			out += c
	return out.left(NAME_LENGTH).strip_edges()


# --- Místnost ---

func host_lan(player_name: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 9) != OK:
		return "Hru se nepodařilo založit, nejspíš už na tomhle počítači jedna běží."
	open_room(peer, player_name, "lan", " nebo ".join(_addresses()))
	return ""


## Adresy počítače v místní síti. Může jich být víc, třeba kabel a wifi zároveň.
func _addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		var near := a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32))
		# 192.168.56 používají programy pro virtuální počítače, zvenku se tam nikdo nedostane.
		if near and not a.begins_with("192.168.56.") and out.size() < 3:
			out.append(a)
	if out.is_empty():
		out.append("127.0.0.1")
	return out


func join_lan(player_name: String, address: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address.strip_edges(), PORT) != OK:
		return "Tahle adresa neplatí."
	enter_room(peer, player_name, "lan")
	return ""


## Hostitel založí místnost nad hotovým spojením.
func open_room(peer: MultiplayerPeer, player_name: String, new_way: String, new_code: String) -> void:
	_forget()
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	way = new_way
	code = new_code
	my_name = clean_name(player_name)
	if my_name == "":
		my_name = "Hostitel"
	var who := setup()
	for i in 10:
		if i != who.me and who.slots[i]["who"] == MatchSetup.Who.HUMAN:
			who.slots[i]["who"] = MatchSetup.Who.BOT
	who.slots[who.me]["name"] = my_name
	who.slots[who.me]["peer"] = 1
	lobby_changed.emit()


func enter_room(peer: MultiplayerPeer, player_name: String, new_way: String) -> void:
	_forget()
	multiplayer.multiplayer_peer = peer
	mode = Mode.GUEST
	way = new_way
	my_name = clean_name(player_name)


func setup() -> MatchSetup:
	var main := load("res://scripts/main.gd")
	if main.who == null:
		main.who = MatchSetup.fresh()
	return main.who


func _forget() -> void:
	host = null
	guest = null
	in_match = false
	_heard.clear()
	_built.clear()
	_seats.clear()
	_tokens.clear()


## Konec online hry. S důvodem, když ho hráč nezpůsobil sám.
func stop(reason := "") -> void:
	if mode == Mode.OFF:
		return
	mode = Mode.OFF
	_forget()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	var who := setup()
	for i in 10:
		var s := who.slots[i]
		s["peer"] = 0
		s["name"] = ""
		if i != who.me and s["who"] == MatchSetup.Who.HUMAN:
			s["who"] = MatchSetup.Who.BOT
	closed.emit(reason)


func _on_connected() -> void:
	_hello.rpc_id(1, _version(), my_name, _token)


func _version() -> String:
	return ProjectSettings.get_setting("application/config/version")


@rpc("any_peer", "call_remote", "reliable")
func _hello(version: String, player_name: String, token: String) -> void:
	if mode != Mode.HOST:
		return
	var id := multiplayer.get_remote_sender_id()
	if version != _version():
		_refuse(id, "Každý máte jinou verzi hry. Hostitel má %s, ty %s." % [_version(), version.left(12)])
		return
	if _seat_of(id) >= 0:
		return
	var who := setup()
	_heard[id] = _now()
	_tokens[id] = token
	if in_match:
		if not _seats.has(token) or host == null or not host.game.running:
			_refuse(id, "Zápas už běží. Počkej, až skončí.")
			return
		who.slots[_seats[token]]["peer"] = id
		_begin.rpc_id(id, who.slots)
		return
	var at := _free_place(who)
	if at < 0:
		_refuse(id, "Všech deset míst je obsazených.")
		return
	var called := clean_name(player_name)
	var s := who.slots[at]
	s["who"] = MatchSetup.Who.HUMAN
	s["hero"] = ""
	s["name"] = called if called != "" else "Hráč %d" % (who.count(MatchSetup.Who.HUMAN))
	s["peer"] = id
	s["extras"] = []
	share()


## Nejdřív do týmu, kde je méně lidí.
func _free_place(who: MatchSetup) -> int:
	var team := 0 if who.count(MatchSetup.Who.HUMAN, 0) <= who.count(MatchSetup.Who.HUMAN, 1) else 1
	for t: int in [team, 1 - team]:
		for r: int in [2, 3, 0, 1, 4]:
			if who.slots[t * 5 + r]["who"] != MatchSetup.Who.HUMAN:
				return t * 5 + r
	return -1


func _refuse(id: int, why: String) -> void:
	_refused.rpc_id(id, why)
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if mode == Mode.HOST and id in multiplayer.get_peers():
			multiplayer.multiplayer_peer.disconnect_peer(id))


@rpc("authority", "call_remote", "reliable")
func _refused(why: String) -> void:
	stop(why)


func _seat_of(id: int) -> int:
	var who := setup()
	for i in 10:
		if who.slots[i]["peer"] == id and who.slots[i]["who"] == MatchSetup.Who.HUMAN:
			return i
	return -1


## Hostitel rozešle, jak je místnost obsazená.
func share() -> void:
	if mode != Mode.HOST:
		return
	_lobby.rpc(setup().slots)
	lobby_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _lobby(slots: Array) -> void:
	_take_slots(slots)
	joined.emit()
	lobby_changed.emit()


func _take_slots(slots: Array) -> void:
	var who := setup()
	who.slots.assign(slots)
	for i in 10:
		if who.slots[i]["peer"] == multiplayer.get_unique_id():
			who.me = i


## Přání hráče v místnosti: hrdina, místo, doplňkové schopnosti.
func wish(what: String, value: Variant) -> void:
	_wish.rpc_id(1, what, value)


@rpc("any_peer", "call_remote", "reliable")
func _wish(what: String, value: Variant) -> void:
	if mode != Mode.HOST or in_match:
		return
	var at := _seat_of(multiplayer.get_remote_sender_id())
	if at < 0:
		return
	var who := setup()
	match what:
		"hero":
			if value is String and HeroData.HEROES.has(value):
				who.pick(at, value)
		"extra":
			if value is String and Extras.ALL.has(value):
				who.pick_extra(at, value)
		"place":
			if value is int and value >= 0 and value < 10 and who.slots[value]["who"] != MatchSetup.Who.HUMAN:
				who.move(at, value)
	share()


# --- Zápas ---

## Hostitel spustí zápas všem.
func begin() -> void:
	var who := setup()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	who.fill(rng)
	in_match = true
	_built.clear()
	_seats.clear()
	for i in 10:
		if _tokens.has(who.slots[i]["peer"]):
			_seats[_tokens[who.slots[i]["peer"]]] = i
	_begin.rpc(who.slots)
	match_begins.emit()


@rpc("authority", "call_remote", "reliable")
func _begin(slots: Array) -> void:
	_take_slots(slots)
	in_match = true
	match_begins.emit()


## Bojiště je postavené. Hostitel počká na ostatní, připojený hráč na jeho pokyn.
func attach(game: Game) -> void:
	if mode == Mode.HOST:
		host = NetHost.new(game, self)
		guest = null
		game.match_over.connect(func(_w: int) -> void:
			in_match = false
			share())
		var until := _now() + BUILD_WAIT
		while mode == Mode.HOST and _now() < until and not _all_built():
			await get_tree().create_timer(0.1).timeout
		if mode != Mode.HOST:
			return
		for i in 10:
			var s := setup().slots[i]
			if s["who"] == MatchSetup.Who.HUMAN and s["peer"] != 1:
				var h := game.hero_of(MatchSetup.team_of(i), MatchSetup.role_of(i))
				host.seats[s["peer"]] = h
				if not _built.has(s["peer"]):
					host.leave(s["peer"])
		_go.rpc()
		everyone_ready.emit()
	else:
		guest = NetGuest.new(game, self)
		host = null
		_ready_to_play.rpc_id(1)


func _all_built() -> bool:
	for s in setup().slots:
		if s["who"] == MatchSetup.Who.HUMAN and s["peer"] != 1 and s["peer"] in multiplayer.get_peers() and not _built.has(s["peer"]):
			return false
	return true


@rpc("any_peer", "call_remote", "reliable")
func _ready_to_play() -> void:
	if mode != Mode.HOST:
		return
	var id := multiplayer.get_remote_sender_id()
	_built[id] = true
	_heard[id] = _now()
	# Kdo se vrátil do běžícího zápasu nebo se opozdil, dostane hrdinu zpátky od počítače.
	if in_match and host != null and host.game.running and not host.seats.has(id):
		var at := _seat_of(id)
		if at >= 0:
			host.join(id, host.game.hero_of(MatchSetup.team_of(at), MatchSetup.role_of(at)))
			_go.rpc_id(id)


@rpc("authority", "call_remote", "reliable")
func _go() -> void:
	if guest:
		guest.last_heard = _now()
	everyone_ready.emit()


func _physics_process(delta: float) -> void:
	if mode == Mode.OFF:
		return
	if host != null and is_instance_valid(host.game) and (host.game.running or not host.game.outbox.is_empty()):
		host.tick()
	_beat -= delta
	if _beat > 0.0:
		return
	_beat = 1.0
	if mode == Mode.GUEST:
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_alive.rpc_id(1)
		if guest != null and is_instance_valid(guest.game) and guest.game.running and guest.silence() > LOST:
			stop("Spojení s hostitelem se ztratilo.")
	elif in_match and host != null and host.game.running:
		for id: int in host.seats.keys():
			if _now() - _heard.get(id, _now()) > LOST:
				multiplayer.multiplayer_peer.disconnect_peer(id)
				_on_peer_left(id)


func _now() -> float:
	return Time.get_ticks_msec() * 0.001


@rpc("any_peer", "call_remote", "unreliable")
func _alive() -> void:
	_heard[multiplayer.get_remote_sender_id()] = _now()


func _on_peer_left(id: int) -> void:
	if mode != Mode.HOST:
		return
	_heard.erase(id)
	_built.erase(id)
	var at := _seat_of(id)
	if host != null and in_match:
		host.leave(id)
	elif at >= 0:
		var s := setup().slots[at]
		s["who"] = MatchSetup.Who.BOT
		s["hero"] = ""
		s["name"] = ""
		s["peer"] = 0
		share()
	_tokens.erase(id)


func send_state(id: int, data: PackedByteArray) -> void:
	_state.rpc_id(id, data)


func send_events(id: int, time: float, list: Array) -> void:
	_events.rpc_id(id, time, list)


func send_order(what: String, args: Array) -> void:
	if mode == Mode.GUEST:
		_order.rpc_id(1, what, args)


@rpc("authority", "call_remote", "unreliable")
func _state(data: PackedByteArray) -> void:
	if guest != null and is_instance_valid(guest.game) and not data.is_empty():
		guest.state(data)


@rpc("authority", "call_remote", "reliable")
func _events(time: float, list: Array) -> void:
	if guest != null and is_instance_valid(guest.game):
		guest.events(time, list)


@rpc("any_peer", "call_remote", "reliable")
func _order(what: String, args: Array) -> void:
	if host != null and is_instance_valid(host.game):
		host.order(multiplayer.get_remote_sender_id(), what, args)
