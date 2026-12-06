class_name SafeAreaContainer
extends MarginContainer
## Root Control of a screen: fills the window and keeps its children inside
## the display's safe area (notch, rounded corners, home indicator), using
## DisplayServer.get_display_safe_area() through UiKit.safe_margins().
## The margins follow rotation and resizes by themselves.

## Extra room (left, top, right, bottom) on top of the safe area.
var extra: Vector4 = Vector4.ZERO:
	set(v):
		extra = v
		_applied = Vector4(-1, -1, -1, -1)

var _applied: Vector4 = Vector4(-1, -1, -1, -1)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	UiScale.layout_changed.connect(refresh)
	refresh()


func _process(_delta: float) -> void:
	# The device reports new insets a moment after a rotation.
	if is_visible_in_tree() and margins() != _applied:
		refresh()


## Margins in use (left, top, right, bottom), in logical units.
func margins() -> Vector4:
	return UiKit.safe_margins(get_viewport()) + extra if is_inside_tree() else extra


## The safe rectangle in screen coordinates.
func safe_rect() -> Rect2:
	var m := margins()
	var view := get_viewport_rect().size
	return Rect2(m.x, m.y, view.x - m.x - m.z, view.y - m.y - m.w)


func refresh() -> void:
	if not is_inside_tree():
		return
	_applied = margins()
	add_theme_constant_override("margin_left", int(ceil(_applied.x)))
	add_theme_constant_override("margin_top", int(ceil(_applied.y)))
	add_theme_constant_override("margin_right", int(ceil(_applied.z)))
	add_theme_constant_override("margin_bottom", int(ceil(_applied.w)))
