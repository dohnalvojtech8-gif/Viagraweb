class_name Art
## Obrázky hrdinů, schopností a předmětů, načtou se jednou.

static var _cache := {}


static func _load(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


static func face(hero_id: String) -> Texture2D:
	return _load("res://assets/hrdinove/%s-tvar.jpg" % hero_id)


static func card(hero_id: String) -> Texture2D:
	return _load("res://assets/hrdinove/%s-karta.jpg" % hero_id)


static func skill(hero_id: String, slot: String) -> Texture2D:
	return _load("res://assets/schopnosti/%s-%s.png" % [hero_id, slot.to_lower()])


static func extra(id: String) -> Texture2D:
	return _load("res://assets/schopnosti/spell-%s.png" % id)


static func item(id: String) -> Texture2D:
	return _load("res://assets/predmety/%s.png" % id)


## Kulatý výřez portrétu.
static func round_face(on: CanvasItem, hero_id: String, at: Vector2, r: float, tint := Color.WHITE) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var n := 24 if r < 16.0 else 40
	for i in n:
		var o := Vector2.from_angle(TAU * i / n)
		pts.append(at + o * r)
		uvs.append(Vector2(0.5, 0.5) + o * 0.5)
	on.draw_colored_polygon(pts, tint, uvs, face(hero_id))


## Obrázek předmětu s rámečkem v barvě jeho druhu.
static func item_box(on: CanvasItem, id: String, box: Rect2, tint := Color.WHITE) -> void:
	var color: Color = Items.KIND_COLOR[Items.ALL[id]["kind"]]
	on.draw_rect(box, color.darkened(0.8))
	var pic := item(id)
	if pic:
		on.draw_texture_rect(pic, box, false, tint)
	on.draw_rect(box, Color(color.darkened(0.25), tint.a) * tint, false, 1.5)
