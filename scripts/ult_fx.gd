class_name UltFx
## Vzhled ultimátek a nových spellů na D a F. Stavební kusy jsou ve Vfx.

const STONE := Color(0.3, 0.27, 0.27)

static var _shapes := {}


static func _shape(name: String, build: Callable) -> Mesh:
	if not _shapes.has(name):
		_shapes[name] = build.call()
	return _shapes[name]


## Hodnotu shaderu plynule převede z jedné na druhou.
static func _glide(n: Node, m: ShaderMaterial, key: String, from: float, to: float, time: float, wait := 0.0) -> void:
	m.set_shader_parameter(key, from)
	n.create_tween().tween_property(m, "shader_parameter/" + key, to, time).set_delay(wait).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


static func _disk(n: Node3D, name: String, at: Vector3, radius: float, o := {}) -> MeshInstance3D:
	return Vfx._ground(n, at, radius, Vfx.shader(name, o))


## Kámen vyrvaný ze země, ve spárách může žhnout.
static func _stone(tint := Color(0.5, 0.46, 0.44), glow := Color(1.0, 0.35, 0.06), heat := 0.0) -> ShaderMaterial:
	return Vfx.shader("kamen", {"tint": tint, "glow": glow, "heat": heat})


static func _rock(kind: int) -> Mesh:
	return _shape("rock%d" % kind, func() -> Mesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 70 + kind
		return Flora.rock(rng, 0.9))


static var _wind_look: ShaderMaterial


static func _wind() -> ShaderMaterial:
	if _wind_look == null:
		_wind_look = ShaderMaterial.new()
		_wind_look.shader = load("res://shaders/tree.gdshader")
	return _wind_look


## Postaví kouzlo podle druhu. Vrátí false, když sem nepatří.
static func build(n: Node3D, look: Dictionary, motion: Dictionary, caster: Unit) -> bool:
	var color: Color = look.get("color", Color.WHITE)
	var radius: float = look.get("radius", 100.0) * 0.01
	var life: float = motion.get("life", 2.0)
	match look["kind"]:
		"hungry_eclipse": _eclipse(n, radius, color, life)
		"rift": _rift(n, motion, color, life)
		"scar": _scar_shot(n, color)
		"flood": _flood(n, radius, color, life)
		"sinkhole": _sinkhole(n, radius, color, life)
		"pit": _pit(n, radius, color)
		"replay": _replay(n, caster as Hero, color)
		"time_stop": _time_stop(n, radius, color, life)
		"tilt": _tilt(n, radius, color, life)
		"decoy":
			n.set_meta("owner_only", caster.team)
			_double(n, caster as Hero, color, "beh")
		_: return false
	return true


## Jak kouzlo zmizí. Vrátí false, když má zmizet hned.
static func close(n: Node3D, look: Dictionary) -> bool:
	var time := 0.5
	var key := "fade"
	match look["kind"]:
		"flood": time = 0.9
		"tilt", "time_stop": time = 0.3
		"replay", "decoy": time = 0.4
		"rift":
			key = "open"
			time = 0.35
		"pit":
			key = "open"
			time = 1.2
		_: return false
	for p: GPUParticles3D in n.find_children("*", "GPUParticles3D", true, false):
		p.emitting = false
	var t := n.create_tween().set_parallel()
	for i: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var m := i.material_override as ShaderMaterial
		if m and m.get_shader_parameter(key) != null:
			t.tween_property(m, "shader_parameter/" + key, 0.0, time)
		elif look["kind"] == "pit":
			t.tween_property(i, "scale", i.scale * 0.02, time)
		else:
			t.tween_property(i, "transparency", 1.0, time)
	for l: OmniLight3D in n.find_children("*", "OmniLight3D", true, false):
		t.tween_property(l, "light_energy", 0.0, time)
	t.chain().tween_callback(n.queue_free)
	return true


# ---------- Dark Horn: Hladové zatmění ----------

static func _eclipse(n: Node3D, radius: float, color: Color, life: float) -> void:
	var up := Node3D.new()
	up.position.y = 2.1
	n.add_child(up)
	var core := ShaderMaterial.new()
	core.shader = load("res://shaders/dark_sphere.gdshader")
	core.set_shader_parameter("rim", color)
	core.set_shader_parameter("energy", 4.0)
	var ball := Vfx.mesh(up, Models.sphere(1.0), core, Vector3.ZERO, false)
	ball.scale = Vector3.ONE * 0.1
	var hot := Color(1.0, 0.45, 0.35)
	var ring := _disk(up, "kotouc", Vector3.ZERO, 2.9, {"color": color, "hot": hot, "inner": 0.32, "spin": 2.2, "energy": 2.6, "dark": 0.75, "fade": 1.0})
	ring.rotation = Vector3(0.38, 0, 0.2)
	ring.scale = Vector3.ONE * 0.3
	var t := up.create_tween().set_parallel()
	t.tween_property(ball, "scale", Vector3.ONE * 0.85, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_property(ring, "scale", Vector3.ONE * 2.5, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.chain().tween_property(ball, "scale", Vector3.ONE * 1.3, maxf(0.1, life - 0.75))
	t.tween_property(ring, "scale", Vector3.ONE * 3.3, maxf(0.1, life - 0.75))
	t.chain().tween_property(ball, "scale", Vector3.ONE * 0.2, 0.22).set_ease(Tween.EASE_IN)
	t.tween_property(ring, "scale", Vector3.ONE * 0.5, 0.22).set_ease(Tween.EASE_IN)
	# Země pod ním: tah dovnitř a popraskaný kámen
	_disk(n, "kotouc", Vector3(0, 0.09, 0), radius, {"color": color.darkened(0.25), "hot": color, "inner": 0.05, "spin": 1.1, "energy": 0.75, "dark": 0.85, "fade": 1.0})
	Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, life, 0.8, 0.7, 0.8)
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.SPARK, {"amount": 70, "life": 0.9, "once": false, "ring": radius * 0.95, "ring_in": radius * 0.5, "speed": Vector2(0, 0.4), "out": -4.6,
		"gravity": Vector3(0, 3.6, 0), "size": Vector2(0.1, 0.24), "color": color.lightened(0.3), "energy": 3.0, "along": true, "stretch": 3.0})
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.CHIP, {"amount": 26, "life": 1.3, "once": false, "ring": radius * 0.8, "ring_in": radius * 0.2, "speed": Vector2(0.2, 1.0), "out": -1.8,
		"gravity": Vector3(0, 2.4, 0), "size": Vector2(0.12, 0.3), "color": Color(0.3, 0.27, 0.33), "energy": 0.8, "add": 0.0, "spin": 220.0})
	Vfx.smoke(n, Vector3(0, 0.3, 0), {"amount": 16, "life": 1.6, "once": false, "ring": radius * 0.85, "ring_in": radius * 0.3, "speed": Vector2(0, 0.3), "out": -1.6,
		"size": Vector2(1.0, 2.0), "color": Color(0.5, 0.35, 0.7, 0.3), "lit": Color(0.3, 0.22, 0.42), "dark": Color(0.03, 0.02, 0.06)})
	Vfx.light(n, Vector3(0, 2.4, 0), color, radius * 2.6, 9.0, 4.0, 0.6)


## Spolknutá schopnost se protáhne do jádra.
static func devour(fx: Node3D, from: Vector3, to: Vector3, color: Color) -> void:
	var n := Node3D.new()
	fx.add_child(n)
	Vfx.particles(n, from, Vfx.STAR, {"amount": 10, "life": 0.25, "speed": Vector2(1, 4), "size": Vector2(0.4, 0.9), "color": color, "energy": 4.0, "gravity": Vector3.ZERO})
	var bead := Node3D.new()
	bead.position = from
	n.add_child(bead)
	Vfx.particles(bead, Vector3.ZERO, Vfx.GLOW, {"amount": 40, "life": 0.35, "once": false, "speed": Vector2(0, 0.6), "size": Vector2(0.3, 0.7), "color": color, "energy": 3.0, "gravity": Vector3.ZERO})
	Vfx.light(bead, Vector3.ZERO, color, 5.0, 6.0, 2.0, 0.3)
	var side := (to - from).cross(Vector3.UP).normalized() * randf_range(-1.6, 1.6)
	var t := n.create_tween()
	t.tween_method(func(k: float) -> void: bead.position = from.lerp(to, k) + side * sin(k * PI) + Vector3(0, sin(k * PI) * 0.7, 0), 0.0, 1.0, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func() -> void:
		Vfx.particles(n, to, Vfx.SPARK, {"amount": 22, "life": 0.4, "speed": Vector2(2, 6), "size": Vector2(0.1, 0.25), "color": color, "energy": 4.0, "along": true, "stretch": 3.0})
		Vfx.light(n, to, color, 6.0, 8.0, 0.0, 0.3)
		bead.queue_free())
	t.tween_interval(0.6)
	t.tween_callback(n.queue_free)


# ---------- Vandal: Díra ve světě ----------

static func _rift(n: Node3D, motion: Dictionary, color: Color, life: float) -> void:
	var a := Arena.to_world(motion["at"])
	for i in 2:
		var at := Arena.to_world(motion["at"] if i == 0 else motion["to"]) - a
		var hole := Node3D.new()
		hole.position = at
		n.add_child(hole)
		var gate := _disk(hole, "dira", Vector3(0, 1.55, 0), 2.35, {"color": color, "turn": 1.0 if i == 0 else -1.0})
		gate.rotation.x = 0.72                      # natočené ke kameře, ať je vidět dovnitř
		_glide(gate, gate.material_override, "open", 0.0, 1.0, 0.35)
		Vfx.cracked(hole, Vector3(0, 0.07, 0), 2.6, color, life, 0.0, 1.0, 0.6)
		Vfx.shock(hole, Vector3(0, 0.12, 0), 3.0, color, 0.5, 3.4)
		for k in 7:
			var angle := TAU * k / 7.0 + i
			var o := Vector3(cos(angle), sin(angle) * 0.72, -sin(angle) * 0.62) * randf_range(1.75, 2.15)
			var stone := Vfx.mesh(hole, _rock(k % 3), _stone(Color(0.42, 0.38, 0.5), color, 0.5), Vector3(0, 1.55, 0) + o)
			stone.scale = Vector3.ONE * randf_range(0.14, 0.3)
			stone.rotation = Vector3(randf(), randf(), randf()) * TAU
			var t := stone.create_tween().set_loops()
			t.tween_property(stone, "position:y", stone.position.y + 0.18, 0.8 + 0.1 * k).set_trans(Tween.TRANS_SINE)
			t.tween_property(stone, "position:y", stone.position.y, 0.8 + 0.1 * k).set_trans(Tween.TRANS_SINE)
		Vfx.particles(hole, Vector3(0, 1.5, 0), Vfx.SPARK, {"amount": 36, "life": 0.8, "once": false, "ball": 1.9, "speed": Vector2(0, 0.5), "out": -2.4 if i == 0 else 2.0,
			"gravity": Vector3.ZERO, "size": Vector2(0.08, 0.2), "color": color.lightened(0.35), "energy": 3.0, "along": true, "stretch": 2.6})
		Vfx.particles(hole, Vector3(0, 1.0, 0), Vfx.CHIP, {"amount": 26, "life": 0.9, "speed": Vector2(3, 8), "size": Vector2(0.1, 0.3), "color": Color(0.25, 0.22, 0.28), "energy": 0.8, "add": 0.0, "spin": 300.0})
		Vfx.light(hole, Vector3(0, 1.7, 0.6), color, 8.0, 12.0, 4.5, 0.5)
	# Tenká stužka mezi dírami, ať je vidět, že patří k sobě
	var gap := Arena.to_world(motion["to"]) - a
	if gap.length() > 1.0:
		var line := Vfx.particles(n, gap * 0.5 + Vector3(0, 0.35, 0), Vfx.GLOW, {"amount": int(gap.length() * 5.0), "life": 1.1, "once": false, "box": Vector3(0.08, 0.05, gap.length() * 0.5),
			"speed": Vector2(0, 0.2), "gravity": Vector3(0, 0.3, 0), "size": Vector2(0.1, 0.22), "color": Color(color, 0.6), "energy": 1.6, "local": true})
		line.basis = Basis.looking_at(gap)


# ---------- Bastin: Jizvy ----------

## Dokud si pamatuje, obíhají ho rozžhavené úlomky a z těla mu stoupá popel.
static func scars(h: Hero, time: float, color: Color) -> void:
	var n := Node3D.new()
	n.name = "Scars"
	h.add_child(n)
	Vfx.cracked(n, Vector3(0, 0.08, 0), 1.7, color, time, 0.7, 1.0, 0.7)
	Vfx.particles(n, Vector3(0, 0.6, 0), Vfx.SPARK, {"amount": 34, "life": 1.0, "once": false, "ring": 0.7, "tall": 1.4, "speed": Vector2(0.3, 1.2), "spread": 30.0, "gravity": Vector3(0, 1.6, 0),
		"size": Vector2(0.06, 0.16), "color": color.lightened(0.2), "energy": 3.5, "along": true, "stretch": 1.8, "swirl": 1.2})
	Vfx.smoke(n, Vector3(0, 0.5, 0), {"amount": 9, "life": 1.3, "once": false, "ring": 0.6, "speed": Vector2(0.2, 0.6), "size": Vector2(0.5, 1.1), "color": Color(0.6, 0.4, 0.3, 0.28), "glow": Color(color, 0.25)})
	Vfx.light(n, Vector3(0, 1.4, 0), color, 5.0, 7.0, 2.6, 0.4)
	var t := n.create_tween()
	t.tween_property(n, "rotation:y", time * 2.4, time)
	t.tween_callback(n.queue_free)


## Zapamatovaná rána: na těle zasvítí jizva a k obíhajícím přibude střep.
static func scar(h: Hero, count: int, color: Color) -> void:
	var at := Vector3(randf_range(-0.25, 0.25), h.height * randf_range(0.45, 0.8), 0.35)
	Vfx.particles(h, at, Vfx.STAR, {"amount": 5, "life": 0.35, "speed": Vector2(0, 0.6), "size": Vector2(0.6, 1.2), "color": color, "energy": 5.0, "gravity": Vector3.ZERO, "free": true})
	Vfx.particles(h, at, Vfx.SPARK, {"amount": 16, "life": 0.4, "speed": Vector2(2, 5), "size": Vector2(0.08, 0.2), "color": color, "energy": 4.0, "along": true, "stretch": 3.0, "free": true})
	var belt := h.get_node_or_null("Scars")
	if belt == null:
		return
	var a := TAU * count / 6.0
	var shard := Vfx.mesh(belt, _shard(), Vfx.shader("kura", {"tint": Color(0.5, 0.42, 0.4), "heat": 2.2, "tip": color, "tip_from": 0.2, "glow": color}), Vector3(cos(a) * 1.25, 1.2, sin(a) * 1.25))
	shard.rotation = Vector3(0.3, -a, 0.2)
	shard.scale = Vector3.ONE * 0.05
	shard.create_tween().tween_property(shard, "scale", Vector3.ONE * 0.75, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


static func _shard() -> Mesh:
	return _shape("shard", func() -> Mesh:
		return Vfx.root([Vector3(0, -0.45, 0), Vector3(0.05, -0.1, 0.04), Vector3(-0.02, 0.35, 0), Vector3(0.06, 0.85, 0)], [0.03, 0.17, 0.1, 0.002], 5, 3))


static func _scar_shot(n: Node3D, color: Color) -> void:
	var m := Vfx.shader("kura", {"tint": Color(0.5, 0.42, 0.4), "heat": 2.6, "tip": color, "tip_from": 0.1, "glow": color})
	var body := Node3D.new()
	n.add_child(body)
	for i in 3:
		var s := Vfx.mesh(body, _shard(), m, Vector3([0.0, 0.22, -0.2][i], [0.0, 0.1, -0.08][i], [0.0, 0.35, 0.45][i]), false)
		s.rotation.x = -PI / 2.0
		s.scale = Vector3.ONE * [1.1, 0.6, 0.55][i]
	body.create_tween().set_loops().tween_property(body, "rotation:z", TAU, 0.35).from(0.0)
	Vfx.particles(n, Vector3(0, 0, 0.3), Vfx.SPARK, {"amount": 46, "life": 0.4, "once": false, "ball": 0.15, "speed": Vector2(0.3, 1.6), "size": Vector2(0.1, 0.26), "color": color, "energy": 4.0, "along": true, "stretch": 2.4, "gravity": Vector3(0, -1, 0)})
	Vfx.smoke(n, Vector3(0, 0, 0.4), {"amount": 16, "life": 0.6, "once": false, "speed": Vector2(0, 0.3), "size": Vector2(0.35, 0.8), "color": Color(0.5, 0.35, 0.3, 0.35), "glow": Color(color, 0.35)})
	Vfx.light(n, Vector3.ZERO, color, 5.0, 4.0, 3.5)


# ---------- Kiril: Potopa ----------

static func _flood(n: Node3D, radius: float, color: Color, life: float) -> void:
	var water := _disk(n, "voda", Vector3(0, 0.02, 0), radius * 1.04, {"color": color, "fade": 1.0})
	water.create_tween().tween_property(water, "position:y", 0.22, 0.5).set_ease(Tween.EASE_OUT)
	_glide(water, water.material_override, "grow", 0.05, 1.0, 0.75)
	Vfx.shock(n, Vector3(0, 0.3, 0), radius, color.lightened(0.3), 0.8, 2.6)
	# První vlna: stěna kapek, která běží od středu
	Vfx.particles(n, Vector3(0, 0.4, 0), Vfx.GLOW, {"amount": 220, "life": 0.85, "ring": 0.8, "ring_in": 0.4, "speed": Vector2(1.0, 3.4), "spread": 25.0, "out": radius * 1.15, "damp": 1.0,
		"gravity": Vector3(0, -7, 0), "size": Vector2(0.08, 0.26), "color": Color(0.7, 0.92, 1.0, 0.9), "energy": 1.3})
	Vfx.smoke(n, Vector3(0, 0.4, 0), {"amount": 46, "life": 1.0, "ring": 0.8, "ring_in": 0.4, "speed": Vector2(0.4, 1.4), "out": radius, "damp": 2.0, "size": Vector2(1.0, 2.0),
		"color": Color(0.8, 0.92, 1.0, 0.4), "lit": Color(0.75, 0.88, 0.95), "dark": Color(0.18, 0.3, 0.38)})
	# Mlha a kapky nad hladinou po celou dobu
	Vfx.smoke(n, Vector3(0, 0.5, 0), {"amount": 22, "life": 2.4, "once": false, "ring": radius * 0.9, "ring_in": 1.0, "speed": Vector2(0.1, 0.4), "size": Vector2(1.4, 2.8), "delay": 0.4,
		"color": Color(0.6, 0.85, 1.0, 0.13), "lit": Color(0.45, 0.65, 0.75), "dark": Color(0.08, 0.16, 0.22)})
	Vfx.particles(n, Vector3(0, 0.25, 0), Vfx.RING, {"amount": 34, "life": 1.0, "once": false, "ring": radius * 0.92, "ring_in": 0.3, "tall": 0.02, "speed": Vector2(0, 0.02), "gravity": Vector3.ZERO,
		"size": Vector2(0.2, 0.6), "color": Color(0.6, 0.9, 1.0, 0.35), "energy": 0.9, "delay": 0.4})
	var l := Vfx.light(n, Vector3(0, 2.0, 0), color, radius * 1.7, 5.0, 1.6, 0.8)
	l.create_tween().tween_interval(life)


# ---------- Murgan: Propad ----------

static func _sinkhole(n: Node3D, radius: float, color: Color, time: float) -> void:
	Vfx.cracked(n, Vector3(0, 0.08, 0), radius * 1.1, color, time + 0.4, 1.0, 1.0, 1.4)
	Vfx.particles(n, Vector3(0, 0.15, 0), Vfx.CHIP, {"amount": 60, "life": 0.7, "once": false, "ring": radius * 0.9, "ring_in": 0.2, "speed": Vector2(0.8, 2.6), "spread": 30.0, "gravity": Vector3(0, -8, 0),
		"size": Vector2(0.1, 0.24), "color": Color(0.3, 0.24, 0.19), "energy": 0.9, "add": 0.0, "spin": 200.0})
	Vfx.smoke(n, Vector3(0, 0.2, 0), {"amount": 24, "life": 1.0, "once": false, "ring": radius, "ring_in": radius * 0.7, "speed": Vector2(0.2, 0.9), "size": Vector2(0.7, 1.5), "color": Color(0.7, 0.6, 0.5, 0.35)})
	Vfx.light(n, Vector3(0, 0.6, 0), color, radius * 2.0, 1.0, 5.0, time)


static func cave_in(fx: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var n := Node3D.new()
	n.position = at
	fx.add_child(n)
	Vfx.shock(n, Vector3(0, 0.15, 0), radius * 1.9, Color(0.8, 0.7, 0.55), 0.6, 2.0)
	Vfx.smoke(n, Vector3(0, 0.3, 0), {"amount": 60, "life": 1.5, "ring": radius, "ring_in": radius * 0.5, "speed": Vector2(1.0, 3.4), "spread": 40.0, "out": 1.8, "size": Vector2(1.2, 2.6), "color": Color(0.75, 0.66, 0.55, 0.6)})
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.CHIP, {"amount": 90, "life": 1.1, "ring": radius, "ring_in": 0.3, "speed": Vector2(3, 9), "spread": 40.0, "gravity": Vector3(0, -15, 0), "size": Vector2(0.14, 0.45),
		"color": Color(0.32, 0.26, 0.21), "energy": 0.9, "add": 0.0, "spin": 420.0})
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.SPARK, {"amount": 40, "life": 0.8, "ring": radius * 0.7, "speed": Vector2(2, 7), "spread": 30.0, "size": Vector2(0.1, 0.26), "color": color, "energy": 3.5, "along": true, "stretch": 3.0})
	Vfx.light(n, Vector3(0, 1.0, 0), color, radius * 2.5, 10.0, 0.0, 0.7)
	n.create_tween().tween_interval(2.2).finished.connect(n.queue_free)


static func _pit(n: Node3D, radius: float, color: Color) -> void:
	var hole := _disk(n, "jama", Vector3(0, 0.1, 0), radius * 1.16, {"color": color, "bark": Vfx.tex("kura")})
	_glide(hole, hole.material_override, "open", 0.0, 1.0, 0.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(radius * 100.0) + int(n.position.x * 7.0)
	for i in 17:                                     # vyvrácené kameny a kry kolem okraje
		var a := TAU * i / 17.0 + rng.randf_range(-0.12, 0.12)
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vfx.mesh(n, _rock(i % 5), _stone(Color(0.5, 0.44, 0.38)), o * radius * rng.randf_range(1.02, 1.14) + Vector3(0, -0.1, 0))
		s.rotation = Vector3(sin(a) * 0.5, rng.randf() * TAU, -cos(a) * 0.5)
		var full := Vector3(rng.randf_range(0.45, 0.8), rng.randf_range(0.35, 0.8), rng.randf_range(0.45, 0.8))
		s.scale = full * 0.05
		s.create_tween().tween_property(s, "scale", full, 0.3).set_delay(rng.randf() * 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var bark := Vfx.shader("kura", {"tint": Color(1.0, 0.86, 0.72), "heat": 0.35, "tip": Color(0.1, 0.35, 0.2), "tip_from": 0.6, "glow": color})
	for i in 7:                                      # přetržené kořeny visí do hloubky
		var a := TAU * i / 7.0 + rng.randf_range(-0.2, 0.2)
		var o := Vector3(cos(a), 0, sin(a))
		var side := o.cross(Vector3.UP) * rng.randf_range(-0.7, 0.7)
		var root := Vfx.root([o * radius * 1.25 + Vector3(0, -0.15, 0), o * radius * 1.05 + Vector3(0, 0.28, 0), o * radius * 0.82 + side * 0.5 + Vector3(0, 0.24, 0), o * radius * 0.62 + side + Vector3(0, 0.12, 0)],
			[0.16, 0.13, 0.07, 0.005], 7, 4)
		Vfx.mesh(n, root, bark)
	Vfx.smoke(n, Vector3(0, 0.3, 0), {"amount": 8, "life": 2.6, "once": false, "ring": radius * 0.6, "speed": Vector2(0.1, 0.35), "size": Vector2(0.8, 1.8), "color": Color(0.5, 0.7, 0.55, 0.12), "lit": Color(0.25, 0.36, 0.28), "dark": Color(0.03, 0.05, 0.04)})
	Vfx.light(n, Vector3(0, 0.5, 0), color, radius * 1.6, 3.0, 1.1, 1.0)


# ---------- Taron: Záznam ----------

## Světelný obrys postavy v pohybu. Použije ho záznam, ozvěny i falešná stopa.
static func _double(n: Node3D, h: Hero, color: Color, clip: String, start := 0.0) -> void:
	var m := Vfx.shader("zjeveni", {"color": color, "fade": 1.0})
	var figure: Node3D = load("res://assets/postavy/%s.glb" % h.hero_id).instantiate()
	figure.rotation.y = PI
	figure.scale = Vector3.ONE * (1.22 if h.hero_id == "bastin" else 1.18)
	n.add_child(figure)
	for i: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		i.material_override = m
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var player: AnimationPlayer = figure.find_children("*", "AnimationPlayer", true, false)[0]
	if player.has_animation(clip):
		if clip in ["klid", "beh"]:
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		player.play(clip, 0.0)
		player.seek(start * player.get_animation(clip).length, true)


static func _replay(n: Node3D, h: Hero, color: Color) -> void:
	_double(n, h, color, "beh")
	Vfx.particles(n, Vector3(0, 1.0, 0), Vfx.SPARK, {"amount": 40, "life": 0.7, "once": false, "ring": 0.35, "tall": 1.6, "speed": Vector2(0, 0.4), "gravity": Vector3(0, 0.6, 0), "size": Vector2(0.06, 0.16),
		"color": color, "energy": 3.0})
	var dial := _disk(n, "kotouc", Vector3(0, 0.08, 0), 1.25, {"color": color, "hot": Color.WHITE, "inner": 0.55, "spin": -4.0, "energy": 1.1, "dark": 0.1, "fade": 1.0})
	dial.rotation.y = 0.3
	Vfx.light(n, Vector3(0, 1.3, 0), color, 4.5, 6.0, 2.4, 0.4)


## Dvojník se objeví na jeden úder nebo zůstane chvíli stát.
static func shade(fx: Node3D, h: Hero, at: Vector3, yaw: float, time: float, clip: String, color: Color) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	fx.add_child(n)
	_double(n, h, color, clip, 0.18 if clip.begins_with("uder") else 0.0)
	var m: ShaderMaterial = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override
	var t := n.create_tween()
	t.tween_interval(time * 0.6)
	t.tween_property(m, "shader_parameter/fade", 0.0, time * 0.4)
	t.tween_callback(n.queue_free)
	return n


# ---------- Liora: Věčný strom ----------

static func dress_tree(t: GuardTree) -> void:
	var color: Color = t.planter.data["R"]["color"]
	var root := Node3D.new()
	root.name = "Model"
	t.add_child(root)
	t.model = root
	var grow := Node3D.new()
	root.add_child(grow)
	var bark := Vfx.shader("kura", {"tint": Color(1.0, 0.9, 0.72), "heat": 0.55, "tip": Color(0.3, 0.4, 0.12), "tip_from": 0.75, "glow": color})
	Vfx.mesh(grow, _shape("tree_wood", _tree_wood), bark)
	var crown: ShaderMaterial = _wind().duplicate()
	crown.set_shader_parameter("own", Vector3(0.2, 0.3, 0.05))
	crown.set_shader_parameter("glow", 0.0)
	Vfx.mesh(grow, _shape("tree_crown", _tree_crown), crown)
	for i in 9:                                      # plody ze světla v koruně
		var a := i * 2.4
		var bulb := Vfx.mesh(grow, Models.sphere(0.12 + 0.03 * (i % 3)), Models.mat(color.lerp(Models.TEAM[t.team], 0.35), 0.3, 0.0, 4.5), Vector3(cos(a) * (0.7 + 0.1 * i), 2.3 + 0.22 * (i % 5), sin(a) * (0.7 + 0.1 * i)), false)
		bulb.create_tween().set_loops().tween_property(bulb, "position:y", bulb.position.y - 0.12, 1.2 + 0.1 * i).set_trans(Tween.TRANS_SINE)
	Vfx.particles(grow, Vector3(0, 2.6, 0), Vfx.LEAF, {"amount": 22, "life": 3.0, "once": false, "ball": 1.4, "speed": Vector2(0.1, 0.5), "gravity": Vector3(0.1, -0.7, 0), "size": Vector2(0.12, 0.24), "color": color.darkened(0.2),
		"energy": 0.8, "add": 0.1, "spin": 90.0, "swirl": 1.0})
	Vfx.particles(grow, Vector3(0, 1.6, 0), Vfx.GLOW, {"amount": 18, "life": 2.2, "once": false, "ball": 1.3, "speed": Vector2(0.05, 0.3), "gravity": Vector3(0, 0.3, 0), "size": Vector2(0.06, 0.15), "color": color, "energy": 3.0})
	var ring := t.game.fx.marker(0, Models.TEAM[t.team], 1.4)
	ring.scale = Vector3.ONE * 1.35
	root.add_child(ring)
	Vfx.light(grow, Vector3(0, 1.3, 1.2), color, 6.0, 7.0, 1.6, 0.8)
	grow.scale = Vector3(0.2, 0.02, 0.2)
	var w := grow.create_tween()
	w.tween_property(grow, "scale", Vector3(0.75, 1.12, 0.75), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	w.tween_property(grow, "scale", Vector3.ONE, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	Vfx.cracked(root, Vector3(0, 0.08, 0), 2.4, color, 3.0, 0.0, 1.0, 0.4)


static func _tree_wood() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var add := func(points: Array, radii: Array) -> void: st.append_from(Vfx.root(points, radii, 9, 4), 0, Transform3D())
	for i in 3:                                      # kmen ze tří zatočených pramenů
		var pts := []
		var rad := []
		for k in 7:
			var a := TAU * i / 3.0 + k * 0.55
			var r := lerpf(0.34, 0.13, k / 6.0)
			pts.append(Vector3(cos(a) * r, -0.2 + k * 0.42, sin(a) * r))
			rad.append(lerpf(0.3, 0.13, k / 6.0))
		add.call(pts, rad)
	for i in 7:                                      # kořeny po zemi
		var a := TAU * i / 7.0 + rng.randf_range(-0.2, 0.2)
		var o := Vector3(cos(a), 0, sin(a))
		var side := o.cross(Vector3.UP) * rng.randf_range(-0.4, 0.4)
		add.call([o * 0.2 + Vector3(0, 0.5, 0), o * 0.55 + Vector3(0, 0.2, 0), o * 0.95 + side + Vector3(0, 0.08, 0), o * 1.45 + side * 1.4 + Vector3(0, -0.12, 0)], [0.17, 0.15, 0.1, 0.02])
	for i in 8:                                      # větve
		var a := TAU * i / 8.0 + rng.randf_range(-0.25, 0.25)
		var o := Vector3(cos(a), 0, sin(a))
		var high := rng.randf_range(1.5, 2.1)
		add.call([Vector3(0, high, 0), o * 0.45 + Vector3(0, high + 0.35, 0), o * 0.95 + Vector3(0, high + 0.55 + rng.randf() * 0.4, 0), o * 1.35 + Vector3(0, high + 1.0 + rng.randf() * 0.4, 0)], [0.12, 0.09, 0.055, 0.01])
	st.generate_tangents()
	return st.commit()


static func _tree_crown() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var blobs := []
	for i in 8:
		var a := TAU * i / 8.0
		blobs.append([Vector3(cos(a) * 1.05, 2.75 + 0.3 * sin(i * 2.1), sin(a) * 1.05), rng.randf_range(0.6, 0.85)])
	blobs.append([Vector3(0, 3.5, 0), 0.95])
	blobs.append([Vector3(0.3, 3.0, 0.2), 0.8])
	Flora._crown(st, rng, blobs, 170, 0.25, Vector3(0, 2.7, 0))
	return st.commit()


# ---------- Orsek: Smlouva ----------

## Nad soupeřem visí listina s pečetí, kolem krouží černé perly a ubíhá čas.
static func contract(u: Unit, time: float, color: Color) -> void:
	var n := Node3D.new()
	n.name = "Contract"
	n.position.y = u.height + 1.0
	u.add_child(n)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.62, 0.48, 0.28)
	paper.roughness = 0.85
	paper.emission_enabled = true
	paper.emission = Color(0.5, 0.36, 0.2)
	paper.emission_energy_multiplier = 0.1
	var ink := Models.mat(Color(0.12, 0.05, 0.16), 0.7)
	var sheet := Node3D.new()
	sheet.rotation.x = -0.5
	n.add_child(sheet)
	Vfx.mesh(sheet, _shape("sheet", _sheet), paper, Vector3.ZERO, false)
	for i in 5:
		Vfx.mesh(sheet, Models.box(0.62 - 0.16 * (i % 2), 0.035, 0.02), ink, Vector3(-0.04 * (i % 2), 0.36 - i * 0.13, 0.05), false)
	for y: float in [0.6, -0.6]:
		Vfx.mesh(sheet, Models.prism(0.07, 0.07, 1.1, 10), Models.mat(Color(0.28, 0.16, 0.08), 0.5, 0.2), Vector3(0, y, 0), false).rotation.z = PI / 2.0
	var seal := Vfx.mesh(sheet, Models.prism(0.16, 0.16, 0.06, 14), Models.mat(color, 0.25, 0.2, 2.6), Vector3(0.22, -0.38, 0.06), false)
	seal.rotation.x = PI / 2.0
	sheet.scale = Vector3(1, 0.02, 1)
	sheet.create_tween().tween_property(sheet, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var belt := Node3D.new()
	n.add_child(belt)
	for i in 6:
		var a := TAU * i / 6.0
		Vfx.mesh(belt, Models.sphere(0.11), Models.mat(Color(0.03, 0.02, 0.06), 0.08, 0.6), Vector3(cos(a) * 1.05, -0.3, sin(a) * 1.05), false)
	belt.create_tween().tween_property(belt, "rotation:y", time * 4.0, time)
	Vfx.particles(n, Vector3(0, -0.2, 0), Vfx.GLOW, {"amount": 26, "life": 0.8, "once": false, "ring": 1.0, "speed": Vector2(0, 0.3), "gravity": Vector3(0, 0.5, 0), "size": Vector2(0.08, 0.2), "color": color, "energy": 2.4})
	Vfx.light(n, Vector3(0, 0.3, 1.2), color, 4.0, 4.0, 0.7, 0.3)
	n.create_tween().tween_interval(time + 0.1).finished.connect(n.queue_free)


static func _sheet() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in 7:
		for x in 5:
			var p := Vector2(x / 4.0 - 0.5, y / 6.0 - 0.5)
			st.set_normal(Vector3(sin(p.x * 3.0) * 0.4, sin(p.y * 5.0) * 0.3, 1).normalized())
			st.set_uv(p + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(p.x * (0.9 + 0.05 * sin(y * 2.3)), p.y * 1.2, cos(p.y * 5.0) * 0.06 + cos(p.x * 4.0) * 0.04))
	for y in 6:
		for x in 4:
			var v := y * 5 + x
			for i: int in [v, v + 5, v + 1, v + 1, v + 5, v + 6, v, v + 1, v + 5, v + 1, v + 6, v + 5]:
				st.add_index(i)
	return st.commit()


## Placení: mince letí k Orsekovi, nebo se z těla vyrve rudá síla.
static func contract_paid(fx: Node3D, u: Unit, to: Unit, gold: bool) -> void:
	var sheet := u.get_node_or_null("Contract")
	if sheet:
		sheet.queue_free()
	var n := Node3D.new()
	fx.add_child(n)
	var from := u.visual_position() + Vector3(0, u.height * 0.6, 0)
	var color := Color(1.0, 0.75, 0.28) if gold else Color(1.0, 0.15, 0.2)
	Vfx.particles(n, from, Vfx.SPARK, {"amount": 40, "life": 0.6, "speed": Vector2(2, 7), "size": Vector2(0.1, 0.3), "color": color, "energy": 4.0, "along": true, "stretch": 3.0})
	Vfx.light(n, from, color, 6.0, 9.0, 0.0, 0.4)
	if not gold:
		Vfx.particles(n, from, Vfx.LUMP, {"amount": 26, "life": 0.7, "speed": Vector2(2, 5), "gravity": Vector3(0, -9, 0), "size": Vector2(0.12, 0.34), "color": Color(0.45, 0.01, 0.03), "energy": 1.0, "add": 0.0})
	var dress := Models.mat(Color(1.0, 0.78, 0.25), 0.22, 0.8, 0.9) if gold else Models.mat(color, 0.3, 0.0, 3.0)
	for i in 9:
		var bit := Vfx.mesh(n, Models.prism(0.13, 0.13, 0.04, 14) if gold else Models.sphere(0.09), dress, from, false)
		bit.visible = false
		var side := Vector3(randf_range(-1, 1), randf_range(0.6, 1.8), randf_range(-1, 1))
		var t := bit.create_tween()
		t.tween_property(bit, "visible", true, 0.0).set_delay(0.035 * i)
		t.tween_method(func(k: float) -> void:
			if is_instance_valid(to):
				bit.position = from.lerp(to.visual_position() + Vector3(0, 1.1, 0), k) + side * sin(k * PI)
				bit.rotation = Vector3(k * 9.0, k * 7.0, i), 0.0, 1.0, 0.5).set_ease(Tween.EASE_IN)
		t.tween_property(bit, "visible", false, 0.0)
	n.create_tween().tween_interval(1.3).finished.connect(n.queue_free)


# ---------- Spelly na D a F ----------

static func _time_stop(n: Node3D, radius: float, color: Color, life: float) -> void:
	n.rotation.y = 0.0
	var dome := Vfx.mesh(n, Models.sphere(radius), Vfx.shader("kupole", {"color": color, "cracks": Vfx.tex("praskliny")}), Vector3.ZERO, false)
	dome.scale = Vector3.ONE * 0.2
	dome.create_tween().tween_property(dome, "scale", Vector3(1, 0.72, 1), 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	Vfx.cracked(n, Vector3(0, 0.08, 0), radius, color, life + 0.3, 1.0, 0.6, 0.6)
	var steel := Models.mat(color, 0.2, 0.3, 2.4)
	for i in 12:                                     # ciferník na zemi
		var a := TAU * i / 12.0
		var tick := Vfx.mesh(n, Models.box(0.07, 0.04, 0.5 if i % 3 == 0 else 0.26), steel, Vector3(sin(a), 0.12, cos(a)) * Vector3(radius * 0.82, 1, radius * 0.82), false)
		tick.rotation.y = a
	for i in 2:                                      # ručičky doběhnou a zastaví se
		var hand := Node3D.new()
		hand.position.y = 0.16
		n.add_child(hand)
		Vfx.mesh(hand, Models.box(0.07, 0.03, radius * [0.7, 0.45][i]), steel, Vector3(0, 0, radius * [0.35, 0.22][i]), false)
		hand.create_tween().tween_property(hand, "rotation:y", [5.2, 1.1][i], 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	Vfx.particles(n, Vector3(0, 1.2, 0), Vfx.STAR, {"amount": 60, "life": life + 0.4, "burst": 1.0, "ball": radius * 0.85, "speed": Vector2(0, 0.02), "gravity": Vector3.ZERO, "size": Vector2(0.08, 0.26), "color": color.lightened(0.3), "energy": 2.6})
	Vfx.light(n, Vector3(0, 2.0, 0), color, radius * 2.0, 9.0, 2.6, 0.5)


static func _tilt(n: Node3D, radius: float, color: Color, life: float) -> void:
	var slab := _disk(n, "sklon", Vector3(0, 0.12, 0), radius, {"color": color, "fade": 1.0})
	slab.rotation.x = 0.0
	slab.create_tween().tween_property(slab, "rotation:x", -0.035, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	slab.position.y = 0.22
	Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, life, 0.4, 0.7, 0.4)
	for i in 9:                                      # zvednutá hrana, odkud se klouže
		var a := PI * (i / 8.0 - 0.5) * 0.9
		var s := Vfx.mesh(n, _rock(i % 5), _stone(Color(0.5, 0.44, 0.38)), Vector3(sin(a), 0, cos(a)) * radius * 1.02 + Vector3(0, -0.3, 0))
		s.rotation = Vector3(0.5, a, 0)
		s.scale = Vector3(0.6, 0.55 + 0.35 * cos(a), 0.4)
		s.create_tween().tween_property(s, "position:y", 0.18 * cos(a), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.CHIP, {"amount": 60, "life": 1.0, "once": false, "ring": radius * 0.9, "ring_in": 0.1, "dir": Vector3(0, 0.12, -1), "spread": 8.0, "speed": Vector2(1.6, 3.2), "gravity": Vector3(0, -0.6, 0),
		"size": Vector2(0.06, 0.18), "color": Color(0.42, 0.38, 0.36), "energy": 0.9, "add": 0.0, "spin": 300.0, "local": true})
	Vfx.smoke(n, Vector3(0, 0.3, 0), {"amount": 16, "life": 1.2, "once": false, "ring": radius * 0.8, "ring_in": 0.2, "dir": Vector3(0, 0.05, -1), "spread": 10.0, "speed": Vector2(1.6, 2.6), "damp": 0.5, "size": Vector2(0.7, 1.4),
		"color": Color(0.6, 0.62, 0.75, 0.22), "local": true})
	Vfx.light(n, Vector3(0, 1.2, 0), color, radius * 1.7, 5.0, 1.8, 0.5)


## Sázka: nad soupeřem se točí zlatý žeton, dokud neběží čas.
static func bet(u: Unit, time: float, color: Color) -> void:
	var n := Node3D.new()
	n.position.y = u.height + 0.95
	u.add_child(n)
	var gold := Models.mat(color, 0.22, 0.85, 0.7)
	var coin := Node3D.new()
	n.add_child(coin)
	Vfx.mesh(coin, Models.prism(0.3, 0.3, 0.07, 24), gold, Vector3.ZERO, false).rotation.x = PI / 2.0
	for i in 8:
		var a := TAU * i / 8.0
		Vfx.mesh(coin, Models.box(0.09, 0.09, 0.1), gold, Vector3(cos(a), sin(a), 0) * 0.3, false).rotation.z = a
	Vfx.mesh(coin, Models.prism(0.0, 0.14, 0.1, 4), Models.mat(Color(1.0, 0.95, 0.8), 0.2, 0.2, 3.0), Vector3(0, 0, 0.03), false).rotation.x = PI / 2.0
	coin.create_tween().set_loops().tween_property(coin, "rotation:y", TAU, 1.1).from(0.0)
	Vfx.particles(n, Vector3.ZERO, Vfx.STAR, {"amount": 10, "life": 0.7, "once": false, "ball": 0.35, "speed": Vector2(0, 0.2), "gravity": Vector3(0, 0.3, 0), "size": Vector2(0.1, 0.3), "color": color, "energy": 2.4})
	var t := n.create_tween()
	t.tween_interval(maxf(0.1, time - 0.3))
	t.tween_property(n, "scale", Vector3.ONE * 0.01, 0.3)
	t.tween_callback(n.queue_free)


## Dluh: kolem těla se sevřou řetězy, po třech vteřinách prasknou a dluh se začne splácet.
static func debt(u: Unit, time: float, color: Color) -> void:
	var n := Node3D.new()
	u.add_child(n)
	var iron := Models.mat(color.darkened(0.55), 0.35, 0.7, 0.25)
	var link := TorusMesh.new()
	link.inner_radius = 0.05
	link.outer_radius = 0.115
	link.rings = 12
	link.ring_segments = 8
	for k in 3:
		var ring := Node3D.new()
		ring.position.y = 0.5 + 0.5 * k
		ring.rotation = Vector3(0.25 * (k - 1), 0, 0.22 * (1 - k))
		n.add_child(ring)
		var r := u.radius * 0.01 + 0.32 - 0.05 * k
		var many := int(TAU * r / 0.17)
		for i in many:
			var a := TAU * i / many
			var l := Vfx.mesh(ring, link, iron, Vector3(cos(a) * r, 0, sin(a) * r), false)
			l.rotation = Vector3(PI / 2.0 if i % 2 == 0 else 0.0, -a, 0)
			l.scale = Vector3(1.0, 1.0, 1.35)
		ring.create_tween().tween_property(ring, "rotation:y", (2.0 if k % 2 == 0 else -2.0) * time, time)
		ring.scale = Vector3.ONE * 2.2
		ring.create_tween().tween_property(ring, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	Vfx.particles(n, Vector3(0, 0.9, 0), Vfx.GLOW, {"amount": 24, "life": 0.8, "once": false, "ring": 0.6, "tall": 1.2, "speed": Vector2(0, 0.3), "gravity": Vector3(0, 0.6, 0), "size": Vector2(0.08, 0.2), "color": color, "energy": 2.2})
	Vfx.light(n, Vector3(0, 1.2, 0), color, 4.0, 5.0, 1.8, 0.4)
	var t := n.create_tween()
	t.tween_interval(time)
	t.tween_callback(func() -> void:
		Vfx.particles(u, Vector3(0, 1.0, 0), Vfx.CHIP, {"amount": 34, "life": 0.7, "speed": Vector2(2, 6), "gravity": Vector3(0, -12, 0), "size": Vector2(0.08, 0.2), "color": color.darkened(0.4), "energy": 1.0, "add": 0.2, "spin": 500.0, "free": true})
		n.queue_free())
