extends Node
## Zkouška online zápasu na jednom počítači: víc spuštěných her najednou.
##   GUESTS=2 godot --headless --path . -- --dev --net-host     založí hru a počká na dva hráče
##   godot --headless --path . -- --dev --net-join              připojí se, hraje za něj počítač přes síť
## Obě strany vypisují, co vidí, dev/porovnej.py výpisy porovná.
## SPEED zrychlí hru, MINUTES ji ukončí dřív, LEAVE a BACK: kdy se hráč odpojí a vrátí (v sekundách zápasu).

static var hosting := false
static var rounds := 0
static var left := false

var main: Node3D
var bot: Bot
var _mark := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent().main
	hosting = "--net-host" in OS.get_cmdline_user_args()
	Engine.time_scale = _env("SPEED", 1.0)
	Engine.max_physics_steps_per_frame = 32
	await get_tree().process_frame
	Net.closed.connect(func(why: String) -> void:
		print("KONEC SPOJENÍ: ", why)
		if not left:
			get_tree().quit())
	main.open()
	if Net.online():
		return
	if hosting:
		var trouble: String = Net.host_lan("Hostitel")
		print("ZALOŽENO %s %s" % [Net.code, trouble])
		main.menu.enter.emit()
		while Net.setup().count(MatchSetup.Who.HUMAN) < 1 + int(_env("GUESTS", 1)):
			await get_tree().create_timer(0.2, true, false, true).timeout
		await get_tree().create_timer(1.0, true, false, true).timeout
		print("OBSAZENO ", Net.setup().slots.map(func(s: Dictionary) -> String: return "%s/%s/%s" % [s["who"], s["name"], s["hero"]]))
		Net.begin()
	else:
		print("PŘIPOJUJU ", Net.join_lan("Host %d" % (OS.get_process_id() % 100), "127.0.0.1"))
		await Net.joined
		await get_tree().create_timer(0.3, true, false, true).timeout
		var heroes: Array = HeroData.HEROES.keys()
		var want := OS.get_environment("HERO")      # HERO=rosnar vynutí hrdinu
		Net.wish("hero", want if want != "" else heroes[randi() % heroes.size()])
		Net.wish("extra", "proud")


func _env(key: String, other: float) -> float:
	return float(OS.get_environment(key)) if OS.has_environment(key) else other


func _physics_process(delta: float) -> void:
	var g: Game = main.game
	if g == null or not is_instance_valid(g):
		return
	if g.winner >= 0:
		if _mark < INF:
			_mark = INF
			print("VÍTĚZ %d v čase %.1f" % [g.winner, g.time / 60.0])
			await get_tree().create_timer(4.0, true, false, true).timeout
			_next_round()
		return
	if not g.running:
		return
	if bot == null:
		bot = Bot.new(g, g.player, 5)
		bot.skill = 0.5
	if g.remote or hosting:
		bot.tick(delta)
	if g.time >= _mark:
		_mark = (floorf(g.time / 20.0) + 1.0) * 20.0
		_report(g)
	if not hosting and not left and g.time > _env("LEAVE", INF):
		left = true
		print("ODPOJUJU SE")
		_come_back()
	if g.time > _env("MINUTES", 60.0) * 60.0:
		print("ČAS VYPRŠEL")
		set_physics_process(false)
		await get_tree().create_timer(1.0, true, false, true).timeout
		get_tree().quit()


func _next_round() -> void:
	rounds += 1
	if rounds >= int(_env("ROUNDS", 1)):
		get_tree().quit()
		return
	main.menu.leave.emit()
	if hosting:
		await get_tree().create_timer(3.0, true, false, true).timeout


func _come_back() -> void:
	Net.stop("zkouška")


func _report(g: Game) -> void:
	var rows := []
	for h in g.heroes:
		rows.append("%d:%d/%d/%d/%d/%s" % [h.level, h.kills, h.deaths, h.assists, h.minion_kills, h.hero_id])
	var towers := g.structures.filter(func(s: Structure) -> bool: return s.alive).size()
	var p := g.player
	var mine := g.units.filter(func(u: Unit) -> bool: return u.team == p.team and u is Minion).size()
	print("STAV %d | %s | stavby %d | miniony %d,%d | já %s %d zlata, %d životů, %s, %s | body %d" % [roundi(g.time / 20.0) * 20, " ".join(rows), towers,
		g.units.filter(func(u: Unit) -> bool: return u.team == 0 and u is Minion).size(), g.units.filter(func(u: Unit) -> bool: return u.team == 1 and u is Minion).size(),
		p.hero_id, roundi(p.gold), roundi(p.hp), Vector2i(p.pos), p.items, p.points])
	if hosting:
		for id: int in Net.host.seats:
			var h: Hero = Net.host.seats[id]
			print("   HRÁČ %s %d zlata, %d životů, %s, %s | body %d" % [h.hero_id, roundi(h.gold), roundi(h.hp), Vector2i(h.pos), h.items, h.points])
