class_name NeedArrows
extends Control
## v5 (6.2): small red arrows at the screen edge that point to the visible
## needs the camera does not show. Held needs get no arrow.

const MARGIN := 46.0
const SIZE := 15.0

var _points: Array = []         # [position, angle]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func count() -> int:
	return _points.size()


func _process(_delta: float) -> void:
	var before := _points.size()
	_points.clear()
	var director := FarmDirector.instance()
	var cam := get_viewport().get_camera_3d()
	if director != null and cam != null:
		var view := get_viewport_rect().size
		var inner := Rect2(Vector2(20, 20), view - Vector2(40, 40))
		var edge := Rect2(Vector2(MARGIN, MARGIN), view - Vector2(MARGIN, MARGIN) * 2.0)
		for n: FarmDirector.Need in director.visible_needs():
			if not is_instance_valid(n.node):
				continue
			var screen := cam.unproject_position(n.node.global_position + Vector3(0, 1.2, 0))
			if inner.has_point(screen):
				continue
			var p := Vector2(clampf(screen.x, edge.position.x, edge.end.x), clampf(screen.y, edge.position.y, edge.end.y))
			_points.append([p, (screen - view * 0.5).angle()])
	if before > 0 or not _points.is_empty():
		queue_redraw()


func _draw() -> void:
	var bounce := absf(sin(Time.get_ticks_msec() * 0.005)) * 5.0
	for e: Array in _points:
		var at: Vector2 = e[0]
		var angle: float = e[1]
		var dir := Vector2.from_angle(angle)
		var side := dir.orthogonal()
		at += dir * bounce
		var pts := PackedVector2Array([at + dir * SIZE, at - dir * SIZE * 0.6 + side * SIZE * 0.8, at - dir * SIZE * 0.2, at - dir * SIZE * 0.6 - side * SIZE * 0.8])
		draw_colored_polygon(pts, Color("ef5350"))
		pts.append(pts[0])
		draw_polyline(pts, UiKit.INK, 3.0, true)
