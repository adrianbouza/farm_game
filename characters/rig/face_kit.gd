class_name FaceKit
extends RefCounted
## Face textures drawn in code: two dark oval eyes with a white highlight,
## small eyebrows and a mouth. One texture per (eye/brow set, expression,
## freckles); the rig swaps the texture to change expression.

const W := 128
const H := 96
const EXPRESSIONS := [&"neutral", &"happy", &"strained", &"sleepy", &"surprised"]
const INK := Color("3a2616")
const BLUSH := Color(0.95, 0.42, 0.42, 0.3)
const MOUTH := Color("b5463c")

const NOSE := Color(0.55, 0.3, 0.2, 0.45)

## Face sets: eye half-size (x, y), eye spacing, brow tilt (radians, + =
## outer end up), brow thickness, brow length, lashes. Play-test 14: each set
## also has its own eye shape, resting mouth and nose, so the six faces read
## as six people (they were all two dots and the same smile):
##   eyes: oval | sparkle (big, two shines) | dot | lid (relaxed, half shut)
##         | almond (winged) | round (with a brown iris)
##   mouth: smile | open (a small D) | grin (wide, flat) | cat (":3") | smirk
##          | tache (a moustache over a small smile)
const SETS := [
	{"eye": Vector2(7.5, 10.5), "gap": 23.0, "tilt": 0.0, "thick": 2.4, "len": 9.0, "lash": false, "eyes": "oval", "mouth": "smile", "nose": false, "blush": true},
	{"eye": Vector2(9.5, 10.5), "gap": 25.0, "tilt": 0.22, "thick": 2.0, "len": 9.0, "lash": true, "eyes": "sparkle", "mouth": "open", "nose": false, "blush": true},
	{"eye": Vector2(4.2, 4.6), "gap": 22.0, "tilt": -0.12, "thick": 4.6, "len": 11.5, "lash": false, "eyes": "dot", "mouth": "grin", "nose": true, "blush": false},
	{"eye": Vector2(8.5, 9.0), "gap": 25.0, "tilt": 0.05, "thick": 2.2, "len": 8.0, "lash": false, "eyes": "lid", "mouth": "cat", "nose": false, "blush": true},
	{"eye": Vector2(8.0, 7.0), "gap": 22.0, "tilt": 0.32, "thick": 2.4, "len": 9.5, "lash": true, "eyes": "almond", "mouth": "smirk", "nose": true, "blush": false},
	{"eye": Vector2(8.0, 8.5), "gap": 25.0, "tilt": -0.25, "thick": 4.2, "len": 12.0, "lash": false, "eyes": "round", "mouth": "tache", "nose": true, "blush": false},
]

static var _cache: Dictionary = {}
static var _material_cache: Dictionary = {}


static func texture(face_set: int, expression: StringName, freckles: bool = false) -> ImageTexture:
	var key := "%d_%s_%s" % [face_set, expression, freckles]
	if _cache.has(key):
		return _cache[key]
	var tex := ImageTexture.create_from_image(_draw(SETS[posmod(face_set, SETS.size())], expression, freckles))
	_cache[key] = tex
	return tex


## Shared unshaded material for one face texture.
static func material(face_set: int, expression: StringName, freckles: bool = false) -> StandardMaterial3D:
	var key := "%d_%s_%s" % [face_set, expression, freckles]
	if _material_cache.has(key):
		return _material_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = texture(face_set, expression, freckles)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.render_priority = 1
	_material_cache[key] = m
	return m


# ---------------------------------------------------------------- drawing
static func _blend(img: Image, x: int, y: int, col: Color, coverage: float) -> void:
	if coverage <= 0.0 or x < 0 or y < 0 or x >= W or y >= H:
		return
	var dst := img.get_pixel(x, y)
	var a := col.a * clampf(coverage, 0.0, 1.0)
	var out_a := a + dst.a * (1.0 - a)
	if out_a <= 0.0:
		return
	var rgb := (Vector3(col.r, col.g, col.b) * a + Vector3(dst.r, dst.g, dst.b) * dst.a * (1.0 - a)) / out_a
	img.set_pixel(x, y, Color(rgb.x, rgb.y, rgb.z, out_a))


static func _ellipse(img: Image, c: Vector2, r: Vector2, col: Color) -> void:
	for y in range(int(c.y - r.y - 2), int(c.y + r.y + 3)):
		for x in range(int(c.x - r.x - 2), int(c.x + r.x + 3)):
			var p := (Vector2(x + 0.5, y + 0.5) - c) / r
			var d := (p.length() - 1.0) * minf(r.x, r.y)
			_blend(img, x, y, col, 0.5 - d)


static func _line(img: Image, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(width + 2, width + 2)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(width + 2, width + 2)
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.0001)
	for y in range(int(lo.y), int(hi.y) + 1):
		for x in range(int(lo.x), int(hi.x) + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			_blend(img, x, y, col, 0.5 - (p.distance_to(a + ab * t) - width * 0.5))


## Part of a circle outline between two angles (radians, y down).
static func _arc(img: Image, c: Vector2, radius: float, from: float, to: float, width: float, col: Color) -> void:
	var steps := 10
	var prev := c + Vector2(cos(from), sin(from)) * radius
	for i in range(1, steps + 1):
		var ang := lerpf(from, to, float(i) / steps)
		var p := c + Vector2(cos(ang), sin(ang)) * radius
		_line(img, prev, p, width, col)
		prev = p


static func _draw(s: Dictionary, expression: StringName, freckles: bool) -> Image:
	var img := Image.create(W, H, true, Image.FORMAT_RGBA8)
	img.fill(Color(INK.r, INK.g, INK.b, 0.0))
	# Big, bold features: a head is only ~35 px wide in the game view.
	var eye: Vector2 = (s["eye"] as Vector2) * 1.45
	var gap: float = float(s["gap"]) * 1.12
	var cy := 46.0
	var tilt: float = s["tilt"]
	var brow_y := cy - eye.y - 6.0
	var brow_len: float = s["len"]
	match expression:
		&"strained":
			tilt = -0.45
			brow_y += 3.0
		&"surprised":
			brow_y -= 5.0
			eye *= 1.12
		&"happy":
			brow_y -= 2.0
		&"sleepy":
			tilt = 0.12
			brow_y += 2.0
	var eyes: String = s.get("eyes", "oval")
	for side: float in [-1.0, 1.0]:
		var c := Vector2(W * 0.5 + side * gap, cy)
		if s.get("blush", true):
			_ellipse(img, c + Vector2(side * 9.0, 15.0), Vector2(9.0, 5.5), BLUSH)
		match expression:
			&"sleepy":
				_arc(img, c - Vector2(0, 2.0), eye.x, 0.25, PI - 0.25, 3.2, INK)
			&"happy":
				_arc(img, c + Vector2(0, eye.y * 0.55), eye.x * 1.05, PI + 0.3, TAU - 0.3, 3.6, INK)
			&"strained":
				_line(img, c + Vector2(-side * eye.x, -3.0), c + Vector2(side * eye.x * 0.7, 1.5), 3.4, INK)
				_line(img, c + Vector2(-side * eye.x, 5.0), c + Vector2(side * eye.x * 0.7, 1.5), 3.4, INK)
			_:
				_eye(img, eyes, c, eye, side)
				if s["lash"]:
					_line(img, c + Vector2(side * eye.x * 0.7, -eye.y * 0.7), c + Vector2(side * (eye.x + 4.0), -eye.y - 2.0), 2.2, INK)
					_line(img, c + Vector2(side * eye.x * 0.95, -eye.y * 0.25), c + Vector2(side * (eye.x + 5.0), -eye.y * 0.45), 2.0, INK)
		# Eyebrow.
		var bc := Vector2(c.x, brow_y)
		var dir := Vector2(side * cos(tilt), -sin(tilt))
		_line(img, bc - dir * brow_len * 0.7, bc + dir * brow_len * 0.7, float(s["thick"]) + 2.2, INK)
	var m := Vector2(W * 0.5, cy + 27.0)
	if s.get("nose", false):
		_ellipse(img, Vector2(W * 0.5, cy + 15.0), Vector2(4.5, 3.2), NOSE)
	# Mouth.
	match expression:
		&"happy":
			_ellipse(img, m + Vector2(0, 1.0), Vector2(9.0, 7.0), INK)
			_ellipse(img, m + Vector2(0, 3.5), Vector2(6.0, 3.6), MOUTH)
			for x in range(int(m.x - 12), int(m.x + 13)):
				for y in range(int(m.y - 9), int(m.y - 1)):
					img.set_pixel(x, y, Color(INK.r, INK.g, INK.b, 0.0))
			_line(img, m + Vector2(-9.5, -1.0), m + Vector2(9.5, -1.0), 2.6, INK)
		&"strained":
			var prev := m + Vector2(-9, 0)
			for i in range(1, 7):
				var p := m + Vector2(-9 + i * 3.0, 2.2 if i % 2 == 1 else -2.2)
				_line(img, prev, p, 2.8, INK)
				prev = p
		&"sleepy":
			_ellipse(img, m + Vector2(2.0, 0.0), Vector2(3.4, 3.0), INK)
		&"surprised":
			_ellipse(img, m + Vector2(0, 1.0), Vector2(5.0, 6.5), INK)
			_ellipse(img, m + Vector2(0, 2.0), Vector2(2.8, 3.8), MOUTH)
		_:
			_mouth(img, String(s.get("mouth", "smile")), m)
	if freckles:
		for side: float in [-1.0, 1.0]:
			for d: Vector2 in [Vector2(4, 9), Vector2(10, 12), Vector2(15, 8), Vector2(8, 5)]:
				_ellipse(img, Vector2(W * 0.5 + side * (gap - 6.0 + d.x), cy + 6.0 + d.y), Vector2(1.5, 1.5), Color(0.62, 0.36, 0.2, 0.85))
	img.generate_mipmaps()
	return img


## The resting eye of a face set (neutral and surprised).
static func _eye(img: Image, style: String, c: Vector2, eye: Vector2, side: float) -> void:
	match style:
		"sparkle":
			_ellipse(img, c, eye, INK)
			_ellipse(img, c + Vector2(-eye.x * 0.28, -eye.y * 0.34), Vector2(eye.x * 0.42, eye.y * 0.36), Color.WHITE)
			_ellipse(img, c + Vector2(eye.x * 0.35, eye.y * 0.4), Vector2(eye.x * 0.18, eye.y * 0.16), Color.WHITE)
		"dot":
			_ellipse(img, c, eye, INK)
		"lid":
			# A relaxed look: the top of the eye cut flat by a heavy lid.
			_ellipse(img, c + Vector2(0, 2.0), eye, INK)
			_ellipse(img, c + Vector2(-eye.x * 0.3, eye.y * 0.05), Vector2(eye.x * 0.3, eye.y * 0.24), Color.WHITE)
			for y in range(int(c.y - eye.y - 3), int(c.y - eye.y * 0.15)):
				for x in range(int(c.x - eye.x - 3), int(c.x + eye.x + 4)):
					if x >= 0 and y >= 0 and x < W and y < H:
						img.set_pixel(x, y, Color(INK.r, INK.g, INK.b, 0.0))
			_line(img, c + Vector2(-eye.x - 1.5, -eye.y * 0.15), c + Vector2(eye.x + 1.5, -eye.y * 0.15), 3.4, INK)
		"almond":
			_ellipse(img, c, eye, INK)
			_line(img, c + Vector2(side * eye.x * 0.6, -eye.y * 0.4), c + Vector2(side * (eye.x + 6.0), -eye.y * 0.9), 3.0, INK)
			_ellipse(img, c + Vector2(-eye.x * 0.25, -eye.y * 0.3), Vector2(eye.x * 0.3, eye.y * 0.3), Color.WHITE)
		"round":
			_ellipse(img, c, eye + Vector2(1.5, 1.5), INK)
			_ellipse(img, c, eye * 0.78, Color("7a4a26"))
			_ellipse(img, c, eye * 0.42, INK)
			_ellipse(img, c + Vector2(-eye.x * 0.3, -eye.y * 0.32), Vector2(eye.x * 0.24, eye.y * 0.22), Color.WHITE)
		_:
			_ellipse(img, c, eye, INK)
			_ellipse(img, c + Vector2(-eye.x * 0.3, -eye.y * 0.38), Vector2(eye.x * 0.34, eye.y * 0.3), Color.WHITE)


## The resting mouth of a face set (neutral).
static func _mouth(img: Image, style: String, m: Vector2) -> void:
	match style:
		"open":
			_ellipse(img, m + Vector2(0, 1.0), Vector2(7.0, 5.5), INK)
			_ellipse(img, m + Vector2(0, 3.0), Vector2(4.6, 2.8), MOUTH)
			for x in range(int(m.x - 9), int(m.x + 10)):
				for y in range(int(m.y - 7), int(m.y)):
					img.set_pixel(x, y, Color(INK.r, INK.g, INK.b, 0.0))
			_line(img, m + Vector2(-7.5, 0.0), m + Vector2(7.5, 0.0), 2.6, INK)
		"grin":
			_line(img, m + Vector2(-13.0, -2.0), m + Vector2(13.0, -2.0), 3.0, INK)
			_arc(img, m - Vector2(13.0, 5.0), 3.0, 0.2, PI * 0.5, 2.6, INK)
			_arc(img, m - Vector2(-13.0, 5.0), 3.0, PI * 0.5, PI - 0.2, 2.6, INK)
		"cat":
			_arc(img, m - Vector2(4.5, 3.0), 4.6, 0.1, PI - 0.1, 2.6, INK)
			_arc(img, m - Vector2(-4.5, 3.0), 4.6, 0.1, PI - 0.1, 2.6, INK)
		"smirk":
			_arc(img, m - Vector2(-3.0, 8.0), 9.0, 0.35, PI * 0.62, 2.8, INK)
			_line(img, m + Vector2(-5.0, 0.4), m + Vector2(-9.0, -0.6), 2.6, INK)
		"tache":
			_arc(img, m - Vector2(0, 3.0), 5.0, 0.5, PI - 0.5, 2.6, INK)
			for side: float in [-1.0, 1.0]:
				_ellipse(img, m + Vector2(side * 7.0, -8.0), Vector2(8.5, 4.6), Color("5a3a22"))
				_ellipse(img, m + Vector2(side * 13.0, -6.5), Vector2(3.6, 3.0), Color("5a3a22"))
		_:
			_arc(img, m - Vector2(0, 7.0), 9.0, 0.5, PI - 0.5, 2.8, INK)
