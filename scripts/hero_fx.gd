class_name HeroFx
## Vzhled běžných schopností. Každý hrdina má svou hmotu (láva, voda, listí, temnota) a podle ní vypadá zásah, výbuch i záře.

## Z čeho kouzlo je. sheet a chips: co odletuje, crack: jak zem popraská, lift: jiskry stoupají místo padání.
const MATTER := {
	"energy": {"lit": Color(0.5, 0.48, 0.55), "dark": Color(0.1, 0.09, 0.13), "smoke": 0.25, "crack": 0.8},
	"blood": {"lit": Color(0.42, 0.12, 0.14), "dark": Color(0.06, 0.01, 0.02), "smoke": 0.4, "crack": 1.0, "chip": Color(0.2, 0.05, 0.07)},
	"void": {"lit": Color(0.24, 0.16, 0.36), "dark": Color(0.02, 0.01, 0.04), "smoke": 0.6, "crack": 0.8, "lift": 1.0},
	"weight": {"lit": Color(0.42, 0.5, 0.66), "dark": Color(0.07, 0.1, 0.18), "smoke": 0.45, "crack": 1.1, "chip": Color(0.3, 0.34, 0.44)},
	"water": {"lit": Color(0.75, 0.88, 0.95), "dark": Color(0.18, 0.3, 0.38), "smoke": 0.35, "drops": true},
	"lava": {"lit": Color(0.5, 0.42, 0.38), "dark": Color(0.1, 0.07, 0.06), "smoke": 0.5, "crack": 1.5, "chip": Color(0.3, 0.24, 0.22), "lift": 1.0, "hot": 0.35},
	"stone": {"lit": Color(0.68, 0.6, 0.52), "dark": Color(0.2, 0.16, 0.14), "smoke": 0.6, "crack": 0.5, "chip": Color(0.36, 0.3, 0.26)},
	"steel": {"lit": Color(0.55, 0.5, 0.45), "dark": Color(0.15, 0.12, 0.1), "smoke": 0.2, "sparks": 1.7},
	"sun": {"lit": Color(0.9, 0.8, 0.6), "dark": Color(0.4, 0.3, 0.18), "smoke": 0.16, "crack": 0.5, "lift": 1.0, "rays": true},
	"leaf": {"lit": Color(0.5, 0.56, 0.4), "dark": Color(0.1, 0.13, 0.07), "smoke": 0.25, "leaves": Color(0.45, 0.72, 0.24), "lift": 0.5},
	"claw": {"lit": Color(0.42, 0.38, 0.3), "dark": Color(0.1, 0.09, 0.07), "smoke": 0.4, "leaves": Color(0.3, 0.4, 0.2), "chip": Color(0.28, 0.22, 0.16)},
	"dust": {"lit": Color(0.78, 0.7, 0.52), "dark": Color(0.26, 0.2, 0.13), "smoke": 0.7, "chip": Color(0.6, 0.53, 0.38)},
	"storm": {"lit": Color(0.5, 0.52, 0.58), "dark": Color(0.12, 0.12, 0.16), "smoke": 0.35, "sparks": 1.5},
}
const OF := {
	"dark-horn": {"P": "blood", "Q": "blood", "W": "weight", "E": "void", "R": "void"},
	"naela": {"": "water"}, "nymera": {"": "water"}, "kiril": {"": "water"},
	"ishara": {"": "sun", "E": "void"}, "dexa": {"": "sun"}, "taron": {"": "sun"},
	"bastin": {"": "lava"}, "gromar": {"": "lava", "W": "stone"}, "brenna": {"": "lava", "W": "water", "E": "steel"},
	"murgan": {"": "claw", "W": "stone"}, "liora": {"": "leaf"}, "ramona": {"": "leaf", "E": "dust"},
	"vandal": {"": "energy", "W": "void", "E": "lava"}, "saimon": {"": "storm", "E": "steel"},
	"orsek": {"": "void"}, "rosnar": {"": "claw"},
}
const NIGHT := Color(0.5, 0.6, 1.0)

static var _by_color := {}


## Efekty dostávají jen barvu, hmota se pozná podle toho, čí barva to je.
static func matter(color: Color) -> Dictionary:
	if _by_color.is_empty():
		for id: String in HeroData.HEROES:
			var d := HeroData.of(id)
			var own: Dictionary = OF.get(id, {"": "energy"})
			for slot: String in ["R", "E", "W", "Q", "P"]:
				var c: Color = d["color"] if slot == "P" else d[slot].get("color", d["color"])
				_by_color[c.to_html(false)] = MATTER[own.get(slot, own.get("", "energy"))]
	return _by_color.get(color.to_html(false), MATTER["energy"])


static func _spot(fx: Node3D, at: Vector3, time: float) -> Node3D:
	var n := Node3D.new()
	n.position = at
	fx.add_child(n)
	n.create_tween().tween_interval(time).finished.connect(n.queue_free)
	return n


## Co z hmoty odletí: kamínky, listí nebo kapky.
static func _debris(n: Node3D, at: Vector3, color: Color, m: Dictionary, amount: int, power: float, ring := 0.0) -> void:
	var place := {"ring": ring, "ring_in": ring * 0.2} if ring > 0.0 else {"ball": 0.2}
	if m.has("chip"):
		Vfx.particles(n, at, Vfx.CHIP, {"amount": amount, "life": 0.9, "speed": Vector2(power * 0.35, power), "spread": 65.0, "gravity": Vector3(0, -15, 0), "size": Vector2(0.09, 0.3),
			"color": m["chip"], "energy": 1.0, "add": 0.0, "spin": 420.0}.merged(place))
	if m.has("leaves"):
		var c: Color = m["leaves"]
		Vfx.particles(n, at, Vfx.LEAF, {"amount": amount, "life": 1.3, "speed": Vector2(power * 0.25, power * 0.8), "spread": 80.0, "gravity": Vector3(0, -4, 0), "damp": 3.0, "size": Vector2(0.14, 0.34),
			"color": c, "end": c.darkened(0.3), "energy": 1.2, "add": 0.0, "spin": 300.0, "swirl": 1.5}.merged(place))
	if m.has("drops"):
		Vfx.particles(n, at, Vfx.GLOW, {"amount": amount * 2, "life": 0.7, "speed": Vector2(power * 0.3, power), "spread": 60.0, "gravity": Vector3(0, -13, 0), "size": Vector2(0.06, 0.2),
			"color": Color(0.75, 0.93, 1.0, 0.9), "end": color, "energy": 1.5}.merged(place))


## Zásah do těla.
static func hit(fx: Node3D, at: Vector3, foot: Vector3, color: Color, size := 1.0) -> void:
	var m := matter(color)
	var n := _spot(fx, at, 1.6)
	Vfx.particles(n, Vector3.ZERO, Vfx.STAR, {"amount": 5, "life": 0.22, "speed": Vector2(0, 0.8), "gravity": Vector3.ZERO, "size": Vector2(1.0, 1.9) * size, "color": color.lightened(0.35), "end": color, "energy": 3.2})
	Vfx.particles(n, Vector3.ZERO, Vfx.SPARK, {"amount": int(26 * size * m.get("sparks", 1.0)), "life": 0.5, "ball": 0.15, "speed": Vector2(3, 9) * size, "gravity": Vector3(0, -9 + 7.0 * m.get("lift", 0.0), 0), "damp": 5.0,
		"size": Vector2(0.09, 0.24) * size, "color": color.lightened(0.4), "end": color, "energy": 4.5, "along": true, "stretch": 3.4})
	_debris(n, Vector3.ZERO, color, m, int(12 * size), 6.0 * size)
	Vfx.smoke(n, Vector3.ZERO, {"amount": 7, "life": 0.8, "ball": 0.2, "speed": Vector2(0.5, 1.8), "size": Vector2(0.6, 1.4) * size, "lit": m["lit"], "dark": m["dark"], "glow": Color(color, 0.22), "color": Color(1, 1, 1, m["smoke"])})
	Vfx.shock(n, foot - at + Vector3(0, 0.12, 0), 1.5 * size, color, 0.4, 1.6)
	Vfx.light(n, Vector3.ZERO, color, 5.0 * size, 7.0, 0.0, 0.25)


## Výbuch na zemi v daném dosahu.
static func blast(fx: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var m := matter(color)
	var n := _spot(fx, at, 2.6)
	var many := clampf(radius / 2.5, 0.6, 2.2)
	Vfx.shock(n, Vector3(0, 0.14, 0), radius * 1.08, color.lightened(0.15), 0.5, 2.6)
	if m.get("crack", 0.0) > 0.0:
		Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, 2.0, 0.0, m["crack"], 0.2)
	Vfx.particles(n, Vector3(0, 0.6, 0), Vfx.STAR, {"amount": 4, "life": 0.26, "speed": Vector2(0, 0.5), "gravity": Vector3.ZERO, "size": Vector2(0.8, 1.4) * minf(radius, 2.2), "color": color.lightened(0.2), "end": color, "energy": 1.7})
	Vfx.particles(n, Vector3(0, 0.25, 0), Vfx.SPARK, {"amount": int(54 * many * m.get("sparks", 1.0)), "life": 0.75, "ring": radius * 0.5, "speed": Vector2(3, 10), "spread": 50.0, "out": radius * 1.1, "gravity": Vector3(0, -12 + 9.0 * m.get("lift", 0.0), 0), "damp": 3.0,
		"size": Vector2(0.1, 0.28), "color": color.lightened(0.4), "end": color, "energy": 4.5, "along": true, "stretch": 3.2})
	_debris(n, Vector3(0, 0.2, 0), color, m, int(26 * many), 9.0, radius * 0.7)
	Vfx.smoke(n, Vector3(0, 0.25, 0), {"amount": int(18 * many), "life": 1.2, "ring": radius * 0.75, "ring_in": radius * 0.3, "speed": Vector2(0.6, 2.2), "spread": 45.0, "out": radius * 0.7, "size": Vector2(0.9, 2.0),
		"lit": m["lit"], "dark": m["dark"], "glow": Color(color, 0.2), "color": Color(1, 1, 1, m["smoke"])})
	Vfx.light(n, Vector3(0, 1.2, 0), color, radius * 2.6, 11.0, 0.0, 0.45)
	if m.get("rays", false):
		rays(n, radius, color)


## Paprsky světla do všech stran.
static func rays(n: Node3D, radius: float, color: Color) -> void:
	for i in 9:
		var r := tail(n, color, 0.22, radius * (0.8 + 0.25 * (i % 3)), {"core": 0.7, "pace": 0.8, "ragged": 0.4})
		r.position.y = 0.5
		r.rotation = Vector3(-0.12 - 0.12 * (i % 3), TAU * i / 9.0 + randf() * 0.3, 0)
		var full := r.scale
		r.scale = Vector3(full.x, full.y, full.z * 0.15)
		var t := r.create_tween()
		t.tween_property(r, "scale", full, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(r.material_override, "shader_parameter/fade", 0.0, 0.4)


## Vlna, která jen projede po zemi (oživení, vyčištění, probuzení).
static func ring(fx: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var m := matter(color)
	var n := _spot(fx, at, 1.6)
	Vfx.shock(n, Vector3(0, 0.13, 0), radius, color, 0.55, 2.4)
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.SPARK, {"amount": 30, "life": 0.7, "ring": radius * 0.35, "ring_in": radius * 0.2, "speed": Vector2(0.8, 3.0), "spread": 40.0, "out": radius * 1.1, "damp": 2.5, "gravity": Vector3(0, -2, 0),
		"size": Vector2(0.08, 0.2), "color": color.lightened(0.35), "end": color, "energy": 3.5, "along": true, "stretch": 2.6})
	_debris(n, Vector3(0, 0.3, 0), color, m, 12, 4.0, radius * 0.4)
	Vfx.light(n, Vector3(0, 0.9, 0), color, radius * 2.0, 5.0, 0.0, 0.45)


## Hmota obíhá kolem hrdiny a stoupá z něj, dokud účinek trvá.
static func aura(h: Unit, time: float, color: Color) -> void:
	var m := matter(color)
	var r := h.radius * 0.01 + 0.45
	var n := Node3D.new()
	h.add_child(n)
	var disk := UltFx._disk(n, "kotouc", Vector3(0, 0.09, 0), r * 1.7, {"color": color, "hot": color.lightened(0.4), "inner": 0.42, "spin": 1.6, "energy": 0.8, "dark": 0.35, "fade": 0.0})
	Vfx.particles(n, Vector3(0, 0.4, 0), Vfx.SPARK, {"amount": 34, "life": 0.9, "once": false, "ring": r, "ring_in": r * 0.75, "tall": 0.9, "speed": Vector2(0.4, 1.6), "spread": 25.0, "gravity": Vector3(0, 2.2, 0), "local": true,
		"size": Vector2(0.06, 0.17), "color": color.lightened(0.35), "end": color, "energy": 3.6, "along": true, "stretch": 2.4, "swirl": 1.4})
	if m.has("leaves"):
		Vfx.particles(n, Vector3(0, 0.6, 0), Vfx.LEAF, {"amount": 12, "life": 1.4, "once": false, "ring": r, "tall": 1.2, "speed": Vector2(0.3, 1.0), "gravity": Vector3(0, 0.6, 0), "size": Vector2(0.12, 0.26), "color": m["leaves"], "energy": 1.2, "add": 0.0, "spin": 220.0, "swirl": 2.0, "local": true})
	else:
		Vfx.smoke(n, Vector3(0, 0.5, 0), {"amount": 8, "life": 1.2, "once": false, "ring": r * 0.8, "speed": Vector2(0.2, 0.7), "size": Vector2(0.5, 1.1), "lit": m["lit"], "dark": m["dark"], "glow": Color(color, 0.3), "color": Color(1, 1, 1, m["smoke"] * 0.7), "local": true})
	Vfx.light(n, Vector3(0, 1.3, 0), color, 4.5, 6.0, 2.0, 0.35)
	Vfx.shock(n, Vector3(0, 0.13, 0), r * 2.2, color, 0.45, 2.0)
	var t := n.create_tween()
	t.tween_property(disk.material_override, "shader_parameter/fade", 1.0, 0.2)
	t.tween_interval(maxf(0.0, time - 0.5))
	t.tween_callback(quiet.bind(n))
	t.tween_property(disk.material_override, "shader_parameter/fade", 0.0, 0.3)
	t.tween_interval(0.8)
	t.tween_callback(n.queue_free)


## Částice přestanou přibývat a světla zhasnou, co už letí, doletí.
static func quiet(n: Node3D) -> void:
	for p: GPUParticles3D in n.find_children("*", "GPUParticles3D", true, false):
		p.emitting = false
	for l: OmniLight3D in n.find_children("*", "OmniLight3D", true, false):
		l.create_tween().tween_property(l, "light_energy", 0.0, 0.25)


static func beam(fx: Node3D, from: Vector3, to: Vector3, color: Color, width: float) -> void:
	var gap := to - from
	var long := gap.length()
	if long < 0.05:
		return
	var n := _spot(fx, from, 1.2)
	n.basis = Basis.looking_at(-gap)                       # ohon míří po +Z
	var thick := maxf(width, 0.07)
	var body := tail(n, color, thick * (0.85 if thick > 0.15 else 1.5), long, {"taper": 0.0, "pace": 5.0, "core": 0.9 if thick > 0.15 else 1.6, "energy": 0.8 if thick > 0.15 else 1.5})
	var t := body.create_tween()
	t.tween_interval(0.06)
	t.tween_property(body.material_override, "shader_parameter/fade", 0.0, 0.32).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(body, "scale", Vector3(thick * 0.3, thick * 0.3, long), 0.32)
	var big := thick > 0.15
	Vfx.particles(n, Vector3(0, 0, long * 0.5), Vfx.SPARK, {"amount": int(clampf(long * (7.0 if big else 2.0), 6, 90)), "life": 0.55, "box": Vector3(thick * 0.5, thick * 0.5, long * 0.5), "speed": Vector2(0.4, 2.6), "gravity": Vector3(0, 0.6, 0),
		"size": Vector2(0.07, 0.2), "color": color.lightened(0.4), "end": color, "energy": 4.0, "along": true, "stretch": 2.0})
	if big:
		Vfx.particles(n, Vector3.ZERO, Vfx.STAR, {"amount": 4, "life": 0.3, "speed": Vector2(0, 0.4), "gravity": Vector3.ZERO, "size": Vector2(1.4, 2.4), "color": color.lightened(0.3), "energy": 3.0})
		for i in 3:
			Vfx.light(n, Vector3(0, 0, long * (0.15 + 0.35 * i)), color, 6.0, 6.0, 0.0, 0.35)


# ---------- Střely ----------

static func _tail_mesh(straight: bool) -> Mesh:
	return UltFx._shape("ohon%d" % int(straight), func() -> Mesh:
		if straight:
			return Vfx.root([Vector3.ZERO, Vector3(0, 0, 0.33), Vector3(0, 0, 0.66), Vector3(0, 0, 1)], [1.0, 1.0, 1.0, 1.0], 12, 5)
		return Vfx.root([Vector3(0, 0, -0.04), Vector3(0, 0, 0.05), Vector3(0, 0, 0.25), Vector3(0, 0, 0.6), Vector3(0, 0, 1)], [0.1, 0.95, 0.85, 0.5, 0.04], 12, 5))


## Zářivý ohon od počátku po +Z.
static func tail(n: Node3D, color: Color, width: float, long: float, o := {}) -> MeshInstance3D:
	var m := Vfx.shader("ohon", {"color": color, "seed": randf()}.merged(o, true))
	var i := Vfx.mesh(n, _tail_mesh(o.get("taper", 1.0) < 0.5), m, Vector3.ZERO, false)
	i.scale = Vector3(width, width, long)
	return i


## Co za letící střelou zůstává ve vzduchu.
static func wake(n: Node3D, color: Color, size := 1.0, at := Vector3(0, 0, 0.3)) -> void:
	var m := matter(color)
	Vfx.particles(n, at, Vfx.SPARK, {"amount": int(38 * size), "life": 0.42, "once": false, "ball": 0.14 * size, "speed": Vector2(0.4, 2.0), "gravity": Vector3(0, -3 + 3.0 * m.get("lift", 0.0), 0), "size": Vector2(0.08, 0.22) * size,
		"color": color.lightened(0.35), "end": color, "energy": 4.0, "along": true, "stretch": 2.4})
	if m.has("leaves"):
		Vfx.particles(n, at, Vfx.LEAF, {"amount": 14, "life": 0.7, "once": false, "ball": 0.15, "speed": Vector2(0.4, 1.8), "gravity": Vector3(0, -2, 0), "size": Vector2(0.12, 0.26) * size, "color": m["leaves"], "energy": 1.2, "add": 0.0, "spin": 300.0})
	if m.has("drops"):
		Vfx.particles(n, at, Vfx.GLOW, {"amount": 34, "life": 0.55, "once": false, "ball": 0.16 * size, "speed": Vector2(0.3, 1.6), "gravity": Vector3(0, -8, 0), "size": Vector2(0.06, 0.17), "color": Color(0.75, 0.93, 1.0, 0.9), "end": color, "energy": 1.6})
	Vfx.smoke(n, at + Vector3(0, 0, 0.2), {"amount": int(16 * size), "life": 0.7, "once": false, "speed": Vector2(0, 0.35), "size": Vector2(0.35, 0.85) * size, "lit": m["lit"], "dark": m["dark"], "glow": Color(color, 0.3), "color": Color(1, 1, 1, m["smoke"])})


static func _metal(color: Color, rough := 0.35) -> StandardMaterial3D:
	return Models.mat(color, rough, 0.85)


static func _dark_ball(n: Node3D, size: float, rim: Color, at := Vector3.ZERO) -> MeshInstance3D:
	var core := ShaderMaterial.new()
	core.shader = load("res://shaders/dark_sphere.gdshader")
	core.set_shader_parameter("rim", rim)
	core.set_shader_parameter("energy", 3.6)
	return Vfx.mesh(n, Models.sphere(size), core, at, false)


static func _projectile(n: Node3D, kind: String, color: Color) -> void:
	match kind:
		"red_bolt":                                        # rudý blesk kolem černého hrotu
			var tip := Vfx.mesh(n, UltFx._shape("hrot", func() -> Mesh:
				return Vfx.root([Vector3(0, 0, -0.85), Vector3(0, 0, -0.35), Vector3(0, 0, 0.2), Vector3(0, 0, 0.7)], [0.004, 0.13, 0.17, 0.02], 6, 3)), Vfx.shader("kura", {"tint": Color(0.16, 0.06, 0.08), "heat": 3.2, "tip": color, "tip_from": 0.9, "glow": color}), Vector3.ZERO, false)
			tip.create_tween().set_loops().tween_property(tip, "rotation:z", TAU, 0.3).from(0.0)
			tail(n, color, 0.55, 3.6, {"pace": 3.4, "energy": 1.5})
			tail(n, Color(1.0, 0.55, 0.45), 0.2, 2.0, {"pace": 4.5, "energy": 1.6})
			wake(n, color, 1.2)
		"spear":                                           # vodní kopí
			tail(n, color, 0.42, 3.2, {"pace": 2.6, "energy": 1.2, "ragged": 0.7}).position.z = -0.5
			tail(n, Color(0.85, 0.97, 1.0), 0.15, 2.2, {"pace": 3.5, "energy": 1.7, "ragged": 0.2}).position.z = -0.95
			for i in 2:                                    # kolem kopí se ovíjí proud
				var coil := Vfx.mesh(n, UltFx._shape("proud", func() -> Mesh:
					var pts := []
					var rad := []
					for k in 10:
						pts.append(Vector3(cos(k * 1.1), sin(k * 1.1), k * 0.75) * 0.3)
						rad.append(0.07 * (1.0 - k / 11.0))
					return Vfx.root(pts, rad, 6, 4)), Vfx.shader("ohon", {"color": color, "energy": 1.6, "ragged": 0.2, "seed": randf()}), Vector3(0, 0, -0.4), false)
				coil.create_tween().set_loops().tween_property(coil, "rotation:z", TAU * (i + 1), 0.4 * (i + 1)).from(PI * i)
			wake(n, color, 1.1)
		"arrow":
			var wood := Vfx.shader("kura", {"tint": Color(1.0, 0.9, 0.7), "heat": 1.2, "tip": color, "tip_from": 0.7, "glow": color})
			Vfx.mesh(n, UltFx._shape("sip", func() -> Mesh:
				return Vfx.root([Vector3(0, 0, 0.75), Vector3(0.015, 0, 0.2), Vector3(0, 0, -0.4), Vector3(0, 0, -0.55), Vector3(0, 0, -1.0)], [0.025, 0.035, 0.035, 0.09, 0.002], 6, 3)), wood, Vector3.ZERO, false)
			tail(n, color, 0.24, 2.4, {"pace": 3.0, "energy": 1.3}).position.z = -0.5
			wake(n, color, 0.75)
		"bullet":                                          # těžká olověná kule, za ní tlaková stopa
			Vfx.mesh(n, Models.sphere(0.12), Models.mat(color.lightened(0.6), 0.3, 0.2, 5.0), Vector3.ZERO, false)
			tail(n, color, 0.22, 3.4, {"pace": 6.0, "energy": 1.6, "ragged": 0.6})
			for i in 2:
				var ripple := Vfx.mesh(n, UltFx._shape("prstenec", func() -> Mesh:
					var r := TorusMesh.new()
					r.inner_radius = 0.9
					r.outer_radius = 1.0
					return r), Vfx.shader("ohon", {"color": color, "taper": 0.0, "energy": 0.9, "core": 0.3}), Vector3(0, 0, 0.35 + 0.5 * i), false)
				ripple.rotation.x = PI / 2.0
				ripple.scale = Vector3.ONE * (0.24 + 0.1 * i)
			wake(n, color, 0.7)
		"shell":                                           # Vandalův náboj: díra v prostoru s obručí
			_dark_ball(n, 0.27, color)
			var hoop := UltFx._disk(n, "kotouc", Vector3.ZERO, 0.85, {"color": color, "hot": color.lightened(0.6), "inner": 0.33, "spin": 5.0, "energy": 2.6, "dark": 0.5})
			hoop.rotation = Vector3(0.5, 0, 0.35)
			tail(n, color, 0.5, 3.0, {"pace": 4.0, "energy": 1.3})
			wake(n, color, 1.2)
		"pearl":
			var shell := Models.mat(Color(0.1, 0.04, 0.17), 0.06, 0.55)
			shell.rim_enabled = true
			shell.rim = 1.0
			shell.emission_enabled = true
			shell.emission = color * 0.25
			Vfx.mesh(n, Models.sphere(0.25), shell, Vector3.ZERO, false)
			var veil := UltFx._disk(n, "kotouc", Vector3.ZERO, 0.75, {"color": color, "hot": Color(0.95, 0.85, 1.0), "inner": 0.34, "spin": 3.0, "energy": 1.8, "dark": 0.6})
			veil.create_tween().set_loops().tween_property(veil, "rotation:z", TAU, 0.9).from(0.0)
			tail(n, color, 0.4, 2.6, {"pace": 2.0, "energy": 1.1})
			wake(n, color)
		"chain":
			var iron := _metal(Color(0.62, 0.55, 0.5))
			var glowing := Models.mat(Color(1.0, 0.5, 0.18), 0.5, 0.4, 2.6)
			var link := TorusMesh.new()
			link.inner_radius = 0.075
			link.outer_radius = 0.145
			link.rings = 14
			link.ring_segments = 8
			for i in 14:
				var l := Vfx.mesh(n, link, glowing if i < 3 else iron, Vector3(sin(i * 0.9) * 0.05 * i * 0.3, 0, i * 0.19))
				l.scale = Vector3(1, 1, 1.5)
				l.rotation = Vector3(0, 0, PI / 2 * (i % 2))
			Vfx.mesh(n, UltFx._shape("hacek", func() -> Mesh:
				return Vfx.root([Vector3(0, 0, 0.1), Vector3(0, 0, -0.4), Vector3(0.05, 0.3, -0.7), Vector3(0, 0.55, -0.35), Vector3(0, 0.5, -0.1)], [0.08, 0.1, 0.09, 0.06, 0.004], 7, 4)), glowing)
			tail(n, Color(1.0, 0.45, 0.12), 0.3, 1.6, {"energy": 1.0})
			wake(n, Color(1.0, 0.55, 0.2), 1.0)
		"curse":                                           # obinadla se vlní za prokletou lebkou z prachu
			var cloth := Vfx.shader("kura", {"tint": Color(2.2, 1.9, 1.4), "heat": 0.8, "tip": Color(0.75, 0.65, 0.45), "tip_from": 0.8, "glow": color})
			for i in 5:
				var a := TAU * i / 5.0
				var pts := []
				var rad := []
				for k in 8:
					var b := a + k * 0.55
					pts.append(Vector3(cos(b) * (0.2 + 0.03 * k), sin(b) * (0.2 + 0.03 * k), k * 0.26 - 0.3))
					rad.append(0.07 * sin(PI * (k + 0.6) / 8.5))
				var strip := Vfx.mesh(n, Vfx.root(pts, rad, 5, 3), cloth, Vector3.ZERO, false)
				strip.create_tween().set_loops().tween_property(strip, "rotation:z", TAU, 0.8 + 0.1 * i).from(0.0)
			tail(n, Color(0.6, 1.0, 0.45), 0.35, 2.2, {"energy": 0.9})
			wake(n, color, 1.3)
	Vfx.light(n, Vector3.ZERO, color, 5.0, 3.6, 2.8, 0.2)


## Zem se před hrdinou zvedá: kameny vyráží z dlažby v řadě za sebou a zase se propadnou.
static func _quake(n: Node3D, color: Color) -> void:
	var m := matter(color)
	var wood: bool = m.has("leaves")
	Vfx.smoke(n, Vector3(0, 0.2, 0.4), {"amount": 34, "life": 1.0, "once": false, "box": Vector3(0.7, 0.1, 0.2), "speed": Vector2(0.4, 1.6), "spread": 50.0, "size": Vector2(0.8, 1.7), "lit": Color(0.66, 0.58, 0.5), "dark": Color(0.2, 0.16, 0.13), "glow": Color(color, 0.2), "color": Color(1, 1, 1, 0.5)})
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.CHIP, {"amount": 44, "life": 0.8, "once": false, "box": Vector3(0.7, 0.1, 0.2), "speed": Vector2(2, 6), "spread": 40.0, "gravity": Vector3(0, -14, 0), "size": Vector2(0.09, 0.28), "color": Color(0.34, 0.28, 0.24), "energy": 1.0, "add": 0.0, "spin": 400.0})
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.SPARK, {"amount": 30, "life": 0.6, "once": false, "box": Vector3(0.6, 0.1, 0.2), "speed": Vector2(1, 5), "spread": 40.0, "size": Vector2(0.08, 0.22), "color": color.lightened(0.3), "end": color, "energy": 4.0, "along": true, "stretch": 2.6})
	Vfx.light(n, Vector3(0, 0.8, 0), color, 5.0, 5.0, 3.5)
	var spikes := func() -> void:
		var home := n.get_parent() as Node3D
		if home == null:
			return
		var spot := _spot(home, Vector3(n.position.x, 0, n.position.z), 1.5)
		spot.rotation.y = n.rotation.y
		Vfx.cracked(spot, Vector3(0, 0.07, 0), 1.3, color, 1.3, 0.0, 1.1, 0.3)
		for i in 3:
			var x := (i - 1) * 0.5 + randf_range(-0.12, 0.12)
			var s: MeshInstance3D
			if wood:
				s = Vfx.mesh(spot, RosnarFx._thorn(i), Vfx.shader("kura", {"tint": Color(1.0, 0.9, 0.7), "heat": 0.8, "tip": color.darkened(0.3), "tip_from": 0.6, "glow": color}))
				s.scale = Vector3.ONE * randf_range(0.9, 1.3) * (1.2 if i == 1 else 0.8)
			else:
				s = Vfx.mesh(spot, UltFx._rock(randi() % 5), UltFx._stone(Color(0.52, 0.45, 0.4), color, 0.5))
				s.scale = Vector3(0.34, 0.95 if i == 1 else 0.6, 0.34) * randf_range(0.8, 1.2)
			s.rotation = Vector3(-0.4, randf() * TAU if not wood else 0.0, -x * 0.7)
			s.position = Vector3(x, -1.3, 0)
			var t := s.create_tween()
			t.tween_property(s, "position:y", 0.1, 0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			t.tween_interval(0.35)
			t.tween_property(s, "position:y", -1.4, 0.4).set_ease(Tween.EASE_IN)
	var t := n.create_tween().set_loops()
	t.tween_callback(spikes)
	t.tween_interval(0.055)


# ---------- Plochy ----------

## Postaví kouzlo podle druhu. Vrátí výšku nad zemí, nebo -1, když sem nepatří.
static func build(n: Node3D, look: Dictionary, motion: Dictionary, caster: Unit) -> float:
	var kind: String = look["kind"]
	var color: Color = look.get("color", Fx.RED if kind == "red_bolt" else Fx.VIOLET)
	var radius: float = look.get("radius", 100.0) * 0.01
	var life: float = maxf(0.1, motion.get("life", 1.0))
	n.set_meta("fade", 0.35)
	match kind:
		"red_bolt", "spear", "arrow", "bullet", "shell", "pearl", "chain", "curse":
			_projectile(n, kind, color)
			return 1.1
		"quake": _quake(n, color)
		"blue_field": _blue_field(n, radius, color, HeroData.of("dark-horn")["W"]["delay"], life)
		"eclipse": _charge(n, radius, color, look.get("time", life))
		"geyser": _spring(n, radius, color, life)
		"sunfall", "moonfall": _fall(n, radius, color, life)
		"depth": _depth(n, radius, color)
		"dusk": _dusk(n, radius, color)
		"lava": _lava(n, radius, color)
		"storm": _storm(n, radius, color)
		"stone_wall": _stone_wall(n, radius, color)
		"light_wall": _light_wall(n, radius, color)
		"trap":
			_trap(n, color)
			n.set_meta("owner_only", caster.team)
		"seed": _seed(n, color)
		"coin":
			_coin(n)
			n.set_meta("owner_only", caster.team)
		_:
			n.remove_meta("fade")
			return -1.0
	return 0.0


## Konec kouzla: částice doletí, záře zhasne, stěny se propadnou.
static func close(n: Node3D, look: Dictionary) -> bool:
	if not n.has_meta("fade"):
		return false
	var time: float = n.get_meta("fade")
	quiet(n)
	var t := n.create_tween().set_parallel()
	for i: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var m := i.material_override as ShaderMaterial
		if look["kind"] == "stone_wall":
			t.tween_property(i, "position:y", i.position.y - 2.9, 0.5).set_ease(Tween.EASE_IN)
		elif m and m.get_shader_parameter("fade") != null:
			t.tween_property(m, "shader_parameter/fade", 0.0, time)
		elif look["kind"] in ["trap", "seed"]:
			t.tween_property(i, "scale", i.scale * 0.05, 0.25)
		else:
			i.visible = false
	t.chain().tween_interval(0.8)
	t.chain().tween_callback(n.queue_free)
	return true


## Modrá tíha: dlažba se utrhne, vyletí nad kruh a na konci spadne zpátky.
static func _blue_field(n: Node3D, radius: float, color: Color, delay: float, life: float) -> void:
	UltFx._disk(n, "kotouc", Vector3(0, 0.09, 0), radius, {"color": color, "hot": color.lightened(0.4), "inner": 0.03, "spin": 1.8, "energy": 1.0, "dark": 0.7, "fade": 1.0})
	Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, life + 0.3, 1.1, 0.9, 0.8)
	Vfx.particles(n, Vector3(0, 3.2, 0), Vfx.SPARK, {"amount": 60, "life": 0.45, "once": false, "ring": radius * 0.95, "speed": Vector2(0, 0.5), "gravity": Vector3(0, -26, 0), "size": Vector2(0.08, 0.2), "color": color.lightened(0.3), "energy": 3.4, "along": true, "stretch": 4.5})
	Vfx.light(n, Vector3(0, 1.8, 0), color, radius * 2.4, 3.0, 4.5, delay)
	for i in 11:
		var a := TAU * i * 0.382
		var r := radius * sqrt((i + 0.5) / 11.0) * 0.9
		var s := Vfx.mesh(n, UltFx._rock(i % 5), UltFx._stone(Color(0.42, 0.45, 0.55), color, 0.45), Vector3(cos(a) * r, -0.3, sin(a) * r))
		s.scale = Vector3.ONE * randf_range(0.22, 0.46)
		var t := s.create_tween()
		t.tween_property(s, "position:y", randf_range(1.6, 2.7), delay * 0.62).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.parallel().tween_property(s, "rotation", Vector3(randf(), randf(), randf()) * 4.0, delay)
		t.tween_property(s, "position:y", 0.05, delay * 0.38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUART)
	n.create_tween().tween_interval(delay).finished.connect(func() -> void: blast(n, Vector3.ZERO, radius, color))


## Gravitační nálož: černá koule stahuje dlažbu i světlo, než bouchne.
static func _charge(n: Node3D, radius: float, color: Color, time: float) -> void:
	var up := Node3D.new()
	up.position.y = 1.5
	n.add_child(up)
	var ball := _dark_ball(up, 1.0, color)
	ball.scale = Vector3.ONE * 0.1
	var bright := Color(0.4, 1.0, 1.0)
	for i in 3:                                            # obruče nálože se otáčejí proti sobě
		var hoop := UltFx._disk(up, "kotouc", Vector3.ZERO, 1.7 - 0.25 * i, {"color": color.lerp(bright, i * 0.4), "hot": bright, "inner": 0.62, "spin": 4.0, "energy": 2.2, "dark": 0.2})
		hoop.rotation = Vector3(0.9 * i, 0.5 * i, 0.3)
		hoop.create_tween().set_loops().tween_property(hoop, "rotation:x", hoop.rotation.x + TAU * (1 if i % 2 else -1), 1.1 + 0.3 * i)
	var t := ball.create_tween()
	t.tween_property(ball, "scale", Vector3.ONE * 0.8, time * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(ball, "scale", Vector3.ONE * 0.2, time * 0.2)
	UltFx._disk(n, "kotouc", Vector3(0, 0.09, 0), radius, {"color": color, "hot": bright, "inner": 0.04, "spin": 2.4, "energy": 0.9, "dark": 0.75})
	Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, time + 0.4, 1.0, 0.8, 0.8)
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.SPARK, {"amount": 80, "life": 0.6, "once": false, "ring": radius, "ring_in": radius * 0.7, "speed": Vector2(0, 0.5), "out": -radius * 1.7, "gravity": Vector3(0, 4.0, 0), "size": Vector2(0.09, 0.22), "color": bright, "end": color, "energy": 3.5, "along": true, "stretch": 3.2})
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.CHIP, {"amount": 34, "life": 0.8, "once": false, "ring": radius * 0.9, "speed": Vector2(0.3, 1.2), "out": -radius, "gravity": Vector3(0, 4, 0), "size": Vector2(0.1, 0.28), "color": Color(0.3, 0.28, 0.34), "energy": 0.9, "add": 0.0, "spin": 260.0})
	Vfx.light(n, Vector3(0, 1.8, 0), color, radius * 2.6, 2.0, 8.0, time)


## Místo, kde vytryskne proud: voda se tam sbírá a bublá.
static func _spring(n: Node3D, radius: float, color: Color, wait: float) -> void:
	var pool := UltFx._disk(n, "voda", Vector3(0, 0.1, 0), radius * 1.05, {"color": color, "fade": 1.0})
	UltFx._glide(pool, pool.material_override, "grow", 0.1, 1.0, wait * 0.8)
	Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, wait + 0.4, 1.2, 0.0, 0.0)
	Vfx.particles(n, Vector3(0, 0.15, 0), Vfx.RING, {"amount": 40, "life": 0.5, "once": false, "ring": radius * 0.85, "tall": 0.02, "speed": Vector2(0, 0.05), "gravity": Vector3.ZERO, "size": Vector2(0.15, 0.5), "color": Color(0.8, 0.95, 1.0, 0.6), "energy": 1.2})
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.GLOW, {"amount": 70, "life": 0.6, "once": false, "ring": radius * 0.6, "speed": Vector2(1.5, 5.0), "spread": 14.0, "gravity": Vector3(0, -11, 0), "size": Vector2(0.06, 0.18), "color": Color(0.8, 0.95, 1.0, 0.9), "end": color, "energy": 1.5})
	Vfx.light(n, Vector3(0, 0.8, 0), color, radius * 2.2, 1.0, 4.0, wait)


## Vodní sloup, který vyhodí všechny do vzduchu.
static func geyser(fx: Node3D, at: Vector3, radius: float, color: Color) -> void:
	blast(fx, at, radius, color)
	var n := _spot(fx, at, 2.2)
	for i in 3:
		var column := tail(n, [color, Color(0.8, 0.96, 1.0), color][i], radius * [0.75, 0.42, 1.0][i], 5.6 - 0.9 * i, {"pace": 2.4, "energy": [1.0, 1.0, 0.6][i], "ragged": 0.8, "core": 0.5})
		column.rotation.x = -PI / 2.0
		var full := column.scale
		column.scale = Vector3(full.x * 0.6, full.y * 0.6, 0.3)
		var t := column.create_tween()
		t.tween_property(column, "scale", full, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_interval(0.25)
		t.tween_property(column, "scale", Vector3(full.x * 1.15, full.y * 1.15, 0.4), 0.45).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(column.material_override, "shader_parameter/fade", 0.0, 0.45)
	Vfx.particles(n, Vector3(0, 0.4, 0), Vfx.GLOW, {"amount": 190, "life": 1.15, "burst": 0.75, "ring": radius * 0.5, "speed": Vector2(6, 14), "spread": 13.0, "gravity": Vector3(0, -19, 0), "size": Vector2(0.08, 0.28), "color": Color(0.8, 0.95, 1.0, 0.95), "end": color, "energy": 1.4})
	Vfx.smoke(n, Vector3(0, 1.0, 0), {"amount": 34, "life": 1.3, "burst": 0.7, "ring": radius * 0.5, "tall": 1.5, "speed": Vector2(2.0, 5.0), "spread": 20.0, "size": Vector2(1.0, 2.2), "lit": Color(0.8, 0.92, 0.98), "dark": Color(0.24, 0.38, 0.46), "color": Color(1, 1, 1, 0.42)})
	var pool := UltFx._disk(n, "voda", Vector3(0, 0.1, 0), radius * 1.15, {"color": color, "grow": 1.0})
	UltFx._glide(pool, pool.material_override, "fade", 1.0, 0.0, 1.2, 0.5)


## Slunce nebo měsíc padá z nebe.
static func _fall(n: Node3D, radius: float, color: Color, wait: float) -> void:
	Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, wait + 0.2, 1.4, 0.5, 1.6)
	UltFx._disk(n, "kotouc", Vector3(0, 0.09, 0), radius, {"color": color, "hot": color.lightened(0.5), "inner": 0.02, "spin": 0.8, "energy": 0.7, "dark": 0.3})
	var shaft := tail(n, color, radius * 0.85, 12.0, {"taper": 0.0, "pace": -0.6, "energy": 0.3, "core": 0.2, "ragged": 0.7})
	shaft.rotation.x = -PI / 2.0
	var star := Node3D.new()
	star.position = Vector3(0, 15, -3)
	n.add_child(star)
	var body := Models.mat(color, 0.6, 0.0, 5.0)
	Vfx.mesh(star, Models.sphere(0.75), body, Vector3.ZERO, false)
	var corona := tail(star, color, 1.5, 7.0, {"pace": 2.6, "energy": 1.6})
	corona.rotation.x = -PI / 2.0 - 0.2
	Vfx.particles(star, Vector3.ZERO, Vfx.SPARK, {"amount": 90, "life": 0.6, "once": false, "ball": 0.8, "speed": Vector2(0.5, 3.0), "gravity": Vector3(0, 2, 0), "size": Vector2(0.14, 0.4), "color": color.lightened(0.4), "end": color, "energy": 4.0, "along": true, "stretch": 2.4})
	Vfx.light(star, Vector3.ZERO, color, 13.0, 6.0, 9.0, wait)
	star.create_tween().tween_property(star, "position", Vector3(0, 0.5, 0), wait).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.SPARK, {"amount": 44, "life": 0.9, "once": false, "ring": radius * 0.9, "speed": Vector2(0.2, 1.2), "spread": 20.0, "gravity": Vector3(0, 4.5, 0), "size": Vector2(0.07, 0.18), "color": color.lightened(0.3), "energy": 3.2, "along": true, "stretch": 2.6})


## Hlubina kolem Naely: pod kupolí je mořské dno.
static func _depth(n: Node3D, radius: float, color: Color) -> void:
	var water := UltFx._disk(n, "voda", Vector3(0, 0.12, 0), radius * 1.02, {"color": color, "fade": 1.0})
	UltFx._glide(water, water.material_override, "grow", 0.1, 1.0, 0.5)
	var dome := Vfx.mesh(n, Models.sphere(1.0), Vfx.shader("kupole", {"color": color.lightened(0.15), "cracks": Vfx.tex("proud"), "fade": 0.0}), Vector3.ZERO, false)
	dome.scale = Vector3(radius, radius * 0.72, radius)
	dome.create_tween().tween_property(dome.material_override, "shader_parameter/fade", 0.55, 0.4)
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.RING, {"amount": 70, "life": 1.7, "once": false, "ring": radius * 0.85, "speed": Vector2(0.5, 1.7), "spread": 12.0, "gravity": Vector3(0, 0.8, 0), "size": Vector2(0.08, 0.26), "color": Color(0.7, 0.93, 1.0, 0.8), "energy": 1.5, "swirl": 0.6})
	Vfx.particles(n, Vector3(0, 1.0, 0), Vfx.GLOW, {"amount": 60, "life": 1.4, "once": false, "ring": radius * 0.9, "tall": 1.8, "speed": Vector2(0, 0.4), "gravity": Vector3.ZERO, "swirl": 3.0, "size": Vector2(0.05, 0.14), "color": color.lightened(0.4), "energy": 2.0})
	Vfx.smoke(n, Vector3(0, 0.4, 0), {"amount": 14, "life": 2.2, "once": false, "ring": radius * 0.95, "ring_in": radius * 0.6, "speed": Vector2(0.1, 0.4), "size": Vector2(1.2, 2.4), "lit": Color(0.35, 0.55, 0.7), "dark": Color(0.04, 0.1, 0.18), "color": Color(1, 1, 1, 0.2)})
	Vfx.light(n, Vector3(0, 2.0, 0), color, radius * 1.7, 8.0, 3.2, 0.6)


## Soumrak: den a noc se v kruhu přetlačují.
static func _dusk(n: Node3D, radius: float, color: Color) -> void:
	UltFx._disk(n, "kotouc", Vector3(0, 0.09, 0), radius, {"color": Color(0.5, 0.3, 0.9), "hot": color, "inner": 0.02, "spin": 0.7, "energy": 1.1, "dark": 0.85, "fade": 1.0})
	Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, 20.0, 1.0, 0.35, 0.8)
	for i in 2:                                            # malé slunce a měsíc obíhají proti sobě
		var arm := Node3D.new()
		n.add_child(arm)
		var c: Color = [Color(1.0, 0.75, 0.35), NIGHT][i]
		var o := Vector3(radius * 0.62, 0.9, 0)
		Vfx.mesh(arm, Models.sphere(0.16), Models.mat(c, 0.4, 0.0, 5.0), o, false)
		Vfx.particles(arm, o, Vfx.SPARK, {"amount": 36, "life": 0.7, "once": false, "ball": 0.12, "speed": Vector2(0.1, 0.7), "gravity": Vector3.ZERO, "size": Vector2(0.09, 0.24), "color": c, "energy": 3.6})
		Vfx.light(arm, o, c, 4.0, 3.5, 3.0)
		arm.create_tween().set_loops().tween_property(arm, "rotation:y", PI * i + TAU, 3.2).from(PI * i)
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.GLOW, {"amount": 60, "life": 1.6, "once": false, "ring": radius * 0.9, "speed": Vector2(0.1, 0.6), "gravity": Vector3(0, 0.7, 0), "size": Vector2(0.06, 0.16), "color": Color(1.0, 0.75, 0.5), "end": Color(0.5, 0.4, 1.0), "energy": 2.4, "swirl": 1.5})
	Vfx.smoke(n, Vector3(0, 0.3, 0), {"amount": 16, "life": 1.8, "once": false, "ring": radius * 0.8, "speed": Vector2(0.1, 0.4), "size": Vector2(1.0, 2.1), "lit": Color(0.45, 0.28, 0.42), "dark": Color(0.06, 0.03, 0.12), "color": Color(1, 1, 1, 0.3)})


## Dech hory: pod Gromarem se rozlévá láva a táhne se s ním.
static func _lava(n: Node3D, radius: float, color: Color) -> void:
	Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, 20.0, 1.0, 1.5, 1.0)
	Vfx.cracked(n, Vector3(0, 0.08, 0), radius * 0.6, Color(1.0, 0.55, 0.15), 20.0, 0.0, 1.4, 1.0)
	Vfx.particles(n, Vector3(0, 0.1, 0), Vfx.LUMP, {"amount": 26, "life": 0.8, "once": false, "ring": radius * 0.85, "speed": Vector2(2.5, 6.0), "spread": 25.0, "gravity": Vector3(0, -13, 0), "size": Vector2(0.12, 0.34), "color": Color(1.0, 0.5, 0.2), "end": Color(0.5, 0.08, 0.02), "add": 0.0, "energy": 2.6, "spin": 300.0})
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.SPARK, {"amount": 90, "life": 1.1, "once": false, "ring": radius * 0.9, "speed": Vector2(0.6, 2.6), "spread": 30.0, "gravity": Vector3(0, 2.5, 0), "size": Vector2(0.07, 0.2), "color": Color(1.0, 0.65, 0.25), "end": color, "energy": 4.5, "along": true, "stretch": 2.2, "swirl": 1.6})
	Vfx.smoke(n, Vector3(0, 0.4, 0), {"amount": 26, "life": 1.7, "once": false, "ring": radius * 0.85, "speed": Vector2(0.4, 1.3), "size": Vector2(1.0, 2.4), "lit": Color(0.42, 0.34, 0.31), "dark": Color(0.07, 0.05, 0.05), "glow": Color(color, 0.45), "color": Color(1, 1, 1, 0.36)})
	Vfx.light(n, Vector3(0, 1.0, 0), color, radius * 2.0, 10.0, 5.0, 0.5)


## Bouře olova: kolem Saimona rotuje vichr plný hvízdajících střel.
static func _storm(n: Node3D, radius: float, color: Color) -> void:
	UltFx._disk(n, "kotouc", Vector3(0, 0.09, 0), radius, {"color": color, "hot": Color(0.45, 1.0, 0.85), "inner": 0.1, "spin": 2.6, "energy": 0.8, "dark": 0.45, "fade": 1.0})
	Vfx.shock(n, Vector3(0, 0.14, 0), radius, color, 0.6, 2.6)
	Vfx.cracked(n, Vector3(0, 0.07, 0), radius, color, 20.0, 1.0, 0.0, 0.0)
	for i in 5:                                            # pruhy větru ve třech výškách
		var arm := Node3D.new()
		arm.position.y = 0.6 + 0.5 * (i % 3)
		n.add_child(arm)
		var pts := []
		var rad := []
		var r := radius * (0.45 + 0.11 * i)
		for k in 8:
			var a := k * 0.2
			pts.append(Vector3(cos(a) * r, 0, sin(a) * r))
			rad.append(0.12)
		Vfx.mesh(arm, Vfx.root(pts, rad, 7, 3), Vfx.shader("ohon", {"color": color.lerp(Color(0.45, 1.0, 0.85), (i % 2) * 0.8), "energy": 1.1, "pace": 1.5, "seed": i * 0.2}), Vector3.ZERO, false)
		arm.create_tween().set_loops().tween_property(arm, "rotation:y", TAU * i / 5.0 - TAU, 0.65 + 0.12 * i).from(TAU * i / 5.0)
	Vfx.particles(n, Vector3(0, 0.9, 0), Vfx.SPARK, {"amount": 60, "life": 0.4, "once": false, "ball": 0.5, "speed": Vector2(12, 20), "flat": 0.93, "gravity": Vector3.ZERO, "size": Vector2(0.09, 0.18), "color": Color(1.0, 0.85, 0.5), "end": color, "energy": 4.5, "along": true, "stretch": 5.5})
	Vfx.smoke(n, Vector3(0, 0.4, 0), {"amount": 22, "life": 1.0, "once": false, "ring": radius * 0.7, "speed": Vector2(0.3, 1.2), "size": Vector2(0.9, 1.9), "lit": Color(0.55, 0.52, 0.6), "dark": Color(0.13, 0.12, 0.17), "glow": Color(color, 0.2), "color": Color(1, 1, 1, 0.26)})
	Vfx.light(n, Vector3(0, 1.4, 0), color, radius * 1.6, 8.0, 3.5, 0.4)


## Gromarova brána: ze země vyrazí skála s lávou ve spárách.
static func _stone_wall(n: Node3D, half: float, _color: Color) -> void:
	var glow := Color(1.0, 0.38, 0.08)
	for i in 9:
		var x := (i - 4) / 4.0 * half
		var s := Vfx.mesh(n, UltFx._rock(i % 5), UltFx._stone(Color(0.46, 0.4, 0.37), glow, 0.8), Vector3(x, -2.4, randf_range(-0.12, 0.12)))
		s.scale = Vector3(half * 0.3, randf_range(1.5, 2.2), 0.75)
		s.rotation = Vector3(randf_range(-0.1, 0.1), randf_range(-0.5, 0.5), randf_range(-0.12, 0.12))
		s.create_tween().tween_property(s, "position:y", 0.55, 0.2 + 0.03 * absf(i - 4)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Vfx.cracked(n, Vector3(0, 0.08, 0), half * 1.15, glow, 20.0, 0.0, 1.4, 0.8)
	Vfx.smoke(n, Vector3(0, 0.3, 0), {"amount": 40, "life": 1.4, "box": Vector3(half, 0.2, 0.5), "speed": Vector2(0.8, 3.0), "size": Vector2(1.0, 2.2), "lit": Color(0.68, 0.6, 0.52), "dark": Color(0.2, 0.16, 0.14), "color": Color(1, 1, 1, 0.6)})
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.CHIP, {"amount": 60, "life": 0.9, "box": Vector3(half, 0.1, 0.4), "speed": Vector2(3, 8), "spread": 40.0, "gravity": Vector3(0, -15, 0), "size": Vector2(0.1, 0.34), "color": Color(0.36, 0.3, 0.26), "add": 0.0, "energy": 1.0, "spin": 400.0})
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.SPARK, {"amount": 26, "life": 1.2, "once": false, "box": Vector3(half, 0.1, 0.5), "speed": Vector2(0.4, 1.4), "spread": 25.0, "gravity": Vector3(0, 1.4, 0), "size": Vector2(0.06, 0.15), "color": Color(1.0, 0.6, 0.2), "end": glow, "energy": 4.0, "along": true, "stretch": 1.8})
	for s: float in [-0.5, 0.5]:
		Vfx.light(n, Vector3(half * s, 0.5, 0.8), glow, 4.0, 6.0, 1.8, 0.5)


static func _light_wall(n: Node3D, half: float, color: Color) -> void:
	for i in 2:
		var pane := QuadMesh.new()
		pane.size = Vector2(half * 2.0, 3.4)
		var p := Vfx.mesh(n, pane, Vfx.shader("hradba", {"color": color, "fade": 1.0 - 0.45 * i}), Vector3(0, 1.7, -0.14 + 0.28 * i), false)
		UltFx._glide(p, p.material_override, "grow", 0.05, 1.0, 0.35)
	for s: float in [-1.0, 1.0]:                           # sloupy na krajích
		var post := tail(n, color, 0.24, 4.2, {"taper": 1.0, "pace": 1.0, "energy": 1.4, "ragged": 0.4})
		post.position = Vector3(half * s, 0, 0)
		post.rotation.x = -PI / 2.0
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.SPARK, {"amount": 60, "life": 1.2, "once": false, "box": Vector3(half, 0.2, 0.12), "speed": Vector2(0.6, 2.2), "spread": 8.0, "gravity": Vector3(0, 1.2, 0), "size": Vector2(0.06, 0.17), "color": color.lightened(0.4), "end": color, "energy": 4.0, "along": true, "stretch": 2.4})
	Vfx.cracked(n, Vector3(0, 0.07, 0), half * 1.05, color, 20.0, 0.0, 0.5, 0.5)
	for s: float in [-0.55, 0.55]:
		Vfx.light(n, Vector3(half * s, 1.3, 0.3), color, 5.5, 8.0, 3.0, 0.4)


## Liořina past: spící kořeny v zemi, vidí je jen její tým.
static func _trap(n: Node3D, color: Color) -> void:
	var bark := Vfx.shader("kura", {"tint": Color(1.0, 0.92, 0.7), "heat": 0.7, "tip": color.darkened(0.35), "tip_from": 0.55, "glow": color})
	for i in 7:
		var a := TAU * i / 7.0
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.35
		Vfx.mesh(n, Vfx.root([o * 0.15 + Vector3(0, -0.1, 0), o * 0.4 + Vector3(0, 0.16, 0), o * 0.8 + side + Vector3(0, 0.1, 0), o * 1.0 + side * 1.6 + Vector3(0, 0.34, 0)], [0.09, 0.075, 0.05, 0.003], 6, 3), bark)
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.GLOW, {"amount": 10, "life": 1.5, "once": false, "ring": 0.8, "speed": Vector2(0.1, 0.4), "gravity": Vector3(0, 0.4, 0), "size": Vector2(0.05, 0.12), "color": color.lightened(0.3), "energy": 2.4})
	Vfx.light(n, Vector3(0, 0.4, 0), color, 2.2, 1.5, 1.0)


## Semínko: klíček se světelným poupětem, které svítí do mlhy.
static func _seed(n: Node3D, color: Color) -> void:
	var bark := Vfx.shader("kura", {"tint": Color(0.9, 1.0, 0.6), "heat": 1.0, "tip": Color(0.2, 0.5, 0.12), "tip_from": 0.4, "glow": color})
	Vfx.mesh(n, Vfx.root([Vector3(0, -0.1, 0), Vector3(0.1, 0.35, 0.03), Vector3(-0.05, 0.75, 0), Vector3(0.05, 1.1, 0)], [0.09, 0.06, 0.045, 0.02], 7, 4), bark)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var o := Vector3(cos(a), 0, sin(a))
		Vfx.mesh(n, Vfx.root([Vector3(0, 0.02, 0), o * 0.3 + Vector3(0, 0.12, 0), o * 0.65 + Vector3(0, -0.06, 0)], [0.06, 0.04, 0.003], 6, 3), bark)
	Vfx.mesh(n, Models.sphere(0.17), Models.mat(color, 0.3, 0.0, 4.5), Vector3(0.05, 1.22, 0), false)
	for i in 5:
		var a := TAU * i / 5.0
		var petal := Vfx.mesh(n, RosnarFx._petal(0.5, 1.0, 0.5), Models.mat(Color(0.75, 0.95, 0.4), 0.6, 0.0, 0.5), Vector3(0.05, 1.08, 0))
		petal.scale = Vector3.ONE * 0.34
		petal.rotation = Vector3(0, a, 0)
	Vfx.particles(n, Vector3(0, 1.2, 0), Vfx.GLOW, {"amount": 22, "life": 1.6, "once": false, "ball": 0.3, "speed": Vector2(0.1, 0.5), "gravity": Vector3(0, 0.3, 0), "size": Vector2(0.05, 0.13), "color": color, "energy": 2.6, "swirl": 1.6})
	Vfx.light(n, Vector3(0, 1.4, 0), color, 7.0, 6.0, 2.6, 0.5)


static func _coin(n: Node3D) -> void:
	var gold := Color(1.0, 0.78, 0.3)
	var m := Models.mat(Color(1.0, 0.72, 0.25), 0.25, 0.9, 0.35)
	var coin := Node3D.new()
	coin.position.y = 0.55
	n.add_child(coin)
	var disk := Vfx.mesh(coin, Models.prism(0.24, 0.24, 0.05, 24), m)
	disk.rotation.x = PI / 2.0
	var rim := TorusMesh.new()
	rim.inner_radius = 0.2
	rim.outer_radius = 0.265
	Vfx.mesh(coin, rim, m).rotation.x = PI / 2.0
	coin.create_tween().set_loops().tween_property(coin, "rotation:y", TAU, 1.4).from(0.0)
	Vfx.particles(n, Vector3(0, 0.55, 0), Vfx.STAR, {"amount": 5, "life": 0.7, "once": false, "ball": 0.25, "speed": Vector2(0, 0.2), "gravity": Vector3.ZERO, "size": Vector2(0.12, 0.3), "color": gold, "energy": 3.0})
	Vfx.light(n, Vector3(0, 0.6, 0), gold, 2.2, 1.6, 1.3)


# ---------- Jednorázové efekty ----------

## Temnota se rozpadne do cárů (Pohlcení, Výměna, smrt hrdiny).
static func shadow(fx: Node3D, at: Vector3) -> void:
	var n := _spot(fx, at, 1.8)
	Vfx.smoke(n, Vector3(0, 0.9, 0), {"amount": 26, "life": 1.0, "ball": 0.45, "speed": Vector2(0.8, 3.0), "size": Vector2(0.8, 1.8), "lit": Color(0.2, 0.12, 0.32), "dark": Color(0.015, 0.005, 0.03), "glow": Color(Fx.VIOLET, 0.3), "color": Color(1, 1, 1, 0.75)})
	Vfx.particles(n, Vector3(0, 0.9, 0), Vfx.SPARK, {"amount": 44, "life": 0.7, "ball": 0.5, "speed": Vector2(1, 5), "gravity": Vector3(0, 3, 0), "damp": 3.0, "size": Vector2(0.09, 0.24), "color": Color(0.85, 0.65, 1.0), "end": Fx.VIOLET, "energy": 3.6, "along": true, "stretch": 3.0, "swirl": 2.0})
	Vfx.shock(n, Vector3(0, 0.13, 0), 1.9, Fx.VIOLET, 0.5, 1.8)
	Vfx.light(n, Vector3(0, 1.0, 0), Fx.VIOLET, 5.0, 6.0, 0.0, 0.4)


## Sloup světla: nová úroveň, příchod na základnu.
static func pillar(fx: Node3D, at: Vector3, color: Color, big := 1.0) -> void:
	var n := _spot(fx, at, 1.8)
	for i in 2:
		var p := tail(n, color.lightened(0.3 * i), (0.85 - 0.45 * i) * big, 5.5, {"pace": 1.4, "energy": 0.8, "ragged": 0.7, "core": 0.6})
		p.rotation.x = -PI / 2.0
		var t := p.create_tween()
		t.tween_property(p.material_override, "shader_parameter/fade", 0.0, 0.8).from(1.0).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(p, "scale:x", p.scale.x * 0.3, 0.8)
		t.parallel().tween_property(p, "scale:y", p.scale.y * 0.3, 0.8)
	Vfx.shock(n, Vector3(0, 0.13, 0), 2.4 * big, color, 0.7, 2.2)
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.SPARK, {"amount": 60, "life": 1.0, "burst": 0.6, "ring": 0.9 * big, "speed": Vector2(1.5, 5.0), "spread": 10.0, "gravity": Vector3(0, 1, 0), "size": Vector2(0.08, 0.22), "color": color.lightened(0.4), "end": color, "energy": 4.0, "along": true, "stretch": 3.2})
	Vfx.light(n, Vector3(0, 1.4, 0), color, 6.0 * big, 8.0, 0.0, 0.7)


static func heal(h: Unit) -> void:
	var green := Color(0.4, 1.0, 0.55)
	var n := _spot(h, Vector3.ZERO, 1.8)
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.SPARK, {"amount": 34, "life": 0.9, "burst": 0.5, "ring": 0.7, "speed": Vector2(1, 3), "spread": 10.0, "gravity": Vector3(0, 0.8, 0), "size": Vector2(0.08, 0.2), "color": Color(0.75, 1.0, 0.8), "end": green, "energy": 3.4, "along": true, "stretch": 2.8, "local": true})
	Vfx.particles(n, Vector3(0, 0.8, 0), Vfx.LEAF, {"amount": 12, "life": 1.2, "ring": 0.6, "tall": 1.0, "speed": Vector2(0.4, 1.5), "gravity": Vector3(0, 0.8, 0), "size": Vector2(0.14, 0.28), "color": Color(0.5, 0.9, 0.4), "energy": 1.4, "add": 0.0, "spin": 240.0, "swirl": 1.6})
	Vfx.shock(n, Vector3(0, 0.13, 0), 1.4, green, 0.6, 1.5)
	Vfx.light(n, Vector3(0, 1.0, 0), green, 4.0, 4.5, 0.0, 0.6)


static func splash(fx: Node3D, at: Vector3, color: Color) -> void:
	var n := _spot(fx, at, 2.0)
	var pool := UltFx._disk(n, "voda", Vector3(0, 0.1, 0), 2.0, {"color": color, "fade": 1.0})
	UltFx._glide(pool, pool.material_override, "grow", 0.1, 1.0, 0.35)
	pool.create_tween().tween_property(pool.material_override, "shader_parameter/fade", 0.0, 0.7).set_delay(0.7)
	Vfx.particles(n, Vector3(0, 0.3, 0), Vfx.GLOW, {"amount": 110, "life": 0.8, "ring": 0.7, "speed": Vector2(2.5, 7.0), "spread": 32.0, "gravity": Vector3(0, -15, 0), "size": Vector2(0.07, 0.24), "color": Color(0.75, 0.93, 1.0, 0.95), "end": color, "energy": 1.4})
	Vfx.smoke(n, Vector3(0, 0.4, 0), {"amount": 16, "life": 1.0, "ring": 0.8, "speed": Vector2(0.5, 1.8), "size": Vector2(0.8, 1.7), "lit": Color(0.55, 0.72, 0.8), "dark": Color(0.08, 0.16, 0.22), "color": Color(1, 1, 1, 0.45)})
	Vfx.shock(n, Vector3(0, 0.14, 0), 2.4, color, 0.6, 1.6)


static func dig(fx: Node3D, at: Vector3) -> void:
	var n := _spot(fx, at, 2.0)
	Vfx.cracked(n, Vector3(0, 0.07, 0), 1.7, Color(0.45, 0.85, 0.5), 1.8, 0.0, 0.35, 0.1)
	Vfx.particles(n, Vector3(0, 0.2, 0), Vfx.CHIP, {"amount": 80, "life": 1.0, "ring": 0.8, "speed": Vector2(3, 9), "spread": 35.0, "gravity": Vector3(0, -15, 0), "size": Vector2(0.1, 0.36), "color": Color(0.3, 0.22, 0.15), "energy": 1.0, "add": 0.0, "spin": 420.0})
	Vfx.smoke(n, Vector3(0, 0.3, 0), {"amount": 28, "life": 1.3, "ring": 0.9, "speed": Vector2(0.8, 2.6), "out": 1.4, "size": Vector2(0.9, 2.0), "lit": Color(0.56, 0.46, 0.35), "dark": Color(0.16, 0.11, 0.08), "color": Color(1, 1, 1, 0.6)})
	Vfx.shock(n, Vector3(0, 0.13, 0), 2.2, Color(0.7, 0.55, 0.4), 0.5, 1.2)


## Kořeny vyrazí ze země a obejmou, co na nich stojí.
static func roots(fx: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var n := _spot(fx, at, 2.4)
	var bark := Vfx.shader("kura", {"tint": Color(1.0, 0.9, 0.7), "heat": 1.0, "tip": color.darkened(0.4), "tip_from": 0.65, "glow": color})
	for i in 9:
		var a := TAU * i / 9.0 + randf_range(-0.15, 0.15)
		var o := Vector3(cos(a), 0, sin(a)) * radius
		var side := Vector3(-sin(a), 0, cos(a)) * radius * 0.6
		var high := randf_range(1.1, 1.9)
		var r := Vfx.mesh(n, Vfx.root([o * 1.1 + Vector3(0, -0.4, 0), o * 1.15 + Vector3(0, high * 0.45, 0), o * 0.8 + side * 0.5 + Vector3(0, high, 0), o * 0.35 + side + Vector3(0, high * 0.9, 0)], [0.17, 0.13, 0.08, 0.004], 7, 4), bark, Vector3(0, -2.2, 0))
		var t := r.create_tween()
		t.tween_property(r, "position:y", 0.0, 0.16 + 0.05 * randf()).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		t.tween_interval(0.95)
		t.tween_property(r, "position:y", -2.4, 0.4).set_ease(Tween.EASE_IN)
	blast(n, Vector3.ZERO, radius * 1.3, color)


static func bloom(fx: Node3D, at: Vector3, color: Color) -> void:
	var n := _spot(fx, at, 2.6)
	ring(n, Vector3.ZERO, 2.4, color)
	Vfx.particles(n, Vector3(0, 1.4, 0), Vfx.PETAL, {"amount": 60, "life": 1.8, "ball": 0.8, "speed": Vector2(1.5, 5.0), "gravity": Vector3(0, -2.2, 0), "damp": 2.0, "size": Vector2(0.14, 0.32), "color": color.lightened(0.2), "energy": 1.4, "add": 0.0, "spin": 260.0, "swirl": 1.8})
	Vfx.particles(n, Vector3(0, 0.6, 0), Vfx.GLOW, {"amount": 40, "life": 1.4, "ball": 0.8, "speed": Vector2(0.5, 2.5), "gravity": Vector3(0, 1.2, 0), "size": Vector2(0.07, 0.18), "color": color, "energy": 3.0, "swirl": 1.6})


## Výbuch po spojení rudého a modrého proudu.
static func mark(fx: Node3D, at: Vector3, foot: Vector3) -> void:
	hit(fx, at, foot, Fx.BLUE, 1.15)
	var n := _spot(fx, at, 1.4)
	_dark_ball(n, 0.55, Fx.VIOLET).create_tween().tween_property(n, "scale", Vector3.ONE * 0.05, 0.28).set_ease(Tween.EASE_IN)
	Vfx.particles(n, Vector3.ZERO, Vfx.SPARK, {"amount": 34, "life": 0.6, "ball": 0.3, "speed": Vector2(3, 8), "gravity": Vector3.ZERO, "damp": 6.0, "size": Vector2(0.1, 0.26), "color": Color(1.0, 0.6, 0.75), "end": Fx.VIOLET, "energy": 4.5, "along": true, "stretch": 3.4})


static func eclipse_burst(fx: Node3D, at: Vector3, reach: float) -> void:
	blast(fx, at, reach, Fx.VIOLET)
	var n := _spot(fx, at, 2.6)
	for c: Color in [Fx.RED, Fx.BLUE]:
		Vfx.particles(n, Vector3(0, 1.6, 0), Vfx.SPARK, {"amount": 90, "life": 0.8, "ball": 0.5, "speed": Vector2(6, 16), "gravity": Vector3(0, -4, 0), "damp": 9.0, "size": Vector2(0.12, 0.34), "color": c.lightened(0.4), "end": c, "energy": 5.0, "along": true, "stretch": 4.0})
	Vfx.smoke(n, Vector3(0, 0.8, 0), {"amount": 44, "life": 1.5, "ring": reach * 0.4, "speed": Vector2(1, 3.5), "out": reach * 0.9, "damp": 2.0, "size": Vector2(1.4, 3.0), "lit": Color(0.24, 0.16, 0.36), "dark": Color(0.02, 0.01, 0.04), "glow": Color(Fx.VIOLET, 0.4), "color": Color(1, 1, 1, 0.6)})
	Vfx.shock(n, Vector3(0, 0.18, 0), reach * 1.3, Color(1.0, 0.85, 1.0), 0.4, 3.4)
