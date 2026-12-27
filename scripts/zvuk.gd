class_name Zvuk
extends Node3D
## Zvuky efektů. Pouští je sama scéna ve stejném snímku, ve kterém ukáže efekt, takže nic nepřijde pozdě.
## Soubory assets/zvuky/<hrdina>/<jméno>.wav dělá dev/zvuky. Když soubor chybí, je ticho.

const VOICES := 28                       ## kolik zvuků může znít najednou
const FAR := 34.0                        ## za kolik metrů od středu obrazovky zvuk zmizí
## Druh kouzla a jeho zvuk při vyčarování.
const SPELLS := {"vine": ["rosnar/q_hod", -3.0], "thorns": ["rosnar/w_ostny", -1.0], "root_bond": ["rosnar/e_spojeni", -3.0], "flower": ["rosnar/r_zahrada", -1.0]}
## Obyčejný úder a zásah do těla podle hrdiny: předpona a počet podob.
const HITS := {"rosnar": ["rosnar/rana", 3]}
const BODIES := {"rosnar": ["rosnar/zasah", 2]}
const STEPS := {"rosnar": ["rosnar/krok", 4]}

static var log_to: Array = []            ## dev/ukazka.gd si sem zapisuje, co a kdy zaznělo
static var logging := false
static var _files := {}

var _pool: Array[AudioStreamPlayer3D] = []
var _next := 0
var _last := {}


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 14.0
		p.max_distance = 60.0
		p.attenuation_filter_cutoff_hz = 20500.0       # vzdálenost jen ztiší, nezahuhlá
		p.panning_strength = 0.6
		add_child(p)
		_pool.append(p)


static func _file(name: String) -> AudioStream:
	if not _files.has(name):
		var path := "res://assets/zvuky/%s.wav" % name
		_files[name] = load(path) if ResourceLoader.exists(path) else null
	return _files[name]


func play(name: String, at: Vector3, db := 0.0) -> void:
	var s := _file(name)
	if s == null:
		return
	# Stejný zvuk dvakrát v jednom okamžiku by jen přeřval sám sebe.
	var now := Engine.get_process_frames()
	if now - int(_last.get(name, -99)) < 2:
		return
	_last[name] = now
	if logging:
		log_to.append([name, db])
		return
	var focus := _focus()
	if at.distance_to(focus) > FAR:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = s
	p.position = at
	p.volume_db = db
	p.play()


func one_of(set_: Array, at: Vector3, db := 0.0) -> void:
	var k := randi_range(1, set_[1])
	if k == int(_last.get(set_[0], 0)):                # ne dvakrát po sobě stejně
		k = k % int(set_[1]) + 1
	_last[set_[0]] = k
	play("%s%d" % [set_[0], k], at, db)


## Místo na zemi uprostřed obrazovky, odtud hráč poslouchá.
func _focus() -> Vector3:
	var c := get_viewport().get_camera_3d()
	if c == null:
		return Vector3.ZERO
	var ahead := -c.global_basis.z
	return c.global_position + ahead * (c.global_position.y / maxf(0.15, -ahead.y) if ahead.y < -0.15 else 6.0)


func _process(_delta: float) -> void:
	var ear := get_node_or_null("Ucho") as AudioListener3D
	if ear == null:
		ear = AudioListener3D.new()
		ear.name = "Ucho"
		add_child(ear)
		ear.make_current()
	var c := get_viewport().get_camera_3d()
	if c:
		ear.global_transform = Transform3D(c.global_basis, _focus() + Vector3(0, 6, 0))
