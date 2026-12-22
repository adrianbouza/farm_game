class_name PadTile
extends Node3D
## Play-test 15: the look of every pad the farmer stands on (buying, building,
## seed counters, the compost bin, drop zones). A chunky rounded tile laid on
## the ground, like a painted wooden sign: a dark rim, a light face, a big
## icon of what it is for and its price printed on it. It presses down while
## the farmer stands on it and its PadBorder (the fill laid over the face)
## shows the payment. (It replaced a rope with pegs, a straw mat, a ring and a
## small "Unlock" word.)
##
## Play-test 16: one common tile: every pad the farmer stands on is the same
## size (SIDE, whatever the footprint it was given: a big building's pad was
## stretched, a seed counter's tiny) and the same cream on wood; only its icon
## and its caption differ. "drop" (a light, see-through tile for the drop
## zones by tables and workshops) keeps the zone's size.
##
## Play-test 18: the tile is a little bigger (1.9 m, was 1.6) and what is
## printed on it is not: the icon and the price were laid out to the tile's
## edge, and on a tile seen corner-on they touched its rim. A drop zone is a
## clean painted outline with a faint wash inside that lights up while the
## farmer stands in it (it was a milky slab of boxes and discs, blotched
## where they overlapped: the Farm Stand's floor was covered in them).

const RADIUS := 0.26
const RIM_TOP := 0.05
const FACE_TOP := 0.062
const INSET := 0.13
const SIDE := 1.9
const STANDARD := Vector2(SIDE, SIDE)
## Play-test 22: every tile on the ground, for the check that no two overlap.
const GROUP := "pad_tiles"
## What is printed on a tile is laid out for a square this wide, in its middle.
const CONTENT := 1.6
## A drop zone: the painted line's width and colours.
const DROP_LINE := 0.07
const DROP_INK := Color(1.0, 0.97, 0.86, 0.92)
const DROP_WASH := Color(1.0, 0.97, 0.86, 0.13)
const DROP_LIT := Color(1.0, 0.97, 0.86, 0.34)
## How high a drop zone's line lies (its wash 4 mm under it).
const DROP_TOP := 0.052
const RIM := Color("7a5532")
const FACE := Color("f6ead0")
const INK := Color("4a3222")

static var _meshes: Dictionary = {}

var size: Vector2
var style: String = "buy"
var border: PadBorder

var _press: Node3D
var _face: MeshInstance3D
var _icon: Sprite3D
var _caption: Label3D
var _cap_icon: Sprite3D
var _cap_text: String = ""       # the caption as given (it may be printed on two lines)
var _cap_lines: int = 1
var _sink: float = 0.0
var _lit: bool = false
var _glow_mat: StandardMaterial3D
## True while the pad can be paid: its icon breathes, inviting a step on it.
var ready_pulse: bool = false
var _pulse_t: float = 0.0


static func make(p_size: Vector2, p_style: String = "buy", face: Color = Color(0, 0, 0, 0)) -> PadTile:
	var t := PadTile.new()
	t.name = "Tile"
	t.size = p_size if p_style == "drop" else STANDARD
	t.style = p_style
	t._build()
	return t


## A rounded rectangle as MeshKit parts (two boxes and four corner discs).
static func rounded(sz: Vector2, r: float, y0: float, y1: float, col: Color) -> Array:
	var K := MeshKit
	var h := y1 - y0
	var c := Vector3(0, (y0 + y1) * 0.5, 0)
	r = minf(r, minf(sz.x, sz.y) * 0.5 - 0.01)
	var p: Array = [K.box(Vector3(sz.x - 2.0 * r, h, sz.y), c, col), K.box(Vector3(sz.x, h, sz.y - 2.0 * r), c, col)]
	for sx: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			p.append(K.cyl(r, r, h, c + Vector3(sx * (sz.x * 0.5 - r), 0, sz2 * (sz.y * 0.5 - r)), col, Vector3.ZERO, 10))
	return p


## A rounded slab as one closed mesh (top and walls), so the toon outline
## runs only round its edge. MeshKit-style vertex data: colour, and the
## outline's push-out direction in UV / UV2.x.
static func add_slab(st: SurfaceTool, sz: Vector2, r: float, y0: float, y1: float, col: Color, segs: int = 6) -> void:
	r = clampf(r, 0.02, minf(sz.x, sz.y) * 0.5 - 0.01)
	var hx := sz.x * 0.5 - r
	var hz := sz.y * 0.5 - r
	var ring: Array = []         # [point, outward normal]
	for c: Array in [[Vector2(hx, hz), 0.0], [Vector2(-hx, hz), PI * 0.5], [Vector2(-hx, -hz), PI], [Vector2(hx, -hz), PI * 1.5]]:
		for k in segs + 1:
			var a: float = float(c[1]) + PI * 0.5 * float(k) / segs
			var n := Vector2(cos(a), sin(a))
			ring.append([(c[0] as Vector2) + n * r, n])
	var put := func(p: Vector2, y: float, normal: Vector3, od: Vector3) -> void:
		st.set_color(col)
		st.set_normal(normal)
		st.set_uv(Vector2(od.x, od.y))
		st.set_uv2(Vector2(od.z, 0.0))
		st.add_vertex(Vector3(p.x, y, p.y))
	var m := ring.size()
	for i in m:
		var a: Array = ring[i]
		var b: Array = ring[(i + 1) % m]
		var pa: Vector2 = a[0]
		var pb: Vector2 = b[0]
		var na: Vector2 = a[1]
		var nb: Vector2 = b[1]
		# Top: a fan from the middle.
		put.call(Vector2.ZERO, y1, Vector3.UP, Vector3(0, 1, 0))
		put.call(pa, y1, Vector3.UP, Vector3(na.x, 1, na.y))
		put.call(pb, y1, Vector3.UP, Vector3(nb.x, 1, nb.y))
		# Wall.
		var wa := Vector3(na.x, 0, na.y)
		var wb := Vector3(nb.x, 0, nb.y)
		put.call(pa, y1, wa, Vector3(na.x, 1, na.y))
		put.call(pb, y0, wb, Vector3(nb.x, -1, nb.y))
		put.call(pb, y1, wb, Vector3(nb.x, 1, nb.y))
		put.call(pa, y1, wa, Vector3(na.x, 1, na.y))
		put.call(pa, y0, wa, Vector3(na.x, -1, na.y))
		put.call(pb, y0, wb, Vector3(nb.x, -1, nb.y))


## A drop zone's two flat meshes: [the outline, the wash inside it].
static func drop_meshes(sz: Vector2, segs: int = 6) -> Array:
	var r := clampf(RADIUS, 0.05, minf(sz.x, sz.y) * 0.5 - 0.01)
	var w := minf(DROP_LINE, r - 0.02)
	var hx := sz.x * 0.5 - r
	var hz := sz.y * 0.5 - r
	var outer: Array[Vector2] = []
	var inner: Array[Vector2] = []
	for c: Array in [[Vector2(hx, hz), 0.0], [Vector2(-hx, hz), PI * 0.5], [Vector2(-hx, -hz), PI], [Vector2(hx, -hz), PI * 1.5]]:
		for k in segs + 1:
			var a: float = float(c[1]) + PI * 0.5 * float(k) / segs
			var n := Vector2(cos(a), sin(a))
			outer.append((c[0] as Vector2) + n * r)
			inner.append((c[0] as Vector2) + n * (r - w))
	var line := SurfaceTool.new()
	line.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wash := SurfaceTool.new()
	wash.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Play-test 20: above any floor and its tiles (the Farm Stand's lie up to
	# 0.039 high: the line lay in the floor's own plane, flickering, and under
	# the tiles).
	var y := DROP_TOP
	var m := outer.size()
	for i in m:
		var j := (i + 1) % m
		for q: Vector2 in [inner[i], outer[i], outer[j], inner[i], outer[j], inner[j]]:
			line.set_normal(Vector3.UP)
			line.add_vertex(Vector3(q.x, y, q.y))
		for q: Vector2 in [Vector2.ZERO, inner[i], inner[j]]:
			wash.set_normal(Vector3.UP)
			wash.add_vertex(Vector3(q.x, y - 0.004, q.y))
	return [line.commit(), wash.commit()]


## A drop zone lights up while somebody stands in it.
func set_lit(on: bool) -> void:
	if style == "drop" and _face != null and on != _lit:
		_lit = on
		_face.material_override = MeshKit.flat_color(DROP_LIT if on else DROP_WASH)


func is_lit() -> bool:
	return _lit


## A drop zone's wash anywhere between faint (0) and bright (1): the till's
## zone breathes while a customer waits with nobody behind the counter.
func set_glow(amount: float) -> void:
	if style != "drop" or _face == null:
		return
	if _glow_mat == null:
		_glow_mat = MeshKit.flat_color(DROP_WASH).duplicate() as StandardMaterial3D
	_glow_mat.albedo_color = DROP_WASH.lerp(Color(DROP_LIT, 0.6), clampf(amount, 0.0, 1.0))
	_face.material_override = _glow_mat


## The width what is printed on the tile is laid out for.
func content_side() -> float:
	return minf(size.x, size.y) if style == "drop" else CONTENT


## Play-test 16: laid out again once in the world: a pad turned with its
## building (a Compost Bin's) printed its icon sideways when it was set up
## before it knew which way it faced.
func _ready() -> void:
	add_to_group(GROUP)
	_relayout.call_deferred()


func _relayout() -> void:
	if _caption != null and _caption.visible:
		set_caption(_cap_text, _caption.modulate, _cap_icon.texture if _cap_icon.visible else null)
	if _icon != null and _icon.visible:
		set_icon(_icon.texture, _icon.modulate.r < 0.9)


## Lays a flat sprite or label upright for the fixed camera, whichever way the
## tile is turned.
func _orient(n: Node3D) -> void:
	if n.is_inside_tree():
		n.global_rotation = Vector3(deg_to_rad(-90.0), deg_to_rad(Config.CAMERA_YAW_DEG), 0.0)


## Which way is "up the screen" on the ground, in this node's space.
func screen_up() -> Vector3:
	var yaw := deg_to_rad(Config.CAMERA_YAW_DEG)
	var world := -Vector3(sin(yaw), 0, cos(yaw))
	if not is_inside_tree():
		return world
	var v := global_basis.inverse() * world
	v.y = 0.0
	return v.normalized() if v.length() > 0.01 else world


func _build() -> void:
	var cols: Array = [RIM, FACE]
	var face: Color = FACE
	_press = Node3D.new()
	_press.name = "Press"
	add_child(_press)
	if style == "drop":
		# A painted outline and a faint wash inside it, each one flat mesh
		# (no part lies over another, so nothing shows through twice).
		var key_d := "pad_drop_%s" % size
		if not _meshes.has(key_d):
			_meshes[key_d] = drop_meshes(size)
		var rim := MeshInstance3D.new()
		rim.name = "Line"
		rim.mesh = _meshes[key_d][0]
		rim.material_override = MeshKit.flat_color(DROP_INK)
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_press.add_child(rim)
		_face = MeshInstance3D.new()
		_face.name = "Wash"
		_face.mesh = _meshes[key_d][1]
		_face.material_override = MeshKit.flat_color(DROP_WASH)
		_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_press.add_child(_face)
		return
	var key := "pad_tile_%s_%s_%s" % [style, size, face.to_html(false)]
	if not _meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		add_slab(st, size, RADIUS, 0.0, RIM_TOP, cols[0])
		add_slab(st, size - Vector2(INSET, INSET) * 2.0, RADIUS - INSET * 0.6, RIM_TOP - 0.01, FACE_TOP, face)
		_meshes[key] = st.commit()
	_face = MeshInstance3D.new()
	_face.mesh = _meshes[key]
	_face.material_override = MeshKit.material("toon")
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_press.add_child(_face)


## The big icon printed on the tile (null hides it). `dim` greys it out.
func set_icon(tex: Texture2D, dim: bool = false) -> void:
	if tex == null:
		if _icon != null:
			_icon.visible = false
		return
	if _icon == null:
		_icon = _flat_sprite()
		_icon.name = "Icon"
		_press.add_child(_icon)
	var side := content_side()
	var has_caption := _caption != null and _caption.visible
	var px := side * (0.5 if has_caption else 0.62)
	if side < 2.0:
		px = side * (0.56 if has_caption else 0.66)
	var lift := side * 0.13 if has_caption else 0.0
	if has_caption and _cap_lines > 1:
		# Two lines of text under it: a smaller picture, up in the far corner.
		px = side * WRAP_ICON
		lift = face_reach(side) - px * 0.75
	_icon.texture = tex
	_icon.pixel_size = px / float(maxi(tex.get_height(), 1))
	_icon.position = screen_up() * lift + Vector3(0, FACE_TOP + 0.012, 0)
	_icon.modulate = Color(0.55, 0.55, 0.55, 0.75) if dim else Color.WHITE
	_icon.visible = true
	_orient(_icon)


## Play-test 24: "this pad is completely wrong. the text is too small" (a
## woodcutter's pad waiting for a bed: "Cabaña más grande 1" on one line,
## 9 cm high, a third of a price's). What a pad waits for is a name of two or
## three words, and one line of it is as wide as the tile allows only when it
## is tiny. Such a caption goes on two lines, three times the size, and the
## picture above it is smaller to make room.
const WRAP_FROM := 10            # letters: longer captions of several words take two lines
const WRAP_PITCH := 66.0         # from one line to the next, in the label's pixels
const WRAP_ICON := 0.45          # the picture's height over two lines, as a share of the content
const WRAP_MAX := 0.0052         # no larger than this (a price is 0.0067)
const GLYPH := 32.0              # a letter's width at the caption's font size, on average


## How far from its middle the face reaches towards a corner (the tile is
## seen corner-on), less a margin: what is printed keeps inside it.
static func face_reach(side: float) -> float:
	return ((side + SIDE - CONTENT) * 0.5 - INSET) * sqrt(2.0) - 0.1


## A caption cut in two at the space nearest its middle ("" when it stays on
## one line: short, one word, or with an icon before it).
static func wrapped(text: String, with_icon: bool = false) -> PackedStringArray:
	if with_icon or text.length() < WRAP_FROM or not text.contains(" ") or text.contains("\n"):
		return PackedStringArray()
	var best := -1
	for i in text.length():
		if text[i] == " " and (best < 0 or absi(i * 2 - text.length()) < absi(best * 2 - text.length())):
			best = i
	return PackedStringArray([text.substr(0, best), text.substr(best + 1)])


## The text printed near the tile's lower edge (a price, a count), with an
## optional small icon before it. "" hides it.
func set_caption(text: String, color: Color = INK, icon: Texture2D = null) -> void:
	if text == "":
		if _caption != null:
			_caption.visible = false
			_cap_icon.visible = false
		return
	# (Before the label exists: a new one counts as shown, and the icon of a
	# seed counter opened during play kept its big, centred place under the
	# price: play-test 18.)
	var was_shown := _caption != null and _caption.visible
	if _caption == null:
		_caption = Label3D.new()
		_caption.name = "Caption"
		_caption.font = UiKit.font()
		_caption.font_size = 64
		_caption.outline_size = 0
		_caption.shaded = false
		_caption.double_sided = false
		_caption.render_priority = 3
		_caption.rotation_degrees = Vector3(-90, Config.CAMERA_YAW_DEG, 0)
		_press.add_child(_caption)
		_cap_icon = _flat_sprite()
		_cap_icon.name = "CaptionIcon"
		_press.add_child(_cap_icon)
	var side := content_side()
	_cap_text = text
	var lines := wrapped(text, icon != null)
	var was_lines := _cap_lines
	_cap_lines = 2 if lines.size() == 2 else 1
	if _cap_lines == 2:
		_caption.text = lines[0] + "\n" + lines[1]
		_caption.modulate = color
		_caption.line_spacing = WRAP_PITCH - _caption.font.get_height(64)
		# As large as both lines fit the corner-on face: a line's ends must
		# keep inside it at the line's lower edge.
		var reach := face_reach(side)
		var first := side * 0.08          # the first line's middle, below the tile's
		var need := maxf(23.0 + GLYPH * 0.5 * lines[0].length(), WRAP_PITCH + 23.0 + GLYPH * 0.5 * lines[1].length())
		_caption.pixel_size = minf(WRAP_MAX, (reach - first) / need)
		_caption.position = -screen_up() * (first + WRAP_PITCH * 0.5 * _caption.pixel_size) + Vector3(0, FACE_TOP + 0.012, 0)
		_caption.visible = true
		_orient(_caption)
		_cap_icon.visible = false
		if _icon != null and _icon.visible and (not was_shown or was_lines != 2):
			set_icon(_icon.texture, _icon.modulate.r < 0.9)
		return
	_caption.line_spacing = 0.0
	_caption.text = text
	_caption.modulate = color
	# As large as fits: about three quarters of the content's width for the
	# whole line (play-test 18: 90% ran a long price into the rim).
	var chars := float(text.length()) + (1.6 if icon != null else 0.0)
	_caption.pixel_size = minf(maxf(side * 0.0042, 0.0062), (side - 2.0 * INSET) * 0.74 / maxf(chars * 36.0, 1.0))
	var line_h := _caption.pixel_size * 64.0
	var down := -screen_up() * (side * (0.27 if side >= 2.0 else 0.235))
	var right := screen_up().cross(Vector3.UP).normalized()
	_caption.position = down + Vector3(0, FACE_TOP + 0.012, 0) + right * (line_h * 0.45 if icon != null else 0.0)
	_caption.visible = true
	_orient(_caption)
	_cap_icon.visible = icon != null
	_orient(_cap_icon)
	if icon != null:
		_cap_icon.texture = icon
		_cap_icon.pixel_size = line_h * 1.1 / float(maxi(icon.get_height(), 1))
		var width := float(text.length()) * 32.0 * _caption.pixel_size
		_cap_icon.position = down + Vector3(0, FACE_TOP + 0.012, 0) - right * (width * 0.5 + line_h * 0.2)
	if (not was_shown or was_lines != 1) and _icon != null and _icon.visible:
		set_icon(_icon.texture, _icon.modulate.r < 0.9)


## The caption as it was given (one line, however it is printed).
func caption_text() -> String:
	return _cap_text if _caption != null and _caption.visible else ""


## How many lines the caption is printed on.
func caption_lines() -> int:
	return _cap_lines if _caption != null and _caption.visible else 0


func icon_texture() -> Texture2D:
	return _icon.texture if _icon != null and _icon.visible else null


func _flat_sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.shaded = false
	s.double_sided = false
	s.render_priority = 3
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.rotation_degrees = Vector3(-90, Config.CAMERA_YAW_DEG, 0)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


## True while the tile is pressed down (the farmer on it).
func is_pressed() -> bool:
	return _sink > 0.5


func _process(delta: float) -> void:
	var on := border != null and border.active
	var real := delta / maxf(Engine.time_scale, 0.001)
	if _icon != null:
		if ready_pulse and not on:
			_pulse_t += real
			_icon.scale = Vector3.ONE * (1.0 + 0.08 * (0.5 + 0.5 * sin(_pulse_t * 5.0)))
		elif _icon.scale != Vector3.ONE:
			_icon.scale = Vector3.ONE
	var target := 1.0 if on else 0.0
	if is_equal_approx(_sink, target):
		return
	_sink = move_toward(_sink, target, real * 8.0)
	# Pressed: the tile sinks a little and spreads, like a soft button.
	var e := ease(_sink, 0.5)
	_press.position.y = -0.02 * e
	_press.scale = Vector3(1.0 + 0.025 * e, 1.0, 1.0 + 0.025 * e)
