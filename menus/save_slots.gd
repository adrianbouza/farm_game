extends MenuScreen
## Save Slots: five slot cards in a FitPanel. A filled card plays, renames or
## deletes its farm; an empty one starts the new game flow (create your
## farmer, name your farm, start farming). One card per row on an upright
## phone, two per row where the panel is wide enough; the panel body scrolls.
## v5: a card shows the farm, not a world: thumbnail with the farmer's
## portrait, farm name, money, hearts, play time and progress.

## From this many logical units of screen width the cards stand two per row.
const TWO_COLUMNS_FROM := 600.0
const THUMB := Vector2(84, 84)

var _box: GridContainer
var _message: Label
var _confirm: FitPanel
var _rename: FitPanel
var _cards: Dictionary = {}       # slot -> Control
## What Play (or a tap on a farm card) does; tests count the taps instead.
var play_action: Callable = func(n: int) -> void: SceneRouter.play_slot(n)


func _is_panel() -> bool:
	return true


func _ready() -> void:
	add_back(func() -> void: SceneRouter.go("home"))
	add_title("Choose a farm")
	_message = UiKit.wrapped("", 18, "NumberLabel", true)
	_message.visible = false
	panel().content.add_child(_message)
	_box = GridContainer.new()
	_box.add_theme_constant_override("h_separation", int(UiScale.MIN_GAP))
	_box.add_theme_constant_override("v_separation", int(UiScale.MIN_GAP))
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel().content.add_child(_box)
	UiScale.layout_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _box == null:
		return
	_box.columns = 2 if UiScale.view_size().x >= TWO_COLUMNS_FROM else 1
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_cards.clear()
	var free := 0
	for n in range(1, Config.SLOT_COUNT + 1):
		var s := SaveManager.summary(n)
		var card: Control
		if s.is_empty():
			card = _empty_card(n)
			free += 1
		else:
			card = _filled_card(n, s)
		_box.add_child(card)
		_cards[n] = card
	# With every slot in use there is no "+ New farm": explain why.
	_message.text = "" if free > 0 else "All %d slots are in use. Delete a farm to start a new one." % Config.SLOT_COUNT
	_message.visible = free == 0
	# Two per row only if two cards really fit side by side (a long
	# translation or a notch on each side can leave room for one).
	if _box.columns == 2:
		var widest := 0.0
		for c: Control in _box.get_children():
			widest = maxf(widest, c.get_combined_minimum_size().x)
		if 2.0 * widest + UiScale.MIN_GAP > panel().body_room():
			_box.columns = 1


func message_text() -> String:
	return _message.text if _message.visible else ""


func card_for(slot: int) -> Control:
	return _cards.get(slot)


# ---------------------------------------------------------------- cards
func _empty_card(n: int) -> Control:
	var b := Button.new()
	b.name = "Empty%d" % n
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 96)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UiKit.theme().get_stylebox("panel", "SlotEmpty")
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.text = "+ New farm"
	b.add_theme_font_override("font", UiKit.font())
	b.add_theme_font_size_override("font_size", 26)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, UiKit.INK)
	b.add_theme_constant_override("outline_size", 0)
	UiKit.juice(b)
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		SceneRouter.begin_new_game(n))
	var tag := UiKit.muted("Slot %d" % n, 16)
	tag.position = Vector2(18, 12)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(tag)
	return b


## A farm: thumbnail with the farmer's portrait beside the facts, then Play,
## rename and delete in one row of thumb-sized buttons.
func _filled_card(n: int, s: Dictionary) -> Control:
	var card := UiKit.panel("RowPanel")
	card.name = "Slot%d" % n
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("summary", s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	# Thumbnail taken when the game was last saved, with the farmer's portrait.
	var thumb_holder := Control.new()
	thumb_holder.custom_minimum_size = THUMB
	thumb_holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	thumb_holder.clip_contents = true
	top.add_child(thumb_holder)
	var thumb := TextureRect.new()
	thumb.name = "Thumbnail"
	thumb.texture = SaveManager.thumbnail(n)
	if thumb.texture == null:
		# No picture yet: the farm's own preview.
		var preview: Texture2D = GameState.world_data.preview_image if GameState.world_data != null else null
		thumb.texture = preview if preview != null else UiKit.tex("world_placeholder")
		thumb.modulate = Color.WHITE if preview != null else GameState.palette("ground", Config.COL_GRASS)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	thumb_holder.add_child(thumb)
	var portrait_view := CharacterPortrait.new(false, 160)
	portrait_view.name = "Portrait"
	portrait_view.set_framing("bust")
	var look: Variant = s.get("appearance", {})
	portrait_view.set_look(AppearanceData.from_dict(look if typeof(look) == TYPE_DICTIONARY else {}))
	portrait_view.set_yaw(0.3)
	portrait_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait_view.offset_top = 14.0
	thumb_holder.add_child(portrait_view)
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_theme_constant_override("separation", 0)
	top.add_child(facts)
	var name_label := UiKit.header(String(s["farm_name"]), 20)
	name_label.name = "FarmName"
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	facts.add_child(name_label)
	# Money and hearts side by side, or one under the other on a narrow card.
	var stats := HFlowContainer.new()
	stats.add_theme_constant_override("h_separation", 10)
	stats.add_theme_constant_override("v_separation", 0)
	var money_box := HBoxContainer.new()
	money_box.add_theme_constant_override("separation", 6)
	money_box.add_child(IconView.new("sack", 24.0))
	var money := UiKit.label(GameState.format_money(int(s["money"])), 18, "NumberLabel")
	money.name = "Money"
	money_box.add_child(money)
	stats.add_child(money_box)
	var hearts_box := HBoxContainer.new()
	hearts_box.add_theme_constant_override("separation", 6)
	hearts_box.add_child(UiKit.icon_rect(UiKit.item_icon(&"heart"), 22.0))
	var hearts := UiKit.label(str(int(s["hearts"])), 18, "NumberLabel")
	hearts.name = "Hearts"
	hearts_box.add_child(hearts)
	stats.add_child(hearts_box)
	facts.add_child(stats)
	var time_label := UiKit.muted("Played %s" % SaveManager.format_play_time(int(s["play_time_s"])), 16)
	time_label.name = "PlayTime"
	time_label.clip_text = true
	facts.add_child(time_label)
	# (A later milestone replaces this line with the completion percentage.)
	var pct := int(s.get("percent", -1))
	var progress := UiKit.muted(progress_text(s), 16)
	if bool(s.get("complete", false)):
		# 100%: a gold ribbon on the card.
		progress.add_theme_color_override("font_color", Color("b8860b"))
		var ribbon := ColorRect.new()
		ribbon.name = "GoldRibbon"
		ribbon.color = Color("f2c94c")
		ribbon.custom_minimum_size = Vector2(0, 6)
		facts.add_child(ribbon)
	progress.name = "Progress"
	progress.clip_text = true
	facts.add_child(progress)
	# One row; on a card too narrow for all three, Delete goes to a second row.
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", int(UiScale.MIN_GAP))
	actions.add_theme_constant_override("v_separation", int(UiScale.MIN_GAP))
	actions.add_child(_play_button(n))
	_add_edit_badges(actions, n, String(s["farm_name"]))
	v.add_child(actions)
	_tap_plays(card, n)
	return card


func _play_button(n: int) -> Button:
	# (Smaller letters on a phone: Play, Rename and Delete share a narrow card.)
	var play := UiKit.button("Play", "green", Vector2(0, 56), 20 if UiScale.is_phone() else 24)
	play.name = "Play"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(func() -> void:
		AudioManager.play("click")
		play_action.call(n))
	return play


func _add_edit_badges(actions: Control, n: int, farm_name: String) -> void:
	var rename := WoodBadge.new("pencil", 56.0)
	rename.name = "Rename"
	rename.tooltip_text = "Rename"
	rename.size_flags_vertical = Control.SIZE_SHRINK_CENTER     # stays round
	rename.pressed.connect(func() -> void: _ask_rename(n, farm_name))
	actions.add_child(rename)
	var delete := WoodBadge.new("trash", 56.0, "red")
	delete.name = "Delete"
	delete.tooltip_text = "Delete"
	delete.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	delete.pressed.connect(func() -> void: ask_delete(n))
	actions.add_child(delete)


## Tapping anywhere else on the card also plays it (a drag scrolls instead).
## The card's buttons pass their clicks on to the card (UiKit.touch_scroll
## lets the list scroll from a button), so a tap that starts on Play, Rename
## or Delete belongs to that button and is not a tap on the card.
func _tap_plays(card: Control, n: int) -> void:
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var press: Array = [Vector2.INF]
	card.gui_input.connect(func(e: InputEvent) -> void:
		if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			return
		if e.pressed:
			press[0] = Vector2.INF if button_at(card, e.global_position) != null else e.global_position
			return
		var start: Vector2 = press[0]
		press[0] = Vector2.INF
		if start.is_finite() and start.distance_to(e.global_position) < Config.TAP_MAX_MOVE and card.get_global_rect().has_point(e.global_position):
			AudioManager.play("click")
			play_action.call(n))


## The card's own button under a screen point (null: none).
static func button_at(card: Control, point: Vector2) -> BaseButton:
	for b in card.find_children("*", "BaseButton", true, false):
		if (b as BaseButton).is_visible_in_tree() and (b as Control).get_global_rect().has_point(point):
			return b
	return null


# ---------------------------------------------------------------- delete / rename
## Delete asks again: the farm name and a red button that must be held for 1 s.
func ask_delete(n: int) -> FitPanel:
	var s := SaveManager.summary(n)
	if s.is_empty():
		return null
	AudioManager.play("click")
	_free_card(_confirm)
	_confirm = FitPanel.create("Delete farm?", Vector2(430, 0))
	add_child(_confirm)
	var name_label := UiKit.header(String(s["farm_name"]), 28)
	name_label.name = "FarmName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_confirm.content.add_child(name_label)
	_confirm.content.add_child(UiKit.wrapped("This farm and all its progress will be gone for good. Hold the button for 1 second to delete it.", 18, "", true))
	var keep := UiKit.button("Keep it", "", Vector2(0, 56), 20)
	keep.pressed.connect(_confirm.close)
	_confirm.add_action(keep)
	var hold := HoldButton.new("Delete forever", 1.0)
	hold.name = "DeleteForever"
	hold.add_theme_font_size_override("font_size", 20)
	hold.held.connect(func() -> void:
		SaveManager.delete_slot(n)
		AudioManager.play("thud")
		_confirm.close()
		refresh())
	_confirm.add_action(hold)
	_confirm.open()
	return _confirm


func _ask_rename(n: int, current: String) -> void:
	AudioManager.play("click")
	_free_card(_rename)
	_rename = FitPanel.create("Rename farm", Vector2(430, 0))
	add_child(_rename)
	# The field and Save share one row, so both stay above the keyboard.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	_rename.content.add_child(row)
	var edit := LineEdit.new()
	edit.name = "Name"
	edit.text = current
	edit.max_length = Config.FARM_NAME_MAX
	edit.custom_minimum_size = Vector2(0, 56)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if UiScale.is_phone():
		edit.add_theme_font_size_override("font_size", 18)      # 20 characters fit the field
	row.add_child(edit)
	var save := UiKit.button("Save", "green", Vector2(96, 56), 20)
	save.name = "Save"
	var apply := func() -> void:
		SaveManager.rename_slot(n, edit.text)
		_rename.close()
		refresh()
	save.pressed.connect(apply)
	edit.text_submitted.connect(func(_t: String) -> void: apply.call())
	row.add_child(save)
	_rename.open()
	edit.grab_focus.call_deferred()


func _free_card(c: FitPanel) -> void:
	if c != null and is_instance_valid(c):
		c.queue_free()


## v5 (8.5): "Green Valley 63%" (older saves show it after they are played once).
static func progress_text(s: Dictionary) -> String:
	var pct := int(s.get("percent", -1))
	if pct < 0:
		return "Green Valley"
	return "Green Valley %d%%%s" % [pct, "  ★" if bool(s.get("complete", false)) else ""]
