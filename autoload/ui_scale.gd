extends Node
## v4 UI scale (Section 2.1). Sets the window's content scale factor at start
## and on every resize or rotation, so the shortest side of the screen is
## always 400 logical units on a phone and 640 on a tablet or desktop. Every
## UI size in the game is written in these logical units.
##
## It also names the layout mode: phone or tablet (tablet and desktop share
## one layout), portrait or landscape. The mode switches when the aspect
## ratio crosses 1:1. Everything that lays itself out listens to
## `layout_changed`.

signal layout_changed

const PHONE_UNITS := 400.0
const TABLET_UNITS := 640.0
## A screen whose shortest side is under this many dp is a phone.
const PHONE_MAX_DP := 600.0
## Minimum sizes of Section 2.2, in logical units.
const MIN_TAP := 56.0
const MIN_GAP := 12.0
const MIN_TOOLBAR_BADGE := 64.0
const MIN_BUTTON_ICON := 32.0
const MIN_BODY_TEXT := 16
const MIN_HUD_NUMBER := 22
const MIN_PANEL_TITLE := 24
const MIN_WORLD_TEXT := 14.0

## "phone" or "tablet".
var device: String = "tablet"
var portrait: bool = false
var factor: float = 1.0
## Test hook: "phone" or "tablet" treats the window as that kind of device
## whatever its size ("" = decide from the size). Call refresh() after.
var override_device: String = ""

var _last_view: Vector2 = Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := get_tree().root
	if DisplayServer.get_name() == "headless" and root.size.x < 200:
		# Headless runs have no real window (it reports 64 x 64): use the
		# project's design size, so tests see a desktop screen by default.
		root.size = root.content_scale_size
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--device="):
			override_device = a.trim_prefix("--device=")
	root.size_changed.connect(refresh)
	refresh()


func is_phone() -> bool:
	return device == "phone"


func is_portrait() -> bool:
	return portrait


## Size of the screen in logical units.
func view_size() -> Vector2:
	return get_tree().root.get_visible_rect().size


## Physical pixels per dp. Desktop windows count one pixel as one dp, so a
## 390 x 844 window behaves like a 390 x 844 dp phone.
func pixels_per_dp() -> float:
	if OS.has_feature("mobile") or OS.has_feature("web"):
		var s := DisplayServer.screen_get_scale()
		if s >= 0.5:
			return s
		var dpi := DisplayServer.screen_get_dpi()
		if dpi > 0:
			return maxf(dpi / 160.0, 0.5)
	return 1.0


## Recomputes the scale and the layout mode; emits layout_changed when the
## window, the scale or the mode changed.
func refresh() -> void:
	var root := get_tree().root
	var win := Vector2(root.size)
	if win.x <= 0.0 or win.y <= 0.0:
		return
	var dp := minf(win.x, win.y) / pixels_per_dp()
	var dev := override_device if override_device in ["phone", "tablet"] else ("phone" if dp < PHONE_MAX_DP else "tablet")
	# The window stretches the project's base size (aspect "expand"); the
	# factor then brings the shortest side to the wanted number of units.
	var base := Vector2(root.content_scale_size)
	if base.x <= 0.0 or base.y <= 0.0:
		base = Vector2(1280, 720)
	var stretched := base
	if win.aspect() > base.aspect():
		stretched.x = base.y * win.aspect()
	else:
		stretched.y = base.x / win.aspect()
	var f := minf(stretched.x, stretched.y) / (PHONE_UNITS if dev == "phone" else TABLET_UNITS)
	var p := win.x < win.y
	var changed := dev != device or p != portrait
	device = dev
	portrait = p
	factor = f
	if not is_equal_approx(root.content_scale_factor, f):
		root.content_scale_factor = f      # emits size_changed, which lands here again
	var view := root.get_visible_rect().size
	if changed or not view.is_equal_approx(_last_view):
		_last_view = view
		layout_changed.emit()


## Scale for a piece of world-space text so it never reads smaller than
## `min_size` logical units on screen (Section 2.2: 14). `font_px` and
## `pixel_size` are those of the Label3D; returns 1.0 when it is big enough.
func world_text_scale(camera: Camera3D, font_px: float, pixel_size: float, min_size: float = MIN_WORLD_TEXT) -> float:
	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL or camera.size <= 0.0:
		return 1.0
	var view := camera.get_viewport().get_visible_rect().size
	var units_per_metre := (view.y if camera.keep_aspect == Camera3D.KEEP_HEIGHT else view.x) / camera.size
	var shown := font_px * pixel_size * units_per_metre
	return maxf(1.0, min_size / maxf(shown, 0.001))
