class_name InfoCard
extends Control
## The card that opens when an object is tapped: a bottom sheet in portrait, a
## right-side panel in landscape (about 35% of the screen). It is a docked
## PaperCard. The game keeps running; the content is rebuilt from the
## Tappable's dictionary while open.
##
## Dictionary keys: title, icon, description, rows, buttons.
## Row kinds: {label, value} | {label, bar: [now, max], icon, button} |
##            {recipe: {inputs, output, count}}
## Button: {text, action: Callable, disabled}

const SHARE := 0.35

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
## Space kept free at the bottom-right for the toolbar (set by the HUD).
var bottom_inset: float = 0.0
var top_inset: float = 84.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper = PaperCard.create("", Vector2.ZERO, false)
	add_child(_paper)
	_paper.closed.connect(_on_paper_closed)
	var v := _paper.content
	v.add_theme_constant_override("separation", 8)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	_icon = UiKit.icon_rect(null, 44)
	header.add_child(_icon)
	_desc = UiKit.muted("", 16)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Without a width a wrapping label asks for one column of letters (very tall).
	_desc.custom_minimum_size = Vector2(220, 0)
	_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_desc)
	v.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 8)
	v.add_child(_buttons)
	get_viewport().size_changed.connect(_layout)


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


func _rect() -> Rect2:
	var s := get_viewport_rect().size
	if _portrait():
		var h := maxf(s.y * SHARE, 300.0)
		return Rect2(8, s.y - h - 8 - bottom_inset, s.x - 16, h)
	var w := clampf(s.x * SHARE, 340.0, 520.0)
	return Rect2(s.x - w - 12, top_inset + 34.0, w, s.y - top_inset - 46.0 - bottom_inset)


func _layout() -> void:
	_paper.set_dock_rect(_rect())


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
	var btn := UiKit.button(str(b.get("text", "")), "green" if not wide else "", Vector2(0, 50) if wide else Vector2(92, 42), 18)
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


static func _small_icon(tex: Texture2D, px: float = 30.0) -> TextureRect:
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
		h.add_child(_text(Tappable.item_name(r.get("output", &"")), 18))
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
		track.custom_minimum_size = Vector2(0, 14)
		track.max_value = maxf(float(bar[1]), 1.0)
		track.value = float(bar[0])
		col.add_child(track)
		h.add_child(col)
		if row.has("button") and not read_only:
			h.add_child(make_button(row["button"], false, after))
		return panel
	var label := _text(str(row.get("label", "")), 17, UiKit.MUTED, false)
	h.add_child(label)
	var value := _text(str(row.get("value", "")), 17)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(value)
	return panel
