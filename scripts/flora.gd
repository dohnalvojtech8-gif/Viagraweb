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
