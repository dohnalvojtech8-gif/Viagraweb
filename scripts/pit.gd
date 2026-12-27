class_name Pit
extends Spell
## Jáma: projít nejde, přeskočit a přestřelit ano. Dokud se zem propadá, je ještě otevřená.

var center: Vector2
var radius := 280.0
var life := 60.0
var opening := 0.75            ## za jak dlouho začne zastavovat chůzi
var _open := false


func _init(c: Unit, at: Vector2, size: float, time: float, new_look: Dictionary) -> void:
	caster = c
	center = at
	radius = size
	life = time
	look = new_look
	look["radius"] = size


func motion() -> Dictionary:
	return {"at": center, "life": life, "pit": true}


func tick(delta: float) -> void:
	life -= delta
	opening -= delta
	done = life <= (-0.5 if game.remote else 0.0)
	if game.remote:
		return
	if opening <= 0.0 and not _open and not done:
		_open = true
		game.open_pit(self)
		for u in game.units:
			if u.alive and u.movable() and u.pos.distance_to(center) < radius + u.radius:
				u.start_dash(push_out(u.pos, u.radius + 5.0), 0.25)


func push_out(p: Vector2, r: float) -> Vector2:
	var d := p - center
	var gap := radius + r
	if d.length_squared() >= gap * gap:
		return p
	return center + (d.normalized() if d.length() > 0.1 else Vector2.UP) * gap


func place() -> Vector2:
	return center
