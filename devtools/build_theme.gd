extends Node
## Dev tool: paints the wood-and-paper UI textures and builds the one theme
## resource the whole game uses (res://ui/theme/farm_theme.tres).
## Run twice (needs a window, not --headless):
##   godot --path . res://devtools/build_theme.tscn              # paints the PNGs
##   godot --headless --path . --import
##   godot --path . res://devtools/build_theme.tscn -- --theme   # writes farm_theme.tres
## To restyle the game, change the colours here (or edit farm_theme.tres).

const DIR := "res://ui/theme/"
const WOOD := Color("c98a4b")
const WOOD_D := Color("a86b35")
const WOOD_L := Color("dba865")
const PAPER := Color("fff6e3")
const PAPER_D := Color("ead9b8")
const INK := Color("4a2e1a")
const LEAF := Color("6baf3c")
const LEAF_D := Color("4f8a2a")
const TOMATO := Color("e0533d")
const TOMATO_D := Color("b83b29")
const GREY := Color("c9bfae")

var _font: Font


func _ready() -> void:
	var fv := FontVariation.new()
	fv.base_font = load("res://fonts/Baloo2.ttf")
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
	_font = fv
	if "--theme" in OS.get_cmdline_user_args():
		_build_theme()
	elif "--logo" in OS.get_cmdline_user_args():
		# Play-test 13: only the title sign (the game's name changed).
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
		await _paint("logo_sign", Vector2i(720, 300), func(c: CanvasItem) -> void: _logo(c))
	elif "--stamps" in OS.get_cmdline_user_args():
		await _paint_stamps()
	else:
		await _paint_all()
	get_tree().quit()


# ================================================================ painting
func _paint_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for variant: Array in [["wood", WOOD, WOOD_D], ["green", LEAF, LEAF_D], ["red", TOMATO, TOMATO_D], ["disabled", GREY, GREY.darkened(0.2)]]:
		var base: Color = variant[1]
		var dark: Color = variant[2]
		await _paint("button_%s" % variant[0], Vector2i(96, 72), func(c: CanvasItem) -> void: _plank(c, Rect2(3, 3, 90, 60), 26, base, dark, 6))
		await _paint("button_%s_pressed" % variant[0], Vector2i(96, 72), func(c: CanvasItem) -> void: _plank(c, Rect2(3, 7, 90, 60), 26, base.darkened(0.1), dark, 2))
		await _paint("badge_%s" % variant[0], Vector2i(128, 128), func(c: CanvasItem) -> void: _round_badge(c, base, dark, 0))
		await _paint("badge_%s_pressed" % variant[0], Vector2i(128, 128), func(c: CanvasItem) -> void: _round_badge(c, base.darkened(0.1), dark, 4))
	await _paint("plank", Vector2i(192, 72), func(c: CanvasItem) -> void:
		_plank(c, Rect2(3, 3, 186, 60), 14, WOOD_L, WOOD_D, 6)
		for x: float in [16.0, 176.0]:
			c.draw_circle(Vector2(x, 33), 4.5, INK)
			c.draw_circle(Vector2(x - 1, 32), 2.5, Color("d9d9d9")))
	await _paint("tab_wood", Vector2i(96, 56), func(c: CanvasItem) -> void: _plank(c, Rect2(3, 3, 90, 50), 16, WOOD_L.lightened(0.15), WOOD_D, 3))
	await _paint("tab_wood_active", Vector2i(96, 56), func(c: CanvasItem) -> void: _plank(c, Rect2(3, 3, 90, 50), 16, LEAF, LEAF_D, 3))
	await _paint("card_paper", Vector2i(144, 144), func(c: CanvasItem) -> void: _paper(c, Rect2(10, 8, 124, 124), 22, true, true))
	await _paint("row_paper", Vector2i(96, 96), func(c: CanvasItem) -> void: _paper(c, Rect2(3, 3, 90, 90), 14, false, false, Color("f6e9cb")))
	# Play-test 3: no punched hole; stretched by the 9-slice it read as a stray dash.
	await _paint("tag_paper", Vector2i(96, 60), func(c: CanvasItem) -> void: _paper(c, Rect2(3, 3, 90, 54), 12, false, false))
	await _paint("note_paper", Vector2i(128, 80), func(c: CanvasItem) -> void:
		_box(c, Rect2(8, 10, 114, 66), 6, Color(0, 0, 0, 0.18), Color.TRANSPARENT, 0)
		_box(c, Rect2(5, 5, 114, 66), 6, Color("fff1b8"), INK, 2)
		c.draw_colored_polygon(PackedVector2Array([Vector2(119, 55), Vector2(119, 71), Vector2(103, 71)]), Color("ecd98a")))
	await _paint("packet", Vector2i(128, 112), func(c: CanvasItem) -> void: _packet(c))
	await _paint("tab_fabric", Vector2i(128, 60), func(c: CanvasItem) -> void:
		_box(c, Rect2(4, 6, 120, 50), 14, Color(0, 0, 0, 0.2), Color.TRANSPARENT, 0)
		_box(c, Rect2(4, 3, 120, 50), 14, LEAF, LEAF_D.darkened(0.25), 3)
		_stitch(c, Rect2(11, 10, 106, 36), 9, Color("d9f0b8")))
	await _paint("field_paper", Vector2i(64, 64), func(c: CanvasItem) -> void: _box(c, Rect2(2, 2, 60, 60), 12, Color("fffdf4"), INK, 3))
	await _paint("slider_track", Vector2i(64, 24), func(c: CanvasItem) -> void: _box(c, Rect2(2, 5, 60, 14), 7, WOOD_D.darkened(0.15), INK, 2))
	await _paint("slider_fill", Vector2i(64, 24), func(c: CanvasItem) -> void: _box(c, Rect2(2, 5, 60, 14), 7, LEAF, INK, 2))
	await _paint("slider_knob", Vector2i(44, 44), func(c: CanvasItem) -> void:
		c.draw_circle(Vector2(22, 22), 19, INK)
		c.draw_circle(Vector2(22, 22), 16, WOOD_L)
		c.draw_arc(Vector2(22, 22), 9, 0, TAU, 20, WOOD_D, 2.0, true))
	await _paint("dashed_slot", Vector2i(96, 96), func(c: CanvasItem) -> void:
		_box(c, Rect2(4, 4, 88, 88), 20, Color(1, 0.97, 0.89, 0.55), Color.TRANSPARENT, 0)
		_stitch(c, Rect2(6, 6, 84, 84), 18, INK, 3.0, 9.0))
	await _paint("dim_wood", Vector2i(64, 64), func(c: CanvasItem) -> void: _box(c, Rect2(2, 2, 60, 60), 14, Color(0.29, 0.18, 0.1, 0.82), INK, 2))
	# ---- sprites (drawn at 2x)
	await _paint("sign_badge", Vector2i(280, 190), func(c: CanvasItem) -> void:
		c.draw_rect(Rect2(128, 100, 24, 88), INK)
		c.draw_rect(Rect2(133, 100, 14, 84), WOOD_D)
		_plank(c, Rect2(6, 6, 268, 116), 22, WOOD, WOOD_D, 8)
		_box(c, Rect2(24, 22, 232, 78), 12, PAPER, INK, 3)
		for x: float in [15.0, 265.0]:
			c.draw_circle(Vector2(x, 61), 4, INK))
	await _paint_stamps()
	await _paint("ticket", Vector2i(240, 110), func(c: CanvasItem) -> void:
		_box(c, Rect2(6, 8, 228, 94), 12, PAPER, INK, 4)
		for x: float in [6.0, 234.0]:
			c.draw_circle(Vector2(x, 55), 13, INK)
		_stitch(c, Rect2(26, 18, 188, 74), 6, PAPER_D.darkened(0.25), 2.5, 8.0))
	await _paint("price_tag", Vector2i(340, 230), func(c: CanvasItem) -> void:
		c.draw_line(Vector2(170, 0), Vector2(170, 44), INK, 7.0)
		c.draw_line(Vector2(170, 0), Vector2(170, 44), Color("e0c08a"), 3.0)
		_box(c, Rect2(6, 38, 328, 184), 26, Color(0, 0, 0, 0.2), Color.TRANSPARENT, 0)
		_box(c, Rect2(6, 30, 328, 184), 26, PAPER, INK, 5)
		_stitch(c, Rect2(20, 44, 300, 156), 16, Color("c9a977"), 3.0, 10.0)
		c.draw_circle(Vector2(170, 50), 9, INK)
		c.draw_circle(Vector2(170, 50), 5, WOOD_L))
	await _paint("heart_patch", Vector2i(128, 128), func(c: CanvasItem) -> void: _heart_patch(c))
	await _paint("disc_paper", Vector2i(128, 128), func(c: CanvasItem) -> void:
		c.draw_circle(Vector2(64, 66), 58, Color(0, 0, 0, 0.2))
		c.draw_circle(Vector2(64, 62), 58, INK)
		c.draw_circle(Vector2(64, 62), 52, PAPER)
		c.draw_arc(Vector2(64, 62), 45, 0, TAU, 40, PAPER_D, 2.0, true))
	await _paint("bubble_paper", Vector2i(128, 128), func(c: CanvasItem) -> void: _box(c, Rect2(4, 4, 120, 120), 44, Color(1, 0.98, 0.93, 0.97), INK, 4))
	await _paint("glow", Vector2i(64, 64), func(c: CanvasItem) -> void:
		for i in 16:
			c.draw_circle(Vector2(32, 32), 31.0 - i * 1.9, Color(1, 1, 1, 0.07)))
	await _paint("arrow_down", Vector2i(96, 96), func(c: CanvasItem) -> void:
		var pts := PackedVector2Array([Vector2(48, 90), Vector2(10, 46), Vector2(32, 46), Vector2(32, 8), Vector2(64, 8), Vector2(64, 46), Vector2(86, 46)])
		c.draw_colored_polygon(pts, Color("fff6dc"))
		pts.append(pts[0])
		c.draw_polyline(pts, INK, 6.0, true))
	await _paint("leaf_on", Vector2i(40, 40), func(c: CanvasItem) -> void: _leaf(c, LEAF, LEAF_D.darkened(0.3)))
	await _paint("leaf_off", Vector2i(40, 40), func(c: CanvasItem) -> void: _leaf(c, Color(0.85, 0.8, 0.68), Color(0.62, 0.55, 0.44)))
	await _paint("tack", Vector2i(48, 48), func(c: CanvasItem) -> void:
		c.draw_circle(Vector2(26, 28), 15, Color(0, 0, 0, 0.22))
		c.draw_circle(Vector2(24, 22), 16, INK)
		c.draw_circle(Vector2(24, 22), 12.5, TOMATO)
		c.draw_circle(Vector2(20, 17), 4, Color(1, 0.75, 0.7)))
	await _paint("berry_dot", Vector2i(48, 48), func(c: CanvasItem) -> void:
		c.draw_circle(Vector2(24, 27), 17, INK)
		c.draw_circle(Vector2(24, 27), 13.5, TOMATO)
		c.draw_circle(Vector2(19, 22), 4, Color(1, 0.72, 0.66))
		c.draw_colored_polygon(PackedVector2Array([Vector2(24, 12), Vector2(34, 4), Vector2(33, 15)]), LEAF_D)
		c.draw_colored_polygon(PackedVector2Array([Vector2(24, 12), Vector2(14, 5), Vector2(16, 15)]), LEAF))
	await _paint("rope", Vector2i(16, 64), func(c: CanvasItem) -> void:
		c.draw_rect(Rect2(3, 0, 10, 64), INK)
		c.draw_rect(Rect2(5, 0, 6, 64), Color("e0c08a"))
		for y in range(-8, 72, 9):
			c.draw_line(Vector2(5, y + 7), Vector2(11, y), Color("b08a50"), 2.0, true))
	await _paint("logo_sign", Vector2i(720, 300), func(c: CanvasItem) -> void: _logo(c))
	await _paint("world_placeholder", Vector2i(320, 180), func(c: CanvasItem) -> void:
		c.draw_rect(Rect2(0, 0, 320, 180), Color.WHITE)
		for i in 6:
			c.draw_circle(Vector2(40 + i * 60, 150 + (i % 2) * 14), 70, Color(0.9, 0.9, 0.9))
		c.draw_circle(Vector2(250, 48), 26, Color(0.96, 0.96, 0.96)))
	print("theme textures painted")


func _paint(file: String, size: Vector2i, painter: Callable) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var c := Control.new()
	c.size = size
	c.draw.connect(func() -> void: painter.call(c))
	vp.add_child(c)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	# The viewport blends onto transparent black; undo that so edges stay clean.
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a > 0.0 and p.a < 1.0:
				img.set_pixel(x, y, Color(minf(p.r / p.a, 1.0), minf(p.g / p.a, 1.0), minf(p.b / p.a, 1.0), p.a))
	img.save_png(DIR + file + ".png")
	vp.queue_free()


func _box(c: CanvasItem, r: Rect2, radius: int, fill: Color, border: Color, width: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.draw_center = fill.a > 0.0
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.corner_detail = 10
	if width > 0:
		sb.border_color = border
		sb.set_border_width_all(width)
	sb.draw(c.get_canvas_item(), r)


## Dashed line along a rounded rectangle (stitches).
func _stitch(c: CanvasItem, r: Rect2, radius: float, col: Color, width: float = 2.0, dash: float = 7.0) -> void:
	var pts: Array = []
	var corners := [[r.end - Vector2(radius, radius), 0.0], [Vector2(r.position.x + radius, r.end.y - radius), PI * 0.5],
		[r.position + Vector2(radius, radius), PI], [Vector2(r.end.x - radius, r.position.y + radius), PI * 1.5]]
	for corner: Array in corners:
		for i in 7:
			var a: float = float(corner[1]) + i * PI * 0.5 / 6.0
			pts.append((corner[0] as Vector2) + Vector2(cos(a), sin(a)) * radius)
	pts.append(pts[0])
	var carry := 0.0
	var on := true
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg := a.distance_to(b)
		var pos := 0.0
		while pos < seg:
			var step := minf(dash - carry, seg - pos)
			if on:
				c.draw_line(a.lerp(b, pos / seg), a.lerp(b, (pos + step) / seg), col, width, true)
			pos += step
			carry += step
			if carry >= dash - 0.001:
				carry = 0.0
				on = not on


## A wooden plank: ink outline, lighter face with grain, darker lip below.
func _plank(c: CanvasItem, r: Rect2, radius: int, base: Color, dark: Color, lip: int) -> void:
	_box(c, Rect2(r.position + Vector2(0, lip), r.size), radius, dark.darkened(0.25), INK, 3)
	_box(c, r, radius, base, INK, 3)
	var inner := r.grow(-6)
	var lines := maxi(2, int(inner.size.y / 13.0))
	for i in lines:
		var y := inner.position.y + (i + 0.5) * inner.size.y / lines
		var pts := PackedVector2Array()
		var x0 := inner.position.x + radius * 0.5 + fmod(i * 17.0, 9.0)
		var x1 := inner.end.x - radius * 0.5 - fmod(i * 11.0, 13.0)
		var n := 10
		for k in n + 1:
			var x := lerpf(x0, x1, float(k) / n)
			pts.append(Vector2(x, y + sin(x * 0.11 + i * 1.9) * 1.6))
		c.draw_polyline(pts, Color(dark, 0.55), 1.6, true)
	c.draw_line(Vector2(inner.position.x + radius * 0.4, r.position.y + 6), Vector2(inner.end.x - radius * 0.4, r.position.y + 6), Color(1, 1, 1, 0.28), 2.0, true)


func _round_badge(c: CanvasItem, base: Color, dark: Color, drop: int) -> void:
	var ctr := Vector2(64, 58 + drop)
	c.draw_circle(Vector2(64, 70), 54, Color(0, 0, 0, 0.2))
	c.draw_circle(Vector2(64, 66), 55, INK)
	c.draw_circle(Vector2(64, 66), 51, dark.darkened(0.2))
	c.draw_circle(ctr, 55, INK)
	c.draw_circle(ctr, 51, base)
	c.draw_arc(ctr, 43, 0, TAU, 48, Color(dark, 0.6), 2.5, true)
	for i in 4:
		var y := ctr.y - 30 + i * 20
		var half := sqrt(maxf(0.0, 40.0 * 40.0 - (y - ctr.y) * (y - ctr.y)))
		var pts := PackedVector2Array()
		for k in 9:
			var x := lerpf(ctr.x - half + 6, ctr.x + half - 6, k / 8.0)
			pts.append(Vector2(x, y + sin(x * 0.12 + i) * 1.8))
		c.draw_polyline(pts, Color(dark, 0.4), 1.6, true)
	c.draw_arc(ctr, 48, PI * 1.1, PI * 1.9, 20, Color(1, 1, 1, 0.3), 2.5, true)


## Cream paper card with a stitched edge.
func _paper(c: CanvasItem, r: Rect2, radius: int, shadow: bool, stitched: bool, fill: Color = PAPER) -> void:
	if shadow:
		_box(c, Rect2(r.position + Vector2(0, 7), r.size), radius, Color(0, 0, 0, 0.22), Color.TRANSPARENT, 0)
	_box(c, r, radius, fill, INK, 3)
	if stitched:
		_stitch(c, r.grow(-9), radius - 7, Color("c9a977"), 2.0, 7.0)


## Seed packet: paper with a coloured band and a crimped top edge.
func _packet(c: CanvasItem) -> void:
	_box(c, Rect2(4, 8, 120, 100), 10, Color(0, 0, 0, 0.16), Color.TRANSPARENT, 0)
	_box(c, Rect2(4, 4, 120, 100), 10, PAPER, INK, 3)
	c.draw_rect(Rect2(7, 14, 114, 12), Color("f2c94c"))
	c.draw_line(Vector2(7, 26), Vector2(121, 26), INK, 2.0)
	var x := 9.0
	while x < 119.0:
		c.draw_line(Vector2(x, 8), Vector2(x, 13), Color("c9a977"), 2.0)
		x += 5.0
	c.draw_line(Vector2(7, 14), Vector2(121, 14), Color("c9a977"), 1.5)


func _leaf(c: CanvasItem, fill: Color, line: Color) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		pts.append(Vector2(6 + t * 28, 30 - t * 20) + Vector2(-1, -1).normalized() * sin(t * PI) * 9.0)
	for i in 13:
		var t := 1.0 - i / 12.0
		pts.append(Vector2(6 + t * 28, 30 - t * 20) + Vector2(1, 1).normalized() * sin(t * PI) * 9.0)
	c.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	c.draw_polyline(pts, line, 2.5, true)
	c.draw_line(Vector2(8, 29), Vector2(32, 12), line, 1.8, true)


func _heart_shape(scale: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 48:
		var t := i * TAU / 48.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(Vector2(64, 60) + Vector2(x, y) * scale)
	return pts


## Red-and-white checked (gingham) heart with a stitched edge.
func _heart_patch(c: CanvasItem) -> void:
	c.draw_colored_polygon(_heart_shape(3.45), INK)
	var inner := _heart_shape(3.05)
	c.draw_colored_polygon(inner, Color("fff3ee"))
	# Checks: clip squares to the heart by testing their centre.
	var cell := 12.0
	for gy in 11:
		for gx in 11:
			var p := Vector2(gx, gy) * cell
			var ctr := p + Vector2(cell, cell) * 0.5
			if not Geometry2D.is_point_in_polygon(ctr, _heart_shape(2.75)):
				continue
			var red := (gx + gy) % 2 == 0
			c.draw_rect(Rect2(p, Vector2(cell, cell)), Color("e0533d") if red else Color(0.95, 0.55, 0.5, 0.55))
	var edge := _heart_shape(2.75)
	for i in edge.size():
		if i % 2 == 0:
			c.draw_line(edge[i], edge[(i + 1) % edge.size()], Color("fff3ee"), 2.4, true)
	var outline := _heart_shape(3.05)
	outline.append(outline[0])
	c.draw_polyline(outline, INK, 2.0, true)


## Play-test 21: the rubber stamp on a full basket, in every language of the
## game (stamp_full.png is the English one; UiKit.stamp_full picks).
const STAMPS := {"": "FULL", "_es": "LLENO", "_de": "VOLL", "_fr": "PLEIN", "_it": "PIENO", "_pt_BR": "CHEIO"}


func _paint_stamps() -> void:
	for suffix: String in STAMPS:
		var word: String = STAMPS[suffix]
		await _paint("stamp_full" + suffix, Vector2i(300, 170), func(c: CanvasItem) -> void:
			c.draw_set_transform(Vector2(150, 85), deg_to_rad(-9.0), Vector2.ONE)
			var red := Color(0.86, 0.2, 0.16, 0.95)
			_box(c, Rect2(-128, -58, 256, 116), 16, Color(1, 0.96, 0.92, 0.9), red, 9)
			_box(c, Rect2(-112, -42, 224, 84), 8, Color.TRANSPARENT, red, 3)
			var size := 86
			while size > 40 and _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 204.0:
				size -= 2
			var w := _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			c.draw_string(_font, Vector2(-w * 0.5, size * 0.35), word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, red)
			# Worn patches, like an uneven rubber stamp.
			for i in 26:
				var p := Vector2(fmod(i * 97.3, 240.0) - 120.0, fmod(i * 53.9, 100.0) - 50.0)
				c.draw_circle(p, 2.0 + fmod(i * 1.7, 2.5), Color(1, 0.96, 0.92, 0.9))
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE))


## "Sementeira" painted on a wooden sign (our own lettering and layout).
## Play-test 13: the game's new name, on one line, as large as the board allows.
func _logo(c: CanvasItem) -> void:
	_box(c, Rect2(14, 22, 692, 262), 34, Color(0, 0, 0, 0.25), Color.TRANSPARENT, 0)
	for i in 3:
		var r := Rect2(10, 8 + i * 86, 700, 92)
		_plank(c, r, 26, WOOD_L if i != 1 else WOOD, WOOD_D, 0)
	_box(c, Rect2(10, 8, 700, 264), 30, Color.TRANSPARENT, INK, 6)
	for p: Vector2 in [Vector2(40, 40), Vector2(680, 40), Vector2(40, 240), Vector2(680, 240)]:
		c.draw_circle(p, 8, INK)
		c.draw_circle(p - Vector2(1.5, 1.5), 4.5, Color("d9d9d9"))
	var text := "Sementeira"
	var size := 128
	while size > 60 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 590.0:
		size -= 2
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(360 - w * 0.5, 140.0 + size * 0.36)
	c.draw_string_outline(_font, pos + Vector2(0, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 16, INK)
	c.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 16, INK)
	# Cream, the whole word (its last three letters were gold until play-test 21).
	c.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("fff6e3"))
	# A sprout springing from the top of the word.
	c.draw_set_transform(Vector2(360 + w * 0.5 - 18, 140.0 - size * 0.42), -0.3, Vector2(1.5, 1.5))
	_leaf(c, LEAF, LEAF_D.darkened(0.3))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ================================================================ theme
func _tex(file: String, margin: Vector4, content: Vector4 = Vector4(-1, -1, -1, -1)) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(DIR + file + ".png")
	sb.texture_margin_left = margin.x
	sb.texture_margin_top = margin.y
	sb.texture_margin_right = margin.z
	sb.texture_margin_bottom = margin.w
	if content.x >= 0.0:
		sb.content_margin_left = content.x
		sb.content_margin_top = content.y
		sb.content_margin_right = content.z
		sb.content_margin_bottom = content.w
	return sb


func _button_styles(t: Theme, type: String, file: String, font_col: Color) -> void:
	var m := Vector4(30, 30, 30, 36)
	var normal := _tex(file, m, Vector4(20, 6, 20, 12))
	var hover := _tex(file, m, Vector4(20, 6, 20, 12))
	hover.modulate_color = Color(1.06, 1.06, 1.06)
	var pressed := _tex(file + "_pressed", m, Vector4(20, 10, 20, 8))
	var disabled := _tex("button_disabled", m, Vector4(20, 6, 20, 12))
	var empty := StyleBoxEmpty.new()
	t.set_stylebox("normal", type, normal)
	t.set_stylebox("hover", type, hover)
	t.set_stylebox("pressed", type, pressed)
	t.set_stylebox("disabled", type, disabled)
	t.set_stylebox("focus", type, empty)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, type, font_col)
	t.set_color("font_disabled_color", type, Color("8d8272"))
	t.set_font("font", type, _font)
	t.set_font_size("font_size", type, 24)


func _build_theme() -> void:
	var regular := FontVariation.new()
	regular.base_font = load("res://fonts/Baloo2.ttf")
	regular.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
	var t := Theme.new()
	t.default_font = regular
	t.default_font_size = 20
	# Ink on paper is the default; cream on wood for buttons.
	t.set_color("font_color", "Label", INK)
	t.set_type_variation("HeaderLabel", "Label")
	t.set_font("font", "HeaderLabel", _font)
	t.set_font_size("font_size", "HeaderLabel", 30)
	t.set_color("font_color", "HeaderLabel", INK)
	t.set_type_variation("NumberLabel", "Label")
	t.set_font("font", "NumberLabel", _font)
	t.set_font_size("font_size", "NumberLabel", 26)
	t.set_type_variation("WoodLabel", "Label")
	t.set_font("font", "WoodLabel", _font)
	t.set_color("font_color", "WoodLabel", PAPER)
	t.set_color("font_outline_color", "WoodLabel", INK)
	t.set_constant("outline_size", "WoodLabel", 6)
	t.set_type_variation("MutedLabel", "Label")
	t.set_color("font_color", "MutedLabel", Color("8a6f55"))
	t.set_font_size("font_size", "MutedLabel", 17)

	_button_styles(t, "Button", "button_wood", PAPER)
	t.set_type_variation("GreenButton", "Button")
	_button_styles(t, "GreenButton", "button_green", PAPER)
	t.set_type_variation("RedButton", "Button")
	_button_styles(t, "RedButton", "button_red", PAPER)
	for type in ["Button", "GreenButton", "RedButton"]:
		t.set_color("font_outline_color", type, INK)
		t.set_constant("outline_size", type, 5)
	# Small text button (Credits, Quit).
	t.set_type_variation("TextButton", "Button")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "TextButton", StyleBoxEmpty.new())
	t.set_font("font", "TextButton", _font)
	t.set_font_size("font_size", "TextButton", 22)
	t.set_color("font_color", "TextButton", PAPER)
	t.set_color("font_hover_color", "TextButton", Color("ffd23f"))
	t.set_color("font_pressed_color", "TextButton", Color("ffd23f"))
	t.set_color("font_outline_color", "TextButton", INK)
	t.set_constant("outline_size", "TextButton", 8)
	# Tabs.
	t.set_type_variation("TabButton", "Button")
	t.set_type_variation("TabButtonActive", "Button")
	for pair: Array in [["TabButton", "tab_wood", INK], ["TabButtonActive", "tab_wood_active", PAPER]]:
		var sb := _tex(pair[1], Vector4(20, 20, 20, 22), Vector4(10, 4, 10, 8))
		for state in ["normal", "hover", "pressed", "disabled"]:
			t.set_stylebox(state, pair[0], sb)
		t.set_stylebox("focus", pair[0], StyleBoxEmpty.new())
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			t.set_color(c, pair[0], pair[2])
		t.set_font("font", pair[0], _font)
		t.set_font_size("font_size", pair[0], 17)
		t.set_constant("outline_size", pair[0], 0)

	# Panels.
	t.set_stylebox("panel", "PanelContainer", _tex("card_paper", Vector4(44, 42, 44, 52), Vector4(22, 20, 22, 30)))
	for pair: Array in [["PlankPanel", "plank", Vector4(40, 24, 40, 30), Vector4(26, 8, 26, 16)],
			["TagPanel", "tag_paper", Vector4(18, 18, 18, 18), Vector4(14, 4, 12, 4)],
			["NotePanel", "note_paper", Vector4(24, 20, 30, 28), Vector4(18, 12, 20, 16)],
			["RowPanel", "row_paper", Vector4(20, 20, 20, 20), Vector4(12, 8, 12, 8)],
			["PacketPanel", "packet", Vector4(20, 34, 20, 20), Vector4(14, 32, 14, 16)],
			["FabricTab", "tab_fabric", Vector4(26, 22, 26, 26), Vector4(26, 4, 26, 10)],
			["SlotEmpty", "dashed_slot", Vector4(30, 30, 30, 30), Vector4(14, 14, 14, 14)],
			["DarkPanel", "dim_wood", Vector4(20, 20, 20, 20), Vector4(10, 6, 10, 6)]]:
		t.set_type_variation(pair[0], "PanelContainer")
		t.set_stylebox("panel", pair[0], _tex(pair[1], pair[2], pair[3]))

	# Text field (farm name).
	var field := _tex("field_paper", Vector4(16, 16, 16, 16), Vector4(14, 8, 14, 8))
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", field)
	t.set_stylebox("read_only", "LineEdit", field)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color("b59c7c"))
	t.set_color("selection_color", "LineEdit", Color(LEAF, 0.45))
	t.set_font("font", "LineEdit", _font)
	t.set_font_size("font_size", "LineEdit", 28)

	# Sliders.
	t.set_stylebox("slider", "HSlider", _tex("slider_track", Vector4(12, 0, 12, 0), Vector4(0, 12, 0, 12)))
	t.set_stylebox("grabber_area", "HSlider", _tex("slider_fill", Vector4(12, 0, 12, 0), Vector4(0, 12, 0, 12)))
	t.set_stylebox("grabber_area_highlight", "HSlider", _tex("slider_fill", Vector4(12, 0, 12, 0), Vector4(0, 12, 0, 12)))
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(icon, "HSlider", load(DIR + "slider_knob.png"))

	# Bars (info cards).
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("e2cfa6")
	bar_bg.set_corner_radius_all(8)
	bar_bg.border_color = INK
	bar_bg.set_border_width_all(2)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = LEAF
	bar_fill.set_corner_radius_all(8)
	bar_fill.border_color = INK
	bar_fill.set_border_width_all(2)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_color("font_color", "ProgressBar", INK)
	t.set_font("font", "ProgressBar", _font)
	t.set_font_size("font_size", "ProgressBar", 15)

	# Scroll bars: a slim ink line.
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(INK, 0.45)
	grab.set_corner_radius_all(4)
	grab.content_margin_left = 4
	grab.content_margin_right = 4
	var track := StyleBoxEmpty.new()
	track.content_margin_left = 4
	track.content_margin_right = 4
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, track)
		t.set_stylebox("grabber", type, grab)
		t.set_stylebox("grabber_highlight", type, grab)
		t.set_stylebox("grabber_pressed", type, grab)

	# Named colours, so code never hard-codes the palette.
	for pair: Array in [["wood", WOOD], ["wood_dark", WOOD_D], ["wood_light", WOOD_L], ["paper", PAPER], ["paper_dark", PAPER_D],
			["ink", INK], ["leaf", LEAF], ["leaf_dark", LEAF_D], ["tomato", TOMATO], ["muted", Color("8a6f55")], ["gold", Color("ffd23f")]]:
		t.set_color(pair[0], "Farm", pair[1])
	var err := ResourceSaver.save(t, DIR + "farm_theme.tres")
	print("farm_theme.tres saved: ", err == OK)
