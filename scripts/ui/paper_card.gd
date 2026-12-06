class_name PaperCard
extends Control
## The one panel every menu and popup is built from: a cream paper card with
## a fabric title tab, a round wooden close button (56 x 56, top-right, inside
## the card) and ink text.
##
## It picks its presentation from UiScale (v4, Section 2.4):
##   phone            a bottom sheet (see BottomSheet): 92% of the width, 60 to
##                    90% of the height, a drag handle; swipe down or tap
##                    outside closes it
##   tablet, desktop  a centred card, at most 720 wide
## Docked cards (`modal = false`, the info card) do not dim the screen; off
## phones their owner places them with set_dock_rect().
## The card always stays inside the safe area and above the keyboard.

signal closed
## Closed by the player: close button, tap outside or swipe down.
signal dismissed

const MAX_WIDTH := 720.0
const CLOSE_SIZE := 56.0
const TITLE_SIZE := 24
const HANDLE_ROOM := 10

## Tests turn this off: cards then open, move and close without animation.
static var animate: bool = true

@export var title: String = ""
@export var modal: bool = true
@export var card_min_size: Vector2 = Vector2(440, 0)
## Tapping the dim area (or swiping the sheet down) closes the card.
@export var dismissable: bool = true
@export var show_close: bool = true
## The content scrolls when it is taller than the card. Cards that bring
## their own scrolling list turn this off.
var scroll_content: bool = true
## Heights of the phone sheet as shares of the screen, lowest first. Empty:
## as tall as the content needs, between 60% and 90%.
var sheet_heights: Array = []

## Add the card's content here.
var content: VBoxContainer
var card: PanelContainer

var _dim: ColorRect
var _stage: Control
var _pad: MarginContainer
var _frame: VBoxContainer
var _header: HBoxContainer
var _lead: Control
var _scroll: ScrollContainer
var _tab: PanelContainer
var _tab_label: Label
var _close: WoodBadge
var _grab: BottomSheet
var _tween: Tween
var _open: bool = false
var _sheet: bool = false
var _index: int = 0
var _dock: Rect2 = Rect2()
var _place_queued: bool = false
## Room kept free around the card: notches, home indicator, keyboard.
var _insets: Vector4 = Vector4.ZERO


static func create(p_title: String, min_size: Vector2 = Vector2(440, 0), p_modal: bool = true) -> PaperCard:
	var c: PaperCard = (load("res://scenes/ui/paper_card.tscn") as PackedScene).instantiate()
	c.title = p_title
	c.card_min_size = min_size
	c.modal = p_modal
	return c


func _init() -> void:
	# Built here so `content` is ready as soon as the card exists.
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	_pad = MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		_pad.add_theme_constant_override("margin_" + side, 0)
	card.add_child(_pad)
	_frame = VBoxContainer.new()
	_frame.add_theme_constant_override("separation", 12)
	_pad.add_child(_frame)
	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", 8)
	_header.custom_minimum_size = Vector2(0, CLOSE_SIZE)
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_header)
	_lead = Control.new()
	_lead.custom_minimum_size = Vector2(CLOSE_SIZE, CLOSE_SIZE)
	_lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(_lead)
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
	_close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_close.pressed.connect(dismiss)
	_header.add_child(_close)
	_scroll = UiKit.scroll_list()
	_scroll.follow_focus = true      # a focused text field scrolls into view
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame.add_child(_scroll)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(overlay)
	_grab = BottomSheet.new()
	_grab.dragged.connect(_on_drag)
	_grab.released.connect(_on_drag_end)
	overlay.add_child(_grab)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	theme = UiKit.theme()
	visible = false
	_close.visible = show_close
	if not scroll_content:
		_scroll.remove_child(content)
		_frame.remove_child(_scroll)
		_scroll.queue_free()
		_scroll = null
		_frame.add_child(content)
	set_title(title)
	if modal:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_dim = ColorRect.new()
		_dim.color = Color(0.18, 0.11, 0.06, 0.55)
		_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_dim.gui_input.connect(func(e: InputEvent) -> void:
			if dismissable and e is InputEventMouseButton and e.pressed:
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
	UiScale.layout_changed.connect(_queue_place)


func set_title(text: String) -> void:
	title = text
	_tab_label.text = text
	_tab.visible = text != ""
	_queue_place()


func is_open() -> bool:
	return _open


## True while the card is shown as a phone bottom sheet.
func is_sheet() -> bool:
	return _sheet


## The grab strip of the sheet (drag handle).
func grab() -> BottomSheet:
	return _grab


func close_button() -> WoodBadge:
	return _close


## Which of the sheet's heights is in use (0 = lowest).
func sheet_index() -> int:
	return _index


## Rect of a docked card while shown (tablet and desktop).
func set_dock_rect(shown: Rect2) -> void:
	_dock = shown
	if not modal and _open:
		_place()


func open() -> void:
	if _open:
		return
	_open = true
	_index = 0
	visible = true
	AudioManager.play("click", 1.05, -3.0)
	_kill_tween()
	_place()
	set_process_internal(true)
	if not animate:
		if modal:
			_dim.modulate.a = 1.0
		return
	var view := get_viewport_rect().size
	var target := card.position
	_tween = _new_tween()
	if modal:
		_dim.modulate.a = 0.0
		_tween.tween_property(_dim, "modulate:a", 1.0, 0.18)
	card.position.y = view.y + 20.0
	if _sheet:
		card.rotation = 0.0
		_tween.tween_property(card, "position:y", target.y, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(card, "position:y", target.y, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# Paper flutter: a small wobble that settles.
		card.pivot_offset = card.size * 0.5
		card.rotation = 0.035
		_tween.tween_property(card, "rotation", -0.012, 0.2).set_delay(0.08)
		_tween.chain().tween_property(card, "rotation", 0.0, 0.16)
	_tween.chain().tween_callback(_place)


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


func _moving() -> bool:
	return _tween != null and _tween.is_running()


func _notification(what: int) -> void:
	# Internal process, so subclasses with their own _process keep this.
	if what == NOTIFICATION_INTERNAL_PROCESS and _open:
		if not _grab.is_dragging() and (_place_queued or (not _moving() and (_wanted_insets() != _insets or not _covers_screen()))):
			_place()


## Notch margins, and the on-screen keyboard while it is up.
func _wanted_insets() -> Vector4:
	var s := UiKit.safe_margins(get_viewport())
	s.w = maxf(s.w, UiKit.keyboard_height(get_viewport()))
	return s


func _covers_screen() -> bool:
	return global_position.is_equal_approx(Vector2.ZERO) and size.is_equal_approx(get_viewport_rect().size)


## Asks for a new fit on the next frame (never more than one per frame, so a
## content that keeps changing its size cannot stall the game).
func _queue_place() -> void:
	_place_queued = true


## Size the card needs to show everything without scrolling.
func _natural_size() -> Vector2:
	var s := card.get_combined_minimum_size()
	if _scroll != null:
		s.y += content.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	return s


func _shares(view: Vector2) -> Array:
	if not sheet_heights.is_empty():
		return sheet_heights
	return [BottomSheet.share_for(view, _natural_size().y)]


## Where the card rests for the current screen, device and insets.
func _target_rect() -> Rect2:
	var view := get_viewport_rect().size
	var ins := _insets
	if _sheet:
		var shares := _shares(view)
		_index = clampi(_index, 0, shares.size() - 1)
		var safe := UiKit.safe_margins(get_viewport())
		var keyboard := ins.w if ins.w > safe.w else 0.0
		return BottomSheet.rect_for(view, safe, float(shares[_index]), keyboard)
	if not modal:
		return _dock
	var free := Rect2(ins.x + 12.0, ins.y + 12.0, view.x - ins.x - ins.z - 24.0, view.y - ins.y - ins.w - 24.0)
	var natural := _natural_size()
	var w := minf(minf(maxf(card_min_size.x, natural.x), MAX_WIDTH), free.size.x)
	var h := minf(maxf(card_min_size.y, natural.y), free.size.y)
	return Rect2(free.position + (free.size - Vector2(w, h)) * 0.5, Vector2(w, h))


## Fits the card for the current screen: presentation, size and position.
func _place() -> void:
	if not is_inside_tree() or _stage == null:
		return
	_place_queued = false
	if not _covers_screen():
		global_position = Vector2.ZERO
		size = get_viewport_rect().size
	_insets = _wanted_insets()
	_sheet = UiScale.is_phone()
	var safe := UiKit.safe_margins(get_viewport())
	var keyboard_up := _insets.w > safe.w
	# The sheet reaches the bottom edge; its content stays above the home indicator.
	_pad.add_theme_constant_override("margin_bottom", int(ceil(safe.w)) if _sheet and not keyboard_up else 0)
	_lead.visible = show_close and not _sheet
	_grab.visible = _sheet
	_grab.show_handle = dismissable or sheet_heights.size() > 1
	_grab.mouse_filter = Control.MOUSE_FILTER_STOP if _grab.show_handle else Control.MOUSE_FILTER_IGNORE
	# Room for the drag handle above the title.
	_pad.add_theme_constant_override("margin_top", HANDLE_ROOM if _sheet and _grab.show_handle else 0)
	var target := _target_rect()
	# Title: one line, cut with an ellipsis when the card is narrow.
	var sb := card.get_theme_stylebox("panel")
	var room := target.size.x - sb.get_minimum_size().x - 60.0
	if show_close:
		room -= (CLOSE_SIZE + 8.0) * (2.0 if _lead.visible else 1.0)
	var wanted := UiKit.font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x + 14.0
	_tab_label.custom_minimum_size.x = maxf(minf(wanted, room), 40.0)
	card.size = target.size
	card.position.x = target.position.x
	if not _moving():
		card.position.y = target.position.y
		card.rotation = 0.0
	# Grab strip: the top of the sheet, left of the close button.
	_grab.position = Vector2(-sb.get_margin(SIDE_LEFT), -sb.get_margin(SIDE_TOP))
	_grab.size = Vector2(card.size.x - (CLOSE_SIZE + sb.get_margin(SIDE_RIGHT) + 6.0 if show_close else 0.0), CLOSE_SIZE + sb.get_margin(SIDE_TOP) + HANDLE_ROOM)
	_grab.handle_y = sb.get_margin(SIDE_TOP) - 2.0


## Free room around the card (left, top, right, bottom), for tests.
func insets() -> Vector4:
	return _insets


# ---------------------------------------------------------------- sheet drag
func _on_drag(offset: float) -> void:
	if not _open or not _sheet or _moving():
		return
	var rest := _target_rect()
	var shares := _shares(get_viewport_rect().size)
	if offset >= 0.0:
		var can_go_down := dismissable or _index > 0
		card.size.y = rest.size.y
		card.position.y = rest.position.y + (offset if can_go_down else offset * 0.15)
	elif _index < shares.size() - 1:
		# Swipe up: the sheet grows towards its taller height.
		var keep := _index
		_index = shares.size() - 1
		var tall := _target_rect()
		_index = keep
		var top := maxf(rest.position.y + offset, tall.position.y)
		card.position.y = top
		card.size.y = rest.end.y - top


func _on_drag_end(offset: float, speed: float) -> void:
	if not _open or not _sheet:
		return
	var shares := _shares(get_viewport_rect().size)
	var down := offset > BottomSheet.SWIPE or (speed > BottomSheet.FLICK and offset > 8.0)
	var up := offset < -BottomSheet.SWIPE or (speed < -BottomSheet.FLICK and offset < -8.0)
	if down and _index > 0:
		_index -= 1
	elif down and dismissable:
		dismiss()
		return
	elif up:
		_index = mini(_index + 1, shares.size() - 1)
	var target := _target_rect()
	_kill_tween()
	if not animate:
		_place()
		return
	_tween = _new_tween()
	_tween.tween_property(card, "position:y", target.position.y, 0.16).set_ease(Tween.EASE_OUT)
	_tween.tween_property(card, "size:y", target.size.y, 0.16).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_callback(_place)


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
	AudioManager.play("click", 0.9, -5.0)
	_kill_tween()
	if not animate:
		visible = false
		closed.emit()
		return
	_tween = _new_tween()
	var view := get_viewport_rect().size
	card.rotation = 0.0
	if modal:
		_tween.tween_property(_dim, "modulate:a", 0.0, 0.16)
	_tween.tween_property(card, "position:y", view.y + 20.0, 0.2).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(func() -> void: visible = false)
	closed.emit()


## Hides the card at once, without sound or signals (its screen went away).
func hide_now() -> void:
	_open = false
	set_process_internal(false)
	_kill_tween()
	visible = false
