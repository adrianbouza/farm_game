class_name HoldButton
extends Button
## A button that only fires after being held down (e.g. "Delete forever",
## 1 s). A bar fills while it is held; letting go early cancels.

signal held

var hold_time: float = 1.0
var _t: float = 0.0
var _down: bool = false
var _fired: bool = false


func _init(p_text: String = "", p_hold: float = 1.0) -> void:
	text = p_text
	hold_time = p_hold
	focus_mode = Control.FOCUS_NONE
	theme_type_variation = "RedButton"
	custom_minimum_size = Vector2(0, 62)
	button_down.connect(func() -> void:
		_down = true
		_fired = false
		_t = 0.0)
	button_up.connect(func() -> void:
		_down = false
		_t = 0.0
		queue_redraw())


func progress() -> float:
	return clampf(_t / maxf(hold_time, 0.01), 0.0, 1.0)


func _process(delta: float) -> void:
	if not _down or _fired:
		return
	_t += delta / maxf(Engine.time_scale, 0.001)
	queue_redraw()
	if _t >= hold_time:
		_fired = true
		_down = false
		held.emit()


## Tests: counts as holding for `seconds`.
func simulate_hold(seconds: float) -> void:
	if seconds >= hold_time:
		held.emit()


func _draw() -> void:
	if _t <= 0.0:
		return
	var w := (size.x - 28.0) * progress()
	draw_rect(Rect2(14, size.y - 20.0, size.x - 28.0, 7), Color(0.29, 0.18, 0.1, 0.5))
	draw_rect(Rect2(14, size.y - 20.0, w, 7), UiKit.PAPER)
