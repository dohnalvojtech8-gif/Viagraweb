class_name Fx
extends Node3D
## Viditelné efekty. Na průběh zápasu nemají vliv, bez obrazu se přeskočí.

const RED := Models.RED_GLOW
const BLUE := Models.BLUE_GLOW
const VIOLET := Color(0.62, 0.3, 1.0)

var game: Game
var _marker: Shader = load("res://shaders/marker.gdshader")
var _plane := PlaneMesh.new()


## Každý efekt jednou předem vykreslí za nabídkou, aby se napoprvé v boji nezasekl.
func warm_up(at: Vector2) -> void:
	var c := game.heroes[0]
	for n: Node3D in [eclipse(at), blue_field(at), red_bolt(Vector2.RIGHT, at), orb(c)]:
		get_tree().create_timer(1.5).timeout.connect(n.queue_free)
	eclipse_burst(at)
	mark_burst(c)
	red_impact(c)
	shadow_burst(at)
	level_up(c)


func marker(mode: int, color: Color, energy := 1.0) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = _marker
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("energy", energy)
	var i := MeshInstance3D.new()
	_plane.size = Vector2(2, 2)
	i.mesh = _plane
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.position.y = 0.05
	return i


## Efekt v mlze nebo daleko od kamery nemá smysl ukazovat.
func shown(at: Vector2) -> bool:
	if game.headless:
		return false
	if game.player == null:
		return true
	var eye := get_viewport().get_camera_3d()
	if eye and Arena.to_logic(eye.global_position).distance_to(at) > 3600.0:
		return false
	return game.can_see_place(game.player.team, at)


func _hold(n: Node3D, at: Vector3) -> Node3D:
	n.position = at
	add_child(n)
	return n


func wave(at: Vector2, radius: float, color: Color, time := 0.45, energy := 2.0) -> void:
	if not shown(at):
		return
	var w := marker(3, color, energy)
	_hold(w, Arena.to_world(at, 0.07))
	w.scale = Vector3.ONE * radius * 0.01
	var t := create_tween()
	t.tween_method(func(v: float) -> void: w.material_override.set_shader_parameter("progress", v), 0.05, 1.0, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(w.queue_free)


func burst(at: Vector3, color: Color, amount := 14, power := 4.0, size := 0.09, time := 0.45, glow := 3.0) -> void:
	if not shown(Arena.to_logic(at)):
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = time
	p.direction = Vector3.UP
	p.spread = 95.0
	p.initial_velocity_min = power * 0.4
	p.initial_velocity_max = power
	p.gravity = Vector3(0, -5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	p.scale_amount_curve = fade
	var mesh := Models.sphere(size)
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = Models.mat(color, 0.5, 0.0, glow)
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hold(p, at)
	p.emitting = true
	get_tree().create_timer(time + 0.3).timeout.connect(p.queue_free)


func flash(at: Vector3, color: Color, reach := 4.0, energy := 5.0, time := 0.25) -> void:
	if not shown(Arena.to_logic(at)):
		return
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	_hold(l, at)
	var t := create_tween()
	t.tween_property(l, "light_energy", 0.0, time)
	t.tween_callback(l.queue_free)


# --- Střely ---

func orb(caster: Unit) -> Node3D:
	var n := Node3D.new()
	var color: Color = Models.TEAM[caster.team]
	var size := 0.09
	if caster.kind == Unit.Kind.TOWER:
		size = 0.24
	elif caster.kind == Unit.Kind.HERO:
		size = 0.13
		color = RED.lerp(VIOLET, 0.35)
	elif caster is Minion and (caster as Minion).type == "siege":
		size = 0.18
	Models.add(n, Models.sphere(size), Models.mat(color, 0.4, 0.0, 4.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ohon za střelou
	if caster.kind != Unit.Kind.MINION:
		var tail := Models.mat(Color(color, 0.5), 0.3)
		tail.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tail.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		Models.add(n, Models.tube([Vector3(0, 0, -size), Vector3.ZERO, Vector3(0, 0, size * 11.0)], [0.0, size * 1.5, 0.0], 8), tail).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hold(n, Arena.to_world(caster.pos, caster.height * 0.6))
	return n


func spark(target: Unit, attacker: Unit) -> void:
	if game.headless or attacker == null or attacker.kind == Unit.Kind.MINION:
		return
	var at := target.visual_position() + Vector3(0, target.height * 0.5, 0)
	var color := RED.lerp(VIOLET, 0.35) if attacker.kind == Unit.Kind.HERO else Models.TEAM[attacker.team] as Color
	burst(at, color, 14, 5.5, 0.07, 0.35)
	flash(at, color, 3.0, 3.5, 0.15)
	if attacker.kind == Unit.Kind.TOWER:
		wave(target.pos, 170.0, color, 0.3, 2.0)


func red_bolt(direction: Vector2, at: Vector2) -> Node3D:
	var n := Node3D.new()
	n.rotation.y = atan2(-direction.x, -direction.y)
	var hot := Models.mat(Color(1.0, 0.45, 0.5), 0.3, 0.0, 6.0)
	var trail := Models.mat(Color(RED, 0.55), 0.3)
	trail.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Models.add(n, Models.tube([Vector3(0, 0, -0.5), Vector3(0, 0, -0.1), Vector3(0, 0, 0.9)], [0.01, 0.16, 0.0]), hot).cast_shadow = off
	Models.add(n, Models.tube([Vector3(0, 0, -0.6), Vector3(0, 0, 0.0), Vector3(0, 0, 3.0)], [0.05, 0.42, 0.0]), trail).cast_shadow = off
	var l := OmniLight3D.new()
	l.light_color = RED
	l.omni_range = 5.0
	l.light_energy = 4.0
	n.add_child(l)
	_hold(n, Arena.to_world(at, 1.1))
	return n


func red_impact(u: Unit) -> void:
	if game.headless:
		return
	var at := u.visual_position() + Vector3(0, u.height * 0.5, 0)
	burst(at, RED, 34, 9.0, 0.09, 0.5)
	burst(at, Color(1.0, 0.7, 0.6), 10, 12.0, 0.05, 0.3, 5.0)
	flash(at, RED, 6.0, 9.0)
	wave(u.pos, 150.0, RED, 0.3, 2.2)


func mark_burst(u: Unit) -> void:
	if game.headless:
		return
	var at := u.visual_position() + Vector3(0, u.height * 0.6, 0)
	burst(at, BLUE, 22, 7.0, 0.09, 0.5)
	burst(at, VIOLET, 12, 5.0, 0.12, 0.5)
	wave(u.pos, 180.0, VIOLET, 0.4, 2.5)


# --- Plochy ---

func blue_field(center: Vector2) -> Node3D:
	var a: Dictionary = Balance.ABILITIES["W"]
	var n := Node3D.new()
	var swirl := marker(2, BLUE, 1.5)
	swirl.scale = Vector3.ONE * a["radius"] * 0.01
	n.add_child(swirl)
	var stones: Array[MeshInstance3D] = []
	for i in 9:
		var ang := TAU * i / 9.0
		var rock := Models.add(n, Models.prism(0.02, 0.1 + 0.05 * (i % 3), 0.35, 5), Models.mat(BLUE, 0.4, 0.0, 1.6),
			Vector3(sin(ang), 0, cos(ang)) * (1.0 + 0.45 * (i % 3)) + Vector3(0, 1.6, 0), Vector3(PI, 0, 0))
		stones.append(rock)
	_hold(n, Arena.to_world(center))
	var t := create_tween()
	swirl.scale *= 0.3
	t.tween_property(swirl, "scale", Vector3.ONE * a["radius"] * 0.01, a["delay"]).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for rock in stones:
		t.parallel().tween_property(rock, "position:y", 0.15, a["delay"]).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		wave(center, a["radius"] * 1.15, BLUE, 0.45, 2.5)
		burst(Arena.to_world(center, 0.3), Color(0.5, 0.75, 1.0), 26, 6.5, 0.08, 0.5)
		flash(Arena.to_world(center, 1.0), BLUE, 6.0, 6.0, 0.3)
		if game.player and center.distance_to(game.player.pos) < 1300.0:
			game.impact.emit(0.06))
	return n


func eclipse(center: Vector2) -> Node3D:
	var a: Dictionary = Balance.ABILITIES["R"]
	var n := Node3D.new()
	var swirl := marker(2, VIOLET, 1.5)
	swirl.scale = Vector3.ONE * a["radius"] * 0.01
	n.add_child(swirl)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dark_sphere.gdshader")
	var ball := Models.add(n, Models.sphere(1.0), m, Vector3(0, 1.7, 0))
	ball.scale = Vector3.ONE * 0.1
	var ring := TorusMesh.new()
	ring.inner_radius = 1.32
	ring.outer_radius = 1.38
	var halo := Models.add(ball, ring, Models.mat(Color(0.9, 0.5, 1.0), 0.3, 0.0, 4.0), Vector3.ZERO, Vector3(0.7, 0, 0.3))
	var l := OmniLight3D.new()
	l.light_color = VIOLET
	l.omni_range = 8.0
	l.light_energy = 5.0
	l.position.y = 2.0
	n.add_child(l)
	_hold(n, Arena.to_world(center))
	var time: float = a["pull_time"]
	var t := ball.create_tween()
	t.tween_property(ball, "scale", Vector3.ONE * 1.15, time * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(halo, "rotation:y", 9.0, time)
	t.tween_property(ball, "scale", Vector3.ONE * 0.35, time * 0.2)
	return n


func eclipse_burst(center: Vector2) -> void:
	if game.headless:
		return
	var at := Arena.to_world(center, 1.4)
	burst(at, RED, 30, 10.0, 0.13, 0.6)
	burst(at, BLUE, 30, 10.0, 0.13, 0.6)
	flash(at, VIOLET, 12.0, 14.0, 0.45)
	var reach: float = Balance.ABILITIES["R"]["radius"]
	wave(center, reach * 1.25, VIOLET, 0.55, 3.0)
	wave(center, reach * 0.8, Color(1.0, 0.85, 1.0), 0.3, 3.0)
	burst(Arena.to_world(center, 0.4), Color(0.25, 0.22, 0.32), 26, 9.0, 0.2, 0.8, 0.05)
	if game.player and center.distance_to(game.player.pos) < 1300.0:
		game.impact.emit(0.32)


# --- Ostatní ---

func shadow_burst(at: Vector2) -> void:
	burst(Arena.to_world(at, 0.8), Color(0.1, 0.03, 0.2), 26, 3.5, 0.2, 0.6, 0.5)
	wave(at, 160.0, VIOLET, 0.4, 1.4)


## Stín, který za sebou nechá Pohlcení.
func shadow_trail(at: Vector2) -> void:
	burst(Arena.to_world(at, 0.7), Color(0.16, 0.05, 0.32), 12, 1.6, 0.26, 0.55, 0.8)


func level_up(h: Hero) -> void:
	wave(h.pos, 220.0, Color(1.0, 0.72, 0.3, 0.7), 0.7, 1.2)
	burst(Arena.to_world(h.pos, 0.4), Color(1.0, 0.8, 0.35), 18, 6.0, 0.06, 0.8)


func hero_death(h: Hero) -> void:
	shadow_burst(h.pos)
	wave(h.pos, 300.0, Models.TEAM[h.team], 0.8)


func order_ping(at: Vector2, attack: bool) -> void:
	wave(at, 65.0, Color(1.0, 0.3, 0.25) if attack else Color(0.4, 0.95, 0.75), 0.35, 1.4)


func minion_death(u: Unit) -> void:
	burst(u.visual_position() + Vector3(0, u.height * 0.5, 0), Models.TEAM[u.team], 10, 3.5, 0.08, 0.45)
	# Poslední rána minionem mrští.
	var t := u.create_tween()
	var away := Vector3(u.hit_dir.x, 0, u.hit_dir.y) * 1.3
	t.tween_property(u.model, "position", away * 0.55 + Vector3(0, 0.75, 0), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(u.model, "rotation:x", 1.2, 0.3)
	t.tween_property(u.model, "position", away, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(u.model, "scale", Vector3(1.25, 0.05, 1.25), 0.14).set_ease(Tween.EASE_IN)
	t.tween_interval(0.4)
	t.tween_callback(u.queue_free)


func collapse(u: Unit) -> void:
	if game.headless:
		return
	var at := u.visual_position()
	burst(at + Vector3(0, 2.5, 0), Models.TEAM[u.team], 50, 11.0, 0.18, 1.1)
	burst(at + Vector3(0, 1.0, 0), Color(0.3, 0.3, 0.36), 50, 8.0, 0.28, 1.2, 0.05)
	flash(at + Vector3(0, 3, 0), Models.TEAM[u.team], 16.0, 14.0, 0.7)
	wave(u.pos, 620.0, Models.TEAM[u.team], 0.9, 2.5)
	var t := u.create_tween()
	t.tween_property(u.model, "position:y", -4.6 if u.kind == Unit.Kind.TOWER else -3.6, 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(u.model, "rotation:z", 0.16, 1.1)


## Úder Lekrona do země.
func slam(at: Vector2, radius: float) -> void:
	wave(at, radius, Color(1.0, 0.5, 0.15), 0.5, 3.0)
	burst(Arena.to_world(at, 0.3), Color(1.0, 0.45, 0.1), 40, 9.0, 0.16, 0.8)
	burst(Arena.to_world(at, 0.3), Color(0.25, 0.2, 0.2), 30, 7.0, 0.28, 0.9, 0.05)
	if not game.headless and game.player and at.distance_to(game.player.pos) < 1500.0:
		game.impact.emit(0.3)
