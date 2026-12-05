class_name Badge
extends Node3D
## World-space capacity badge: dark translucent pill, small icon, "n/cap" text.
## Turns into a bold white "MAX" when full.

const TEXT_SIZE := 60

var _bg: Sprite3D
var _icon: Sprite3D
var _label: Label3D
var _has_icon: bool = false
var _shift: Vector2 = Vector2.ZERO   # screen-space offset in metres


func _init() -> void:
	_bg = UiKit.sprite3d(UiKit.rounded_texture(250, 92, 46, Color(0.15, 0.1, 0.06, 0.62)), 0.55, 2)
	add_child(_bg)
	_icon = UiKit.sprite3d(null, 0.46, 3)
	add_child(_icon)
	_label = UiKit.label3d("", TEXT_SIZE)
	add_child(_label)


func set_icon(tex: Texture2D) -> void:
	_has_icon = tex != null
	_icon.texture = tex
	if tex != null:
		_icon.pixel_size = 0.46 / tex.get_height()
	_layout()


## Shifts the whole badge on screen by `px` label pixels (0.006 m each).
func set_pixel_offset(px: Vector2) -> void:
	_shift = px * 0.006
	_layout()


func _layout() -> void:
	_bg.offset = _shift / _bg.pixel_size
	if _icon.texture != null:
		_icon.offset = (_shift + Vector2(-0.44, 0)) / _icon.pixel_size
	var text_x := 0.0 if (_label.text == "MAX" or not _has_icon) else 0.24
	_label.offset = (_shift + Vector2(text_x, 0)) / _label.pixel_size


func set_count(n: int, capacity: int) -> void:
	if capacity > 0 and n >= capacity:
		set_text("MAX", true)
	else:
		set_text("%d/%d" % [n, capacity])


func set_text(text: String, is_max: bool = false) -> void:
	_label.text = text
	_bg.visible = not is_max
	_icon.visible = _has_icon and not is_max
	_label.font_size = TEXT_SIZE + 22 if is_max else TEXT_SIZE
	_label.outline_size = 24 if is_max else 14
	_layout()
