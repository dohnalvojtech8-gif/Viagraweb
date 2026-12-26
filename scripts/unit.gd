class_name Unit
extends Node3D
## Společný základ pro hrdiny, miniony a stavby.

enum Kind { HERO, MINION, TOWER, CORE, MONSTER }

var game: Game
var kind := Kind.MINION
var team := 0
var pos := Vector2.ZERO
var prev_pos := Vector2.ZERO
var facing := Vector2.RIGHT
var radius := 50.0
var height := 1.5              ## výška v metrech, kvůli ukazateli životů
var max_hp := 100.0
var hp := 100.0
var damage := 10.0
var attack_range := 100.0
var attack_period := 1.0
var attack_windup := 0.2
var projectile_speed := 0.0    ## 0 = útok zblízka
var base_speed := 0.0
var alive := true
var invulnerable := false
var untargetable := false

var attack_target: Unit
var attack_cd := 0.0
var windup_left := 0.0
var windup_target: Unit

var slow_amount := 0.0
var slow_left := 0.0
var mark_left := 0.0           ## modrá značka Dark Horna
var mark_owner: Unit

var seen := [true, true]        ## který tým jednotku právě vidí, počítá Game
var _path := PackedVector2Array()
var _path_goal := Vector2.INF
var _path_age := 0.0

var last_hero: Hero
var last_hero_time := -100.0
var hit_flash := 0.0
var hit_dir := Vector2.ZERO    ## odkud přišla poslední rána, jen pro animaci
var knock := Vector2.ZERO      ## viditelné ucuknutí v metrech, na pravidla nemá vliv
var _knock_speed := Vector2.ZERO
var _overlay: StandardMaterial3D
var _flashing := false
var model: Node3D


func setup(g: Game, t: int, at: Vector2) -> void:
	game = g
	team = t
	pos = at
	prev_pos = at
	facing = Arena.forward(t) if t < 2 else Vector2.DOWN
	position = Arena.to_world(at)


func is_structure() -> bool:
	return kind == Kind.TOWER or kind == Kind.CORE


func can_be_hit() -> bool:
	return alive and not untargetable and not invulnerable


func vision() -> float:
	match kind:
		Kind.HERO: return Balance.VISION_HERO
		Kind.MINION: return Balance.VISION_MINION
	return Balance.VISION_STRUCTURE


func speed() -> float:
	return base_speed * (1.0 - (slow_amount if slow_left > 0.0 else 0.0))


func edge_distance(other: Unit) -> float:
	return pos.distance_to(other.pos) - radius - other.radius


func in_attack_range(other: Unit) -> bool:
	return edge_distance(other) <= attack_range


func apply_slow(amount: float, time: float) -> void:
	if is_structure():
		return
	if slow_left <= 0.0 or amount >= slow_amount:
		slow_amount = amount
		slow_left = maxf(time, slow_left if amount == slow_amount else 0.0)


func tick(delta: float) -> void:
	slow_left = maxf(0.0, slow_left - delta)
	mark_left = maxf(0.0, mark_left - delta)
	attack_cd = maxf(0.0, attack_cd - delta)
	if windup_left > 0.0:
		if windup_target == null or not is_instance_valid(windup_target) or not windup_target.can_be_hit():
			cancel_windup()
		else:
			face(windup_target.pos)
			windup_left -= delta
			if windup_left <= 0.0:
				var t := windup_target
				windup_target = null
				_release_attack(t)


func cancel_windup() -> void:
	if windup_left > 0.0:
		windup_left = 0.0
		windup_target = null
		attack_cd = 0.0


## Začne útok, když je cíl v dosahu a útok je připravený.
func try_attack(target: Unit) -> void:
	if windup_left > 0.0 or attack_cd > 0.0:
		return
	windup_target = target
	windup_left = attack_windup
	attack_cd = attack_period
	face(target.pos)


func attack_damage(_target: Unit) -> float:
	return damage


func _release_attack(target: Unit) -> void:
	var amount := attack_damage(target)
	if projectile_speed <= 0.0:
		game.deal(self, target, amount)
	else:
		game.fire_homing(self, target, amount)


func face(p: Vector2) -> void:
	var d := p - pos
	if d.length_squared() > 1.0:
		facing = d.normalized()


## Krok k cíli. Stavby v cestě se obcházejí. Vrací true po dojití.
func step_towards(dest: Vector2, delta: float) -> bool:
	var to := dest - pos
	var dist := to.length()
	var step := speed() * delta
	if dist <= maxf(step, 1.0):
		pos = game.resolve_position(dest, radius)
		return true
	var heading := game.steer(self, dest)
	face(pos + heading * 100.0)
	pos = game.resolve_position(pos + heading * minf(step, dist), radius)
	return false


## Jde k cíli cestou, která obejde les i stavby. Vrací true po dojití.
func walk_to(goal: Vector2, delta: float) -> bool:
	_path_age += delta
	var moved := goal.distance_to(_path_goal)
	if _path.is_empty() or moved > 90.0 or (moved > 1.0 and _path_age > 0.3) or _path_age > 1.5:
		_path = game.nav.path(pos, goal)
		_path_goal = goal
		_path_age = 0.0
	if step_towards(_path[0], delta):
		_path.remove_at(0)
	return _path.is_empty()


func on_death(_killer: Unit) -> void:
	pass


func visual_position() -> Vector3:
	var p := prev_pos.lerp(pos, Engine.get_physics_interpolation_fraction())
	return Arena.to_world(p)


func _process(delta: float) -> void:
	if game == null or game.headless:
		return
	position = visual_position()
	# Neviděný soupeř zmizí i z bojiště. Poražené nechá dohrát efekt.
	if alive and game.player != null and team != game.player.team:
		visible = game.sees(game.player.team, self)
	if not visible:
		return
	_react(delta)
	if model:
		var yaw := atan2(-facing.x, -facing.y)
		model.rotation.y = lerp_angle(model.rotation.y, yaw, 1.0 - exp(-16.0 * delta))
	animate(delta)


## Ucuknutí po ráně. Síla je podíl ubraných životů.
func flinch(from: Unit, share: float) -> void:
	hit_flash = 1.0
	if from == null or is_structure():
		return
	hit_dir = (pos - from.pos).normalized()
	_knock_speed += hit_dir * clampf(1.2 + share * 9.0, 1.2, 4.5)


func _react(delta: float) -> void:
	var step := minf(delta, 0.033)
	_knock_speed += (-knock * 260.0 - _knock_speed * 20.0) * step
	knock += _knock_speed * step
	position += Vector3(knock.x, 0, knock.y)
	hit_flash = maxf(0.0, hit_flash - delta * 7.0)
	var on := hit_flash > 0.0 and alive
	if on != _flashing and model:
		_flashing = on
		if _overlay == null:
			_overlay = StandardMaterial3D.new()
			_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			m.material_overlay = _overlay if on else null
	if on:
		_overlay.albedo_color = Color(1.0, 0.75, 0.65, hit_flash * (0.05 if radius > 150.0 else (0.1 if is_structure() else 0.2)))


func animate(_delta: float) -> void:
	pass
