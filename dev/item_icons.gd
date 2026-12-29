extends Node
## Vykreslí obrázky předmětů z prostorových modelů do assets/predmety:
##   godot --path . -- --dev --icons      (potřebuje okno, v cloudu xvfb-run)

const SIDE := 256
const O := Vector3.ZERO
const STEEL := Color(0.62, 0.65, 0.72)
const DARK := Color(0.16, 0.15, 0.2)
const LEATHER := Color(0.3, 0.17, 0.1)

var _root: Node3D
var _tint: Color


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/predmety")
	var view := SubViewport.new()
	view.size = Vector2i(SIDE, SIDE)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.5
	cam.position = Vector3(0, 0, 5)
	view.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.75)
	env.ambient_light_energy = 0.6
	var sky := Sky.new()
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.75, 0.8, 1.0)
	look.sky_horizon_color = Color(0.25, 0.22, 0.4)
	look.ground_bottom_color = Color(0.05, 0.04, 0.1)
	look.ground_horizon_color = Color(0.3, 0.2, 0.35)
	sky.sky_material = look
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	cam.environment = env
	for l: Array in [[Vector3(-0.7, 0.6, 0), 2.2, Color(1.0, 0.95, 0.85)], [Vector3(-0.2, -2.3, 0), 1.3, Color(0.5, 0.6, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation = l[0]
		sun.light_energy = l[1]
		sun.light_color = l[2]
		view.add_child(sun)
	for id: String in Items.ALL:
		_tint = Items.KIND_COLOR[Items.ALL[id]["kind"]]
		var back := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(3, 3)
		back.mesh = quad
		back.position.z = -3
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = "shader_type spatial; render_mode unshaded; uniform vec3 c; void fragment(){ vec2 q=UV-vec2(0.5,0.48); float r=length(q)*2.0; float a=atan(q.y,q.x); float ray=0.85+0.15*sin(a*9.0+r*3.0); ALBEDO=c*(0.42*exp(-r*r*2.6)*ray+0.025); }"
		m.set_shader_parameter("c", Vector3(_tint.r, _tint.g, _tint.b))
		back.material_override = m
		view.add_child(back)
		_root = Node3D.new()
		view.add_child(_root)
		call("_" + id.replace("-", "_"))
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://assets/predmety/%s.png" % id)
		_root.queue_free()
		back.queue_free()
	print("Obrázky předmětů hotové")
	get_tree().quit()


func _mat(c: Color, rough := 0.35, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	return Models.mat(c, rough, metal, glow)


func _steel(c := STEEL) -> StandardMaterial3D:
	return _mat(c, 0.28, 0.85)


func _gold() -> StandardMaterial3D:
	return _mat(Color(0.95, 0.68, 0.28), 0.3, 0.9)


func _glow(c: Color, e := 2.5) -> StandardMaterial3D:
	return _mat(c, 0.3, 0.0, e)


func _add(mesh: Mesh, m: Material, at := O, rot := O, size := Vector3.ONE) -> MeshInstance3D:
	var i := Models.add(_root, mesh, m, at, rot)
	i.scale = size
	return i


func _turn(x: float, y: float, z: float, s := 1.0) -> void:
	_root.rotation = Vector3(x, y, z)
	_root.scale = Vector3.ONE * s


func _gem(at: Vector3, r: float, h: float, m: Material, sides := 6) -> void:
	_add(Models.prism(0.0, r, h * 0.45, sides), m, at + Vector3(0, h * 0.55, 0))
	_add(Models.prism(r, 0.0, h * 0.75, sides), m, at + Vector3(0, -h * 0.05, 0))


## Čepel s jílcem, špičkou nahoru.
func _blade(length: float, wide: float, metal: Material, edge: Material, curve := 0.0) -> void:
	var n := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n + 1:
		var k := float(i) / n
		var w := wide * (1.0 - pow(k, 3.0)) * (1.0 + 0.15 * sin(k * PI))
		var x := curve * k * k
		for p: Vector3 in [Vector3(x - w, 0, 0), Vector3(x, 0, 0.09 * (1.0 - k)), Vector3(x + w, 0, 0), Vector3(x, 0, -0.09 * (1.0 - k))]:
			st.add_vertex(p + Vector3(0, -0.35 + length * k, 0))
	for i in n:
		for j in 4:
			var a := i * 4 + j
			var b := i * 4 + (j + 1) % 4
			for v: int in [a, b, a + 4, b, b + 4, a + 4]:
				st.add_index(v)
	st.index()
	st.deindex()
	st.generate_normals()
	(metal as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(st.commit(), metal)
	_add(Models.box(wide * 3.4, 0.12, 0.2), _gold(), Vector3(0, -0.38, 0))
	_add(Models.prism(0.07, 0.07, 0.45), _mat(LEATHER, 0.8), Vector3(0, -0.65, 0))
	_add(Models.sphere(0.1), edge, Vector3(0, -0.92, 0))


func _shield(m: Material, rim: Material) -> void:
	var pts := [Vector2(-0.75, 0.75), Vector2(0, 0.95), Vector2(0.75, 0.75), Vector2(0.7, 0.0), Vector2(0.4, -0.65), Vector2(0, -1.0), Vector2(-0.4, -0.65), Vector2(-0.7, 0.0)]
	for pass_ in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var k := 1.0 if pass_ == 0 else 0.84
		for i in pts.size():
			var a: Vector2 = pts[i] * k
			var b: Vector2 = pts[(i + 1) % pts.size()] * k
			for v: Vector3 in [Vector3(0, 0, 0.28 + pass_ * 0.06), Vector3(b.x, b.y, pass_ * 0.09), Vector3(a.x, a.y, pass_ * 0.09)]:
				st.add_vertex(v)
		st.generate_normals()
		var mm: StandardMaterial3D = rim if pass_ == 0 else m
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_add(st.commit(), mm)


func _torus(r: float, thick: float, m: Material, at := O, rot := O) -> void:
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	_add(t, m, at, rot + Vector3(PI / 2, 0, 0))


func _boot(m: Material, trim: Material) -> void:
	_add(Models.tube([Vector3(-0.15, 0.85, 0), Vector3(-0.15, 0.3, 0), Vector3(-0.18, -0.25, 0), Vector3(-0.15, -0.5, 0)], [0.34, 0.28, 0.27, 0.3], 14), m)
	_add(Models.tube([Vector3(-0.35, -0.5, 0), Vector3(0.1, -0.48, 0), Vector3(0.5, -0.58, 0), Vector3(0.75, -0.62, 0)], [0.27, 0.29, 0.22, 0.05], 14), m)
	_add(Models.box(1.15, 0.12, 0.5), trim, Vector3(0.12, -0.8, 0))
	_add(Models.tube([Vector3(-0.15, 0.72, 0), Vector3(-0.15, 0.92, 0)], [0.37, 0.38], 14), trim)
	_add(Models.box(0.6, 0.09, 0.64), trim, Vector3(-0.15, 0.1, 0))
	_turn(0.25, -0.45, 0.05)


# --- Předměty ---

func _stripek() -> void:
	_gem(O, 0.42, 1.7, _mat(Color(0.35, 0.2, 0.75), 0.1, 0.3, 0.7))
	_turn(0.2, 0.4, -0.35)


func _ozvena() -> void:
	_add(Models.tube([Vector3(0, -1.2, 0), Vector3(0, 0.2, 0)], [0.05, 0.07]), _gold())
	_add(Models.tube([Vector3(0, 0.1, 0), Vector3(-0.42, 0.35, 0), Vector3(-0.4, 0.85, 0), Vector3(-0.1, 1.08, 0)], [0.08, 0.09, 0.07, 0.0]), _gold())
	_add(Models.tube([Vector3(0, 0.1, 0), Vector3(0.42, 0.35, 0), Vector3(0.4, 0.85, 0), Vector3(0.1, 1.08, 0)], [0.08, 0.09, 0.07, 0.0]), _gold())
	_add(Models.sphere(0.27), _glow(Color(0.3, 0.9, 1.0), 2.0), Vector3(0, 0.6, 0))
	_turn(0, 0.3, -0.5)


func _srdce_hvezdy() -> void:
	for i in 8:
		var a := TAU * i / 8.0
		_add(Models.prism(0.0, 0.16, 1.05 if i % 2 == 0 else 0.7, 4), _gold() if i % 2 == 0 else _mat(Color(0.5, 0.35, 1.0), 0.15, 0.3, 0.8), Vector3(sin(a), cos(a), 0) * 0.5, Vector3(0, 0, -a))
	_add(Models.sphere(0.32), _glow(Color(0.85, 0.75, 1.0), 2.2))
	_turn(0.2, -0.3, 0.1)


func _ostri() -> void:
	_blade(1.35, 0.13, _steel(), _gold())
	_turn(0.1, 0.35, -0.75)


func _dech() -> void:
	_blade(1.6, 0.16, _steel(Color(0.45, 0.85, 0.85)), _glow(Color(0.3, 1.0, 0.95)), -0.45)
	for i in 3:
		var pts := []
		for j in 9:
			var q := j * 0.35 + i * 2.1
			pts.append(Vector3(cos(q) * (0.9 - i * 0.12), sin(q) * (0.9 - i * 0.12), -0.3))
		_add(Models.tube(pts, [0, 0.02, 0.035, 0.045, 0.05, 0.045, 0.035, 0.02, 0], 6), _glow(Color(0.35, 1.0, 0.95), 1.4))
	_turn(0.1, 0.2, -0.75)


func _rozparac() -> void:
	_blade(1.5, 0.22, _steel(Color(0.3, 0.55, 0.35)), _glow(Color(0.4, 1.0, 0.4)), 0.2)
	for i in 5:
		_add(Models.prism(0.0, 0.1, 0.28, 4), _steel(Color(0.3, 0.6, 0.35)), Vector3(-0.27 + i * 0.02, -0.1 + i * 0.23, 0), Vector3(0, 0, 1.9))
	_turn(0.1, 0.3, -0.75)


func _ostry_stripek() -> void:
	_gem(Vector3(0, 0.1, 0), 0.25, 1.9, _mat(Color(0.95, 0.12, 0.2), 0.08, 0.3, 0.9), 4)
	_gem(Vector3(0.35, -0.45, 0), 0.14, 0.9, _mat(Color(0.95, 0.12, 0.2), 0.08, 0.3, 0.9), 4)
	_turn(0.15, 0.5, -0.4)


func _kolo() -> void:
	_torus(0.82, 0.11, _gold())
	for i in 8:
		var a := TAU * i / 8.0
		_add(Models.prism(0.0, 0.11, 0.34, 4), _glow(Color(1.0, 0.2, 0.25), 1.2), Vector3(sin(a), cos(a), 0) * 1.0, Vector3(0, 0, -a))
		_add(Models.prism(0.035, 0.05, 0.8, 6), _steel(), Vector3(sin(a), cos(a), 0) * 0.42, Vector3(0, 0, -a))
	_add(Models.sphere(0.2), _glow(Color(1.0, 0.35, 0.3), 2.0))
	_turn(0.25, 0.45, 0)


func _rozsudek() -> void:
	_blade(1.75, 0.24, _steel(Color(0.75, 0.16, 0.2)), _glow(Color(1.0, 0.3, 0.2)))
	_add(Models.box(0.05, 1.2, 0.2), _glow(Color(1.0, 0.45, 0.35), 2.4), Vector3(0, 0.3, 0))
	_add(Models.prism(0.0, 0.1, 0.5, 4), _gold(), Vector3(-0.5, -0.3, 0), Vector3(0, 0, 1.2))
	_add(Models.prism(0.0, 0.1, 0.5, 4), _gold(), Vector3(0.5, -0.3, 0), Vector3(0, 0, -1.2))
	_turn(0.1, 0.25, -0.75)


func _hrot() -> void:
	_add(Models.prism(0.0, 0.32, 0.95, 4), _steel(), Vector3(0, 0.55, 0), O, Vector3(1, 1, 0.5))
	_add(Models.prism(0.32, 0.1, 0.25, 4), _steel(), Vector3(0, -0.05, 0), O, Vector3(1, 1, 0.5))
	_add(Models.prism(0.06, 0.06, 1.1), _mat(LEATHER, 0.8), Vector3(0, -0.65, 0))
	_turn(0.1, 0.3, -0.75)


func _prorazec() -> void:
	_add(Models.prism(0.0, 0.26, 1.3, 6), _steel(Color(0.75, 0.55, 0.4)), Vector3(0, 0.55, 0))
	_add(Models.prism(0.3, 0.3, 0.16, 10), _gold(), Vector3(0, -0.15, 0))
	for i in 3:
		_torus(0.24 - i * 0.055, 0.035, _glow(Color(1.0, 0.5, 0.15), 1.8), Vector3(0, 0.1 + i * 0.3, 0), Vector3(PI / 2, 0, 0))
	_add(Models.prism(0.07, 0.07, 1.0), _mat(LEATHER, 0.8), Vector3(0, -0.7, 0))
	_turn(0.1, 0.3, -0.75)


func _hnev() -> void:
	_add(Models.prism(0.07, 0.08, 1.9), _mat(LEATHER, 0.8), Vector3(0, -0.2, 0))
	_add(Models.box(1.15, 0.55, 0.5), _steel(Color(0.32, 0.3, 0.34)), Vector3(0, 0.62, 0))
	for s: float in [-1.0, 1.0]:
		_add(Models.box(0.1, 0.62, 0.57), _gold(), Vector3(0.52 * s, 0.62, 0))
	_add(Models.box(0.5, 0.12, 0.53), _glow(Color(1.0, 0.42, 0.1), 3.0), Vector3(0, 0.62, 0))
	_turn(0.2, 0.45, -0.6)


func _krystal() -> void:
	_gem(O, 0.55, 1.45, _mat(Color(0.95, 0.1, 0.18), 0.06, 0.2, 0.7), 6)
	_turn(0.25, 0.3, 0.1)


func _heart(m: Material) -> void:
	for s: float in [-1.0, 1.0]:
		_add(Models.sphere(0.46), m, Vector3(0.34 * s, 0.32, 0), O, Vector3(1, 1, 0.7))
		_add(Models.tube([Vector3(0.36 * s, 0.25, 0), Vector3(0.22 * s, -0.3, 0), Vector3(0, -0.85, 0)], [0.44, 0.32, 0.0], 14), m, O, O, Vector3(1, 1, 0.7))


func _srdce_haje() -> void:
	_heart(_mat(Color(0.85, 0.12, 0.2), 0.25, 0.1, 0.35))
	var vine := _mat(Color(0.25, 0.7, 0.3), 0.6, 0.0, 0.3)
	_add(Models.tube([Vector3(-0.85, 0.5, 0.2), Vector3(-0.2, 0.1, 0.5), Vector3(0.4, -0.1, 0.4), Vector3(0.7, 0.3, 0.2)], [0.04, 0.07, 0.07, 0.03]), vine)
	_add(Models.tube([Vector3(-0.4, -0.5, 0.2), Vector3(0.1, -0.35, 0.45), Vector3(0.6, 0.6, 0.35), Vector3(0.3, 0.95, 0.1)], [0.03, 0.06, 0.06, 0.02]), vine)
	for p: Vector3 in [Vector3(-0.2, 0.2, 0.5), Vector3(0.45, 0.05, 0.45), Vector3(0.35, 0.95, 0.15)]:
		_add(Models.sphere(0.17), vine, p, Vector3(0, 0, 0.7), Vector3(1.5, 0.6, 0.4))


func _kamenne_jadro() -> void:
	var rock := _mat(Color(0.36, 0.33, 0.35), 0.9)
	for i in 14:
		var y := 1.0 - 2.0 * (i + 0.5) / 14.0
		var a := i * 2.4
		var r := sqrt(1.0 - y * y)
		_add(Models.box(0.55, 0.5, 0.4), rock, Vector3(sin(a) * r, y, cos(a) * r) * 0.62, Vector3(a, i, a * 0.7))
	_add(Models.sphere(0.7), _glow(Color(1.0, 0.25, 0.15), 3.0))
	_turn(0.3, 0.5, 0)


func _plat() -> void:
	_shield(_steel(Color(0.5, 0.47, 0.45)), _steel(DARK))
	_turn(-0.1, 0.4, 0.1, 0.95)


func _hradba() -> void:
	_shield(_steel(Color(0.62, 0.42, 0.26)), _gold())
	for y in 3:
		_add(Models.box(1.05 - y * 0.2, 0.05, 0.06), _gold(), Vector3(0, 0.42 - y * 0.38, 0.27))
	_gem(Vector3(0, 0.05, 0.38), 0.17, 0.5, _glow(Color(1.0, 0.6, 0.2), 1.6))
	_turn(-0.1, 0.4, 0.08, 0.98)


func _krunyr() -> void:
	var iron := _steel(Color(0.42, 0.36, 0.36))
	_add(Models.tube([Vector3(0, -0.8, 0), Vector3(0, -0.3, 0), Vector3(0, 0.3, 0), Vector3(0, 0.72, 0)], [0.42, 0.45, 0.62, 0.36], 14), iron, O, O, Vector3(1, 1, 0.7))
	for s: float in [-1.0, 1.0]:
		_add(Models.sphere(0.33), iron, Vector3(0.68 * s, 0.55, 0))
		for i in 3:
			_add(Models.prism(0.0, 0.09, 0.45, 5), _glow(Color(1.0, 0.35, 0.12), 0.7), Vector3((0.72 + i * 0.12) * s, 0.92 - i * 0.2, 0), Vector3(0, 0, -s * (0.4 + i * 0.45)))
	for i in 4:
		_add(Models.prism(0.0, 0.08, 0.35, 5), _gold(), Vector3(0.3 * (i % 2 * 2 - 1), 0.25 - (i / 2) * 0.5, 0.42), Vector3(PI / 2, 0, 0))
	_turn(0.1, 0.35, 0)


func _plast() -> void:
	var cloth := _mat(Color(0.22, 0.32, 0.72), 0.85)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(Models.robe([Vector2(0.85, -0.95), Vector2(0.62, -0.2), Vector2(0.42, 0.5), Vector2(0.24, 0.8)], 8, 0.12, 0.08), cloth)
	_add(Models.sphere(0.3), cloth, Vector3(0, 0.85, 0))
	_add(Models.sphere(0.11), _gold(), Vector3(0, 0.55, 0.38))


func _zavoj() -> void:
	_plast()
	_torus(0.98, 0.035, _glow(Color(0.5, 0.75, 1.0), 2.0), O, Vector3(0.9, 0.3, 0))
	_torus(0.8, 0.03, _glow(Color(0.6, 0.6, 1.0), 2.0), Vector3(0, 0.1, 0), Vector3(1.2, -0.5, 0))
	_gem(Vector3(0, 0.5, 0.5), 0.14, 0.42, _glow(Color(0.6, 0.85, 1.0), 2.4))
	_root.scale = Vector3.ONE * 0.92


func _stit() -> void:
	_shield(_mat(Color(0.12, 0.08, 0.25), 0.15, 0.5), _steel(Color(0.5, 0.6, 0.95)))
	_add(Models.sphere(0.3), _mat(Color(0.01, 0.0, 0.03), 0.1), Vector3(0, 0.1, 0.3))
	_torus(0.34, 0.045, _glow(Color(0.6, 0.55, 1.0), 3.0), Vector3(0, 0.1, 0.42))
	_turn(-0.1, 0.35, 0.08)


func _odznak() -> void:
	_add(Models.prism(0.75, 0.75, 0.16, 6), _steel(), O, Vector3(PI / 2, 0, 0))
	_add(Models.prism(0.55, 0.55, 0.22, 6), _steel(Color(0.3, 0.35, 0.5)), O, Vector3(PI / 2, 0, 0))
	for i in 5:
		var a := TAU * i / 5.0
		_add(Models.prism(0.0, 0.12, 0.42, 4), _gold(), Vector3(sin(a), cos(a), 0) * 0.2 + Vector3(0, 0, 0.16), Vector3(0, 0, -a))
	_turn(0.15, 0.4, 0)


func _kotva() -> void:
	var iron := _steel(Color(0.36, 0.38, 0.48))
	_add(Models.prism(0.09, 0.11, 1.7), iron, Vector3(0, 0.0, 0))
	_torus(0.2, 0.06, iron, Vector3(0, 1.0, 0))
	_add(Models.box(0.8, 0.13, 0.15), iron, Vector3(0, 0.6, 0))
	for s: float in [-1.0, 1.0]:
		_add(Models.tube([Vector3(0, -0.85, 0), Vector3(0.45 * s, -0.72, 0), Vector3(0.78 * s, -0.3, 0), Vector3(0.82 * s, -0.05, 0)], [0.12, 0.12, 0.09, 0.0]), iron)
	_add(Models.sphere(0.2), _glow(Color(0.55, 0.35, 1.0), 2.6), Vector3(0, -0.45, 0.1))
	_turn(0.1, 0.35, -0.25, 0.95)


func _pevnost() -> void:
	var stone := _mat(Color(0.5, 0.53, 0.62), 0.7, 0.2)
	_add(Models.prism(0.5, 0.62, 1.3, 8), stone, Vector3(0, -0.2, 0))
	_add(Models.prism(0.66, 0.56, 0.28, 8), stone, Vector3(0, 0.55, 0))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		_add(Models.box(0.2, 0.26, 0.2), stone, Vector3(sin(a) * 0.56, 0.8, cos(a) * 0.56), Vector3(0, a, 0))
	_add(Models.box(0.3, 0.55, 0.1), _glow(Color(1.0, 0.75, 0.35), 1.8), Vector3(0, -0.5, 0.58))
	_torus(0.62, 0.05, _gold(), Vector3(0, 0.1, 0), Vector3(PI / 2, 0, 0))
	_turn(0.4, 0.3, 0)


func _tenky_hrot() -> void:
	_add(Models.prism(0.0, 0.13, 1.7, 5), _mat(Color(0.85, 0.35, 0.95), 0.1, 0.4, 0.8), Vector3(0, 0.3, 0))
	_add(Models.prism(0.18, 0.18, 0.1, 8), _gold(), Vector3(0, -0.55, 0))
	_add(Models.prism(0.06, 0.08, 0.45), _mat(DARK, 0.6), Vector3(0, -0.8, 0))
	_turn(0.1, 0.3, -0.75)


func _lovec() -> void:
	for s: float in [-1.0, 1.0]:
		_add(Models.tube([Vector3(0, -0.8, 0), Vector3(0.55 * s, -0.4, 0), Vector3(0.6 * s, 0.35, 0), Vector3(0.12 * s, 1.05, 0)], [0.12, 0.13, 0.1, 0.0], 6), _steel(Color(0.5, 0.3, 0.6)))
	_gem(Vector3(0, 0.0, 0), 0.24, 0.95, _glow(Color(0.95, 0.4, 1.0), 1.4))
	_add(Models.prism(0.07, 0.07, 0.5), _gold(), Vector3(0, -0.95, 0))
	_turn(0.1, 0.35, -0.2, 0.95)


func _klic() -> void:
	_torus(0.38, 0.09, _gold(), Vector3(0, 0.62, 0))
	_add(Models.sphere(0.22), _mat(Color(0.01, 0, 0.03), 0.1), Vector3(0, 0.62, 0))
	_torus(0.24, 0.035, _glow(Color(0.95, 0.4, 1.0), 3.0), Vector3(0, 0.62, 0.05))
	_add(Models.prism(0.07, 0.07, 1.3), _gold(), Vector3(0, -0.4, 0))
	for y: float in [-0.95, -0.7]:
		_add(Models.box(0.38, 0.12, 0.12), _gold(), Vector3(0.2, y, 0))
	_turn(0.1, 0.35, -0.6)


func _mesec() -> void:
	_add(Models.tube([Vector3(0, -0.8, 0), Vector3(0, -0.55, 0), Vector3(0, -0.1, 0), Vector3(0, 0.35, 0), Vector3(0, 0.5, 0), Vector3(0, 0.78, 0)], [0.35, 0.65, 0.68, 0.32, 0.2, 0.36], 16), _mat(Color(0.5, 0.31, 0.17), 0.85))
	_torus(0.22, 0.05, _gold(), Vector3(0, 0.48, 0), Vector3(PI / 2, 0, 0))
	for p: Vector3 in [Vector3(-0.6, -0.8, 0.45), Vector3(0.55, -0.85, 0.4), Vector3(0.75, -0.65, 0.2)]:
		_add(Models.prism(0.2, 0.2, 0.06, 16), _gold(), p, Vector3(1.0, p.x, 0))
	_turn(0.15, 0, 0)


func _roh() -> void:
	_add(Models.tube([Vector3(0.75, 0.7, 0), Vector3(0.45, 0.05, 0), Vector3(-0.1, -0.35, 0), Vector3(-0.65, -0.25, 0), Vector3(-0.95, 0.15, 0)], [0.34, 0.27, 0.2, 0.12, 0.04], 14), _mat(Color(0.85, 0.77, 0.6), 0.4))
	_add(Models.tube([Vector3(0.7, 0.58, 0), Vector3(0.78, 0.76, 0)], [0.35, 0.37], 14), _gold())
	_add(Models.tube([Vector3(0.0, -0.3, 0), Vector3(-0.17, -0.36, 0)], [0.24, 0.23], 14), _gold())
	_add(Models.sphere(0.27), _glow(Color(0.4, 1.0, 0.55), 1.6), Vector3(0.78, 0.76, 0.02), Vector3(0, 0, -0.45), Vector3(1, 0.3, 1))
	_turn(0.35, 0.2, 0, 1.05)


func _svetlo() -> void:
	for i in 12:
		var a := TAU * i / 12.0
		_add(Models.prism(0.0, 0.09, 0.5 if i % 2 else 0.32, 4), _gold(), Vector3(sin(a), cos(a), 0) * 0.82, Vector3(0, 0, -a))
	_torus(0.58, 0.08, _gold())
	_add(Models.sphere(0.42), _glow(Color(1.0, 0.85, 0.45), 2.0))
	_turn(0.2, 0.3, 0)


func _boty() -> void:
	_boot(_mat(LEATHER.lightened(0.12), 0.75), _mat(LEATHER.darkened(0.3), 0.8))


func _boty_vetru() -> void:
	_boot(_mat(Color(0.2, 0.42, 0.45), 0.55), _gold())
	for i in 3:
		_add(Models.tube([Vector3(-0.4, 0.2 + i * 0.15, 0.1), Vector3(-0.8, 0.5 + i * 0.2, 0.1), Vector3(-1.05, 0.95 + i * 0.12 - 0.25, 0.1)], [0.1, 0.09, 0.0], 6), _glow(Color(0.5, 1.0, 0.95), 1.2), O, O)


func _kovane_boty() -> void:
	_boot(_steel(Color(0.5, 0.48, 0.5)), _gold())
	_add(Models.prism(0.0, 0.12, 0.4, 5), _steel(), Vector3(-0.45, -0.35, 0), Vector3(0, 0, 1.7))


func _boty_ticha() -> void:
	_boot(_mat(Color(0.2, 0.2, 0.5), 0.5), _steel(Color(0.5, 0.6, 0.95)))
	_gem(Vector3(-0.15, 0.45, 0.3), 0.12, 0.42, _glow(Color(0.5, 0.7, 1.0), 2.2))


func _lektvar() -> void:
	var glass := _mat(Color(0.9, 0.12, 0.2), 0.05, 0.1, 0.9)
	_add(Models.sphere(0.62), glass, Vector3(0, -0.3, 0))
	_add(Models.prism(0.2, 0.24, 0.5, 12), _mat(Color(0.75, 0.8, 0.9), 0.05, 0.2), Vector3(0, 0.45, 0))
	_add(Models.prism(0.24, 0.2, 0.26, 10), _mat(LEATHER.lightened(0.15), 0.9), Vector3(0, 0.8, 0))
	_torus(0.24, 0.045, _gold(), Vector3(0, 0.3, 0), Vector3(PI / 2, 0, 0))
	for p: Vector3 in [Vector3(-0.2, -0.1, 0.55), Vector3(0.15, -0.35, 0.55), Vector3(0.05, 0.05, 0.52)]:
		_add(Models.sphere(0.07), _glow(Color(1.0, 0.6, 0.6), 1.5), p)
	_turn(0.15, 0, -0.2)
