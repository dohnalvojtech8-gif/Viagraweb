class_name RosnarFx
## Vzhled Rosnarových schopností: úponek z temné hmoty, ostny ze země, svazující kořeny a hladové květy.

const DARK := Color(0.62, 0.22, 1.0)
const BLOOD := Color(0.5, 0.03, 0.07)
const WOOD := Color(1.0, 0.86, 0.72)

static var _shapes := {}


# ---------- Stavební kusy ----------

static func _shape(name: String, build: Callable) -> Mesh:
	if not _shapes.has(name):
		_shapes[name] = build.call()
	return _shapes[name]


static func _bark(heat := 0.4, tip := BLOOD, from := 0.6, glow := DARK) -> ShaderMaterial:
	return Vfx.shader("kura", {"tint": WOOD, "heat": heat, "tip": tip, "tip_from": from, "glow": glow})


## Úponek v délce 1, skutečnou délku i kroucení dopočítá shader.
static func _vine_mesh(woody: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var made := 0
	var strands := [[0.0, 0, 0.085], [2.3, 0, 0.07], [4.4, 0, 0.055], [1.2, 2, 0.045], [3.6, 2, 0.035]]
	for s: Array in strands:
		var sides := 7
		for i in 97:
			var t := i / 96.0
			for j in sides + 1:
				var a := TAU * j / sides
				var o := Vector3(cos(a), sin(a), 0)
				var r: float = s[2] * (1.35 if woody and s[1] == 0 else 1.0) * (0.85 + 0.25 * sin(t * 57.0 + s[0]))
				_put(st, o * r, o, t, float(j) / sides, s[0], s[1])
		for i in 96:
			for j in sides:
				var v := made + i * (sides + 1) + j
				for x: int in [v, v + 1, v + sides + 1, v + 1, v + sides + 2, v + sides + 1]:
					st.add_index(x)
		made += 97 * (sides + 1)
	for i in 64:                                  # trny
		var s: Array = strands[i % 3]
		var t := (i + rng.randf()) / 64.0
		var a := rng.randf() * TAU
		var up := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0)
		var tall := rng.randf_range(0.14, 0.27)
		for j in 5:
			var b := TAU * j / 5.0
			var o := side * cos(b) + Vector3(0, 0, sin(b))
			_put(st, up * 0.06 + o * 0.035, (o + up * 0.3).normalized(), t, 0.0, s[0], 1)
		_put(st, up * tall + Vector3(0, 0, 0.1), up, t, 1.0, s[0], 1)
		for j in 5:
			for x: int in [made + j, made + (j + 1) % 5, made + 5]:
				st.add_index(x)
		made += 6
	for i in 46:                                  # listy
		var s: Array = strands[i % 3]
		var t := (i + rng.randf()) / 46.0
		var a := rng.randf() * TAU
		var up := Vector3(cos(a), sin(a), 0)
		var side := (Vector3(-sin(a), cos(a), 0) + Vector3(0, 0, rng.randf_range(-1, 1))).normalized()
		var size := rng.randf_range(0.16, 0.3)
		var face := side.cross(up)
		_put(st, up * 0.05, face, t, 0.0, s[0], 3)
		_put(st, up * (0.05 + size * 0.5) + side * size * 0.34 + face * 0.03, face, t, 0.35, s[0], 3)
		_put(st, up * (0.05 + size * 0.5) - side * size * 0.34 + face * 0.03, face, t, 0.35, s[0], 3)
		_put(st, up * (0.05 + size * 1.15) - face * 0.05, face, t, 1.0, s[0], 3)
		for x: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(made + x)
		made += 4
	return st.commit()


static func _put(st: SurfaceTool, at: Vector3, normal: Vector3, along: float, around: float, phase: float, kind: int) -> void:
	st.set_normal(normal)
	st.set_uv(Vector2(along, around))
	st.set_uv2(Vector2(phase, kind))
	st.add_vertex(at)


static func vine(n: Node3D, color: Color, thick: float, woody := false, len := 0.05) -> ShaderMaterial:
	var m := Vfx.shader("upon", {"glow": color, "thick": thick, "tint": WOOD, "len": len, "sway": 0.1 if woody else 0.22, "heat": 0.25 if woody else 1.1})
	var i := Vfx.mesh(n, _shape("vine%d" % int(woody), _vine_mesh.bind(woody)), m)
	i.custom_aabb = AABB(Vector3(-2, -2, -1), Vector3(4, 4, 16))
	n.set_meta("vine", m)
	return m


## Nastaví délku úponku a napětí. Volá ji střela i pouto.
static func reach(n: Node3D, len: float) -> void:
	var m: ShaderMaterial = n.get_meta("vine")
	m.set_shader_parameter("len", maxf(0.05, len))
	if n.has_meta("apart"):
		m.set_shader_parameter("tense", smoothstep(0.45, 1.0, len / float(n.get_meta("apart"))))


static func _thorn(kind: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + kind
	var tall := 1.0
	var lean := rng.randf_range(0.25, 0.5)
	var bend := rng.randf_range(-0.16, 0.16)
	var main := Vfx.root([Vector3(-0.1, -0.35, 0), Vector3(0.0, 0.2, bend * 0.4), Vector3(lean * 0.3, tall * 0.55, bend), Vector3(lean * 0.75, tall * 0.85, bend * 0.6), Vector3(lean * 1.35, tall * 1.06, 0)], [0.19, 0.15, 0.1, 0.055, 0.002], 9, 4)
	var st := SurfaceTool.new()
	st.append_from(main, 0, Transform3D())
	for i in 3 + kind % 3:                          # menší trny po stranách
		var h := rng.randf_range(0.2, 0.7)
		var a := rng.randf() * TAU
		var from := Vector3(lean * h * 0.55, h, bend * h)
		var o := Vector3(cos(a), 0.6, sin(a))
		st.append_from(Vfx.root([from, from + o * 0.12, from + o * 0.2 + Vector3(0, 0.12, 0)], [0.05, 0.035, 0.002], 6, 2), 0, Transform3D())
	return st.commit()


## Ohnutý kořen, který obejme postavu. Poloměr 1, výška 1.
static func _coil(turn: float, high: float) -> ArrayMesh:
	var pts := []
	var rad := []
	for i in 9:
		var t := i / 8.0
		var a := t * turn
		var r := lerpf(1.5, 0.82, smoothstep(0.0, 0.5, t)) - 0.3 * smoothstep(0.75, 1.0, t)
		pts.append(Vector3(cos(a) * r, -0.25 + (high + 0.25) * pow(t, 0.8), sin(a) * r))
		rad.append(lerpf(0.17, 0.015, pow(t, 1.4)))
	return Vfx.root(pts, rad, 8, 4)


static func _ring_root(i: int) -> ArrayMesh:
	var pts := []
	var rad := []
	for k in 15:
		var t := k / 14.0
		var a := t * TAU * 1.25 + i * 2.1
		pts.append(Vector3(cos(a) * (1.0 + 0.1 * sin(a * 3.0)), 0.16 * sin(a * 2.0 + i) + (t - 0.5) * 0.35, sin(a) * (1.0 + 0.1 * cos(a * 2.0))))
		rad.append(0.12 * sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0)) + 0.012)
	return Vfx.root(pts, rad, 8, 3)


## Kořeny vyrazí ze země a sevřou postavu.
static func cage(parent: Node3D, at: Vector3, radius: float, height: float, time: float, color: Color) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	var m := _bark(0.9, BLOOD, 0.55, color)
	for i in 6:
		var c := i
		var arm := Vfx.mesh(n, _shape("coil%d" % i, func() -> Mesh: return _coil(2.4 + 0.5 * (c % 3), 0.55 + 0.2 * (c % 3))), m)
		arm.rotation.y = TAU * i / 6.0 + 0.3 * (i % 2)
		var full := Vector3(radius, height, radius)
		arm.scale = full * Vector3(1.7, 0.05, 1.7)
		var t := arm.create_tween()
		t.tween_property(arm, "scale", full, 0.17).set_delay(0.012 * i).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		t.tween_interval(maxf(0.05, time - 0.45))
		t.tween_property(arm, "scale", full * Vector3(1.5, 0.03, 1.5), 0.25).set_ease(Tween.EASE_IN)
	n.create_tween().tween_interval(time + 0.2).finished.connect(n.queue_free)
	return n


# ---------- Q: úponek ----------

static func hook(n: Node3D, color: Color) -> void:
	vine(n, color, 1.7)
	var claw := Node3D.new()
	claw.name = "Claw"
	n.add_child(claw)
	var m := _bark(1.2, Color(0.85, 0.05, 0.16), 0.42, color)
	for i in 5:                                     # dráp z pěti hákových trnů míří dopředu
		var f := Vfx.mesh(claw, _shape("claw", func() -> Mesh:
			return Vfx.root([Vector3(0, 0, 0.35), Vector3(0, 0.2, 0.05), Vector3(0, 0.42, -0.35), Vector3(0, 0.34, -0.75), Vector3(0, 0.1, -1.05)], [0.1, 0.13, 0.1, 0.06, 0.003], 8, 4)), m)
		f.rotation.z = TAU * i / 5.0
	claw.create_tween().set_loops().tween_property(claw, "rotation:z", TAU, 0.5).from(0.0)
	var core := Vfx.particles(n, Vector3.ZERO, Vfx.GLOW, {"amount": 14, "life": 0.22, "speed": Vector2(0, 0.6), "gravity": Vector3.ZERO, "size": Vector2(0.7, 1.3), "color": color, "energy": 2.2, "once": false, "local": true})
	core.name = "Core"
	Vfx.smoke(n, Vector3(0, 0, 0.3), {"amount": 40, "life": 0.6, "speed": Vector2(0.2, 1.2), "size": Vector2(0.5, 1.15), "lit": Color(0.24, 0.1, 0.36), "dark": Color(0.02, 0.0, 0.04), "glow": Color(color, 1.0) * 0.9, "color": Color(1, 1, 1, 0.75), "once": false})
	Vfx.particles(n, Vector3.ZERO, Vfx.SPARK, {"amount": 46, "life": 0.45, "speed": Vector2(1, 5), "gravity": Vector3(0, -3, 0), "size": Vector2(0.12, 0.3), "color": color.lightened(0.35), "end": color, "energy": 5.0, "along": true, "stretch": 2.4, "once": false})
	Vfx.particles(n, Vector3.ZERO, Vfx.LEAF, {"amount": 22, "life": 0.9, "speed": Vector2(0.5, 2.5), "gravity": Vector3(0, -3, 0), "size": Vector2(0.16, 0.32), "color": Color(0.32, 0.5, 0.14), "end": Color(0.35, 0.06, 0.08), "add": 0.0, "energy": 1.0, "spin": 300.0, "once": false})
	Vfx.light(n, Vector3.ZERO, color, 7.0, 6.0, 5.0, 0.2)


static func hook_hit(parent: Node3D, at: Vector3, radius: float, height: float, time: float, color: Color) -> void:
	var mid := at + Vector3(0, height * 0.45, 0)
	cage(parent, at, radius * 1.35, height * 0.75, time, color)
	Vfx.cracked(parent, at + Vector3(0, 0.05, 0), 2.3, color, time + 0.6, 0.0, 1.3)
	Vfx.shock(parent, at + Vector3(0, 0.12, 0), 3.0, color, 0.45, 3.0)
	Vfx.particles(parent, mid, Vfx.STAR, {"amount": 3, "life": 0.2, "speed": Vector2.ZERO, "gravity": Vector3.ZERO, "size": Vector2(2.6, 4.0), "color": color.lightened(0.3), "energy": 3.0, "free": true})
	Vfx.particles(parent, mid, Vfx.SPARK, {"amount": 60, "life": 0.55, "speed": Vector2(5, 13), "gravity": Vector3(0, -14, 0), "size": Vector2(0.14, 0.34), "color": color.lightened(0.4), "end": color, "energy": 6.0, "along": true, "stretch": 3.0, "free": true})
	Vfx.particles(parent, mid, Vfx.CHIP, {"amount": 26, "life": 0.9, "speed": Vector2(3, 8), "gravity": Vector3(0, -15, 0), "size": Vector2(0.12, 0.3), "color": Color(0.42, 0.28, 0.18), "add": 0.0, "energy": 3.0, "spin": 600.0, "free": true})
	Vfx.particles(parent, mid, Vfx.LEAF, {"amount": 26, "life": 1.3, "speed": Vector2(2, 6), "gravity": Vector3(0, -3, 0), "damp": 2.0, "size": Vector2(0.16, 0.34), "color": Color(0.34, 0.52, 0.15), "end": Color(0.4, 0.07, 0.08), "add": 0.0, "energy": 1.0, "spin": 400.0, "free": true})
	Vfx.smoke(parent, mid, {"amount": 18, "life": 0.9, "speed": Vector2(1, 3.5), "size": Vector2(1.0, 2.1), "lit": Color(0.24, 0.1, 0.36), "dark": Color(0.02, 0.0, 0.04), "glow": Color(color, 1.0) * 0.7, "color": Color(1, 1, 1, 0.7), "free": true})
	_fading_light(parent, mid, color, 7.0, 8.0, 0.4)


static func _fading_light(parent: Node3D, at: Vector3, color: Color, far: float, peak: float, time: float) -> void:
	var l := Vfx.light(parent, at, color, far, peak, 0.0, time)
	l.create_tween().tween_interval(time + 0.05).finished.connect(l.queue_free)


# ---------- W: ostny ----------

static func thorns(n: Node3D, radius: float, color: Color, time: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n.get_instance_id())
	var m := _bark(0.75, Color(0.62, 0.05, 0.08), 0.55, color)
	Vfx.cracked(n, Vector3(0, 0.05, 0), radius, color, time, 1.0, 1.4, 0.4)
	Vfx.shock(n, Vector3(0, 0.1, 0), radius * 1.35, color.lightened(0.2), 0.42, 2.6)
	for ring: Array in [[7, 0.36, 0.85], [12, 0.62, 1.25], [17, 0.88, 1.75]]:
		for i: int in ring[0]:
			var a: float = TAU * (i + rng.randf_range(-0.25, 0.25)) / ring[0] + ring[1] * 5.0
			var r: float = radius * ring[1] * rng.randf_range(0.92, 1.05)
			var size: float = ring[2] * rng.randf_range(0.75, 1.2)
			var kind := rng.randi() % 6
			var spike := Vfx.mesh(n, _shape("thorn%d" % kind, _thorn.bind(kind)), m, Vector3(cos(a) * r, -size * 1.3, sin(a) * r))
			spike.rotation.y = -a + rng.randf_range(-0.35, 0.35)
			spike.scale = Vector3(size * 1.25, size, size * 1.25)
			var wait := r * 0.05 + rng.randf() * 0.03
			var t := spike.create_tween()
			t.tween_property(spike, "position:y", 0.0, 0.15).set_delay(wait).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			t.tween_interval(maxf(0.1, time - 0.55 - wait))
			t.tween_property(spike, "position:y", -size * 1.35, 0.32).set_ease(Tween.EASE_IN)
	for k in 2:                                     # hlína a prach s vlnou ostnů
		var r := radius * (0.45 + 0.45 * k)
		Vfx.smoke(n, Vector3(0, 0.2, 0), {"ring": r, "ring_in": r * 0.8, "amount": 26 + 14 * k, "life": 1.1, "dir": Vector3.UP, "spread": 60.0, "speed": Vector2(1.0, 3.2), "out": 1.6, "size": Vector2(1.1, 2.4), "lit": Color(0.8, 0.7, 0.58), "dark": Color(0.3, 0.24, 0.2), "color": Color(1, 1, 1, 0.8), "delay": 0.01 + 0.07 * k})
		Vfx.particles(n, Vector3(0, 0.15, 0), Vfx.LUMP, {"ring": r, "ring_in": r * 0.7, "amount": 34 + 22 * k, "life": 0.85, "spread": 32.0, "speed": Vector2(4, 9.5), "gravity": Vector3(0, -19, 0), "size": Vector2(0.09, 0.3), "color": Color(0.75, 0.55, 0.4), "end": Color(0.5, 0.38, 0.28), "add": 0.0, "energy": 3.0, "spin": 500.0, "delay": 0.01 + 0.06 * k})
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.SPARK, {"ring": radius * 0.9, "ring_in": radius * 0.2, "amount": 60, "life": 0.7, "spread": 30.0, "speed": Vector2(3, 9), "gravity": Vector3(0, -9, 0), "size": Vector2(0.1, 0.26), "color": color.lightened(0.4), "end": color, "energy": 5.0, "along": true, "stretch": 2.6})
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.LEAF, {"ring": radius * 0.9, "ring_in": 0.4, "amount": 34, "life": 1.5, "spread": 50.0, "speed": Vector2(2, 6), "gravity": Vector3(0, -3.5, 0), "damp": 1.0, "size": Vector2(0.15, 0.3), "color": Color(0.4, 0.55, 0.16), "end": Color(0.4, 0.08, 0.06), "add": 0.0, "energy": 1.0, "spin": 380.0})
	var mist := Vfx.smoke(n, Vector3(0, 0.25, 0), {"ring": radius * 0.95, "ring_in": 0.5, "amount": 30, "life": 1.5, "speed": Vector2(0.1, 0.5), "gravity": Vector3(0, 0.15, 0), "size": Vector2(1.0, 2.0), "lit": Color(0.22, 0.3, 0.14), "dark": Color(0.03, 0.05, 0.02), "glow": Color(color, 1.0) * 0.12, "color": Color(1, 1, 1, 0.3), "soft": true, "once": false})
	var motes := Vfx.particles(n, Vector3(0, 0.4, 0), Vfx.GLOW, {"ring": radius * 0.95, "ring_in": 0.3, "amount": 34, "life": 1.3, "spread": 25.0, "speed": Vector2(0.4, 1.4), "gravity": Vector3(0, 0.5, 0), "size": Vector2(0.06, 0.16), "color": color.lightened(0.3), "energy": 5.0, "swirl": 1.6, "soft": true, "once": false})
	for p: GPUParticles3D in [mist, motes]:
		p.create_tween().tween_property(p, "emitting", false, 0.0).set_delay(maxf(0.1, time - 1.0))
	var l := Vfx.light(n, Vector3(0, 1.0, 0), color, radius * 2.6, 12.0, 2.5, 0.5)
	l.create_tween().tween_property(l, "light_energy", 0.0, 0.4).set_delay(maxf(0.55, time - 0.4))


static func prick(parent: Node3D, at: Vector3, height: float, color: Color) -> void:
	var mid := at + Vector3(0, height * 0.4, 0)
	Vfx.particles(parent, mid, Vfx.STAR, {"amount": 2, "life": 0.16, "speed": Vector2.ZERO, "gravity": Vector3.ZERO, "size": Vector2(1.4, 2.4), "color": color.lightened(0.4), "energy": 2.5, "free": true})
	Vfx.particles(parent, mid, Vfx.CHIP, {"amount": 16, "life": 0.6, "speed": Vector2(3, 7), "gravity": Vector3(0, -15, 0), "size": Vector2(0.1, 0.24), "color": Color(0.5, 0.06, 0.07), "add": 0.0, "energy": 1.2, "spin": 600.0, "free": true})
	Vfx.particles(parent, mid, Vfx.SPARK, {"amount": 20, "life": 0.35, "speed": Vector2(4, 9), "size": Vector2(0.1, 0.24), "color": color.lightened(0.4), "energy": 5.0, "along": true, "stretch": 2.6, "free": true})


## Pahýly, ze kterých může vyrůst zahrada.
static func stub(n: Node3D, radius: float, time: float) -> void:
	var m := _bark(1.2, Color(1.0, 0.1, 0.18), 0.45, Color(1.0, 0.18, 0.3))
	Vfx.cracked(n, Vector3(0, 0.045, 0), radius * 0.8, Color(1.0, 0.2, 0.3), time, 0.0, 0.5, 0.5)
	for i in 9:
		var a := i * 2.4
		var r := radius * sqrt((i + 0.6) / 9.0) * 0.9
		var kind := i % 6
		var s := Vfx.mesh(n, _shape("thorn%d" % kind, _thorn.bind(kind)), m, Vector3(cos(a) * r, 0, sin(a) * r))
		s.rotation.y = -a
		s.scale = Vector3.ONE * (0.32 + 0.1 * (i % 3))
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.GLOW, {"ring": radius * 0.8, "amount": 10, "life": 1.8, "spread": 20.0, "speed": Vector2(0.2, 0.7), "gravity": Vector3(0, 0.2, 0), "size": Vector2(0.06, 0.13), "color": Color(1.0, 0.25, 0.35), "energy": 4.0, "swirl": 1.0, "soft": true, "once": false})


# ---------- E: svázaní ----------

static func bond(n: Node3D, color: Color, apart: float) -> void:
	vine(n, color, 1.5, true, 0.5)
	n.set_meta("apart", apart)
	var m := _bark(0.22, BLOOD, 0.8, color)
	var cuffs := []
	for side in 2:
		var cuff := Node3D.new()
		cuff.top_level = true
		n.add_child(cuff)
		for i in 3:
			var c := i
			var ring := Vfx.mesh(cuff, _shape("ring%d" % i, func() -> Mesh: return _ring_root(c)), m, Vector3(0, -0.35 + 0.35 * i, 0))
			ring.rotation = Vector3(0.18 * (i - 1), i * 2.0, 0.14 * (1 - i))
			ring.scale = Vector3(1.1, 0.2, 1.1)
			ring.create_tween().tween_property(ring, "scale", Vector3(0.52, 0.9, 0.52), 0.2).set_delay(0.05 * i).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		Vfx.particles(cuff, Vector3.ZERO, Vfx.SPARK, {"amount": 26, "life": 0.5, "speed": Vector2(2, 6), "size": Vector2(0.1, 0.24), "color": color.lightened(0.3), "energy": 5.0, "along": true, "stretch": 2.6, "delay": 0.15})
		Vfx.particles(cuff, Vector3.ZERO, Vfx.LEAF, {"amount": 14, "life": 1.0, "speed": Vector2(1, 4), "gravity": Vector3(0, -3, 0), "size": Vector2(0.14, 0.28), "color": Color(0.34, 0.5, 0.14), "end": Color(0.4, 0.07, 0.08), "add": 0.0, "energy": 1.0, "spin": 400.0, "delay": 0.1})
		Vfx.light(cuff, Vector3.ZERO, color, 3.5, 1.2, 0.0, 0.5)
		for i in 4:                                   # kořeny ze země kolem nohou
			var c := i
			var arm := Vfx.mesh(cuff, _shape("coil%d" % i, func() -> Mesh: return _coil(2.4 + 0.5 * (c % 3), 0.55 + 0.2 * (c % 3))), m, Vector3(0, -1.1, 0))
			arm.rotation.y = TAU * i / 4.0
			arm.scale = Vector3(1.0, 0.05, 1.0)
			arm.create_tween().tween_property(arm, "scale", Vector3(0.62, 1.35, 0.62), 0.2).set_delay(0.03 * i).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		cuffs.append(cuff)
	n.set_meta("cuffs", cuffs)


static func snap(parent: Node3D, a: Vector3, b: Vector3, color: Color) -> void:
	var mid := (a + b) * 0.5
	var half := a.distance_to(b) * 0.5
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = mid
	if half > 0.1:
		pivot.basis = Basis.looking_at(b - a)
	var box := Vector3(0.12, 0.12, half)
	Vfx.particles(pivot, Vector3.ZERO, Vfx.CHIP, {"box": box, "amount": 90, "life": 1.0, "speed": Vector2(3, 10), "gravity": Vector3(0, -16, 0), "size": Vector2(0.12, 0.42), "color": Color(0.9, 0.62, 0.4), "end": Color(0.6, 0.4, 0.25), "add": 0.0, "energy": 3.0, "spin": 700.0})
	Vfx.particles(pivot, Vector3.ZERO, Vfx.SPARK, {"box": box, "amount": 80, "life": 0.5, "speed": Vector2(4, 12), "size": Vector2(0.12, 0.32), "color": Color(1.0, 0.5, 0.45), "end": color, "energy": 6.0, "along": true, "stretch": 3.0})
	Vfx.smoke(pivot, Vector3.ZERO, {"box": box, "amount": 26, "life": 0.9, "speed": Vector2(0.5, 2.5), "size": Vector2(1.0, 2.2), "lit": Color(0.8, 0.68, 0.58), "dark": Color(0.3, 0.22, 0.2), "color": Color(1, 1, 1, 0.75)})
	pivot.create_tween().tween_interval(1.8).finished.connect(pivot.queue_free)
	Vfx.shock(parent, Vector3(mid.x, a.y - 1.0, mid.z), 3.4, color, 0.4, 1.7)
	_fading_light(parent, mid, color, 8.0, 7.0, 0.35)


# ---------- R: hladová zahrada ----------

## Okvětní lístek: roste vzhůru, ohne se ven a na konci se stočí. inner je menší a stojatější.
static func _petal(wide: float, long: float, curl: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := Vector3.ZERO
	var rows := 16
	var cols := 8
	for i in rows + 1:
		var t := float(i) / rows
		var a := 0.15 + curl * pow(t, 1.5)
		if i > 0:
			at += Vector3(0, cos(a), sin(a)) * long / rows
		var out := Vector3(0, -sin(a), cos(a))
		var w := wide * (0.28 + 0.72 * sin(PI * pow(t, 0.75) * 0.93)) * (1.0 - pow(t, 7.0))
		for j in cols + 1:
			var x := j * 2.0 / cols - 1.0
			var frill := 0.05 * sin(t * 21.0 + x * 2.0) * absf(x) * t
			st.set_uv(Vector2(x * 0.5 + 0.5, t))
			st.add_vertex(at + Vector3(x * w, 0, 0) - out * (w * 0.42 * x * x - 0.05 * exp(-x * x * 30.0)) + out * frill)
	for i in rows:
		for j in cols:
			var v := i * (cols + 1) + j
			for q: int in [v, v + 1, v + cols + 1, v + 1, v + cols + 2, v + cols + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


static func _stem() -> ArrayMesh:
	var st := SurfaceTool.new()
	for i in 5:
		var a := TAU * i / 5.0
		var pts := []
		for k in 7:
			var t := k / 6.0
			var b := a + t * 3.4
			var r := lerpf(0.75, 0.13, pow(t, 0.45)) + 0.1 * t * t
			pts.append(Vector3(cos(b) * r, -0.3 + 2.35 * t, sin(b) * r))
		st.append_from(Vfx.root(pts, [0.2, 0.19, 0.17, 0.15, 0.14, 0.13, 0.12], 8, 4), 0, Transform3D())
	for i in 7:                                     # kořeny rozlezlé po zemi
		var a := TAU * i / 7.0 + 0.2
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-sin(a), 0, cos(a)) * (0.35 if i % 2 else -0.3)
		st.append_from(Vfx.root([o * 0.35 + Vector3(0, 0.35, 0), o * 0.8 + Vector3(0, 0.2, 0), o * 1.35 + s + Vector3(0, 0.12, 0), o * 1.9 + s * 0.4 + Vector3(0, -0.12, 0)], [0.18, 0.15, 0.09, 0.01], 7, 4), 0, Transform3D())
	return st.commit()


static func _teeth() -> ArrayMesh:
	var st := SurfaceTool.new()
	for ring: Array in [[14, 0.36, 0.5, 0.06], [9, 0.24, 0.36, 0.0]]:
		for i: int in ring[0]:
			var a: float = TAU * i / ring[0]
			var o := Vector3(cos(a), 0, sin(a))
			var h: float = ring[2] * (0.8 + 0.35 * fposmod(i * 0.618, 1.0))
			st.append_from(Vfx.root([o * ring[1] + Vector3(0, -0.05, 0), o * (ring[1] + ring[3] + 0.05) + Vector3(0, h * 0.5, 0), o * (ring[1] - 0.12) + Vector3(0, h, 0)], [0.065, 0.05, 0.002], 6, 3), 0, Transform3D())
	return st.commit()


static func flower(n: Node3D, color: Color, time: float) -> void:
	n.rotation.y = randf() * TAU
	Vfx.cracked(n, Vector3(0, 0.055, 0), 3.4, Color(1.0, 0.08, 0.14), time, 0.0, 1.3, 0.4)
	Vfx.shock(n, Vector3(0, 0.12, 0), 4.6, color, 0.5, 1.8)
	Vfx.smoke(n, Vector3(0, 0.3, 0), {"ring": 1.3, "ring_in": 0.2, "amount": 46, "life": 1.3, "spread": 55.0, "speed": Vector2(1.5, 5), "out": 2.4, "size": Vector2(1.3, 3.0), "lit": Color(0.78, 0.66, 0.56), "dark": Color(0.28, 0.2, 0.2), "color": Color(1, 1, 1, 0.85)})
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.LUMP, {"ring": 1.0, "amount": 70, "life": 1.1, "spread": 38.0, "speed": Vector2(5, 13), "gravity": Vector3(0, -20, 0), "size": Vector2(0.1, 0.42), "color": Color(0.75, 0.55, 0.4), "end": Color(0.5, 0.38, 0.28), "add": 0.0, "energy": 3.0, "spin": 500.0})
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.SPARK, {"ring": 0.8, "amount": 70, "life": 0.8, "spread": 45.0, "speed": Vector2(5, 13), "gravity": Vector3(0, -11, 0), "size": Vector2(0.12, 0.34), "color": color.lightened(0.45), "end": color, "energy": 6.0, "along": true, "stretch": 2.8})
	var all := Node3D.new()
	all.name = "Bloom"
	n.add_child(all)
	Vfx.mesh(all, _shape("stem", _stem), _bark(0.35, BLOOD, 0.95, color))
	var head := Node3D.new()
	head.position.y = 1.95
	all.add_child(head)
	var skin := Vfx.shader("kvet", {"glow": color.lerp(DARK, 0.35), "heat": 0.35, "wilt": 0.0})
	var teeth := StandardMaterial3D.new()
	teeth.albedo_color = Color(0.86, 0.78, 0.6)
	teeth.roughness = 0.25
	teeth.emission_enabled = true
	teeth.emission = Color(0.35, 0.05, 0.08)
	for ring: Array in [[8, 0.72, 2.05, 1.75, 0.42, 0.3], [6, 0.5, 1.35, 1.0, 0.12, 0.24]]:
		var w: float = ring[1]
		var l: float = ring[2]
		var c: float = ring[3]
		var shape := _shape("petal%d" % int(ring[0]), func() -> Mesh: return _petal(w, l, c))
		for i: int in ring[0]:
			var a: float = TAU * (i + 0.5 * (ring[0] % 4) * 0.5) / ring[0]
			var arm := Vfx.mesh(head, shape, skin, Vector3(sin(a), 0, cos(a)) * ring[5])
			arm.rotation = Vector3(-0.95, a, 0)
			arm.scale = Vector3(0.45, 0.8, 0.8)
			var open: float = ring[4] + 0.1 * sin(i * 2.7)
			var t := arm.create_tween()
			t.tween_property(arm, "rotation:x", open, 0.34).set_delay(0.2 + 0.018 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.parallel().tween_property(arm, "scale", Vector3.ONE, 0.3).set_delay(0.18)
			t.tween_property(arm, "rotation:x", open - 0.42, 0.09).set_delay(0.02)         # sklapnutí při výpadu
			t.tween_property(arm, "rotation:x", open + 0.1, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var maw := ShaderMaterial.new()
	maw.shader = load("res://shaders/dark_sphere.gdshader")
	var throat := SphereMesh.new()
	throat.radius = 0.34
	throat.height = 0.5
	Vfx.mesh(head, throat, maw, Vector3(0, 0.12, 0), false)
	Vfx.mesh(head, _shape("teeth", _teeth), teeth, Vector3(0, 0.22, 0))
	Vfx.particles(head, Vector3(0, 0.5, 0), Vfx.GLOW, {"amount": 50, "life": 1.5, "ball": 0.6, "spread": 70.0, "speed": Vector2(0.6, 2.4), "gravity": Vector3(0, 0.4, 0), "size": Vector2(0.06, 0.18), "color": Color(1.0, 0.7, 0.35), "end": color, "energy": 5.0, "swirl": 2.2, "soft": true, "once": false})
	Vfx.particles(head, Vector3(0, 0.4, 0), Vfx.PETAL, {"amount": 26, "life": 1.7, "ball": 0.7, "spread": 80.0, "speed": Vector2(2, 5.5), "gravity": Vector3(0, -2.6, 0), "damp": 1.5, "size": Vector2(0.18, 0.36), "color": Color(0.75, 0.06, 0.12), "end": Color(0.3, 0.02, 0.1), "add": 0.0, "energy": 1.1, "spin": 260.0, "delay": 0.28})
	Vfx.light(head, Vector3(0, 0.9, 0), color, 7.0, 5.0, 1.0, 0.7)
	all.scale = Vector3(0.5, 0.04, 0.5)
	var t := all.create_tween()
	t.tween_property(all, "scale", Vector3.ONE * 1.05, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(maxf(0.1, time - 0.95))
	t.tween_property(skin, "shader_parameter/wilt", 1.0, 0.4)
	t.parallel().tween_property(skin, "shader_parameter/heat", 0.0, 0.3)
	t.tween_property(all, "scale", Vector3(0.7, 0.03, 0.7), 0.26).set_ease(Tween.EASE_IN)
	var sway := head.create_tween().set_loops()
	sway.tween_property(head, "rotation", Vector3(0.09, 0, 0.07), 0.55).set_trans(Tween.TRANS_SINE)
	sway.tween_property(head, "rotation", Vector3(-0.08, 0, -0.06), 0.55).set_trans(Tween.TRANS_SINE)


static func lash_hit(parent: Node3D, at: Vector3, radius: float, height: float, color: Color) -> void:
	hook_hit(parent, at, radius, height, 1.0, color)
	Vfx.particles(parent, at + Vector3(0, height * 0.5, 0), Vfx.PETAL, {"amount": 26, "life": 1.3, "speed": Vector2(2, 6), "gravity": Vector3(0, -3, 0), "damp": 1.5, "size": Vector2(0.18, 0.34), "color": Color(0.8, 0.07, 0.14), "end": Color(0.3, 0.02, 0.1), "add": 0.0, "energy": 1.1, "spin": 300.0, "free": true})


static func seedling(n: Node3D, radius: float, color: Color) -> void:
	Vfx.cracked(n, Vector3(0, 0.05, 0), radius, color, 60.0, 0.8, 0.8, 0.6)
	Vfx.mesh(n, _shape("sprout", func() -> Mesh:
		return Vfx.root([Vector3(0, -0.1, 0), Vector3(0.05, 0.35, 0.02), Vector3(-0.04, 0.7, 0), Vector3(0.1, 1.0, 0.05), Vector3(0.24, 1.05, 0.1)], [0.16, 0.1, 0.07, 0.05, 0.01], 8, 4)), _bark(1.0, Color(0.2, 0.5, 0.1), 0.4, color))
	Vfx.particles(n, Vector3(0, 0.5, 0), Vfx.GLOW, {"ring": radius * 0.7, "amount": 20, "life": 1.8, "spread": 20.0, "speed": Vector2(0.3, 1.0), "gravity": Vector3(0, 0.2, 0), "size": Vector2(0.06, 0.15), "color": color, "energy": 4.0, "swirl": 1.4, "soft": true, "once": false})
