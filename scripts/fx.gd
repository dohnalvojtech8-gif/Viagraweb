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
	for kind: String in ["red_bolt", "blue_field", "eclipse", "spear", "geyser", "depth", "dusk", "sunfall", "quake", "stone_wall", "light_wall",
			"lava", "chain", "shell", "cannon", "bullet", "storm", "arrow", "seed", "trap", "rain", "curse", "pearl", "coin", "orb", "vine", "thorns", "stub", "flower", "seedling"]:
		var n := spell_node({"kind": kind, "color": VIOLET, "radius": 200.0, "time": 1.0, "team": 0}, {"at": at, "dir": Vector2.RIGHT, "life": 1.0}, c)
		get_tree().create_timer(1.5).timeout.connect(n.queue_free)
	eclipse_burst(at, 200.0)
	mark_burst(c)
	red_impact(c)
	shadow_burst(at)
	level_up(c)
	arc(at, Vector2.RIGHT, 200.0, 90.0, VIOLET)
	beam(at, at + Vector2(300, 0), VIOLET, 60.0)
	aura(c, 1.0, VIOLET)
	echo(c, at + Vector2(100, 0))
	heal(c, 1.0)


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
	elif caster is Hero:
		size = 0.13
		color = (caster as Hero).kit.color("P")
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
	if attacker == null or attacker.kind == Unit.Kind.MINION or not shown(target.pos):
		return
	var at := target.visual_position() + Vector3(0, target.height * 0.5, 0)
	var color := (attacker as Hero).kit.color("P") if attacker is Hero else Models.TEAM[attacker.team] as Color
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
	if not shown(u.pos):
		return
	var at := u.visual_position() + Vector3(0, u.height * 0.5, 0)
	burst(at, RED, 34, 9.0, 0.09, 0.5)
	burst(at, Color(1.0, 0.7, 0.6), 10, 12.0, 0.05, 0.3, 5.0)
	flash(at, RED, 6.0, 9.0)
	wave(u.pos, 150.0, RED, 0.3, 2.2)


func mark_burst(u: Unit) -> void:
	if not shown(u.pos):
		return
	var at := u.visual_position() + Vector3(0, u.height * 0.6, 0)
	burst(at, BLUE, 22, 7.0, 0.09, 0.5)
	burst(at, VIOLET, 12, 5.0, 0.12, 0.5)
	wave(u.pos, 180.0, VIOLET, 0.4, 2.5)


# --- Plochy ---

func blue_field(center: Vector2) -> Node3D:
	var a: Dictionary = HeroData.of("dark-horn")["W"]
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


func eclipse(center: Vector2, radius: float, time: float) -> Node3D:
	var n := Node3D.new()
	var swirl := marker(2, VIOLET, 1.5)
	swirl.scale = Vector3.ONE * radius * 0.01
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
	var t := ball.create_tween()
	t.tween_property(ball, "scale", Vector3.ONE * 1.15, time * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(halo, "rotation:y", 9.0, time)
	t.tween_property(ball, "scale", Vector3.ONE * 0.35, time * 0.2)
	return n


func eclipse_burst(center: Vector2, reach := 340.0) -> void:
	if not shown(center):
		return
	var at := Arena.to_world(center, 1.4)
	burst(at, RED, 30, 10.0, 0.13, 0.6)
	burst(at, BLUE, 30, 10.0, 0.13, 0.6)
	flash(at, VIOLET, 12.0, 14.0, 0.45)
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


# --- Schopnosti ---

func _glow(color: Color, alpha := 1.0, energy := 1.0) -> StandardMaterial3D:
	var m := Models.mat(Color(color * energy, alpha), 0.3)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _part(parent: Node3D, mesh: Mesh, m: Material, at := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var i := Models.add(parent, mesh, m, at, rot)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return i


func _light(parent: Node3D, color: Color, reach: float, energy: float, y := 0.5) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	l.position.y = y
	parent.add_child(l)


## Vzhled kouzla podle popisu. Stejně ho postaví hostitel i ostatní hráči.
func spell_node(look: Dictionary, motion: Dictionary, caster: Unit) -> Node3D:
	var at: Vector2 = motion["at"]
	var color: Color = look.get("color", VIOLET)
	var radius: float = look.get("radius", 100.0) * 0.01
	var kind: String = look["kind"]
	match kind:
		"orb": return orb(caster)
		"red_bolt": return red_bolt(motion["dir"], at)
		"blue_field": return blue_field(at)
		"eclipse": return eclipse(at, radius * 100.0, look["time"])
	var n := Node3D.new()
	if motion.has("dir"):
		var d: Vector2 = motion["dir"]
		n.rotation.y = atan2(-d.x, -d.y)
	var height := 1.1
	match kind:
		"vine":
			_vine(n, color, 1.0)
			_part(n, Models.tube([Vector3(0, 0, -0.75), Vector3(0, 0.05, -0.3), Vector3(0, 0, 0.1)], [0.0, 0.16, 0.12], 7), Models.mat(Color(0.05, 0.02, 0.08), 0.35))
			_light(n, color, 4.5, 3.5, 0.0)
			# Roste od ruky: ocas se natahuje stejně rychle, jak letí hrot.
			var stem: Node3D = n.get_node("Vine")
			stem.scale.z = 0.05
			stem.create_tween().tween_property(stem, "scale:z", motion["reach"] * 0.01, motion["reach"] / motion["speed"])
		"vine_bond", "root_bond":
			_vine(n, color, 1.0, kind == "root_bond")
		"thorns":
			height = 0.0
			_thorns(n, radius, color, motion.get("life", 3.0))
		"stub":
			height = 0.0
			for i in 7:
				var o := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * radius * sqrt((i + 0.5) / 7.0) * 0.9
				_part(n, Models.tube([o, o + Vector3(0.06, 0.2, 0), o + Vector3(0.18, 0.3, 0.08)], [0.07, 0.05, 0.0], 5), Models.mat(Color(0.24, 0.15, 0.09), 0.9))
				_part(n, Models.sphere(0.06), Models.mat(Color(1.0, 0.2, 0.3), 0.4, 0.0, 2.0), o + Vector3(0.18, 0.32, 0.08))
		"flower":
			height = 0.0
			_flower(n, color, motion.get("life", 2.0))
		"seedling":
			height = 0.0
			var ground := marker(0, color, 1.5)
			ground.scale = Vector3.ONE * radius
			ground.material_override.set_shader_parameter("fill", 0.12)
			n.add_child(ground)
			_part(n, Models.sphere(0.24, 0.8), Models.mat(Color(0.32, 0.18, 0.08), 0.7), Vector3(0, 0.16, 0))
			_part(n, Models.tube([Vector3(0, 0.3, 0), Vector3(0.05, 0.6, 0), Vector3(0, 0.85, 0.05)], [0.045, 0.035, 0.02], 6), Models.mat(Color(0.3, 0.6, 0.2), 0.7))
			for side: float in [-1.0, 1.0]:
				_part(n, Models.tube([Vector3(0, 0.75, 0), Vector3(0.17 * side, 0.95, 0), Vector3(0.4 * side, 0.92, 0)], [0.02, 0.1, 0.0], 6), Models.mat(Color(0.4, 0.85, 0.25), 0.6, 0.0, 0.5))
			_light(n, color, 4.0, 2.0, 0.8)
		"spear", "arrow", "shell", "bullet", "chain", "curse", "pearl", "cannon":
			_projectile(n, kind, color)
		"quake":
			height = 0.05
			for i in 7:
				_part(n, Models.prism(0.0, 0.16 + 0.04 * (i % 3), 0.7 + 0.25 * (i % 2), 5), Models.mat(color.darkened(0.45), 0.8, 0.0, 0.5),
					Vector3((i - 3) * 0.27, 0.2, absf(i - 3) * 0.16), Vector3(-0.35, 0, (3 - i) * 0.12))
			_part(n, Models.tube([Vector3(0, 0.25, -0.4), Vector3(0, 0.3, 0.3), Vector3(0, 0.1, 2.2)], [0.1, 0.9, 0.0]), _glow(color, 0.35))
			_light(n, color, 4.0, 3.0)
		"geyser", "sunfall", "moonfall", "rain":
			height = 0.0
			var ring := marker(0, color, 1.8)
			ring.scale = Vector3.ONE * radius
			ring.material_override.set_shader_parameter("fill", 0.18)
			n.add_child(ring)
			var grow := marker(0, color, 1.0)
			grow.material_override.set_shader_parameter("fill", 0.3)
			grow.scale = Vector3.ONE * 0.05
			n.add_child(grow)
			var wait: float = maxf(0.1, motion.get("life", 0.8))
			if kind == "rain":
				_rain(n, radius, color, wait)
			elif kind != "geyser":
				var ball := _part(n, Models.sphere(0.8), Models.mat(color, 0.4, 0.0, 4.0), Vector3(0, 13, -3))
				_light(ball, color, 12.0, 5.0, 0.0)
				ball.create_tween().tween_property(ball, "position", Vector3(0, 0.6, 0), wait).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			grow.create_tween().tween_property(grow, "scale", Vector3.ONE * radius, wait)
		"dusk", "storm", "depth", "lava":
			height = 0.0
			var swirl := marker(2, color, 1.4)
			swirl.scale = Vector3.ONE * radius
			n.add_child(swirl)
			_light(n, color, radius * 2.2, 3.0, 1.0)
			if kind == "depth":
				var dome := Models.sphere(radius)
				_part(n, dome, _glow(color, 0.16))
			elif kind == "lava":
				for i in 10:
					var o := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * radius * (0.25 + 0.07 * i)
					_part(n, Models.box(0.5, 0.05, 0.16), Models.mat(Color(1.0, 0.4, 0.08), 0.4, 0.0, 3.0), o + Vector3(0, 0.05, 0), Vector3(0, i * 1.3, 0))
			elif kind == "dusk":
				for i in 7:
					_part(n, Models.sphere(0.09), Models.mat(color.lerp(Color(0.5, 0.5, 1.0), i / 7.0), 0.4, 0.0, 4.0), Vector3(sin(i * 0.9), 0, cos(i * 0.9)) * radius * 0.7 + Vector3(0, 0.5 + 0.2 * (i % 3), 0))
		"stone_wall":
			height = 0.0
			var rock := Models.mat(Color(0.32, 0.27, 0.25), 0.95)
			var hot := Models.mat(Color(1.0, 0.4, 0.1), 0.4, 0.0, 2.5)
			for i in 7:
				var x := (i - 3) / 3.0 * radius
				var b := Models.add(n, Models.box(radius * 0.36, 2.0 + 0.4 * (i % 2), 0.85), rock, Vector3(x, -1.6, 0), Vector3(0.05, 0.1 * ((i % 3) - 1), 0))
				_part(b, Models.box(0.09, 1.2, 0.88), hot)
				b.create_tween().tween_property(b, "position:y", 0.95, 0.22 + 0.03 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"light_wall":
			height = 0.0
			var pane := _part(n, Models.box(radius * 2.0, 2.4, 0.06), _glow(color, 0.38), Vector3(0, 1.2, 0))
			for i in 5:
				_part(n, Models.box(0.07, 2.6, 0.1), Models.mat(color, 0.3, 0.0, 3.5), Vector3((i - 2) * radius * 0.5, 1.3, 0))
			_light(n, color, 6.0, 3.0, 1.2)
			pane.scale.y = 0.1
			pane.create_tween().tween_property(pane, "scale:y", 1.0, 0.18)
		"trap":
			height = 0.0
			for i in 6:
				var o := Vector3(sin(TAU * i / 6.0), 0, cos(TAU * i / 6.0))
				_part(n, Models.tube([o * 0.75, o * 0.6 + Vector3(0, 0.35, 0), o * 0.2 + Vector3(0, 0.28, 0)], [0.07, 0.05, 0.01], 6), Models.mat(Color(0.32, 0.25, 0.14), 0.9))
			_part(n, Models.sphere(0.12), Models.mat(color, 0.4, 0.0, 2.5), Vector3(0, 0.15, 0))
			n.set_meta("owner_only", caster.team)
		"seed":
			height = 0.0
			_part(n, Models.prism(0.02, 0.05, 1.0, 5), Models.mat(Color(0.35, 0.5, 0.2), 0.8), Vector3(0, 0.5, 0))
			_part(n, Models.sphere(0.2), Models.mat(color, 0.3, 0.0, 4.0), Vector3(0, 1.1, 0))
			_light(n, color, 7.0, 3.0, 1.1)
		"coin":
			height = 0.0
			var coin := _part(n, Models.prism(0.24, 0.24, 0.06, 18), Models.mat(Color(1.0, 0.78, 0.25), 0.25, 0.7, 1.0), Vector3(0, 0.55, 0), Vector3(PI / 2, 0, 0))
			coin.create_tween().set_loops().tween_property(coin, "rotation:y", TAU, 1.4).from(0.0)
			_light(n, Color(1.0, 0.75, 0.3), 2.2, 1.5)
			n.set_meta("owner_only", caster.team)
	_hold(n, Arena.to_world(at, height))
	return n


## Zkroucený úponek dlouhý jeden metr podél osy z, délku dostane měřítkem.
func _vine(n: Node3D, color: Color, size: float, wood := false) -> void:
	var stem := Models.pivot(n, "Vine")
	var skin := Models.mat(Color(0.2, 0.12, 0.07) if wood else Color(0.045, 0.02, 0.07), 0.5)
	for s in 3:
		var pts: Array[Vector3] = []
		var radii: Array[float] = []
		for i in 25:
			var t := i / 24.0
			var a := t * 13.0 + s * TAU / 3.0
			pts.append(Vector3(sin(a), cos(a), 0) * 0.13 * size * (0.55 + 0.45 * sin(t * PI)) + Vector3(0, 0, t))
			radii.append(0.075 * size)
		_part(stem, Models.tube(pts, radii, 6), skin)
	_part(stem, Models.tube([Vector3.ZERO, Vector3(0, 0, 0.5), Vector3(0, 0, 1)], [0.2 * size, 0.34 * size, 0.2 * size], 9), _glow(color, 0.3, 1.3))


## Natáhne pouto mezi dvě místa.
func stretch(n: Node3D, from: Vector3, to: Vector3) -> void:
	from.y += 1.1
	to.y += 1.1
	n.position = from
	if from.distance_to(to) > 0.05:
		n.basis = Basis.looking_at(from - to)
		n.scale = Vector3(1, 1, from.distance_to(to))


func _thorns(n: Node3D, radius: float, color: Color, time: float) -> void:
	var ground := marker(0, color, 1.6)
	ground.scale = Vector3.ONE * radius
	ground.material_override.set_shader_parameter("fill", 0.14)
	n.add_child(ground)
	var bark := Models.mat(Color(0.27, 0.15, 0.09), 0.85)
	var tip := Models.mat(Color(0.62, 0.38, 0.27), 0.5)
	for i in 26:
		var o := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * radius * sqrt((i + 1.0) / 26.0) * 0.95
		var tall := 0.9 + 0.8 * fposmod(i * 0.618, 1.0)
		var lean := Vector3(sin(i * 1.7), 0, cos(i * 1.7)) * 0.4
		var spike := Models.pivot(n, "T%d" % i, o + Vector3(0, -tall - 0.3, 0))
		_part(spike, Models.tube([Vector3(0, -0.2, 0), lean * 0.25 + Vector3(0, tall * 0.45, 0), lean + Vector3(0, tall, 0)], [0.17, 0.11, 0.0], 6), bark)
		_part(spike, Models.tube([lean * 0.62 + Vector3(0, tall * 0.7, 0), lean * 1.02 + Vector3(0, tall * 1.02, 0)], [0.075, 0.0], 6), tip)
		_part(spike, Models.tube([lean * 0.3 + Vector3(0, tall * 0.4, 0), lean * -0.5 + Vector3(0, tall * 0.62, 0)], [0.06, 0.0], 5), tip)
		var t := spike.create_tween()
		t.tween_property(spike, "position:y", 0.0, 0.16).set_delay(o.length() * 0.03).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		t.tween_interval(maxf(0.1, time - 0.5))
		t.tween_property(spike, "position:y", -tall - 0.3, 0.3)


## Obří květ s tlamou: vyrazí ze země, rozevře se a zase uvadne.
func _flower(n: Node3D, color: Color, time: float) -> void:
	var stem := Models.mat(Color(0.2, 0.26, 0.1), 0.8)
	var petal := Models.mat(Color(0.6, 0.03, 0.07), 0.55, 0.0, 0.25)
	var bloom := Models.pivot(n, "Bloom")
	for i in 3:
		var a := TAU * i / 3.0
		_part(bloom, Models.tube([Vector3(sin(a), -0.05, cos(a)) * 0.6, Vector3(sin(a + 1.2) * 0.16, 0.8, cos(a + 1.2) * 0.16), Vector3(0, 1.7, 0)], [0.17, 0.12, 0.09], 7), stem)
	for i in 7:
		var arm := Models.pivot(bloom, "Petal%d" % i, Vector3(0, 1.7, 0))
		arm.rotation = Vector3(-0.1, TAU * i / 7.0, 0)
		var leaf := _part(arm, Models.tube([Vector3(0, 0, 0), Vector3(0, 0.45, 0.35), Vector3(0, 0.75, 0.95), Vector3(0, 0.6, 1.5)], [0.12, 0.42, 0.36, 0.0], 8), petal)
		leaf.scale.y = 0.8
		arm.create_tween().tween_property(arm, "rotation:x", 0.45, 0.35).set_delay(0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var maw := ShaderMaterial.new()
	maw.shader = load("res://shaders/dark_sphere.gdshader")
	_part(bloom, Models.sphere(0.4), maw, Vector3(0, 2.0, 0))
	for i in 10:
		var o := Vector3(sin(TAU * i / 10.0), 0, cos(TAU * i / 10.0))
		_part(bloom, Models.tube([o * 0.42 + Vector3(0, 2.1, 0), o * 0.3 + Vector3(0, 2.55, 0)], [0.07, 0.0], 5), Models.mat(Color(0.9, 0.82, 0.65), 0.5))
	_light(n, color, 7.0, 4.0, 2.2)
	bloom.scale = Vector3.ONE * 0.05
	var t := bloom.create_tween()
	t.tween_property(bloom, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(maxf(0.1, time - 0.65))
	t.tween_property(bloom, "scale", Vector3.ONE * 0.05, 0.3)


## Květ vyšlehne úponkem po soupeři.
func lash(from: Vector2, u: Unit, color: Color) -> void:
	if shown(from) or shown(u.pos):
		var n := Node3D.new()
		_vine(n, color, 1.3)
		_hold(n, Arena.to_world(from, 0.0))
		var t := n.create_tween()
		t.tween_method(func(k: float) -> void:
			if is_instance_valid(u):
				var start := Arena.to_world(from, 1.0)
				stretch(n, start, start.lerp(u.visual_position(), k)), 0.02, 1.0, 0.12)
		t.tween_interval(0.35)
		t.tween_callback(n.queue_free)
	roots(u.pos, 110.0, color)


func bloom(at: Vector2, color: Color) -> void:
	wave(at, 220.0, color, 0.7, 2.2)
	burst(Arena.to_world(at, 0.5), color, 34, 5.0, 0.09, 0.9)


func _projectile(n: Node3D, kind: String, color: Color) -> void:
	var hot := Models.mat(color.lightened(0.35), 0.3, 0.0, 5.0)
	var tail := _glow(color, 0.5)
	match kind:
		"spear":
			_part(n, Models.tube([Vector3(0, 0, -1.3), Vector3(0, 0, -0.7), Vector3(0, 0, 0.9)], [0.0, 0.17, 0.04], 6), hot)
			_part(n, Models.tube([Vector3(0, 0, -1.0), Vector3(0, 0, 0), Vector3(0, 0, 2.6)], [0.1, 0.4, 0.0]), tail)
		"arrow":
			_part(n, Models.tube([Vector3(0, 0, -0.9), Vector3(0, 0, -0.6), Vector3(0, 0, 0.7)], [0.0, 0.08, 0.03], 5), hot)
			_part(n, Models.tube([Vector3(0, 0, -0.6), Vector3(0, 0, 0), Vector3(0, 0, 2.0)], [0.04, 0.2, 0.0], 6), tail)
		"bullet":
			_part(n, Models.sphere(0.13), hot)
			_part(n, Models.tube([Vector3(0, 0, -0.1), Vector3(0, 0, 0.2), Vector3(0, 0, 2.4)], [0.1, 0.18, 0.0], 6), tail)
		"shell", "cannon":
			var k := 2.6 if kind == "cannon" else 1.0
			var core := ShaderMaterial.new()
			core.shader = load("res://shaders/dark_sphere.gdshader")
			_part(n, Models.sphere(0.26 * k), core)
			_part(n, Models.tube([Vector3(0, 0, -0.4 * k), Vector3(0, 0, 0), Vector3(0, 0, 2.6 * k)], [0.1 * k, 0.42 * k, 0.0]), tail)
		"chain":
			for i in 9:
				var link := TorusMesh.new()
				link.inner_radius = 0.07
				link.outer_radius = 0.14
				link.rings = 10
				link.ring_segments = 6
				_part(n, link, Models.mat(Color(0.75, 0.6, 0.45), 0.4, 0.8, 0.4), Vector3(0, 0, i * 0.2), Vector3(0, 0, PI / 2 * (i % 2)))
			_part(n, Models.prism(0.0, 0.2, 0.5, 4), hot, Vector3(0, 0, -0.3), Vector3(-PI / 2, 0, 0))
		"curse":
			for i in 4:
				_part(n, Models.tube([Vector3(sin(i * 1.6) * 0.3, cos(i * 1.6) * 0.3, -0.3), Vector3(sin(i * 1.6 + 1.0) * 0.35, cos(i * 1.6 + 1.0) * 0.35, 0.5), Vector3(0, 0, 1.7)], [0.03, 0.08, 0.0], 5), Models.mat(Color(0.92, 0.88, 0.7), 0.9, 0.0, 0.7))
			_part(n, Models.sphere(0.2), hot)
		"pearl":
			var dark := Models.mat(Color(0.12, 0.05, 0.2), 0.08, 0.6)
			dark.rim_enabled = true
			_part(n, Models.sphere(0.24), dark)
			_part(n, Models.sphere(0.34), _glow(color, 0.3))
			_part(n, Models.tube([Vector3(0, 0, -0.1), Vector3(0, 0, 0.3), Vector3(0, 0, 2.0)], [0.1, 0.24, 0.0], 7), tail)
	_light(n, color, 6.0 if kind == "cannon" else 4.0, 3.5, 0.0)


func _rain(n: Node3D, radius: float, color: Color, time: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius * 0.75, 0.2, radius * 0.75)
	p.position.y = 8.0
	p.direction = Vector3.DOWN
	p.spread = 2.0
	p.initial_velocity_min = 15.0
	p.initial_velocity_max = 18.0
	var m := Models.prism(0.02, 0.05, 1.1, 4)
	m.material = Models.mat(color, 0.4, 0.0, 3.0)
	p.mesh = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(p)
	get_tree().create_timer(maxf(0.1, time - 0.4)).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.emitting = false)


func spell_end(node: Node3D, look: Dictionary, at: Vector2) -> void:
	if look["kind"] in ["stone_wall", "light_wall"]:
		var t := node.create_tween()
		t.tween_property(node, "position:y", -2.6, 0.3).set_ease(Tween.EASE_IN)
		t.tween_callback(node.queue_free)
		return
	if look["kind"] == "coin":
		burst(Arena.to_world(at, 0.5), Color(1.0, 0.8, 0.3), 8, 3.0, 0.05, 0.35)
	node.queue_free()


func impact(u: Unit, color: Color) -> void:
	var at := u.visual_position() + Vector3(0, u.height * 0.5, 0)
	burst(at, color, 22, 7.5, 0.08, 0.45)
	flash(at, color, 5.0, 6.0, 0.2)
	wave(u.pos, 140.0, color, 0.3, 2.0)


func ring(at: Vector2, radius: float, color: Color) -> void:
	wave(at, radius, color, 0.45, 2.4)
	burst(Arena.to_world(at, 0.5), color, 16, 4.5, 0.07, 0.5)


func blast(at: Vector2, radius: float, color: Color) -> void:
	wave(at, radius * 1.1, color, 0.45, 2.8)
	burst(Arena.to_world(at, 0.8), color, 34, 9.0, 0.12, 0.6)
	burst(Arena.to_world(at, 0.3), Color(0.25, 0.22, 0.28), 14, 7.0, 0.18, 0.7, 0.05)
	flash(Arena.to_world(at, 1.4), color, 9.0, 9.0, 0.35)
	_nudge(at, 0.14)


func _nudge(at: Vector2, amount: float) -> void:
	if game.player and at.distance_to(game.player.pos) < 1300.0:
		game.impact.emit(amount)


## Seknutí: rychle se rozevře srpek světla.
func arc(at: Vector2, dir: Vector2, reach: float, angle: float, color: Color) -> void:
	if not shown(at):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := reach * 0.01
	var steps := 18
	var half := deg_to_rad(angle * 0.5)
	for i in steps + 1:
		var a := lerpf(-half, half, float(i) / steps)
		var thin := sin(PI * i / steps)
		for k: float in [r * (1.0 - 0.45 * thin), r]:
			st.set_color(Color(1, 1, 1, thin))
			st.add_vertex(Vector3(sin(a) * k, 0, -cos(a) * k))
	for i in steps:
		var v := i * 2
		for j: int in [v, v + 1, v + 2, v + 2, v + 1, v + 3]:
			st.add_index(j)
	var m := _glow(color, 0.9, 2.2)
	m.vertex_color_use_as_albedo = true
	var n := Node3D.new()
	_part(n, st.commit(), m)
	n.rotation.y = atan2(-dir.x, -dir.y)
	_hold(n, Arena.to_world(at, 0.9))
	var t := n.create_tween()
	n.scale = Vector3.ONE * 0.55
	t.tween_property(n, "scale", Vector3.ONE, 0.1).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(n, "rotation:y", n.rotation.y - 0.35, 0.22)
	t.tween_property(m, "albedo_color:a", 0.0, 0.14)
	t.tween_callback(n.queue_free)
	flash(Arena.to_world(at + dir * reach * 0.5, 1.0), color, 4.0, 4.0, 0.15)


## Základní útok zblízka.
func swing(h: Hero, at: Vector2, color: Color) -> void:
	arc(h.pos, (at - h.pos).normalized(), minf(h.pos.distance_to(at) + 40.0, 330.0), 80.0, color)


func beam(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	if not shown(from) and not shown(to):
		return
	var length := from.distance_to(to) * 0.01
	var n := Node3D.new()
	var m := _glow(color, 0.85, 2.0)
	var core := _glow(Color.WHITE, 0.9, 1.6)
	var r := width * 0.01
	_part(n, Models.tube([Vector3(0, 0, 0), Vector3(0, 0, -length * 0.1), Vector3(0, 0, -length)], [0.02, r * 0.55, r * 0.55], 10), m)
	_part(n, Models.tube([Vector3(0, 0, 0), Vector3(0, 0, -length * 0.1), Vector3(0, 0, -length)], [0.01, r * 0.2, r * 0.2], 8), core)
	var d := to - from
	n.rotation.y = atan2(-d.x, -d.y)
	_hold(n, Arena.to_world(from, 1.2))
	var t := n.create_tween()
	t.tween_property(m, "albedo_color:a", 0.0, 0.35)
	t.parallel().tween_property(core, "albedo_color:a", 0.0, 0.25)
	t.tween_callback(n.queue_free)
	flash(Arena.to_world((from + to) * 0.5, 1.2), color, 8.0, 6.0, 0.3)


func tracer(from: Unit, to: Unit, color: Color) -> void:
	beam(from.pos, to.pos, color, 9.0)
	burst(to.visual_position() + Vector3(0, to.height * 0.5, 0), color, 6, 4.0, 0.06, 0.3)


## Stopa za hrdinou při skoku.
func trail(h: Unit, time: float, color: Color) -> void:
	for i in clampi(int(time / 0.05), 2, 14):
		get_tree().create_timer(i * 0.05).timeout.connect(func() -> void:
			if is_instance_valid(h):
				burst(h.visual_position() + Vector3(0, 0.7, 0), color, 7, 1.6, 0.14, 0.45, 1.6))


func geyser(at: Vector2, radius: float, color: Color) -> void:
	blast(at, radius, color)
	if not shown(at):
		return
	var n := Node3D.new()
	var m := _glow(color, 0.55)
	_part(n, Models.tube([Vector3.ZERO, Vector3(0, 1.5, 0), Vector3(0, 3.6, 0), Vector3(0, 4.6, 0)], [radius * 0.009, radius * 0.006, radius * 0.007, 0.0], 14), m)
	_hold(n, Arena.to_world(at))
	n.scale = Vector3(1, 0.1, 1)
	var t := n.create_tween()
	t.tween_property(n, "scale:y", 1.0, 0.14).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "albedo_color:a", 0.0, 0.5)
	t.tween_callback(n.queue_free)


## Záře kolem hrdiny po dobu účinku.
func aura(h: Unit, time: float, color: Color) -> void:
	if not shown(h.pos):
		return
	var n := Node3D.new()
	var m := marker(0, color, 2.0)
	m.scale = Vector3.ONE * (h.radius * 0.01 + 0.5)
	n.add_child(m)
	_part(n, Models.tube([Vector3(0, 0.05, 0), Vector3(0, 1.2, 0), Vector3(0, 2.4, 0)], [h.radius * 0.012 + 0.25, h.radius * 0.011 + 0.2, 0.1], 18), _glow(color, 0.16))
	_light(n, color, 4.0, 2.0, 1.0)
	h.add_child(n)
	n.create_tween().tween_interval(time).finished.connect(n.queue_free)


func heal(h: Unit, _amount: float) -> void:
	var green := Color(0.4, 1.0, 0.55)
	wave(h.pos, 130.0, green, 0.5, 1.8)
	burst(h.visual_position() + Vector3(0, 0.6, 0), green, 18, 4.0, 0.08, 0.8, 3.0)


func volcano(at: Vector2, radius: float) -> void:
	slam(at, radius)
	flash(Arena.to_world(at, 1.5), Color(1.0, 0.4, 0.1), 12.0, 12.0, 0.5)


func puddle(at: Vector2, color: Color) -> void:
	burst(Arena.to_world(at, 0.3), Color(0.06, 0.12, 0.16), 26, 3.0, 0.2, 0.7, 0.4)
	wave(at, 200.0, color, 0.6, 1.4)


## Odpočet nad označeným soupeřem.
func clock(u: Unit, time: float, color: Color) -> void:
	if not shown(u.pos):
		return
	var n := Node3D.new()
	var face := TorusMesh.new()
	face.inner_radius = 0.38
	face.outer_radius = 0.45
	_part(n, face, Models.mat(color, 0.3, 0.0, 3.5), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	var hand := Models.pivot(n, "Hand")
	_part(hand, Models.prism(0.0, 0.07, 0.42, 4), Models.mat(Color.WHITE, 0.3, 0.0, 2.5), Vector3(0, 0.2, 0))
	n.position.y = u.height + 1.0
	u.add_child(n)
	var t := n.create_tween()
	t.tween_property(hand, "rotation:z", -TAU, time)
	t.tween_callback(n.queue_free)


## Průsvitný dvojník sekne po cíli a zmizí.
func echo(h: Hero, at: Vector2) -> void:
	if not shown(at):
		return
	var dir := (at - h.pos).normalized()
	var from := at - dir.rotated(randf_range(-1.3, 1.3)) * 150.0
	var n := _shade(h, from, 0.35)
	n.rotation.y = atan2(from.x - at.x, from.y - at.y)
	n.create_tween().tween_property(n, "position", Arena.to_world(at - (at - from).normalized() * 60.0), 0.18)
	arc(from, (at - from).normalized(), 190.0, 100.0, Color(1.0, 0.85, 0.5))


## Obrys hrdiny zůstane stát na místě.
func ghost(h: Hero, at: Vector2, time: float) -> void:
	if shown(at):
		_shade(h, at, time)


func _shade(h: Hero, at: Vector2, time: float) -> Node3D:
	var n := Node3D.new()
	var m := _glow(Color(1.0, 0.8, 0.45), 0.4)
	_part(n, Models.tube([Vector3(0, 0.05, 0), Vector3(0, 0.8, 0), Vector3(0, 1.5, 0), Vector3(0, 1.75, 0)], [0.32, 0.24, 0.36, 0.1], 10), m)
	_part(n, Models.sphere(0.18), m, Vector3(0, 1.98, 0))
	_part(n, Models.box(0.06, 0.12, 1.3), m, Vector3(0.4, 1.3, -0.6), Vector3(0.3, 0, 0))
	n.rotation.y = atan2(-h.facing.x, -h.facing.y)
	_hold(n, Arena.to_world(at))
	var t := create_tween()
	t.tween_interval(time * 0.6)
	t.tween_property(m, "albedo_color:a", 0.0, time * 0.4)
	t.tween_callback(n.queue_free)
	return n


func dig(at: Vector2) -> void:
	burst(Arena.to_world(at, 0.2), Color(0.28, 0.2, 0.13), 40, 7.0, 0.2, 0.8, 0.05)
	wave(at, 170.0, Color(0.6, 0.45, 0.3), 0.4, 1.0)


func roots(at: Vector2, radius: float, color: Color) -> void:
	wave(at, radius, color, 0.6, 2.4)
	burst(Arena.to_world(at, 0.3), color, 30, 6.0, 0.1, 0.8)
	if not shown(at):
		return
	var n := Node3D.new()
	var bark := Models.mat(Color(0.26, 0.19, 0.12), 0.95)
	for i in 9:
		var a := TAU * i / 9.0
		var o := Vector3(sin(a), 0, cos(a)) * radius * 0.01 * (0.55 + 0.4 * (i % 2))
		_part(n, Models.tube([o + Vector3(0, -0.3, 0), o * 1.05 + Vector3(0, 0.8, 0), o * 0.85 + Vector3(0, 1.5, 0), o * 0.6 + Vector3(0, 1.7, 0)], [0.16, 0.12, 0.07, 0.01], 6), bark)
	_hold(n, Arena.to_world(at, -1.8))
	var t := n.create_tween()
	t.tween_property(n, "position:y", 0.0, 0.18).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.7)
	t.tween_property(n, "position:y", -2.2, 0.35)
	t.tween_callback(n.queue_free)


func sunburst(at: Vector2, radius: float, color: Color) -> void:
	blast(at, radius, color)
	if not shown(at):
		return
	var n := Node3D.new()
	var m := _glow(color, 0.7)
	for i in 10:
		var a := TAU * i / 10.0
		_part(n, Models.box(0.12, 0.05, radius * 0.01), m, Vector3(sin(a), 0, cos(a)) * radius * 0.005, Vector3(0, a, 0))
	_hold(n, Arena.to_world(at, 0.5))
	n.scale = Vector3.ONE * 0.2
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3.ONE, 0.2).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "albedo_color:a", 0.0, 0.35)
	t.tween_callback(n.queue_free)


## Příchod na místo oživení po návratu nebo smrti.
func arrive(at: Vector2) -> void:
	wave(at, 200.0, BLUE, 0.6, 1.8)
	burst(Arena.to_world(at, 0.6), Color(0.6, 0.85, 1.0), 24, 5.0, 0.08, 0.8)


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
