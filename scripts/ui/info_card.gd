class_name InfoCard
extends Control
## The card that opens when an object is tapped. It is a FitPanel that does
## not dim the screen (the game keeps running): sized to its content, in the
## centre of the safe area. Its content is rebuilt from the Tappable's
## dictionary while open; the rows scroll if there are many, the action
## buttons stay at the bottom. It closes with its close button or a tap
## anywhere outside it (v5, Section 10.5).
##
## Dictionary keys: title, icon, description, rows, buttons; "portrait" (an
## appearance dictionary: a person's card) and "side" (play-test 16: compact
## rows beside the icon or portrait, so a person's card fits a phone held
## sideways; a row there may be {"items": [[icon, count], ...]}).
## Row kinds: {label, value} | {label, bar: [now, max], icon, button} |
##            {recipe: {inputs, output, count}}
## Button: {text, action: Callable, disabled}

const WIDTH := 400.0
## Review of December 2026: on a phone held sideways the card is this wide and
## its rows stand two abreast: there is the width for it, and a card of six
## rows fits the 350 units of height without scrolling.
const WIDE_WIDTH := 680.0
const WIDE_BELOW := 520.0      # screens no taller than this (in units) and wider than tall
## Rows that hold a button are list rows: at least 72 tall (v4, Section 2.4).
const ROW_WITH_BUTTON := 72.0

## The node whose card is open (helpers show their job badge meanwhile).
static var open_owner: Node

var _paper: FitPanel
var _icon: TextureRect
var _portrait: CharacterPortrait
var _portrait_look: String = ""
var _desc: Label
var _rows: VBoxContainer
var _side: VBoxContainer
var _target: Tappable
var _signature: String = ""
var _slow: float = 0.0
var _shown: bool = false
## Opened from the toolbar: the card only shows, it cannot act.
var _read_only: bool = false
var _two: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper = FitPanel.create("", Vector2(WIDTH, 0), false)
	_paper.tap_outside_closes = true
	add_child(_paper)
	_paper.closed.connect(_on_paper_closed)
	var v := _paper.content
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	_icon = UiKit.icon_rect(null, 44)
	header.add_child(_icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	header.add_child(col)
	_desc = UiKit.wrapped("", 16, "MutedLabel")
	_desc.custom_minimum_size.x = 120.0     # fits beside the icon on the narrowest phone
	col.add_child(_desc)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 4)
	col.add_child(_side)
	v.add_child(header)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 12)
	v.add_child(_rows)


func is_open() -> bool:
	return _shown


func target() -> Tappable:
	return _target


func title_text() -> String:
	return _paper.title


## True if a canvas position is on the card (taps there are not world taps).
func covers(pos: Vector2) -> bool:
	return _shown and _paper.card.get_global_rect().has_point(pos)


## The FitPanel that shows the card (layout tests).
func paper() -> FitPanel:
	return _paper


func open(t: Tappable, read_only: bool = false) -> void:
	if t == null or not is_instance_valid(t):
		return
	_target = t
	_read_only = read_only
	open_owner = t.get_parent()
	_signature = ""
	_shown = true
	_refresh(true)
	_paper.set_back(Callable())      # play-test 13: set again by whoever opened it from a panel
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
	if two_columns() != _two:
		_signature = ""          # the phone was turned: laid out again
		_refresh(true)
	if _slow >= 0.25:
		_slow = 0.0
		_refresh(false)


## True on a phone held sideways (wide and short): rows two abreast.
func two_columns() -> bool:
	if not is_inside_tree():
		return false
	var view := get_viewport_rect().size
	return view.x > view.y and view.y <= WIDE_BELOW


static func _sign(d: Dictionary) -> String:
	var parts: Array = [d.get("title", ""), d.get("description", ""), str(d.get("portrait", ""))]
	for row: Dictionary in d.get("rows", []) + d.get("side", []):
		parts.append(str(row.get("label", "")) + str(row.get("value", "")) + str(row.get("bar", "")) + str(row.get("recipe", "")) + str(row.get("items", "")))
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
	var look: Variant = d.get("portrait")
	# Play-test 14: a person's card (the farmer) shows them beside the text.
	# Made the first time it is needed (it is a little 3D world of its own).
	if look is Dictionary and _portrait == null:
		_portrait = CharacterPortrait.new(false, 160)
		_portrait.custom_minimum_size = Vector2(72, 72)
		_portrait.set_framing("bust")
		_icon.add_sibling(_portrait)
	if _portrait != null:
		_portrait.visible = look is Dictionary
	if look is Dictionary and str(look) != _portrait_look:
		_portrait_look = str(look)
		_portrait.set_look(AppearanceData.from_dict(look))
	_desc.text = str(d.get("description", ""))
	_desc.visible = _desc.text != ""
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	for row: Dictionary in d.get("side", []):
		_side.add_child(side_row(row))
	_side.visible = _side.get_child_count() > 0
	(_icon.get_parent() as Control).visible = _desc.text != "" or _side.visible or _icon.visible or (_portrait != null and _portrait.visible)
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for c in _paper.footer.get_children():
		_paper.footer.remove_child(c)
		c.queue_free()
	var after := func() -> void:
		_signature = ""
		if _target != null and is_instance_valid(_target):
			_refresh(true)
	_two = two_columns()
	_paper.card_min_size.x = WIDE_WIDTH if _two else WIDTH
	_rows.add_theme_constant_override("separation", 6 if _two else 12)
	_paper.compact = _two
	# (sideways every unit of height counts: a smaller icon, lower buttons)
	_icon.custom_minimum_size = Vector2(32, 32) if _two else Vector2(44, 44)
	# The width a row has: half the body when they stand two abreast.
	var body := minf(_paper.card_min_size.x - 40.0, _paper.body_room())
	var half := floorf((body - PAIR_GAP) * 0.5)
	var line: HBoxContainer = null
	for row: Dictionary in d.get("rows", []):
		var whole: bool = not _two or row.has("note") or bool(row.get("wide", false))
		var ctl := make_row(row, _read_only, after, body if whole else half)
		if whole:
			line = null
			_rows.add_child(ctl)
			continue
		if line == null or line.get_child_count() >= 2:
			line = HBoxContainer.new()
			line.add_theme_constant_override("separation", int(PAIR_GAP))
			_rows.add_child(line)
		ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ctl.custom_minimum_size.x = half
		line.add_child(ctl)
	var buttons: Array = [] if _read_only else d.get("buttons", []).duplicate()
	# Play-test 3: a building that sells upgrades opens them from its card.
	var station := UpgradeStation.for_building(_target.get_parent()) if not _read_only else null
	if station != null and station.is_open():
		buttons.append({"text": "Upgrades", "action": func() -> void:
			close()
			station.open_panel()})
	# Sideways, a card's one button takes the cell left free beside its last
	# row, if there is one: a line of the card's height saved.
	if _two and buttons.size() == 1 and line != null and line.get_child_count() == 1:
		var beside := make_button(buttons[0], true, after)
		beside.custom_minimum_size = Vector2(half, 48)
		line.add_child(beside)
		buttons.clear()
	for b: Dictionary in buttons:
		var wide := make_button(b, true, after)
		if _two:
			wide.custom_minimum_size.y = 48
		_paper.footer.add_child(wide)


## Play-test 16: a compact line beside the portrait: a label and a bar, a
## label and a value, or a row of item icons with their counts.
static func side_row(row: Dictionary) -> Control:
	if row.has("items"):
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 2)
		for it: Array in row["items"]:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 1)
			h.add_child(_small_icon(it[0], 28.0))
			h.add_child(_text("x%d" % int(it[1]), 16))
			flow.add_child(h)
		if (row["items"] as Array).is_empty() and row.has("empty"):
			flow.add_child(_text(str(row["empty"]), 15, UiKit.MUTED))
		return flow
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	var name_label := _text(str(row.get("label", "")), 16, UiKit.MUTED)
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	if row.has("bar"):
		# The label and the count on a line, the bar under them (narrow phones).
		var bar: Array = row["bar"]
		top.add_child(_text("%d/%d" % [int(bar[0]), int(bar[1])], 16))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.add_child(top)
		var track := ProgressBar.new()
		track.show_percentage = false
		track.custom_minimum_size = Vector2(40, 12)
		track.max_value = maxf(float(bar[1]), 1.0)
		track.value = float(bar[0])
		col.add_child(track)
		return col
	else:
		var value := _text(str(row.get("value", "")), 16)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top.add_child(value)
	return top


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


const PAIR_GAP := 12.0

## One row of a card. With `read_only`, row buttons are left out. `room` is
## the width the row will have (0: unknown), to share between its label and
## its value.
static func make_row(row: Dictionary, read_only: bool = false, after: Callable = Callable(), room: float = 0.0) -> Control:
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
	if row.has("note"):
		# A line of advice across the whole card (play-test 17).
		var note := UiKit.wrapped(str(row["note"]), 16, "MutedLabel")
		note.name = "Note"
		note.custom_minimum_size.x = 140.0
		return note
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
	if row.get("icon") != null:
		h.add_child(_small_icon(row["icon"]))      # (play-test 14: what the farmer carries)
	var label := _text(str(row.get("label", "")), 17, UiKit.MUTED, false)
	# A long name wraps rather than make the card wider than a phone.
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 80.0
	h.add_child(label)
	var value := _text(str(row.get("value", "")), 17)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.custom_minimum_size.x = 110.0
	h.add_child(value)
	# Review of December 2026: the label takes the width of its words (up to
	# 45% of the row) and the value has the rest. They shared the row 60 to 40
	# whatever they said: "Route" had most of the line and "Serves the
	# checkout" broke in two beside it.
	var words := UiKit.font_regular().get_string_size(label.atr(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x + 6.0
	if room > 0.0:
		# (the row is not in the tree yet: its padding is read from the theme)
		var pad := UiKit.theme().get_stylebox("panel", "RowPanel").get_minimum_size().x
		var inner := room - pad - 8.0 - (40.0 if row.get("icon") != null else 0.0)
		label.custom_minimum_size.x = clampf(words, 60.0, maxf(minf(inner * 0.45, inner - value.custom_minimum_size.x), 80.0))
	else:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_stretch_ratio = 1.5
	return panel
