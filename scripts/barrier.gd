class_name Barrier
extends Spell
## Zeď: kamenná zastaví chůzi, světelná zastaví soupeřovy střely.

const THICK := 45.0

var center: Vector2
var along: Vector2
var half := 200.0
var left := 3.0
var solid := true


func _init(c: Unit, at: Vector2, dir: Vector2, size: float, time: float, is_solid: bool, new_look: Dictionary) -> void:
	caster = c
	center = at
	along = dir
	half = size
	left = time
	solid = is_solid
	look = new_look
	look["radius"] = size


func motion() -> Dictionary:
	return {"at": center, "dir": along, "life": left, "wall": half if solid else 0.0}


func tick(delta: float) -> void:
	left -= delta
	done = left <= 0.0


func place() -> Vector2:
	return center


func push_out(p: Vector2, r: float) -> Vector2:
	var on := Geometry2D.get_closest_point_to_segment(p, center - along * half, center + along * half)
	var gap := THICK + r
	var d := p - on
	if d.length_squared() >= gap * gap:
		return p
	return on + (d.normalized() if d.length() > 0.1 else along.orthogonal()) * gap


func cut(a: Vector2, b: Vector2) -> bool:
	return Geometry2D.segment_intersects_segment(a, b, center - along * half, center + along * half) != null
