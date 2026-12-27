class_name World
extends Node3D
## Světlo, zem, les a ozdoby celé mapy.

const TILE := 25.0             ## les se kreslí po čtvercích, mimo pohled se vynechají

var fog: Texture2D
static var seen: Texture2D     ## totéž pro modely staveb
var game: Game
var _ground_material: ShaderMaterial
var _tree_material: ShaderMaterial
var _jet: Node3D
var _jet_power := 0.0
var _vent_glow := 0.0
var _bank: Array[Mesh] = []
var _beds := {}                ## [dlaždice, tvar] -> místa rostlin


func watch(g: Game) -> void:
	game = g


func build(fog_texture: Texture2D) -> void:
	fog = fog_texture
	seen = fog_texture
	_light()
	_ground()
	_forest()
	_props()
	_vent()


func _light() -> void:
	# Nízké teplé světlo zpoza zatmění a studené z druhé strany.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, -118, 0)
	sun.light_color = Color(1.0, 0.86, 0.70)
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 48.0
	sun.shadow_blur = 1.1
	add_child(sun)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-35, 60, 0)
	moon.light_color = Color(0.55, 0.62, 0.95)
	moon.light_energy = 0.75
	add_child(moon)
	# Jen na postavy, aby vystoupily ze země.
	var stage := DirectionalLight3D.new()
	stage.rotation_degrees = Vector3(-62, 12, 0)
	stage.light_color = Color(1.0, 0.95, 0.9)
	stage.light_energy = 0.9
	stage.light_cull_mask = KostraPose.LAYER
	add_child(stage)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.025, 0.06)
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.27, 0.29, 0.40)
	look.sky_horizon_color = Color(0.62, 0.42, 0.40)
	look.ground_horizon_color = Color(0.22, 0.17, 0.22)
	look.ground_bottom_color = Color(0.05, 0.05, 0.08)
	var sky := Sky.new()
	sky.sky_material = look
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_energy = 1.5
	e.ssao_enabled = true
	e.ssao_radius = 0.9
	e.ssao_intensity = 2.2
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.25
	e.tonemap_white = 5.0
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 1.15
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.32
	e.adjustment_contrast = 1.14
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)


func _ground() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(Arena.GROUND, Arena.GROUND) * 0.01
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	m.set_shader_parameter("fog", fog)
	m.set_shader_parameter("terrain", load(Nav.TERRAIN))
	m.set_shader_parameter("core", Arena.core_point(0) * 0.01)
	m.set_shader_parameter("vent", Arena.at(Arena.VENT) * 0.01)
	m.set_shader_parameter("forge", Arena.at(Arena.LEKRON) * 0.01)
	for part: Array in [["paving", "dlazba"], ["turf", "lesni-zem"], ["soil", "hlina"]]:
		m.set_shader_parameter(part[0], load("res://assets/povrchy/%s.png" % part[1]))
		m.set_shader_parameter(part[0] + "_n", load("res://assets/povrchy/%s-n.png" % part[1]))
	_ground_material = m
	var g := Models.add(self, p, m)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_tree_material = _plant_material(0.0)
	var glow := _plant_material(0.9)
	var oaks := [Flora.oak(rng), Flora.oak(rng, 1.2), Flora.oak(rng, 0.85)]
	var pines := [Flora.pine(rng), Flora.pine(rng)]
	var bushes := [Flora.bush(rng), Flora.bush(rng)]
	var grass := [Flora.tuft(rng, 13, 0.36, 0.022, 0.5), Flora.tuft(rng, 10, 0.26, 0.026, 0.7)]
	var fern := Flora.tuft(rng, 11, 0.52, 0.075, 1.0)
	var bloom := Flora.tuft(rng, 5, 0.2, 0.05, 0.8)
	var rocks := [Flora.rock(rng), Flora.rock(rng, 0.55), Flora.rock(rng, 0.9)]
	_bank = [rocks[0], rocks[1]]
	var ruins := [Flora.ruin(rng, 0), Flora.ruin(rng, 0), Flora.ruin(rng, 1), Flora.ruin(rng, 2)]
	var edge := Arena.HALF + 1500.0
	# Stromy: u cest křoviny, hlouběji vysoké stromy.
	for p in _spread(rng, 60000, 118.0, edge):
		var d := Nav.rough_distance(p)
		if d < 95.0 or (d > 450.0 and rng.randf() < 0.4):
			continue
		var mesh: Mesh
		var size: float
		if d < 190.0:
			mesh = bushes[rng.randi() % 2]
			size = rng.randf_range(0.8, 1.15)
		elif rng.randf() < 0.42:
			mesh = pines[rng.randi() % 2]
			size = rng.randf_range(0.5, 0.72) if d < 330.0 else rng.randf_range(0.8, 1.15)
		else:
			mesh = oaks[rng.randi() % 3]
			size = rng.randf_range(0.6, 0.8) if d < 330.0 else rng.randf_range(0.95, 1.35)
		_put(mesh, _tree_material, p, size, _leaf_color(p, rng), rng, true)
	# Tráva, kapradí, kvítí a kameny podél cest a pod stromy
	for p in _spread(rng, 90000, 46.0, Arena.HALF + 300.0):
		var d := Nav.rough_distance(p)
		var a := Arena.distances(p)
		if a.x < 20.0 or a.w < 40.0 or a.z < 25.0 or d > 420.0:
			continue
		if d < 0.0 and rng.randf() < 0.62:
			continue
		var roll := rng.randf()
		var c := _leaf_color(p, rng)* 0.85
		if roll < 0.8:
			_put(grass[rng.randi() % 2], _tree_material, p, rng.randf_range(0.8, 1.35), c, rng, false)
		elif roll < 0.92:
			_put(fern, _tree_material, p, rng.randf_range(0.7, 1.15), c, rng, false)
		elif roll < 0.965:
			_put(bloom, glow, p, rng.randf_range(0.8, 1.2), Color(0.25, 0.75, 1.0) if _blue(p, rng) else Color(1.0, 0.35, 0.18), rng, false)
		elif d > 10.0:
			_put(rocks[rng.randi() % 3], _tree_material, p, rng.randf_range(0.14, 0.42), Color.WHITE, rng, true)
	# Balvany a ruiny na okraji lesa
	for p in _spread(rng, 5000, 520.0, Arena.HALF):
		var d := Nav.rough_distance(p)
		if d < 70.0 or d > 170.0:
			continue
		if rng.randf() < 0.36:
			_put(ruins[rng.randi() % 4], _tree_material, p, rng.randf_range(0.85, 1.15), Color.WHITE, rng, true)
		else:
			_put(rocks[rng.randi() % 3], _tree_material, p, rng.randf_range(0.5, 0.95), Color.WHITE, rng, true)
	# Obrubníky linií
	for team in 2:
		for lane: String in Arena.LANES:
			var s := 2350.0
			while s < Arena.lane_length(lane) * 0.5:
				for side: float in [-1.0, 1.0]:
					if rng.randf() < 0.55:
						var p := Arena.lane_point(lane, team, s + rng.randf_range(-40, 40), side * (Arena.LANE_HALF + rng.randf_range(0.0, 40.0)))
						var a := Arena.distances(p)
						if minf(minf(a.y + 200.0, a.z), a.w) > 30.0:
							_put(rocks[1], _tree_material, p, rng.randf_range(0.14, 0.3), Color.WHITE, rng, true)
				s += 90.0
	_plant_all()


func _plant_material(glow: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tree.gdshader")
	m.set_shader_parameter("fog", fog)
	m.set_shader_parameter("glow", glow)
	return m


## Náhodná místa, která od sebe mají aspoň danou vzdálenost.
func _spread(rng: RandomNumberGenerator, tries: int, gap: float, edge: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var near := {}
	for i in tries:
		var p := Vector2(rng.randf_range(-edge, edge), rng.randf_range(-edge, edge))
		var cell := Vector2i((p / gap).floor())
		var ok := true
		for y in [-1, 0, 1]:
			for x in [-1, 0, 1]:
				var q: Variant = near.get(cell + Vector2i(x, y))
				if q != null and (q as Vector2).distance_squared_to(p) < gap * gap:
					ok = false
		if ok:
			near[cell] = p
			out.append(p)
	return out


func _blue(p: Vector2, rng: RandomNumberGenerator) -> bool:
	return p.x - p.y < rng.randf_range(-250.0, 250.0)


func _leaf_color(p: Vector2, rng: RandomNumberGenerator) -> Color:
	var blue := [Color(0.07, 0.30, 0.19), Color(0.10, 0.34, 0.15), Color(0.05, 0.25, 0.25), Color(0.10, 0.20, 0.36), Color(0.20, 0.36, 0.11)]
	var red := [Color(0.42, 0.07, 0.06), Color(0.50, 0.13, 0.05), Color(0.33, 0.04, 0.11), Color(0.24, 0.07, 0.18), Color(0.58, 0.30, 0.06)]
	var roll := rng.randf()
	var pick := 3 if roll > 0.92 else (4 if roll > 0.8 else rng.randi() % 3)
	return ((blue if _blue(p, rng) else red)[pick] as Color) * rng.randf_range(0.5, 0.8)


func _put(mesh: Mesh, material: Material, p: Vector2, size: float, tint: Color, rng: RandomNumberGenerator, shadow: bool) -> void:
	var key := [Vector2i((p * 0.01 / TILE).floor()), mesh]
	if not _beds.has(key):
		_beds[key] = {"material": material, "shadow": shadow, "at": [], "tint": []}
	var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.9, 1.15), size))
	_beds[key]["at"].append(Transform3D(b, Arena.to_world(p)))
	_beds[key]["tint"].append(tint)


func _plant_all() -> void:
	for key: Array in _beds:
		var bed: Dictionary = _beds[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = key[1]
		mm.instance_count = bed["at"].size()
		# Střed dlaždice, aby se mimo pohled vynechala.
		var middle := Vector3((key[0].x + 0.5) * TILE, 0, (key[0].y + 0.5) * TILE)
		for i in mm.instance_count:
			mm.set_instance_transform(i, (bed["at"][i] as Transform3D).translated(-middle))
			mm.set_instance_custom_data(i, bed["tint"][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.position = middle
		node.material_override = bed["material"]
		if not bed["shadow"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_beds.clear()


func _props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var stone := Models.mat(Color(0.22, 0.23, 0.29), 0.9)
	var group := Node3D.new()
	# Svítící kameny podél linií
	for team in 2:
		var glow := Models.mat(Models.TEAM[team], 0.3, 0.0, 2.2)
		for lane: String in Arena.LANES:
			var s := 2700.0
			while s < Arena.lane_length(lane) * 0.5 - 500.0:
				for side: float in [-1.0, 1.0]:
					var p := Arena.lane_point(lane, team, s, side * (Arena.LANE_HALF + 60.0))
					var d := Arena.distances(p)
					if minf(minf(d.y, d.z), d.w) < 40.0:
						continue
					var n := Models.pivot(group, "Lamp", Arena.to_world(p))
					Models.add(n, Models.prism(0.16, 0.24, 0.7, 6), stone, Vector3(0, 0.35, 0))
					Models.add(n, Models.prism(0.0, 0.13, 0.42, 5), glow, Vector3(0, 0.95, 0))
				s += 700.0
	# Kameny na březích řeky
	for i in 260:
		var along := rng.randf_range(-8600.0, 8600.0)
		var p := (Vector2.ONE * along + Vector2(1, -1) * (1.0 if i % 2 else -1.0) * rng.randf_range(400.0, 470.0)) * sqrt(0.5)
		var d := Arena.distances(p)
		if minf(minf(d.x, d.y), d.w) < 40.0 or d.z < -90.0:
			continue
		_put(_bank[i % 2], _tree_material, p, rng.randf_range(0.25, 0.6), Color.WHITE, rng, true)
	_plant_all()
	# Hradby základen, otevřené tam, kde vedou linie
	for team in 2:
		var c := Arena.core_point(team)
		for i in 64:
			var a := TAU * i / 64.0
			var at := c + Vector2.from_angle(a) * (Arena.BASE_RADIUS + 60.0)
			var d := Arena.distances(at)
			if d.x < 60.0:
				continue
			Models.add(group, Models.box(2.25, 1.5 if i % 4 else 2.3, 0.7), stone, Arena.to_world(at, 0.7), Vector3(0, -a + PI / 2, 0))
	# Kovárna: kamenné sloupy s lávou v půlkruhu za Lekronem
	var lava := Models.mat(Color(1.0, 0.36, 0.06), 0.4, 0.0, 2.6)
	var forge := Arena.at(Arena.LEKRON)
	for i in 7:
		var o := Vector2.from_angle(PI + PI / 4.0 + (i - 3) * 0.33) * 830.0
		if Arena.distances(forge + o).z > -70.0:
			continue
		var n := Models.pivot(group, "Pillar", Arena.to_world(forge + o))
		var tall := 2.2 + 0.9 * (3 - absi(i - 3))
		Models.add(n, Models.prism(0.35, 0.62, tall, 6), stone, Vector3(0, tall * 0.5, 0))
		Models.add(n, Models.box(0.12, tall * 0.7, 0.08), lava, Vector3(0, tall * 0.5, 0.5), Vector3(-0.1, 0, 0.1))
		Models.add(n, Models.prism(0.0, 0.4, 0.8, 6), stone, Vector3(0, tall + 0.3, 0))
	add_child(group)
	Models.bake(group, "props")


## Výtrysk: prstenec kamenů a uprostřed proud temné hmoty.
func _vent() -> void:
	var at := Arena.at(Arena.VENT)
	var stone := Models.mat(Color(0.20, 0.18, 0.26), 0.9)
	var glow := Models.mat(Color(0.6, 0.3, 1.0), 0.3, 0.0, 2.4)
	var ring := Models.pivot(self, "VentRing", Arena.to_world(at))
	for i in 10:
		var a := TAU * i / 10.0
		var o := Vector3(sin(a), 0, cos(a))
		Models.add(ring, Models.prism(0.05, 0.3, 1.0 + 0.4 * (i % 2), 5), stone, o * 5.6 + Vector3(0, 0.4, 0), Vector3(cos(a) * 0.35, 0, -sin(a) * 0.35))
		Models.add(ring, Models.prism(0.0, 0.1, 0.4, 5), glow, o * 5.1 + Vector3(0, 0.2, 0))
	Models.bake(ring, "vent")
	_jet = Models.pivot(self, "Jet", Arena.to_world(at))
	var dark := ShaderMaterial.new()
	dark.shader = load("res://shaders/dark_sphere.gdshader")
	var column := Models.robe([Vector2(1.5, 0.0), Vector2(0.75, 0.8), Vector2(0.5, 2.0), Vector2(0.6, 3.4), Vector2(1.1, 4.6), Vector2(0.2, 5.2)], 7, 0.3, 0.1)
	Models.add(_jet, column, dark).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var a := TAU * i / 3.0
		var pts := []
		var radii := []
		for k in 14:
			var t := k / 13.0
			var r := lerpf(1.7, 0.9, t) + sin(t * 7.0) * 0.15
			pts.append(Vector3(sin(a + t * 7.0) * r, t * 5.0, cos(a + t * 7.0) * r))
			radii.append(0.11 * sin(t * PI) + 0.01)
		Models.add(_jet, Models.tube(pts, radii, 6), glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = Color(0.65, 0.35, 1.0)
	l.omni_range = 12.0
	l.position.y = 2.5
	_jet.add_child(l)
	_jet.visible = false


func _process(delta: float) -> void:
	if game == null or game.jungle == null:
		return
	var j := game.jungle
	_jet_power = move_toward(_jet_power, 1.0 if j.vent == Jungle.Vent.OPEN else 0.0, delta * 1.5)
	_jet.visible = _jet_power > 0.01
	_jet.rotation.y += delta * 2.2
	_jet.scale = Vector3(0.4 + 0.6 * _jet_power, maxf(0.01, _jet_power * (1.0 + sin(game.time * 5.0) * 0.05)), 0.4 + 0.6 * _jet_power)
	(_jet.get_node("Light") as OmniLight3D).light_energy = 5.0 * _jet_power
	var want := 1.0
	if j.vent == Jungle.Vent.QUIET:
		want = 0.12
	elif j.vent == Jungle.Vent.SHAKING:
		want = 0.45 + 0.35 * sin(game.time * 9.0)
		if game.player and game.player.pos.distance_to(j.vent_pos) < 2500.0:
			game.impact.emit(0.025)
	_vent_glow = lerpf(_vent_glow, want, 1.0 - exp(-6.0 * delta))
	_ground_material.set_shader_parameter("vent_glow", _vent_glow)
	_ground_material.set_shader_parameter("forge_glow", 1.0 if j.lekron() else 0.35)
