extends Node3D
## Vstupní bod: sestaví scénu a přepíná mezi nabídkou a zápasem.

enum Open { MENU, SELECT, MATCH }

static var next := Open.MENU         ## co se má ukázat po novém načtení scény
static var who: MatchSetup

var game: Game
var camera: CameraRig
var hud: Hud
var menu: Menu
var select: HeroSelect
var player: PlayerControl
var _layer: CanvasLayer
var _over := CanvasLayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Vývojové testy (dev/) nejsou součástí hry ke stažení.
	if "--dev" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://dev/dev_tools.gd"):
		var tools: Node = load("res://dev/dev_tools.gd").new()
		tools.main = self
		add_child(tools)
		return
	open()


## Nabídka a výběr hrdiny. Bojiště se staví, až když je jasné, kdo hraje.
func open() -> void:
	if who == null:
		who = MatchSetup.fresh()
	_over.layer = 5
	add_child(_over)
	select = HeroSelect.new()
	select.match_ = who
	select.visible = false
	select.confirmed.connect(launch)
	select.back.connect(func() -> void:
		select.visible = false
		menu.show_start())
	_over.add_child(select)
	menu = Menu.new()
	menu.play.connect(func() -> void:
		menu.visible = false
		select.visible = true)
	menu.resume.connect(_resume)
	menu.restart.connect(_reload.bind(Open.MATCH))
	menu.leave.connect(_reload.bind(Open.SELECT))
	_over.add_child(menu)
	match next:
		Open.MENU: menu.show_start()
		Open.SELECT:
			menu.visible = false
			select.visible = true
		Open.MATCH: launch()


func launch() -> void:
	menu.show_loading()
	select.visible = false
	# Dva snímky, aby se nápis stihl ukázat, než se začne stavět.
	await get_tree().process_frame
	await get_tree().process_frame
	build()
	game.fx.warm_up(game.player.pos)
	await get_tree().create_timer(0.8).timeout
	start()


func build() -> void:
	var fog := FogOfWar.new()
	add_child(fog)
	var world := World.new()
	add_child(world)
	world.build(fog.get_texture())
	game = Game.new()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	game.rng.randomize()
	var picks := MatchSetup.new()
	picks.slots = who.slots.duplicate(true)
	picks.me = who.me
	game.setup(false, picks)
	var mine := game.hero_of(MatchSetup.team_of(who.me), MatchSetup.role_of(who.me))
	game.player = mine
	fog.game = game
	world.watch(game)
	for h in game.heroes:
		if h != mine:
			var bot := Bot.new(game, h, randi())
			bot.skill = 0.5
			game.controllers.append(bot)
	game.match_over.connect(_on_match_over)

	camera = CameraRig.new()
	camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.hero = mine
	add_child(camera)
	camera.snap_to(mine.visual_position())
	camera.make_current()
	game.impact.connect(camera.shake)

	_layer = CanvasLayer.new()
	add_child(_layer)
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.game = game
	hud.hero = mine
	hud.camera = camera
	hud.fog = fog.get_texture()
	_layer.add_child(hud)

	player = PlayerControl.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.game = game
	player.hero = mine
	player.camera = camera
	player.hud = hud
	add_child(player)
	camera.edge_pan = false
	hud.visible = false


func start() -> void:
	menu.visible = false
	hud.visible = true
	game.running = true
	camera.edge_pan = true
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED


func _resume() -> void:
	get_tree().paused = false
	menu.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED


func _reload(to: Open) -> void:
	get_tree().paused = false
	next = to
	get_tree().reload_current_scene()


func _unhandled_key_input(event: InputEvent) -> void:
	if game == null or not event.is_action_pressed("ui_cancel"):
		return
	if hud.shop.visible:
		hud.shop.toggle()
	elif get_tree().paused:
		_resume()
	elif game.running:
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		menu.show_pause()


func _on_match_over(winner: int) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.scoreboard.visible = false
	hud.shop.visible = false
	camera.edge_pan = false
	camera.locked = false
	camera.snap_to(Arena.to_world(game.cores[1 - winner].pos))
	camera.shake(0.5)
	await get_tree().create_timer(2.6).timeout
	menu.show_end(winner == game.player.team, game.player, game.time)
