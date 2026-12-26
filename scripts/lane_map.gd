class_name LaneMap
## Tvar střední linie. Logika počítá v rovině (s, l): s běží podél linie od modré
## základny (záporné) k rudé (kladné), l je vzdálenost od osy linie.

const HALF_WIDTH := 600.0
const RIVER_HALF := 340.0
const RIVER_REACH := 1050.0
const BASE_CENTER := 6850.0
const BASE_RADIUS := 1350.0
const SPAWN_S := 7650.0
const LANE_END := 6900.0


static func to_world(p: Vector2, height := 0.0) -> Vector3:
	return Vector3(p.x * 0.01, height, p.y * 0.01)


static func to_logic(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z) * 100.0


## +1 pro modrý tým (jde ke kladnému s), -1 pro rudý.
static func dir(team: int) -> float:
	return 1.0 if team == 0 else -1.0


static func spawn_point(team: int) -> Vector2:
	return Vector2(-dir(team) * SPAWN_S, 0.0)


static func _candidates(p: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	out.append(Vector2(clampf(p.x, -LANE_END, LANE_END), clampf(p.y, -HALF_WIDTH, HALF_WIDTH)))
	out.append(Vector2(clampf(p.x, -RIVER_HALF, RIVER_HALF), clampf(p.y, -RIVER_REACH, RIVER_REACH)))
	for side: float in [-1.0, 1.0]:
		var c := Vector2(side * BASE_CENTER, 0.0)
		out.append(c + (p - c).limit_length(BASE_RADIUS))
	return out


## Nejbližší místo, kde se dá stát.
static func clamp_walk(p: Vector2) -> Vector2:
	var best := p
	var best_d := INF
	for c in _candidates(p):
		var d := c.distance_squared_to(p)
		if d < 0.0001:
			return p
		if d < best_d:
			best_d = d
			best = c
	return best


static func walk_distance(p: Vector2) -> float:
	return clamp_walk(p).distance_to(p)
