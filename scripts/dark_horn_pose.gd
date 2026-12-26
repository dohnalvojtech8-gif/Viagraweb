class_name DarkHornPose
extends HeroPose
## Dark Horn se vznáší, ruce drží magii a stíny za ním vlají.

var _lean := 0.0
var _side := 0.0
var _recoil := 0.0


func kick() -> void:
	_recoil = 0.55


func animate(delta: float) -> void:
	_time += delta
	_effects(delta)
	var shadow: Node3D = hero.get_node("ShadowForm")
	shadow.visible = hero.untargetable
	if shadow.visible:
		shadow.rotation.y += delta * 14.0
	if hero.cast_left > 0.0:
		_recoil = 1.0
	var moving := hero.alive and hero.pos.distance_squared_to(hero.prev_pos) > 0.5
	_lean = lerpf(_lean, 1.0 if moving else 0.0, 1.0 - exp(-9.0 * delta))
	# Náklon do strany při změně směru, kopnutí po výstřelu.
	var step := hero.pos - hero.prev_pos
	var across := hero.facing.cross(step.normalized()) if moving else 0.0
	var turn := wrapf(atan2(-hero.facing.x, -hero.facing.y) - hero.model.rotation.y, -PI, PI)
	_side = lerpf(_side, clampf(turn * 0.7 + across * 0.3, -0.5, 0.5), 1.0 - exp(-12.0 * delta))
	_recoil = move_toward(_recoil, 0.0, delta * 3.6)
	var kick := _recoil * _recoil
	body.position.z = kick * 0.3
	body.position.y = 0.32 + sin(_time * 2.1) * 0.07 - _death * 1.6
	body.rotation.x = -0.34 * _lean - _death * 0.9 + kick * 0.3
	body.rotation.z = sin(_time * 1.3) * 0.025 + _side
	# Pravá ruka vrhá červenou, levá modrou, R spojí obě.
	var right := 0.0
	var left := 0.0
	if hero.windup_left > 0.0:
		right = 1.0
	match hero.cast_slot:
		"Q": right = 1.0
		"W": left = 1.0
		"R":
			right = 1.0
			left = 1.0
	# Trup se natočí za rukou, která sesílá.
	body.rotation.y = lerpf(body.rotation.y, (right - left) * 0.55 - kick * 0.4 * (1.0 if right >= left else -1.0), 1.0 - exp(-18.0 * delta))
	var k := 1.0 - exp(-26.0 * delta)
	var arm_r: Node3D = body.get_node("ArmR")
	var arm_l: Node3D = body.get_node("ArmL")
	arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.45 + right * 1.5 + kick * 0.9 - _lean * 0.8, k)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.45 + left * 1.5 - _lean * 0.8, k)
	arm_r.get_node("Glow").scale = Vector3.ONE * (1.0 + right * 1.5 + sin(_time * 9.0) * 0.08)
	arm_l.get_node("Glow").scale = Vector3.ONE * (1.0 + left * 1.5 + cos(_time * 8.0) * 0.08)
	var i := 0
	for wisp: Node3D in body.get_node("Wisps").get_children():
		wisp.rotation.x = sin(_time * 2.6 + i * 1.7) * 0.16 + _lean * 0.55
		wisp.rotation.z = cos(_time * 2.1 + i * 2.3) * 0.16
		i += 1
