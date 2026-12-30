class_name KostraPose
extends HeroPose
## Postava se skutečnou kostrou (assets/postavy/*.glb). Pohyby jsou v souboru, plášť vlaje podle rychlosti.

## Jak hrdina bojuje. Podle toho se vybírá pohyb pro schopnosti a chvíle, kdy úder dopadne.
const STYLES := {
	"bastin": "melee", "gromar": "melee", "brenna": "melee", "kiril": "melee", "taron": "melee", "murgan": "melee", "dexa": "melee", "rosnar": "melee",
	"vandal": "shot", "saimon": "shot", "liora": "shot"}
const REACH := {"melee": [0.42, 0.52], "cast": [0.42, 0.52], "shot": [0.4, 0.4]}   ## díl délky pohybu

const LAYER := 2                                 ## vrstva s vlastním světlem

static var _look: Shader

var player: AnimationPlayer
var skeleton: Skeleton3D
var material: ShaderMaterial
var size := 1.0
var _cape: Array[int] = []
var _live := {}               ## kosti zbraní, které se schovávají nebo točí
var _now := ""
var _feet: Array[int] = []      ## kosti chodidel a jestli právě stojí, podle nich zní kroky
var _toe := [0.0, 0.0]
var _ahead := [false, false]
var _busy := 0.0
var _was_winding := false
var _was_casting := false
var _speed := 0.0
var _turn := 0.0
var _last_facing := 0.0
var _flash := 0.0
var _hp := 0.0


static func dress(h: Hero) -> void:
	var root := Node3D.new()
	root.name = "Model"
	root.rotation.y = atan2(-h.facing.x, -h.facing.y)
	h.add_child(root)
	h.model = root
	var b := Models.pivot(root, "Body")
	var figure: Node3D = load(model_path(h.hero_id)).instantiate()
	figure.name = "Figure"
	figure.rotation.y = PI
	figure.scale = Vector3.ONE * (1.22 if h.hero_id == "bastin" else 1.18)
	b.add_child(figure)
	if h.hero_id == "dark-horn":
		_shadow_form(h)
	h.pose = KostraPose.new(h, STYLES.get(h.hero_id, "cast"))
	if h.hero_id == "nymera":
		# Dočasný vzhled: přebarvená postava a drak z jednoduchých tvarů.
		(h.pose as KostraPose).material.set_shader_parameter("tint", Vector3(0.45, 0.6, 0.85))
		var dragon := DragonForm.new()
		dragon.name = "Dragon"
		dragon.visible = false
		b.add_child(dragon)


## Nymera zatím používá postavu Naely.
static func model_path(id: String) -> String:
	return "res://assets/postavy/%s.glb" % ("naela" if id == "nymera" else id)


## Podoba Dark Horna při Pohlcení.
static func _shadow_form(h: Hero) -> void:
	var shade := Models.mat(Color(0.025, 0.012, 0.045, 0.82), 1.0)
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var form := Node3D.new()
	form.name = "ShadowForm"
	form.visible = false
	h.add_child(form)
	for i in 5:
		var a := TAU * i / 5.0
		var o := Vector3(sin(a), 0, cos(a))
		var o2 := Vector3(sin(a + 1.0), 0, cos(a + 1.0))
		Models.add(form, Models.tube([o * 0.1 + Vector3(0, 0.3, 0), o * 0.45 + Vector3(0, 0.6, 0), o2 * 0.8 + Vector3(0, 0.45, 0), o2 * 1.1 + Vector3(0, 0.2, 0)],
			[0.24, 0.2, 0.1, 0.0]), shade)
	Models.add(form, Models.sphere(0.3), Models.mat(Color(0.35, 0.15, 0.7), 0.4, 0.0, 1.6), Vector3(0, 0.55, 0))


func _init(h: Hero, s := "") -> void:
	super(h, s)
	var figure := body.get_node("Figure")
	player = figure.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = figure.find_children("*", "Skeleton3D", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for loop: String in ["klid", "beh", "navrat"]:
		player.get_animation(loop).loop_mode = Animation.LOOP_LINEAR
	if _look == null:
		_look = load("res://shaders/postava.gdshader")
	material = ShaderMaterial.new()
	material.shader = _look
	material.set_shader_parameter("team", Models.TEAM[h.team])
	for m: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		var own := m.mesh.surface_get_material(0) as BaseMaterial3D
		if own == null or own.albedo_texture == null:       # postava převedená z obrázku má vlastní textury
			m.material_override = material
		m.layers = 1 | LAYER
		m.custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 4, 4))
	for bone: String in ["kladivo", "cepel", "cepel_l", "sip", "perly"]:
		_live[bone] = skeleton.find_bone(bone)
	for i in 4:
		_cape.append(skeleton.find_bone("plast_%d" % i))
	for side: String in ["l", "r"]:
		_feet.append(skeleton.find_bone("ball_" + side))
	_play("klid", 1.0, 0.0)


## Krok zazní, když se chodidlo přestane natahovat dopředu a došlápne.
func _steps(running: bool) -> void:
	for i in 2:
		if _feet[i] < 0:
			return
		var toe := skeleton.get_bone_global_pose(_feet[i]).origin.z
		if toe > _toe[i] + 0.012:
			_ahead[i] = true
		elif toe < _toe[i] and _ahead[i]:
			_ahead[i] = false
			if running and hero.dash_left <= 0.0:
				hero.game.fx.sound.one_of(Zvuk.STEPS[hero.hero_id], hero.visual_position(), -13.0)
		_toe[i] = toe


func _play(clip: String, speed := 1.0, blend := 0.14) -> void:
	if _now == clip and player.is_playing():
		player.speed_scale = speed
		return
	_now = clip
	player.play(clip, blend)
	player.speed_scale = speed


func animate(delta: float) -> void:
	_time += delta
	_effects(delta)
	if body.has_node("Dragon"):
		var dragon: DragonForm = body.get_node("Dragon")
		dragon.visible = hero.kit.is_beast()
		body.get_node("Figure").visible = not dragon.visible
		dragon.animate(_time, _speed)
	if hero.has_node("ShadowForm"):
		var form: Node3D = hero.get_node("ShadowForm")
		form.visible = hero.untargetable
		form.rotation.y += delta * 14.0
	if not hero.model.visible and hero.alive:
		return
	_busy = maxf(0.0, _busy - delta)
	var step := hero.pos.distance_to(hero.prev_pos)
	var moving := hero.alive and step > 0.7 and hero.air_left <= 0.0
	_speed = lerpf(_speed, 1.0 if moving else 0.0, 1.0 - exp(-7.0 * delta))
	var winding := hero.windup_left > 0.0
	var casting := hero.cast_left > 0.0
	if not hero.alive:
		_play("smrt", 1.3, 0.1)
	elif hero.air_left > 0.0 or hero.stun_left > 0.0:
		_play("zasah", 0.6)
	elif hero.boost("storm") > 0.0:
		_play("velke", 1.6, 0.08)
		if not player.is_playing():
			_now = ""
	elif casting:
		if not _was_casting:
			_now = ""
			_play("velke" if hero.cast_slot == "R" and player.has_animation("velke") else ("uder2" if style == "melee" and hero.cast_slot == "Q" else "kouzlo"), 1.5, 0.08)
		_busy = 0.25
	elif winding:
		if not _was_winding:
			_swing = 1 - _swing
			var clip := "uder1" if _swing == 0 else "uder2"
			var hit: float = player.get_animation(clip).length * REACH[style][_swing]
			_now = ""
			_play(clip, clampf(hit / maxf(hero.windup_left, 0.05), 0.8, 4.0), 0.08)
		_busy = 0.3
	elif hero.recall_left > 0.0:
		_play("navrat")
	elif hero.hp < _hp - hero.max_hp * 0.035 and not moving and _busy <= 0.1:
		_now = ""
		_play("zasah", 1.0, 0.05)                  # trhne sebou po silnější ráně
		_busy = 0.8
	elif _busy <= 0.0 or moving:
		if moving:
			_play("beh", clampf(hero.speed() / 335.0, 0.6, 1.8) * (1.6 if hero.dash_left > 0.0 else 1.0))
		else:
			_play("klid", 1.0, 0.22)
	_was_winding = winding
	_was_casting = casting
	player.advance(delta)
	if Zvuk.STEPS.has(hero.hero_id):
		_steps(moving)
	# Tělo se naklání do zatáčky a dopředu při běhu.
	var facing: float = hero.model.rotation.y
	_turn = lerpf(_turn, clampf(wrapf(facing - _last_facing, -PI, PI) / maxf(delta, 0.001), -7.0, 7.0), 1.0 - exp(-8.0 * delta))
	_last_facing = facing
	body.rotation.z = _turn * 0.03
	body.rotation.y = fmod(_time * 14.0, TAU) if hero.boost("storm") > 0.0 else 0.0
	body.rotation.x = -0.07 * _speed - (0.3 if hero.dash_left > 0.0 else 0.0)
	body.position.y = -1.2 * maxf(0.0, _death - 0.7)
	for i in _cape.size():
		if _cape[i] < 0:
			continue
		var wave := sin(_time * (3.0 + 4.0 * _speed) - i * 0.9) * (0.05 + 0.07 * _speed)
		var lift := (0.06 + 0.26 * _speed) / (1.0 + i * 0.35)
		skeleton.set_bone_pose_rotation(_cape[i], Quaternion.from_euler(Vector3(lift + wave, 0, sin(_time * 1.7 - i) * 0.03 + _turn * 0.02)))
	_weapons()
	# Krátké zesvětlení po zásahu.
	if hero.hp < _hp - 1.0:
		_flash = 1.0
	_hp = hero.hp
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	material.set_shader_parameter("flash", _flash * 0.22)


## Zbraně, které se mění za hry.
func _weapons() -> void:
	if _live["kladivo"] >= 0:
		# Brenna: kladivo, nebo dvě čepele. Rozžhavené jsou větší.
		var hammer := hero.kit.state & 1 == 1
		var big := 1.55 if hero.kit.state & 2 else 1.0
		for bone: String in ["kladivo", "cepel", "cepel_l"]:
			skeleton.set_bone_pose_scale(_live[bone], Vector3.ONE * (big if hammer == (bone == "kladivo") else 0.001))
	if _live["sip"] >= 0:
		# Po výstřelu je tětiva chvíli prázdná.
		skeleton.set_bone_pose_scale(_live["sip"], Vector3.ONE * (0.001 if _busy > 0.0 and hero.windup_left <= 0.0 and hero.cast_left <= 0.0 else 1.0))
	if _live["perly"] >= 0:
		skeleton.set_bone_pose_rotation(_live["perly"], Quaternion(Vector3.UP, _time * 1.6))
