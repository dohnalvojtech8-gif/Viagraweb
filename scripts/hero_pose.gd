class_name HeroPose
extends RefCounted
## Pohyb postavy: chůze, nápřah, úder, sesílání, dopad a neviditelnost. Jen vzhled, bez vlivu na pravidla.

static var _shield_look: ShaderMaterial

var hero: Hero
var body: Node3D
var style := ""
var _time := 0.0
var _step := 0.0
var _run := 0.0
var _death := 0.0
var _kick := 0.0
var _swing := 0                ## kterou rukou je na řadě
var _bubble: MeshInstance3D
var _wrap: MeshInstance3D
var _stars: Node3D
var _ghost := false
var _arms := {}


func _init(h: Hero, s := "") -> void:
	hero = h
	style = s
	body = h.model.get_node("Body")
	for side: String in ["ArmL", "ArmR", "LegL", "LegR", "BackL", "BackR", "Spin", "Gun"]:
		if body.has_node(side):
			_arms[side] = body.get_node(side)
	_bubble = Models.add(h, Models.sphere(1.0), _shell(), Vector3(0, h.height * 0.5, 0))
	_bubble.scale = Vector3.ONE * h.height * 0.62
	_wrap = Models.add(h, Models.tube([Vector3(0, 0.05, 0), Vector3(0, 0.5, 0), Vector3(0, 1.2, 0), Vector3(0, 1.8, 0), Vector3(0, h.height, 0)], [0.3, 0.42, 0.5, 0.3, 0.12], 12), Models.mat(Color(0.78, 0.72, 0.55), 1.0))
	_stars = Models.pivot(h, "Stars", Vector3(0, h.height + 0.25, 0))
	for i in 4:
		var a := TAU * i / 4.0
		Models.add(_stars, Models.prism(0.0, 0.09, 0.18, 4), Models.mat(Color(1.0, 0.85, 0.35), 0.4, 0.0, 3.0), Vector3(sin(a), 0, cos(a)) * 0.42)
	for n: Node3D in [_bubble, _wrap, _stars]:
		n.visible = false
		for m: Node in [n] + n.get_children():
			if m is MeshInstance3D:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Bublina štítu svítí jen na okraji, aby hrdinu nezakryla.
static func _shell() -> ShaderMaterial:
	if _shield_look == null:
		_shield_look = ShaderMaterial.new()
		_shield_look.shader = Shader.new()
		_shield_look.shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	ALBEDO = vec3(0.55, 0.75, 1.0);
	ALPHA = edge * 0.6 + 0.02;
}"""
	return _shield_look


## Voláno ve chvíli, kdy útok vyletí.
func kick() -> void:
	_kick = 1.0
	_swing = 1 - _swing


func animate(delta: float) -> void:
	_time += delta
	_effects(delta)
	if not hero.model.visible:
		return
	_kick = move_toward(_kick, 0.0, delta * 3.8)
	var moving := hero.alive and hero.pos.distance_squared_to(hero.prev_pos) > 0.5 and hero.air_left <= 0.0
	_run = lerpf(_run, 1.0 if moving else 0.0, 1.0 - exp(-12.0 * delta))
	_step += delta * (11.0 if hero.dash_left <= 0.0 else 4.0) * hero.speed() / 335.0
	_move(delta)


func _effects(delta: float) -> void:
	_death = move_toward(_death, 0.0 if hero.alive else 1.0, delta * 1.6)
	_bubble.visible = hero.alive and hero.shields.any(func(s: Dictionary) -> bool: return s["amount"] > 1.0 and s["tag"] != "P")
	_wrap.visible = hero.alive and hero.mummy_left > 0.0
	_stars.visible = hero.alive and hero.stun_left > 0.0 and hero.air_left <= 0.0
	_stars.rotation.y += delta * 5.0
	hero.model.visible = _death < 1.0 and not hero.untargetable
	# Vlastní a spojenečtí neviditelní hrdinové jsou průsvitní, soupeři je nevidí vůbec.
	var hidden := hero.stealth_left > 0.0
	if hidden != _ghost:
		_ghost = hidden
		for m: MeshInstance3D in hero.model.find_children("*", "MeshInstance3D", true, false):
			m.transparency = 0.65 if hidden else 0.0


func _move(delta: float) -> void:
	var k := 1.0 - exp(-24.0 * delta)
	var wind := 0.0
	if hero.windup_left > 0.0:
		wind = 1.0 - hero.windup_left * (1.0 + hero.attack_rate()) / hero.attack_windup
	var casting := hero.cast_left > 0.0 or hero.recall_left > 0.0
	var walk := sin(_step) * _run
	var hit := sin(_kick * PI) if _kick > 0.0 else 0.0
	body.position.y = absf(cos(_step)) * 0.06 * _run + sin(_time * 2.0) * 0.012 - _death * 0.9
	body.rotation.x = lerpf(body.rotation.x, -0.16 * _run - 0.18 * hit + 0.12 * wind - _death * 1.35 - (0.35 if hero.dash_left > 0.0 else 0.0), k)
	body.rotation.z = walk * 0.03
	body.rotation.y = lerpf(body.rotation.y, (wind * 0.35 - hit * 0.4) * (1.0 if _swing == 0 or style == "melee" else -1.0) if style in ["melee", "dual", "fists", "claws", "shield"] else 0.0, k)
	if style == "deer":
		for pair: Array in [["LegL", 0.0], ["LegR", 2.6], ["BackL", 3.4], ["BackR", 0.7]]:
			(_arms[pair[0]] as Node3D).rotation.x = sin(_step * 1.25 + pair[1]) * 0.65 * _run
	else:
		(_arms["LegL"] as Node3D).rotation.x = walk * 0.75
		(_arms["LegR"] as Node3D).rotation.x = -walk * 0.75
	if style == "naela" or _arms.has("Spin"):
		(_arms["Spin"] as Node3D).rotation.y += delta * (2.0 + 5.0 * _kick)
	# Klidová poloha rukou, pak nápřah a úder podle zbraně.
	var right := 0.55 - walk * 0.35
	var left := 0.55 + walk * 0.35
	match style:
		"melee":
			right = 0.7 + wind * 1.9 - hit * 1.2
			left = 0.9 + wind * 1.2 - hit * 0.8
		"dual", "claws", "fists":
			var a := 0.75 + wind * 1.7 - hit * 1.1
			if _swing == 0:
				right = a
			else:
				left = a
		"shield":
			right = 0.6 + wind * 1.9 - hit * 1.1
			left = 1.0
		"cast", "deer":
			right = 0.8 + wind * 1.1 + hit * 0.5
			left = 0.75
		"staff":
			right = 0.8 + wind * 1.0 + hit * 0.5
			left = 0.35
		"cannon":
			right = 0.75
			left = 0.95
			(_arms["Gun"] as Node3D).position.z = -0.35 + _kick * _kick * 0.32
			(_arms["Gun"] as Node3D).rotation.x = _kick * _kick * 0.25
		"guns":
			var aim := 1.0 if hero.windup_left > 0.0 or _kick > 0.0 or hero.boost("storm") > 0.0 else 0.0
			right = lerpf(0.6 - walk * 0.3, 1.55 + _kick * _kick * 0.5, aim)
			left = lerpf(0.6 + walk * 0.3, 1.55 + (_kick * _kick * 0.5 if _swing else 0.0), aim)
		"bow":
			left = 1.55 if hero.windup_left > 0.0 or _kick > 0.2 else 0.75
			right = 1.5 if hero.windup_left > 0.0 else 0.6 - walk * 0.3
			var arrow: Node3D = _arms["ArmL"].get_node("Hand/Arrow")
			arrow.visible = hero.windup_left > 0.0
			arrow.position.z = wind * 0.2
	if casting:
		right = 2.1 + sin(_time * 10.0) * 0.08
		left = 2.1 if hero.recall_left > 0.0 or hero.cast_slot == "R" else left
	if hero.air_left > 0.0 or hero.fear_left > 0.0:
		right = 2.7 + sin(_time * 14.0) * 0.3
		left = 2.7 - sin(_time * 14.0) * 0.3
	(_arms["ArmR"] as Node3D).rotation.x = lerpf((_arms["ArmR"] as Node3D).rotation.x, right, k)
	(_arms["ArmL"] as Node3D).rotation.x = lerpf((_arms["ArmL"] as Node3D).rotation.x, left, k)
	(_arms["ArmR"] as Node3D).rotation.z = 0.12
	(_arms["ArmL"] as Node3D).rotation.z = -0.12
	if hero.boost("storm") > 0.0:
		body.rotation.y += _time * 14.0
	_weapon(wind, hit)


## Paže se zvedají, zbraň ale zůstává namířená dopředu.
func _weapon(wind: float, hit: float) -> void:
	# V klidu míří mírně dolů, při nápřahu se zvedne a při úderu švihne k zemi.
	var tilt := -0.3 + wind * 2.0 - hit * 0.5
	for side: String in ["ArmR", "ArmL"]:
		var arm: Node3D = _arms[side]
		if not arm.has_node("Hand"):
			continue
		var hand: Node3D = arm.get_node("Hand")
		match style:
			"cast", "deer", "guns", "bow", "staff":
				hand.rotation.x = -arm.rotation.x
			"shield":
				hand.rotation.x = -arm.rotation.x + (0.0 if side == "ArmL" else tilt)
			"melee":
				hand.rotation.x = tilt - arm.rotation.x
			_:
				var active := _swing == (0 if side == "ArmR" else 1)
				hand.rotation.x = (tilt if active else -0.3) - arm.rotation.x
	if hero.hero_id != "brenna":
		return
	var hammer := hero.kit.state & 1 == 1
	var big := 1.55 if hero.kit.state & 2 else 1.0
	(_arms["ArmR"].get_node("Hand/Hammer") as Node3D).visible = hammer
	(_arms["ArmR"].get_node("Hand/Hammer") as Node3D).scale = Vector3.ONE * big
	for side: String in ["ArmR", "ArmL"]:
		var blade: Node3D = _arms[side].get_node("Hand/Blade")
		blade.visible = not hammer
		blade.scale = Vector3.ONE * big
