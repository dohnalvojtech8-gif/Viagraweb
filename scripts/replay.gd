class_name Replay
extends Spell
## Záznam: dvojník projde cestu, kterou hrdina šel, a zopakuje, co na ní udělal.

const STEP := 0.1              ## jak hustě je cesta zapsaná

var path: PackedVector2Array
var deeds: Array = []          ## [čas od začátku, co provést], jen u hostitele
var age := 0.0
var pos: Vector2
var facing := Vector2.RIGHT


func _init(c: Unit, way: PackedVector2Array, new_look: Dictionary) -> void:
	caster = c
	path = way
	pos = way[0]
	look = new_look


func motion() -> Dictionary:
	return {"at": path[0], "path": path}


func tick(delta: float) -> void:
	age += delta
	var k := minf(age / STEP, path.size() - 1.0)
	var i := mini(int(k), path.size() - 1)
	var next := path[i].lerp(path[mini(i + 1, path.size() - 1)], k - i)
	if next.distance_to(pos) > 0.5:
		facing = (next - pos).normalized()
	pos = next
	if not game.remote:
		while not deeds.is_empty() and deeds[0][0] <= age:
			(deeds.pop_front()[1] as Callable).call(pos)
	done = age >= path.size() * STEP + 0.3


func render() -> void:
	if node:
		node.position = Arena.to_world(pos)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-facing.x, -facing.y), 0.25)


func place() -> Vector2:
	return pos
