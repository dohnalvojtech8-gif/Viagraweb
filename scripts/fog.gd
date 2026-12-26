class_name FogOfWar
extends SubViewport
## Malý obrázek celého bojiště: světlo tam, kam vidí tým hráče.
## Čtou ho shadery země, stromů a minimapy. O viditelnosti jednotek rozhoduje Game.sees().

const AREA := Vector2(Arena.GROUND, Arena.GROUND)
const TEXELS := Vector2i(512, 512)

var game: Game
var _canvas: Node2D
var _spot: GradientTexture2D


func _init() -> void:
	size = TEXELS
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.86, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	_spot = GradientTexture2D.new()
	_spot.gradient = g
	_spot.fill = GradientTexture2D.FILL_RADIAL
	_spot.fill_from = Vector2(0.5, 0.5)
	_spot.fill_to = Vector2(1.0, 0.5)
	_spot.width = 128
	_spot.height = 128


func _ready() -> void:
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.size = TEXELS
	add_child(back)
	_canvas = Node2D.new()
	_canvas.draw.connect(_paint)
	add_child(_canvas)


func _process(_delta: float) -> void:
	_canvas.queue_redraw()


func _paint() -> void:
	if game == null or game.player == null:
		return
	var scale_ := Vector2(TEXELS) / AREA
	for u in game.units:
		if u.team != game.player.team or not u.alive:
			continue
		var at := Arena.to_logic(u.visual_position())
		var r := u.vision() * 1.06
		_spot_at(at, r, scale_)
	for reveal in game.reveals:
		if reveal["team"] == game.player.team:
			_spot_at(reveal["pos"], reveal["radius"] * 1.06, scale_)


func _spot_at(at: Vector2, r: float, scale_: Vector2) -> void:
	_canvas.draw_texture_rect(_spot, Rect2((at - Vector2(r, r) + AREA * 0.5) * scale_, Vector2(r, r) * 2.0 * scale_), false)
