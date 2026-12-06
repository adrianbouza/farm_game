class_name FarmerEditor
extends Control
## "Create your farmer": the character on a turntable (drag to rotate), a
## strip of tabs (ready-made farmers first, then one tab per slot) with icon
## tiles and colour swatches, and Randomise / Undo / Done. Used in the new
## game flow and from the pause menu (changing the outfit is free).
##
## Layout (v4, Section 2.4):
##   phone             a bottom sheet; in portrait the character takes the top
##                     40% and the options the bottom 60%. Closing the sheet
##                     is Back (new game) or Cancel (pause menu).
##   tablet, desktop   the whole safe area, character beside the options
##                     (above them in portrait)
## It fills its parent, which is a SafeAreaContainer.

signal done(appearance: Dictionary)
signal cancelled

## Set by the front end: the editor is a step of the new game flow.
var in_new_game_flow: bool = false

## tab: [title, option slot ("" = ready-made farmers), colour slot ("" = none), tile framing]
const TABS := [
	["Ready-made", "", "", "bust"],
	["Body", "body", "", "full"], ["Skin", "skin", "", "head"], ["Face", "face", "", "head"],
	["Hair", "hair", "hair_color", "head"], ["Hat", "hat", "hat_color", "head"], ["Top", "top", "top_color", "torso"],
	["Bottom", "bottom", "bottom_color", "legs"], ["Boots", "boots", "boots_color", "legs"], ["Extra", "extra", "", "head"],
]
const TITLE := "Create your farmer"
const SHEET_TITLE := "Your farmer"       # fits the title tab of a phone sheet
## Portrait: character on the top 40%, options on the bottom 60%.
const PORTRAIT_SPLIT := [0.4, 0.6]

var look: AppearanceData
## Shown on the confirm button ("Done", or "Next" in the new game flow).
var done_text: String = "Done"
var show_cancel: bool = false

## Side of an option tile: three fit across a phone sheet.
var _tile_px: float = 86.0
var _paper: PanelContainer
var _history: Array = []
var _tab: int = 0
var _turntable: CharacterPortrait
var _tab_buttons: Array = []
var _tiles: HFlowContainer
var _swatches: HFlowContainer
var _swatch_title: Label
var _undo: WoodBadge
var _layout: BoxContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _buttons: HBoxContainer
var _margin: MarginContainer
var _backdrop: ColorRect
var _sheet: PaperCard
var _title_tab: Control
var _back: Control


func _init() -> void:
	look = AppearanceData.preset(0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Opened as a front-end screen (not from the pause menu): step 3 of a new game.
	if get_parent() != null and not show_cancel and SceneRouter.screen == "farmer_editor":
		in_new_game_flow = true
		done_text = "Next"
		done.connect(func(look_dict: Dictionary) -> void:
			SceneRouter.draft["appearance"] = look_dict
			SceneRouter.go("name_farm"))
	var as_sheet := UiScale.is_phone()
	_tile_px = 80.0 if as_sheet else 86.0
	_layout = BoxContainer.new()
	_layout.add_theme_constant_override("separation", 12)
	_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# ---- the character: turntable (and the buttons, in landscape)
	_left = VBoxContainer.new()
	_left.add_theme_constant_override("separation", 12)
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(_left)
	var stage := UiKit.panel("DarkPanel")
	stage.name = "Stage"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left.add_child(stage)
	_turntable = CharacterPortrait.new(true, 512)
	_turntable.sway = 0.55
	_turntable.drag_to_rotate = true
	_turntable.custom_minimum_size = Vector2(120, 100)
	stage.add_child(_turntable)
	var hint := UiKit.label("Drag to turn", 16, "WoodLabel")
	hint.size_flags_vertical = Control.SIZE_SHRINK_END
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(hint)

	# ---- the options: tab strip, tiles, swatches
	_right = VBoxContainer.new()
	_right.name = "Options"
	_right.add_theme_constant_override("separation", 12)
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(_right)
	var strip := UiKit.scroll_list(true)
	strip.name = "TabStrip"
	_right.add_child(strip)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	strip.add_child(tabs)
	for i in TABS.size():
		var b := UiKit.tab_button(TABS[i][0], null, 72.0)
		b.pressed.connect(func() -> void:
			AudioManager.play("click", 1.1)
			_tab = i
			_rebuild())
		tabs.add_child(b)
		_tab_buttons.append(b)
	var scroll := UiKit.scroll_list()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 8)
	scroll.add_child(inner)
	_tiles = HFlowContainer.new()
	_tiles.add_theme_constant_override("h_separation", int(UiScale.MIN_GAP))
	_tiles.add_theme_constant_override("v_separation", int(UiScale.MIN_GAP))
	inner.add_child(_tiles)
	_swatch_title = UiKit.muted("Colour", 16)
	inner.add_child(_swatch_title)
	_swatches = HFlowContainer.new()
	_swatches.add_theme_constant_override("h_separation", int(UiScale.MIN_GAP))
	_swatches.add_theme_constant_override("v_separation", int(UiScale.MIN_GAP))
	inner.add_child(_swatches)

	# ---- Randomise, Undo, (Cancel), Done
	_buttons = HBoxContainer.new()
	_buttons.name = "Actions"
	_buttons.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var dice := WoodBadge.new("dice", 60.0)
	dice.tooltip_text = "Randomise"
	dice.pressed.connect(_randomise)
	_buttons.add_child(dice)
	_undo = WoodBadge.new("undo", 60.0)
	_undo.tooltip_text = "Undo"
	_undo.pressed.connect(_on_undo)
	_buttons.add_child(_undo)
	if show_cancel and not as_sheet:
		var cancel := UiKit.button("Cancel", "", Vector2(110, 56), 22)
		cancel.pressed.connect(func() -> void: cancelled.emit())
		_buttons.add_child(cancel)
	var ok := UiKit.button(done_text, "green", Vector2(110, 60), 24)
	ok.name = "Done"
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(func() -> void:
		AudioManager.play("click")
		done.emit(look.to_dict()))
	_buttons.add_child(ok)

	if as_sheet:
		# Phone: everything inside a bottom sheet; its close button is Back / Cancel.
		_sheet = PaperCard.create(SHEET_TITLE, Vector2.ZERO)
		_sheet.scroll_content = false
		_sheet.sheet_heights = [BottomSheet.MAX_SHARE]
		add_child(_sheet)
		_sheet.content.add_child(_layout)
		_sheet.dismissed.connect(_leave)
	else:
		mouse_filter = Control.MOUSE_FILTER_STOP
		if show_cancel:
			# Over the paused farm: dim the whole screen behind the editor.
			_backdrop = ColorRect.new()
			_backdrop.color = Color(0.18, 0.11, 0.06, 0.72)
			add_child(_backdrop)
		_margin = MarginContainer.new()
		_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "right"]:
			_margin.add_theme_constant_override("margin_" + side, 18)
		_margin.add_theme_constant_override("margin_top", 88)
		_margin.add_theme_constant_override("margin_bottom", 14)
		add_child(_margin)
		# A centred card, at most 720 wide (v4, Section 2.3).
		_paper = PanelContainer.new()
		_paper.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_margin.add_child(_paper)
		_paper.add_child(_layout)
		# Title and (in the new game flow) a back button.
		var tab := UiKit.panel("FabricTab")
		tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.anchor_left = 0.5
		tab.anchor_right = 0.5
		tab.grow_horizontal = Control.GROW_DIRECTION_BOTH
		tab.offset_top = MenuScreen.EDGE
		tab.add_child(UiKit.label(TITLE, 26, "WoodLabel"))
		add_child(tab)
		_title_tab = tab
		if in_new_game_flow:
			var back := WoodBadge.new("back", MenuScreen.BACK_SIZE)
			back.position = Vector2(MenuScreen.EDGE, MenuScreen.EDGE)
			_back = back
			back.pressed.connect(_leave)
			add_child(back)

	UiScale.layout_changed.connect(_arrange)
	resized.connect(_arrange)
	_arrange()
	_turntable.set_look(look)
	_rebuild()
	if _sheet != null and is_visible_in_tree():
		_sheet.open.call_deferred()


## Back (new game flow) or Cancel (pause menu).
func _leave() -> void:
	AudioManager.play("click", 0.9)
	if in_new_game_flow:
		SceneRouter.draft["appearance"] = look.to_dict()
		SceneRouter.go("world_select")
	else:
		cancelled.emit()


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


## The sheet that holds the editor on phones (null elsewhere).
func sheet() -> PaperCard:
	return _sheet


## Screen rectangles of the character stage and of the options (layout tests).
func split_rects() -> Array:
	return [(_left.get_node("Stage") as Control).get_global_rect(), _right.get_global_rect().merge(_buttons.get_global_rect())]


func _arrange() -> void:
	if _layout == null or not is_inside_tree():
		return
	var s := get_viewport_rect().size
	var portrait := s.x < s.y
	_layout.vertical = portrait
	# The buttons sit under the options in portrait, under the character in landscape.
	var home: Control = _right if portrait else _left
	if _buttons.get_parent() != home:
		if _buttons.get_parent() != null:
			_buttons.get_parent().remove_child(_buttons)
		home.add_child(_buttons)
	_left.size_flags_stretch_ratio = PORTRAIT_SPLIT[0] if portrait else 0.8
	_right.size_flags_stretch_ratio = PORTRAIT_SPLIT[1] if portrait else 1.5
	if _paper != null:
		_paper.custom_minimum_size.x = minf(PaperCard.MAX_WIDTH, size.x - 36.0)
	if _backdrop != null:
		_backdrop.global_position = Vector2.ZERO
		_backdrop.size = s


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _layout != null and is_inside_tree():
		_arrange()
		if _sheet != null:
			if is_visible_in_tree():
				_sheet.open()
			else:
				_sheet.hide_now()


# ---------------------------------------------------------------- tiles
## A tile showing a character; used for presets and options.
func _tile(appearance: AppearanceData, framing: String, caption: String, px: float) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = "TabButton"
	b.custom_minimum_size = Vector2(px + 12.0, px + 38.0)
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
	var l := UiKit.label(caption, 16, "NumberLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -34.0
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
	_undo.disabled = _history.is_empty()
	_undo.queue_redraw()
	if slot == "":
		# Ready-made farmers.
		_swatch_title.visible = false
		_swatches.visible = false
		for i in AppearanceData.PRESETS.size():
			var preset := AppearanceData.preset(i)
			var tile := _tile(preset, tab[3], String(AppearanceData.PRESETS[i]["name"]), _tile_px)
			if preset.equals(look):
				_mark_selected(tile)
			tile.pressed.connect(func() -> void: _set_look(AppearanceData.preset(i)))
			_tiles.add_child(tile)
		return
	var opts := AppearanceData.options(slot)
	var n := opts.size() if not opts.is_empty() else AppearanceData.count(slot)
	for i in n:
		var variant := look.copy()
		var value: Variant = opts[i] if not opts.is_empty() else i
		variant.set(slot, value)
		var caption := AppearanceData.option_name(String(value)) if not opts.is_empty() else "%s %d" % [tab[0], i + 1]
		var tile := _tile(variant, tab[3], caption, _tile_px)
		if look.get(slot) == value:
			_mark_selected(tile)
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


func _mark_selected(tile: Button) -> void:
	tile.theme_type_variation = "TabButtonActive"
	(tile.get_child(1) as Label).add_theme_color_override("font_color", UiKit.PAPER)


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


## Round colour swatch, a 56 x 56 button.
class Swatch:
	extends Button
	var color: Color
	var selected: bool

	func _init(p_color: Color, p_selected: bool) -> void:
		color = p_color
		selected = p_selected
		custom_minimum_size = Vector2(56, 56)
		focus_mode = Control.FOCUS_NONE
		flat = true
		for state in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		UiKit.juice(self)

	func _draw() -> void:
		var c := size * 0.5
		if selected:
			draw_circle(c, 27.0, UiKit.LEAF)
		draw_circle(c, 23.0, UiKit.INK)
		draw_circle(c, 19.0, color)
		draw_arc(c, 13.0, PI * 1.1, PI * 1.7, 8, Color(1, 1, 1, 0.45), 2.5, true)
