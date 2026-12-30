class_name Fx
extends Node3D
## Viditelné efekty. Na průběh zápasu nemají vliv, bez obrazu se přeskočí.

const RED := Models.RED_GLOW
const BLUE := Models.BLUE_GLOW
const VIOLET := Color(0.62, 0.3, 1.0)

var game: Game
var _marker: Shader = load("res://shaders/marker.gdshader")
var _plane := PlaneMesh.new()


## Každý efekt jednou předem vykreslí za nabídkou, aby se napoprvé v boji nezasekl.
var sound := Zvuk.new()


func _enter_tree() -> void:
	if sound.get_parent() == null:
		add_child(sound)


func warm_up(at: Vector2) -> void:
	var c := game.heroes[0]
	for kind: String in ["red_bolt", "blue_field", "eclipse", "spear", "geyser", "depth", "dusk", "sunfall", "quake", "stone_wall", "light_wall",
			"lava", "chain", "shell", "bullet", "storm", "arrow", "seed", "trap", "curse", "pearl", "coin", "orb", "vine", "thorns", "stub", "flower", "seedling"]:
		var n := spell_node({"kind": kind, "color": VIOLET, "radius": 200.0, "time": 1.0, "team": 0}, {"at": at, "dir": Vector2.RIGHT, "life": 1.0}, c)
		get_tree().create_timer(1.5).timeout.connect(n.queue_free)
	eclipse_burst(at, 200.0)
	mark_burst(c)
	red_impact(c)
	shadow_burst(at)
	level_up(c)
	arc(at, Vector2.RIGHT, 200.0, 90.0, VIOLET)
	beam(at, at + Vector2(300, 0), VIOLET, 60.0)
	aura(c, 1.0, VIOLET)
	echo(c, at + Vector2(100, 0))
	heal(c, 1.0)
	geyser(at, 200.0, BLUE)
	for id: String in HeroData.HEROES:
		blast(at, 150.0, HeroData.of(id)["color"])


func marker(mode: int, color: Color, energy := 1.0) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = _marker
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("energy", energy)
	var i := MeshInstance3D.new()
	_plane.size = Vector2(2, 2)
	i.mesh = _plane
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.position.y = 0.05
	return i


## Efekt v mlze nebo daleko od kamery nemá smysl ukazovat.
func shown(at: Vector2) -> bool:
	if game.headless:
		return false
	if game.player == null:
		return true
	var eye := get_viewport().get_camera_3d()
	if eye and Arena.to_logic(eye.global_position).distance_to(at) > 3600.0:
		return false
	return game.can_see_place(game.player.team, at)


func _hold(n: Node3D, at: Vector3) -> Node3D:
	n.position = at
	add_child(n)
	return n


func wave(at: Vector2, radius: float, color: Color, time := 0.45, energy := 2.0) -> void:
	if shown(at):
		Vfx.shock(self, Arena.to_world(at, 0.12), radius * 0.01, color, time, energy)


func burst(at: Vector3, color: Color, amount := 14, power := 4.0, size := 0.09, time := 0.45, glow := 3.0) -> void:
	if not shown(Arena.to_logic(at)):
		return
	var o := {"amount": amount, "life": time, "ball": 0.15, "speed": Vector2(power * 0.4, power), "free": true}
	if glow > 1.0:
		Vfx.particles(self, at, Vfx.SPARK, o.merged({"size": Vector2(size * 1.2, size * 2.6), "color": color.lightened(0.3), "end": color, "energy": glow * 1.3, "along": true, "stretch": 2.8, "gravity": Vector3(0, -5, 0)}))
	else:
		Vfx.particles(self, at, Vfx.CHIP, o.merged({"size": Vector2(size * 0.8, size * 2.0), "color": color, "energy": 1.0, "add": 0.0, "spin": 380.0, "gravity": Vector3(0, -13, 0)}))


func flash(at: Vector3, color: Color, reach := 4.0, energy := 5.0, time := 0.25) -> void:
	if not shown(Arena.to_logic(at)):
		return
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	_hold(l, at)
	var t := create_tween()
	t.tween_property(l, "light_energy", 0.0, time)
	t.tween_callback(l.queue_free)


# --- Střely ---

func orb(caster: Unit) -> Node3D:
	var n := Node3D.new()
	var color: Color = Models.TEAM[caster.team]
	var size := 0.09
	if caster.kind == Unit.Kind.TOWER:
		size = 0.24
	elif caster is Hero:
		size = 0.13
		color = (caster as Hero).kit.color("P")
	elif caster is Minion and (caster as Minion).type == "siege":
		size = 0.18
	Vfx.mesh(n, Models.sphere(size), Models.mat(color.lightened(0.3), 0.4, 0.0, 5.0), Vector3.ZERO, false)
	if caster.kind != Unit.Kind.MINION:
		HeroFx.tail(n, color, size * 2.0, size * 15.0, {"pace": 4.0, "energy": 1.4})
		HeroFx.wake(n, color, 0.45 if caster is Hero else 0.9)
	_hold(n, Arena.to_world(caster.pos, caster.height * 0.6))
	return n


func spark(target: Unit, attacker: Unit) -> void:
	if attacker == null or attacker.kind == Unit.Kind.MINION or not shown(target.pos):
		return
	var at := target.visual_position() + Vector3(0, target.height * 0.5, 0)
	if attacker is Hero and Zvuk.HITS.has((attacker as Hero).hero_id):
		sound.one_of(Zvuk.HITS[(attacker as Hero).hero_id], at, -2.0)
	if target is Hero and Zvuk.BODIES.has((target as Hero).hero_id):
		sound.one_of(Zvuk.BODIES[(target as Hero).hero_id], at, -3.0)
	if attacker is Hero:
		HeroFx.hit(self, at, target.visual_position(), (attacker as Hero).kit.color("P"), 0.62)
		return
	var color: Color = Models.TEAM[attacker.team]
	burst(at, color, 14, 5.5, 0.07, 0.35)
	flash(at, color, 3.0, 3.5, 0.15)
	if attacker.kind == Unit.Kind.TOWER:
		HeroFx.hit(self, at, target.visual_position(), color, 1.2)


func red_impact(u: Unit) -> void:
	if not shown(u.pos):
		return
	HeroFx.hit(self, u.visual_position() + Vector3(0, u.height * 0.5, 0), u.visual_position(), HeroData.of("dark-horn")["color"], 1.35)


func mark_burst(u: Unit) -> void:
	if not shown(u.pos):
		return
	HeroFx.mark(self, u.visual_position() + Vector3(0, u.height * 0.6, 0), u.visual_position())


func eclipse_burst(center: Vector2, reach := 340.0) -> void:
	if not shown(center):
		return
	HeroFx.eclipse_burst(self, Arena.to_world(center), reach * 0.01)
	if game.player and center.distance_to(game.player.pos) < 1300.0:
		game.impact.emit(0.32)


# --- Ostatní ---

func shadow_burst(at: Vector2) -> void:
	if shown(at):
		HeroFx.shadow(self, Arena.to_world(at))


func level_up(h: Hero) -> void:
	if shown(h.pos):
		HeroFx.pillar(h, Vector3.ZERO, Color(1.0, 0.76, 0.32))


## Hláška při schopnosti. Vlastní hrdina mluví častěji než ostatní, ultimátku ohlásí každý.
func cast_line(h: Hero, slot: String) -> void:
	var mine := h == game.player
	if slot == "R":
		sound.say(h, "r")
	else:
		sound.say(h, slot.to_lower(), 0.4 if mine else 0.2, 7.0 if mine else 14.0, -2.0)


func kill_line(h: Hero) -> void:
	sound.say(h, "zabiti", 1.0, 1.5)


func hero_death(h: Hero) -> void:
	sound.say(h, "smrt")
	shadow_burst(h.pos)
	wave(h.pos, 300.0, Models.TEAM[h.team], 0.8)


func order_ping(at: Vector2, attack: bool) -> void:
	if not shown(at):
		return
	var w := marker(3, Color(1.0, 0.3, 0.25) if attack else Color(0.4, 0.95, 0.75), 1.4)
	_hold(w, Arena.to_world(at, 0.07))
	w.scale = Vector3.ONE * 0.65
	var t := create_tween()
	t.tween_method(func(v: float) -> void: w.material_override.set_shader_parameter("progress", v), 0.05, 1.0, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(w.queue_free)


# --- Schopnosti ---


func _part(parent: Node3D, mesh: Mesh, m: Material, at := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var i := Models.add(parent, mesh, m, at, rot)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return i


## Vzhled kouzla podle popisu. Stejně ho postaví hostitel i ostatní hráči.
func spell_node(look: Dictionary, motion: Dictionary, caster: Unit) -> Node3D:
	var at: Vector2 = motion["at"]
	var color: Color = look.get("color", VIOLET)
	var radius: float = look.get("radius", 100.0) * 0.01
	var kind: String = look["kind"]
	if Zvuk.SPELLS.has(kind) and shown(at):
		sound.play(Zvuk.SPELLS[kind][0], Arena.to_world(at, 1.0), Zvuk.SPELLS[kind][1])
	match kind:
		"orb": return orb(caster)
		"tide":
			var wave := DragonForm.wave(color, radius)
			var d: Vector2 = motion["dir"]
			wave.rotation.y = atan2(-d.x, -d.y)
			_hold(wave, Arena.to_world(at, 0.6))
			return wave
	var n := Node3D.new()
	if motion.has("dir"):
		var d: Vector2 = motion["dir"]
		n.rotation.y = atan2(-d.x, -d.y)
	var height := 1.1
	if UltFx.build(n, look, motion, caster):
		_hold(n, Arena.to_world(at, 1.1 if kind == "scar" else 0.0))
		return n
	var lift := HeroFx.build(n, look, motion, caster)
	if lift >= 0.0:
		_hold(n, Arena.to_world(at, lift))
		if kind == "stone_wall":
			_nudge(at, 0.2)
		return n
	match kind:
		"vine":
			RosnarFx.hook(n, color)                             # roste s letem hrotu, viz LineShot.render
		"vine_bond":
			RosnarFx.vine(n, color, 1.6)
		"root_bond":
			RosnarFx.bond(n, color, look.get("apart", 500.0) * 0.01)
		"thorns":
			height = 0.0
			RosnarFx.thorns(n, radius, color, motion.get("life", 3.0))
			_nudge(at, 0.16)
		"stub":
			height = 0.0
			RosnarFx.stub(n, radius, motion.get("life", 10.0))
		"flower":
			height = 0.0
			RosnarFx.flower(n, color, motion.get("life", 2.0))
			_nudge(at, 0.2)
		"seedling":
			height = 0.0
			RosnarFx.seedling(n, radius, color)
	_hold(n, Arena.to_world(at, height))
	return n


## Natáhne pouto mezi dvě místa.
func stretch(n: Node3D, from: Vector3, to: Vector3) -> void:
	from.y += 1.1
	to.y += 1.1
	n.position = from
	var len := from.distance_to(to)
	if len > 0.05:
		n.basis = Basis.looking_at(from - to)
	RosnarFx.reach(n, len)
	if n.has_meta("cuffs"):
		var cuffs: Array = n.get_meta("cuffs")
		(cuffs[0] as Node3D).global_position = from
		(cuffs[1] as Node3D).global_position = to


## Květ vyšlehne úponkem po soupeři.
func lash(from: Vector2, u: Unit, color: Color) -> void:
	if not shown(from) and not shown(u.pos):
		return
	var n := Node3D.new()
	RosnarFx.vine(n, color, 1.7)
	_hold(n, Arena.to_world(from, 0.0))
	var start := Arena.to_world(from, 1.6)
	var t := n.create_tween()
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(u):                            # švihne obloukem shora
			var to := start.lerp(u.visual_position(), k)
			to.y += sin(k * PI) * 2.4
			stretch(n, start, to), 0.02, 1.0, 0.14).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		if is_instance_valid(u):
			sound.play("rosnar/r_kousnuti", u.visual_position(), -2.0)
			RosnarFx.lash_hit(self, u.visual_position(), u.radius * 0.01, u.height, color)
			_nudge(u.pos, 0.16))
	t.tween_interval(0.5)
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(u):
			stretch(n, start, start.lerp(u.visual_position(), k)), 1.0, 0.02, 0.18)
	t.tween_callback(n.queue_free)


func vine_hit(u: Unit, color: Color, time: float) -> void:
	if shown(u.pos):
		sound.play("rosnar/q_chyt", u.visual_position(), -1.0)
		RosnarFx.hook_hit(self, u.visual_position(), u.radius * 0.01, u.height, time, color)
		_nudge(u.pos, 0.12)


## Rosnar se přitáhne za úponkem.
func pull(u: Unit) -> void:
	if shown(u.pos):
		sound.play("rosnar/q_skok", u.visual_position(), -3.0)


func thorn_prick(u: Unit, color: Color) -> void:
	if shown(u.pos):
		sound.play("rosnar/w_bodnuti", u.visual_position(), -6.0)
		RosnarFx.prick(self, u.visual_position(), u.height, color)


func root_snap(a: Vector2, b: Vector2, color: Color) -> void:
	if shown(a) or shown(b):
		sound.play("rosnar/e_prasknuti", Arena.to_world((a + b) * 0.5, 1.0), 0.0)
		RosnarFx.snap(self, Arena.to_world(a, 1.1), Arena.to_world(b, 1.1), color)
		_nudge((a + b) * 0.5, 0.2)


# --- Ultimátky a nové spelly, vzhled je v UltFx ---

func devour(from: Vector2, to: Vector2, color: Color) -> void:
	if shown(from):
		UltFx.devour(self, Arena.to_world(from, 1.1), Arena.to_world(to, 2.1), color)


func scars(h: Hero, time: float, color: Color) -> void:
	if shown(h.pos):
		UltFx.scars(h, time, color)


func scar(h: Hero, count: int, color: Color) -> void:
	if shown(h.pos):
		UltFx.scar(h, count, color)


func cave_in(at: Vector2, radius: float, color: Color) -> void:
	if shown(at):
		UltFx.cave_in(self, Arena.to_world(at), radius * 0.01, color)
		_nudge(at, 0.4)


func contract(u: Unit, time: float, color: Color) -> void:
	if shown(u.pos):
		UltFx.contract(u, time, color)


func contract_paid(u: Unit, to: Unit, gold: bool) -> void:
	if shown(u.pos):
		UltFx.contract_paid(self, u, to, gold)


func bet(u: Unit, time: float, color: Color) -> void:
	if shown(u.pos):
		UltFx.bet(u, time, color)


func debt(u: Unit, time: float, color: Color) -> void:
	if shown(u.pos):
		UltFx.debt(u, time, color)


func bloom(at: Vector2, color: Color) -> void:
	if shown(at):
		HeroFx.bloom(self, Arena.to_world(at), color)


func spell_end(node: Node3D, look: Dictionary, at: Vector2) -> void:
	if look["kind"] == "coin":
		burst(Arena.to_world(at, 0.5), Color(1.0, 0.8, 0.3), 14, 4.0, 0.07, 0.45)
	if UltFx.close(node, look) or HeroFx.close(node, look):
		return
	node.queue_free()


func impact(u: Unit, color: Color) -> void:
	if shown(u.pos):
		HeroFx.hit(self, u.visual_position() + Vector3(0, u.height * 0.5, 0), u.visual_position(), color)


func ring(at: Vector2, radius: float, color: Color) -> void:
	if shown(at):
		HeroFx.ring(self, Arena.to_world(at), radius * 0.01, color)


func blast(at: Vector2, radius: float, color: Color) -> void:
	if shown(at):
		HeroFx.blast(self, Arena.to_world(at), radius * 0.01, color)
		_nudge(at, 0.14)


func _nudge(at: Vector2, amount: float) -> void:
	if game.player and at.distance_to(game.player.pos) < 1300.0:
		game.impact.emit(amount)


## Seknutí: rychle se rozevře srpek světla.
func arc(at: Vector2, dir: Vector2, reach: float, angle: float, color: Color, claws := 0.0, tilt := 0.0) -> void:
	if not shown(at):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := reach * 0.01
	var steps := 28
	var half := deg_to_rad(angle * 0.5)
	for i in steps + 1:
		var u := float(i) / steps
		var a := lerpf(half, -half, u)
		var thin := sin(PI * u)
		for k: float in [0.0, 1.0]:
			var q := lerpf(r * (1.0 - 0.6 * thin), r, k)
			st.set_uv(Vector2(u, k))
			st.add_vertex(Vector3(sin(a) * q, (k - 0.5) * 0.3 * thin, -cos(a) * q))
	for i in steps:
		var v := i * 2
		for j: int in [v, v + 1, v + 2, v + 2, v + 1, v + 3]:
			st.add_index(j)
	var m := Vfx.shader("sek", {"color": color, "progress": 0.0, "claws": claws, "seed": randf()})
	var n := Node3D.new()
	_part(n, st.commit(), m)
	n.rotation = Vector3(0, atan2(-dir.x, -dir.y), tilt)
	_hold(n, Arena.to_world(at, 1.15))
	Vfx.particles(n, Vector3(0, 0, -r * 0.8), Vfx.SPARK, {"amount": 16, "life": 0.35, "speed": Vector2(2, 7), "ball": 0.3, "size": Vector2(0.08, 0.22), "color": color.lightened(0.4), "end": color, "energy": 4.0, "along": true, "stretch": 2.6, "delay": 0.06})
	var t := n.create_tween()
	t.tween_property(m, "shader_parameter/progress", 1.0, 0.34).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.2)
	t.tween_callback(n.queue_free)
	flash(Arena.to_world(at + dir * reach * 0.5, 1.0), color, 4.0, 2.5, 0.15)


## Základní útok zblízka.
func swing(h: Hero, at: Vector2, color: Color) -> void:
	var plant := h.hero_id in ["rosnar", "murgan"]
	arc(h.pos, (at - h.pos).normalized(), minf(h.pos.distance_to(at) + 60.0, 330.0), 105.0, color, 4.0 if plant else 0.0, randf_range(-0.6, 0.6))


func beam(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	if shown(from) or shown(to):
		HeroFx.beam(self, Arena.to_world(from, 1.2), Arena.to_world(to, 1.2), color, width * 0.01)


func tracer(from: Unit, to: Unit, color: Color) -> void:
	if not shown(from.pos) and not shown(to.pos):
		return
	var at := to.visual_position() + Vector3(0, to.height * 0.5, 0)
	HeroFx.beam(self, from.visual_position() + Vector3(0, from.height * 0.6, 0), at, Color(1.0, 0.8, 0.45), 0.09)
	HeroFx.hit(self, at, to.visual_position(), color, 0.5)


## Stopa za hrdinou při skoku.
func trail(h: Unit, time: float, color: Color) -> void:
	if not shown(h.pos):
		return
	var o := {"amount": 40, "life": 0.5, "ball": 0.45, "speed": Vector2(0.2, 1.6), "gravity": Vector3(0, -1, 0), "size": Vector2(0.1, 0.26), "color": color.lightened(0.3), "end": color, "energy": 4.0, "along": true, "stretch": 2.2, "once": false}
	var both: Array[GPUParticles3D] = [Vfx.particles(h, Vector3(0, 0.9, 0), Vfx.SPARK, o),
		Vfx.smoke(h, Vector3(0, 0.6, 0), {"amount": 22, "life": 0.6, "ball": 0.3, "speed": Vector2(0.1, 0.6), "size": Vector2(0.8, 1.6), "color": Color(1, 1, 1, 0.4), "once": false})]
	for p in both:
		var t := p.create_tween()
		t.tween_property(p, "emitting", false, 0.0).set_delay(maxf(0.1, time))
		t.tween_interval(0.9)
		t.tween_callback(p.queue_free)


func geyser(at: Vector2, radius: float, color: Color) -> void:
	if shown(at):
		HeroFx.geyser(self, Arena.to_world(at), radius * 0.01, color)
		_nudge(at, 0.2)


## Záře kolem hrdiny po dobu účinku.
func aura(h: Unit, time: float, color: Color) -> void:
	if shown(h.pos):
		HeroFx.aura(h, time, color)


func heal(h: Unit, _amount: float) -> void:
	if shown(h.pos):
		HeroFx.heal(h)


func volcano(at: Vector2, radius: float) -> void:
	slam(at, radius)
	flash(Arena.to_world(at, 1.5), Color(1.0, 0.4, 0.1), 12.0, 12.0, 0.5)


func puddle(at: Vector2, color: Color) -> void:
	if shown(at):
		HeroFx.splash(self, Arena.to_world(at), color)


## Průsvitný dvojník sekne po cíli a zmizí.
func echo(h: Hero, at: Vector2) -> void:
	if not shown(at):
		return
	var dir := (at - h.pos).normalized()
	var from := at - dir.rotated(randf_range(-1.3, 1.3)) * 150.0
	var n := UltFx.shade(self, h, Arena.to_world(from), atan2(from.x - at.x, from.y - at.y), 0.4, "uder1", Color(1.0, 0.85, 0.5))
	n.create_tween().tween_property(n, "position", Arena.to_world(at - (at - from).normalized() * 60.0), 0.18)
	arc(from, (at - from).normalized(), 190.0, 100.0, Color(1.0, 0.85, 0.5))


## Obrys hrdiny zůstane stát na místě.
func ghost(h: Hero, at: Vector2, time: float) -> void:
	if shown(at):
		UltFx.shade(self, h, Arena.to_world(at), atan2(-h.facing.x, -h.facing.y), time, "klid", Color(1.0, 0.85, 0.5))


func dig(at: Vector2) -> void:
	if shown(at):
		HeroFx.dig(self, Arena.to_world(at))
		_nudge(at, 0.08)


func roots(at: Vector2, radius: float, color: Color) -> void:
	if shown(at):
		HeroFx.roots(self, Arena.to_world(at), radius * 0.01, color)


func sunburst(at: Vector2, radius: float, color: Color) -> void:
	if shown(at):
		HeroFx.blast(self, Arena.to_world(at), radius * 0.01, color)
		HeroFx.pillar(self, Arena.to_world(at), color, 1.6)
		_nudge(at, 0.25)


## Příchod na místo oživení po návratu nebo smrti.
func arrive(at: Vector2) -> void:
	if shown(at):
		HeroFx.pillar(self, Arena.to_world(at), Color(0.45, 0.75, 1.0), 1.3)


func minion_death(u: Unit) -> void:
	if u is Monster and (u as Monster).pose:
		_beast_death(u as Monster)
		return
	burst(u.visual_position() + Vector3(0, u.height * 0.5, 0), Models.TEAM[u.team], 10, 3.5, 0.08, 0.45)
	# Poslední rána minionem mrští.
	var t := u.create_tween()
	var away := Vector3(u.hit_dir.x, 0, u.hit_dir.y) * 1.3
	t.tween_property(u.model, "position", away * 0.55 + Vector3(0, 0.75, 0), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(u.model, "rotation:x", 1.2, 0.3)
	t.tween_property(u.model, "position", away, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(u.model, "scale", Vector3(1.25, 0.05, 1.25), 0.14).set_ease(Tween.EASE_IN)
	t.tween_interval(0.4)
	t.tween_callback(u.queue_free)


## Bestie se skutečnou kostrou se svalí, dopadne do prachu a po chvíli se propadne do země.
func _beast_death(m: Monster) -> void:
	var fall := m.pose.die()
	var at := m.visual_position()
	var big := m.radius * 0.012
	var t := m.create_tween()
	t.tween_interval(fall * 0.55)
	t.tween_callback(func() -> void:
		Vfx.smoke(self, at + Vector3(0, 0.15, 0), {"ring": big * 1.4, "ring_in": big * 0.5, "amount": 26, "life": 1.3, "spread": 50.0, "speed": Vector2(0.8, 2.4), "out": 2.2, "size": Vector2(0.9, 2.0) * big, "lit": Color(0.62, 0.55, 0.46), "dark": Color(0.2, 0.16, 0.14), "color": Color(1, 1, 1, 0.34)}))
	t.tween_interval(fall * 0.45 + 1.6)
	t.tween_property(m.model, "position:y", -m.radius * 0.022, 1.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(m.queue_free)


func collapse(u: Unit) -> void:
	if game.headless:
		return
	var at := u.visual_position()
	burst(at + Vector3(0, 2.5, 0), Models.TEAM[u.team], 50, 11.0, 0.18, 1.1)
	burst(at + Vector3(0, 1.0, 0), Color(0.3, 0.3, 0.36), 50, 8.0, 0.28, 1.2, 0.05)
	flash(at + Vector3(0, 3, 0), Models.TEAM[u.team], 16.0, 14.0, 0.7)
	wave(u.pos, 620.0, Models.TEAM[u.team], 0.9, 2.5)
	var t := u.create_tween()
	t.tween_property(u.model, "position:y", -4.6 if u.kind == Unit.Kind.TOWER else -3.6, 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(u.model, "rotation:z", 0.16, 1.1)


## Úder Lekrona do země.
func slam(at: Vector2, radius: float) -> void:
	if shown(at):
		ObrPose.slam(self, Arena.to_world(at), radius * 0.01)
	if not game.headless and game.player and at.distance_to(game.player.pos) < 1500.0:
		game.impact.emit(0.3)
