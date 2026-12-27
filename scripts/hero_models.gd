class_name HeroModels
## Postavy hrdinů z jednoduchých tvarů, podle schválených obrázků. Dark Horn je v models.gd.

const O := Vector3.ZERO


static func dress(h: Hero) -> void:
	if KostraPose.has_model(h.hero_id):
		KostraPose.dress(h, 1.22 if h.hero_id == "bastin" else 1.18)
		h.pose = KostraPose.new(h, "melee" if h.hero_id == "bastin" else "cast")
		return
	if h.hero_id == "dark-horn":
		Models.dress_dark_horn(h)
		h.pose = DarkHornPose.new(h)
		return
	var root := Node3D.new()
	root.name = "Model"
	root.rotation.y = atan2(-h.facing.x, -h.facing.y)
	h.add_child(root)
	h.model = root
	var b := Models.pivot(root, "Body")
	var style := "melee"
	match h.hero_id:
		"naela": style = _naela(b, h)
		"ishara": style = _ishara(b, h)
		"bastin": _bastin(b, h)
		"gromar": style = _gromar(b, h)
		"brenna": style = _brenna(b, h)
		"kiril": style = _kiril(b, h)
		"taron": _taron(b, h)
		"murgan": style = _murgan(b, h)
		"vandal": style = _vandal(b, h)
		"saimon": style = _saimon(b, h)
		"liora": style = _liora(b, h)
		"ramona": style = _ramona(b, h)
		"dexa": style = _dexa(b, h)
		"orsek": style = _orsek(b, h)
	for part: Node3D in b.get_children():
		if part is not MeshInstance3D and part.name != "Torso" and not part.has_meta("live"):
			_bake(part, h)
	_bake(b.get_node("Torso"), h)
	h.pose = HeroPose.new(h, style)


## Spojí díly jedné končetiny. Živé díly (kladivo, čepele) si nechají vlastní uzel.
static func _bake(part: Node3D, h: Hero) -> void:
	var live: Array[Node3D] = []
	for c in part.get_children():
		if c.has_meta("live"):
			live.append(c)
			part.remove_child(c)
	if part.get_child_count() > 0:
		Models.bake(part, "%s%d%s" % [h.hero_id, h.team, part.name])
	for c in live:
		part.add_child(c)


static func _m(color: Color, rough := 0.8, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	# Kov bez odlesků okolí by byl černý, proto je světlejší a méně kovový.
	return Models.mat(color.lightened(0.18) if metal > 0.5 else color, maxf(rough, 0.35), metal * 0.45, glow)


static func _t(points: Array, radii: Array, sides := 10) -> ArrayMesh:
	return Models.tube(points, radii, sides)


## Týmová barva se ukáže na látce, aby šlo v boji rychle poznat, kdo je kdo.
static func _cloth(color: Color, h: Hero, part := 0.3) -> StandardMaterial3D:
	var m := _m(color.lerp(Models.TEAM[h.team] * 0.55, part), 0.85)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.rim_enabled = true
	m.rim = 0.5
	return m


## Základ těla. k je mohutnost ramen a paží, tall výška v metrech.
static func _human(b: Node3D, tall: float, k: float, skin: Material, top: Material, legs: Material, boots: Material) -> Dictionary:
	b.scale = Vector3.ONE * tall / 2.0
	var torso := Models.pivot(b, "Torso")
	var chest := Models.add(torso, _t([Vector3(0, 0.92, 0), Vector3(0, 1.12, 0), Vector3(0, 1.38, -0.02), Vector3(0, 1.54, 0), Vector3(0, 1.62, 0)],
		[0.2 * k, 0.19 * k, 0.27 * k, 0.24 * k, 0.09], 14), top)
	chest.scale = Vector3(1.0, 1.0, 0.78)
	Models.add(torso, _t([Vector3(0, 1.55, 0), Vector3(0, 1.72, -0.01)], [0.075 * sqrt(k), 0.07], 8), skin)
	Models.add(torso, Models.sphere(0.135, 1.22), skin, Vector3(0, 1.82, -0.02))
	var out := {"torso": torso}
	for s: float in [-1.0, 1.0]:
		var side := "R" if s > 0.0 else "L"
		var leg := Models.pivot(b, "Leg" + side, Vector3(0.115 * k * s, 0.95, 0))
		Models.add(leg, _t([O, Vector3(0, -0.28, -0.03), Vector3(0, -0.5, 0)], [0.125 * k, 0.11 * k, 0.085 * k], 9), legs)
		Models.add(leg, _t([Vector3(0, -0.45, 0), Vector3(0, -0.66, 0.02), Vector3(0, -0.88, 0.01)], [0.09 * k, 0.095 * k, 0.07 * k], 9), boots)
		Models.add(leg, Models.box(0.13 * k, 0.09, 0.28), boots, Vector3(0, -0.9, -0.07))
		var arm := Models.pivot(b, "Arm" + side, Vector3(0.275 * k * s, 1.47, 0))
		Models.add(arm, Models.sphere(0.125 * k), top, Vector3(-0.015 * s, 0.0, 0))
		Models.add(arm, _t([O, Vector3(0.02 * s, -0.18, 0), Vector3(0.03 * s, -0.34, 0)], [0.1 * k, 0.085 * k, 0.065 * k], 9), top)
		Models.add(arm, _t([Vector3(0.03 * s, -0.32, 0), Vector3(0.03 * s, -0.48, -0.03), Vector3(0.02 * s, -0.62, -0.06)], [0.066 * k, 0.07 * k, 0.045 * k], 9), skin)
		Models.add(arm, Models.sphere(0.062 * k), skin, Vector3(0.02 * s, -0.67, -0.07))
		out["arm" + side] = arm
		out["leg" + side] = leg
	return out


static func _belt(torso: Node3D, k: float, leather: Material, gold: Material) -> void:
	Models.add(torso, _t([Vector3(0, 0.93, 0), Vector3(0, 1.02, 0)], [0.225 * k, 0.215 * k], 14), leather)
	Models.add(torso, Models.box(0.1, 0.09, 0.04), gold, Vector3(0, 0.98, -0.2 * k))


static func _pauldron(arm: Node3D, r: float, m: Material) -> void:
	var p := Models.add(arm, Models.sphere(r, 0.8), m, Vector3(0, 0.03, 0))
	p.scale = Vector3(1.1, 0.8, 1.1)


static func _cape(torso: Node3D, m: Material, length: float, wide: float) -> void:
	Models.add(torso, _t([Vector3(0, 1.57, 0.1), Vector3(0, 1.3, 0.24), Vector3(0, 0.9, 0.34), Vector3(0, 1.55 - length, 0.5)], [0.16, wide * 0.8, wide, wide * 1.1], 10), m).scale = Vector3(1, 1, 0.55)


static func _skirt(torso: Node3D, m: Material, low: float, wide: float, folds := 9) -> void:
	Models.add(torso, Models.robe([Vector2(wide, low), Vector2(wide * 0.8, lerpf(low, 1.0, 0.5)), Vector2(0.21, 1.0), Vector2(0.2, 1.1)], folds, 0.12, 0.06), m)


static func _hair(torso: Node3D, m: Material, long: float) -> void:
	Models.add(torso, Models.sphere(0.155, 1.1), m, Vector3(0, 1.87, 0.03))
	if long > 0.0:
		Models.add(torso, _t([Vector3(0, 1.88, 0.08), Vector3(0, 1.68, 0.15), Vector3(0, 1.8 - long, 0.2)], [0.13, 0.13, 0.03], 8), m)


static func _eyes(torso: Node3D, color: Color, y := 1.83) -> void:
	for s: float in [-1.0, 1.0]:
		Models.add(torso, Models.sphere(0.018), _m(color, 0.3, 0.0, 4.0), Vector3(0.05 * s, y, -0.145))


static func _live(parent: Node3D, node_name: String, at: Vector3) -> Node3D:
	var n := Models.pivot(parent, node_name, at)
	n.set_meta("live", true)
	return n


static func _shine(parent: Node3D, color: Color, reach := 3.0, energy := 1.6) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	parent.add_child(l)


static func _hand(p: Dictionary, side: String) -> Node3D:
	var s := 1.0 if side == "R" else -1.0
	return _live(p["arm" + side], "Hand", Vector3(0.02 * s, -0.68, -0.08))


# --- Midlaneři ---

static func _naela(b: Node3D, h: Hero) -> String:
	var skin := _m(Color(0.78, 0.62, 0.54), 0.6)
	var dress_ := _cloth(Color(0.08, 0.25, 0.42), h)
	var p := _human(b, 2.05, 0.82, skin, dress_, skin, skin)
	var gold := _m(Models.GOLD, 0.35, 0.8)
	_skirt(p["torso"], dress_, 0.2, 0.42, 12)
	_belt(p["torso"], 0.86, gold, gold)
	_hair(p["torso"], _m(Color(0.05, 0.04, 0.06), 0.5), 0.75)
	_eyes(p["torso"], Color(0.4, 0.85, 1.0))
	var water := _m(Color(0.35, 0.75, 1.0, 0.75), 0.05, 0.1, 1.2)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var spear := _hand(p, "R")
	Models.add(spear, _t([Vector3(0, 0, 0.7), O, Vector3(0, 0, -0.8), Vector3(0, 0, -1.1)], [0.02, 0.05, 0.07, 0.0], 7), water)
	_shine(spear, Color(0.3, 0.7, 1.0))
	var swirl := _live(b, "Spin", Vector3(0, 0.35, 0))
	for i in 3:
		var a := TAU * i / 3.0
		var pts := []
		for j in 7:
			var q := a + j * 0.3
			pts.append(Vector3(sin(q) * 0.62, 0.1 * j - 0.1, cos(q) * 0.62))
		Models.add(swirl, _t(pts, [0.0, 0.05, 0.07, 0.07, 0.06, 0.04, 0.0], 6), water)
	return "cast"


static func _ishara(b: Node3D, h: Hero) -> String:
	var skin := _m(Color(0.62, 0.43, 0.32), 0.6)
	var white := _cloth(Color(0.60, 0.55, 0.45), h, 0.18)
	var night := _cloth(Color(0.06, 0.09, 0.28), h, 0.2)
	var p := _human(b, 2.05, 0.84, skin, white, white, skin)
	var gold := _m(Models.GOLD, 0.3, 0.8, 0.2)
	_skirt(p["torso"], white, 0.12, 0.44, 11)
	Models.add(p["torso"], Models.robe([Vector2(0.47, 0.16), Vector2(0.38, 0.6), Vector2(0.24, 1.02), Vector2(0.26, 1.4), Vector2(0.14, 1.6)], 9, 0.1, 0.06), night, Vector3(0.05, 0, 0.05))
	_belt(p["torso"], 0.95, gold, gold)
	_hair(p["torso"], _m(Color(0.1, 0.06, 0.05), 0.5), 0.6)
	Models.add(p["torso"], _t([Vector3(0, 1.92, 0), Vector3(0, 1.96, 0)], [0.17, 0.16], 14), gold)
	var sun := _hand(p, "R")
	Models.add(sun, Models.sphere(0.13), _m(Color(1.0, 0.6, 0.15), 0.4, 0.0, 4.0), Vector3(0, 0, -0.25))
	_shine(sun, Color(1.0, 0.6, 0.2), 2.2, 0.6)
	var moon := _hand(p, "L")
	Models.add(moon, Models.sphere(0.11), _m(Color(0.65, 0.75, 1.0), 0.6, 0.0, 2.4), Vector3(0, 0, -0.25))
	return "cast"


# --- Toplaneři ---

static func _bastin(b: Node3D, h: Hero) -> void:
	var skin := _m(Color(0.72, 0.52, 0.42), 0.6)
	var iron := _m(Color(0.32, 0.31, 0.34), 0.4, 0.75)
	var leather := _m(Color(0.16, 0.1, 0.08), 0.8)
	var p := _human(b, 2.25, 1.25, skin, skin, _cloth(Color(0.2, 0.1, 0.09), h), leather)
	_belt(p["torso"], 1.3, leather, _m(Models.GOLD, 0.35, 0.8))
	_skirt(p["torso"], _cloth(Color(0.4, 0.07, 0.07), h), 0.5, 0.36, 7)
	_cape(p["torso"], _cloth(Color(0.42, 0.06, 0.06), h), 1.25, 0.34)
	var fur := _m(Color(0.42, 0.36, 0.3), 1.0)
	for i in 9:
		var a := PI * (i / 8.0 - 0.5)
		Models.add(p["torso"], Models.prism(0.0, 0.11, 0.26, 5), fur, Vector3(sin(a) * 0.3, 1.58, cos(a) * 0.17), Vector3(cos(a) * 1.3, 0, -sin(a) * 1.3))
	_pauldron(p["armR"], 0.2, iron)
	_pauldron(p["armL"], 0.17, fur)
	Models.add(p["torso"], Models.sphere(0.1, 1.1), _m(Color(0.2, 0.12, 0.08), 0.9), Vector3(0, 1.73, -0.08))
	Models.add(p["torso"], Models.sphere(0.14, 0.7), _m(Color(0.2, 0.12, 0.08), 0.9), Vector3(0, 1.93, 0.01))
	var hammer := _hand(p, "R")
	Models.add(hammer, Models.prism(0.032, 0.036, 1.7, 7), leather, Vector3(0, 0, -0.35), Vector3(PI / 2, 0, 0))
	Models.add(hammer, Models.box(0.62, 0.32, 0.34), iron, Vector3(0, 0, -1.15))
	for s: float in [-1.0, 1.0]:
		Models.add(hammer, Models.box(0.03, 0.2, 0.2), _m(Color(1.0, 0.35, 0.1), 0.4, 0.0, 3.0), Vector3(0.315 * s, 0, -1.15))


static func _gromar(b: Node3D, h: Hero) -> String:
	var rock := _m(Color(0.29, 0.26, 0.26), 0.95)
	var pale := _m(Color(0.4, 0.36, 0.34), 0.95)
	var lava := _m(Color(1.0, 0.32, 0.06), 0.4, 0.0, 2.8)
	var iron := _m(Color(0.15, 0.13, 0.14), 0.4, 0.7)
	var p := _human(b, 2.65, 1.5, rock, rock, rock, pale)
	var t: Node3D = p["torso"]
	Models.add(t, Models.sphere(0.42, 0.85), pale, Vector3(0, 1.4, 0))
	for i in 7:
		Models.add(t, Models.box(0.035, 0.26, 0.03), lava, Vector3((i - 3) * 0.1, 1.2 + 0.1 * (i % 3), -0.37 + 0.03 * absf(i - 3)), Vector3(0, 0, 0.5 * ((i % 3) - 1)))
	Models.add(t, _t([Vector3(0, 1.74, -0.1), Vector3(0, 1.55, -0.24), Vector3(0, 1.32, -0.32)], [0.13, 0.12, 0.0], 7), pale)
	_eyes(t, Color(1.0, 0.5, 0.1), 1.85)
	_skirt(t, _cloth(Color(0.24, 0.13, 0.1), h, 0.4), 0.5, 0.42, 6)
	# Klíč od bran na řetězu
	var gold := _m(Models.GOLD, 0.35, 0.8)
	Models.add(t, Models.box(0.05, 0.3, 0.03), gold, Vector3(0, 1.28, -0.43))
	Models.add(t, Models.box(0.12, 0.05, 0.03), gold, Vector3(0.05, 1.16, -0.43))
	for s: String in ["R", "L"]:
		_pauldron(p["arm" + s], 0.27, iron)
		Models.add(p["arm" + s], Models.prism(0.0, 0.1, 0.35, 5), pale, Vector3(0.12 if s == "R" else -0.12, 0.2, 0), Vector3(0, 0, -0.5 if s == "R" else 0.5))
		Models.add(p["arm" + s], Models.box(0.3, 0.28, 0.32), rock, Vector3(0, -0.68, -0.08))
		Models.add(p["arm" + s], Models.box(0.31, 0.04, 0.33), lava, Vector3(0, -0.6, -0.08))
	return "fists"


static func _brenna(b: Node3D, h: Hero) -> String:
	var skin := _m(Color(0.8, 0.6, 0.5), 0.6)
	var leather := _m(Color(0.2, 0.13, 0.1), 0.8)
	var iron := _m(Color(0.35, 0.34, 0.37), 0.35, 0.8)
	var ember := _m(Color(1.0, 0.42, 0.08), 0.35, 0.0, 3.0)
	var p := _human(b, 2.15, 1.05, skin, leather, _cloth(Color(0.16, 0.12, 0.12), h), leather)
	_belt(p["torso"], 1.1, leather, iron)
	_skirt(p["torso"], _cloth(Color(0.3, 0.17, 0.1), h), 0.55, 0.31, 5)
	var red := _m(Color(0.6, 0.2, 0.07), 0.6)
	_hair(p["torso"], red, 0.0)
	Models.add(p["torso"], _t([Vector3(0.05, 1.95, 0.1), Vector3(0.1, 1.7, 0.2), Vector3(0.14, 1.4, 0.2)], [0.07, 0.06, 0.02], 7), red)
	_pauldron(p["armL"], 0.17, iron)
	Models.add(p["torso"], Models.sphere(0.2, 0.8), iron, Vector3(0, 1.36, -0.06))
	for side: String in ["R", "L"]:
		var hand := _hand(p, side)
		var blade := _live(hand, "Blade", O)
		Models.add(blade, Models.box(0.12, 0.035, 0.85), iron, Vector3(0, 0, -0.5))
		Models.add(blade, Models.box(0.035, 0.04, 0.88), ember, Vector3(0.06, 0, -0.5))
		Models.add(blade, Models.prism(0.03, 0.03, 0.22, 6), leather, O, Vector3(PI / 2, 0, 0))
	var hammer := _live(p["armR"].get_node("Hand"), "Hammer", O)
	Models.add(hammer, Models.prism(0.032, 0.035, 1.1, 7), leather, Vector3(0, 0, -0.3), Vector3(PI / 2, 0, 0))
	Models.add(hammer, Models.box(0.5, 0.26, 0.28), iron, Vector3(0, 0, -0.85))
	Models.add(hammer, Models.box(0.03, 0.2, 0.2), ember, Vector3(0.25, 0, -0.85))
	_shine(hammer, Color(1.0, 0.45, 0.1), 2.5, 1.0)
	return "dual"


# --- Jungleři ---

static func _kiril(b: Node3D, h: Hero) -> String:
	var dark := _m(Color(0.05, 0.06, 0.09), 0.5, 0.3)
	var cloth := _cloth(Color(0.05, 0.06, 0.1), h, 0.25)
	var p := _human(b, 2.1, 0.98, dark, dark, cloth, dark)
	_belt(p["torso"], 1.02, _m(Color(0.16, 0.12, 0.1), 0.8), _m(Color(0.5, 0.5, 0.55), 0.3, 0.9))
	Models.add(p["torso"], Models.robe([Vector2(0.25, 1.52), Vector2(0.23, 1.72), Vector2(0.2, 1.95), Vector2(0.03, 2.08)], 3, 0.04, 0.03), cloth, Vector3(0, 0, 0.04))
	_eyes(p["torso"], Color(0.4, 1.0, 0.95), 1.84)
	_cape(p["torso"], cloth, 1.1, 0.24)
	var steel := _m(Color(0.25, 0.4, 0.42), 0.2, 0.85)
	var edge := _m(Color(0.35, 1.0, 0.9), 0.3, 0.0, 2.6)
	for side: String in ["R", "L"]:
		var hand := _hand(p, side)
		Models.add(hand, _t([Vector3(0, 0, 0.1), Vector3(0, 0.02, -0.35), Vector3(0, 0.12, -0.75)], [0.03, 0.055, 0.0], 5), steel)
		Models.add(hand, _t([Vector3(0, -0.04, -0.1), Vector3(0, -0.03, -0.4), Vector3(0, 0.1, -0.76)], [0.008, 0.018, 0.0], 5), edge)
	return "dual"


static func _taron(b: Node3D, h: Hero) -> void:
	var skin := _m(Color(0.66, 0.46, 0.34), 0.6)
	var leather := _m(Color(0.33, 0.25, 0.18), 0.85)
	var iron := _m(Color(0.42, 0.4, 0.38), 0.4, 0.7)
	var p := _human(b, 2.15, 1.12, skin, leather, _cloth(Color(0.3, 0.24, 0.19), h), leather)
	_belt(p["torso"], 1.18, _m(Color(0.17, 0.11, 0.08), 0.8), iron)
	_skirt(p["torso"], _cloth(Color(0.38, 0.32, 0.26), h, 0.35), 0.48, 0.33, 6)
	_pauldron(p["armR"], 0.17, iron)
	_pauldron(p["armL"], 0.17, iron)
	_hair(p["torso"], _m(Color(0.07, 0.05, 0.04), 0.7), 0.0)
	Models.add(p["torso"], Models.sphere(0.09, 1.0), _m(Color(0.09, 0.06, 0.05), 0.9), Vector3(0, 1.74, -0.06))
	var sword := _hand(p, "R")
	Models.add(sword, Models.box(0.16, 0.035, 1.35), _m(Color(0.7, 0.72, 0.78), 0.18, 0.9), Vector3(0, 0, -0.95))
	Models.add(sword, Models.box(0.05, 0.045, 1.3), _m(Color(1.0, 0.8, 0.4), 0.3, 0.0, 1.8), Vector3(0, 0, -0.92))
	Models.add(sword, Models.box(0.34, 0.06, 0.07), iron, Vector3(0, 0, -0.24))
	Models.add(sword, Models.prism(0.03, 0.03, 0.42, 6), leather, Vector3(0, 0, -0.02), Vector3(PI / 2, 0, 0))


static func _murgan(b: Node3D, h: Hero) -> String:
	var fur := _m(Color(0.2, 0.14, 0.1), 1.0)
	var pale := _m(Color(0.55, 0.5, 0.42), 1.0)
	var claw := _m(Color(0.72, 0.66, 0.55), 0.4)
	var glow := _m(Color(0.3, 1.0, 0.75), 0.4, 0.0, 2.6)
	var p := _human(b, 2.1, 1.35, fur, fur, _cloth(Color(0.25, 0.2, 0.17), h), fur)
	var t: Node3D = p["torso"]
	# Hrb, vlčí hlava s bílým pruhem a uši
	Models.add(t, Models.sphere(0.4, 0.95), fur, Vector3(0, 1.42, 0.12))
	Models.add(t, _t([Vector3(0, 1.8, 0.05), Vector3(0, 1.8, -0.15), Vector3(0, 1.72, -0.38), Vector3(0, 1.69, -0.46)], [0.14, 0.16, 0.08, 0.03], 9), fur)
	Models.add(t, _t([Vector3(0, 1.96, 0.05), Vector3(0, 1.93, -0.2), Vector3(0, 1.8, -0.4)], [0.05, 0.05, 0.03], 6), pale)
	for s: float in [-1.0, 1.0]:
		Models.add(t, Models.prism(0.0, 0.065, 0.2, 5), fur, Vector3(0.11 * s, 1.99, 0.02), Vector3(0, 0, -0.35 * s))
		Models.add(t, Models.sphere(0.022), _m(Color(1.0, 0.65, 0.2), 0.3, 0.0, 3.5), Vector3(0.08 * s, 1.86, -0.24))
		Models.add(t, Models.prism(0.0, 0.015, 0.07, 4), claw, Vector3(0.04 * s, 1.67, -0.4), Vector3(PI, 0, 0))
	for i in 6:
		Models.add(t, Models.prism(0.09, 0.02, 0.05, 8), glow, Vector3((i % 3 - 1) * 0.17, 1.62 - 0.1 * (i / 3), 0.38 + 0.05 * (i / 3)), Vector3(0.8, 0, 0))
	_belt(t, 1.3, _m(Color(0.24, 0.15, 0.1), 0.8), _m(Color(0.5, 0.45, 0.4), 0.4, 0.6))
	for side: String in ["R", "L"]:
		var arm: Node3D = p["arm" + side]
		Models.add(arm, _t([Vector3(0, -0.3, 0), Vector3(0, -0.55, -0.04), Vector3(0, -0.72, -0.08)], [0.12, 0.17, 0.12], 8), fur)
		for i in 4:
			Models.add(arm, _t([Vector3((i - 1.5) * 0.065, -0.76, -0.1), Vector3((i - 1.5) * 0.08, -0.92, -0.24), Vector3((i - 1.5) * 0.08, -1.0, -0.42)], [0.035, 0.03, 0.0], 5), claw)
	b.get_node("Torso").rotation.x = 0.16
	return "claws"


# --- AD carry ---

static func _vandal(b: Node3D, h: Hero) -> String:
	var skin := _m(Color(0.78, 0.58, 0.47), 0.6)
	var coat := _cloth(Color(0.36, 0.26, 0.17), h)
	var brass := _m(Color(0.55, 0.4, 0.2), 0.35, 0.85)
	var iron := _m(Color(0.2, 0.19, 0.21), 0.4, 0.8)
	var p := _human(b, 2.15, 1.05, skin, coat, _m(Color(0.17, 0.14, 0.12), 0.9), _m(Color(0.2, 0.13, 0.09), 0.8))
	_belt(p["torso"], 1.08, _m(Color(0.2, 0.12, 0.08), 0.8), brass)
	_skirt(p["torso"], coat, 0.35, 0.36, 5)
	_hair(p["torso"], _m(Color(0.13, 0.08, 0.05), 0.8), 0.0)
	Models.add(p["torso"], _t([Vector3(0, 1.55, 0), Vector3(0, 1.66, 0)], [0.17, 0.14], 10), _cloth(Color(0.55, 0.47, 0.33), h, 0.45))
	for s: float in [-1.0, 1.0]:
		Models.add(p["torso"], Models.prism(0.05, 0.05, 0.04, 10), _m(Color(0.3, 0.9, 0.95), 0.2, 0.0, 1.8), Vector3(0.06 * s, 1.94, -0.13), Vector3(PI / 2 - 0.3, 0, 0))
	var gun := _live(b, "Gun", Vector3(0.12, 1.12, -0.35))
	Models.add(gun, Models.prism(0.17, 0.15, 1.25, 12), iron, Vector3(0, 0, -0.45), Vector3(-PI / 2, 0, 0))
	for z: float in [0.1, -0.35, -0.8, -1.05]:
		Models.add(gun, Models.prism(0.2, 0.2, 0.08, 12), brass, Vector3(0, 0, z), Vector3(PI / 2, 0, 0))
	Models.add(gun, Models.prism(0.13, 0.13, 0.04, 12), _m(Color(0.35, 1.0, 0.95), 0.3, 0.0, 4.0), Vector3(0, 0, -1.09), Vector3(PI / 2, 0, 0))
	Models.add(gun, Models.box(0.2, 0.16, 0.35), _m(Color(0.55, 0.25, 1.0), 0.3, 0.0, 2.6), Vector3(0, 0.12, -0.1))
	Models.add(gun, Models.box(0.1, 0.25, 0.4), iron, Vector3(0, -0.05, 0.35))
	_shine(gun, Color(0.4, 0.9, 1.0), 2.6, 1.2)
	return "cannon"


static func _saimon(b: Node3D, h: Hero) -> String:
	var skin := _m(Color(0.72, 0.53, 0.42), 0.6)
	var coat := _cloth(Color(0.09, 0.2, 0.25), h)
	var gold := _m(Models.GOLD, 0.35, 0.8)
	var p := _human(b, 2.15, 1.0, skin, coat, _m(Color(0.16, 0.13, 0.12), 0.9), _m(Color(0.12, 0.08, 0.06), 0.8))
	var red := _cloth(Color(0.5, 0.1, 0.08), h, 0.4)
	_skirt(p["torso"], coat, 0.25, 0.38, 5)
	Models.add(p["torso"], _t([Vector3(0, 0.92, 0), Vector3(0, 1.06, 0)], [0.225, 0.215], 14), red)
	_hair(p["torso"], _m(Color(0.07, 0.05, 0.04), 0.8), 0.4)
	Models.add(p["torso"], Models.sphere(0.07, 1.0), _m(Color(0.08, 0.05, 0.04), 0.9), Vector3(0, 1.72, -0.08))
	# Třírohý klobouk
	var felt := _m(Color(0.07, 0.06, 0.07), 0.9)
	Models.add(p["torso"], Models.prism(0.13, 0.16, 0.16, 10), felt, Vector3(0, 2.0, 0))
	for i in 3:
		var a := TAU * i / 3.0 + PI
		Models.add(p["torso"], Models.box(0.44, 0.13, 0.03), felt, Vector3(sin(a) * 0.17, 1.98, cos(a) * 0.17), Vector3(-0.3, a, 0))
		Models.add(p["torso"], Models.box(0.44, 0.02, 0.035), gold, Vector3(sin(a) * 0.19, 2.045, cos(a) * 0.19), Vector3(-0.3, a, 0))
	for side: String in ["R", "L"]:
		var gun := _hand(p, side)
		var color := Color(0.35, 1.0, 0.85) if side == "R" else Color(0.7, 0.4, 1.0)
		Models.add(gun, Models.prism(0.035, 0.045, 0.42, 8), _m(Color(0.25, 0.22, 0.22), 0.3, 0.85), Vector3(0, 0.03, -0.25), Vector3(-PI / 2, 0, 0))
		Models.add(gun, Models.box(0.05, 0.14, 0.08), _m(Color(0.3, 0.17, 0.09), 0.7), Vector3(0, -0.04, 0.0), Vector3(-0.4, 0, 0))
		Models.add(gun, Models.sphere(0.045), _m(color, 0.3, 0.0, 4.0), Vector3(0, 0.03, -0.46))
	return "guns"


static func _liora(b: Node3D, h: Hero) -> String:
	var skin := _m(Color(0.82, 0.66, 0.55), 0.6)
	var leaf := _cloth(Color(0.2, 0.27, 0.11), h, 0.25)
	var bark := _m(Color(0.27, 0.19, 0.11), 0.9)
	var p := _human(b, 2.05, 0.86, skin, leaf, bark, bark)
	_belt(p["torso"], 0.9, bark, _m(Models.GOLD, 0.4, 0.7))
	for i in 10:
		var a := TAU * i / 10.0
		Models.add(p["torso"], Models.prism(0.0, 0.09, 0.42, 4), leaf, Vector3(sin(a) * 0.2, 0.78, cos(a) * 0.17), Vector3(PI - cos(a) * 0.3, 0, -sin(a) * 0.3))
	_hair(p["torso"], _m(Color(0.75, 0.62, 0.35), 0.6), 0.6)
	_cape(p["torso"], leaf, 0.85, 0.2)
	for s: float in [-1.0, 1.0]:
		Models.add(p["torso"], Models.prism(0.0, 0.03, 0.16, 4), skin, Vector3(0.15 * s, 1.86, 0.01), Vector3(0, 0, -1.1 * s))
	var bow := _hand(p, "L")
	Models.add(bow, _t([Vector3(0, 0.85, 0.22), Vector3(0, 0.45, -0.04), Vector3(0, 0, -0.12), Vector3(0, -0.45, -0.04), Vector3(0, -0.85, 0.22)], [0.012, 0.035, 0.045, 0.035, 0.012], 6), bark)
	Models.add(bow, Models.prism(0.006, 0.006, 1.7, 4), _m(Color(0.9, 1.0, 0.6), 0.3, 0.0, 3.0), Vector3(0, 0, 0.22))
	var arrow := _live(bow, "Arrow", O)
	Models.add(arrow, Models.prism(0.012, 0.012, 0.8, 5), _m(Color(1.0, 0.95, 0.55), 0.3, 0.0, 4.0), Vector3(0, 0, -0.1), Vector3(PI / 2, 0, 0))
	return "bow"


# --- Supporti ---

static func _ramona(b: Node3D, h: Hero) -> String:
	var skin := _m(Color(0.75, 0.52, 0.38), 0.6)
	var coat := _m(Color(0.52, 0.3, 0.16), 0.9)
	var cream := _m(Color(0.8, 0.7, 0.55), 0.9)
	var leather := _cloth(Color(0.24, 0.16, 0.1), h, 0.2)
	var p := _human(b, 2.1, 0.85, skin, leather, coat, coat)
	# Místo dvou nohou tělo antilopy se čtyřma
	for side: String in ["L", "R"]:
		var old: Node3D = p["leg" + side]
		b.remove_child(old)
		old.free()
	var t: Node3D = p["torso"]
	Models.add(t, _t([Vector3(0, 1.12, -0.02), Vector3(0, 0.98, 0.0), Vector3(0, 0.88, 0.3), Vector3(0, 0.9, 0.75), Vector3(0, 0.92, 1.02), Vector3(0, 0.95, 1.12)], [0.17, 0.24, 0.27, 0.25, 0.23, 0.1], 12), coat)
	Models.add(t, _t([Vector3(0, 1.02, 1.08), Vector3(0, 1.08, 1.22), Vector3(0, 0.92, 1.3)], [0.05, 0.07, 0.01], 6), cream)
	for i in 16:
		var a := (i % 4 - 1.5) * 0.5
		Models.add(t, Models.sphere(0.024), cream, Vector3(sin(a) * 0.25, 0.9 + cos(a) * 0.24, 0.25 + (i / 4) * 0.21 + 0.05 * (i % 2)))
	for s: float in [-1.0, 1.0]:
		for front: bool in [true, false]:
			var leg := Models.pivot(b, ("Leg" if front else "Back") + ("R" if s > 0.0 else "L"), Vector3(0.15 * s, 0.85, 0.08 if front else 0.9))
			Models.add(leg, _t([O, Vector3(0, -0.3, -0.02 if front else 0.06), Vector3(0, -0.45, 0), Vector3(0, -0.78, -0.02)], [0.12, 0.075, 0.05, 0.038], 8), coat)
			Models.add(leg, Models.prism(0.04, 0.055, 0.09, 7), _m(Color(0.1, 0.08, 0.07), 0.5), Vector3(0, -0.81, -0.02))
		Models.add(t, _t([Vector3(0.07 * s, 1.95, 0), Vector3(0.15 * s, 2.1, 0.03), Vector3(0.12 * s, 2.28, 0.0), Vector3(0.17 * s, 2.42, 0.05)], [0.035, 0.03, 0.022, 0.0], 6), _m(Color(0.2, 0.14, 0.1), 0.6))
		Models.add(t, Models.prism(0.0, 0.05, 0.2, 4), coat, Vector3(0.18 * s, 1.88, 0.02), Vector3(0, 0, -1.3 * s))
	_hair(t, _m(Color(0.35, 0.16, 0.08), 0.7), 0.55)
	Models.add(t, _t([Vector3(0, 1.56, 0), Vector3(0, 1.64, 0)], [0.2, 0.13], 10), _cloth(Color(0.35, 0.37, 0.25), h, 0.5))
	var orb := _hand(p, "R")
	Models.add(orb, Models.sphere(0.1), _m(Color(0.4, 1.0, 0.4), 0.3, 0.0, 4.0), Vector3(0, 0, -0.2))
	_shine(orb, Color(0.4, 1.0, 0.4))
	return "deer"


static func _dexa(b: Node3D, h: Hero) -> String:
	var skin := _m(Color(0.74, 0.55, 0.44), 0.6)
	var plate := _m(Color(0.72, 0.6, 0.36), 0.28, 0.85)
	var cloth := _cloth(Color(0.55, 0.5, 0.42), h, 0.5)
	var p := _human(b, 2.15, 1.06, skin, plate, cloth, plate)
	_belt(p["torso"], 1.1, _m(Color(0.25, 0.16, 0.1), 0.8), plate)
	_skirt(p["torso"], cloth, 0.45, 0.33, 7)
	_cape(p["torso"], cloth, 1.2, 0.27)
	_hair(p["torso"], _m(Color(0.25, 0.13, 0.06), 0.7), 0.35)
	_pauldron(p["armR"], 0.18, plate)
	_pauldron(p["armL"], 0.18, plate)
	Models.add(p["torso"], Models.sphere(0.06), _m(Color(1.0, 0.85, 0.4), 0.3, 0.0, 4.0), Vector3(0, 1.4, -0.22))
	var shield := _hand(p, "L")
	var disc := Models.add(shield, Models.prism(0.42, 0.46, 0.07, 18), plate, Vector3(0, 0.05, -0.16), Vector3(PI / 2, 0, 0))
	disc.scale = Vector3(1, 1, 1.25)
	Models.add(shield, Models.prism(0.13, 0.16, 0.05, 14), _m(Color(1.0, 0.82, 0.35), 0.3, 0.0, 3.0), Vector3(0, 0.05, -0.21), Vector3(-PI / 2, 0, 0))
	for i in 8:
		var a := TAU * i / 8.0
		Models.add(shield, Models.box(0.035, 0.2, 0.03), _m(Color(1.0, 0.8, 0.35), 0.3, 0.0, 1.8), Vector3(sin(a) * 0.27, 0.05 + cos(a) * 0.32, -0.2), Vector3(0, 0, -a))
	_shine(shield, Color(1.0, 0.8, 0.4), 2.8, 1.2)
	var mace := _hand(p, "R")
	Models.add(mace, Models.prism(0.028, 0.03, 0.75, 7), _m(Color(0.3, 0.2, 0.12), 0.7), Vector3(0, 0, -0.25), Vector3(PI / 2, 0, 0))
	Models.add(mace, Models.sphere(0.12), plate, Vector3(0, 0, -0.65))
	return "shield"


static func _orsek(b: Node3D, h: Hero) -> String:
	var skin := _m(Color(0.72, 0.52, 0.42), 0.55)
	var coat := _cloth(Color(0.3, 0.08, 0.18), h, 0.22)
	var fur := _m(Color(0.32, 0.25, 0.18), 1.0)
	var p := _human(b, 2.05, 1.18, skin, coat, _m(Color(0.14, 0.11, 0.1), 0.9), _m(Color(0.12, 0.08, 0.06), 0.8))
	Models.add(p["torso"], Models.sphere(0.27, 0.95), coat, Vector3(0, 1.13, -0.07))
	_belt(p["torso"], 1.3, _m(Color(0.2, 0.12, 0.08), 0.8), _m(Models.GOLD, 0.35, 0.8))
	_skirt(p["torso"], coat, 0.2, 0.42, 6)
	Models.add(p["torso"], _t([Vector3(0, 1.52, 0), Vector3(0, 1.66, 0.01)], [0.24, 0.17], 10), fur)
	Models.add(p["torso"], _t([Vector3(0, 1.76, -0.09), Vector3(0, 1.62, -0.17), Vector3(0, 1.42, -0.23)], [0.1, 0.09, 0.0], 7), _m(Color(0.62, 0.6, 0.57), 0.9))
	Models.add(p["torso"], Models.box(0.09, 0.06, 0.03), _m(Color(0.03, 0.03, 0.04), 0.5), Vector3(0.055, 1.85, -0.14))
	var staff := _hand(p, "L")
	Models.add(staff, _t([Vector3(0, -0.95, 0), Vector3(0.02, 0, 0), Vector3(-0.02, 0.7, 0), Vector3(0.05, 0.95, -0.12), Vector3(0, 0.95, -0.28)], [0.03, 0.035, 0.035, 0.03, 0.015], 7), _m(Color(0.3, 0.2, 0.12), 0.85))
	Models.add(staff, Models.box(0.12, 0.17, 0.12), _m(Color(1.0, 0.7, 0.3), 0.3, 0.0, 3.5), Vector3(0, 0.8, -0.28))
	_shine(staff, Color(1.0, 0.7, 0.35))
	var pearls := _live(b, "Spin", Vector3(0, 1.35, 0))
	var pearl := _m(Color(0.1, 0.05, 0.17), 0.06, 0.65, 0.15)
	pearl.emission = Color(0.5, 0.2, 0.9)
	for i in 6:
		var a := TAU * i / 6.0
		Models.add(pearls, Models.sphere(0.05 + 0.02 * (i % 3)), pearl, Vector3(sin(a) * 0.62, 0.16 * sin(i * 2.0), cos(a) * 0.62))
	return "staff"
