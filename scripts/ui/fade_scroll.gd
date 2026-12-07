class_name FadeScroll
extends MarginContainer
## A list that scrolls by finger drag (UiKit.scroll_list) and shows when there
## is more to see (v5, Section 10.5): a soft fade at the top or bottom edge,
## and the theme's thin scroll bar. Add the content to `scroll`.

const FADE := 22.0

var scroll: ScrollContainer
## Colour the content fades into (the paper of the panel behind the list).
var fade_color: Color = UiKit.PAPER:
	set(v):
		fade_color = v
		if _hint != null:
			_hint.queue_redraw()

var _hint: Control
var _above: bool = false
var _below: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		add_theme_constant_override("margin_" + side, 0)
	scroll = UiKit.scroll_list()
	scroll.name = "Scroll"
	add_child(scroll)
	_hint = Control.new()
	_hint.name = "Hint"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.draw.connect(_draw_hint)
	add_child(_hint)
	var bar := scroll.get_v_scroll_bar()
	bar.value_changed.connect(func(_v: float) -> void: _update())
	bar.changed.connect(_update)
	scroll.resized.connect(_update)


## True if content is hidden above the top edge.
func more_above() -> bool:
	return scroll.scroll_vertical > 1


## True if content is hidden below the bottom edge.
func more_below() -> bool:
	var bar := scroll.get_v_scroll_bar()
	return bar.max_value - bar.page - bar.value > 1.0


func _update() -> void:
	var a := more_above()
	var b := more_below()
	if a != _above or b != _below:
		_above = a
		_below = b
		_hint.queue_redraw()


func _draw_hint() -> void:
	var w := _hint.size.x
	var h := _hint.size.y
	var solid := Color(fade_color, 0.96)
	var clear := Color(fade_color, 0.0)
	if _above:
		_hint.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, FADE), Vector2(0, FADE)]),
			PackedColorArray([solid, solid, clear, clear]))
	if _below:
		_hint.draw_polygon(PackedVector2Array([Vector2(0, h - FADE), Vector2(w, h - FADE), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([clear, clear, solid, solid]))
