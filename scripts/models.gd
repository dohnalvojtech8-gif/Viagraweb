class_name Models
## Dočasné modely poskládané z jednoduchých tvarů. Finální je časem nahradí.

const TEAM := [Color(0.25, 0.62, 1.0), Color(1.0, 0.25, 0.2), Color(0.85, 0.75, 0.55)]

static var _baked := {}
const RED_GLOW := Color(1.0, 0.12, 0.2)
const BLUE_GLOW := Color(0.2, 0.55, 1.0)
const GOLD := Color(0.75, 0.55, 0.24)


static func mat(color: Color, rough := 0.8, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


static func add(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO, rot := Vector3.ZERO, node_name := "") -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = material
	i.position = at
	i.rotation = rot
	if node_name != "":
		i.name = node_name
	parent.add_child(i)
	return i


static func pivot(parent: Node3D, node_name: String, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = at
	parent.add_child(n)
	return n


static func sphere(r: float, squash := 1.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0 * squash
	m.radial_segments = 20
	m.rings = 10
	return m


static func prism(top: float, bottom: float, h: float, sides := 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = sides
	m.rings = 1
	return m


static func box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


## Trubka proměnlivé tloušťky podél křivky (roh, rukávy, stíny).
static func tube(points: Array, radii: Array, sides := 10) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := points.size()
	for i in n:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[mini(i + 1, n - 1)]
		var t := (b - a).normalized()
		var side := t.cross(Vector3.RIGHT if absf(t.x) < 0.9 else Vector3.UP).normalized()
		var up := side.cross(t)
		for j in sides + 1:
			var ang := TAU * j / sides
			var nrm := side * cos(ang) + up * sin(ang)
			st.set_normal(nrm)
			st.add_vertex(points[i] + nrm * radii[i])
	for i in n - 1:
		for j in sides:
			var k := i * (sides + 1) + j
			for v: int in [k, k + sides + 1, k + 1, k + 1, k + sides + 1, k + sides + 2]:
				st.add_index(v)
	return st.commit()


## Rotační těleso s řasením a potrhaným dolním okrajem (roucho).
static func robe(profile: Array, folds: int, fold_depth: float, ragged: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 56
	var rows := profile.size()
	for i in rows:
		var p: Vector2 = profile[i]
		var low := float(rows - 1 - i) / (rows - 1)
		for j in sides + 1:
			var ang := TAU * j / sides
			var r := p.x * (1.0 + sin(ang * folds) * fold_depth * low)
			var y := p.y
			if i == 0:
				y += (sin(ang * 13.0) * 0.5 + sin(ang * 29.0 + 1.0) * 0.5) * ragged
			st.add_vertex(Vector3(sin(ang) * r, y, cos(ang) * r * 0.86))
	for i in rows - 1:
		for j in sides:
			var k := i * (sides + 1) + j
			for v: int in [k, k + sides + 1, k + 1, k + 1, k + sides + 1, k + sides + 2]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()


## Spojí díly pod uzlem do jedné sítě, aby se velké množství jednotek kreslilo rychle.
## Podle klíče se výsledek použije pro všechny stejné jednotky.
static func bake(node: Node3D, key: String) -> void:
	if not _baked.has(key):
		var by_material := {}
		_collect(node, Transform3D.IDENTITY, by_material)
		var mesh: ArrayMesh = null
		var i := 0
		for m: Material in by_material:
			mesh = (by_material[m] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(i, m)
			i += 1
		_baked[key] = mesh
	for c in node.get_children():
		node.remove_child(c)
		c.free()
	var out := MeshInstance3D.new()
	out.mesh = _baked[key]
	node.add_child(out)


static func _collect(node: Node3D, at: Transform3D, into: Dictionary) -> void:
	for c: Node3D in node.get_children():
		var t := at * c.transform
		if c is MeshInstance3D:
			var m: Material = c.material_override
			if not into.has(m):
				into[m] = SurfaceTool.new()
				into[m].begin(Mesh.PRIMITIVE_TRIANGLES)
			var mesh: Mesh = c.mesh
			for i in mesh.get_surface_count():
				into[m].append_from(mesh, i, t)
		_collect(c, t, into)


# --- Dark Horn ---

static func dress_dark_horn(h: Hero) -> void:
	var enemy := h.team == 1
	var cloth := mat(Color(0.085, 0.065, 0.17) if not enemy else Color(0.19, 0.045, 0.075), 0.75)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.rim_enabled = true
	cloth.rim = 0.7
	var cape := mat(Color(0.13, 0.10, 0.26) if not enemy else Color(0.28, 0.06, 0.09), 0.7)
	cape.cull_mode = BaseMaterial3D.CULL_DISABLED
	cape.rim_enabled = true
	var gold := mat(GOLD, 0.35, 0.8)
	gold.emission_enabled = true
	gold.emission = GOLD
	gold.emission_energy_multiplier = 0.25
	var skin := mat(Color(0.72, 0.66, 0.70), 0.6)
	var black := mat(Color(0.035, 0.025, 0.05), 0.35, 0.3)
	var shade := mat(Color(0.025, 0.012, 0.045, 0.82), 1.0)
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var root := Node3D.new()
	root.name = "Model"
	root.rotation.y = atan2(-h.facing.x, -h.facing.y)
	h.add_child(root)
	h.model = root
	var body := pivot(root, "Body", Vector3(0, 0.32, 0))

	add(body, robe([Vector2(0.66, 0.12), Vector2(0.58, 0.35), Vector2(0.47, 0.75), Vector2(0.36, 1.1),
		Vector2(0.29, 1.35), Vector2(0.33, 1.6), Vector2(0.36, 1.8), Vector2(0.2, 1.95)], 11, 0.10, 0.17), cloth)
	add(body, robe([Vector2(0.52, 1.5), Vector2(0.47, 1.68), Vector2(0.37, 1.86), Vector2(0.15, 1.98)], 7, 0.08, 0.09), cape)
	var belt := TorusMesh.new()
	belt.inner_radius = 0.27
	belt.outer_radius = 0.35
	add(body, belt, black, Vector3(0, 1.32, 0))
	# Zlatý pruh s kameny vpředu
	add(body, box(0.24, 1.25, 0.03), gold, Vector3(0, 0.93, -0.43), Vector3(-0.2, 0, 0))
	add(body, box(0.18, 1.2, 0.04), cloth, Vector3(0, 0.93, -0.435), Vector3(-0.2, 0, 0))
	for i in 4:
		var gem := add(body, sphere(0.045), mat(BLUE_GLOW.lerp(RED_GLOW, i / 3.0), 0.3, 0.0, 2.5),
			Vector3(0, 0.5 + i * 0.27, -0.55 + i * 0.056))
		gem.scale = Vector3(0.8, 1.3, 0.6)

	# Hlava, kápě a roh
	add(body, sphere(0.17, 1.2), skin, Vector3(0, 2.14, -0.03))
	var hood := robe([Vector2(0.29, 1.9), Vector2(0.27, 2.08), Vector2(0.25, 2.25), Vector2(0.17, 2.4), Vector2(0.03, 2.46)], 3, 0.04, 0.03)
	add(body, hood, cape, Vector3(0, 0, 0.09))
	for s: float in [-1.0, 1.0]:
		add(body, sphere(0.028), mat(BLUE_GLOW if s < 0.0 else RED_GLOW, 0.3, 0.0, 5.0), Vector3(0.065 * s, 2.17, -0.2))
	add(body, tube([Vector3(0, 2.28, -0.15), Vector3(0, 2.42, -0.27), Vector3(0, 2.6, -0.33), Vector3(0, 2.8, -0.3), Vector3(0, 2.98, -0.2)],
		[0.075, 0.066, 0.05, 0.03, 0.004]), black)

	# Holé ruce: pravá červená, levá modrá
	for s: float in [-1.0, 1.0]:
		var arm := pivot(body, "ArmR" if s > 0.0 else "ArmL", Vector3(0.33 * s, 1.72, 0))
		arm.rotation = Vector3(0.45, 0, 0.42 * s)
		add(arm, tube([Vector3.ZERO, Vector3(0, -0.3, 0), Vector3(0, -0.55, -0.02)], [0.11, 0.14, 0.21]), cloth)
		add(arm, tube([Vector3(0, -0.45, 0), Vector3(0, -0.78, -0.02)], [0.055, 0.045]), black)
		add(arm, sphere(0.075), black, Vector3(0, -0.82, -0.02))
		var color := RED_GLOW if s > 0.0 else BLUE_GLOW
		var glow := pivot(arm, "Glow", Vector3(0, -0.93, -0.03))
		add(glow, sphere(0.1), mat(color, 0.3, 0.0, 4.0))
		var halo := mat(Color(color, 0.22), 1.0)
		halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		add(glow, sphere(0.2), halo).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Stíny, které ho nesou
	var wisps := pivot(body, "Wisps", Vector3(0, 0.35, 0))
	for i in 9:
		var a := TAU * i / 9.0
		var out := Vector3(sin(a), 0, cos(a))
		var w := pivot(wisps, "Wisp%d" % i, out * 0.34)
		add(w, tube([Vector3.ZERO, out * 0.14 + Vector3(0, -0.22, 0), out * 0.3 + Vector3(0, -0.42, 0.05), out * 0.62 + Vector3(0, -0.5, 0.12)],
			[0.17, 0.14, 0.08, 0.0]), shade).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Podoba při Pohlcení
	var form := Node3D.new()
	form.name = "ShadowForm"
	form.visible = false
	h.add_child(form)
	for i in 5:
		var a := TAU * i / 5.0
		var o := Vector3(sin(a), 0, cos(a))
		var o2 := Vector3(sin(a + 1.0), 0, cos(a + 1.0))
		add(form, tube([o * 0.1 + Vector3(0, 0.3, 0), o * 0.45 + Vector3(0, 0.6, 0), o2 * 0.8 + Vector3(0, 0.45, 0), o2 * 1.1 + Vector3(0, 0.2, 0)],
			[0.24, 0.2, 0.1, 0.0]), shade)
	add(form, sphere(0.3), mat(Color(0.35, 0.15, 0.7), 0.4, 0.0, 1.6), Vector3(0, 0.55, 0))


# --- Miniony ---

static func dress_minion(m: Minion) -> void:
	if m.type in ["melee", "caster"]:
		VojakPose.dress(m)
		return
	var glow := mat(TEAM[m.team], 0.4, 0.0, 2.2)
	var shell := mat(Color(0.16, 0.22, 0.34) if m.team == 0 else Color(0.34, 0.14, 0.14), 0.6, 0.25)
	var dark := mat(Color(0.07, 0.07, 0.1), 0.8)
	var root := Node3D.new()
	root.rotation.y = atan2(-m.facing.x, -m.facing.y)
	m.add_child(root)
	m.model = root
	var b := pivot(root, "Body")
	match m.type:
		"melee":
			add(b, prism(0.3, 0.2, 0.55, 6), shell, Vector3(0, 0.5, 0))
			add(b, sphere(0.19), dark, Vector3(0, 0.92, 0))
			add(b, box(0.24, 0.06, 0.06), glow, Vector3(0, 0.94, -0.17))
			for s: float in [-1.0, 1.0]:
				add(b, sphere(0.15), shell, Vector3(0.32 * s, 0.76, 0))
				add(b, prism(0.07, 0.09, 0.3, 6), dark, Vector3(0.12 * s, 0.14, 0))
			add(b, prism(0.0, 0.08, 0.65, 4), glow, Vector3(0.4, 0.62, -0.32), Vector3(-1.2, 0, 0))
			add(b, prism(0.26, 0.26, 0.06, 6), shell, Vector3(-0.38, 0.6, -0.22), Vector3(PI / 2, 0, 0))
		"caster":
			add(b, prism(0.1, 0.34, 0.8, 8), shell, Vector3(0, 0.42, 0))
			add(b, prism(0.02, 0.24, 0.42, 8), dark, Vector3(0, 1.02, 0))
			add(b, sphere(0.05), glow, Vector3(0.06, 0.93, -0.18))
			add(b, sphere(0.05), glow, Vector3(-0.06, 0.93, -0.18))
			add(b, prism(0.03, 0.03, 1.1, 5), dark, Vector3(0.36, 0.6, -0.1))
			add(b, sphere(0.12), glow, Vector3(0.36, 1.2, -0.1))
		"siege":
			add(b, box(0.8, 0.42, 1.1), shell, Vector3(0, 0.55, 0))
			add(b, box(0.6, 0.25, 0.7), dark, Vector3(0, 0.86, 0.08))
			for s: float in [-1.0, 1.0]:
				for z: float in [-0.35, 0.35]:
					add(b, prism(0.27, 0.27, 0.16, 12), dark, Vector3(0.48 * s, 0.28, z), Vector3(0, 0, PI / 2))
			add(b, prism(0.14, 0.2, 0.95, 8), shell, Vector3(0, 1.08, -0.35), Vector3(-1.15, 0, 0))
			add(b, sphere(0.15), glow, Vector3(0, 1.29, -0.8))
	bake(b, m.type + str(m.team))


# --- Džungle ---

static func dress_monster(m: Monster) -> void:
	var root := Node3D.new()
	root.rotation.y = atan2(-m.facing.x, -m.facing.y)
	m.add_child(root)
	m.model = root
	var b := pivot(root, "Body")
	match m.type:
		"small":
			_beast(b, 0.62, mat(Color(0.30, 0.31, 0.34), 0.9), mat(Color(0.85, 0.75, 0.45), 0.4, 0.0, 2.0), false)
			bake(b, "small")
		"blue", "red":
			var glow := mat(BLUE_GLOW if m.type == "blue" else RED_GLOW, 0.25, 0.0, 2.2)
			_beast(b, 1.45, mat(Color(0.17, 0.21, 0.32) if m.type == "blue" else Color(0.32, 0.16, 0.16), 0.85), glow, true)
			bake(b, m.type)
			_lamp(root, glow.albedo_color, 1.6, 5.0, 1.6)
		"wanderer":
			var shell := mat(Color(0.52, 0.66, 0.46), 0.6)
			var flesh := mat(Color(0.30, 0.42, 0.36), 0.8)
			var glow := mat(Color(0.55, 1.0, 0.7), 0.3, 0.0, 1.8)
			var dome := add(b, sphere(0.85, 0.75), shell, Vector3(0, 0.55, 0))
			dome.scale = Vector3(1, 0.85, 1.15)
			for i in 6:
				var a := TAU * i / 6.0
				add(b, prism(0.0, 0.13, 0.42, 5), glow, Vector3(sin(a) * 0.5, 1.12, cos(a) * 0.55), Vector3(cos(a) * 0.5, 0, -sin(a) * 0.5))
			for s: float in [-1.0, 1.0]:
				for z: float in [-0.55, 0.0, 0.55]:
					add(b, tube([Vector3(0.6 * s, 0.4, z), Vector3(1.05 * s, 0.55, z), Vector3(1.3 * s, 0.0, z * 1.25)], [0.14, 0.11, 0.03], 6), flesh)
				add(b, tube([Vector3(0.4 * s, 0.4, -0.8), Vector3(0.6 * s, 0.4, -1.3), Vector3(0.25 * s, 0.4, -1.6)], [0.14, 0.2, 0.03], 7), shell)
				add(b, sphere(0.07), glow, Vector3(0.18 * s, 0.75, -0.98))
			add(b, sphere(0.3), flesh, Vector3(0, 0.55, -0.85))
			bake(b, "wanderer")
		"lekron":
			_giant(b)
			_lamp(root, Color(1.0, 0.45, 0.12), 2.6, 11.0, 3.5)


static func _lamp(root: Node3D, color: Color, y: float, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	l.position.y = y
	root.add_child(l)


## Čtyřnohá bestie. Velká má na hřbetě krystaly v barvě svého posílení.
static func _beast(b: Node3D, k: float, hide: Material, glow: Material, big: bool) -> void:
	var claw := mat(Color(0.75, 0.70, 0.60), 0.5)
	add(b, tube([Vector3(0, 0.85, 0.75) * k, Vector3(0, 0.95, 0.35) * k, Vector3(0, 1.12, -0.15) * k, Vector3(0, 1.05, -0.6) * k, Vector3(0, 0.95, -0.85) * k],
		[0.12 * k, 0.36 * k, 0.48 * k, 0.33 * k, 0.2 * k], 12), hide)
	var head := add(b, sphere(0.27 * k, 0.9), hide, Vector3(0, 0.98, -0.98) * k)
	head.scale = Vector3(0.95, 0.9, 1.25)
	add(b, prism(0.1 * k, 0.17 * k, 0.32 * k, 6), hide, Vector3(0, 0.88, -1.3) * k, Vector3(-PI / 2, 0, 0))
	for s: float in [-1.0, 1.0]:
		add(b, sphere(0.045 * k), glow, Vector3(0.14 * s, 1.08, -1.24) * k)
		add(b, tube([Vector3(0.17 * s, 1.15, -0.95) * k, Vector3(0.36 * s, 1.38, -1.0) * k, Vector3(0.28 * s, 1.6, -1.25) * k], [0.07 * k, 0.055 * k, 0.005], 6), claw)
		for z: float in [-0.45, 0.48]:
			add(b, tube([Vector3(0.28 * s, 1.0, z) * k, Vector3(0.46 * s, 0.6, z - 0.05) * k, Vector3(0.40 * s, 0.32, z + 0.08) * k, Vector3(0.42 * s, 0.04, z - 0.05) * k],
				[0.2 * k, 0.16 * k, 0.09 * k, 0.12 * k], 7), hide)
			add(b, prism(0.0, 0.05 * k, 0.2 * k, 4), claw, Vector3(0.42 * s, 0.06, z - 0.2) * k, Vector3(-PI / 2, 0, 0))
	add(b, tube([Vector3(0, 0.88, 0.7) * k, Vector3(0.05, 0.95, 1.1) * k, Vector3(0.12, 1.2, 1.45) * k], [0.12 * k, 0.07 * k, 0.005], 6), hide)
	for i in 7 if big else 4:
		var z := -0.5 + i * (0.17 if big else 0.28)
		var side := (0.16 if i % 2 == 0 else -0.16) if big else 0.0
		var tall := (0.75 - absf(z) * 0.55) if big else 0.22
		add(b, prism(0.0, (0.13 if big else 0.07) * k, tall * k, 5), glow if big else claw, Vector3(side, 1.42 + tall * 0.25, z) * k, Vector3(0.3, 0, -side * 2.2))


## Lekron: kamenný obr s lávou v prasklinách a kladivem kováře.
static func _giant(b: Node3D) -> void:
	var rock := mat(Color(0.20, 0.17, 0.17), 0.95)
	var pale := mat(Color(0.31, 0.27, 0.26), 0.9)
	var iron := mat(Color(0.10, 0.09, 0.11), 0.45, 0.7)
	var lava := mat(Color(1.0, 0.36, 0.06), 0.4, 0.0, 3.0)
	for s: float in [-1.0, 1.0]:
		add(b, prism(0.55, 0.75, 1.2, 7), rock, Vector3(0.75 * s, 0.6, 0.1), Vector3(0, s, 0))
		add(b, prism(0.62, 0.55, 0.9, 6), pale, Vector3(0.68 * s, 1.5, 0.05), Vector3(0, 0.4, 0.1 * s))
	add(b, prism(1.25, 0.95, 0.9, 8), rock, Vector3(0, 2.1, 0))
	add(b, prism(1.6, 1.2, 1.3, 8), pale, Vector3(0, 3.0, -0.05), Vector3(-0.12, 0.3, 0))
	add(b, sphere(0.62), lava, Vector3(0, 2.95, -0.85))
	for i in 6:
		var a := TAU * i / 6.0
		add(b, prism(0.1, 0.22, 0.8, 5), iron, Vector3(sin(a) * 0.62, 2.95 + cos(a) * 0.62, -1.2), Vector3(0, 0, -a))
	for i in 9:
		var a := TAU * i / 9.0
		add(b, box(0.09, 0.9 + 0.3 * (i % 3), 0.06), lava, Vector3(sin(a) * 1.42, 2.9, cos(a) * 1.42), Vector3(-0.2, a, 0.3 * ((i % 3) - 1)))
	add(b, sphere(0.52, 1.1), rock, Vector3(0, 4.0, -0.35))
	add(b, box(0.85, 0.22, 0.3), pale, Vector3(0, 4.22, -0.72), Vector3(0.2, 0, 0))
	add(b, prism(0.12, 0.42, 0.7, 6), iron, Vector3(0, 3.62, -0.72), Vector3(-0.3, 0, 0))
	for s: float in [-1.0, 1.0]:
		add(b, sphere(0.1), lava, Vector3(0.2 * s, 4.05, -0.84))
		add(b, prism(0.0, 0.2, 0.9, 5), rock, Vector3(0.42 * s, 4.55, -0.2), Vector3(0, 0, -0.5 * s))
	bake(b, "lekron")
	for s: float in [-1.0, 1.0]:
		var arm := pivot(b, "ArmR" if s > 0.0 else "ArmL", Vector3(1.65 * s, 3.45, -0.1))
		add(arm, sphere(0.68), rock)
		add(arm, prism(0.0, 0.3, 0.7, 5), lava, Vector3(0.2 * s, 0.75, 0.1), Vector3(0, 0, -0.3 * s))
		add(arm, prism(0.42, 0.38, 1.1, 7), pale, Vector3(0.12 * s, -0.85, 0))
		add(arm, prism(0.35, 0.58, 1.2, 7), rock, Vector3(0.12 * s, -1.85, -0.25), Vector3(0.25, 0, 0))
		add(arm, sphere(0.55), rock, Vector3(0.12 * s, -2.55, -0.45))
		if s > 0.0:
			add(arm, prism(0.12, 0.12, 2.6, 7), iron, Vector3(0.12, -2.55, -1.0), Vector3(PI / 2, 0, 0))
			add(arm, box(1.5, 0.95, 0.95), iron, Vector3(0.12, -2.55, -2.3))
			add(arm, box(1.54, 0.18, 0.99), lava, Vector3(0.12, -2.55, -2.3))
		bake(arm, "lekron" + str(s))


# --- Stavby ---

static func dress_structure(s: Structure) -> void:
	var c: Color = TEAM[s.team]
	var stone := mat(Color(0.34, 0.38, 0.47) if s.team == 0 else Color(0.44, 0.33, 0.33), 0.85)
	var dark := mat(Color(0.13, 0.13, 0.18), 0.8)
	var gold := mat(GOLD, 0.35, 0.8)
	var glow := mat(c, 0.25, 0.0, 2.6)
	var root := Node3D.new()
	root.name = "Model"
	s.add_child(root)
	s.model = root
	var light := OmniLight3D.new()
	light.light_color = c
	light.shadow_enabled = false
	if s.kind == Unit.Kind.TOWER:
		var wall := ShaderMaterial.new()
		wall.shader = load("res://shaders/tree.gdshader")
		wall.set_shader_parameter("fog", World.seen)
		if not _baked.has("vez%d" % s.team):
			_baked["vez%d" % s.team] = Flora.tower(s.team)
		add(root, _baked["vez%d" % s.team], wall)
		for i in 4:
			var a := TAU * i / 4.0
			add(root, box(0.13, 0.95, 0.06), glow, Vector3(sin(a) * 1.05, 2.35, cos(a) * 1.05), Vector3(0, a, 0))
		_crystal(root, glow, 5.0, 0.5)
		light.position.y = 5.0
		light.omni_range = 9.0
		light.light_energy = 2.2
	elif s.kind == Unit.Kind.TOWER:
		add(root, prism(1.25, 1.45, 0.4), stone, Vector3(0, 0.2, 0))
		add(root, prism(1.0, 1.12, 0.35), dark, Vector3(0, 0.55, 0))
		add(root, prism(0.62, 0.9, 1.9), stone, Vector3(0, 1.6, 0))
		add(root, prism(0.98, 0.7, 0.28), gold, Vector3(0, 2.6, 0))
		add(root, prism(0.8, 0.92, 0.5), stone, Vector3(0, 2.95, 0))
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			var o := Vector3(sin(a), 0, cos(a))
			add(root, tube([o * 0.75 + Vector3(0, 3.0, 0), o * 1.0 + Vector3(0, 3.6, 0), o * 0.72 + Vector3(0, 4.4, 0)], [0.17, 0.14, 0.01], 6), stone)
			add(root, box(0.14, 1.1, 0.06), glow, o * 0.79 + Vector3(0, 1.6, 0), Vector3(-0.145, a, 0))
		bake(root, "tower%d" % s.team)
		_crystal(root, glow, 3.95, 0.42)
		light.position.y = 4.0
		light.omni_range = 8.0
		light.light_energy = 2.2
	else:
		add(root, prism(2.5, 2.8, 0.45), stone, Vector3(0, 0.22, 0))
		add(root, prism(1.9, 2.2, 0.45), dark, Vector3(0, 0.65, 0))
		add(root, prism(1.0, 1.5, 0.6), gold, Vector3(0, 1.1, 0))
		for i in 6:
			var a := TAU * i / 6.0
			var o := Vector3(sin(a), 0, cos(a))
			add(root, tube([o * 1.9 + Vector3(0, 0.6, 0), o * 2.35 + Vector3(0, 1.9, 0), o * 1.9 + Vector3(0, 3.3, 0), o * 1.2 + Vector3(0, 4.2, 0)],
				[0.3, 0.26, 0.16, 0.01], 7), stone)
		var orb := pivot(root, "Crystal", Vector3(0, 2.5, 0))
		orb.set_meta("y", 2.5)
		var core := ShaderMaterial.new()
		core.shader = load("res://shaders/dark_sphere.gdshader")
		core.set_shader_parameter("rim", c.lerp(Color(0.8, 0.4, 1.0), 0.45))
		add(orb, sphere(0.95), core)
		var band := TorusMesh.new()
		band.inner_radius = 1.2
		band.outer_radius = 1.27
		add(orb, band, glow, Vector3.ZERO, Vector3(0.4, 0, 0.2))
		add(orb, band, glow, Vector3.ZERO, Vector3(-0.7, 0, 0.9))
		light.position.y = 2.6
		light.omni_range = 13.0
		light.light_energy = 3.5
	root.add_child(light)


static func _crystal(root: Node3D, glow: Material, y: float, r: float) -> void:
	var n := pivot(root, "Crystal", Vector3(0, y, 0))
	n.set_meta("y", y)
	add(n, prism(0.0, r, r * 1.9, 6), glow, Vector3(0, r * 0.95, 0))
	add(n, prism(r, 0.0, r * 1.3, 6), glow, Vector3(0, -r * 0.65, 0))
