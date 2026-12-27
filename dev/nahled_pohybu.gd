extends SceneTree
## Pás snímků jednoho modelu: godot --path . -s dev/nahled_pohybu.gd -- assets/postavy/rosnar.glb /tmp/x.png klid,beh,uder1


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var world := Node3D.new()
	root.add_child(world)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.32, 0.34, 0.38)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.75, 0.9)
	e.ambient_light_energy = 0.7
	var w := WorldEnvironment.new()
	w.environment = e
	world.add_child(w)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.6
	world.add_child(sun)
	var scene: PackedScene = load("res://" + a[0])
	var clips := a[2].split(",")
	var figures: Array[Node3D] = []
	for i in 10:
		var n: Node3D = scene.instantiate()
		world.add_child(n)
		n.position.x = (i - 4.5) * 1.75
		if "lekron" in a[0]:
			n.scale = Vector3.ONE * 0.4
		n.rotation_degrees.y = 55
		figures.append(n)
		if OS.has_environment("KRESLENA"):
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/postava.gdshader")
			mat.set_shader_parameter("team", Color(1.0, 0.25, 0.2))
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				m.material_override = mat
	var c := Camera3D.new()
	world.add_child(c)
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 2.9
	c.look_at_from_position(Vector3(0, 1.6, 10), Vector3(0, 1.0, 0))
	c.current = true
	var out: Image
	for r in clips.size():
		for i in figures.size():
			var p: AnimationPlayer = figures[i].find_children("*", "AnimationPlayer", true, false)[0]
			p.play(clips[r])
			p.seek(p.current_animation_length * i / 9.99, true)
			p.pause()
		for i in 4:
			await process_frame
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if out == null:
			out = Image.create(im.get_width(), im.get_height() * clips.size(), false, Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(0, r * im.get_height()))
	out.save_png(a[1])
	quit()
