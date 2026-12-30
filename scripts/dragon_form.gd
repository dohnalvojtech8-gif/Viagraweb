class_name DragonForm
extends Node3D
## Dočasný mořský drak Nymery z jednoduchých tvarů: vlnící se tělo, ploutve, rohy. Hledí k -Z.

const PARTS := 28

var _spine: Array[Node3D] = []


func _init() -> void:
	var scales := Models.mat(Color(0.13, 0.34, 0.52), 0.35, 0.35)
	var belly := Models.mat(Color(0.62, 0.72, 0.76), 0.45, 0.2)
	var fin := Models.mat(Color(0.2, 0.75, 0.68), 0.5, 0.0, 0.5)
	var horn := Models.mat(Color(0.86, 0.82, 0.7), 0.6)
	var eye := Models.mat(Color(0.3, 1.0, 1.0), 0.3, 0.0, 3.0)
	for i in PARTS:
		var part := Node3D.new()
		add_child(part)
		_spine.append(part)
		var r := 0.42 - 0.31 * maxf(0.0, (i - 7.0) / (PARTS - 8.0))
		Models.add(part, Models.sphere(r), scales)
		Models.add(part, Models.sphere(r * 0.72), belly, Vector3(0, -r * 0.4, -r * 0.15))
		if i % 3 == 1:
			Models.add(part, Models.prism(0.0, r * 0.45, r * 1.5, 4), fin, Vector3(0, r * 1.25, 0), Vector3(0.4, 0, 0))
	var head := Node3D.new()
	head.scale = Vector3.ONE * 1.35
	_spine[0].add_child(head)
	Models.add(head, Models.box(0.34, 0.22, 0.5), scales, Vector3(0, 0.05, -0.34))
	Models.add(head, Models.box(0.24, 0.1, 0.36), belly, Vector3(0, -0.14, -0.34), Vector3(-0.25, 0, 0))
	for side: float in [-1.0, 1.0]:
		Models.add(head, Models.prism(0.0, 0.08, 0.75, 6), horn, Vector3(0.18 * side, 0.42, 0.16), Vector3(0.95, 0, -0.35 * side))
		Models.add(head, Models.prism(0.0, 0.16, 0.6, 3), fin, Vector3(0.38 * side, 0.08, 0.1), Vector3(0.6, 0, -1.25 * side))
		Models.add(head, Models.sphere(0.055), eye, Vector3(0.15 * side, 0.13, -0.46))
	var tail := _spine[PARTS - 1]
	Models.add(tail, Models.prism(0.0, 0.34, 0.6, 3), fin, Vector3(0, 0, 0.32), Vector3(PI / 2, 0, 0))
	animate(0.0, 0.0)


## Hlava zdvižená na krku, zbytek těla se vlní za ní.
func animate(time: float, speed: float) -> void:
	for i in PARTS:
		var rise := maxf(0.0, 1.0 - i / 10.0)
		var wave := sin(time * (2.5 + 4.0 * speed) - i * 0.32) * 0.42 * minf(1.0, i / 8.0)
		_spine[i].position = Vector3(wave, 0.35 + 1.45 * rise * rise, -0.75 + i * 0.11 - 0.35 * rise)


## Vlna letící vpřed: oblouk z vody o dané poloviční šířce.
static func wave(color: Color, half: float) -> Node3D:
	var n := Node3D.new()
	var water := Models.mat(Color(color, 0.7), 0.2, 0.0, 1.2)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var foam := Models.mat(Color(0.9, 1.0, 1.0, 0.85), 0.5, 0.0, 0.8)
	foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for layer in 2:
		var back := layer * 0.5
		var points: Array = []
		var radii: Array = []
		for i in 9:
			var k := i / 4.0 - 1.0
			points.append(Vector3(k * half, 0.15 * (1.0 - k * k) - 0.2 * layer, k * k * half * 0.45 + back))
			radii.append(0.05 + 0.3 * (1.0 - k * k) * (1.0 - 0.35 * layer))
		Models.add(n, Models.tube(points, radii, 8), water if layer else foam)
	return n
