extends Control
## Modal Upgrade panel: tabs across the top, one row per upgrade.

const TABS := ["Player", "Helpers", "Fields", "Farm Stand", "Animals", "Orders", "Farm"]

var _tab: String = "Player"
var _tab_buttons: Dictionary = {}
var _rows: VBoxContainer
var _buy_buttons: Dictionary = {}   # upgrade id -> Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 560)
	center.add_child(card)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	card.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Upgrades"
	title.add_theme_font_size_override("font_size", 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := HudIconButton.new("close", UiKit.RED, 48.0)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)
	v.add_child(header)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for t: String in TABS:
		var b := Button.new()
		b.text = t
		b.add_theme_font_size_override("font_size", 18)
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: _select_tab(t))
		tabs.add_child(b)
		_tab_buttons[t] = b
	v.add_child(tabs)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(_rows)

	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_buttons())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _rebuild())
	EventBus.unlocked.connect(func(_id: StringName) -> void: _rebuild())


func open() -> void:
	visible = true
	_rebuild()
	AudioManager.play("click")


func close() -> void:
	visible = false
	AudioManager.play("click", 0.9)


func _select_tab(t: String) -> void:
	_tab = t
	AudioManager.play("click", 1.1)
	_rebuild()


static func _num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	var s := "%.3f" % v
	while s.ends_with("0"):
		s = s.left(-1)
	return s


static func effect_text(u: UpgradeData, level: int) -> String:
	var from := GameState.stat_at(u.stat_key, {u.id: level})
	var to := GameState.stat_at(u.stat_key, {u.id: level + 1})
	var t := u.effect_text
	if level >= u.max_level:
		for tail in [" to {to%}", " to +{to}", " to {to}"]:
			var i := t.find(tail)
			if i != -1:
				t = t.left(i) + t.substr(i + tail.length())
	t = t.replace("{from%1}", "%.1f%%" % (from * 100.0)).replace("{to%1}", "%.1f%%" % (to * 100.0))
	t = t.replace("{from%}", "%d%%" % int(round(from * 100.0))).replace("{to%}", "%d%%" % int(round(to * 100.0)))
	return t.replace("{from}", _num(from)).replace("{to}", _num(to))


func _rebuild() -> void:
	if not visible:
		return
	for t: String in _tab_buttons:
		var b: Button = _tab_buttons[t]
		var active := t == _tab
		var col := UiKit.GREEN if active else Color("d9d2c0")
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, UiKit.stylebox(col, 12))
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color.WHITE if active else UiKit.TEXT_DARK)
	for child in _rows.get_children():
		child.queue_free()
	_buy_buttons.clear()
	for u in GameState.upgrade_order:
		if u.tab != _tab:
			continue
		_rows.add_child(_make_row(u))
	_refresh_buttons()


func _make_row(u: UpgradeData) -> Control:
	var lvl := GameState.get_upgrade_level(u.id)
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiKit.stylebox(Color("f3ecd9"), 16))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)
	var icon := TextureRect.new()
	icon.texture = u.icon
	icon.custom_minimum_size = Vector2(64, 64)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	var name_label := Label.new()
	name_label.text = "%s   Lv %d/%d" % [u.display_name, lvl, u.max_level]
	name_label.add_theme_font_size_override("font_size", 24)
	info.add_child(name_label)
	var effect := Label.new()
	effect.text = effect_text(u, lvl)
	if lvl < u.max_level and not u.material_costs.is_empty():
		var needs: Array = []
		for key in u.material_costs:
			needs.append("%d %s (have %d)" % [int(u.material_costs[key]), Tappable.item_name(StringName(key)), GameState.count_materials(StringName(key))])
		effect.text += "\nAlso needs " + ", ".join(needs) + ", carried or in the Storage Shed"
	effect.add_theme_font_size_override("font_size", 18)
	effect.add_theme_color_override("font_color", Color("8a6f55"))
	info.add_child(effect)
	h.add_child(info)
	var buy := Button.new()
	buy.custom_minimum_size = Vector2(150, 54)
	buy.focus_mode = Control.FOCUS_NONE
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lvl >= u.max_level:
		buy.text = "MAX"
		buy.disabled = true
	else:
		buy.text = "Buy  " + GameState.format_money(GameState.upgrade_cost(u, lvl))
		buy.pressed.connect(func() -> void:
			if GameState.buy_upgrade(u.id):
				AudioManager.play("kaching", 1.2, -4.0))
		_buy_buttons[u.id] = buy
	h.add_child(buy)
	return row


func _refresh_buttons() -> void:
	if not visible:
		return
	for id in _buy_buttons:
		var b: Button = _buy_buttons[id]
		if is_instance_valid(b):
			b.disabled = not GameState.can_buy_upgrade(GameState.upgrade_defs[id])
