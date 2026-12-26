extends Node3D
## Vstupní bod: sestaví scénu a přepíná mezi nabídkou a zápasem.

static var skip_menu := false

var game: Game
var camera: CameraRig
var hud: Hud
var menu: Menu
var player: PlayerControl


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Vývojové testy (dev/) nejsou součástí hry ke stažení.
	if "--dev" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://dev/dev_tools.gd"):
		var tools: Node = load("res://dev/dev_tools.gd").new()
		tools.main = self
		add_child(tools)
		return
	build()
	if skip_menu:
		start()
	else:
		menu.show_start()
		game.fx.warm_up(game.player.pos)


func build() -> void:
	var fog := FogOfWar.new()
	add_child(fog)
	var world := World.new()
	add_child(world)
	world.build(fog.get_texture())
	game = Game.new()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	game.setup(false)
	var mine := game.hero_of(Game.BLUE, "Midlaner")
	game.player = mine
	fog.game = game
	world.watch(game)
	for h in game.heroes:
		if h != mine:
			game.controllers.append(Bot.new(game, h as DarkHorn, randi()))
	game.match_over.connect(_on_match_over)

	camera = CameraRig.new()
	camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.hero = mine
	add_child(camera)
	camera.snap_to(mine.visual_position())
	camera.make_current()
	game.impact.connect(camera.shake)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.game = game
	hud.hero = mine
	hud.camera = camera
	hud.fog = fog.get_texture()
	layer.add_child(hud)

	player = PlayerControl.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.game = game
	player.hero = mine
	player.camera = camera
	player.hud = hud
	add_child(player)

	menu = Menu.new()
	menu.play.connect(start)
	menu.resume.connect(_resume)
	menu.restart.connect(_restart)
	layer.add_child(menu)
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


func _restart() -> void:
	get_tree().paused = false
	skip_menu = true
	get_tree().reload_current_scene()


func _unhandled_key_input(event: InputEvent) -> void:
	if game == null or not event.is_action_pressed("ui_cancel"):
		return
	if get_tree().paused:
		_resume()
	elif game.running:
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		menu.show_pause()


func _on_match_over(winner: int) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.scoreboard.visible = false
	camera.edge_pan = false
	camera.locked = false
	camera.snap_to(Arena.to_world(game.cores[1 - winner].pos))
	camera.shake(0.5)
	await get_tree().create_timer(2.6).timeout
	menu.show_end(winner == game.player.team, game.player, game.time)
