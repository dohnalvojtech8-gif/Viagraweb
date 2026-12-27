class_name ZverPose
extends MonsterPose
## Čtyřnohá bestie se skutečnou kostrou (assets/prisery/<druh>.glb z dev/postavy/ctyrnohy.py):
## dýchá, větří, cválá, útočí, škubne se při zásahu a po smrti se svalí.

const HIT := 0.45                     ## ve kterém dílu úderu dopadne rána
const LOOKS := {
	"red": {"walk": 143.0, "run": 413.0, "glow": Color(1.0, 0.12, 0.05), "range": 3.2, "ahead": 0.42},
	"small": {"walk": 114.0, "run": 328.0, "glow": Color(0.6, 0.2, 1.0), "range": 1.8, "ahead": 0.1},
}

var beast: Monster
var look: Dictionary
var _winding := false
var _busy := 0.0
var _hp := 0.0
var _pace := 0.0


static func ready_made(type: String) -> bool:
	return LOOKS.has(type) and ResourceLoader.exists("res://assets/prisery/%s.glb" % type)


static func dress(m: Monster, b: Node3D) -> ZverPose:
	var figure: Node3D = load("res://assets/prisery/%s.glb" % m.type).instantiate()
	figure.name = "Figure"
	figure.rotation.y = PI
	figure.position.z = -float(LOOKS[m.type]["ahead"])      # střed těla na střed kruhu pod ním
	b.add_child(figure)
	var p := ZverPose.new()
	p.beast = m
	p.look = LOOKS[m.type]
	p._hp = m.hp
	p.player = figure.find_children("*", "AnimationPlayer", true, false)[0]
	p.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for loop: String in ["klid", "chuze", "beh"]:
		p.player.get_animation(loop).loop_mode = Animation.LOOP_LINEAR
	for i: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		i.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))
		i.layers = 1 | KostraPose.LAYER
		var mat := i.mesh.surface_get_material(0) as BaseMaterial3D
		if mat:
			mat.emission_energy_multiplier = 9.0
	var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
	var head := BoneAttachment3D.new()
	head.bone_name = "head"
	skeleton.add_child(head)
	var l := OmniLight3D.new()
	l.light_color = p.look["glow"]
	l.omni_range = p.look["range"]
	l.light_energy = 0.3
	l.position = Vector3(0, 0.35, 0.75)
	head.add_child(l)
	p._play("klid", 1.0, 0.0)
	p.player.advance(fmod(m.pos.x * 0.013, 3.0))      # každý kus dýchá jindy
	return p


func animate(delta: float) -> void:
	_busy -= delta
	_pace = lerpf(_pace, beast.pos.distance_to(beast.prev_pos) * 60.0, 1.0 - exp(-14.0 * delta))
	var winding := beast.windup_left > 0.0
	if not beast.alive:
		_play("smrt", 1.1, 0.12)
	elif winding:
		if not _winding:
			_now = ""
			_play("uder", player.get_animation("uder").length * HIT / maxf(beast.windup_left, 0.1), 0.1)
			player.seek(0.0)
			_busy = beast.windup_left + 0.4
	elif _pace > 25.0:
		if _pace > float(look["run"]) * 0.45:
			_play("beh", clampf(_pace / float(look["run"]), 0.6, 1.7), 0.16)
		else:
			_play("chuze", clampf(_pace / float(look["walk"]), 0.5, 1.5), 0.2)
	elif beast.hp < _hp - beast.max_hp * 0.04 and _busy <= 0.0:
		_now = ""
		_play("zasah", 1.0, 0.06)
		player.seek(0.0)
		_busy = 0.45
	elif _busy <= 0.0:
		_play("klid", 1.0, 0.3)
	_winding = winding
	_hp = beast.hp
	player.advance(delta)
