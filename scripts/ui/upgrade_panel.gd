extends FitPanel
## Upgrade panel: a strip of icon tabs fixed under the title (56 tall, scrolls
## sideways by drag), then one "seed packet" row per upgrade with its icon, the
## level shown as leaves and a green Buy button on the right (at least
## 96 x 56). Rows are at least 72 tall. The panel is as tall as the rows of
## the tab need; a longer list scrolls inside the panel body.

const TABS := ["Player", "Helpers", "Fields", "Farm Stand", "Animals", "Orders", "Farm"]
const MAX_LEAVES := 10
const ROW_MIN_HEIGHT := 72.0
const BUY_MIN := Vector2(96, 56)

var _group: String = "Player"
var _tab_buttons: Dictionary = {}
var _rows: VBoxContainer
var _buy_buttons: Dictionary = {}   # upgrade id -> Button


func _init() -> void:
	super._init()
	title = "Upgrades"
	card_min_size = Vector2(720, 0)


func _ready() -> void:
	super._ready()
	var strip := UiKit.scroll_list(true)
	strip.name = "TabStrip"
	top.add_child(strip)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	strip.add_child(tabs)
	for t: String in TABS:
		var b := UiKit.tab_button(t, UiKit.icon_rect(_tab_icon(t), UiScale.MIN_BUTTON_ICON))
		b.pressed.connect(func() -> void: _select_tab(t))
		tabs.add_child(b)
		_tab_buttons[t] = b

	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 12)
	content.add_child(_rows)

	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_buttons())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _rebuild())
	EventBus.unlocked.connect(func(_id: StringName) -> void: _rebuild())
	UiScale.layout_changed.connect(func() -> void:
		if is_open():
			_rebuild())


## A tab shows the icon of the first upgrade in its group.
static func _tab_icon(tab: String) -> Texture2D:
	for u in GameState.upgrade_order:
		if u.tab == tab and u.icon != null:
			return u.icon
	return null


func open() -> void:
	_rebuild()
	super.open()


func _select_tab(t: String) -> void:
	_group = t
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
	if _rows == null:
		return
	for t in _tab_buttons:
		var tab := _tab_buttons[t] as Button
		tab.theme_type_variation = "TabButtonActive" if t == _group else "TabButton"
		var caption := tab.find_child("Caption", true, false) as Label
		if caption != null:
			caption.add_theme_color_override("font_color", UiKit.PAPER if t == _group else UiKit.INK)
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_buy_buttons.clear()
	for u in GameState.upgrade_order:
		# v4: an upgrade joins the shop when the farm has what it improves.
		if u.tab == _group and GameState.upgrade_available(u):
			_rows.add_child(_make_packet(u))
	_refresh_buttons()


## Level shown as filled leaves (e.g. 3 of 10). The count ("3/17") goes to a
## second line when the row is narrow.
func _leaves(level: int, max_level: int, px: float = 22.0) -> HFlowContainer:
	var box := HFlowContainer.new()
	box.add_theme_constant_override("h_separation", 1)
	box.add_theme_constant_override("v_separation", 0)
	var shown := mini(max_level, MAX_LEAVES)
	var filled := level if max_level <= MAX_LEAVES else int(round(float(level) / max_level * MAX_LEAVES))
	if level > 0:
		filled = maxi(filled, 1)
	for i in shown:
		box.add_child(UiKit.icon_rect(UiKit.tex("leaf_on" if i < filled else "leaf_off"), px))
	if max_level > MAX_LEAVES:
		box.add_child(UiKit.muted("  %d/%d" % [level, max_level], 16))
	return box


func _make_packet(u: UpgradeData) -> Control:
	var lvl := GameState.get_upgrade_level(u.id)
	var narrow := UiScale.is_phone()
	var row := UiKit.panel("PacketPanel")
	row.name = "Packet_" + String(u.id)
	row.custom_minimum_size.y = ROW_MIN_HEIGHT
	var name_label := UiKit.label(u.display_name, 20 if narrow else 24, "NumberLabel")
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var effect := UiKit.wrapped(effect_text(u, lvl), 16 if narrow else 17, "MutedLabel")
	effect.custom_minimum_size.x = 100.0 if narrow else 120.0
	if lvl < u.max_level and not u.material_costs.is_empty():
		var needs: Array = []
		for key in u.material_costs:
			needs.append("%d %s (have %d)" % [int(u.material_costs[key]), Tappable.item_name(StringName(key)), GameState.count_materials(StringName(key))])
		effect.text += "\nAlso needs " + ", ".join(needs) + ", carried or in the Storage Shed"
	# The Buy button: on the right of the row.
	var buy := UiKit.button("", "green", BUY_MIN if narrow else Vector2(150, 58), 18 if narrow else 22)
	buy.name = "Buy"
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lvl >= u.max_level:
		buy.text = "Full" if narrow else "Full grown"
		buy.disabled = true
	else:
		buy.text = ("Buy\n" if narrow else "Buy  ") + GameState.format_money(GameState.upgrade_cost(u, lvl))
		buy.pressed.connect(func() -> void:
			if GameState.buy_upgrade(u.id):
				AudioManager.play("kaching", 1.2, -4.0))
		_buy_buttons[u.id] = buy
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	if narrow:
		# Phone: icon and name on the first line; level, effect and Buy below.
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		row.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		top.add_child(UiKit.icon_rect(u.icon, 40))
		top.add_child(name_label)
		v.add_child(top)
		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 8)
		v.add_child(bottom)
		info.add_child(_leaves(lvl, u.max_level, 13))
		info.add_child(effect)
		bottom.add_child(info)
		bottom.add_child(buy)
		return row
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)
	h.add_child(UiKit.icon_rect(u.icon, 64))
	info.add_child(name_label)
	info.add_child(_leaves(lvl, u.max_level))
	info.add_child(effect)
	h.add_child(info)
	h.add_child(buy)
	return row


func _refresh_buttons() -> void:
	if not is_open():
		return
	for id in _buy_buttons:
		var b: Button = _buy_buttons[id]
		if is_instance_valid(b):
			b.disabled = not GameState.can_buy_upgrade(GameState.upgrade_defs[id])
