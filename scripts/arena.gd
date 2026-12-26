class_name Arena
## Tvar bojiště podle schváleného nákresu (bojiste-navrh-2). Souřadnice jsou
## v herních jednotkách, počátek uprostřed, x doprava, y dolů po obrazovce.
## Modrá základna je vlevo dole, rudá vpravo nahoře, poloviny jsou zrcadlové
## podle řeky. V nákresu má mapa rozměr 1 x 1, tady SIZE x SIZE.

const SIZE := 15000.0
const HALF := 7500.0
const GROUND := 20000.0        ## plocha země i mlhy, s lesem za okrajem mapy

const LANES := ["top", "mid", "bot"]
const LANE_HALF := 520.0
const RIVER_HALF := 400.0
const PATH_HALF := 235.0
const BASE_RADIUS := 2150.0
const PIT_RADIUS := 1050.0

const CORE := Vector2(0.130, 0.870)
const SPAWN := Vector2(0.062, 0.938)
const LEKRON := Vector2(0.315, 0.315)
const VENT := Vector2(0.685, 0.685)
const WANDERERS := [Vector2(0.222, 0.222), Vector2(0.782, 0.782)]

## Věže modrého týmu: linie, pořadí od řeky, místo.
const TOWERS := [
	["top", 0, Vector2(0.1, 0.315)], ["top", 1, Vector2(0.1, 0.495)], ["top", 2, Vector2(0.1, 0.672)],
	["mid", 0, Vector2(0.424, 0.576)], ["mid", 1, Vector2(0.348, 0.652)], ["mid", 2, Vector2(0.272, 0.728)],
	["bot", 0, Vector2(0.685, 0.9)], ["bot", 1, Vector2(0.505, 0.9)], ["bot", 2, Vector2(0.328, 0.9)],
	["base", 3, Vector2(0.158, 0.792)], ["base", 3, Vector2(0.208, 0.842)],
]
## Tábory modré půlky: druh a místo.
const CAMPS := [
	["blue", Vector2(0.235, 0.455)], ["small", Vector2(0.200, 0.600)], ["small", Vector2(0.338, 0.540)],
	["red", Vector2(0.535, 0.772)], ["small", Vector2(0.392, 0.806)], ["small", Vector2(0.450, 0.668)],
]
## Cesty džunglí v modré půlce.
const PATHS := [
	[0.200, 0.600, 0.235, 0.455], [0.235, 0.455, 0.262, 0.345], [0.235, 0.455, 0.338, 0.540], [0.338, 0.540, 0.418, 0.452],
	[0.338, 0.540, 0.385, 0.605], [0.200, 0.600, 0.100, 0.545], [0.235, 0.455, 0.100, 0.385], [0.200, 0.600, 0.262, 0.655],
	[0.262, 0.655, 0.300, 0.690], [0.262, 0.655, 0.338, 0.540], [0.392, 0.806, 0.535, 0.772], [0.535, 0.772, 0.648, 0.742],
	[0.535, 0.772, 0.450, 0.668], [0.450, 0.668, 0.548, 0.590], [0.450, 0.668, 0.395, 0.615], [0.392, 0.806, 0.450, 0.900],
	[0.535, 0.772, 0.610, 0.900], [0.392, 0.806, 0.340, 0.745], [0.340, 0.745, 0.305, 0.705], [0.340, 0.745, 0.450, 0.668],
]

static var _lanes := {}
static var _lengths := {}


static func to_world(p: Vector2, height := 0.0) -> Vector3:
	return Vector3(p.x * 0.01, height, p.y * 0.01)


static func to_logic(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z) * 100.0


## Z nákresu do hry. Pro rudý tým zrcadlově.
static func at(u: Vector2, team := 0) -> Vector2:
	return (Vector2(u.x, u.y) if team == 0 else Vector2(u.y, u.x)) * SIZE - Vector2(HALF, HALF)


static func spawn_point(team: int) -> Vector2:
	return at(SPAWN, team)


static func core_point(team: int) -> Vector2:
	return at(CORE, team)


## Směr od vlastní základny k soupeřově.
static func forward(team: int) -> Vector2:
	return Vector2(1, -1).normalized() * (1.0 if team == 0 else -1.0)


# --- Linie ---

## Body linie od základny daného týmu k soupeřově.
static func lane(name_: String, team: int) -> PackedVector2Array:
	var key := name_ + str(team)
	if not _lanes.has(key):
		var u: Array[Vector2] = [CORE]
		match name_:
			"mid":
				u.append(Vector2(0.5, 0.5))
			"top":
				u.append(Vector2(0.1, 0.80))
				u.append(Vector2(0.1, 0.2))
				for i in range(1, 6):
					var a := PI + PI / 2 * i / 6.0
					u.append(Vector2(0.2, 0.2) + Vector2(cos(a), sin(a)) * 0.1)
				u.append(Vector2(0.2, 0.1))
				u.append(Vector2(0.80, 0.1))
			"bot":
				u.append(Vector2(0.20, 0.9))
				u.append(Vector2(0.8, 0.9))
				for i in range(1, 6):
					var a := PI / 2 - PI / 2 * i / 6.0
					u.append(Vector2(0.8, 0.8) + Vector2(cos(a), sin(a)) * 0.1)
				u.append(Vector2(0.9, 0.8))
				u.append(Vector2(0.9, 0.20))
		u.append(Vector2(CORE.y, CORE.x))
		var pts := PackedVector2Array()
		for p in u:
			pts.append(at(p))
		if team == 1:
			pts.reverse()
		_lanes[key] = pts
		var total := 0.0
		for i in pts.size() - 1:
			total += pts[i].distance_to(pts[i + 1])
		_lengths[name_] = total
	return _lanes[key]


static func lane_length(name_: String) -> float:
	lane(name_, 0)
	return _lengths[name_]


## Jak daleko podél linie od vlastní základny bod leží.
static func along(name_: String, team: int, p: Vector2) -> float:
	var pts := lane(name_, team)
	var best := INF
	var out := 0.0
	var walked := 0.0
	for i in pts.size() - 1:
		var c := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		var d := c.distance_squared_to(p)
		if d < best:
			best = d
			out = walked + pts[i].distance_to(c)
		walked += pts[i].distance_to(pts[i + 1])
	return out


static func lane_point(name_: String, team: int, distance: float, sideways := 0.0) -> Vector2:
	var pts := lane(name_, team)
	var left := maxf(0.0, distance)
	for i in pts.size() - 1:
		var d := pts[i].distance_to(pts[i + 1])
		if left <= d or i == pts.size() - 2:
			var dir := (pts[i + 1] - pts[i]) / d
			return pts[i] + dir * minf(left, d) + dir.orthogonal() * sideways
		left -= d
	return pts[-1]


static func lane_distance(name_: String, p: Vector2) -> float:
	var pts := lane(name_, 0)
	var best := INF
	for i in pts.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]).distance_to(p))
	return best


# --- Tvar mapy ---

static func _seg(p: Vector2, x0: float, y0: float, x1: float, y1: float) -> float:
	return Geometry2D.get_closest_point_to_segment(p, Vector2(x0, y0), Vector2(x1, y1)).distance_to(p)


## Vzdálenost od okraje, záporná uvnitř: x linie, y džungle, z řeka, w základna.
static func distances(p: Vector2) -> Vector4:
	var u := (p + Vector2(HALF, HALF)) / SIZE
	if u.x > u.y:
		u = Vector2(u.y, u.x)
	var lanes := minf(_seg(u, 0.1, 0.87, 0.1, 0.2), _seg(u, 0.13, 0.9, 0.8, 0.9))
	if u.x < 0.2 and u.y < 0.2:
		lanes = minf(lanes, absf(u.distance_to(Vector2(0.2, 0.2)) - 0.1))
	if u.x > 0.8 and u.y > 0.8:
		lanes = minf(lanes, absf(u.distance_to(Vector2(0.8, 0.8)) - 0.1))
	lanes = minf(lanes, _seg(u, 0.13, 0.87, 0.5, 0.5))
	var wood := 9.0
	for s: Array in PATHS:
		wood = minf(wood, _seg(u, s[0], s[1], s[2], s[3]))
	wood -= PATH_HALF / SIZE
	for c: Array in CAMPS:
		wood = minf(wood, u.distance_to(c[1]) - (0.036 if c[0] == "small" else 0.040))
	# Řeka začíná a končí za horní a dolní linií.
	var river := _seg(u, 0.075, 0.075, 0.925, 0.925) - RIVER_HALF / SIZE
	river = minf(river, minf(u.distance_to(LEKRON), u.distance_to(VENT)) - PIT_RADIUS / SIZE)
	return Vector4(lanes * SIZE - LANE_HALF, wood * SIZE, river * SIZE, u.distance_to(CORE) * SIZE - BASE_RADIUS)


static func distance(p: Vector2) -> float:
	var d := distances(p)
	return minf(minf(d.x, d.y), minf(d.z, d.w))
