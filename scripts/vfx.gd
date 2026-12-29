class_name Vfx
## Stavebnice efektů: kouř, jiskry, lístky, rozlámaná zem, tlaková vlna a kořeny se skutečnou kůrou.

const GLOW := Vector2(0, 0)           ## políčka v assets/efekty/castice.png
const SPARK := Vector2(1, 0)
const STAR := Vector2(2, 0)
const RING := Vector2(3, 0)
const LEAF := Vector2(0, 1)
const PETAL := Vector2(1, 1)
const CHIP := Vector2(2, 1)
const LUMP := Vector2(3, 1)

static var _tex := {}
static var _quad: QuadMesh
static var _flat: PlaneMesh


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://assets/efekty/%s.png" % name)
	return _tex[name]


static func shader(name: String, o := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	match name:
		"dym": m.set_shader_parameter("sheet", tex("dym"))
		"castice": m.set_shader_parameter("sheet", tex("castice"))
		"zem": m.set_shader_parameter("cracks", tex("praskliny"))
		"kura", "upon", "kamen":
			m.set_shader_parameter("bark", tex("kura"))
			m.set_shader_parameter("bark_n", tex("kura-n"))
	if name != "dym" and name != "castice":
		m.set_shader_parameter("flow", tex("proud"))
	if name in ["ohon", "kotouc", "voda", "kupole", "sklon", "zem", "hradba"]:
		m.set_shader_parameter("fade", 1.0)               # jinak ho tween nenajde
	for k: String in o:
		m.set_shader_parameter(k, o[k])
	return m


static func _curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p: Vector2 in points:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t


static func _fade(points: Array, colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(points)
	g.colors = PackedColorArray(colors)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


## Hejno částic. o: amount, life, speed, spread, dir, gravity, size, color, end (barva na konci), energy, add, along, stretch,
## spin, damp, box / ring / ball (kde vznikají), burst (vše naráz), local, rise (křivka velikosti), delay.
static func particles(parent: Node3D, at: Vector3, cell: Vector2, o := {}) -> GPUParticles3D:
	var m := shader("castice", {"cell": cell, "add": o.get("add", 1.0), "energy": o.get("energy", 2.0), "along": o.get("along", false), "stretch": o.get("stretch", 1.0)})
	return _cloud(parent, at, m, o, [Vector2(0, 0.6), Vector2(0.12, 1), Vector2(1, 0)])


static func smoke(parent: Node3D, at: Vector3, o := {}) -> GPUParticles3D:
	var m := shader("dym", {"lit": o.get("lit", Color(0.52, 0.45, 0.4)), "dark": o.get("dark", Color(0.13, 0.1, 0.1)), "glow": o.get("glow", Color(0, 0, 0, 0))})
	return _cloud(parent, at, m, {"spin": 25.0, "damp": 3.0, "gravity": Vector3(0, 0.5, 0)}.merged(o, true), [Vector2(0, 0.35), Vector2(0.25, 0.75), Vector2(1, 1)])


static func _cloud(parent: Node3D, at: Vector3, m: Material, o: Dictionary, size_curve: Array) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var q := ParticleProcessMaterial.new()
	var life: float = o.get("life", 0.8)
	var speed: Vector2 = o.get("speed", Vector2(1, 4))
	var size: Vector2 = o.get("size", Vector2(0.15, 0.4))
	q.direction = o.get("dir", Vector3.UP)
	q.spread = o.get("spread", 180.0)
	q.flatness = o.get("flat", 0.0)
	q.initial_velocity_min = speed.x
	q.initial_velocity_max = speed.y
	q.gravity = o.get("gravity", Vector3(0, -6, 0))
	q.scale_min = size.x
	q.scale_max = size.y
	q.scale_curve = _curve(o.get("rise", size_curve))
	var spin: float = o.get("spin", 0.0)
	q.angle_min = -180.0
	q.angle_max = 180.0
	q.angular_velocity_min = -spin
	q.angular_velocity_max = spin
	q.damping_min = o.get("damp", 0.0)
	q.damping_max = o.get("damp", 0.0)
	q.radial_velocity_min = o.get("out", 0.0)
	q.radial_velocity_max = o.get("out", 0.0)
	q.lifetime_randomness = 0.45
	q.particle_flag_align_y = o.get("along", false)
	if o.has("swirl"):
		q.turbulence_enabled = true
		q.turbulence_noise_strength = o["swirl"]
		q.turbulence_noise_scale = 2.2
		q.turbulence_influence_min = 0.08
		q.turbulence_influence_max = 0.25
	if o.has("ring"):
		q.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		q.emission_ring_axis = Vector3.UP
		q.emission_ring_radius = o["ring"]
		q.emission_ring_inner_radius = o.get("ring_in", 0.0)
		q.emission_ring_height = o.get("tall", 0.1)
		q.emission_ring_cone_angle = 90.0
	elif o.has("box"):
		q.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		q.emission_box_extents = o["box"]
	elif o.has("ball"):
		q.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		q.emission_sphere_radius = o["ball"]
	var c: Color = o.get("color", Color.WHITE)
	var e: Color = o.get("end", Color(c, 0.0))
	q.color_ramp = _fade([0.0, 0.08, 0.6, 1.0], [Color(c, 0.0 if o.get("soft", false) else c.a), c, c.lerp(e, 0.4), Color(e, 0.0)])
	if _quad == null:
		_quad = QuadMesh.new()
	p.process_material = q
	p.draw_pass_1 = _quad
	p.material_override = m
	p.amount = o.get("amount", 24)
	p.lifetime = life
	p.one_shot = o.get("once", true)
	p.explosiveness = o.get("burst", 0.92 if p.one_shot else 0.0)
	p.local_coords = o.get("local", false)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-16, -6, -16), Vector3(32, 20, 32))
	p.position = at
	p.emitting = not o.has("delay")
	parent.add_child(p)
	if o.has("delay"):
		p.create_tween().tween_property(p, "emitting", true, 0.0).set_delay(o["delay"])
	if o.get("free", false):
		p.create_tween().tween_interval(life * 1.5 + o.get("delay", 0.0) + 0.2).finished.connect(p.queue_free)
	return p


static func _ground(parent: Node3D, at: Vector3, radius: float, m: ShaderMaterial) -> MeshInstance3D:
	if _flat == null:
		_flat = PlaneMesh.new()
		_flat.size = Vector2(2, 2)
	var i := MeshInstance3D.new()
	i.mesh = _flat
	i.material_override = m
	i.position = at
	i.scale = Vector3.ONE * radius
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(i)
	return i


## Zem popraská od středu ven, rozžhaví se a pomalu vychladne.
static func cracked(parent: Node3D, at: Vector3, radius: float, color: Color, time: float, edge := 0.0, hot := 1.0, keep := 0.25) -> MeshInstance3D:
	var m := shader("zem", {"color": color, "grow": 0.0, "heat": hot * 1.6, "fade": 1.0, "edge": edge})
	var i := _ground(parent, at, radius, m)
	i.rotation.y = randf() * TAU
	var t := i.create_tween()
	t.tween_property(m, "shader_parameter/grow", 1.2, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(m, "shader_parameter/heat", hot * keep, minf(1.4, time * 0.6)).set_delay(0.15).set_ease(Tween.EASE_OUT)
	t.tween_interval(maxf(0.0, time - 0.6 - minf(1.4, time * 0.6)))
	t.tween_property(m, "shader_parameter/fade", 0.0, 0.5)
	return i


static func shock(parent: Node3D, at: Vector3, radius: float, color: Color, time := 0.5, energy := 3.0) -> void:
	var m := shader("vlna", {"color": color, "energy": energy, "progress": 0.04, "seed": randf()})
	var i := _ground(parent, at, radius, m)
	var t := i.create_tween()
	t.tween_property(m, "shader_parameter/progress", 1.0, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_callback(i.queue_free)


static func light(parent: Node3D, at: Vector3, color: Color, reach: float, peak: float, rest := 0.0, time := 0.4) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.light_energy = peak
	l.position = at
	parent.add_child(l)
	l.create_tween().tween_property(l, "light_energy", rest, time).set_ease(Tween.EASE_OUT)
	return l


## Kořen podél bodů s danými tloušťkami. UV pro kůru, UV2.x = jak daleko ke špičce.
static func root(points: Array, radii: Array, sides := 9, fine := 4) -> ArrayMesh:
	var pts: Array[Vector3] = []
	var rad: Array[float] = []
	var n := points.size()
	for i in n - 1:
		for j in fine:
			var t := float(j) / fine
			pts.append((points[i] as Vector3).cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, n - 1)], t))
			rad.append(lerpf(radii[i], radii[i + 1], t))
	pts.append(points[n - 1])
	rad.append(radii[n - 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3.ZERO
	var way := 0.0
	var turns := maxf(1.0, roundf(radii.max() * 4.0))
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i == 0:
			side = t.cross(Vector3.RIGHT if absf(t.x) < 0.8 else Vector3.FORWARD).normalized()
		else:
			way += pts[i].distance_to(pts[i - 1])
			side = (side - t * side.dot(t)).normalized()
		var up := side.cross(t)
		for j in sides + 1:
			var a := TAU * j / sides
			var knot := 1.0 + 0.13 * sin(a * 3.0 + way * 5.0) + 0.08 * sin(a * 5.0 - way * 9.0)
			var o := side * cos(a) + up * sin(a)
			st.set_normal(o)
			st.set_uv(Vector2(turns * j / sides, way * 0.8))
			st.set_uv2(Vector2(float(i) / (pts.size() - 1), 0))
			st.add_vertex(pts[i] + o * rad[i] * knot)
	for i in pts.size() - 1:
		for j in sides:
			var v := i * (sides + 1) + j
			for x: int in [v, v + sides + 1, v + 1, v + 1, v + sides + 1, v + sides + 2]:
				st.add_index(x)
	st.generate_tangents()
	return st.commit()


static func mesh(parent: Node3D, shape: Mesh, m: Material, at := Vector3.ZERO, shade := true) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = shape
	i.material_override = m
	i.position = at
	if not shade:
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(i)
	return i
