class_name VojakPose
extends RefCounted
## Pěšák a mág s kostrou. Každý druh pohybu se přepíná podle toho, co minion právě dělá.

static var _looks := {}

var minion: Minion
var player: AnimationPlayer
var _now := ""
var _hit := 0.0
var _was := false


static func dress(m: Minion) -> void:
	var root := Node3D.new()
	root.rotation.y = atan2(-m.facing.x, -m.facing.y)
	m.add_child(root)
	m.model = root
	var body := Models.pivot(root, "Body")
	var figure: Node3D = load("res://assets/postavy/%s.glb" % ("pesak" if m.type == "melee" else "mag")).instantiate()
	figure.rotation.y = PI
	figure.scale = Vector3.ONE * 0.92
	body.add_child(figure)
	if not _looks.has(m.team):
		var look := ShaderMaterial.new()
		look.shader = load("res://shaders/postava.gdshader")
		look.set_shader_parameter("team", Models.TEAM[m.team])
		look.set_shader_parameter("dye", 0.85)
		_looks[m.team] = look
	for i: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		i.material_override = _looks[m.team]
		i.layers = 1 | KostraPose.LAYER
	m.pose = VojakPose.new(m, figure)


func _init(m: Minion, figure: Node3D) -> void:
	minion = m
	player = figure.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for loop: String in ["klid", "beh"]:
		player.get_animation(loop).loop_mode = Animation.LOOP_LINEAR
	_play("beh")
	player.advance(randf())


func _play(clip: String, blend := 0.15) -> void:
	if _now != clip:
		_now = clip
		player.play(clip, blend)


func strike() -> void:
	_now = ""
	_play("uder1", 0.05)
	player.seek(player.current_animation_length * 0.3)
	_hit = 0.5


func animate(delta: float) -> void:
	_hit = maxf(0.0, _hit - delta)
	var winding := minion.windup_left > 0.0
	if winding and not _was:
		strike()
	_was = winding
	if _hit <= 0.0:
		_play("beh" if minion.pos.distance_squared_to(minion.prev_pos) > 0.2 else "klid")
	player.advance(delta)
