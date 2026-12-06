extends MenuScreen
## Save Slots: five slot cards in a row (landscape) or a scrolling column
## (portrait). A filled card plays, renames or deletes its farm; an empty one
## starts the new game flow.

const CARD_SIZE := Vector2(232, 0)

var _scroll: ScrollContainer
var _box: BoxContainer
var _message: Label
var _confirm: PaperCard
var _rename: PaperCard
var _cards: Dictionary = {}       # slot -> Control


func _ready() -> void:
	add_back(func() -> void: SceneRouter.go("home"))
	add_title("Choose a farm")
	var area := content_area(96.0, 14.0, 12.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	area.add_child(v)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_scroll)
	_box = BoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_box)
	_message = UiKit.label("", 18, "WoodLabel")
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_message)
	get_viewport().size_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _box == null:
		return
	var portrait := is_portrait()
	_box.vertical = portrait
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if portrait else ScrollContainer.SCROLL_MODE_AUTO
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if portrait else ScrollContainer.SCROLL_MODE_DISABLED
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_cards.clear()
	var free := 0
	for n in range(1, Config.SLOT_COUNT + 1):
		var s := SaveManager.summary(n)
		var card := _empty_card(n) if s.is_empty() else _filled_card(n, s, portrait)
		if s.is_empty():
			free += 1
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
func _empty_card(n: int) -> Control:
	var b := Button.new()
	b.name = "Empty%d" % n
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(CARD_SIZE.x, 150)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UiKit.theme().get_stylebox("panel", "SlotEmpty")
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.text = "+ New farm"
	b.add_theme_font_override("font", UiKit.font())
	b.add_theme_font_size_override("font_size", 30)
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

	var name_label := UiKit.header(String(s["farm_name"]), 23)
	name_label.name = "FarmName"
	name_label.clip_text = true
	v.add_child(name_label)
	var world_row := HBoxContainer.new()
	world_row.add_theme_constant_override("separation", 6)
	if world != null and world.icon != null:
		world_row.add_child(UiKit.icon_rect(world.icon, 24.0))
	world_row.add_child(UiKit.muted(world.display_name if world != null else "Unknown world", 16))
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
	v.add_child(time_label)
	var progress := UiKit.label("Restorations %d/%d" % [int(s["restorations"]), int(s["restorations_total"])], 16)
	progress.name = "Progress"
	v.add_child(progress)
	v.add_child(UiKit.muted("Last played %s" % _date(int(s["last_played_at"])), 14))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	var play := UiKit.button("Play", "green", Vector2(0, 52), 24)
	play.name = "Play"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(func() -> void:
		AudioManager.play("click")
		SceneRouter.play_slot(n))
	actions.add_child(play)
	var rename := WoodBadge.new("pencil", 50.0)
	rename.tooltip_text = "Rename"
	rename.pressed.connect(func() -> void: _ask_rename(n, String(s["farm_name"])))
	actions.add_child(rename)
	var delete := WoodBadge.new("trash", 50.0, "red")
	delete.tooltip_text = "Delete"
	delete.pressed.connect(func() -> void: ask_delete(n))
	actions.add_child(delete)
	v.add_child(actions)
	# Tapping anywhere else on the card also plays it.
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and card.get_global_rect().has_point(e.global_position):
			AudioManager.play("click")
			SceneRouter.play_slot(n))
	return card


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
	var name_label := UiKit.header(String(s["farm_name"]), 30)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm.content.add_child(name_label)
	var warn := UiKit.label("This farm and all its progress will be gone for good. Hold the button for 1 second to delete it.", 18)
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.custom_minimum_size = Vector2(380, 0)
	_confirm.content.add_child(warn)
	var hold := HoldButton.new("Delete forever", 1.0)
	hold.name = "DeleteForever"
	hold.add_theme_font_size_override("font_size", 24)
	hold.held.connect(func() -> void:
		SaveManager.delete_slot(n)
		AudioManager.play("thud")
		_confirm.close()
		refresh())
	_confirm.content.add_child(hold)
	var keep := UiKit.button("Keep it", "", Vector2(0, 54))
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
