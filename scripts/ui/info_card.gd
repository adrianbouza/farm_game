class_name InfoCard
extends Control
## The card that opens when an object is tapped. It is a docked PaperCard (no
## dimming; the game keeps running) and its content is rebuilt from the
## Tappable's dictionary while open.
##   phone            a bottom sheet that opens at 45% of the height (60% in
##                    landscape) and grows to 90% on a swipe up
##   tablet, desktop  a panel on the right in landscape (about 35% of the
##                    screen), across the bottom in portrait; it stays clear of
##                    the Menu badge and the toolbar
##
## Dictionary keys: title, icon, description, rows, buttons.
## Row kinds: {label, value} | {label, bar: [now, max], icon, button} |
##            {recipe: {inputs, output, count}}
## Button: {text, action: Callable, disabled}

const SHARE := 0.35
## Rows that hold a button are list rows: at least 72 tall (v4, Section 2.4).
const ROW_WITH_BUTTON := 72.0

## The node whose card is open (helpers show their job badge meanwhile).
static var open_owner: Node

var _paper: PaperCard
var _icon: TextureRect
var _desc: Label
var _rows: VBoxContainer
var _buttons: HBoxContainer
var _target: Tappable
var _signature: String = ""
var _slow: float = 0.0
var _shown: bool = false
## Opened from the toolbar: the card only shows, it cannot act.
var _read_only: bool = false
## Set by the HUD (screen units): the docked card starts below `dock_top`
## (the Menu badge) and keeps clear of the toolbar rectangle.
var dock_top: float = 84.0
var toolbar: Rect2 = Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper = PaperCard.create("", Vector2.ZERO, false)
	_paper.scroll_content = false
	add_child(_paper)
	_paper.closed.connect(_on_paper_closed)
	var v := _paper.content
	v.add_theme_constant_override("separation", 12)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	_icon = UiKit.icon_rect(null, 44)
	header.add_child(_icon)
	_desc = UiKit.wrapped("", 16, "MutedLabel")
	header.add_child(_desc)
	v.add_child(header)
	var scroll := UiKit.scroll_list()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 12)
	scroll.add_child(_rows)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 12)
	v.add_child(_buttons)
	UiScale.layout_changed.connect(_layout)


func is_open() -> bool:
	return _shown


func target() -> Tappable:
	return _target


func title_text() -> String:
	return _paper.title


## True if a canvas position is on the card (taps there are not world taps).
func covers(pos: Vector2) -> bool:
	return _shown and _paper.card.get_global_rect().has_point(pos)


func _portrait() -> bool:
	var s := get_viewport_rect().size
	return s.x < s.y


## Where the docked card sits on tablets and desktop.
func _rect() -> Rect2:
	var s := get_viewport_rect().size
	var safe := UiKit.safe_margins(get_viewport())
	var has_bar := toolbar.size.x > 0.0
	if _portrait():
		var h := maxf(s.y * SHARE, 300.0)
		var right := toolbar.position.x - 12.0 if has_bar else s.x - safe.z - 12.0
		return Rect2(safe.x + 12.0, s.y - safe.w - 12.0 - h, right - safe.x - 12.0, h)
	var w := clampf(s.x * SHARE, 340.0, 520.0)
	var bottom := toolbar.position.y - 8.0 if has_bar else s.y - safe.w - 12.0
	return Rect2(s.x - safe.z - 12.0 - w, dock_top, w, bottom - dock_top)


func _layout() -> void:
	if _paper == null:
		return
	_paper.sheet_heights = [BottomSheet.PEEK_SHARE if _portrait() else BottomSheet.MIN_SHARE, BottomSheet.MAX_SHARE]
	_paper.set_dock_rect(_rect())


## The PaperCard that shows the card (layout tests).
func paper() -> PaperCard:
	return _paper


func open(t: Tappable, read_only: bool = false) -> void:
	if t == null or not is_instance_valid(t):
		return
	_target = t
	_read_only = read_only
	open_owner = t.get_parent()
	_signature = ""
	_shown = true
	_layout()
	_refresh(true)
	_paper.open()


func close() -> void:
	if not _shown:
		return
	_paper.close()


func _on_paper_closed() -> void:
	_shown = false
	_target = null
	open_owner = null


func _process(delta: float) -> void:
	if not _shown:
		return
	if _target == null or not is_instance_valid(_target) or (not _read_only and (not _target.is_visible_in_tree() or _target.collision_layer == 0)):
		close()
		return
	_slow += delta / maxf(Engine.time_scale, 0.001)
	if _slow >= 0.25:
		_slow = 0.0
		_refresh(false)


static func _sign(d: Dictionary) -> String:
	var parts: Array = [d.get("title", ""), d.get("description", "")]
	for row: Dictionary in d.get("rows", []):
		parts.append(str(row.get("label", "")) + str(row.get("value", "")) + str(row.get("bar", "")) + str(row.get("recipe", "")))
		if row.has("button"):
			parts.append(str(row["button"].get("text", "")) + str(row["button"].get("disabled", false)))
	for b: Dictionary in d.get("buttons", []):
		parts.append(str(b.get("text", "")) + str(b.get("disabled", false)))
	return "|".join(parts)


func _refresh(force: bool) -> void:
	var d := _target.info()
	var sig := _sign(d)
	if sig == _signature:
		return
	# Do not rebuild under a finger that is about to release on a button.
	if not force and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_signature = sig
	_paper.set_title(str(d.get("title", "")))
	_icon.texture = d.get("icon")
	_icon.visible = _icon.texture != null
	_desc.text = str(d.get("description", ""))
	_desc.get_parent().visible = _desc.text != "" or _icon.visible
	for c in _rows.get_children():
		c.queue_free()
	for c in _buttons.get_children():
		c.queue_free()
	var after := func() -> void:
		_signature = ""
		if _target != null and is_instance_valid(_target):
			_refresh(true)
	for row: Dictionary in d.get("rows", []):
		_rows.add_child(make_row(row, _read_only, after))
	var buttons: Array = [] if _read_only else d.get("buttons", [])
	for b: Dictionary in buttons:
		_buttons.add_child(make_button(b, true, after))
	_buttons.visible = not buttons.is_empty()
	_layout()


static func make_button(b: Dictionary, wide: bool, after: Callable = Callable()) -> Button:
	# Row buttons sit on the right of their row: at least 96 x 56 (v4, 2.4).
	var btn := UiKit.button(str(b.get("text", "")), "green" if not wide else "", Vector2(0, 56) if wide else Vector2(96, 56), 18)
	if not wide:
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.disabled = bool(b.get("disabled", false))
	if wide:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var action: Callable = b.get("action", Callable())
	btn.pressed.connect(func() -> void:
		if action.is_valid():
			action.call()
		AudioManager.play("click")
		if after.is_valid():
			after.call())
	return btn


static func _small_icon(tex: Texture2D, px: float = 32.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t


static func _text(s: String, size: int, color: Color = UiKit.INK, bold: bool = true) -> Label:
	var l := UiKit.label(s, size, "NumberLabel" if bold else "")
	l.add_theme_color_override("font_color", color)
	return l


## One row of a card. With `read_only`, row buttons are left out.
static func make_row(row: Dictionary, read_only: bool = false, after: Callable = Callable()) -> Control:
	var panel := UiKit.panel("RowPanel")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	panel.add_child(h)
	if row.has("recipe"):
		var r: Dictionary = row["recipe"]
		var inputs: Dictionary = r.get("inputs", {})
		var first := true
		for key in inputs:
			if not first:
				h.add_child(_text("+", 20))
			first = false
			h.add_child(_text(str(int(inputs[key])), 20))
			h.add_child(_small_icon(UiKit.item_icon(StringName(key))))
		if inputs.is_empty():
			h.add_child(_text("Makes", 18, UiKit.MUTED))
		else:
			h.add_child(_text("→" if UiKit.font().has_char(0x2192) else ">", 22, UiKit.MUTED))
		h.add_child(_text(str(int(r.get("count", 1))), 20))
		h.add_child(_small_icon(UiKit.item_icon(r.get("output", &""))))
		var made := _text(Tappable.item_name(r.get("output", &"")), 18)
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.clip_text = true
		h.add_child(made)
		return panel
	if row.has("bar"):
		var bar: Array = row["bar"]
		if row.get("icon") != null:
			h.add_child(_small_icon(row["icon"]))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		var top := HBoxContainer.new()
		var name_label := _text(str(row.get("label", "")), 17)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.clip_text = true
		top.add_child(name_label)
		top.add_child(_text("%d/%d" % [int(bar[0]), int(bar[1])], 17))
		col.add_child(top)
		var track := ProgressBar.new()
		track.show_percentage = false
		track.custom_minimum_size = Vector2(60, 14)
		track.max_value = maxf(float(bar[1]), 1.0)
		track.value = float(bar[0])
		col.add_child(track)
		h.add_child(col)
		if row.has("button") and not read_only:
			h.add_child(make_button(row["button"], false, after))
			panel.custom_minimum_size.y = ROW_WITH_BUTTON
		return panel
	var label := _text(str(row.get("label", "")), 17, UiKit.MUTED, false)
	h.add_child(label)
	var value := _text(str(row.get("value", "")), 17)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.custom_minimum_size.x = 110.0
	h.add_child(value)
	return panel
