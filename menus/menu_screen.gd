class_name MenuScreen
extends Control
## Base of the front-end screens (home, save slots, world select, ...).
## The front end shows one at a time and calls refresh() when it appears.
##
## A screen fills its parent, which is a SafeAreaContainer: positions inside
## a screen are relative to the safe area, so no screen adds notch margins
## itself. (A screen used without that parent adds them, see safe().)
##
## On phones a screen that returns true from _is_panel() is shown as a bottom
## sheet (v4, Section 2.4): its title is the sheet's title, its content area
## is the sheet's body, and closing the sheet (close button, swipe down, tap
## outside) is the back button.

const EDGE := 16.0
const BACK_SIZE := 64.0

var _title_tab: PanelContainer
var _back: WoodBadge
var _back_action: Callable = Callable()
var _sheet: PaperCard
## content_area() containers and their base margins (left/top/right/bottom).
var _areas: Array = []


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Called every time the screen is shown.
func refresh() -> void:
	pass


## Screens that are panels (save slots, world select) override this.
func _is_panel() -> bool:
	return false


## True when this screen is shown as a bottom sheet (phones).
func uses_sheet() -> bool:
	return _is_panel() and UiScale.is_phone()


## The sheet of a panel screen on phones (null elsewhere).
func sheet() -> PaperCard:
	return _sheet


func _ensure_sheet() -> PaperCard:
	if _sheet == null:
		_sheet = PaperCard.create("", Vector2.ZERO)
		_sheet.scroll_content = false
		_sheet.sheet_heights = [BottomSheet.MAX_SHARE]
		add_child(_sheet)
		_sheet.dismissed.connect(func() -> void:
			if _back_action.is_valid():
				_back_action.call())
		if is_visible_in_tree():
			_sheet.open.call_deferred()
	return _sheet


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
		apply_safe_area()
	if what == NOTIFICATION_VISIBILITY_CHANGED and _sheet != null:
		if is_visible_in_tree():
			_sheet.open()
		else:
			_sheet.hide_now()


## Notch / home indicator margins this screen has to add itself, in logical
## units: none inside a SafeAreaContainer.
func safe() -> Vector4:
	if not is_inside_tree():
		return Vector4.ZERO
	var p := get_parent()
	while p != null:
		if p is SafeAreaContainer:
			return Vector4.ZERO
		p = p.get_parent()
	return UiKit.safe_margins(get_viewport())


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


## Round wooden back button, top-left. On a phone sheet the close button of
## the sheet does this job (and null is returned).
func add_back(action: Callable) -> WoodBadge:
	_back_action = func() -> void:
		AudioManager.play("click", 0.9)
		action.call()
	if uses_sheet():
		_ensure_sheet()
		return null
	var b := WoodBadge.new("back", BACK_SIZE)
	_back = b
	b.pressed.connect(_back_action)
	add_child(b)
	apply_safe_area()
	return b


## Screen title on a fabric tab, top centre.
func add_title(text: String) -> void:
	if uses_sheet():
		_ensure_sheet().set_title(text)
		return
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


## The area below the title for the screen's content (the body of the sheet
## on phones).
func content_area(top: float = 92.0, side: float = 20.0, bottom: float = 16.0) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if uses_sheet():
		for s in ["left", "top", "right", "bottom"]:
			m.add_theme_constant_override("margin_" + s, 0)
		m.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_ensure_sheet().content.add_child(m)
		return m
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_areas.append([m, Vector4(side, top, side, bottom)])
	add_child(m)
	apply_safe_area()
	return m
