extends SceneTree
## Obrázek příšer ze tří stran: godot --path . -s dev/nahled_prisery.gd -- vlk,jelen /tmp/x.png


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var root3 := Node3D.new()
	root.add_child(root3)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.10, 0.11, 0.15)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.55, 0.75)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	var w := WorldEnvironment.new()
	w.environment = e
	root3.add_child(w)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	root3.add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	(floor_.mesh as PlaneMesh).size = Vector2(80, 80)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.2, 0.22)
	floor_.material_override = fm
	root3.add_child(floor_)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/postava.gdshader")
	mat.set_shader_parameter("team", Color(0.25, 0.6, 1.0))
	var c := Camera3D.new()
	root3.add_child(c)
	c.fov = 20
	c.current = true
	var names := a[0].split(",")
	var out: Image
	for r in names.size():
		var group := Node3D.new()
		root3.add_child(group)
		var tall := 1.0
		for i in 1 if a.size() > 2 else 3:
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			doc.append_from_file("res://assets/prisery/%s.glb" % names[r], st)
			var n: Node3D = doc.generate_scene(st)
			group.add_child(n)
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				m.material_override = mat
				tall = maxf(tall, maxf(m.get_aabb().end.y, m.get_aabb().size.z * 0.62))
			for p: AnimationPlayer in n.find_children("*", "AnimationPlayer", true, false):
				p.play("klid" if i < 2 else "uder1")
				p.seek(0.4 * p.current_animation_length, true)
				p.pause()
			n.rotation_degrees.y = [35.0, 90.0, 205.0][i]
			n.position.x = (i - 1) * tall * 1.75
		c.look_at_from_position(Vector3(0, tall * 2.4, tall * 6.0), Vector3(0, tall * 0.42, 0))
		if a.size() > 2:      # zblízka jen jedna postava
			tall = {"lekron": 2.35, "vlk": 1.35, "jelen": 3.8, "kanec": 2.65, "poutnik": 2.6, "beran": 2.2}[names[r]]
			(group.get_child(0) as Node3D).position = Vector3.ZERO
			(group.get_child(0) as Node3D).rotation_degrees.y = 32.0
			c.look_at_from_position(Vector3(0, tall * 1.1, tall * 3.6), Vector3(0, tall * 0.5, 0))
		for i in 5:
			await process_frame
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if out == null:
			out = Image.create(im.get_width(), im.get_height() * names.size(), false, Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(0, r * im.get_height()))
		group.queue_free()
	out.save_png(a[1])
	quit()
