class_name InfoCard
extends Control
## The card that opens when an object is tapped: a bottom sheet in portrait, a
## right-side panel in landscape (about 35% of the screen). The game keeps
## running; the content is rebuilt from the Tappable's dictionary while open.
##
## Dictionary keys: title, icon, description, rows, buttons.
## Row kinds: {label, value} | {label, bar: [now, max], icon, button} |
##            {recipe: {inputs, output, count}}
## Button: {text, action: Callable, disabled}

const SHARE := 0.35

var _panel: PanelContainer
var _title: Label
var _icon: TextureRect
var _desc: Label
var _rows: VBoxContainer
var _buttons: HBoxContainer
var _target: Tappable
var _signature: String = ""
var _slow: float = 0.0
var _tween: Tween
var _shown: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	_panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(48, 48)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(_icon)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 28)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	header.add_child(_title)
	var close_btn := HudIconButton.new("close", UiKit.RED, 44.0)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)
	v.add_child(header)
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.add_theme_font_size_override("font_size", 17)
	_desc.add_theme_color_override("font_color", Color("8a6f55"))
	v.add_child(_desc)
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


## True if a canvas position is on the card (taps there are not world taps).
func covers(pos: Vector2) -> bool:
	return _shown and _panel.get_global_rect().has_point(pos)


func _portrait() -> bool:
	var s := get_viewport_rect().size
	return s.x < s.y


## Rect of the card when shown (hidden = slid off the edge).
func _rect(shown: bool) -> Rect2:
	var s := get_viewport_rect().size
	if _portrait():
		var h := maxf(s.y * SHARE, 300.0)
		return Rect2(8, s.y - h - 8 if shown else s.y + 8, s.x - 16, h)
	var w := clampf(s.x * SHARE, 340.0, 520.0)
	return Rect2(s.x - w - 10 if shown else s.x + 10, 84, w, s.y - 100)


func _layout() -> void:
	var r := _rect(_shown)
	_panel.position = r.position
	_panel.size = r.size


func open(t: Tappable) -> void:
	if t == null or not is_instance_valid(t):
		return
	var was := _shown
	_target = t
	_signature = ""
	_refresh(true)
	_shown = true
	_panel.visible = true
	if not was:
		var from := _rect(false)
		_panel.position = from.position
		_panel.size = from.size
		_slide(_rect(true).position, false)
		AudioManager.play("click", 1.1, -4.0)


func close() -> void:
	if not _shown:
		return
	_shown = false
	_target = null
	_slide(_rect(false).position, true)
	AudioManager.play("click", 0.9, -6.0)


func _slide(to: Vector2, hide_after: bool) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.tween_property(_panel, "position", to, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if hide_after:
		_tween.tween_callback(func() -> void: _panel.visible = false)


func _process(delta: float) -> void:
	if not _shown:
		return
	if _target == null or not is_instance_valid(_target) or not _target.is_visible_in_tree() or _target.collision_layer == 0:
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
	_title.text = str(d.get("title", ""))
	_icon.texture = d.get("icon")
	_icon.visible = _icon.texture != null
	_desc.text = str(d.get("description", ""))
	_desc.visible = _desc.text != ""
	for c in _rows.get_children():
		c.queue_free()
	for c in _buttons.get_children():
		c.queue_free()
	for row: Dictionary in d.get("rows", []):
		_rows.add_child(_make_row(row))
	for b: Dictionary in d.get("buttons", []):
		_buttons.add_child(_make_button(b, true))
	_buttons.visible = not (d.get("buttons", []) as Array).is_empty()
	_layout()


func _make_button(b: Dictionary, wide: bool) -> Button:
	var btn := Button.new()
	btn.text = str(b.get("text", ""))
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = bool(b.get("disabled", false))
	btn.add_theme_font_size_override("font_size", 18)
	if wide:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 46)
	else:
		btn.custom_minimum_size = Vector2(84, 36)
	var action: Callable = b.get("action", Callable())
	btn.pressed.connect(func() -> void:
		if action.is_valid():
			action.call()
		AudioManager.play("click")
		_signature = ""
		if _target != null and is_instance_valid(_target):
			_refresh(true))
	return btn


static func _small_icon(tex: Texture2D, px: float = 30.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t


static func _text(s: String, size: int, color: Color = UiKit.TEXT_DARK) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_row(row: Dictionary) -> Control:
	var panel := PanelContainer.new()
	var sb := UiKit.stylebox(Color("f3ecd9"), 12)
	sb.set_content_margin_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	panel.add_theme_stylebox_override("panel", sb)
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
			h.add_child(_text("Makes", 18, Color("8a6f55")))
		else:
			h.add_child(_text("→" if UiKit.font().has_char(0x2192) else ">", 22, Color("8a6f55")))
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
		track.custom_minimum_size = Vector2(0, 10)
		track.max_value = maxf(float(bar[1]), 1.0)
		track.value = float(bar[0])
		track.add_theme_stylebox_override("background", UiKit.stylebox(Color("d9d2c0"), 5))
		var fill := UiKit.stylebox(UiKit.GREEN, 5)
		fill.set_content_margin_all(0)
		track.add_theme_stylebox_override("fill", fill)
		col.add_child(track)
		h.add_child(col)
		if row.has("button"):
			h.add_child(_make_button(row["button"], false))
		return panel
	var label := _text(str(row.get("label", "")), 17, Color("8a6f55"))
	h.add_child(label)
	var value := _text(str(row.get("value", "")), 17)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(value)
	return panel
