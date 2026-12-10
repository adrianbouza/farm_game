class_name UiIcons
extends RefCounted
## Hand-drawn style icons: flat colour fills with a thick ink outline, drawn
## with canvas calls so they stay sharp at any size.
## Kinds: barn, hammer, notebook, crate, truck, sack, close, back, dice, gear,
## play, trash, pencil, lock, plus, undo, check, hanger, home, heart.

const INK := Color("4a2e1a")


static func draw(c: CanvasItem, kind: String, center: Vector2, size: float, ink: Color = INK) -> void:
	var u := size / 64.0
	var w := maxf(2.0, 3.6 * u)
	match kind:
		"barn":
			_poly(c, center, u, w, [[-22, 24], [-22, -4], [-12, -20], [0, -27], [12, -20], [22, -4], [22, 24]], Color("e0533d"), ink)
			_poly(c, center, u, w, [[-8, 24], [-8, 4], [8, 4], [8, 24]], Color("fff6e3"), ink)
			_line(c, center, u, [-8, 4], [8, 24], w * 0.7, ink)
			_line(c, center, u, [8, 4], [-8, 24], w * 0.7, ink)
			_poly(c, center, u, w * 0.8, [[-5, -14], [5, -14], [5, -5], [-5, -5]], Color("fff6e3"), ink)
		"hammer":
			_rot_rect(c, center, u, w, Vector2(2, 8), Vector2(9, 40), -0.7, Color("dba865"), ink)
			_rot_rect(c, center, u, w, Vector2(-9, -11), Vector2(36, 16), -0.7, Color("b8bcc4"), ink)
		"notebook":
			_poly(c, center, u, w, [[-18, -24], [20, -24], [20, 24], [-18, 24]], Color("6baf3c"), ink)
			_poly(c, center, u, w * 0.8, [[-8, -14], [12, -14], [12, -2], [-8, -2]], Color("fff6e3"), ink)
			for y: float in [-16.0, -4.0, 8.0, 20.0]:
				c.draw_circle(center + Vector2(-18, y) * u, 4.2 * u, ink)
				c.draw_circle(center + Vector2(-18, y) * u, 2.0 * u, Color("fff6e3"))
			_line(c, center, u, [-6, 8], [12, 8], w * 0.7, ink)
			_line(c, center, u, [-6, 16], [6, 16], w * 0.7, ink)
		"clipboard":
			_poly(c, center, u, w, [[-19, -20], [19, -20], [19, 26], [-19, 26]], Color("dba865"), ink)
			_poly(c, center, u, w * 0.8, [[-13, -12], [13, -12], [13, 20], [-13, 20]], Color("fff6e3"), ink)
			_poly(c, center, u, w * 0.8, [[-8, -27], [8, -27], [8, -16], [-8, -16]], Color("b8bcc4"), ink)
			for y: float in [-3.0, 5.0, 13.0]:
				c.draw_circle(center + Vector2(-7, y) * u, 2.6 * u, Color("6baf3c"))
				_line(c, center, u, [-2, y], [9, y], w * 0.6, ink)
		"crate":
			_poly(c, center, u, w, [[-24, -16], [24, -16], [24, 22], [-24, 22]], Color("dba865"), ink)
			_poly(c, center, u, w, [[-27, -24], [27, -24], [27, -12], [-27, -12]], Color("c98a4b"), ink)
			_line(c, center, u, [-24, 4], [24, 4], w * 0.8, ink)
			_line(c, center, u, [-8, -12], [-8, 22], w * 0.8, ink)
			_line(c, center, u, [8, -12], [8, 22], w * 0.8, ink)
		"truck":
			_poly(c, center, u, w, [[-27, -16], [6, -16], [6, 12], [-27, 12]], Color("6baf3c"), ink)
			_poly(c, center, u, w, [[6, -6], [18, -6], [27, 3], [27, 12], [6, 12]], Color("ffd23f"), ink)
			_poly(c, center, u, w * 0.7, [[10, -2], [17, -2], [22, 3], [10, 3]], Color("dff1fb"), ink)
			for x: float in [-15.0, 16.0]:
				c.draw_circle(center + Vector2(x, 15) * u, 8.5 * u, ink)
				c.draw_circle(center + Vector2(x, 15) * u, 3.6 * u, Color("fff6e3"))
		"sack":
			_poly(c, center, u, w, [[-7, -16], [7, -16], [20, 4], [18, 20], [0, 25], [-18, 20], [-20, 4]], Color("dba865"), ink)
			_poly(c, center, u, w, [[-10, -27], [0, -23], [10, -27], [7, -16], [-7, -16]], Color("c98a4b"), ink)
			c.draw_circle(center + Vector2(0, 7) * u, 10.5 * u, ink)
			c.draw_circle(center + Vector2(0, 7) * u, 7.5 * u, Color("ffd23f"))
			_line(c, center, u, [0, 2], [0, 12], w * 0.7, ink)
		"close":
			for col: Array in [[ink, 2.6], [Color("fff6e3"), 1.3]]:
				_line(c, center, u, [-13, -13], [13, 13], w * float(col[1]), col[0])
				_line(c, center, u, [-13, 13], [13, -13], w * float(col[1]), col[0])
		"back":
			_poly(c, center, u, w, [[-24, 0], [-2, -22], [-2, -9], [24, -9], [24, 9], [-2, 9], [-2, 22]], Color("fff6e3"), ink)
		"play", "next":
			_poly(c, center, u, w, [[-14, -22], [22, 0], [-14, 22]], Color("fff6e3"), ink)
		"prev":
			_poly(c, center, u, w, [[14, -22], [-22, 0], [14, 22]], Color("fff6e3"), ink)
		"dice":
			_rot_rect(c, center, u, w, Vector2(0, 0), Vector2(40, 40), 0.25, Color("fff6e3"), ink)
			for p: Array in [[-9, -9], [9, 9], [0, 0], [-9, 9], [9, -9]]:
				c.draw_circle(center + Vector2(p[0], p[1]).rotated(0.25) * u, 3.6 * u, ink)
		"gear":
			for i in 8:
				c.draw_set_transform(center, i * TAU / 8.0, Vector2.ONE)
				c.draw_rect(Rect2(-6.5 * u, -26 * u, 13 * u, 14 * u), ink)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			c.draw_circle(center, 19 * u, ink)
			c.draw_circle(center, 15 * u, Color("b8bcc4"))
			c.draw_circle(center, 8 * u, ink)
			c.draw_circle(center, 4.5 * u, Color("fff6e3"))
		"trash":
			_poly(c, center, u, w, [[-16, -12], [16, -12], [12, 24], [-12, 24]], Color("fff6e3"), ink)
			_poly(c, center, u, w, [[-21, -20], [21, -20], [21, -12], [-21, -12]], Color("fff6e3"), ink)
			_poly(c, center, u, w * 0.8, [[-7, -26], [7, -26], [7, -20], [-7, -20]], Color("fff6e3"), ink)
			for x: float in [-6.0, 6.0]:
				_line(c, center, u, [x, -4], [x, 16], w * 0.7, ink)
		"pencil":
			_rot_rect(c, center, u, w, Vector2(3, -3), Vector2(12, 38), 0.78, Color("ffd23f"), ink)
			_poly(c, center, u, w, [[-22, 22], [-18, 9], [-9, 18]], Color("fff6e3"), ink)
		"lock":
			c.draw_arc(center + Vector2(0, -8) * u, 12 * u, PI, TAU, 16, ink, w * 2.2, true)
			c.draw_arc(center + Vector2(0, -8) * u, 12 * u, PI, TAU, 16, Color("b8bcc4"), w * 0.9, true)
			_poly(c, center, u, w, [[-19, -6], [19, -6], [19, 24], [-19, 24]], Color("ffd23f"), ink)
			c.draw_circle(center + Vector2(0, 7) * u, 5 * u, ink)
			_line(c, center, u, [0, 8], [0, 16], w, ink)
		"plus":
			for col: Array in [[ink, 2.8], [Color("fff6e3"), 1.4]]:
				_line(c, center, u, [-17, 0], [17, 0], w * float(col[1]), col[0])
				_line(c, center, u, [0, -17], [0, 17], w * float(col[1]), col[0])
		"undo":
			c.draw_arc(center + Vector2(2, 3) * u, 16 * u, -PI * 0.5, PI * 0.9, 20, ink, w * 2.3, true)
			c.draw_arc(center + Vector2(2, 3) * u, 16 * u, -PI * 0.5, PI * 0.9, 20, Color("fff6e3"), w * 1.0, true)
			_poly(c, center, u, w, [[-18, -13], [2, -27], [2, 1]], Color("fff6e3"), ink)
		"check":
			for col: Array in [[ink, 2.8], [Color("fff6e3"), 1.4]]:
				_line(c, center, u, [-18, 2], [-5, 15], w * float(col[1]), col[0])
				_line(c, center, u, [-5, 15], [19, -14], w * float(col[1]), col[0])
		"hanger":
			_poly(c, center, u, w, [[0, -8], [26, 14], [-26, 14]], Color("dba865"), ink)
			c.draw_arc(center + Vector2(0, -16) * u, 7 * u, -PI * 0.9, PI * 0.5, 12, ink, w, true)
		"home":
			_poly(c, center, u, w, [[-18, 24], [-18, -2], [18, -2], [18, 24]], Color("fff6e3"), ink)
			_poly(c, center, u, w, [[-26, 0], [0, -24], [26, 0]], Color("e0533d"), ink)
			_poly(c, center, u, w * 0.8, [[-5, 24], [-5, 8], [5, 8], [5, 24]], Color("dba865"), ink)
		"help":
			# Play-test 8: the guide's "?" (a speech bubble with a question mark).
			_poly(c, center, u, w, [[-22, -20], [22, -20], [22, 12], [2, 12], [-10, 24], [-8, 12], [-22, 12]], Color("fff6e3"), ink)
			c.draw_arc(center + Vector2(0, -7) * u, 7.5 * u, PI, TAU + PI * 0.45, 14, ink, w * 1.15, true)
			_line(c, center, u, [3, 0], [0, 3], w * 1.15, ink)
			c.draw_circle(center + Vector2(0, 7.5) * u, 2.6 * u, ink)
		"heart":
			var tex := UiKit.tex("heart_patch")
			if tex != null:
				c.draw_texture_rect(tex, Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size)), false)


static func _pts(center: Vector2, u: float, raw: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p: Array in raw:
		pts.append(center + Vector2(p[0], p[1]) * u)
	return pts


static func _poly(c: CanvasItem, center: Vector2, u: float, w: float, raw: Array, fill: Color, ink: Color) -> void:
	var pts := _pts(center, u, raw)
	c.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	c.draw_polyline(pts, ink, w, true)
	for p in pts:
		c.draw_circle(p, w * 0.5, ink)      # rounded corners, like a marker


static func _line(c: CanvasItem, center: Vector2, u: float, a: Array, b: Array, w: float, col: Color) -> void:
	var pa := center + Vector2(a[0], a[1]) * u
	var pb := center + Vector2(b[0], b[1]) * u
	c.draw_line(pa, pb, col, w, true)
	c.draw_circle(pa, w * 0.5, col)
	c.draw_circle(pb, w * 0.5, col)


static func _rot_rect(c: CanvasItem, center: Vector2, u: float, w: float, pos: Vector2, size: Vector2, angle: float, fill: Color, ink: Color) -> void:
	var raw: Array = []
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var p := pos + (corner * size).rotated(angle)
		raw.append([p.x, p.y])
	_poly(c, center, u, w, raw, fill, ink)
