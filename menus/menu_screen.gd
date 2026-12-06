class_name MenuScreen
extends Control
## Base of the front-end screens (home, save slots, world select, ...).
## The front end shows one at a time and calls refresh() when it appears.

const EDGE := 16.0

var _title_tab: PanelContainer
var _back: WoodBadge
## content_area() containers and their base margins (left/top/right/bottom).
var _areas: Array = []


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Called every time the screen is shown.
func refresh() -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
		apply_safe_area()


## Notch / home indicator margins of this screen, in canvas units.
func safe() -> Vector4:
	return UiKit.safe_margins(get_viewport()) if is_inside_tree() else Vector4.ZERO


## Keeps the back button, title and content areas clear of notches. Runs on
## resize (rotation) and whenever the screen is shown.
func apply_safe_area() -> void:
	var s := safe()
	if _back != null:
		_back.position = Vector2(EDGE + s.x, EDGE + s.y)
	if _title_tab != null:
		_title_tab.offset_top = EDGE + s.y
	for a: Array in _areas:
		var m: MarginContainer = a[0]
		var base: Vector4 = a[1]
		m.add_theme_constant_override("margin_left", int(base.x + s.x))
		m.add_theme_constant_override("margin_top", int(base.y + s.y))
		m.add_theme_constant_override("margin_right", int(base.z + s.z))
		m.add_theme_constant_override("margin_bottom", int(base.w + s.w))


func is_portrait() -> bool:
	var s := get_viewport_rect().size
	return s.x < s.y


## Round wooden back button, top-left.
func add_back(action: Callable) -> WoodBadge:
	var b := WoodBadge.new("back", 62.0)
	_back = b
	b.pressed.connect(func() -> void:
		AudioManager.play("click", 0.9)
		action.call())
	add_child(b)
	apply_safe_area()
	return b


## Screen title on a fabric tab, top centre.
func add_title(text: String) -> void:
	_title_tab = UiKit.panel("FabricTab")
	_title_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_tab.anchor_left = 0.5
	_title_tab.anchor_right = 0.5
	_title_tab.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title_tab.offset_top = EDGE
	var l := UiKit.label(text, 28, "WoodLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_tab.add_child(l)
	add_child(_title_tab)
	apply_safe_area()


## A full-screen area below the title for the screen's content.
func content_area(top: float = 92.0, side: float = 20.0, bottom: float = 16.0) -> MarginContainer:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_areas.append([m, Vector4(side, top, side, bottom)])
	add_child(m)
	apply_safe_area()
	return m
