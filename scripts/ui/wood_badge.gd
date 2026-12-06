class_name WoodBadge
extends Button
## Round wooden badge button with a hand-drawn icon. Squashes to 0.9 while
## pressed and springs back; a red berry dot marks "something new" and makes
## the badge bounce once when it appears.

var kind: String = "barn"
var tone: String = "wood"          # "wood", "green", "red"

var _dot: TextureRect
var _dot_shown: bool = false


func _init(p_kind: String = "barn", p_size: float = 64.0, p_tone: String = "wood") -> void:
	kind = p_kind
	tone = p_tone
	custom_minimum_size = Vector2(p_size, p_size)
	size = custom_minimum_size
	focus_mode = Control.FOCUS_NONE
	flat = true
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	UiKit.juice(self)
	_dot = TextureRect.new()
	_dot.name = "Dot"
	_dot.texture = UiKit.tex("berry_dot")
	_dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.size = Vector2(p_size, p_size) * 0.36
	_dot.position = Vector2(p_size * 0.68, -p_size * 0.06)
	_dot.visible = false
	add_child(_dot)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func set_kind(p_kind: String) -> void:
	kind = p_kind
	queue_redraw()


## Shows/hides the notification dot; the badge bounces once when it appears.
func set_dot(on: bool) -> void:
	if on == _dot_shown:
		return
	_dot_shown = on
	_dot.visible = on
	if on and is_inside_tree():
		pivot_offset = size * 0.5
		var tw := create_tween()
		tw.set_ignore_time_scale(true)
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(self, "position:y", position.y - 12.0, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "position:y", position.y, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func has_dot() -> bool:
	return _dot_shown


func _draw() -> void:
	var down := button_pressed or is_pressed()
	var tex := UiKit.tex("badge_%s%s" % ["disabled" if disabled else tone, "_pressed" if down else ""])
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
	var c := size * Vector2(0.5, 0.46 + (0.03 if down else 0.0))
	UiIcons.draw(self, kind, c, icon_size())


## Side of the icon drawn on the badge: never under 32 (v4, Section 2.2).
func icon_size() -> float:
	return maxf(size.x * 0.56, UiScale.MIN_BUTTON_ICON)
