class_name World
extends Node3D
## Světlo, zem, les a ozdoby celé mapy.

const TILE := 25.0             ## les se kreslí po čtvercích, mimo pohled se vynechají

var fog: Texture2D
var game: Game
var _ground_material: ShaderMaterial
var _tree_material: ShaderMaterial
var _jet: Node3D
var _jet_power := 0.0
var _vent_glow := 0.0


func watch(g: Game) -> void:
	game = g


func build(fog_texture: Texture2D) -> void:
	fog = fog_texture
	_light()
	_ground()
	_forest()
	_props()
	_vent()


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -100, 0)
	sun.light_color = Color(1.0, 0.93, 0.86)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_blur = 1.4
	add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.035, 0.025, 0.07)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.85)
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.95
	e.tonemap_white = 2.2
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.1
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.12
	e.adjustment_contrast = 1.05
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
	_ground_material = m
	var g := Models.add(self, p, m)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Koruna z několika koulí a kmen, vše v jedné síti.
func _tree_mesh(rng: RandomNumberGenerator, tall: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball := SphereMesh.new()
	ball.radial_segments = 8
	ball.rings = 4
	ball.radius = 1.0
	ball.height = 2.0
	for i in 7:
		var a := TAU * i / 6.0
		var r := rng.randf_range(0.65, 0.95)
		var at := Vector3(sin(a) * 0.85, rng.randf_range(1.5, 2.1), cos(a) * 0.85)
		if i == 6:
			at = Vector3(0, 3.1 if tall else 2.6, 0)
			r = 1.05
		st.append_from(ball, 0, Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), 0)).scaled(Vector3(r, r * 0.85, r)), at))
	st.append_from(Models.prism(0.18, 0.3, 1.6, 6), 0, Transform3D(Basis(), Vector3(0, 0.7, 0)))
	return st.commit()


func _forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var spots := {}            ## čtverec -> místa stromů
	var near := {}             ## hustá mřížka, aby stromy nestály v sobě
	var edge := Arena.HALF + 1500.0
	for tries in 60000:
		var p := Vector2(rng.randf_range(-edge, edge), rng.randf_range(-edge, edge))
		var d := Nav.rough_distance(p)
		# U cest hustěji, hluboko v lese řidčeji.
		if d < 95.0 or (d > 450.0 and rng.randf() < 0.55):
			continue
		var gap := 125.0 if d < 260.0 else 170.0
		var cell := Vector2i((p / 170.0).floor())
		var ok := true
		for y in [-1, 0, 1]:
			for x in [-1, 0, 1]:
				for q: Vector2 in near.get(cell + Vector2i(x, y), []):
					if q.distance_squared_to(p) < gap * gap:
						ok = false
		if not ok:
			continue
		if not near.has(cell):
			near[cell] = []
		near[cell].append(p)
		var tile := Vector2i((p * 0.01 / TILE).floor())
		if not spots.has(tile):
			spots[tile] = [[], [], []]
		spots[tile][rng.randi() % 3].append(p)
	_tree_material = ShaderMaterial.new()
	_tree_material.shader = load("res://shaders/tree.gdshader")
	_tree_material.set_shader_parameter("fog", fog)
	var meshes := [_tree_mesh(rng, false), _tree_mesh(rng, true), _tree_mesh(rng, false)]
	for tile: Vector2i in spots:
		for kind in 3:
			_plant(spots[tile][kind], meshes[kind], rng)


func _plant(places: Array, mesh: Mesh, rng: RandomNumberGenerator) -> void:
	if places.is_empty():
		return
	var blue := [Color(0.05, 0.27, 0.23), Color(0.06, 0.33, 0.24), Color(0.07, 0.22, 0.30), Color(0.13, 0.17, 0.42), Color(0.14, 0.34, 0.16)]
	var red := [Color(0.36, 0.05, 0.10), Color(0.45, 0.08, 0.10), Color(0.30, 0.04, 0.14), Color(0.28, 0.08, 0.40), Color(0.50, 0.25, 0.06)]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		var p: Vector2 = places[i]
		var d := Nav.rough_distance(p)
		# U cesty jen křoviny, ať nezakrývají hrdiny.
		var size := rng.randf_range(0.42, 0.55) if d < 200.0 else (rng.randf_range(0.6, 0.8) if d < 330.0 else rng.randf_range(0.75, 1.05))
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.9, 1.2), size))
		mm.set_instance_transform(i, Transform3D(b, Arena.to_world(p)))
		var set_: Array = blue if p.x - p.y < rng.randf_range(-250.0, 250.0) else red
		var roll := rng.randf()
		var pick := 3 if roll > 0.9 else (4 if roll > 0.82 else rng.randi() % 3)
		mm.set_instance_color(i, (set_[pick] as Color) * rng.randf_range(0.8, 1.25))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _tree_material
	add_child(node)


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
		var r := Models.sphere(rng.randf_range(0.2, 0.55), 0.7)
		r.radial_segments = 7
		r.rings = 3
		Models.add(group, r, stone, Arena.to_world(p, 0.05), Vector3(0, rng.randf() * TAU, 0))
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
