class_name World
extends Node3D
## Světlo, zem a les kolem linie.


var fog: Texture2D


func build(fog_texture: Texture2D) -> void:
	fog = fog_texture
	_light()
	_ground()
	_forest()
	_props()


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
	p.size = Vector2(260, 130)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	m.set_shader_parameter("fog", fog)
	var g := Models.add(self, p, m)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Koruna z několika koulí a kmen, vše v jedné síti.
func _tree_mesh(rng: RandomNumberGenerator, tall: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball := SphereMesh.new()
	ball.radial_segments = 9
	ball.rings = 5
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
	var spots: Array[Vector2] = []
	var tries := 0
	while spots.size() < 1500 and tries < 24000:
		tries += 1
		var p := Vector2(rng.randf_range(-10800, 10800), rng.randf_range(-3900, 3900))
		var d := LaneMap.walk_distance(p)
		# U okraje linie hustěji, dál řidčeji. Řeka zůstává volná.
		if d < 190.0 or (absf(p.x) < 460.0):
			continue
		if d > 900.0 and rng.randf() < 0.45:
			continue
		var ok := true
		for q in spots:
			if q.distance_squared_to(p) < 165.0 * 165.0:
				ok = false
				break
		if ok:
			spots.append(p)
	var blue := [Color(0.05, 0.27, 0.23), Color(0.06, 0.33, 0.24), Color(0.07, 0.22, 0.30), Color(0.13, 0.17, 0.42), Color(0.14, 0.34, 0.16)]
	var red := [Color(0.36, 0.05, 0.10), Color(0.45, 0.08, 0.10), Color(0.30, 0.04, 0.14), Color(0.28, 0.08, 0.40), Color(0.50, 0.25, 0.06)]
	for kind in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _tree_mesh(rng, kind == 1)
		var mine: Array[Vector2] = []
		for i in spots.size():
			if i % 3 == kind:
				mine.append(spots[i])
		mm.instance_count = mine.size()
		for i in mine.size():
			var size := rng.randf_range(0.62, 1.05)
			if LaneMap.walk_distance(mine[i]) < 330.0:
				size *= 0.72
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.9, 1.2), size))
			mm.set_instance_transform(i, Transform3D(b, LaneMap.to_world(mine[i])))
			var set_: Array = blue if mine[i].x < 0.0 else red
			var pick := 0
			var roll := rng.randf()
			if roll > 0.9: pick = 3
			elif roll > 0.82: pick = 4
			else: pick = rng.randi() % 3
			mm.set_instance_color(i, (set_[pick] as Color) * rng.randf_range(0.8, 1.25))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/tree.gdshader")
		m.set_shader_parameter("fog", fog)
		node.material_override = m
		add_child(node)


func _props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var stone := Models.mat(Color(0.22, 0.23, 0.29), 0.9)
	# Svítící kameny podél linie
	for team in 2:
		var glow := Models.mat(Models.TEAM[team], 0.3, 0.0, 2.2)
		for i in 9:
			for side: float in [-1.0, 1.0]:
				var p := Vector2(-LaneMap.dir(team) * (750.0 + i * 600.0), side * 700.0)
				var n := Models.pivot(self, "Lamp", LaneMap.to_world(p))
				Models.add(n, Models.prism(0.16, 0.24, 0.7, 6), stone, Vector3(0, 0.35, 0))
				Models.add(n, Models.prism(0.0, 0.13, 0.42, 5), glow, Vector3(0, 0.95, 0))
	# Kameny na březích řeky
	for i in 46:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector2(side * rng.randf_range(400, 470), rng.randf_range(-3300, 3300))
		if absf(p.y) < 720.0:
			continue
		var r := Models.add(self, Models.sphere(rng.randf_range(0.2, 0.55), 0.7), stone, LaneMap.to_world(p, 0.05), Vector3(0, rng.randf() * TAU, 0))
		(r.mesh as SphereMesh).radial_segments = 7
		(r.mesh as SphereMesh).rings = 3
	# Hradby základen, otevřené směrem k linii
	for team in 2:
		var c := Vector2(-LaneMap.dir(team) * LaneMap.BASE_CENTER, 0.0)
		for i in 40:
			var a := TAU * i / 40.0
			var o := Vector2(cos(a), sin(a))
			if o.x * LaneMap.dir(team) > 0.82:
				continue
			var at := c + o * (LaneMap.BASE_RADIUS + 90.0)
			var wall := Models.add(self, Models.box(2.35, 1.5 if i % 4 else 2.3, 0.7), stone, LaneMap.to_world(at, 0.7), Vector3(0, -a + PI / 2, 0))
			wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
