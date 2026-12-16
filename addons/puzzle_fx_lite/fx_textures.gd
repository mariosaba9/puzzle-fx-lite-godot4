class_name FXLiteTextures
extends RefCounted
## All the textures of the pack are drawn in code: no image files, no licences to track.

static var _cache := {}


static func dot() -> Texture2D:
	return _radial("dot", [[0.0, 1.0], [0.35, 0.75], [1.0, 0.0]])


static func ring() -> Texture2D:
	return _radial("ring", [[0.0, 0.0], [0.62, 0.0], [0.8, 1.0], [1.0, 0.0]])


## Four-point sparkle.
static func star() -> Texture2D:
	if _cache.has("star"):
		return _cache["star"]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2((x + 0.5 - 32.0) / 32.0, (y + 0.5 - 32.0) / 32.0)
			var d := pow(absf(p.x), 0.5) + pow(absf(p.y), 0.5)
			var a := clampf((1.0 - d) * 4.0, 0.0, 1.0)
			a = maxf(a, clampf(1.0 - p.length() * 3.2, 0.0, 1.0))
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return _store("star", img)


## Small triangle used for broken pieces.
static func shard() -> Texture2D:
	if _cache.has("shard"):
		return _cache["shard"]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var a := Vector2(4, 28)
	var b := Vector2(16, 2)
	var c := Vector2(29, 23)
	for y in 32:
		for x in 32:
			var inside := Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), a, b, c)
			var v := 1.0 if x < 16 else 0.78
			img.set_pixel(x, y, Color(v, v, v, 1.0 if inside else 0.0))
	return _store("shard", img)


## Paper strip used for confetti.
static func paper() -> Texture2D:
	if _cache.has("paper"):
		return _cache["paper"]
	var img := Image.create(14, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	img.fill_rect(Rect2i(0, 11, 14, 11), Color(0.82, 0.82, 0.82))
	return _store("paper", img)


## Rounded square with a soft top light: a ready-made tile for prototypes.
static func tile(size: int = 96, radius: int = 22) -> Texture2D:
	var key := "tile%d_%d" % [size, radius]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size / 2.0
	for y in size:
		for x in size:
			var q := Vector2(absf(x + 0.5 - half), absf(y + 0.5 - half)) - Vector2.ONE * (half - radius)
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius
			var light := 1.0 - 0.28 * (float(y) / size)
			if y > size * 0.86:
				light *= 0.82
			img.set_pixel(x, y, Color(light, light, light, clampf(0.5 - d, 0.0, 1.0)))
	return _store(key, img)


static func _store(key: String, img: Image) -> Texture2D:
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


static func _radial(key: String, stops: Array) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for s in stops:
		offsets.append(s[0])
		colors.append(Color(1, 1, 1, s[1]))
	var g := Gradient.new()
	g.offsets = offsets
	g.colors = colors
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 64
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	_cache[key] = t
	return t
