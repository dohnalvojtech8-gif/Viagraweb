class_name PlayerControl
extends Node3D
## Ovládání hráče podle ovladani.md. Klávesy jsou v InputMap, aby šly později měnit.

const TAP := 250                ## ms: kratší stisk Tab tabulku nechá otevřenou

const KEYS := {
	"cast_Q": KEY_Q, "cast_W": KEY_W, "cast_E": KEY_E, "cast_R": KEY_R,
	# Fyzická poloha klávesy: na české klávesnici je tu Z, na anglické Y.
	"camera_lock": KEY_Y, "camera_center": KEY_SPACE,
	"scoreboard": KEY_TAB, "extra_D": KEY_D, "extra_F": KEY_F, "recall": KEY_B, "shop": KEY_P, "stop": KEY_S,
	"item_1": KEY_1, "item_2": KEY_2, "item_3": KEY_3, "item_4": KEY_4, "item_5": KEY_5, "item_6": KEY_6,
}

var game: Game
var hero: Hero
var camera: CameraRig
var hud: Hud
var hovered: Unit
var aiming := ""
var _hold_time := 0.0
var _map_look := false          ## levé tlačítko na minimapě vede kameru
var _tab_at := 0
var _tab_was_open := false
var _circle: MeshInstance3D
var _reach: MeshInstance3D
var _strip: MeshInstance3D
var _fan: MeshInstance3D
var _fan_for := ""
var _hover_ring: MeshInstance3D
var _my_ring: MeshInstance3D
var _tower_ring: MeshInstance3D


static func register_keys() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var e := InputEventKey.new()
		e.physical_keycode = KEYS[action]
		InputMap.action_add_event(action, e)


func _ready() -> void:
	register_keys()
	_circle = _make(0, Color(0.6, 0.75, 1.0), 0.16)
	_reach = _make(0, Color(0.55, 0.7, 1.0, 0.55), 0.02)
	_reach.material_override.set_shader_parameter("thickness", 0.008)
	_strip = _make(1, Color(1.0, 0.45, 0.5), 0.14)
	_fan = _make_fan()
	_my_ring = _make(0, Color(0.35, 1.0, 0.3, 0.85), 0.05)
	_my_ring.material_override.set_shader_parameter("thickness", 0.09)
	_hover_ring = _make(0, Color(1.0, 0.3, 0.25), 0.12)
	_hover_ring.material_override.set_shader_parameter("thickness", 0.12)
	_tower_ring = _make(0, Color(1.0, 0.25, 0.2, 0.75), 0.03)
	_tower_ring.material_override.set_shader_parameter("thickness", 0.012)


func _make(mode: int, color: Color, fill: float) -> MeshInstance3D:
	var m := game.fx.marker(mode, color, 1.3)
	m.material_override.set_shader_parameter("fill", fill)
	m.visible = false
	add_child(m)
	return m


func _make_fan() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	add_child(m)
	return m


## Výseč o daném dosahu a úhlu, míří směrem -Z.
static func fan_mesh(reach: float, angle: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := 24
	for i in parts:
		for k: int in [-1, i, i + 1]:
			var a := deg_to_rad(angle) * (float(k) / parts - 0.5)
			st.add_vertex(Vector3.ZERO if k < 0 else Vector3(sin(a), 0, -cos(a)) * reach)
	return st.commit()


func _mouse_ground() -> Vector2:
	return camera.ground_point(get_viewport().get_mouse_position())


func _unhandled_input(event: InputEvent) -> void:
	if not game.running:
		return
	if event is InputEventMouseButton and event.pressed:
		var mouse := get_viewport().get_mouse_position()
		if hud.shop.visible and hud.shop.covers(mouse):
			return
		if hud.over_minimap(mouse):
			if event.button_index == MOUSE_BUTTON_LEFT:
				_map_look = true
			elif event.button_index == MOUSE_BUTTON_RIGHT and hero.alive:
				hero.order_move(hud.minimap.to_place(mouse))
				game.fx.order_ping(hero.dest, false)
			return
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				if aiming != "":
					aiming = ""
				else:
					_order(true)
			MOUSE_BUTTON_LEFT:
				var slot := hud.rank_button_at(get_viewport().get_mouse_position())
				if slot != "":
					hero.rank_up(slot)
				elif hud.over_gold(mouse):
					hud.shop.toggle()
				elif hud.item_at(mouse) >= 0:
					hero.use_item(hud.item_at(mouse))
			MOUSE_BUTTON_WHEEL_UP:
				camera.zoom(-1.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom(1.0)
		return
	if not event is InputEventKey or event.echo:
		return
	for slot: String in Hero.SLOTS:
		if event.is_action_pressed("cast_" + slot):
			if event.ctrl_pressed:
				hero.rank_up(slot)
			elif hero.can_cast(slot):
				aiming = slot
			else:
				hud.refuse(slot)
		elif event.is_action_released("cast_" + slot) and aiming == slot:
			aiming = ""
			if not hero.order_cast(slot, _mouse_ground()):
				hud.refuse(slot)
	# Podržený Tab ukazuje tabulku do puštění, krátký stisk ji otevře nebo zavře.
	if event.is_action_pressed("scoreboard"):
		_tab_at = Time.get_ticks_msec()
		_tab_was_open = hud.scoreboard.visible
		hud.scoreboard.visible = true
	elif event.is_action_released("scoreboard"):
		hud.scoreboard.visible = not _tab_was_open and Time.get_ticks_msec() - _tab_at < TAP
	if event.is_action_pressed("shop"):
		hud.shop.toggle()
	if event.is_action_pressed("recall"):
		hero.order_recall()
	if event.is_action_pressed("stop"):
		hero.order_stop()
	for i in 2:
		if event.is_action_pressed(["extra_D", "extra_F"][i]) and not hero.order_extra(i, _mouse_ground()):
			hud.refuse("DF"[i])
	for i in Hero.ITEM_SLOTS:
		if event.is_action_pressed("item_%d" % (i + 1)):
			hero.use_item(i)
	if event.is_action_pressed("camera_lock"):
		camera.locked = not camera.locked


func _order(fresh: bool) -> void:
	if not hero.alive:
		return
	if hovered and fresh:
		hero.order_attack(hovered)
		game.fx.order_ping(hovered.pos, true)
	else:
		var p := _mouse_ground()
		if not fresh and hero.attack_target != null:
			return
		hero.order_move(p)
		if fresh:
			game.fx.order_ping(hero.dest, false)


## Soupeř pod kurzorem, s malou tolerancí na obrazovce.
func _pick() -> Unit:
	var mouse := get_viewport().get_mouse_position()
	var best: Unit = null
	var best_d := INF
	for u in game.units:
		if u.team == hero.team or not u.can_be_hit() or not u.visible:
			continue
		var base := u.visual_position()
		if camera.is_position_behind(base):
			continue
		var a := camera.unproject_position(base)
		var b := camera.unproject_position(base + Vector3(0, u.height * 0.85, 0))
		var width := absf(camera.unproject_position(base + camera.basis.x * u.radius * 0.01).x - a.x)
		var d := Geometry2D.get_closest_point_to_segment(mouse, a, b).distance_to(mouse) - width - 8.0
		if d < 0.0 and d < best_d:
			best_d = d
			best = u
	return best


func _process(delta: float) -> void:
	camera.follow = Input.is_action_pressed("camera_center")
	hovered = _pick() if game.running else null
	if aiming != "" and (not hero.can_cast(aiming) or not game.running):
		aiming = ""
	_map_look = _map_look and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	camera.look_away = _map_look
	if _map_look:
		camera.snap_to(Arena.to_world(hud.minimap.to_place(get_viewport().get_mouse_position())))
	# Držené pravé tlačítko vede hrdinu za kurzorem.
	if game.running and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not hud.over_minimap(get_viewport().get_mouse_position()) and not hud.shop.covers(get_viewport().get_mouse_position()):
		_hold_time += delta
		if _hold_time > 0.12:
			_hold_time = 0.0
			_order(false)
	else:
		_hold_time = -0.15
	show_me()
	_show_hover()
	_show_aim()
	_show_tower_range()


## Zelený kruh pod vlastním hrdinou, aby se v týmovém souboji neztratil.
func show_me() -> void:
	_my_ring.visible = hero.alive and not hero.untargetable
	_my_ring.position = hero.visual_position() + Vector3(0, 0.05, 0)
	_my_ring.scale = Vector3.ONE * (hero.radius * 0.01 + 0.35)


func _show_hover() -> void:
	_hover_ring.visible = hovered != null
	if hovered:
		_hover_ring.position = hovered.visual_position() + Vector3(0, 0.06, 0)
		_hover_ring.scale = Vector3.ONE * (hovered.radius * 0.01 + 0.18)


func _show_aim() -> void:
	for m: MeshInstance3D in [_circle, _reach, _strip, _fan]:
		m.visible = false
	if aiming == "" or not hero.alive:
		return
	var a := hero.skill(aiming)
	var here := hero.visual_position()
	var target := hero.kit.aim(aiming, _mouse_ground())
	var color: Color = a["color"]
	var reach: float = a.get("range", 0.0)
	var type: String = a["aim"]
	if type in ["circle", "dash", "ally", "foe"] and reach < 3000.0:
		_ring(_reach, here, reach, Color(color, 0.55))
	match type:
		"line":
			var d := (target - hero.pos).normalized()
			var length := minf(reach, 3000.0) * 0.01
			_strip.visible = true
			_strip.position = here + Vector3(d.x, 0, d.y) * length * 0.5 + Vector3(0, 0.06, 0)
			_strip.rotation.y = atan2(-d.x, -d.y)
			_strip.scale = Vector3(a["width"] * 0.01 + 0.15, 1, length * 0.5)
			_strip.material_override.set_shader_parameter("color", color)
		"cone":
			var d := (target - hero.pos).normalized()
			if _fan_for != hero.hero_id + aiming:
				_fan_for = hero.hero_id + aiming
				_fan.mesh = fan_mesh(reach * 0.01, a["angle"])
			_fan.visible = true
			_fan.position = here + Vector3(0, 0.07, 0)
			_fan.rotation.y = atan2(-d.x, -d.y)
			(_fan.material_override as StandardMaterial3D).albedo_color = Color(color, 0.35)
		"self":
			if a.has("radius"):
				_ring(_circle, here, a["radius"], color)
		"ally", "foe":
			if hero.kit.has_target(aiming, _mouse_ground()):
				_ring(_circle, Arena.to_world(target), 90.0, color)
		_:
			_ring(_circle, Arena.to_world(target), a.get("radius", 60.0), color)


func _ring(m: MeshInstance3D, at: Vector3, r: float, color: Color) -> void:
	m.visible = true
	m.position = Vector3(at.x, at.y + 0.06, at.z)
	m.scale = Vector3.ONE * r * 0.01
	m.material_override.set_shader_parameter("color", color)


func _show_tower_range() -> void:
	_tower_ring.visible = false
	if not hero.alive:
		return
	for s in game.structures:
		if s.alive and s.team != hero.team and s.kind == Unit.Kind.TOWER and s.edge_distance(hero) < s.attack_range + 260.0:
			_tower_ring.visible = true
			_tower_ring.position = Arena.to_world(s.pos, 0.055)
			_tower_ring.scale = Vector3.ONE * (s.attack_range + s.radius + hero.radius) * 0.01
			_tower_ring.material_override.set_shader_parameter("energy", 3.0 if s.attack_target == hero else 1.0)
