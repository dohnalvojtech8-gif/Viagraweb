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
var frozen := false             ## zastavená v čase, nehýbe se a nic nedělá
var released := false           ## už jednou zamrzla
var power := 0.0                ## kolik schopnost ubere, 0 u ostatních střel a ploch
var mult := 1.0                 ## násobek poškození (Díra ve světě)
var credit: Hero                ## komu poškození patří, když střelu někdo obrátil


## Složí střelu nebo plochu z toho, co o ní poslal hostitel. Nezraňuje, jen je vidět.
static func rebuild(c: Unit, l: Dictionary, m: Dictionary) -> Spell:
	if m.has("stop"):
		return TimeStop.new(c, m["at"], m["dir"], l["radius"], m["life"], l)
	if m.has("decoy"):
		return Decoy.new(c, m["at"], m["dir"], m["pace"], m["life"], l)
	if m.has("rift"):
		return Rift.new(c, m["at"], m["to"], m["life"], l)
	if m.has("pit"):
		return Pit.new(c, m["at"], l["radius"], m["life"], l)
	if m.has("path"):
		return Replay.new(c, m["path"], l)
	if m.has("speed"):
		return LineShot.new(c, m["at"], m["dir"], {"speed": m["speed"], "width": 0.0, "range": m["reach"]}, l, Callable())
	if m.has("bond"):
		var a: Unit = c.game.by_id.get(m["bond"][0])
		var b: Unit = c.game.by_id.get(m["bond"][1])
		return Bond.new(c, a if a else c, b if b else c, m["life"], l)
	var radius: float = l.get("radius", 100.0)
	if m.has("wall"):
		return Barrier.new(c, m["at"], m["dir"], radius, m["life"], m["wall"] > 0.0, l)
	if m.has("follow"):
		var z := Zone.new(c, m["at"], radius, l)
		z.duration = m["life"]
		z.follow = c.game.by_id.get(m["follow"])
		return z
	return Trap.new(c, m["at"], radius, m["life"], l, Callable())


func start() -> void:
	node = game.fx.spell_node(look, motion(), caster)


func motion() -> Dictionary:
	return {"at": place()}


func tick(_delta: float) -> void:
	pass


func render() -> void:
	pass


## Předá zásah i s tím, komu patří a jak je silný.
func deliver(call_: Callable, u: Unit) -> void:
	game.by_spell = self
	call_.call(u)
	game.by_spell = null


## Kde právě je, kvůli viditelnosti v mlze.
func place() -> Vector2:
	return Vector2.ZERO


## Může zasáhnout? Kouzlo zraňuje jen soupeře svého sesilatele.
func hits(u: Unit) -> bool:
	return u.team != caster.team and not u.is_structure() and game.can_harm(caster, u)


func cleanup() -> void:
	if node:
		game.fx.spell_end(node, look, place())
