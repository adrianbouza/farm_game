extends MenuScreen
## Choose world: one large card per WorldData found in res://worlds. World 1
## is always open; placeholder worlds are marked "Coming soon"; locked worlds
## show their requirement in one line.

var _box: BoxContainer
var _scroll: ScrollContainer
var _cards: Dictionary = {}      # world id -> Control


func _is_panel() -> bool:
	return true


func _ready() -> void:
	add_back(func() -> void: SceneRouter.go("slots"))
	add_title("Choose world")
	var area := content_area(96.0, 16.0, 14.0)
	_scroll = ScrollContainer.new()
	_scroll.scroll_deadzone = 10
	UiKit.touch_scroll(_scroll)
	area.add_child(_scroll)
	_box = BoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_scroll.add_child(_box)
	UiScale.layout_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _box == null:
		return
	var portrait := is_portrait()
	_box.vertical = portrait
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if portrait else ScrollContainer.SCROLL_MODE_AUTO
	# On a phone sheet the list never makes the sheet taller than the screen.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if portrait or uses_sheet() else ScrollContainer.SCROLL_MODE_DISABLED
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_cards.clear()
	for w in WorldRegistry.worlds:
		var card := _card(w)
		_box.add_child(card)
		_cards[w.id] = card


func world_ids() -> Array:
	return _cards.keys()


func card_for(id: StringName) -> Control:
	return _cards.get(id)


func _card(w: WorldData) -> Control:
	var open := WorldRegistry.playable(w)
	var card := PanelContainer.new()
	card.name = "World_" + String(w.id)
	# A phone on its side shows the picture beside the text, to fit the sheet.
	var low := uses_sheet() and not is_portrait()
	card.custom_minimum_size = Vector2(400 if low else 280, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.set_meta("playable", open)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(150, 120) if low else Vector2(0, 150 if uses_sheet() else 168)
	holder.clip_contents = true
	if low:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		h.add_child(holder)
		h.add_child(v)
	else:
		card.add_child(v)
		v.add_child(holder)
	var img := TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if w.preview_image != null:
		img.texture = w.preview_image
	else:
		# No picture yet: a silhouette in the world's ground colour.
		img.texture = UiKit.tex("world_placeholder")
		img.modulate = w.color("ground", Color("d9d2c0"))
	holder.add_child(img)
	if not open:
		var veil := ColorRect.new()
		veil.color = Color(0.18, 0.11, 0.06, 0.45)
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.add_child(veil)
		var lock := IconView.new("lock", 64.0)
		lock.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		lock.offset_left = -32.0
		lock.offset_top = -32.0
		lock.offset_right = 32.0
		lock.offset_bottom = 32.0
		holder.add_child(lock)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	if w.icon != null:
		head.add_child(UiKit.icon_rect(w.icon, 34.0))
	var name_label := UiKit.header(w.display_name, 24 if uses_sheet() else 28)
	name_label.name = "WorldName"
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	v.add_child(head)
	var desc := UiKit.wrapped(w.description, 17)
	v.add_child(desc)
	if open:
		var pick := UiKit.button("Choose", "green", Vector2(0, 56), 24)
		pick.name = "Choose"
		pick.pressed.connect(func() -> void: choose(w.id))
		v.add_child(pick)
	else:
		var tag := UiKit.panel("TagPanel")
		var req := UiKit.label(WorldRegistry.requirement_text(w), 18, "NumberLabel")
		req.name = "Requirement"
		req.clip_text = true
		req.custom_minimum_size.x = 150.0
		tag.add_child(req)
		tag.name = "Locked"
		v.add_child(tag)
	return card


func choose(id: StringName) -> void:
	var w := WorldRegistry.get_world(id)
	if not WorldRegistry.playable(w):
		AudioManager.play("unhappy", 1.0, -8.0)
		return
	AudioManager.play("click")
	SceneRouter.draft["world_id"] = String(id)
	SceneRouter.go("farmer_editor")
