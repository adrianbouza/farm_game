extends Control
## Virtual joystick drawn as a wooden wheel with a leaf knob. By default it
## floats (appears where the thumb lands); the "Joystick side" setting can fix
## it to the bottom left or right instead. Its zone is the whole screen
## except the HUD rectangles (v4, Section 2.3): a touch that starts on a HUD
## element never starts the joystick (HUD controls swallow their own presses,
## and `blocked_at` covers the gaps between them), and a touch that started on
## the joystick never presses a HUD button, because buttons only react to a
## press that began on them.

const RADIUS := 70.0
const WOOD := Color("dba865")
const WOOD_D := Color("a86b35")
const INK := Color("4a2e1a")
const LEAF := Color("6baf3c")

## Kept free by the HUD: (left, top, right, bottom) margins in canvas units.
var safe: Vector4 = Vector4.ZERO
## Screen rectangle of the toolbar (set by the HUD); the fixed-right wheel
## stands clear of it.
var toolbar: Rect2 = Rect2()
## Set by the HUD: returns true for a screen position on a HUD element.
var blocked_at: Callable = Callable()

var _active: bool = false
var _origin: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _engaged: bool = false     # true once the press is a drag, not a tap
var _press_ms: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ProfileManager.settings_changed.connect(queue_redraw)
	UiScale.layout_changed.connect(queue_redraw)


func mode() -> String:
	return String(ProfileManager.get_setting("joystick"))


## Centre of the wheel in the fixed modes.
func fixed_center() -> Vector2:
	var view := get_viewport_rect().size
	if mode() == "right":
		# The toolbar owns the bottom-right corner: the wheel stands to the
		# left of a toolbar column (portrait) or above a toolbar row.
		if toolbar.size.y > toolbar.size.x:
			return Vector2(toolbar.position.x - 106.0, view.y - 120.0 - safe.w)
		return Vector2(view.x - 120.0 - safe.z, (toolbar.position.y if toolbar.size.y > 0.0 else view.y - safe.w - 76.0) - 106.0)
	return Vector2(120.0 + safe.x, view.y - 120.0 - safe.w)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if blocked_at.is_valid() and blocked_at.call(event.position):
			return     # the touch started on a HUD element
		if mode() != "floating":
			if event.position.distance_to(fixed_center()) > RADIUS * 1.8:
				return     # outside the wheel: only a tap (info cards)
			_origin = fixed_center()
			_engaged = true
		else:
			_origin = event.position
			_engaged = false
		_active = true
		_knob = Vector2.ZERO
		_press_ms = Time.get_ticks_msec()
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		release()
	elif event is InputEventMouseMotion:
		# The thumb may drag outside the ring; the knob stays on its edge.
		_knob = ((event.position - _origin) / RADIUS).limit_length(1.0)
		# A quick, small press is a tap (info cards) and must not move the player.
		if not _engaged and (event.position.distance_to(_origin) >= Config.TAP_MAX_MOVE
				or Time.get_ticks_msec() - _press_ms > int(Config.TAP_MAX_TIME * 1000.0)):
			_engaged = true
		GameState.joystick_vector = _knob if _engaged and _knob.length() > 0.12 else Vector2.ZERO
		queue_redraw()


func is_active() -> bool:
	return _active


func release() -> void:
	_active = false
	_knob = Vector2.ZERO
	GameState.joystick_vector = Vector2.ZERO
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_PAUSED:
		_active = false
		GameState.joystick_vector = Vector2.ZERO


func _draw() -> void:
	var fixed := mode() != "floating"
	var shown := _active and (_engaged or Time.get_ticks_msec() - _press_ms > int(Config.TAP_MAX_TIME * 1000.0))
	if not shown and not fixed:
		return
	var c := _origin if shown else fixed_center()
	var alpha := 0.9 if shown else 0.5
	_wheel(c, alpha)
	_leaf_knob(c + (_knob if shown else Vector2.ZERO) * RADIUS, alpha)


## The ring: a wooden wheel with pegs, like a cart wheel seen from above.
func _wheel(c: Vector2, alpha: float) -> void:
	var ink := Color(INK, alpha)
	draw_circle(c, RADIUS - 6.0, Color(1, 0.96, 0.89, 0.16 * alpha))
	draw_arc(c, RADIUS, 0.0, TAU, 56, ink, 17.0, true)
	draw_arc(c, RADIUS, 0.0, TAU, 56, Color(WOOD, alpha), 11.0, true)
	draw_arc(c, RADIUS - 2.5, 0.0, TAU, 56, Color(WOOD_D, alpha * 0.6), 2.0, true)
	for i in 8:
		var dir := Vector2.from_angle(i * TAU / 8.0)
		draw_line(c + dir * (RADIUS - 5.0), c + dir * (RADIUS + 5.0), Color(WOOD_D, alpha), 3.0, true)
		draw_circle(c + dir * (RADIUS + 11.0), 6.5, ink)
		draw_circle(c + dir * (RADIUS + 11.0), 4.0, Color(WOOD, alpha))


func _leaf_knob(p: Vector2, alpha: float) -> void:
	var pts := PackedVector2Array()
	var axis := Vector2(1, -1).normalized()
	var side := Vector2(1, 1).normalized()
	for i in 17:
		var t := i / 16.0
		pts.append(p + axis * lerpf(-30.0, 30.0, t) + side * sin(t * PI) * 19.0)
	for i in 17:
		var t := 1.0 - i / 16.0
		pts.append(p + axis * lerpf(-30.0, 30.0, t) - side * sin(t * PI) * 19.0)
	draw_colored_polygon(pts, Color(LEAF, alpha))
	pts.append(pts[0])
	draw_polyline(pts, Color(INK, alpha), 4.0, true)
	draw_line(p - axis * 26.0, p + axis * 24.0, Color(INK, alpha * 0.8), 2.5, true)
	for k: float in [-10.0, 6.0]:
		draw_line(p + axis * k, p + axis * (k + 9.0) + side * 9.0, Color(INK, alpha * 0.6), 2.0, true)
		draw_line(p + axis * k, p + axis * (k + 9.0) - side * 9.0, Color(INK, alpha * 0.6), 2.0, true)
