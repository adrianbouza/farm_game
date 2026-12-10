extends Control
## Virtual joystick. It floats: it appears where the thumb lands and goes
## when it lifts. Play-test 13: drawn as clear glass (a faint disc, a thin
## light ring and a frosted knob) so the farm shows through it; the "Joystick
## side" setting is gone. Its zone is the whole screen except the HUD
## rectangles (v4, Section 2.3): a touch that starts on a HUD element never
## starts the joystick (HUD controls swallow their own presses, and
## `blocked_at` covers the gaps between them), and a touch that started on the
## joystick never presses a HUD button, because buttons only react to a press
## that began on them.

const RADIUS := 70.0
const KNOB := 26.0
const GLASS := Color(1.0, 1.0, 1.0)
const SHADE := Color(0.16, 0.12, 0.08)

## Kept free by the HUD: (left, top, right, bottom) margins in canvas units.
var safe: Vector4 = Vector4.ZERO
## Screen rectangle of the toolbar (set by the HUD).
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
	UiScale.layout_changed.connect(queue_redraw)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if blocked_at.is_valid() and blocked_at.call(event.position):
			return     # the touch started on a HUD element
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
	var shown := _active and (_engaged or Time.get_ticks_msec() - _press_ms > int(Config.TAP_MAX_TIME * 1000.0))
	if not shown:
		return
	_ring(_origin)
	_glass_knob(_origin + _knob * (RADIUS - KNOB * 0.5))


## The base: a faint glass disc with a thin bright rim and a soft dark edge,
## readable on light soil and on dark grass alike.
func _ring(c: Vector2) -> void:
	draw_circle(c, RADIUS, Color(GLASS, 0.10))
	draw_arc(c, RADIUS + 1.5, 0.0, TAU, 64, Color(SHADE, 0.18), 3.0, true)
	draw_arc(c, RADIUS - 1.0, 0.0, TAU, 64, Color(GLASS, 0.55), 2.5, true)
	draw_arc(c, RADIUS * 0.55, 0.0, TAU, 48, Color(GLASS, 0.18), 1.5, true)


## The knob: frosted glass with a highlight, a little more solid than the base.
func _glass_knob(p: Vector2) -> void:
	draw_circle(p + Vector2(0, 3), KNOB, Color(SHADE, 0.12))
	draw_circle(p, KNOB, Color(GLASS, 0.34))
	draw_arc(p, KNOB, 0.0, TAU, 40, Color(GLASS, 0.8), 2.5, true)
	draw_arc(p, KNOB * 0.62, deg_to_rad(200.0), deg_to_rad(280.0), 16, Color(GLASS, 0.75), 3.0, true)
