class_name Badge
extends Node3D
## World-space capacity badge: a small wooden sign on a stick with the count
## written in ink on a paper label ("5/15"). When full it turns into a red
## rubber-stamp "FULL" with a slight tilt.

const TEXT_SIZE := 46
const SIGN_HEIGHT := 0.8          # metres, board + stick
const BOARD_LIFT := 31.0          # px from the texture centre up to the board centre

var _bg: Sprite3D
var _stamp: Sprite3D
var _icon: Sprite3D
var _label: Label3D
var _has_icon: bool = false
var _full: bool = false
var _shift: Vector2 = Vector2.ZERO   # screen-space offset in metres


func _init() -> void:
	_bg = UiKit.sprite3d(UiKit.tex("sign_badge"), SIGN_HEIGHT, 2)
	add_child(_bg)
	_stamp = UiKit.sprite3d(UiKit.tex("stamp_full"), 0.66, 4)
	_stamp.visible = false
	add_child(_stamp)
	_icon = UiKit.sprite3d(null, 0.3, 3)
	add_child(_icon)
	_label = UiKit.ink_label3d("", TEXT_SIZE)
	add_child(_label)


func set_icon(tex: Texture2D) -> void:
	_has_icon = tex != null
	_icon.texture = tex
	if tex != null:
		_icon.pixel_size = 0.3 / tex.get_height()
	_layout()


## Shifts the whole badge on screen by `px` label pixels (0.006 m each).
func set_pixel_offset(px: Vector2) -> void:
	_shift = px * 0.006
	_layout()


func _layout() -> void:
	if _bg.texture != null:
		_bg.offset = _shift / _bg.pixel_size - Vector2(0, BOARD_LIFT)
	if _stamp.texture != null:
		_stamp.offset = _shift / _stamp.pixel_size
	if _icon.texture != null:
		_icon.offset = (_shift + Vector2(-0.3, 0)) / _icon.pixel_size
	var text_x := 0.14 if _has_icon else 0.0
	_label.offset = (_shift + Vector2(text_x, 0)) / _label.pixel_size


func set_count(n: int, capacity: int) -> void:
	if capacity > 0 and n >= capacity:
		set_text("FULL", true)
	else:
		set_text("%d/%d" % [n, capacity])


func is_full() -> bool:
	return _full


func set_text(text: String, is_full_stamp: bool = false) -> void:
	_full = is_full_stamp
	_label.text = text
	_label.visible = not is_full_stamp
	_bg.visible = not is_full_stamp
	_stamp.visible = is_full_stamp
	_icon.visible = _has_icon and not is_full_stamp
	_layout()
