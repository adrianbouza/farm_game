class_name MenuScreen
extends Control
## Base of the front-end screens (home, save slots, name farm, ...).
## The front end shows one at a time and calls refresh() when it appears.
##
## A screen fills its parent, which is a SafeAreaContainer: positions inside
## a screen are relative to the safe area, so no screen adds notch margins
## itself. (A screen used without that parent adds them, see safe().)
##
## A screen that returns true from _is_panel() is shown as a FitPanel (v5,
## Section 10.5) on every device: its title is the panel's title, its content
## goes into the panel's body, and the panel's close button is the back
## button.

const EDGE := 16.0
const BACK_SIZE := 64.0
const TITLE_SIZE := 28
## A screen title never gets smaller letters than these (then it is cut short).
const TITLE_MIN_SIZE := 20

var _title_tab: PanelContainer
var _back: WoodBadge
var _back_action: Callable = Callable()
var _panel: FitPanel
## content_area() containers and their base margins (left/top/right/bottom).
var _areas: Array = []


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Called every time the screen is shown.
func refresh() -> void:
	pass


## Screens that are panels (save slots) override this.
func _is_panel() -> bool:
	return false


## True when this screen is shown as a panel.
func uses_panel() -> bool:
	return _is_panel()


## The panel of a panel screen (null for the others).
func panel() -> FitPanel:
	return _ensure_panel() if _is_panel() else null


func _ensure_panel() -> FitPanel:
	if _panel == null:
		_panel = FitPanel.create("", Vector2(FitPanel.MAX_WIDTH, 0))
		add_child(_panel)
		_panel.dismissed.connect(func() -> void:
			if _back_action.is_valid():
				_back_action.call())
		if is_visible_in_tree():
			_panel.open.call_deferred()
	return _panel


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
		apply_safe_area()
	if what == NOTIFICATION_TRANSLATION_CHANGED and _title_tab != null and is_inside_tree():
		_fit_title()
	if what == NOTIFICATION_VISIBILITY_CHANGED and _panel != null:
		if is_visible_in_tree():
			_panel.open()
		else:
			_panel.hide_now()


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
		_fit_title()
	for a: Array in _areas:
		var m: MarginContainer = a[0]
		var base: Vector4 = a[1]
		m.add_theme_constant_override("margin_left", int(base.x + s.x))
		m.add_theme_constant_override("margin_top", int(base.y + s.y))
		m.add_theme_constant_override("margin_right", int(base.z + s.z))
		m.add_theme_constant_override("margin_bottom", int(base.w + s.w))


## The title tab stays between the back button and the right edge: centred
## on the screen if it fits, else in the room right of the back button; a
## long title (or translation) gets smaller letters first, then an ellipsis.
func _fit_title() -> void:
	var l := _title_tab.get_child(0) as Label
	if l == null:
		return
	var s := safe()
	var pad := _title_tab.get_theme_stylebox("panel").get_minimum_size().x
	var width := size.x - s.x - s.z
	var beside := EDGE + BACK_SIZE + 8.0          # back button and a gap
	var shown := l.atr(l.text)
	var wanted := UiKit.font().get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x + 4.0
	var room := width - 2.0 * beside - pad
	var shift := 0.0
	if wanted > room:
		room = width - beside - EDGE - pad
		shift = (beside - EDGE) * 0.5 + (s.x - s.z) * 0.5
	var font_size := TITLE_SIZE
	if wanted > room and room > 40.0:
		font_size = maxi(int(floor(TITLE_SIZE * room / wanted)), TITLE_MIN_SIZE)
		wanted = UiKit.font().get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 4.0
	l.add_theme_font_size_override("font_size", font_size)
	l.custom_minimum_size.x = maxf(minf(wanted, room), 40.0)
	var w := _title_tab.get_combined_minimum_size().x
	_title_tab.offset_left = shift - w * 0.5
	_title_tab.offset_right = shift + w * 0.5


func is_portrait() -> bool:
	var s := get_viewport_rect().size
	return s.x < s.y


## Round wooden back button, top-left. On a panel screen the close button of
## the panel does this job (and null is returned).
func add_back(action: Callable) -> WoodBadge:
	_back_action = func() -> void:
		AudioManager.play("click", 0.9)
		action.call()
	if uses_panel():
		_ensure_panel()
		return null
	var b := WoodBadge.new("back", BACK_SIZE)
	_back = b
	b.pressed.connect(_back_action)
	add_child(b)
	apply_safe_area()
	return b


## Screen title on a fabric tab, top centre.
func add_title(text: String) -> void:
	if uses_panel():
		_ensure_panel().set_title(text)
		return
	_title_tab = UiKit.panel("FabricTab")
	_title_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_tab.anchor_left = 0.5
	_title_tab.anchor_right = 0.5
	_title_tab.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title_tab.offset_top = EDGE
	var l := UiKit.label(text, TITLE_SIZE, "WoodLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_tab.add_child(l)
	add_child(_title_tab)
	apply_safe_area()


## The area below the title for the screen's content (screens that are not
## panels; a panel screen adds to panel().content).
func content_area(top: float = 92.0, side: float = 20.0, bottom: float = 16.0) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_areas.append([m, Vector4(side, top, side, bottom)])
	add_child(m)
	apply_safe_area()
	return m
