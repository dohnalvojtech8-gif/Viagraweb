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

const CORE := Vector2(0.095, 0.905)
const SPAWN := Vector2(0.032, 0.968)
const LEKRON := Vector2(0.315, 0.315)
const VENT := Vector2(0.685, 0.685)
const WANDERERS := [Vector2(0.222, 0.222), Vector2(0.778, 0.778)]

## Věže modrého týmu: linie, pořadí od řeky, místo.
const TOWERS := [
	["top", 0, Vector2(0.1, 0.205)], ["top", 1, Vector2(0.1, 0.53)], ["top", 2, Vector2(0.1, 0.745)],
	["mid", 0, Vector2(0.45, 0.55)], ["mid", 1, Vector2(0.345, 0.655)],
	["bot", 0, Vector2(0.795, 0.9)], ["bot", 1, Vector2(0.47, 0.9)], ["bot", 2, Vector2(0.255, 0.9)],
	["base", 3, Vector2(0.083, 0.862)], ["base", 3, Vector2(0.138, 0.917)],
	["base", 3, Vector2(0.132, 0.791)], ["base", 3, Vector2(0.208, 0.867)],  # ochranné věže u hlavního inhibitoru
	["mid", 2, Vector2(0.228, 0.778)],  # místo malého inhibitoru, věž
]
## Tábory modré půlky: druh a místo. Spodní trojice je přesným zrcadlem horní
## přes střední linii. Rudému týmu se barvy posílení prohodí (viz Jungle).
const CAMPS := [
	["blue", Vector2(0.235, 0.455)], ["small", Vector2(0.200, 0.600)], ["small", Vector2(0.338, 0.540)],
	["red", Vector2(0.545, 0.765)], ["small", Vector2(0.400, 0.800)], ["small", Vector2(0.460, 0.662)],
]
## Džungle je popsaná jen pro jednu čtvrtinu (vlevo od řeky a nad střední linií),
## ostatní tři jsou její zrcadla. Proto je mapa pro obě strany stejná.
const PATHS := [
	[0.200, 0.600, 0.235, 0.455], [0.235, 0.455, 0.338, 0.540], [0.200, 0.600, 0.262, 0.655], [0.262, 0.655, 0.338, 0.540],
	[0.235, 0.455, 0.100, 0.385], [0.200, 0.600, 0.100, 0.545], [0.338, 0.540, 0.385, 0.605], [0.262, 0.655, 0.300, 0.690],
	[0.235, 0.455, 0.262, 0.345],
	# nové cesty
	[0.100, 0.290, 0.262, 0.258], [0.338, 0.540, 0.318, 0.495], [0.318, 0.495, 0.350, 0.385],
	[0.200, 0.600, 0.192, 0.668], [0.192, 0.668, 0.150, 0.775],
]
const WALL_HALF := 90.0
const WALLS := [
	# vnější hradba mapy
	[0.052, 0.160, 0.052, 0.400], [0.052, 0.430, 0.052, 0.740],
	# podél boční linie, mezery jsou vstupy
	[0.147, 0.325, 0.147, 0.382], [0.147, 0.436, 0.147, 0.544], [0.147, 0.598, 0.147, 0.700],
	# podél střední linie
	[0.305, 0.632, 0.343, 0.594], [0.234, 0.703, 0.258, 0.679], [0.188, 0.749, 0.216, 0.721],
	# břeh řeky
	[0.135, 0.190, 0.188, 0.243], [0.376, 0.431, 0.402, 0.457],
	# uvnitř džungle
	[0.186, 0.456, 0.186, 0.506], [0.243, 0.574, 0.248, 0.613],
	[0.159, 0.635, 0.159, 0.695], [0.258, 0.570, 0.284, 0.580], [0.158, 0.340, 0.212, 0.346],
	[0.255, 0.524, 0.292, 0.534],
	# u střední linie a v řece u keřů
	[0.372, 0.563, 0.437, 0.498], [0.430, 0.453, 0.457, 0.480],
	# oblé zdi kolem buffu
	[0.2658, 0.4156, 0.2744, 0.4242],
	[0.2744, 0.4242, 0.2807, 0.4347],
	[0.2807, 0.4347, 0.2842, 0.4463],
	[0.2842, 0.4463, 0.2849, 0.4585],
	[0.2849, 0.4585, 0.2826, 0.4705],
	[0.1990, 0.4203, 0.2070, 0.4135],
	[0.2070, 0.4135, 0.2163, 0.4086],
	[0.2163, 0.4086, 0.2263, 0.4058],
]
## Keře: dá se jimi projít. Úsek a poloměr. První je u střední linie, druhý v řece.
const BRUSH := [
	[0.368, 0.540, 0.425, 0.474, 430.0],
	[0.440, 0.440, 0.470, 0.470, 390.0],
]

static var _lanes := {}
static var _wall_cells := {}      ## zdi rozdělené do čtverců, ať se výhled počítá rychle
static var _brush_list: Array = []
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
	lanes = minf(lanes, _seg(u, CORE.x, CORE.y, 0.5, 0.5))
	# Zrcadlo do popsané čtvrtiny.
	var q := Vector2(1.0 - u.y, 1.0 - u.x) if u.x + u.y > 1.0 else u
	var wood := 9.0
	for s: Array in PATHS:
		wood = minf(wood, _seg(q, s[0], s[1], s[2], s[3]))
	wood -= PATH_HALF / SIZE
	for i in 3:
		wood = minf(wood, q.distance_to(CAMPS[i][1]) - (0.036 if CAMPS[i][0] == "small" else 0.040))
	for b: Array in BRUSH:
		wood = minf(wood, _seg(q, b[0], b[1], b[2], b[3]) - b[4] / SIZE)
	for w: Array in WALLS:
		wood = maxf(wood, WALL_HALF / SIZE - _seg(q, w[0], w[1], w[2], w[3]))
	# Řeka začíná a končí za horní a dolní linií.
	var river := _seg(u, 0.075, 0.075, 0.925, 0.925) - RIVER_HALF / SIZE
	river = minf(river, minf(u.distance_to(LEKRON), u.distance_to(VENT)) - PIT_RADIUS / SIZE)
	var block := -9.0
	for w: Array in WALLS:
		block = maxf(block, WALL_HALF / SIZE - _seg(q, w[0], w[1], w[2], w[3]))
	lanes = maxf(lanes, LANE_HALF / SIZE + block)
	river = maxf(river, block)
	return Vector4(lanes * SIZE - LANE_HALF, wood * SIZE, river * SIZE, u.distance_to(CORE) * SIZE - BASE_RADIUS)


static func distance(p: Vector2) -> float:
	var d := distances(p)
	return minf(minf(d.x, d.y), minf(d.z, d.w))


## Úsek ze čtvrtiny se všemi třemi zrcadly, ve světových souřadnicích.
static func mirrored(s: Array) -> Array:
	var out := []
	var a := Vector2(s[0], s[1])
	var b := Vector2(s[2], s[3])
	for k in 4:
		var m := func(p: Vector2) -> Vector2:
			var r := Vector2(p.y, p.x) if k & 1 else p
			if k & 2:
				r = Vector2(1.0 - r.y, 1.0 - r.x)
			return r * SIZE - Vector2(HALF, HALF)
		out.append([m.call(a), m.call(b)])
	return out


static func wall_distance(p: Vector2) -> float:
	var best := INF
	for w: Array in WALLS:
		for s: Array in mirrored(w):
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p))
	return best


# --- Výhled přes zdi a z keřů ---

const SIGHT_CELL := 1500.0


## Stojí mezi body zeď?
static func sight_blocked(a: Vector2, b: Vector2) -> bool:
	if _wall_cells.is_empty():
		for w: Array in WALLS:
			for seg: Array in mirrored(w):
				var box := Rect2(seg[0], Vector2.ZERO).expand(seg[1])
				var lo := Vector2i((box.position / SIGHT_CELL).floor())
				var hi := Vector2i((box.end / SIGHT_CELL).floor())
				for y in range(lo.y, hi.y + 1):
					for x in range(lo.x, hi.x + 1):
						if not _wall_cells.has(Vector2i(x, y)):
							_wall_cells[Vector2i(x, y)] = []
						_wall_cells[Vector2i(x, y)].append(seg)
	var from := Vector2i((a.min(b) / SIGHT_CELL).floor())
	var to := Vector2i((a.max(b) / SIGHT_CELL).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			for seg: Array in _wall_cells.get(Vector2i(x, y), []):
				if Geometry2D.segment_intersects_segment(a, b, seg[0], seg[1]) != null:
					return true
	return false


## Číslo keře, ve kterém bod leží, nebo -1.
static func brush_at(p: Vector2) -> int:
	if _brush_list.is_empty():
		for b: Array in BRUSH:
			for seg: Array in mirrored(b):
				_brush_list.append([seg[0], seg[1], b[4]])
	for i in _brush_list.size():
		var e: Array = _brush_list[i]
		if Geometry2D.get_closest_point_to_segment(p, e[0], e[1]).distance_to(p) <= e[2]:
			return i
	return -1
