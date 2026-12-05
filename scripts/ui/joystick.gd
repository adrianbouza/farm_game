extends Control
## Floating virtual joystick: appears where the thumb (or mouse) lands,
## translucent white ring + knob, hidden when not touching.

const RADIUS := 70.0

var _active: bool = false
var _origin: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_active = true
		_origin = event.position
		_knob = Vector2.ZERO
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		release()
	elif event is InputEventMouseMotion:
		# The thumb may drag outside the ring; the knob stays on its edge.
		_knob = ((event.position - _origin) / RADIUS).limit_length(1.0)
		GameState.joystick_vector = _knob if _knob.length() > 0.12 else Vector2.ZERO
		queue_redraw()


func release() -> void:
	_active = false
	_knob = Vector2.ZERO
	GameState.joystick_vector = Vector2.ZERO
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		_active = false
		GameState.joystick_vector = Vector2.ZERO


func _draw() -> void:
	if not _active:
		return
	draw_circle(_origin, RADIUS, Color(1, 1, 1, 0.16))
	draw_arc(_origin, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.75), 5.0, true)
	draw_circle(_origin + _knob * RADIUS, 30.0, Color(1, 1, 1, 0.85))
