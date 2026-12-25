extends Node
## Dev tool: paints the farm illustration behind the loading screen,
## res://ui/theme/loading_bg.png. The same file is the engine's boot splash
## (project.godot, application/boot_splash/image), so the first frame of the
## app already looks like the game (v5, Section 10.3).
## Needs a window, not --headless:
##   godot --path . res://devtools/build_loading_bg.tscn
##   godot --headless --path . --import
##
## The picture is square. A phone held upright shows its middle column, a
## screen on its side its middle band, so everything that matters is painted
## in the middle; the edges are only sky, hills and field rows.

const OUT := "res://ui/theme/loading_bg.png"
const SIZE := 1536
const HORIZON := 760.0

const SKY_TOP := Color("7cc6f2")
const SKY_LOW := Color("d6f1ff")
const SUN := Color("ffe680")
const HILL_FAR := Color("7fc24f")
const HILL_MID := Color("8ccb55")
const GROUND := Color("a8dc6a")
const GROUND_DARK := Color("6fb043")
const SOIL := Color("b9824a")
const SOIL_DARK := Color("9a6a3a")
const PATH := Color("f6c77e")
const INK := Color("4a2e1a")
## Play-test 24: the barn of the game as it is now, concrete blocks under
## uralita with a galvanised sliding door (ModelsV2's colours).
const BLOCK := Color("c6beb3")
const BLOCK_DARK := Color("9c9489")
const BLOCK_LIGHT := Color("ddd8ce")
const URALITA := Color("bcbeb6")
const URALITA_DARK := Color("9fa299")
const GALV := Color("969c9c")
const GALV_DARK := Color("7f8686")
const GALV_LIGHT := Color("c3c8c8")
const GALV_TRACK := Color("6b7275")
const ROOF := Color("7a4a2e")
const PAPER := Color("fff6e3")
const LEAF := Color("6baf3c")
const LEAF_DARK := Color("4f8a2a")
const CARROT := Color("f28c28")
const GRANITE := Color("d3ccbe")
const GRANITE_DARK := Color("a89f90")
const SLAT := Color("9a6238")
const SLAT_DARK := Color("6e4326")
const TILE := Color("cf6a40")
const TILE_DARK := Color("a94e2d")


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = false
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var c := Control.new()
	c.size = Vector2(SIZE, SIZE)
	c.draw.connect(func() -> void: _paint(c))
	vp.add_child(c)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var err := img.save_png(OUT)
	print("loading background painted: ", err == OK, " ", img.get_size())
	get_tree().quit()


func _paint(c: CanvasItem) -> void:
	var s := float(SIZE)
	# Sky.
	c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s, 0), Vector2(s, HORIZON + 40.0), Vector2(0, HORIZON + 40.0)]),
		PackedColorArray([SKY_TOP, SKY_TOP, SKY_LOW, SKY_LOW]))
	# Sun with two soft rings.
	var sun := Vector2(1010, 470)
	c.draw_circle(sun, 150, Color(SUN, 0.18))
	c.draw_circle(sun, 112, Color(SUN, 0.3))
	c.draw_circle(sun, 78, SUN)
	# Clouds.
	for cloud: Array in [[Vector2(470, 420), 1.0], [Vector2(1180, 300), 0.8], [Vector2(170, 250), 0.9], [Vector2(820, 180), 0.7], [Vector2(1420, 520), 0.75]]:
		_cloud(c, cloud[0], cloud[1])
	# Hills, far to near.
	_hill(c, HORIZON - 120.0, 70.0, 0.0042, 0.6, HILL_FAR)
	_hill(c, HORIZON - 50.0, 50.0, 0.0061, 2.1, HILL_MID)
	# Trees on the middle hill.
	for t: Array in [[250, 0.9], [395, 1.15], [1175, 0.95], [1310, 1.25], [1450, 0.9], [90, 1.1]]:
		var x := float(t[0])
		_tree(c, Vector2(x, _hill_y(x, HORIZON - 50.0, 50.0, 0.0061, 2.1) + 14.0), t[1])
	_barn(c, Vector2(585, HORIZON - 36.0))
	_cruceiro(c, Vector2(815, HORIZON - 40.0))
	# The near ground.
	_hill(c, HORIZON + 26.0, 22.0, 0.0035, 4.0, GROUND)
	# A path from the barn towards the viewer.
	var path := PackedVector2Array()
	var back := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		var y := lerpf(HORIZON + 30.0, s, t)
		var x := 640.0 + sin(t * 2.6) * 110.0 + t * 130.0
		var half := lerpf(16.0, 150.0, t * t)
		path.append(Vector2(x - half, y))
		back.append(Vector2(x + half, y))
	back.reverse()
	path.append_array(back)
	c.draw_colored_polygon(path, PATH)
	# Field rows on both sides of the path.
	_field(c, Rect2(40, HORIZON + 150.0, 520, 560), -0.22)
	_field(c, Rect2(1010, HORIZON + 196.0, 500, 514), 0.2)
	# A fence along the far edge of the fields.
	_fence(c, Vector2(20, HORIZON + 120.0), Vector2(560, HORIZON + 96.0))
	_fence(c, Vector2(960, HORIZON + 104.0), Vector2(1516, HORIZON + 134.0))
	# Play-test 18: the hórreo, on the near ground right of the path, in front
	# of the fence (beside the logo and the farmer, on a screen held either way).
	_horreo(c, Vector2(1005, HORIZON + 150.0), 1.2)
	# Grass tufts.
	for g: Vector2 in [Vector2(700, 1010), Vector2(880, 1180), Vector2(620, 1330), Vector2(850, 960), Vector2(760, 1440), Vector2(590, 900)]:
		for k in 3:
			c.draw_line(g + Vector2(k * 9 - 9, 0), g + Vector2(k * 13 - 13, -22), GROUND_DARK, 5.0, true)


func _hill_y(x: float, base: float, amp: float, freq: float, phase: float) -> float:
	return base - sin(x * freq + phase) * amp - sin(x * freq * 2.3 + phase * 1.7) * amp * 0.35


func _hill(c: CanvasItem, base: float, amp: float, freq: float, phase: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 65:
		var x := SIZE * i / 64.0
		pts.append(Vector2(x, _hill_y(x, base, amp, freq, phase)))
	pts.append(Vector2(SIZE, SIZE))
	pts.append(Vector2(0, SIZE))
	c.draw_colored_polygon(pts, color)


func _cloud(c: CanvasItem, at: Vector2, k: float) -> void:
	for blob: Array in [[Vector2(-70, 8), 42.0], [Vector2(-22, -14), 58.0], [Vector2(40, -4), 50.0], [Vector2(88, 12), 36.0]]:
		c.draw_circle(at + (blob[0] as Vector2) * k, float(blob[1]) * k, Color(1, 1, 1, 0.92))
	c.draw_rect(Rect2(at + Vector2(-82, 6) * k, Vector2(180, 40) * k), Color(1, 1, 1, 0.92))


func _tree(c: CanvasItem, foot: Vector2, k: float) -> void:
	c.draw_rect(Rect2(foot + Vector2(-9, -62) * k, Vector2(18, 66) * k), ROOF)
	c.draw_circle(foot + Vector2(0, -104) * k, 60 * k, LEAF_DARK)
	c.draw_circle(foot + Vector2(-14, -116) * k, 46 * k, LEAF)
	c.draw_circle(foot + Vector2(18, -92) * k, 30 * k, LEAF)


## The barn, seen from its long side: a wall of unrendered concrete blocks in
## running bond between concrete pillars, a low roof of uralita with its ribs
## down the slope, and the galvanised door hanging from its track, slid a
## little way open. (Until play-test 24 this was a red barn of boards.)
func _barn(c: CanvasItem, foot: Vector2) -> void:
	var w := 300.0
	var h := 122.0
	var left := foot.x - w * 0.5
	var top := foot.y - h
	c.draw_rect(Rect2(left, top, w, h), BLOCK)
	# Blocks: seven courses, each joint over the middle of the block below.
	var courses := 7
	var course := h / courses
	var length := course * 2.1
	for i in courses:
		var y := top + course * i
		if i > 0:
			c.draw_line(Vector2(left, y), Vector2(left + w, y), BLOCK_DARK, 2.5, true)
		var x := left + (length * 0.5 if i % 2 == 1 else length)
		while x < left + w - 4.0:
			c.draw_line(Vector2(x, y), Vector2(x, y + course), BLOCK_DARK, 2.5, true)
			x += length
	# Damp at the foot of the wall, concrete pillars and the beam under the roof.
	c.draw_rect(Rect2(left, foot.y - 9.0, w, 9.0), BLOCK_DARK)
	for u: float in [0.0, 1.0]:
		c.draw_rect(Rect2(left + (w - 18.0) * u, top, 18.0, h), BLOCK_LIGHT)
	c.draw_rect(Rect2(left, top, w, 12.0), BLOCK_LIGHT)
	c.draw_rect(Rect2(left, top + 12.0, w, 5.0), Color(BLOCK_DARK, 0.6))
	# A small window in each half of the wall.
	for x: float in [left + 32.0, left + w - 70.0]:
		c.draw_rect(Rect2(x - 4.0, top + 34.0, 46.0, 34.0), BLOCK_LIGHT)
		c.draw_rect(Rect2(x, top + 38.0, 38.0, 26.0), INK.lightened(0.18))
		c.draw_line(Vector2(x + 19.0, top + 38.0), Vector2(x + 19.0, top + 64.0), BLOCK_LIGHT, 3.0, true)
	# The doorway and its sliding door of ribbed galvanised sheet.
	var door := Rect2(foot.x - 58.0, foot.y - 92.0, 92.0, 92.0)
	c.draw_rect(door, INK.lightened(0.12))
	var leaf := Rect2(door.position + Vector2(26.0, 0), door.size)
	c.draw_rect(leaf, GALV)
	var rib := leaf.position.x + 9.0
	while rib < leaf.end.x - 4.0:
		c.draw_line(Vector2(rib, leaf.position.y + 4.0), Vector2(rib, leaf.end.y - 4.0), GALV_DARK, 3.0, true)
		rib += 9.0
	c.draw_rect(leaf.grow(-2.5), GALV_LIGHT, false, 5.0)
	c.draw_line(Vector2(leaf.position.x, leaf.get_center().y), Vector2(leaf.end.x, leaf.get_center().y), GALV_LIGHT, 5.0, true)
	c.draw_line(Vector2(door.position.x - 10.0, door.position.y - 5.0), Vector2(leaf.end.x + 10.0, door.position.y - 5.0), GALV_TRACK, 7.0, true)
	for x: float in [leaf.position.x + 14.0, leaf.end.x - 14.0]:
		c.draw_circle(Vector2(x, door.position.y - 5.0), 5.0, GALV_LIGHT)
	# The roof: one slope of uralita, ribs from the ridge to the eave, the
	# line where two rows of sheets overlap, a ridge cap and the eave's edge.
	var eave := top + 6.0
	var ridge := top - 66.0
	var roof := PackedVector2Array([Vector2(left - 18.0, eave), Vector2(left - 4.0, ridge), Vector2(left + w + 4.0, ridge), Vector2(left + w + 18.0, eave)])
	c.draw_colored_polygon(roof, URALITA)
	var ribs := 30
	for i in range(1, ribs):
		var t := float(i) / ribs
		c.draw_line(roof[1].lerp(roof[2], t), roof[0].lerp(roof[3], t), URALITA_DARK, 2.5, true)
	c.draw_line(roof[1].lerp(roof[0], 0.52), roof[2].lerp(roof[3], 0.52), URALITA_DARK, 4.0, true)
	c.draw_line(roof[1], roof[2], URALITA.lightened(0.25), 9.0, true)
	c.draw_line(roof[0] + Vector2(0, 2), roof[3] + Vector2(0, 2), URALITA_DARK, 6.0, true)


## A Galician hórreo seen from its long side: three granite legs under their
## rat stones, a granite sole, slats between granite posts, a tiled roof, the
## cross on one gable and the finial on the other. `k` scales it (1 = 200 wide).
func _horreo(c: CanvasItem, foot: Vector2, k: float) -> void:
	var w := 200.0 * k
	var leg_h := 46.0 * k
	var body_h := 62.0 * k
	var left := foot.x - w * 0.5
	# Its shadow on the grass.
	c.draw_colored_polygon(_oval(foot + Vector2(6, 4) * k, Vector2(w * 0.56, 12.0 * k)), Color(GROUND_DARK, 0.55))
	# Legs, wider at the foot, each under its round stone.
	for i in 3:
		var x := left + w * (0.14 + 0.36 * i)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x - 12 * k, foot.y), Vector2(x - 8 * k, foot.y - leg_h),
			Vector2(x + 8 * k, foot.y - leg_h), Vector2(x + 12 * k, foot.y)]), GRANITE_DARK)
		c.draw_colored_polygon(_oval(Vector2(x, foot.y - leg_h - 4 * k), Vector2(23, 7) * k), GRANITE)
	# The sole.
	var sole_y := foot.y - leg_h - 20.0 * k
	c.draw_rect(Rect2(left - 5 * k, sole_y, w + 10 * k, 12 * k), GRANITE)
	# The chamber: slats with gaps, granite posts and a granite beam over them.
	var top := sole_y - body_h
	c.draw_rect(Rect2(left + 4 * k, top, w - 8 * k, body_h), SLAT_DARK)
	var n := 17
	for i in n:
		var x := left + 6 * k + (w - 12 * k) * (i + 0.5) / n
		c.draw_rect(Rect2(x - 3.6 * k, top + 4 * k, 7.2 * k, body_h - 8 * k), SLAT)
	for u: float in [0.0, 0.5, 1.0]:
		c.draw_rect(Rect2(left + (w - 14 * k) * u, top, 14 * k, body_h), GRANITE)
	# The door, in the middle of the first bay.
	c.draw_rect(Rect2(left + w * 0.2, top + 10 * k, 26 * k, body_h - 10 * k), SLAT_DARK)
	c.draw_rect(Rect2(left + w * 0.2 + 3 * k, top + 13 * k, 20 * k, body_h - 16 * k), SLAT.darkened(0.12))
	c.draw_rect(Rect2(left - 3 * k, top - 8 * k, w + 6 * k, 10 * k), GRANITE_DARK)
	# The roof: tiles in rows, a ridge, eaves past both ends.
	var eave := top - 6 * k
	var ridge := eave - 44 * k
	var roof := PackedVector2Array([Vector2(left - 16 * k, eave), Vector2(left - 2 * k, ridge), Vector2(left + w + 2 * k, ridge), Vector2(left + w + 16 * k, eave)])
	c.draw_colored_polygon(roof, TILE)
	for row in range(1, 4):
		var t := row / 4.0
		c.draw_line(Vector2(left - 16 * k + 14 * k * (1.0 - t), lerpf(ridge, eave, t)), Vector2(left + w + 16 * k - 14 * k * (1.0 - t), lerpf(ridge, eave, t)), TILE_DARK, 3.0 * k, true)
	c.draw_line(roof[1], roof[2], TILE_DARK, 7.0 * k, true)
	c.draw_line(roof[0] + Vector2(0, 2 * k), roof[3] + Vector2(0, 2 * k), TILE_DARK, 5.0 * k, true)
	# The cross and the finial.
	var cross := Vector2(left + 2 * k, ridge)
	c.draw_rect(Rect2(cross + Vector2(-4, -40) * k, Vector2(8, 40) * k), GRANITE)
	c.draw_rect(Rect2(cross + Vector2(-13, -31) * k, Vector2(26, 8) * k), GRANITE)
	var fin := Vector2(left + w - 2 * k, ridge)
	c.draw_rect(Rect2(fin + Vector2(-7, -9) * k, Vector2(14, 9) * k), GRANITE)
	c.draw_colored_polygon(PackedVector2Array([fin + Vector2(-7, -9) * k, fin + Vector2(0, -36) * k, fin + Vector2(7, -9) * k]), GRANITE)
	c.draw_circle(fin + Vector2(0, -38) * k, 4.5 * k, GRANITE)


func _oval(at: Vector2, half: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(at + Vector2(cos(a) * half.x, sin(a) * half.y))
	return pts


## Play-test 22: a cruceiro on the hill, where the windmill was: three granite
## steps, a slender shaft, its capital and the cross.
func _cruceiro(c: CanvasItem, foot: Vector2) -> void:
	for i in 3:
		var half := 62.0 - i * 16.0
		var y := -i * 16.0
		c.draw_rect(Rect2(foot + Vector2(-half, y - 16.0), Vector2(half * 2.0, 16.0)), GRANITE if i % 2 == 0 else GRANITE.lightened(0.12))
		c.draw_rect(Rect2(foot + Vector2(-half, y - 4.0), Vector2(half * 2.0, 4.0)), GRANITE_DARK)
	c.draw_rect(Rect2(foot + Vector2(-17, -74), Vector2(34, 26)), GRANITE)
	c.draw_colored_polygon(PackedVector2Array([foot + Vector2(-10, -74), foot + Vector2(-7, -178), foot + Vector2(7, -178), foot + Vector2(10, -74)]), GRANITE.lightened(0.1))
	c.draw_colored_polygon(PackedVector2Array([foot + Vector2(3, -74), foot + Vector2(3, -178), foot + Vector2(7, -178), foot + Vector2(10, -74)]), GRANITE_DARK)
	c.draw_colored_polygon(PackedVector2Array([foot + Vector2(-8, -178), foot + Vector2(-19, -196), foot + Vector2(19, -196), foot + Vector2(8, -178)]), GRANITE)
	c.draw_rect(Rect2(foot + Vector2(-21, -202), Vector2(42, 6)), GRANITE_DARK)
	c.draw_rect(Rect2(foot + Vector2(-7, -272), Vector2(14, 70)), GRANITE.lightened(0.1))
	c.draw_rect(Rect2(foot + Vector2(-32, -254), Vector2(64, 14)), GRANITE.lightened(0.1))
	c.draw_rect(Rect2(foot + Vector2(3, -272), Vector2(4, 70)), GRANITE_DARK)
	c.draw_rect(Rect2(foot + Vector2(-32, -243), Vector2(64, 3)), GRANITE_DARK)
	for at: Vector2 in [Vector2(-40, -8), Vector2(22, -22), Vector2(-12, -40)]:
		c.draw_circle(foot + at, 5.0, Color("d6c25a"))


func _field(c: CanvasItem, r: Rect2, lean: float) -> void:
	var rows := 5
	for i in rows:
		var t0 := float(i) / rows
		var y0 := r.position.y + r.size.y * t0 * t0
		var y1 := r.position.y + r.size.y * (float(i + 1) / rows) * (float(i + 1) / rows) - 14.0
		var shift0 := lean * (y0 - r.position.y)
		var shift1 := lean * (y1 - r.position.y)
		var grow := 1.0 + t0 * 0.35
		var quad := PackedVector2Array([
			Vector2(r.position.x + shift0, y0), Vector2(r.end.x + shift0 + (r.size.x * (grow - 1.0)) * signf(lean), y0),
			Vector2(r.end.x + shift1 + (r.size.x * (grow - 1.0)) * signf(lean), y1), Vector2(r.position.x + shift1, y1)])
		c.draw_colored_polygon(quad, SOIL if i % 2 == 0 else SOIL_DARK)
		# Carrot tops along the row.
		var n := 6
		for k in n:
			var u := (k + 0.5) / n
			var at := quad[0].lerp(quad[1], u).lerp(quad[3].lerp(quad[2], u), 0.45)
			var k2 := 0.7 + t0 * 0.9
			c.draw_circle(at + Vector2(0, 6) * k2, 9 * k2, CARROT)
			for leaf in 3:
				c.draw_line(at, at + Vector2((leaf - 1) * 12, -26) * k2, LEAF_DARK, 6.0 * k2, true)


func _fence(c: CanvasItem, from: Vector2, to: Vector2) -> void:
	var posts := 9
	for rail: float in [-34.0, -14.0]:
		c.draw_line(from + Vector2(0, rail), to + Vector2(0, rail), PAPER.darkened(0.12), 7.0, true)
	for i in posts:
		var p := from.lerp(to, float(i) / (posts - 1))
		c.draw_rect(Rect2(p + Vector2(-6, -46), Vector2(12, 50)), PAPER)
