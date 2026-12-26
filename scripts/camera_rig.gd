class_name CameraRig
extends Camera3D
## Kamera shora. Zamčená sleduje hrdinu, odemčená se posouvá myší u kraje obrazovky.

const PITCH := deg_to_rad(-55.0)
const YAW := deg_to_rad(-45.0)
const EDGE := 14.0
const PAN_SPEED := 26.0

var hero: Hero
var locked := true
var follow := false            ## držený mezerník
var edge_pan := true
var distance := 19.0
var _want := 19.0
var _focus := Vector3.ZERO
var _shake := 0.0


func _ready() -> void:
	fov = 42.0
	near = 0.5
	far = 160.0
	process_priority = 10
	rotation = Vector3(PITCH, YAW, 0)


func snap_to(p: Vector3) -> void:
	_focus = p


func zoom(step: float) -> void:
	_want = clampf(_want + step, 12.0, 22.0)


func shake(amount: float) -> void:
	_shake = minf(maxf(_shake, amount) + amount * 0.3, 0.6)


func _process(delta: float) -> void:
	distance = lerpf(distance, _want, 1.0 - exp(-12.0 * delta))
	if hero and (locked or follow):
		_focus = _focus.lerp(hero.visual_position(), 1.0 - exp(-24.0 * delta))
	elif edge_pan and get_window().has_focus():
		var m := get_viewport().get_mouse_position()
		var size := get_viewport().get_visible_rect().size
		var d := Vector2.ZERO
		if m.x <= EDGE: d.x -= 1.0
		elif m.x >= size.x - EDGE: d.x += 1.0
		if m.y <= EDGE: d.y += 1.0
		elif m.y >= size.y - EDGE: d.y -= 1.0
		var right := Vector3(cos(YAW), 0, -sin(YAW))
		var up := Vector3(-sin(YAW), 0, -cos(YAW))
		_focus += (right * d.x + up * d.y).limit_length(1.0) * PAN_SPEED * delta
		_focus.x = clampf(_focus.x, -80.0, 80.0)
		_focus.z = clampf(_focus.z, -14.0, 14.0)
	_shake *= exp(-9.0 * delta)
	var jitter := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _shake
	position = _focus + Vector3(0, 0.6, 0) + basis.z * distance + jitter


## Bod na zemi pod daným místem obrazovky, v herních jednotkách.
func ground_point(screen: Vector2) -> Vector2:
	var from := project_ray_origin(screen)
	var ray := project_ray_normal(screen)
	if ray.y > -0.01:
		return LaneMap.to_logic(_focus)
	return LaneMap.to_logic(from + ray * (-from.y / ray.y))
