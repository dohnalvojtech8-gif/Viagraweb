extends SceneTree
## Obrázek postavy v několika pohybech: godot --path . -s dev/nahled_postavy.gd -- bastin /tmp/x.png


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var root3 := Node3D.new()
	root.add_child(root3)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.10, 0.11, 0.15)
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.25, 0.3, 0.55)
	sm.sky_horizon_color = Color(0.7, 0.55, 0.5)
	sm.ground_bottom_color = Color(0.1, 0.08, 0.1)
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	var w := WorldEnvironment.new()
	w.environment = e
	root3.add_child(w)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	root3.add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	(floor_.mesh as PlaneMesh).size = Vector2(40, 40)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.2, 0.22)
	floor_.material_override = fm
	root3.add_child(floor_)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/postava.gdshader")
	mat.set_shader_parameter("team", Color(1.0, 0.25, 0.2))
	var shots := [["beh", 0.4, -50.0], ["klid", 0.4, 200.0], ["beh", 0.15, 40.0], ["uder1", 0.35, 30.0], ["klid", 0.0, 0.0], ["kouzlo" if a[0] != "bastin" else "uder2", 0.45, -30.0]]
	var scene: PackedScene = load("res://assets/postavy/%s.glb" % a[0])
	for i in shots.size():
		var n: Node3D = scene.instantiate()
		root3.add_child(n)
		n.position = Vector3((i % 3 - 1) * 2.6, 0, (i / 3) * 3.4)
		n.rotation_degrees.y = shots[i][2]
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.material_override = mat
		var p: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		p.play(shots[i][0])
		p.seek(shots[i][1], true)
		p.pause()
	var c := Camera3D.new()
	root3.add_child(c)
	c.fov = 30
	c.look_at_from_position(Vector3(0, 4.4, 11.5), Vector3(0, 0.95, 1.6))
	for i in 5:
		await process_frame
	root.get_texture().get_image().save_png(a[1])
	c.fov = 17
	c.look_at_from_position(Vector3(-0.2, 2.3, 9), Vector3(0, 1.35, 3.4))
	for i in 5:
		await process_frame
	root.get_texture().get_image().save_png(a[1].replace(".png", "-b.png"))
	quit()
