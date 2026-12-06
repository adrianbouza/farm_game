class_name FarmerEditor
extends Control
## "Create your farmer": the character on a turntable (drag to rotate), a top
## row of ready-made presets, one tab per slot with icon tiles and colour
## swatches, and Randomise / Undo / Done. Used in the new game flow and from
## the pause menu (changing the outfit is free).

signal done(appearance: Dictionary)
signal cancelled

## Set by the front end: the editor is a step of the new game flow.
var in_new_game_flow: bool = false

## tab: [title, option slot, colour slot ("" = none), tile framing]
const TABS := [
	["Body", "body", "", "full"], ["Skin", "skin", "", "head"], ["Face", "face", "", "head"],
	["Hair", "hair", "hair_color", "head"], ["Hat", "hat", "hat_color", "head"], ["Top", "top", "top_color", "torso"],
	["Bottom", "bottom", "bottom_color", "legs"], ["Boots", "boots", "boots_color", "legs"], ["Extra", "extra", "", "head"],
]

var look: AppearanceData
## Shown on the confirm button ("Done", or "Next" in the new game flow).
var done_text: String = "Done"
var show_cancel: bool = false

var _history: Array = []
var _tab: int = 0
var _turntable: CharacterPortrait
var _tab_buttons: Array = []
var _tiles: HFlowContainer
var _swatches: HFlowContainer
var _swatch_title: Label
var _undo: Button
var _layout: BoxContainer
var _left: Control
var _right: Control
var _margin: MarginContainer
var _title_tab: Control
var _back: Control


func _init() -> void:
	look = AppearanceData.preset(0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Opened as a front-end screen (not from the pause menu): step 3 of a new game.
	if get_parent() != null and not show_cancel and SceneRouter.screen == "farmer_editor":
		in_new_game_flow = true
		done_text = "Next"
		done.connect(func(look_dict: Dictionary) -> void:
			SceneRouter.draft["appearance"] = look_dict
			SceneRouter.go("name_farm"))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 58)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)
	_margin = margin
	_layout = BoxContainer.new()
	_layout.add_theme_constant_override("separation", 14)
	margin.add_child(_layout)

	# ---- left: turntable + buttons
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", 8)
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left.size_flags_stretch_ratio = 0.8
	_layout.add_child(_left)
	var stage := UiKit.panel("DarkPanel")
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left.add_child(stage)
	_turntable = CharacterPortrait.new(true, 512)
	_turntable.sway = 0.55
	_turntable.drag_to_rotate = true
	_turntable.custom_minimum_size = Vector2(200, 200)
	stage.add_child(_turntable)
	var hint := UiKit.label("Drag to turn", 15, "WoodLabel")
	hint.size_flags_vertical = Control.SIZE_SHRINK_END
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(hint)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_left.add_child(buttons)
	var dice := WoodBadge.new("dice", 60.0)
	dice.tooltip_text = "Randomise"
	dice.pressed.connect(_randomise)
	buttons.add_child(dice)
	_undo = UiKit.button("Undo", "", Vector2(104, 56), 22)
	_undo.pressed.connect(_on_undo)
	buttons.add_child(_undo)
	if show_cancel:
		var cancel := UiKit.button("Cancel", "", Vector2(110, 56), 22)
		cancel.pressed.connect(func() -> void: cancelled.emit())
		buttons.add_child(cancel)
	var ok := UiKit.button(done_text, "green", Vector2(140, 56), 24)
	ok.pressed.connect(func() -> void:
		AudioManager.play("click")
		done.emit(look.to_dict()))
	buttons.add_child(ok)

	# ---- right: presets, tabs, tiles, swatches
	_right = PanelContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.size_flags_stretch_ratio = 1.5
	_layout.add_child(_right)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_right.add_child(v)
	v.add_child(UiKit.muted("Pick a ready-made farmer, or make your own", 16))
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 6)
	v.add_child(presets)
	for i in AppearanceData.PRESETS.size():
		var tile := _tile(AppearanceData.preset(i), "bust", String(AppearanceData.PRESETS[i]["name"]), 78.0)
		tile.pressed.connect(func() -> void: _set_look(AppearanceData.preset(i)))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		presets.add_child(tile)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 4)
	tabs.add_theme_constant_override("v_separation", 4)
	v.add_child(tabs)
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i][0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 44)
		b.pressed.connect(func() -> void:
			AudioManager.play("click", 1.1)
			_tab = i
			_rebuild())
		tabs.add_child(b)
		_tab_buttons.append(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 8)
	scroll.add_child(inner)
	_tiles = HFlowContainer.new()
	_tiles.add_theme_constant_override("h_separation", 6)
	_tiles.add_theme_constant_override("v_separation", 6)
	inner.add_child(_tiles)
	_swatch_title = UiKit.muted("Colour", 16)
	inner.add_child(_swatch_title)
	_swatches = HFlowContainer.new()
	_swatches.add_theme_constant_override("h_separation", 6)
	_swatches.add_theme_constant_override("v_separation", 6)
	inner.add_child(_swatches)

	# Title and (in the new game flow) a back button.
	var tab := UiKit.panel("FabricTab")
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.anchor_left = 0.5
	tab.anchor_right = 0.5
	tab.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tab.offset_top = 6.0
	var tl := UiKit.label("Create your farmer", 24, "WoodLabel")
	tab.add_child(tl)
	add_child(tab)
	_title_tab = tab
	if in_new_game_flow:
		var back := WoodBadge.new("back", 54.0)
		back.position = Vector2(14, 4)
		_back = back
		back.pressed.connect(func() -> void:
			AudioManager.play("click", 0.9)
			SceneRouter.draft["appearance"] = look.to_dict()
			SceneRouter.go("world_select"))
		add_child(back)

	get_viewport().size_changed.connect(_arrange)
	_arrange()
	_turntable.set_look(look)
	_rebuild()


## Front end: called each time the screen is shown.
func refresh() -> void:
	if in_new_game_flow and SceneRouter.draft.has("appearance"):
		edit(SceneRouter.draft["appearance"])


## Starts editing from a saved look.
func edit(appearance: Dictionary) -> void:
	look = AppearanceData.from_dict(appearance)
	_history.clear()
	if is_node_ready():
		_turntable.set_look(look)
		_rebuild()


func _arrange() -> void:
	var s := get_viewport_rect().size
	_layout.vertical = s.x < s.y
	_left.size_flags_stretch_ratio = 0.75 if _layout.vertical else 0.8
	# Notches and the home indicator.
	var safe := UiKit.safe_margins(get_viewport())
	_margin.add_theme_constant_override("margin_left", int(18 + safe.x))
	_margin.add_theme_constant_override("margin_right", int(18 + safe.z))
	_margin.add_theme_constant_override("margin_top", int(58 + safe.y))
	_margin.add_theme_constant_override("margin_bottom", int(14 + safe.w))
	_title_tab.offset_top = 6.0 + safe.y
	if _back != null:
		_back.position = Vector2(14 + safe.x, 4 + safe.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _margin != null and is_inside_tree():
		_arrange()


# ---------------------------------------------------------------- tiles
## A tile showing a character; used for presets and options.
func _tile(appearance: AppearanceData, framing: String, caption: String, px: float) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = "TabButton"
	b.custom_minimum_size = Vector2(px + 12.0, px + 34.0)
	UiKit.juice(b)
	var portrait := CharacterPortrait.new(false, 144)
	portrait.set_framing(framing)
	portrait.set_look(appearance)
	portrait.set_yaw(0.3)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	portrait.offset_left = 6.0
	portrait.offset_right = -6.0
	portrait.offset_top = 4.0
	portrait.offset_bottom = 4.0 + px
	b.add_child(portrait)
	var l := UiKit.label(caption, 14, "NumberLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -30.0
	l.offset_bottom = -6.0
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	return b


func _rebuild() -> void:
	for i in _tab_buttons.size():
		(_tab_buttons[i] as Button).theme_type_variation = "TabButtonActive" if i == _tab else "TabButton"
	for c in _tiles.get_children():
		c.queue_free()
	for c in _swatches.get_children():
		c.queue_free()
	var tab: Array = TABS[_tab]
	var slot: String = tab[1]
	var opts := AppearanceData.options(slot)
	var n := opts.size() if not opts.is_empty() else AppearanceData.count(slot)
	for i in n:
		var variant := look.copy()
		var value: Variant = opts[i] if not opts.is_empty() else i
		variant.set(slot, value)
		var caption := AppearanceData.option_name(String(value)) if not opts.is_empty() else "%s %d" % [tab[0], i + 1]
		var tile := _tile(variant, tab[3], caption, 86.0)
		if look.get(slot) == value:
			tile.theme_type_variation = "TabButtonActive"
			(tile.get_child(1) as Label).add_theme_color_override("font_color", UiKit.PAPER)
		tile.pressed.connect(func() -> void: _change(slot, value))
		_tiles.add_child(tile)
	var color_slot: String = tab[2]
	_swatch_title.visible = color_slot != ""
	_swatches.visible = color_slot != ""
	if color_slot != "":
		var palette: Array = AppearanceData.HAIR_COLORS if color_slot == "hair_color" else (AppearanceData.BOOT_COLORS if color_slot == "boots_color" else AppearanceData.CLOTH_COLORS)
		for i in palette.size():
			var sw := Swatch.new(Color(String(palette[i])), int(look.get(color_slot)) == i)
			sw.pressed.connect(func() -> void: _change(color_slot, i))
			_swatches.add_child(sw)
	_undo.disabled = _history.is_empty()


# ---------------------------------------------------------------- changes
func _change(slot: String, value: Variant) -> void:
	if look.get(slot) == value:
		return
	var next := look.copy()
	next.set(slot, value)
	_set_look(next)


func _set_look(next: AppearanceData) -> void:
	if next.equals(look):
		return
	_history.append(look.to_dict())
	if _history.size() > 40:
		_history.pop_front()
	look = next
	AudioManager.play("pop", 1.1, -6.0)
	_apply()


func _apply() -> void:
	_turntable.set_look(look)
	_turntable.react()
	_rebuild()


func _randomise() -> void:
	_set_look(AppearanceData.random())


func _on_undo() -> void:
	if _history.is_empty():
		return
	look = AppearanceData.from_dict(_history.pop_back())
	AudioManager.play("click", 0.9)
	_apply()


## Round colour swatch.
class Swatch:
	extends Button
	var color: Color
	var selected: bool

	func _init(p_color: Color, p_selected: bool) -> void:
		color = p_color
		selected = p_selected
		custom_minimum_size = Vector2(46, 46)
		focus_mode = Control.FOCUS_NONE
		flat = true
		for state in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		UiKit.juice(self)

	func _draw() -> void:
		var c := size * 0.5
		if selected:
			draw_circle(c, 23.0, UiKit.LEAF)
		draw_circle(c, 19.0, UiKit.INK)
		draw_circle(c, 15.5, color)
		draw_arc(c, 11.0, PI * 1.1, PI * 1.7, 8, Color(1, 1, 1, 0.45), 2.5, true)
