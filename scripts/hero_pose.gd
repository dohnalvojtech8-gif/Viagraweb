class_name HeroPose
extends RefCounted
## Účinky na postavě: štít, omráčení, obvazy a neviditelnost. Jen vzhled, bez vlivu na pravidla.

static var _shield_look: ShaderMaterial

var hero: Hero
var body: Node3D
var style := ""
var _time := 0.0
var _death := 0.0
var _swing := 0                ## kterou rukou je na řadě
var _bubble: MeshInstance3D
var _wrap: MeshInstance3D
var _stars: Node3D
var _ghost := false


func _init(h: Hero, s := "") -> void:
	hero = h
	style = s
	body = h.model.get_node("Body")
	_bubble = Models.add(h, Models.sphere(1.0), _shell(), Vector3(0, h.height * 0.5, 0))
	_bubble.scale = Vector3.ONE * h.height * 0.62
	_wrap = Models.add(h, Models.tube([Vector3(0, 0.05, 0), Vector3(0, 0.5, 0), Vector3(0, 1.2, 0), Vector3(0, 1.8, 0), Vector3(0, h.height, 0)], [0.3, 0.42, 0.5, 0.3, 0.12], 12), Models.mat(Color(0.78, 0.72, 0.55), 1.0))
	_stars = Models.pivot(h, "Stars", Vector3(0, h.height + 0.25, 0))
	for i in 4:
		var a := TAU * i / 4.0
		Models.add(_stars, Models.prism(0.0, 0.09, 0.18, 4), Models.mat(Color(1.0, 0.85, 0.35), 0.4, 0.0, 3.0), Vector3(sin(a), 0, cos(a)) * 0.42)
	for n: Node3D in [_bubble, _wrap, _stars]:
		n.visible = false
		for m: Node in [n] + n.get_children():
			if m is MeshInstance3D:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Bublina štítu svítí jen na okraji, aby hrdinu nezakryla.
static func _shell() -> ShaderMaterial:
	if _shield_look == null:
		_shield_look = ShaderMaterial.new()
		_shield_look.shader = Shader.new()
		_shield_look.shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	ALBEDO = vec3(0.55, 0.75, 1.0);
	ALPHA = edge * 0.6 + 0.02;
}"""
	return _shield_look


## Voláno ve chvíli, kdy útok vyletí.
func kick() -> void:
	pass


func animate(delta: float) -> void:
	_time += delta
	_effects(delta)


func _effects(delta: float) -> void:
	_death = move_toward(_death, 0.0 if hero.alive else 1.0, delta * 1.6)
	_bubble.visible = hero.alive and hero.shields.any(func(s: Dictionary) -> bool: return s["amount"] > 1.0 and s["tag"] != "P")
	_wrap.visible = hero.alive and hero.mummy_left > 0.0
	_stars.visible = hero.alive and hero.stun_left > 0.0 and hero.air_left <= 0.0
	_stars.rotation.y += delta * 5.0
	hero.model.visible = _death < 1.0 and not hero.untargetable
	# Vlastní a spojenečtí neviditelní hrdinové jsou průsvitní, soupeři je nevidí vůbec.
	var hidden := hero.stealth_left > 0.0
	if hidden != _ghost:
		_ghost = hidden
		for m: MeshInstance3D in hero.model.find_children("*", "MeshInstance3D", true, false):
			m.transparency = 0.65 if hidden else 0.0
