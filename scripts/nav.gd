class_name Nav
## Kde se dá chodit a jak se tam dostat. Rychlou odpověď dává předem spočítaný
## obrázek terénu (assets/teren.png, vyrábí ho dev/dev_tools.gd --bake).

const TERRAIN := "res://assets/teren.png"
const RANGE := 640.0           ## obrázek ukládá vzdálenost -RANGE až +RANGE
const CELL := 75.0

var _grid := AStarGrid2D.new()
var _cells := int(Arena.SIZE / CELL)
static var _distance: PackedByteArray
static var _pixels := 0


static func _load_terrain() -> void:
	if _pixels > 0:
		return
	var image: Image = (load(TERRAIN) as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	_pixels = image.get_width()
	var raw := image.get_data()
	_distance = PackedByteArray()
	_distance.resize(_pixels * _pixels)
	for i in _distance.size():
		var k := i * 4
		_distance[i] = mini(mini(raw[k], raw[k + 1]), mini(raw[k + 2], raw[k + 3]))


func _init() -> void:
	_load_terrain()
	_grid.region = Rect2i(0, 0, _cells, _cells)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for y in _cells:
		for x in _cells:
			if rough_distance(_center(Vector2i(x, y))) > -35.0:
				_grid.set_point_solid(Vector2i(x, y))


## Přibližná vzdálenost od okraje podle obrázku.
static func rough_distance(p: Vector2) -> float:
	_load_terrain()
	var x := int((p.x + Arena.GROUND * 0.5) / Arena.GROUND * _pixels)
	var y := int((p.y + Arena.GROUND * 0.5) / Arena.GROUND * _pixels)
	if x < 0 or y < 0 or x >= _pixels or y >= _pixels:
		return RANGE
	return (_distance[y * _pixels + x] / 255.0 * 2.0 - 1.0) * RANGE


## Nejbližší místo, kde se dá stát.
static func clamp_walk(p: Vector2) -> Vector2:
	if rough_distance(p) < -45.0:
		return p
	var out := p
	for i in 4:
		var d := Arena.distance(out)
		if d <= 0.0:
			return out
		var slope := Vector2(Arena.distance(out + Vector2(4, 0)) - d, Arena.distance(out + Vector2(0, 4)) - d)
		if slope.length_squared() < 0.0001:
			slope = out
		out -= slope.normalized() * (d + 1.0)
	return out


func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL - Vector2(Arena.HALF, Arena.HALF)


func _cell(p: Vector2) -> Vector2i:
	var c := Vector2i(((p + Vector2(Arena.HALF, Arena.HALF)) / CELL).floor())
	return c.clamp(Vector2i.ZERO, Vector2i(_cells - 1, _cells - 1))


## Stavba zabere místo, její zbořením se zase uvolní.
func block(at: Vector2, radius: float, solid: bool) -> void:
	var reach := radius + 60.0
	var from := _cell(at - Vector2(reach, reach))
	var to := _cell(at + Vector2(reach, reach))
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var c := Vector2i(x, y)
			if _center(c).distance_to(at) < reach:
				_grid.set_point_solid(c, solid or rough_distance(_center(c)) > -35.0)


## Dalo by se místo obejít, kdyby se na něj nesmělo? Všechna průchozí místa kolem musí zůstat spojená, a to ne velkou oklikou.
func way_around(at: Vector2, radius: float) -> bool:
	var rim: Array[Vector2i] = []
	for i in 16:
		var c := _cell(at + Vector2.from_angle(TAU * i / 16.0) * (radius + 60.0 + CELL * 1.5))
		if not _grid.is_point_solid(c) and not c in rim:
			rim.append(c)
	if rim.size() < 2:
		return false
	block(at, radius, true)
	var ok := true
	for i in range(1, rim.size()):
		if _grid.is_point_solid(rim[i]) or _grid.is_point_solid(rim[0]):
			continue
		var way := _grid.get_id_path(rim[0], rim[i])
		if way.is_empty() or way.size() * CELL > (radius + 200.0) * 7.0:
			ok = false
			break
	block(at, radius, false)
	return ok


## Dá se jít rovně?
func is_clear(a: Vector2, b: Vector2) -> bool:
	var steps := ceili(a.distance_to(b) / 50.0)
	for i in range(1, steps):
		if _grid.is_point_solid(_cell(a.lerp(b, float(i) / steps))):
			return false
	return true


func _free_cell(p: Vector2) -> Vector2i:
	var c := _cell(p)
	if not _grid.is_point_solid(c):
		return c
	var best := c
	var best_d := INF
	for r in range(1, 6):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var q := c + Vector2i(x, y)
				if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					var d := _center(q).distance_squared_to(p)
					if d < best_d:
						best_d = d
						best = q
		if best_d < INF:
			return best
	return c


## Body cesty z a do b bez zbytečných zatáček.
func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	if is_clear(a, b):
		return PackedVector2Array([b])
	var cells := _grid.get_id_path(_free_cell(a), _free_cell(b), true)
	var out := PackedVector2Array()
	var here := a
	var i := 0
	while i < cells.size():
		# Nejdál, kam je odsud vidět.
		var far := i
		var step := 16
		while step > 0:
			if far + step < cells.size() and is_clear(here, _center(cells[far + step])):
				far += step
			else:
				step /= 2
		here = _center(cells[far])
		out.append(here)
		i = far + 1
	out.append(b)
	return out
