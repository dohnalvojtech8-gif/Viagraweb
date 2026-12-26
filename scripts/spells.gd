class_name Spell
extends RefCounted
## Střely a plochy, které žijí nezávisle na tom, kdo je seslal.

var game: Game
var caster: Unit
var done := false
var node: Node3D


func start() -> void:
	pass


func tick(_delta: float) -> void:
	pass


func render() -> void:
	pass


## Kde právě je, kvůli viditelnosti v mlze.
func place() -> Vector2:
	return Vector2.ZERO


func cleanup() -> void:
	if node:
		node.queue_free()
