class_name PaperCard
extends Control
## The one panel every menu and popup is built from: a cream paper card with
## a fabric title tab, a round wooden close button and ink text. It slides up
## from the bottom with a slight paper flutter.
##
## Modal cards (the default) dim the screen and sit in the centre. Docked
## cards (`modal = false`) are placed by their owner with set_dock_rect().

signal closed

@export var title: String = ""
@export var modal: bool = true
@export var card_min_size: Vector2 = Vector2(440, 0)
## Tapping the dim area closes the card.
@export var dismissable: bool = true
@export var show_close: bool = true

## Add the card's content here.
var content: VBoxContainer
var card: PanelContainer

var _dim: ColorRect
var _center: CenterContainer
var _tab: PanelContainer
var _tab_label: Label
var _close: WoodBadge
var _tween: Tween
var _open: bool = false
var _dock: Rect2 = Rect2()
## Room kept free around a modal card: notches, home indicator, keyboard.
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
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 22)
	card.add_child(margin)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(overlay)
	_tab = UiKit.panel("FabricTab")
	_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab.anchor_left = 0.5
	_tab.anchor_right = 0.5
	_tab.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tab.offset_top = -44.0
	_tab_label = UiKit.label("", 26, "WoodLabel")
	_tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tab.add_child(_tab_label)
	overlay.add_child(_tab)
	_close = WoodBadge.new("close", 50.0, "red")
	_close.anchor_left = 1.0
	_close.anchor_right = 1.0
	_close.offset_left = -38.0
	_close.offset_right = 12.0
	_close.offset_top = -40.0
	_close.offset_bottom = 10.0
	_close.pressed.connect(close)
	overlay.add_child(_close)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	visible = false
	_close.visible = show_close
	set_title(title)
	if modal:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_dim = ColorRect.new()
		_dim.color = Color(0.18, 0.11, 0.06, 0.55)
		_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_dim.gui_input.connect(func(e: InputEvent) -> void:
			if dismissable and e is InputEventMouseButton and e.pressed:
				close())
		add_child(_dim)
		_center = CenterContainer.new()
		_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_center)
		card.custom_minimum_size = card_min_size
		_center.add_child(card)
	else:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(card)


func set_title(text: String) -> void:
	title = text
	_tab_label.text = text
	_tab.visible = text != ""


func is_open() -> bool:
	return _open


## Rect of a docked card while shown; it slides in from `from`.
func set_dock_rect(shown: Rect2) -> void:
	_dock = shown
	if not modal and _open:
		card.position = shown.position
		card.size = shown.size


func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	AudioManager.play("click", 1.05, -3.0)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_parallel(true)
	var view := get_viewport_rect().size
	if modal:
		_dim.modulate.a = 0.0
		_tween.tween_property(_dim, "modulate:a", 1.0, 0.18)
		_place_center()
		_center.position.y = view.y
		_tween.tween_property(_center, "position:y", _insets.y, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		card.size = _dock.size
		card.position = Vector2(_dock.position.x, view.y + 20.0)
		_tween.tween_property(card, "position", _dock.position, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Paper flutter: a small wobble that settles.
	card.pivot_offset = (card.size if card.size.x > 0.0 else card_min_size) * 0.5
	card.rotation = 0.035
	_tween.tween_property(card, "rotation", -0.012, 0.2).set_delay(0.08)
	_tween.chain().tween_property(card, "rotation", 0.0, 0.16)
	set_process_internal(modal)


func _notification(what: int) -> void:
	# Internal process, so subclasses with their own _process keep this.
	if what == NOTIFICATION_INTERNAL_PROCESS and modal and _open:
		if (_tween == null or not _tween.is_running()) and _wanted_insets() != _insets:
			_place_center()


## Notch margins, and the on-screen keyboard while it is up.
func _wanted_insets() -> Vector4:
	var s := UiKit.safe_margins(get_viewport())
	s.w = maxf(s.w, UiKit.keyboard_height(get_viewport()))
	return s


## Fits the centring area of a modal card inside the free part of the screen.
func _place_center() -> void:
	_insets = _wanted_insets()
	_center.offset_left = _insets.x
	_center.offset_top = _insets.y
	_center.offset_right = -_insets.z
	_center.offset_bottom = -_insets.w


## Free room around the card (left, top, right, bottom), for tests.
func insets() -> Vector4:
	return _insets


func close() -> void:
	if not _open:
		return
	_open = false
	set_process_internal(false)
	AudioManager.play("click", 0.9, -5.0)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_parallel(true)
	var view := get_viewport_rect().size
	card.rotation = 0.0
	if modal:
		_tween.tween_property(_dim, "modulate:a", 0.0, 0.16)
		_tween.tween_property(_center, "position:y", view.y, 0.2).set_ease(Tween.EASE_IN)
	else:
		_tween.tween_property(card, "position:y", view.y + 20.0, 0.2).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(func() -> void: visible = false)
	closed.emit()
