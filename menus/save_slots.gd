extends MenuScreen
## Save Slots: five slot cards. A filled card plays, renames or deletes its
## farm; an empty one starts the new game flow.
##   phone             a bottom sheet; in portrait one compact card per row,
##                     full width, five rows that scroll by drag
##   tablet, desktop   five cards in a row (landscape) or a scrolling column
##                     (portrait)

const CARD_SIZE := Vector2(208, 0)
const COMPACT_WIDTH := 300.0

var _scroll: ScrollContainer
var _box: BoxContainer
var _message: Label
var _confirm: PaperCard
var _rename: PaperCard
var _cards: Dictionary = {}       # slot -> Control


func _is_panel() -> bool:
	return true


func _ready() -> void:
	add_back(func() -> void: SceneRouter.go("home"))
	add_title("Choose a farm")
	var area := content_area(96.0, 14.0, 12.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	area.add_child(v)
	_scroll = ScrollContainer.new()
	_scroll.scroll_deadzone = 10
	UiKit.touch_scroll(_scroll)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_scroll)
	_box = BoxContainer.new()
	_box.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_box)
	_message = UiKit.wrapped("", 18, "NumberLabel" if uses_sheet() else "WoodLabel", true)
	v.add_child(_message)
	UiScale.layout_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _box == null:
		return
	var portrait := is_portrait()
	var compact := uses_sheet()
	_box.vertical = portrait
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if portrait else ScrollContainer.SCROLL_MODE_AUTO
	# On a phone sheet the list never makes the sheet taller than the screen.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if portrait or compact else ScrollContainer.SCROLL_MODE_DISABLED
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_cards.clear()
	var free := 0
	for n in range(1, Config.SLOT_COUNT + 1):
		var s := SaveManager.summary(n)
		var card: Control
		if s.is_empty():
			card = _empty_card(n, compact, portrait)
			free += 1
		else:
			card = _compact_card(n, s, portrait) if compact else _filled_card(n, s, portrait)
		_box.add_child(card)
		_cards[n] = card
	# With every slot in use there is no "+ New farm": explain why.
	_message.text = "" if free > 0 else "All %d slots are in use. Delete a farm to start a new one." % Config.SLOT_COUNT
	_message.visible = free == 0


func message_text() -> String:
	return _message.text if _message.visible else ""


func card_for(slot: int) -> Control:
	return _cards.get(slot)


# ---------------------------------------------------------------- cards
func _empty_card(n: int, compact: bool, portrait: bool) -> Control:
	var b := Button.new()
	b.name = "Empty%d" % n
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(CARD_SIZE.x, 150)
	if compact:
		b.custom_minimum_size = Vector2(0, 96) if portrait else Vector2(COMPACT_WIDTH * 0.7, 0)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UiKit.theme().get_stylebox("panel", "SlotEmpty")
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.text = "+ New farm"
	b.add_theme_font_override("font", UiKit.font())
	b.add_theme_font_size_override("font_size", 26 if compact else 30)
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


func _filled_card(n: int, s: Dictionary, portrait: bool) -> Control:
	var card := PanelContainer.new()
	card.name = "Slot%d" % n
	card.custom_minimum_size = CARD_SIZE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("summary", s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	var world := WorldRegistry.get_world(StringName(String(s["world_id"])))

	# Thumbnail taken when the game was last saved, with the farmer's portrait.
	var thumb_holder := Control.new()
	thumb_holder.custom_minimum_size = Vector2(0, 100 if not portrait else 150)
	thumb_holder.clip_contents = true
	v.add_child(thumb_holder)
	var thumb := TextureRect.new()
	thumb.name = "Thumbnail"
	thumb.texture = SaveManager.thumbnail(n)
	if thumb.texture == null:
		thumb.texture = world.preview_image if world != null and world.preview_image != null else UiKit.tex("world_placeholder")
		thumb.modulate = Color.WHITE if world != null and world.preview_image != null else GameState.palette("ground", Color("a8dc6a"))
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
	portrait_view.size = Vector2(84, 84)
	portrait_view.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	portrait_view.offset_left = 2.0
	portrait_view.offset_top = -84.0
	portrait_view.offset_right = 86.0
	portrait_view.offset_bottom = 0.0
	thumb_holder.add_child(portrait_view)

	var name_label := UiKit.header(String(s["farm_name"]), 22)
	name_label.name = "FarmName"
	name_label.clip_text = true
	v.add_child(name_label)
	var world_row := HBoxContainer.new()
	world_row.add_theme_constant_override("separation", 6)
	if world != null and world.icon != null:
		world_row.add_child(UiKit.icon_rect(world.icon, 24.0))
	var world_name := UiKit.muted(world.display_name if world != null else "Unknown world", 16)
	world_name.clip_text = true
	world_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_row.add_child(world_name)
	v.add_child(world_row)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	stats.add_child(IconView.new("sack", 24.0))
	var money := UiKit.label(GameState.format_money(int(s["money"])), 19, "NumberLabel")
	money.name = "Money"
	stats.add_child(money)
	stats.add_child(UiKit.icon_rect(UiKit.item_icon(&"heart"), 22.0))
	var hearts := UiKit.label(str(int(s["hearts"])), 19, "NumberLabel")
	hearts.name = "Hearts"
	stats.add_child(hearts)
	v.add_child(stats)
	var time_label := UiKit.label("Played %s" % SaveManager.format_play_time(int(s["play_time_s"])), 16)
	time_label.name = "PlayTime"
	time_label.clip_text = true
	v.add_child(time_label)
	var progress := UiKit.label("Restorations %d/%d" % [int(s["restorations"]), int(s["restorations_total"])], 16)
	progress.name = "Progress"
	progress.clip_text = true
	v.add_child(progress)
	var last := UiKit.muted("Last played %s" % _date(int(s["last_played_at"])), 16)
	last.clip_text = true
	v.add_child(last)
	v.add_child(_play_button(n))
	var gap := Control.new()          # 12 between Play and the two badges
	gap.custom_minimum_size.y = 2.0
	v.add_child(gap)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	_add_edit_badges(actions, n, String(s["farm_name"]))
	v.add_child(actions)
	_tap_plays(card, n)
	return card


## Phone card: thumbnail beside the facts, then Play, rename and delete in one
## row of thumb-sized buttons.
func _compact_card(n: int, s: Dictionary, portrait: bool) -> Control:
	var card := PanelContainer.new()
	card.name = "Slot%d" % n
	card.custom_minimum_size = Vector2(0 if portrait else COMPACT_WIDTH, 0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("summary", s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var world := WorldRegistry.get_world(StringName(String(s["world_id"])))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var thumb_holder := Control.new()
	thumb_holder.custom_minimum_size = Vector2(84, 84)
	thumb_holder.clip_contents = true
	top.add_child(thumb_holder)
	var thumb := TextureRect.new()
	thumb.name = "Thumbnail"
	thumb.texture = SaveManager.thumbnail(n)
	if thumb.texture == null:
		thumb.texture = world.preview_image if world != null and world.preview_image != null else UiKit.tex("world_placeholder")
		thumb.modulate = Color.WHITE if world != null and world.preview_image != null else GameState.palette("ground", Color("a8dc6a"))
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
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	stats.add_child(IconView.new("sack", 24.0))
	var money := UiKit.label(GameState.format_money(int(s["money"])), 18, "NumberLabel")
	money.name = "Money"
	stats.add_child(money)
	stats.add_child(UiKit.icon_rect(UiKit.item_icon(&"heart"), 22.0))
	var hearts := UiKit.label(str(int(s["hearts"])), 18, "NumberLabel")
	hearts.name = "Hearts"
	stats.add_child(hearts)
	facts.add_child(stats)
	var time_label := UiKit.muted("Played %s  ·  %d/%d restored" % [SaveManager.format_play_time(int(s["play_time_s"])), int(s["restorations"]), int(s["restorations_total"])], 16)
	time_label.name = "PlayTime"
	time_label.clip_text = true
	facts.add_child(time_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	actions.add_child(_play_button(n))
	_add_edit_badges(actions, n, String(s["farm_name"]))
	v.add_child(actions)
	_tap_plays(card, n)
	return card


func _play_button(n: int) -> Button:
	var play := UiKit.button("Play", "green", Vector2(0, 56), 24)
	play.name = "Play"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(func() -> void:
		AudioManager.play("click")
		SceneRouter.play_slot(n))
	return play


func _add_edit_badges(actions: Control, n: int, farm_name: String) -> void:
	var rename := WoodBadge.new("pencil", 56.0)
	rename.name = "Rename"
	rename.tooltip_text = "Rename"
	rename.pressed.connect(func() -> void: _ask_rename(n, farm_name))
	actions.add_child(rename)
	var delete := WoodBadge.new("trash", 56.0, "red")
	delete.name = "Delete"
	delete.tooltip_text = "Delete"
	delete.pressed.connect(func() -> void: ask_delete(n))
	actions.add_child(delete)


## Tapping anywhere else on the card also plays it (a drag scrolls instead).
func _tap_plays(card: Control, n: int) -> void:
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var press: Array = [Vector2.INF]
	card.gui_input.connect(func(e: InputEvent) -> void:
		if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			return
		if e.pressed:
			press[0] = e.global_position
		elif (press[0] as Vector2).distance_to(e.global_position) < Config.TAP_MAX_MOVE and card.get_global_rect().has_point(e.global_position):
			AudioManager.play("click")
			SceneRouter.play_slot(n))


static func _date(unix: int) -> String:
	if unix <= 0:
		return "never"
	var d := Time.get_datetime_dict_from_unix_time(unix + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d" % [int(d["day"]), months[int(d["month"]) - 1], int(d["year"])]


# ---------------------------------------------------------------- delete / rename
## Delete asks again: the farm name and a red button that must be held for 1 s.
func ask_delete(n: int) -> PaperCard:
	var s := SaveManager.summary(n)
	if s.is_empty():
		return null
	AudioManager.play("click")
	_free_card(_confirm)
	_confirm = PaperCard.create("Delete farm?", Vector2(430, 0))
	add_child(_confirm)
	var name_label := UiKit.header(String(s["farm_name"]), 28)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	_confirm.content.add_child(name_label)
	_confirm.content.add_child(UiKit.wrapped("This farm and all its progress will be gone for good. Hold the button for 1 second to delete it.", 18, "", true))
	var hold := HoldButton.new("Delete forever", 1.0)
	hold.name = "DeleteForever"
	hold.add_theme_font_size_override("font_size", 24)
	hold.held.connect(func() -> void:
		SaveManager.delete_slot(n)
		AudioManager.play("thud")
		_confirm.close()
		refresh())
	_confirm.content.add_child(hold)
	var keep := UiKit.button("Keep it", "", Vector2(0, 56))
	keep.pressed.connect(_confirm.close)
	_confirm.content.add_child(keep)
	_confirm.open()
	return _confirm


func _ask_rename(n: int, current: String) -> void:
	AudioManager.play("click")
	_free_card(_rename)
	_rename = PaperCard.create("Rename farm", Vector2(430, 0))
	add_child(_rename)
	var edit := LineEdit.new()
	edit.text = current
	edit.max_length = Config.FARM_NAME_MAX
	edit.custom_minimum_size = Vector2(0, 56)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rename.content.add_child(edit)
	var save := UiKit.button("Save", "green", Vector2(0, 56))
	var apply := func() -> void:
		SaveManager.rename_slot(n, edit.text)
		_rename.close()
		refresh()
	save.pressed.connect(apply)
	edit.text_submitted.connect(func(_t: String) -> void: apply.call())
	_rename.content.add_child(save)
	_rename.open()
	edit.grab_focus.call_deferred()


func _free_card(c: PaperCard) -> void:
	if c != null and is_instance_valid(c):
		c.queue_free()
