class_name FitPanel
extends Control
## The one panel every menu and popup is built from (v5, Section 10.5): a
## cream paper card with a fabric title tab and a round wooden close button
## (56 x 56, top-right, inside the card).
##
## One rule for every device and orientation:
##   - the panel is as wide and as tall as its content needs, up to 92% of the
##     safe-area width (never more than 720 units) and 88% of the safe-area
##     height (95% on a short screen, a phone held sideways: see
##     height_share), and it sits in the centre of the safe area, never partly
##     off screen;
##   - if the content is taller than that, only the body scrolls: the title
##     bar and the close button stay at the top, `top` (tab strips) under
##     them, and `footer` (Buy, Confirm, Collect) at the bottom;
##   - a soft fade at the top or bottom edge of the body and a thin scroll
##     bar show that there is more (see FadeScroll);
##   - the fit is worked out again when the screen turns or changes size, when
##     the on-screen keyboard opens (the panel shrinks to stand above it) and
##     when the content changes;
##   - it closes with its close button. Only panels that set
##     `tap_outside_closes` (info cards) also close on a tap outside. There is
##     no swipe-to-close.
##
## How to use it:
##   var p := FitPanel.create("Title")       # or a scene whose script extends FitPanel
##   parent.add_child(p)
##   p.content.add_child(...)                # the body: scrolls when it has to
##   p.add_action(UiKit.button("OK", "green"))   # fixed footer (optional)
##   p.open()

signal closed
## Closed by the player: close button or tap outside.
signal dismissed

const WIDTH_SHARE := 0.92
const HEIGHT_SHARE := 0.88
## Review of December 2026: a phone held sideways is some 390 units tall, and
## 12% of that left out was room for one more row in every menu.
const SHORT_HEIGHT_SHARE := 0.95
const SHORT_BELOW := 520.0
const MAX_WIDTH := 720.0
const CLOSE_SIZE := 56.0
const TITLE_SIZE := 24

## Tests turn this off: panels then open and close without animation.
static var animate: bool = true

@export var title: String = ""
## Dims the screen and blocks what is behind. Info cards are not modal: the
## farm keeps running around them.
@export var modal: bool = true
## The size the panel would like (logical units); the content can ask for
## more, the limits above always win.
@export var card_min_size: Vector2 = Vector2(440, 0)
## A tap outside the panel closes it (info cards only).
@export var tap_outside_closes: bool = false
@export var show_close: bool = true
## False for the rare panel whose body lays itself out in whatever height it
## is given and brings its own scrolling list (the farmer editor).
var body_scrolls: bool = true
## Less air between the title bar, the body and the footer (the info card on
## a phone held sideways).
var compact: bool = false:
	set(v):
		if compact == v:
			return
		compact = v
		_frame.add_theme_constant_override("separation", 8 if v else 12)
		content.add_theme_constant_override("separation", 8 if v else 12)
		_queue_place()

## The body: add the panel's content here.
var content: VBoxContainer
## Fixed under the title bar (tab strips). Hidden while empty.
var top: VBoxContainer
## Fixed at the bottom (action buttons). Hidden while empty.
var footer: HBoxContainer
var card: PanelContainer

var _dim: ColorRect
var _stage: Control
var _frame: VBoxContainer
var _header: HBoxContainer
var _lead: Control
var _body: FadeScroll
var _tab: PanelContainer
var _tab_label: Label
var _close: WoodBadge
## Play-test 13: a Back button, top-left, on a panel reached from another one
## (Settings from the pause menu, a building's upgrades from the Upgrades menu).
var _back: WoodBadge
var _back_action: Callable = Callable()
var _tween: Tween
var _open: bool = false
var _place_queued: bool = false
var _grow_seen: float = -1.0
var _growing: bool = false
## What the last fit was worked out for: screen size, safe margins, keyboard.
var _fitted: Array = []
var _limits: Rect2 = Rect2()


static func create(p_title: String, min_size: Vector2 = Vector2(440, 0), p_modal: bool = true) -> FitPanel:
	var c: FitPanel = (load("res://scenes/ui/fit_panel.tscn") as PackedScene).instantiate()
	c.title = p_title
	c.card_min_size = min_size
	c.modal = p_modal
	return c


func _init() -> void:
	# Built here so `content`, `top` and `footer` are ready as soon as the panel exists.
	card = PanelContainer.new()
	card.name = "Card"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame = VBoxContainer.new()
	_frame.add_theme_constant_override("separation", 12)
	card.add_child(_frame)
	_header = HBoxContainer.new()
	_header.name = "TitleBar"
	_header.add_theme_constant_override("separation", 8)
	_header.custom_minimum_size = Vector2(0, CLOSE_SIZE)
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_header)
	_lead = Control.new()
	_lead.custom_minimum_size = Vector2(CLOSE_SIZE, CLOSE_SIZE)
	_lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(_lead)
	_back = WoodBadge.new("back", CLOSE_SIZE, "wood")
	_back.name = "Back"
	_back.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_back.visible = false
	_back.pressed.connect(go_back)
	_header.add_child(_back)
	_header.move_child(_back, 0)
	var holder := CenterContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(holder)
	_tab = UiKit.panel("FabricTab")
	_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_label = UiKit.label("", TITLE_SIZE, "WoodLabel")
	_tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tab_label.clip_text = true
	_tab_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tab.add_child(_tab_label)
	holder.add_child(_tab)
	_close = WoodBadge.new("close", CLOSE_SIZE, "red")
	_close.name = "Close"
	_close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_close.pressed.connect(dismiss)
	_header.add_child(_close)
	top = VBoxContainer.new()
	top.name = "Top"
	top.add_theme_constant_override("separation", 12)
	top.visible = false
	_frame.add_child(top)
	_body = FadeScroll.new()
	_body.name = "Body"
	_body.scroll.follow_focus = true      # a focused text field scrolls into view
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame.add_child(_body)
	content = VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.scroll.add_child(content)
	footer = HBoxContainer.new()
	footer.name = "Footer"
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	footer.visible = false
	_frame.add_child(footer)
	for slot: Container in [top, footer]:
		slot.child_entered_tree.connect(func(_n: Node) -> void: _queue_place())
		slot.child_exiting_tree.connect(func(_n: Node) -> void: _queue_place())
	# The footer never scrolls, so its buttons wrap a long text between words
	# rather than make the panel wider than a phone.
	footer.child_entered_tree.connect(func(n: Node) -> void:
		if n is Button and (n as Button).text != "" and (n as Button).autowrap_mode == TextServer.AUTOWRAP_OFF:
			UiKit.wrap_words(n as Button))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(false)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	theme = UiKit.theme()
	visible = false
	_close.visible = show_close
	if not body_scrolls:
		_body.scroll.remove_child(content)
		_frame.remove_child(_body)
		_body.queue_free()
		_body = null
		_frame.add_child(content)
		_frame.move_child(content, footer.get_index())
	set_title(title)
	if modal:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_dim = ColorRect.new()
		_dim.name = "Dim"
		_dim.color = Color(0.18, 0.11, 0.06, 0.55)
		_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_dim.gui_input.connect(func(e: InputEvent) -> void:
			if tap_outside_closes and e is InputEventMouseButton and e.pressed:
				dismiss())
		add_child(_dim)
	else:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.add_child(card)
	content.minimum_size_changed.connect(_queue_place)
	top.minimum_size_changed.connect(_queue_place)
	footer.minimum_size_changed.connect(_queue_place)
	UiScale.layout_changed.connect(_queue_place)


func set_title(text: String) -> void:
	title = text
	_tab_label.text = text
	_tab.visible = text != ""
	_queue_place()


## Adds a button to the fixed footer. Buttons share the width.
func add_action(button: Control) -> Control:
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(button)
	return button


func is_open() -> bool:
	return _open


func close_button() -> WoodBadge:
	return _close


## Play-test 13: shows the Back button; pressing it closes this panel and calls
## `action` (which opens the panel it came from). An empty Callable hides it.
func set_back(action: Callable) -> void:
	_back_action = action
	_back.visible = action.is_valid()
	if _open:
		_lead.visible = show_close and not UiScale.is_phone() and not _back.visible
	_queue_place()


func back_button() -> WoodBadge:
	return _back


func has_back() -> bool:
	return _back_action.is_valid()


func go_back() -> void:
	var action := _back_action
	AudioManager.play("click")
	close()
	if action.is_valid():
		action.call()


## The scrolling body with its scroll hints (null when `body_scrolls` is off).
func body() -> FadeScroll:
	return _body


## The largest rectangle the panel may take right now: 92% x 88% of the safe
## area (at most 720 wide), above the on-screen keyboard. For tests.
## The share of the safe area's height a panel may take.
static func height_share(safe_height: float) -> float:
	return SHORT_HEIGHT_SHARE if safe_height <= SHORT_BELOW else HEIGHT_SHARE


func limits() -> Rect2:
	return _limits


## Width the body content can have without making the panel scroll sideways,
## on the screen as it is now (before the panel has been opened, too).
func body_room() -> float:
	if not is_inside_tree():
		return MAX_WIDTH
	var view := get_viewport_rect().size
	var m := UiKit.safe_margins(get_viewport())
	var max_w := floorf(minf(maxf(view.x - m.x - m.z, 1.0) * WIDTH_SHARE, MAX_WIDTH))
	var bar := _body.scroll.get_v_scroll_bar().get_combined_minimum_size().x if _body != null else 0.0
	return max_w - card.get_theme_stylebox("panel").get_minimum_size().x - bar


func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	AudioManager.play("click", 1.05, -3.0)
	_kill_tween()
	if _body != null:
		_body.scroll.scroll_vertical = 0
	_place()
	set_process_internal(true)
	set_process_input(true)
	card.scale = Vector2.ONE
	card.modulate.a = 1.0
	if _dim != null:
		_dim.modulate.a = 1.0
	if not animate:
		return
	_tween = _new_tween()
	if _dim != null:
		_dim.modulate.a = 0.0
		_tween.tween_property(_dim, "modulate:a", 1.0, 0.16)
	# The card fades in with a small pop; its place never moves.
	card.modulate.a = 0.0
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.94, 0.94)
	_tween.tween_property(card, "modulate:a", 1.0, 0.12)
	_tween.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _new_tween() -> Tween:
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	return tw


func _kill_tween() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _open:
		_place_queued = true          # texts changed length
	# Internal process, so subclasses with their own _process keep this.
	if what == NOTIFICATION_INTERNAL_PROCESS and _open:
		if _place_queued or _fit_key() != _fitted or not _covers_screen() or _wants_room():
			_place()


## A tap outside a panel that is not modal (the info card). It is not
## swallowed: the same tap may open another card or start the joystick.
func _input(event: InputEvent) -> void:
	if not _open or modal or not tap_outside_closes:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and not card.get_global_rect().has_point(event.position):
		dismiss()


## Everything the fit depends on besides the content.
func _fit_key() -> Array:
	var vp := get_viewport()
	return [get_viewport_rect().size, UiKit.safe_margins(vp), UiKit.keyboard_height(vp)]


func _covers_screen() -> bool:
	return global_position.is_equal_approx(Vector2.ZERO) and size.is_equal_approx(get_viewport_rect().size)


## Play-test 25: the content grew after the last fit without a word (a row's
## text wrapped onto a second line once the row had its width, on a card
## whose rows change while it is open) and the card has room to grow: fit
## again, once for each height the content asks for.
func _wants_room() -> bool:
	if card == null or _limits.size.y <= 0.0:
		return false
	var need := _natural_size().y
	if need <= card.size.y + 0.5 or card.size.y >= _limits.size.y - 0.5 or is_equal_approx(need, _grow_seen):
		return false
	_grow_seen = need
	_growing = true
	return true


## Asks for a new fit on the next frame (never more than one per frame, so a
## content that keeps changing its size cannot stall the game).
func _queue_place() -> void:
	_place_queued = true


static func _has_visible_child(box: Container) -> bool:
	for c in box.get_children():
		if c is Control and (c as Control).visible and not c.is_queued_for_deletion():
			return true
	return false


## Size the card needs to show everything without scrolling.
func _natural_size() -> Vector2:
	var s := card.get_combined_minimum_size()
	if _body != null:
		s.y += content.get_combined_minimum_size().y - _body.get_combined_minimum_size().y
	return s


## The room a panel may use: the safe area, cut short by the keyboard.
func _free_rect() -> Rect2:
	var view := get_viewport_rect().size
	var m := UiKit.safe_margins(get_viewport())
	var bottom := maxf(m.w, UiKit.keyboard_height(get_viewport()))
	return Rect2(m.x, m.y, maxf(view.x - m.x - m.z, 1.0), maxf(view.y - m.y - bottom, 1.0))


## Fits the card: size from the content, inside the limits, centred.
func _place() -> void:
	if not is_inside_tree() or _stage == null:
		return
	_place_queued = false
	# (a fit asked for by anything else starts the count again: see _wants_room)
	if not _growing:
		_grow_seen = -1.0
	_growing = false
	_fitted = _fit_key()
	if not _covers_screen():
		global_position = Vector2.ZERO
		size = get_viewport_rect().size
	top.visible = _has_visible_child(top)
	footer.visible = _has_visible_child(footer)
	for b in footer.get_children():
		if b is Button and b.has_meta("_wrap_min_w"):
			UiKit.wrap_words(b as Button)      # the language may have changed
	# A phone has no room for a spacer that mirrors the close button.
	_lead.visible = show_close and not UiScale.is_phone() and not _back.visible
	var view := get_viewport_rect().size
	var m := UiKit.safe_margins(get_viewport())
	var safe := Rect2(m.x, m.y, maxf(view.x - m.x - m.z, 1.0), maxf(view.y - m.y - m.w, 1.0))
	var free := _free_rect()
	var max_w := floorf(minf(safe.size.x * WIDTH_SHARE, MAX_WIDTH))
	var max_h := floorf(minf(safe.size.y * height_share(safe.size.y), free.size.y))
	# (review of December 2026: every panel in the centre of the free room.
	# The info card used to keep clear of the HUD toolbar and stood in the top
	# half of a phone; now the toolbar steps aside while the card is over it.)
	var area := free
	_limits = Rect2(Vector2(free.position.x + (free.size.x - max_w) * 0.5, area.position.y + (area.size.y - max_h) * 0.5), Vector2(max_w, max_h))
	var sb := card.get_theme_stylebox("panel")
	# Body content wider than the panel may be (a long word in a narrow
	# language on a phone): the panel keeps its width and the body scrolls
	# sideways too, rather than push the card and its close button off screen.
	if _body != null:
		var bar := _body.scroll.get_v_scroll_bar().get_combined_minimum_size().x
		var too_wide := content.get_combined_minimum_size().x + bar > max_w - sb.get_minimum_size().x + 0.5
		var mode := ScrollContainer.SCROLL_MODE_SHOW_NEVER if too_wide else ScrollContainer.SCROLL_MODE_DISABLED
		if _body.scroll.horizontal_scroll_mode != mode:
			_body.scroll.horizontal_scroll_mode = mode
	# Width first: wrapped text needs it to know its height.
	var w := minf(maxf(card_min_size.x, card.get_combined_minimum_size().x), max_w)
	# Title: one line, cut with an ellipsis when the card is narrow.
	var room := w - sb.get_minimum_size().x - 60.0
	if show_close:
		room -= CLOSE_SIZE + 8.0
	if _lead.visible or _back.visible:
		room -= CLOSE_SIZE + 8.0
	# v5 (10.2): measured in the language on screen; a long title gets smaller letters first.
	var shown := _tab_label.atr(title)
	var wanted := UiKit.font().get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x + 14.0
	var title_size := TITLE_SIZE
	if wanted > room and room > 40.0:
		title_size = maxi(int(floor(TITLE_SIZE * room / wanted)), int(TITLE_SIZE * 0.6))
		wanted = UiKit.font().get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x + 14.0
	_tab_label.add_theme_font_size_override("font_size", title_size)
	_tab_label.custom_minimum_size.x = maxf(minf(wanted, room), 40.0)
	if not is_equal_approx(card.size.x, w):
		card.size.x = w
		# The content wraps to the new width on the next layout pass; fit again then.
		_place_queued = true
	var h := minf(maxf(card_min_size.y, _natural_size().y), max_h)
	card.size = Vector2(w, h)
	# (A container never gets smaller than its content: card.size is what it really is.)
	var pos := Vector2(free.position.x + (free.size.x - card.size.x) * 0.5, area.position.y + (area.size.y - card.size.y) * 0.5)
	# Last resort, should the fixed parts still not fit: the close button
	# (top-right) stays on screen and inside the safe area.
	if card.size.x > free.size.x:
		pos.x = free.end.x - card.size.x
	if card.size.y > free.size.y:
		pos.y = free.position.y
	card.position = pos.floor()
	card.pivot_offset = card.size * 0.5


# ---------------------------------------------------------------- closing
## Closed by the player.
func dismiss() -> void:
	if not _open:
		return
	dismissed.emit()
	close()


func close() -> void:
	if not _open:
		return
	_open = false
	set_process_internal(false)
	set_process_input(false)
	AudioManager.play("click", 0.9, -5.0)
	_kill_tween()
	if not animate:
		visible = false
		closed.emit()
		return
	_tween = _new_tween()
	if _dim != null:
		_tween.tween_property(_dim, "modulate:a", 0.0, 0.14)
	_tween.tween_property(card, "modulate:a", 0.0, 0.12)
	_tween.chain().tween_callback(func() -> void: visible = false)
	closed.emit()


## Hides the panel at once, without sound or signals (its screen went away).
func hide_now() -> void:
	_open = false
	set_process_internal(false)
	set_process_input(false)
	_kill_tween()
	visible = false
