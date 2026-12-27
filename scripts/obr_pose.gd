class_name ObrPose
extends RefCounted
## Lekron se skutečnou kostrou (assets/prisery/lekron.glb): dýchá, kráčí, bije pěstmi do země.

const HEIGHT := 5.6
const HIT := 0.8                      ## ve kterém dílu úderu dopadnou pěsti

var giant: Monster
var player: AnimationPlayer
var body: Node3D
var _now := ""
var _winding := false
var _busy := 0.0
var _hp := 0.0
var _awake := true


static func ready_made() -> bool:
	return ResourceLoader.exists("res://assets/prisery/lekron.glb")


static func dress(m: Monster, b: Node3D) -> ObrPose:
	var figure: Node3D = load("res://assets/prisery/lekron.glb").instantiate()
	figure.name = "Figure"
	figure.rotation.y = PI
	b.add_child(figure)
	var p := ObrPose.new()
	p.giant = m
	p.body = b
	p.player = figure.find_children("*", "AnimationPlayer", true, false)[0]
	p.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for loop: String in ["klid", "chuze"]:
		p.player.get_animation(loop).loop_mode = Animation.LOOP_LINEAR
	var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
	for i: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		i.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 9, 10))
		i.layers = 1 | KostraPose.LAYER
		var mat := i.mesh.surface_get_material(0) as BaseMaterial3D
		if mat:
			mat.emission_energy_multiplier = 2.2
	var chest := BoneAttachment3D.new()             # výheň v břiše dýmá a jiskří
	chest.bone_name = "spine_02"
	skeleton.add_child(chest)
	Vfx.particles(chest, Vector3(0, 0, 0.7), Vfx.SPARK, {"amount": 26, "life": 1.5, "ball": 0.5, "spread": 60.0, "speed": Vector2(0.4, 2.0), "gravity": Vector3(0, 1.6, 0), "size": Vector2(0.06, 0.16), "color": Color(1.0, 0.5, 0.12), "end": Color(1.0, 0.12, 0.02), "energy": 6.0, "along": true, "stretch": 1.8, "swirl": 2.0, "once": false})
	Vfx.smoke(chest, Vector3(0, 0.9, -0.5), {"amount": 16, "life": 2.4, "ball": 0.4, "speed": Vector2(0.2, 0.7), "gravity": Vector3(0, 1.1, 0), "size": Vector2(0.8, 2.0), "lit": Color(0.36, 0.3, 0.29), "dark": Color(0.06, 0.04, 0.05), "color": Color(1, 1, 1, 0.3), "soft": true, "once": false})
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.42, 0.1)
	l.omni_range = 8.0
	l.light_energy = 0.8
	l.position = Vector3(0, 0.1, 1.7)
	chest.add_child(l)
	p._play("klid", 1.0, 0.0)
	return p


func _play(clip: String, speed := 1.0, blend := 0.35) -> void:
	if _now != clip:
		player.play(clip, blend)
	_now = clip
	player.speed_scale = speed


func animate(delta: float) -> void:
	_busy -= delta
	var step := giant.pos.distance_to(giant.prev_pos)
	var winding := giant.windup_left > 0.0
	if not giant.alive:
		_play("smrt", 1.0, 0.2)
	elif winding:
		if not _winding:
			_now = ""
			_play("uder", player.get_animation("uder").length * HIT / maxf(giant.windup_left, 0.1), 0.12)
			_busy = giant.windup_left + 0.7
	elif step > 0.3:
		_play("chuze", clampf(step * 60.0 / 260.0, 0.5, 1.6))
	elif giant.hp < _hp - giant.max_hp * 0.02 and _busy <= 0.0 and giant.awake:
		_now = ""
		_play("zasah", 0.8, 0.08)
		_busy = 0.7
	elif _busy <= 0.0:
		_play("klid", 0.75 if giant.awake else 0.35, 0.45)
	_winding = winding
	_hp = giant.hp
	player.advance(delta)
	# Spící obr sedí nízko shrbený, po probuzení se zvedne.
	var low := 0.0 if giant.awake else 1.0
	body.rotation.x = lerpf(body.rotation.x, -0.3 * low, 1.0 - exp(-2.5 * delta))
	body.position.y = lerpf(body.position.y, -0.8 * low, 1.0 - exp(-2.5 * delta))


## Pěsti dopadnou: zem praskne, vyletí láva, kamení a prach.
static func slam(parent: Node3D, at: Vector3, radius: float) -> void:
	var fire := Color(1.0, 0.25, 0.02)
	var n := Node3D.new()
	parent.add_child(n)
	n.position = at
	Vfx.cracked(n, Vector3(0, 0.05, 0), radius, fire, 2.2, 0.0, 0.75, 0.3)
	Vfx.cracked(n, Vector3(0, 0.055, 0), radius * 0.55, fire, 2.4, 0.0, 1.5, 0.35)
	Vfx.shock(n, Vector3(0, 0.12, 0), radius * 1.05, Color(1.0, 0.55, 0.2), 0.6, 2.6)
	for k in 3:
		var r := radius * (0.25 + 0.3 * k)
		Vfx.smoke(n, Vector3(0, 0.3, 0), {"ring": r, "ring_in": r * 0.8, "amount": 24 + 14 * k, "life": 1.7, "spread": 60.0, "speed": Vector2(1.5, 4.5), "out": 3.0, "size": Vector2(2.8, 5.6), "lit": Color(0.72, 0.62, 0.54), "dark": Color(0.22, 0.16, 0.15), "glow": Color(fire, 1.0) * 0.25, "color": Color(1, 1, 1, 0.36), "delay": 0.01 + 0.09 * k})
		Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.LUMP, {"ring": r, "ring_in": r * 0.6, "amount": 44 + 18 * k, "life": 1.2, "spread": 28.0, "speed": Vector2(5, 13), "gravity": Vector3(0, -20, 0), "size": Vector2(0.14, 0.6), "color": Color(0.6, 0.5, 0.45), "end": Color(0.4, 0.32, 0.3), "add": 0.0, "energy": 3.0, "spin": 480.0, "delay": 0.01 + 0.08 * k})
		Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.SPARK, {"ring": r, "ring_in": r * 0.4, "amount": 60, "life": 1.0, "spread": 40.0, "speed": Vector2(5, 14), "gravity": Vector3(0, -12, 0), "size": Vector2(0.14, 0.4), "color": Color(1.0, 0.66, 0.25), "end": Color(1.0, 0.14, 0.02), "energy": 7.0, "along": true, "stretch": 2.8, "delay": 0.01 + 0.08 * k})
	Vfx.light(n, Vector3(0, 1.6, 0), fire, radius * 1.8, 16.0, 0.0, 0.9)
	n.create_tween().tween_interval(3.4).finished.connect(n.queue_free)
