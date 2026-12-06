class_name BottomSheet
extends Control
## Phone presentation of a PaperCard (v4, Section 2.4): a sheet that rises
## from the bottom edge, 92% of the screen wide and 60 to 90% of it tall.
##
## This node is the grab strip across the top of the sheet. It draws the
## drag handle and turns a drag into `dragged` / `released`; the PaperCard
## moves the sheet with the finger and then closes it (swipe down) or moves
## it to its other height (info cards open at 45% and grow on a swipe up).
## The static functions hold the geometry.

signal dragged(offset: float)
signal released(offset: float, speed: float)

const WIDTH_SHARE := 0.92
const MIN_SHARE := 0.6
const MAX_SHARE := 0.9
## Info cards may open lower and expand on a swipe up.
const PEEK_SHARE := 0.45
const HANDLE := Vector2(48, 6)
## A drag further than this (logical units) changes the sheet.
const SWIPE := 56.0
## ... or a flick faster than this (units per second).
const FLICK := 700.0

var show_handle: bool = true:
	set(v):
		show_handle = v
		queue_redraw()

## Distance from the top of the strip to the handle (set by the PaperCard).
var handle_y: float = 7.0:
	set(v):
		handle_y = v
		queue_redraw()

var _dragging: bool = false
var _start_y: float = 0.0
var _last_y: float = 0.0
var _last_ms: int = 0
var _speed: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_VSIZE


## Rectangle of a sheet `share` of the screen tall. `insets` are the safe
## margins (left, top, right, bottom); `keyboard` is the height of the
## on-screen keyboard, which the sheet stands on while it is up.
static func rect_for(view: Vector2, insets: Vector4, share: float, keyboard: float = 0.0) -> Rect2:
	var free_w := view.x - insets.x - insets.z
	var w := minf(view.x * WIDTH_SHARE, free_w)
	var bottom := view.y - keyboard
	var h := minf(view.y * share, bottom - insets.y - 4.0)
	return Rect2(insets.x + (free_w - w) * 0.5, bottom - h, w, h)


## Share of the screen a sheet needs to show `needed` units without
## scrolling, kept between 60% and 90%.
static func share_for(view: Vector2, needed: float) -> float:
	return clampf(needed / maxf(view.y, 1.0), MIN_SHARE, MAX_SHARE)


func is_dragging() -> bool:
	return _dragging


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_start_y = event.global_position.y
			_last_y = _start_y
			_last_ms = Time.get_ticks_msec()
			_speed = 0.0
		elif _dragging:
			_dragging = false
			released.emit(event.global_position.y - _start_y, _speed)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var now := Time.get_ticks_msec()
		var dt := maxf((now - _last_ms) / 1000.0, 0.001)
		_speed = lerpf(_speed, (event.global_position.y - _last_y) / dt, 0.5)
		_last_y = event.global_position.y
		_last_ms = now
		dragged.emit(event.global_position.y - _start_y)
		accept_event()


## Tests: a swipe of `offset` units (positive = down) at `speed`.
func simulate_swipe(offset: float, speed: float = 0.0) -> void:
	dragged.emit(offset)
	released.emit(offset, speed)


func _draw() -> void:
	if not show_handle:
		return
	var r := Rect2((size.x - HANDLE.x) * 0.5, handle_y, HANDLE.x, HANDLE.y)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiKit.INK, 0.4)
	sb.set_corner_radius_all(3)
	draw_style_box(sb, r)
