class_name Badge
extends Node3D
## World-space info badge: a small paper pill with an icon and a count written
## in ink ("5/15", "$35"). When full it turns into a small red rubber-stamp
## "FULL" with a slight tilt.
##
## Play-test 3: it used to be a wooden board on a stick, and a map full of
## them felt crowded; now it is a compact pill as wide as its text. The
## "Pad labels" setting hides every badge; a hidden badge still shows while the
## farmer stands near it (and tapping the object opens its info card).
##
## v4 (Section 2.2): the whole badge grows when the camera zooms out or the
## screen is small, so its text never reads under 14 logical units on screen.

const TEXT_SIZE := 40
const PILL_HEIGHT := 0.3          # metres
const ICON_SIZE := 0.22           # metres
const PAD := 0.07                 # metres of paper left and right of the content
const GAP := 0.04                 # metres between the icon and the text
const LIFT := -0.2                # metres: sits a little lower than the old board did
## With "Pad labels" off, a badge shows when the farmer is this close.
const NEAR_M := 3.5
const TEX_H := 64                 # pill texture: height in pixels (the caps are half of it)

var _body: Node3D
var _left: Sprite3D
var _mid: Sprite3D
var _right: Sprite3D
var _stamp: Sprite3D
var _icon: Sprite3D
var _label: Label3D
var _has_icon: bool = false
var _full: bool = false
var _shift: Vector2 = Vector2.ZERO   # screen-space offset in metres
var _shown: bool = true
static var _fit_frame: int = -1
static var _fit: float = 1.0
static var _pill: ImageTexture
static var _labels_frame: int = -1
static var _labels_on: bool = true


func _init() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var tex := pill_texture()
	_left = _cap(tex, Rect2(0, 0, TEX_H * 0.5, TEX_H))
	_mid = _cap(tex, Rect2(TEX_H * 0.5, 0, 2, TEX_H))
	_right = _cap(tex, Rect2(TEX_H * 0.5 + 2, 0, TEX_H * 0.5, TEX_H))
	_stamp = UiKit.sprite3d(UiKit.stamp_full(), 0.42, 4)
	_stamp.visible = false
	_body.add_child(_stamp)
	_icon = UiKit.sprite3d(null, ICON_SIZE, 3)
	_body.add_child(_icon)
	_label = UiKit.ink_label3d("", TEXT_SIZE)
	_body.add_child(_label)


func _cap(tex: Texture2D, region: Rect2) -> Sprite3D:
	var s := UiKit.sprite3d(tex, PILL_HEIGHT, 2)
	s.region_enabled = true
	s.region_rect = region
	s.pixel_size = PILL_HEIGHT / TEX_H
	_body.add_child(s)
	return s


## A paper pill with an ink outline: left cap, a middle column and right cap
## side by side (the middle is stretched to the text's width).
static func pill_texture() -> ImageTexture:
	if _pill != null:
		return _pill
	var w := TEX_H + 2
	var img := Image.create(w, TEX_H, false, Image.FORMAT_RGBA8)
	var paper := Color("fff6e3")
	var ink := Color("4a2e1a")
	var r := TEX_H * 0.5
	for y in TEX_H:
		for x in w:
			# Distance to a stadium (two half discs joined by the middle column).
			var px := float(x) + 0.5
			var cx := clampf(px, r, w - r)
			var d := Vector2(px - cx, float(y) + 0.5 - r).length() - (r - 1.0)
			var c := ink if d > -4.0 else paper
			if d > -4.0 and d <= -3.0:
				c = paper.lerp(ink, d + 4.0)
			c.a = clampf(0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, c)
	_pill = ImageTexture.create_from_image(img)
	return _pill


## True when the "Pad labels" setting is on (read once per frame for all badges).
static func labels_on() -> bool:
	var frame := Engine.get_process_frames()
	if frame != _labels_frame:
		_labels_frame = frame
		_labels_on = bool(ProfileManager.get_setting("pad_labels"))
	return _labels_on


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	# One measurement per frame, shared by every badge.
	var frame := Engine.get_process_frames()
	if frame != _fit_frame:
		_fit_frame = frame
		_fit = UiScale.world_text_scale(get_viewport().get_camera_3d(), TEXT_SIZE, _label.pixel_size)
	if not is_equal_approx(scale.x, _fit):
		scale = Vector3.ONE * _fit
	var show := labels_on() or _farmer_near()
	if show != _shown:
		_shown = show
		_body.visible = show


func _farmer_near() -> bool:
	return farmer_near(global_position, NEAR_M)


static func farmer_near(at: Vector3, metres: float) -> bool:
	var p := GameState.player()
	if p == null:
		return false
	var d := p.global_position - at
	d.y = 0.0
	return d.length() <= metres


## For names and titles that go with badges: shown when the setting is on, or
## when the farmer is near `at`.
static func label_shown(at: Vector3) -> bool:
	return labels_on() or farmer_near(at, NEAR_M + 1.0)


## Shown on screen right now (the "Pad labels" setting may hide it).
func is_shown() -> bool:
	return is_visible_in_tree() and _body.visible


## Size of the badge text on screen, in logical units (layout tests).
func text_size_on_screen() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.size <= 0.0:
		return 0.0
	return TEXT_SIZE * _label.pixel_size * global_transform.basis.get_scale().x * get_viewport().get_visible_rect().size.y / cam.size


func set_icon(tex: Texture2D) -> void:
	_has_icon = tex != null
	_icon.texture = tex
	if tex != null:
		_icon.pixel_size = ICON_SIZE / tex.get_height()
	_layout()


## Ink colour of the text (a muted red for "Needs ..." on a locked pad).
func set_ink(col: Color) -> void:
	_label.modulate = col


## Shifts the whole badge on screen by `px` label pixels (0.006 m each).
func set_pixel_offset(px: Vector2) -> void:
	_shift = px * 0.006
	_layout()


## Width of the pill in metres (layout of neighbouring badges).
func width() -> float:
	var shown := _label.atr(_label.text) if _label.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else _label.text
	var text_w := UiKit.font().get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x * _label.pixel_size
	return PAD * 2.0 + text_w + ((ICON_SIZE + GAP) if _has_icon else 0.0)


func _layout() -> void:
	var lift := Vector2(0, LIFT)
	var w := width()
	var cap := PILL_HEIGHT * 0.5
	var mid_w := maxf(w - cap * 2.0, 0.01)
	var centre := _shift + lift
	_left.offset = (centre + Vector2(-mid_w * 0.5 - cap * 0.5, 0)) / _left.pixel_size
	_right.offset = (centre + Vector2(mid_w * 0.5 + cap * 0.5, 0)) / _right.pixel_size
	# The middle column is 2 px wide: stretch it to the text.
	_mid.scale = Vector3(mid_w / (2.0 * _mid.pixel_size), 1, 1)
	_mid.offset = Vector2(centre.x / (_mid.pixel_size * _mid.scale.x), centre.y / _mid.pixel_size)
	_stamp.offset = centre / _stamp.pixel_size
	var x0 := centre.x - w * 0.5 + PAD
	if _icon.texture != null:
		_icon.offset = Vector2(x0 + ICON_SIZE * 0.5, centre.y) / _icon.pixel_size
	var text_x := x0 + ((ICON_SIZE + GAP) if _has_icon else 0.0)
	var text_w := w - PAD * 2.0 - ((ICON_SIZE + GAP) if _has_icon else 0.0)
	_label.offset = Vector2(text_x + text_w * 0.5, centre.y) / _label.pixel_size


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
	for s: Sprite3D in [_left, _mid, _right]:
		s.visible = not is_full_stamp
	_stamp.visible = is_full_stamp
	if is_full_stamp:
		_stamp.texture = UiKit.stamp_full()
	_icon.visible = _has_icon and not is_full_stamp
	_layout()
