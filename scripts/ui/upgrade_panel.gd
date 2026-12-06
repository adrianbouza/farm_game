extends PaperCard
## Upgrade card: tabs across the top, one "seed packet" per upgrade with its
## icon on the front, the level shown as leaves and a green wooden Buy button.

const TABS := ["Player", "Helpers", "Fields", "Farm Stand", "Animals", "Orders", "Farm"]
const MAX_LEAVES := 10

var _group: String = "Player"
var _tab_buttons: Dictionary = {}
var _rows: VBoxContainer
var _buy_buttons: Dictionary = {}   # upgrade id -> Button


func _init() -> void:
	super._init()
	title = "Upgrades"
	card_min_size = Vector2(840, 560)


func _ready() -> void:
	super._ready()
	var view := get_viewport_rect().size
	card.custom_minimum_size = Vector2(minf(840.0, view.x - 24.0), minf(560.0, view.y - 110.0))
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 4)
	tabs.add_theme_constant_override("v_separation", 4)
	for t: String in TABS:
		var b := Button.new()
		b.text = t
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(104, 46)
		b.pressed.connect(func() -> void: _select_tab(t))
		tabs.add_child(b)
		_tab_buttons[t] = b
	content.add_child(tabs)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(_rows)

	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_buttons())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _rebuild())
	EventBus.unlocked.connect(func(_id: StringName) -> void: _rebuild())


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
		(_tab_buttons[t] as Button).theme_type_variation = "TabButtonActive" if t == _group else "TabButton"
	for c in _rows.get_children():
		c.queue_free()
	_buy_buttons.clear()
	for u in GameState.upgrade_order:
		if u.tab == _group:
			_rows.add_child(_make_packet(u))
	_refresh_buttons()


## Level shown as filled leaves (e.g. 3 of 10).
func _leaves(level: int, max_level: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var shown := mini(max_level, MAX_LEAVES)
	var filled := level if max_level <= MAX_LEAVES else int(round(float(level) / max_level * MAX_LEAVES))
	if level > 0:
		filled = maxi(filled, 1)
	for i in shown:
		box.add_child(UiKit.icon_rect(UiKit.tex("leaf_on" if i < filled else "leaf_off"), 22))
	if max_level > MAX_LEAVES:
		box.add_child(UiKit.muted("  %d/%d" % [level, max_level], 16))
	return box


func _make_packet(u: UpgradeData) -> Control:
	var lvl := GameState.get_upgrade_level(u.id)
	var row := UiKit.panel("PacketPanel")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)
	h.add_child(UiKit.icon_rect(u.icon, 64))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	info.add_child(UiKit.label(u.display_name, 24, "NumberLabel"))
	info.add_child(_leaves(lvl, u.max_level))
	var effect := UiKit.muted(effect_text(u, lvl), 17)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if lvl < u.max_level and not u.material_costs.is_empty():
		var needs: Array = []
		for key in u.material_costs:
			needs.append("%d %s (have %d)" % [int(u.material_costs[key]), Tappable.item_name(StringName(key)), GameState.count_materials(StringName(key))])
		effect.text += "\nAlso needs " + ", ".join(needs) + ", carried or in the Storage Shed"
	info.add_child(effect)
	h.add_child(info)
	var buy := UiKit.button("", "green", Vector2(158, 58), 22)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lvl >= u.max_level:
		buy.text = "Full grown"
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
	if not is_open():
		return
	for id in _buy_buttons:
		var b: Button = _buy_buttons[id]
		if is_instance_valid(b):
			b.disabled = not GameState.can_buy_upgrade(GameState.upgrade_defs[id])
