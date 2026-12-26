class_name Spell
extends RefCounted
## Střely a plochy, které žijí nezávisle na tom, kdo je seslal.
## look popisuje vzhled a motion pohyb, aby je šlo stejně ukázat i u ostatních hráčů online.

var game: Game
var id := 0
var caster: Unit
var done := false
var node: Node3D
var look := {}


func start() -> void:
	node = game.fx.spell_node(look, motion(), caster)


func motion() -> Dictionary:
	return {"at": place()}


func tick(_delta: float) -> void:
	pass


func render() -> void:
	pass


## Kde právě je, kvůli viditelnosti v mlze.
func place() -> Vector2:
	return Vector2.ZERO


## Může zasáhnout? Kouzlo zraňuje jen soupeře svého sesilatele.
func hits(u: Unit) -> bool:
	return u.team != caster.team and not u.is_structure() and game.can_harm(caster, u)


func cleanup() -> void:
	if node:
		game.fx.spell_end(node, look, place())
