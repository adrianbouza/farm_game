class_name HappyBar
extends Control
## Play-test 3: the small happiness bar beside the hearts counter. Customers
## who leave happy fill it, sad ones take a little away; when it is full the
## farm gets a heart (GameState.customer_mood) and the bar starts over.

const FILL := Color("f0609a")
const FILL_LIGHT := Color("ff9fc2")
const BACK := Color("ead9b8")
const INK := Color("4a2e1a")

var shown: float = 0.0             # what the bar draws (eases towards the real value)
var _tween: Tween
var _flash: float = 0.0


func _init(p_size: Vector2 = Vector2(38, 12)) -> void:
	custom_minimum_size = p_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	shown = GameState.happiness_fill()
	EventBus.happiness_changed.connect(func(_p: int) -> void: _ease_to(GameState.happiness_fill()))
	EventBus.happy_heart.connect(_on_full)


func _ease_to(v: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.tween_method(_set_shown, shown, v, 0.25)


func _set_shown(v: float) -> void:
	shown = v
	queue_redraw()


## Full: the bar flashes full and then empties.
func _on_full() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.tween_method(_set_shown, shown, 1.0, 0.12)
	_tween.tween_method(func(v: float) -> void:
		_flash = v
		queue_redraw(), 1.0, 0.0, 0.45)
	_tween.tween_method(_set_shown, 1.0, GameState.happiness_fill(), 0.25)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var radius := int(size.y * 0.5)
	var back := StyleBoxFlat.new()
	back.bg_color = BACK
	back.set_corner_radius_all(radius)
	back.border_color = INK
	back.set_border_width_all(2)
	draw_style_box(back, r)
	if shown > 0.001:
		var inner := r.grow(-2.0)
		var w := maxf(inner.size.x * clampf(shown, 0.0, 1.0), inner.size.y)
		var fill := StyleBoxFlat.new()
		fill.bg_color = FILL.lerp(FILL_LIGHT, _flash)
		fill.set_corner_radius_all(maxi(radius - 2, 1))
		draw_style_box(fill, Rect2(inner.position, Vector2(w, inner.size.y)))
