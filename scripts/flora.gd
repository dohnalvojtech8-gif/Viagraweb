class_name Flora
## Stromy, keře, tráva, kameny a ruiny. Každý tvar je jedna síť, kreslí se hromadně.
## Barva vrcholu nese stín uvnitř koruny, UV.x = list (1) nebo dřevo (0), UV.y = pohyb ve větru.


static func _leaf(st: SurfaceTool, at: Vector3, dir: Vector3, up: Vector3, size: float, normal: Vector3, shade: float, sway: float) -> void:
	var side := dir.cross(up).normalized() * size * 0.42
	var pts := [at - dir * size * 0.5, at + side + up * size * 0.08, at + dir * size * 0.62, at - side + up * size * 0.08]
	var k := [0.7, 1.0, 1.25, 1.0]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_uv(Vector2(1, sway))
		st.set_color(Color.WHITE * shade * k[i])
		st.add_vertex(pts[i])


static func _wood(st: SurfaceTool, points: Array, radii: Array, color: Color, sides := 7) -> void:
	var rings := []
	for i in points.size():
		var t: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var a := t.cross(Vector3(0.3, 0.1, 1)).normalized()
		var b := a.cross(t)
		var ring := []
		for j in sides:
			var q := TAU * j / sides
			var n := a * cos(q) + b * sin(q)
			ring.append([points[i] + n * radii[i] * (1.0 + 0.18 * sin(j * 2.3 + i)), n])
		rings.append(ring)
	for i in points.size() - 1:
		for j in sides:
			var k := (j + 1) % sides
			for v: Array in [rings[i][j], rings[i + 1][j], rings[i][k], rings[i][k], rings[i + 1][j], rings[i + 1][k]]:
				st.set_normal(v[1])
				st.set_uv(Vector2.ZERO)
				st.set_color(color * (0.65 + 0.35 * absf(sin(j * 1.9 + i * 0.7))))
				st.add_vertex(v[0])


## Listnatý strom: křivý kmen, větve a koruna z trsů listí.
static func oak(rng: RandomNumberGenerator, wide := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color(0.16, 0.115, 0.085)
	var bend := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	var top := Vector3(bend.x, 1.9, bend.z)
	_wood(st, [Vector3(0, -0.1, 0), Vector3(0, 0.25, 0), bend * 0.4 + Vector3(0, 0.9, 0), top], [0.42, 0.24, 0.18, 0.12], bark, 8)
	for i in 5:
		var q := TAU * i / 5.0 + rng.randf()
		_wood(st, [Vector3(sin(q) * 0.62, -0.05, cos(q) * 0.62), Vector3(sin(q) * 0.28, 0.12, cos(q) * 0.28), Vector3(0, 0.4, 0)], [0.03, 0.1, 0.13], bark, 5)
	var blobs := []
	for i in 6:
		var q := TAU * i / 6.0 + rng.randf_range(-0.3, 0.3)
		var c := top + Vector3(sin(q) * rng.randf_range(0.7, 1.05) * wide, rng.randf_range(-0.15, 0.55), cos(q) * rng.randf_range(0.7, 1.05) * wide)
		blobs.append([c, rng.randf_range(0.55, 0.8)])
		_wood(st, [top - Vector3(0, 0.6, 0), top.lerp(c, 0.5), c], [0.09, 0.06, 0.02], bark, 5)
	blobs.append([top + Vector3(0, 0.95, 0), 0.85])
	blobs.append([top + Vector3(rng.randf_range(-0.3, 0.3), 1.45, rng.randf_range(-0.3, 0.3)), 0.6])
	_crown(st, rng, blobs, 150, 0.235, top + Vector3(0, 0.3, 0))
	return st.commit()


static func _crown(st: SurfaceTool, rng: RandomNumberGenerator, blobs: Array, leaves: int, size: float, heart: Vector3) -> void:
	for b: Array in blobs:
		for i in leaves:
			var n := Vector3(rng.randfn(), absf(rng.randfn()) * 1.1 - 0.35, rng.randfn()).normalized()
			var r: float = b[1] * rng.randf_range(0.72, 1.06)
			var at: Vector3 = b[0] + n * r * Vector3(1, 0.82, 1)
			var dir := (n * 0.55 + Vector3(rng.randfn(), rng.randfn() - 0.45, rng.randfn()) * 0.5).normalized()
			var up := dir.cross(n.cross(dir)).normalized()
			var out := (at - heart).normalized()
			# uvnitř koruny a zespodu je tma, nahoře světlo
			var shade := clampf(0.32 + 0.5 * (n.y * 0.6 + 0.4) + 0.32 * out.y, 0.16, 1.15) * rng.randf_range(0.8, 1.2)
			_leaf(st, at, dir, up, size * rng.randf_range(0.75, 1.3), (n * 0.7 + out * 0.6).normalized(), shade, 0.7)


## Jehličnan: patra větví skloněných k zemi.
static func pine(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wood(st, [Vector3(0, -0.1, 0), Vector3(0, 0.3, 0), Vector3(0.03, 4.2, 0)], [0.3, 0.17, 0.02], Color(0.13, 0.09, 0.075), 7)
	for tier in 11:
		var t := tier / 10.0
		var y := lerpf(0.75, 4.15, t)
		var reach := lerpf(1.3, 0.22, pow(t, 0.85))
		var count := int(lerpf(24, 8, t))
		for i in count:
			var q := TAU * (i + rng.randf_range(-0.3, 0.3)) / count + tier
			var o := Vector3(sin(q), 0, cos(q))
			for s in 3:
				var f := (s + 0.7) / 3.0
				var at := Vector3(0, y - f * f * reach * 0.42, 0) + o * reach * f
				var dir := (o - Vector3(0, 0.55 + f * 0.3, 0) + Vector3(rng.randfn(), 0, rng.randfn()) * 0.18).normalized()
				_leaf(st, at, dir, Vector3.UP, 0.26 + reach * 0.2, (o * 0.6 + Vector3.UP * 0.7).normalized(), (0.28 + 0.75 * f) * lerpf(0.75, 1.15, t) * rng.randf_range(0.8, 1.2), 0.35 * f)
	return st.commit()


static func bush(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs := []
	for i in 4:
		blobs.append([Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.25, 0.5), rng.randf_range(-0.5, 0.5)), rng.randf_range(0.38, 0.56)])
	_crown(st, rng, blobs, 95, 0.19, Vector3(0, 0.1, 0))
	return st.commit()


## Trs trávy nebo kapradí.
static func tuft(rng: RandomNumberGenerator, blades: int, height: float, wide: float, bend: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var q := rng.randf() * TAU
		var root := Vector3(rng.randfn(), 0, rng.randfn()) * 0.13
		var o := Vector3(sin(q), 0, cos(q))
		var h := height * rng.randf_range(0.6, 1.2)
		var side := Vector3(cos(q), 0, -sin(q)) * wide
		var mid := root + o * bend * 0.35 * h + Vector3(0, h * 0.6, 0)
		var tip := root + o * bend * h + Vector3(0, h, 0)
		var tone := rng.randf_range(0.8, 1.2)
		for v: Array in [[root - side, 0.35, 0.0], [mid - side * 0.8, 0.85, 0.4], [root + side, 0.35, 0.0], [root + side, 0.35, 0.0], [mid - side * 0.8, 0.85, 0.4], [mid + side * 0.8, 0.85, 0.4], [mid - side * 0.8, 0.85, 0.4], [tip, 1.35, 1.0], [mid + side * 0.8, 0.85, 0.4]]:
			st.set_normal((Vector3.UP + o * 0.3).normalized())
			st.set_uv(Vector2(1, v[2]))
			st.set_color(Color.WHITE * v[1] * tone)
			st.add_vertex(v[0])
	return st.commit()


## Balvan: zploštělá koule s ostrými lomy.
static func rock(rng: RandomNumberGenerator, flat := 0.7) -> ArrayMesh:
	var planes := []
	for i in 13:
		planes.append([Vector3(rng.randfn(), rng.randfn() * 0.8, rng.randfn()).normalized(), rng.randf_range(0.62, 0.95)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 9
	var cols := 14
	var pts := []
	for i in rows + 1:
		for j in cols:
			var a := PI * i / rows
			var b := TAU * j / cols
			var d := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
			var r := 1.0
			for p: Array in planes:
				var k: float = d.dot(p[0])
				if k > 0.01:
					r = minf(r, p[1] / k)
			pts.append(d * r * Vector3(1, flat, 1))
	for i in rows:
		for j in cols:
			var a := i * cols + j
			var b := i * cols + (j + 1) % cols
			for t: Array in [[a, a + cols, b], [b, a + cols, b + cols]]:
				var n: Vector3 = (pts[t[2]] - pts[t[0]]).cross(pts[t[1]] - pts[t[0]]).normalized()
				if n.dot(pts[t[0]]) < 0.0:
					n = -n
				var moss := smoothstep(0.55, 0.95, n.y + rng.randf_range(-0.12, 0.12))
				for v: int in t:
					st.set_normal(n)
					st.set_uv(Vector2.ZERO)
					var shade := 0.55 + 0.5 * clampf(pts[v].y / flat * 0.5 + 0.5, 0.0, 1.0)
					st.set_color(Color(0.15, 0.15, 0.17).lerp(Color(0.07, 0.11, 0.035), moss * 0.7) * shade)
					st.add_vertex(pts[v])
	return st.commit()


## Rozbitý sloup nebo kus zdi po dávné stavbě.
static func ruin(rng: RandomNumberGenerator, kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == 0:
		var h := rng.randf_range(1.2, 2.4)
		_pillar(st, rng, Transform3D(), h)
	elif kind == 1:
		_pillar(st, rng, Transform3D(Basis.from_euler(Vector3(PI / 2, rng.randf() * TAU, 0)), Vector3(0, 0.3, 0)), 1.9)
	else:
		for row in 3:
			for i in 4 - row:
				var size := Vector3(0.62, 0.34, 0.5) * rng.randf_range(0.88, 1.0)
				_stone_block(st, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.09, 0.09)), Vector3(i * 0.66 + row * 0.33 * (i % 2) - 1.0, 0.17 + row * 0.35, rng.randf_range(-0.04, 0.04))), size, rng.randf_range(0.8, 1.1))
	return st.commit()


static func _pillar(st: SurfaceTool, rng: RandomNumberGenerator, at: Transform3D, h: float) -> void:
	var sides := 14
	var rows := 6
	var c := Color(0.19, 0.185, 0.2)
	for i in rows:
		for j in sides:
			var q0 := TAU * j / sides
			var q1 := TAU * (j + 1) / sides
			var y0 := h * i / rows
			var y1 := h * (i + 1) / rows
			var jag := func(q: float) -> float: return 0.3 * sin(q * 2.0 + h * 9.0) + 0.14 * sin(q * 5.0) if i == rows - 1 else 0.0
			var r := 0.3 if j % 2 else 0.33
			var r2 := 0.33 if j % 2 else 0.3
			if i == 0:
				r += 0.09
				r2 += 0.09
			var p := [Vector3(sin(q0) * r, y0, cos(q0) * r), Vector3(sin(q1) * r2, y0, cos(q1) * r2), Vector3(sin(q1) * r2, y1 + jag.call(q1), cos(q1) * r2), Vector3(sin(q0) * r, y1 + jag.call(q0), cos(q0) * r)]
			var n := Vector3(sin((q0 + q1) / 2), 0, cos((q0 + q1) / 2))
			for v: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(at.basis * n)
				st.set_uv(Vector2.ZERO)
				st.set_color(c * (0.55 + 0.5 * p[v].y / h) * (0.86 if j % 2 else 1.05))
				st.add_vertex(at * p[v])
			if i == rows - 1:
				for v: Vector3 in [p[3], Vector3(0, h * 0.97, 0), p[2]]:
					st.set_normal(at.basis * Vector3.UP)
					st.set_uv(Vector2.ZERO)
					st.set_color(c * 1.1)
					st.add_vertex(at * v)
	_stone_block(st, at * Transform3D(Basis(), Vector3(0, 0.09, 0)), Vector3(0.95, 0.2, 0.95), 0.9)


## Kamenný kvádr se zkosenými hranami.
static func _stone_block(st: SurfaceTool, at: Transform3D, size: Vector3, tone: float, color := Color(0.19, 0.185, 0.2)) -> void:
	var h := size * 0.5
	var bev := minf(minf(h.x, h.y), h.z) * 0.22
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = 1.0
			var hu: float = h[(axis + 1) % 3]
			var hv: float = h[(axis + 2) % 3]
			var c: Vector3 = n * h[axis]
			var inner := [c - u * (hu - bev) - v * (hv - bev), c + u * (hu - bev) - v * (hv - bev), c + u * (hu - bev) + v * (hv - bev), c - u * (hu - bev) + v * (hv - bev)]
			var back := n * bev
			var outer := [c - back - u * hu - v * hv, c - back + u * hu - v * hv, c - back + u * hu + v * hv, c - back - u * hu + v * hv]
			var side := [-v, u, v, -u]
			_quad(st, at, inner, n, s, color * tone)
			for e in 4:
				var f := (e + 1) % 4
				_quad(st, at, [outer[e], outer[f], inner[f], inner[e]], (n + side[e]).normalized(), s, color * tone * 1.12)


static func _quad(st: SurfaceTool, at: Transform3D, p: Array, n: Vector3, s: float, c: Color) -> void:
	for i: int in ([0, 2, 1, 0, 3, 2] if s > 0.0 else [0, 1, 2, 0, 2, 3]):
		st.set_normal((at.basis * n).normalized())
		st.set_uv(Vector2.ZERO)
		st.set_color(c * (0.8 + 0.25 * clampf(n.y + 0.5, 0.0, 1.0)))
		st.add_vertex(at * p[i])


## Věž: kruhová zeď z kvádrů, opěrné pilíře, cimbuří a zlaté obruče. Druhá plocha jsou svítící okna a runy.
static func tower(team: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.125, 0.135, 0.165) if team == 0 else Color(0.17, 0.115, 0.105)
	var gold := Color(0.42, 0.24, 0.06)
	for ring: Array in [[1.62, 0.17, 0.34, 18], [1.4, 0.5, 0.32, 16], [1.17, 0.83, 0.34, 14]]:
		_ring(st, rng, ring[0], ring[1], Vector3(TAU * ring[0] / ring[3] * 0.97, ring[2], 0.6), ring[3], stone, 0.0)
	for row in 8:
		var r := 0.98 - row * 0.034
		_ring(st, rng, r, 1.13 + row * 0.31, Vector3(TAU * r / 12.0 * 0.98, 0.3, 0.4), 12, stone, 0.5 * (row % 2))
	for i in 4:
		var q := TAU * (i + 0.5) / 4.0
		var turn := Basis(Vector3.UP, q)
		for k in 4:
			_stone_block(st, Transform3D(turn * Basis(Vector3.RIGHT, -0.12), turn * Vector3(0, 0.75 + k * 0.62, 1.32 - k * 0.13)), Vector3(0.44 - k * 0.05, 0.64, 0.5 - k * 0.05), rng.randf_range(0.85, 1.05), stone)
		_stone_block(st, Transform3D(turn * Basis(Vector3.RIGHT, 0.35), turn * Vector3(0, 4.45, 1.02)), Vector3(0.3, 0.95, 0.24), 1.0, stone)
		_stone_block(st, Transform3D(turn * Basis(Vector3.RIGHT, -0.25), turn * Vector3(0, 5.05, 1.07)), Vector3(0.18, 0.6, 0.15), 1.05, stone)
	_ring(st, rng, 1.0, 3.72, Vector3(0.5, 0.18, 0.62), 14, gold, 0.0)
	_ring(st, rng, 1.08, 3.96, Vector3(0.5, 0.3, 0.5), 14, stone, 0.5)
	for i in 8:
		var q := TAU * i / 8.0
		_stone_block(st, Transform3D(Basis(Vector3.UP, q), Vector3(sin(q) * 1.17, 4.27, cos(q) * 1.17)), Vector3(0.42, 0.36, 0.26), rng.randf_range(0.9, 1.1), stone)
	_ring(st, rng, 0.55, 3.98, Vector3(0.62, 0.2, 0.75), 8, stone, 0.25)
	_ring(st, rng, 1.22, 1.08, Vector3(0.56, 0.1, 0.42), 14, gold, 0.0)
	return st.commit()


static func _ring(st: SurfaceTool, rng: RandomNumberGenerator, r: float, y: float, size: Vector3, count: int, color: Color, turn: float) -> void:
	for i in count:
		var q := TAU * (i + turn) / count
		_stone_block(st, Transform3D(Basis(Vector3.UP, q), Vector3(sin(q) * r, y, cos(q) * r)), size * Vector3(1, 1, rng.randf_range(0.88, 1.08)), rng.randf_range(0.78, 1.12), color)


const WALL := [Color(0.125, 0.135, 0.165), Color(0.17, 0.115, 0.105)]
const BRASS := Color(0.42, 0.24, 0.06)


## Kus hradby 2,3 m široký: řady kvádrů, ochoz a cimbuří.
static func wall(team: int, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone: Color = WALL[team]
	_stone_block(st, Transform3D(Basis(), Vector3(0, 0.12, 0)), Vector3(2.45, 0.28, 1.15), 0.8, stone)
	for row in 5:
		var x := -1.2 + 0.3 * (row % 2)
		while x < 1.1:
			var w := rng.randf_range(0.5, 0.74)
			if x + w > 0.95:
				w = 1.2 - x
			_stone_block(st, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.02, 0.02)), Vector3(x + w * 0.5, 0.43 + row * 0.35, 0)), Vector3(w * 0.98, 0.34, 0.85 - row * 0.03 + rng.randf_range(-0.05, 0.05)), rng.randf_range(0.75, 1.12), stone)
			x += w
	_stone_block(st, Transform3D(Basis(), Vector3(0, 2.1, 0)), Vector3(2.42, 0.14, 1.05), 1.1, stone)
	for i in 3:
		_stone_block(st, Transform3D(Basis(), Vector3(-0.78 + i * 0.78, 2.38, 0.36)), Vector3(0.46, 0.44, 0.28), rng.randf_range(0.9, 1.15), stone)
		_stone_block(st, Transform3D(Basis(), Vector3(-0.78 + i * 0.78, 2.38, -0.36)), Vector3(0.46, 0.44, 0.28), rng.randf_range(0.9, 1.15), stone)
	return st.commit()


## Strážní věžička v hradbě, vyšší u bran.
static func turret(team: int, rows: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rows
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone: Color = WALL[team]
	_ring(st, rng, 0.98, 0.2, Vector3(0.62, 0.42, 0.6), 10, stone, 0.0)
	for row in rows:
		_ring(st, rng, 0.74 - row * 0.012, 0.57 + row * 0.34, Vector3(0.5, 0.33, 0.42), 9, stone, 0.5 * (row % 2))
	var top := 0.57 + rows * 0.34
	_ring(st, rng, 0.84, top, Vector3(0.56, 0.14, 0.56), 9, BRASS, 0.0)
	_ring(st, rng, 0.9, top + 0.2, Vector3(0.64, 0.26, 0.46), 9, stone, 0.5)
	for i in 6:
		var q := TAU * i / 6.0
		_stone_block(st, Transform3D(Basis(Vector3.UP, q), Vector3(sin(q) * 0.95, top + 0.5, cos(q) * 0.95)), Vector3(0.38, 0.38, 0.24), rng.randf_range(0.9, 1.1), stone)
	_ring(st, rng, 0.42, top + 0.2, Vector3(0.5, 0.14, 0.6), 6, stone, 0.25)
	return st.commit()


## Praporec na žerdi: látka se hýbe ve větru a barví se jako listí.
static func banner() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wood(st, [Vector3(0, 0, 0), Vector3(0, 2.9, 0)], [0.05, 0.035], Color(0.07, 0.045, 0.03), 6)
	_wood(st, [Vector3(-0.42, 2.75, 0), Vector3(0.42, 2.75, 0)], [0.03, 0.03], Color(0.3, 0.18, 0.05), 6)
	for row in 6:
		for col in 4:
			var p := []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := (col + c.x) / 4.0
				var v := (row + c.y) / 6.0
				p.append(Vector3(-0.38 + u * 0.76, 2.72 - v * 1.7 - (0.0 if v < 0.99 else 0.3 * (1.0 - absf(u * 2.0 - 1.0)) - 0.1), 0.05 * sin(u * 5.0 + v * 3.0) + 0.04))
			for i: int in [0, 1, 2, 0, 2, 3]:
				var v := (row + (1 if i >= 2 else 0)) / 6.0
				st.set_normal(Vector3(0.25 * cos(p[i].x * 9.0), 0.15, 1).normalized())
				st.set_uv(Vector2(1.0, v * 1.6))
				var mark := row in [2, 3] and col in [1, 2]
				st.set_color(Color(0.95, 0.8, 0.5) if mark else Color.WHITE * (0.95 if col in [1, 2] else 0.7))
				st.add_vertex(p[i])
	return st.commit()


## Podstavec jádra: tři stupně, zlaté obruče a šest zahnutých drápů.
static func core(team: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone: Color = WALL[team]
	for ring: Array in [[2.75, 0.17, 0.34, 26], [2.25, 0.17, 0.4, 22], [2.35, 0.48, 0.32, 22], [1.85, 0.48, 0.36, 18], [1.8, 0.78, 0.34, 16], [1.3, 0.78, 0.36, 12], [0.8, 0.8, 0.34, 8], [1.15, 1.08, 0.3, 11], [0.65, 1.1, 0.3, 7]]:
		_ring(st, rng, ring[0], ring[1], Vector3(TAU * ring[0] / ring[3] * 0.97, ring[2], 0.62), ring[3], stone, 0.5 * (int(ring[3]) % 4 / 2.0))
	_ring(st, rng, 2.12, 0.66, Vector3(0.6, 0.1, 0.3), 20, BRASS, 0.0)
	_ring(st, rng, 1.35, 1.2, Vector3(0.6, 0.1, 0.3), 13, BRASS, 0.0)
	for i in 6:
		var q := TAU * i / 6.0
		var turn := Basis(Vector3.UP, q)
		var path := [[0.5, 2.35, 0.2, 0.62], [1.15, 2.5, 0.05, 0.56], [1.8, 2.5, -0.12, 0.5], [2.4, 2.36, -0.32, 0.44], [2.95, 2.1, -0.55, 0.37], [3.4, 1.75, -0.8, 0.28], [3.75, 1.38, -1.05, 0.18]]
		for k: Array in path:
			_stone_block(st, Transform3D(turn * Basis(Vector3.RIGHT, k[2]), turn * Vector3(0, k[0], k[1])), Vector3(k[3], 0.68, k[3] * 0.95), rng.randf_range(0.85, 1.12), stone)
		_stone_block(st, Transform3D(turn * Basis(Vector3.RIGHT, -0.2), turn * Vector3(0, 2.1, 2.45)), Vector3(0.56, 0.12, 0.54), 1.1, BRASS)
	return st.commit()


## Lucerna u cesty: patka, sloupek a kovový koš na svítící kámen.
static func lantern() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.15, 0.15, 0.18)
	_stone_block(st, Transform3D(Basis(), Vector3(0, 0.13, 0)), Vector3(0.62, 0.26, 0.62), 0.9, stone)
	for k in 3:
		_stone_block(st, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)), Vector3(0, 0.43 + k * 0.33, 0)), Vector3.ONE * (0.36 - k * 0.03) * Vector3(1, 0.92, 1), rng.randf_range(0.85, 1.1), stone)
	_stone_block(st, Transform3D(Basis(), Vector3(0, 1.3, 0)), Vector3(0.44, 0.1, 0.44), 1.0, BRASS)
	for i in 4:
		var q := TAU * (i + 0.5) / 4.0
		_stone_block(st, Transform3D(Basis(Vector3.UP, q), Vector3(sin(q) * 0.24, 1.58, cos(q) * 0.24)), Vector3(0.05, 0.5, 0.05), 1.0, BRASS)
	_stone_block(st, Transform3D(Basis(), Vector3(0, 1.87, 0)), Vector3(0.46, 0.08, 0.46), 1.0, BRASS)
	_stone_block(st, Transform3D(Basis(Vector3.UP, PI / 4), Vector3(0, 1.97, 0)), Vector3(0.24, 0.14, 0.24), 1.1, BRASS)
	return st.commit()


## Sloup Lekronovy kovárny: nakloněné kvádry, řetězové obruče a rozeklaný vrchol.
static func forge_pillar(tall: float, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rock_ := Color(0.12, 0.095, 0.09)
	var rows := int(tall / 0.42)
	for k in rows:
		var w := lerpf(1.25, 0.72, float(k) / rows)
		_stone_block(st, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.04, 0.04))), Vector3(0, 0.22 + k * 0.42, 0)), Vector3(w, 0.42, w * 0.85), rng.randf_range(0.7, 1.15), rock_)
		if k % 3 == 2:
			_stone_block(st, Transform3D(Basis(), Vector3(0, 0.42 + k * 0.42, 0)), Vector3(w + 0.06, 0.1, w * 0.85 + 0.06), 0.8, Color(0.09, 0.08, 0.085))
	for i in 3:
		_stone_block(st, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))), Vector3(rng.randf_range(-0.2, 0.2), rows * 0.42 + 0.3, rng.randf_range(-0.2, 0.2))), Vector3(0.28, 0.95, 0.24), rng.randf_range(0.8, 1.1), rock_)
	return st.commit()


## Kovadlina s kladivem uprostřed Lekronovy výhně.
static func anvil() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron := Color(0.075, 0.07, 0.08)
	_stone_block(st, Transform3D(Basis(), Vector3(0, 0.3, 0)), Vector3(1.6, 0.6, 1.3), 0.9, Color(0.12, 0.095, 0.09))
	_stone_block(st, Transform3D(Basis(), Vector3(0, 0.85, 0)), Vector3(0.8, 0.55, 0.6), 1.0, iron)
	_stone_block(st, Transform3D(Basis(), Vector3(0, 1.3, 0)), Vector3(1.9, 0.4, 0.8), 1.2, iron)
	_stone_block(st, Transform3D(Basis(Vector3.UP, PI / 4), Vector3(1.0, 1.36, 0)), Vector3(0.55, 0.26, 0.55), 1.2, iron)
	return st.commit()


## Špičatý kámen kolem výtrysku, nakloněný ven.
static func fang(seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color(0.13, 0.115, 0.16)
	var at := Vector3.ZERO
	var lean := 0.42
	for k in 5:
		var w := 0.95 * (1.0 - k * 0.19)
		var turn := Basis.from_euler(Vector3(lean, rng.randf_range(-0.12, 0.12), 0))
		_stone_block(st, Transform3D(turn, at + Vector3(0, 0.25, 0)), Vector3(w, 0.62, w * 0.8), rng.randf_range(0.8, 1.15), c)
		at += turn * Vector3(0, 0.5, 0)
		lean -= 0.2
	return st.commit()
