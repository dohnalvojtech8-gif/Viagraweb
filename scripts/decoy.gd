class_name Decoy
extends Spell
## Falešná stopa: ikona na minimapě soupeřů, která běží jinudy než hrdina. Sám hrdina na ní po tu dobu není.

var pos: Vector2
var direction: Vector2
var pace := 330.0
var life := 8.0
var _path := PackedVector2Array()


func _init(c: Unit, at: Vector2, dir: Vector2, speed: float, time: float, new_look: Dictionary) -> void:
	caster = c
	pos = at
	direction = dir
	pace = speed
	life = time
	look = new_look


func motion() -> Dictionary:
	return {"at": pos, "dir": direction, "pace": pace, "life": life, "decoy": true}


func tick(delta: float) -> void:
	life -= delta
	done = life <= (-0.5 if game.remote else 0.0)
	if _path.is_empty():
		_path = game.nav.path(pos, Nav.clamp_walk(pos + direction * 3000.0))
	var step := pace * delta
	while step > 0.0 and not _path.is_empty():
		var gap := pos.distance_to(_path[0])
		if gap <= step:
			pos = _path[0]
			_path.remove_at(0)
			step -= gap
		else:
			pos = pos.move_toward(_path[0], step)
			step = 0.0


func place() -> Vector2:
	return pos
