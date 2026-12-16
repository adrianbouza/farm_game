extends FitPanel
## Upgrade panel of one building (play-test 3: there is no farm-wide upgrade
## menu; every building sells its own upgrades, see UpgradeStation). A strip
## of icon tabs under the title (56 tall, scrolls sideways by drag) when the
## building sells more than one thing, then one "seed packet" row per upgrade
## with its icon, the level shown as leaves and a green Buy button on the
## right (at least 96 x 56). Rows are at least 72 tall. Upgrades that come
## later are listed greyed out with what brings them.
##
## At the Workers Hut the tabs are Hire (the workers whose job is there,
## with the hut's room "Workers 3/6"), Team (the workers already hired, with
## their level and a Train button) and the hut's own upgrades.

## Every upgrade category (a station shows some of them).
const TABS := ["Player", "Helpers", "Fields", "Farm Stand", "Animals", "Orders", "Farm"]
const HIRE := "Hire"
const TEAM := "Team"
## Play-test 5: the Upgrades menu, a list of the buildings that sell upgrades.
const MENU := "Menu"
const MAX_LEAVES := 10
const ROW_MIN_HEIGHT := 72.0
const BUY_MIN := Vector2(96, 56)

var _from_menu: bool = false     # play-test 13: the open building was picked in the menu
var _group: String = "Player"
var _tabs: Array = []
var _station: UpgradeStation
var _strip: ScrollContainer
var _tab_box: HBoxContainer
var _tab_buttons: Dictionary = {}
var _rows: VBoxContainer
var _buy_buttons: Dictionary = {}   # upgrade id -> Button
var _hire_buttons: Dictionary = {}  # unlock id -> Button
var _train_buttons: Dictionary = {} # helper name -> Button
var _menu_buttons: Dictionary = {}  # station name -> Button


func _init() -> void:
	super._init()
	title = "Upgrades"
	card_min_size = Vector2(720, 0)


func _ready() -> void:
	super._ready()
	_strip = UiKit.scroll_list(true)
	_strip.name = "TabStrip"
	top.add_child(_strip)
	_tab_box = HBoxContainer.new()
	_tab_box.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	_strip.add_child(_tab_box)

	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 12)
	content.add_child(_rows)

	EventBus.money_changed.connect(func(_m: int) -> void: _refresh_buttons())
	EventBus.hearts_changed.connect(func(_h: int) -> void: _refresh_buttons())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _rebuild())
	EventBus.upgrade_progress.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.unlocked.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.helper_upgraded.connect(func(_n: String, _l: int) -> void: _rebuild())
	Loc.language_changed.connect(func(_code: String) -> void:
		_build_tabs()
		_rebuild())
	UiScale.layout_changed.connect(func() -> void:
		if is_open():
			_rebuild())


## Opens the panel of one building, on its first tab. `from_menu`: reached
## from the Upgrades menu, so it has a Back button to it (play-test 13).
func open_station(station: UpgradeStation, from_menu: bool = false) -> void:
	_from_menu = from_menu
	set_back(go_back if from_menu else Callable())
	_station = station
	_tabs = station.panel_tabs() if station != null else TABS.duplicate()
	_group = _tabs[0] if not _tabs.is_empty() else ""
	set_title(station.title if station != null else "Upgrades")
	_build_tabs()
	_build_footer()
	open()


## Play-test 11: a tap on a building opens this panel; its card (what it
## makes, its stage...) is one button away.
func _build_footer() -> void:
	for c in footer.get_children():
		footer.remove_child(c)
		c.queue_free()
	var card := _station.building_card() if _station != null else null
	footer.visible = card != null
	if card == null:
		return
	var b := UiKit.button("Details", "", Vector2(0, 56), 20)
	b.name = "Details"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := _station
	var from_menu := _from_menu
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		close()
		EventBus.show_info.emit(card)
		# Play-test 13: Back on the card returns to these upgrades.
		var hud := get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("info_card"):
			(hud.call("info_card") as InfoCard).paper().set_back(func() -> void:
				if is_instance_valid(st):
					open_station(st, from_menu)))
	footer.add_child(b)


## Play-test 5: the Upgrades menu (the toolbar's hammer): every building that
## sells upgrades, with what can be bought there now. A row opens that
## building's panel.
func open_menu() -> void:
	_from_menu = false
	set_back(Callable())
	_station = null
	_tabs = [MENU]
	_group = MENU
	set_title("Upgrades")
	_build_tabs()
	_build_footer()
	open()


## Back from a building's panel reached from the menu: the menu again, in the
## same panel.
func go_back() -> void:
	if _from_menu:
		AudioManager.play("click")
		open_menu()
		return
	super.go_back()


func is_menu() -> bool:
	return _group == MENU


func open() -> void:
	if _tabs.is_empty():
		# No building given: the Farmhouse's panel (or, outside a farm, every category).
		var home := UpgradeStation.for_tab(get_tree(), "Player") if is_inside_tree() else null
		if home != null:
			open_station(home)
			return
		_tabs = TABS.duplicate()
		_group = _tabs[0]
		_build_tabs()
	_rebuild(true)
	super.open()


## The building whose panel is open (null: every category).
func station() -> UpgradeStation:
	return _station


func tabs() -> Array:
	return _tabs


func _build_tabs() -> void:
	if _tab_box == null:
		return
	for c in _tab_box.get_children():
		_tab_box.remove_child(c)
		c.queue_free()
	_tab_buttons.clear()
	for t: String in _tabs:
		# Translated here, so the tab is measured for the words it shows.
		var b := UiKit.tab_button(tr(_tab_text(t)), UiKit.icon_rect(_tab_icon(t), UiScale.MIN_BUTTON_ICON))
		b.pressed.connect(func() -> void: _select_tab(t))
		_tab_box.add_child(b)
		_tab_buttons[t] = b
	# One kind of thing for sale: no tabs.
	_strip.visible = _tabs.size() > 1


func _tab_text(t: String) -> String:
	match t:
		HIRE:
			return "Hire"
		TEAM:
			return "Team"
		"Helpers":
			return "Hut" if _station != null and _station.hires else "Helpers"
	return t


## A tab shows the icon of the first upgrade in its group (a hire tab, a job badge).
func _tab_icon(t: String) -> Texture2D:
	if t == HIRE or t == TEAM:
		var o := Helper.outfit_for(&"harvester" if t == HIRE else &"carrier")
		return o.badge_icon if o != null else null
	for u in GameState.upgrade_order:
		if u.tab == t and u.icon != null:
			return u.icon
	return null


func _select_tab(t: String) -> void:
	_group = t
	AudioManager.play("click", 1.1)
	_rebuild(true)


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


## Builds the rows of the current tab (only while open, unless `force`).
func _rebuild(force: bool = false) -> void:
	if _rows == null or (not force and not is_open()):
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
	_hire_buttons.clear()
	_train_buttons.clear()
	_menu_buttons.clear()
	match _group:
		MENU:
			_build_menu()
		HIRE:
			_build_hire()
		TEAM:
			_build_team()
		_:
			_build_upgrades()
	_refresh_buttons()


func _build_menu() -> void:
	var narrow := UiScale.is_phone()
	for s: UpgradeStation in UpgradeStation.open_stations(get_tree()):
		var sold := s.upgrades()
		var done := 0
		for u in sold:
			if GameState.get_upgrade_level(u.id) >= u.max_level:
				done += 1
		var lines: Array = []
		var n := s.affordable_count()
		var what := UiKit.label("%d to buy now" % n if n > 0 else ("Workers and training" if s.hires and sold.is_empty() else "%d of %d finished" % [done, sold.size()]), 16 if narrow else 18)
		if n > 0:
			what.add_theme_color_override("font_color", Color("3f7d2c"))
		lines.append(what)
		var b := _row_button(narrow)
		b.text = "Open"
		b.pressed.connect(func() -> void:
			AudioManager.play("click", 1.05)
			open_station(s, true))
		_menu_buttons[String(s.name)] = b
		var row := _row(s.icon(), _name_label(s.title, narrow), lines, b, narrow)
		row.name = "Station" + String(s.name)
		_rows.add_child(row)


## Play-test 19: the station whose building grows on a stage pad (the Farm
## Stand's stall, shop and store; the Farmhouse's porch, pantry and grand house).
const STAGE_GROUPS := {"Counter": &"stand", "Farmhouse": &"farmhouse"}


## The next stage of this panel's building that is on offer (null if none).
func next_stage() -> UnlockData:
	if _station == null or not STAGE_GROUPS.has(String(_station.name)):
		return null
	for u: UnlockData in GameState.stages_of(STAGE_GROUPS[String(_station.name)]):
		if GameState.is_unlocked(u.id):
			continue
		for p in u.prerequisites:
			if not GameState.is_unlocked(p):
				return null
		return u
	return null


## Play-test 19: the building's next stage heads its panel: what it takes,
## and a Go button to its pad outside (a stage is paid there, bit by bit).
func _make_stage(u: UnlockData) -> Control:
	var narrow := UiScale.is_phone()
	var needs: Array = [GameState.format_money(GameState.remaining_cost(u))]
	for key in u.material_costs:
		needs.append("%d %s" % [int(u.material_costs[key]), tr(Tappable.item_name(StringName(key)))])
	var wait := GameState.waiting_for(u)
	var text := tr("Next stage of the building. Paid on its pad outside: %s") % ", ".join(needs)
	if u.heart_cost > 0:
		text += "\n" + tr("Also needs %d hearts" % u.heart_cost)
	if wait != "":
		text += "\n" + tr("Needs %s") % wait
	var effect := UiKit.wrapped(text, 16 if narrow else 17, "MutedLabel")
	effect.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	effect.custom_minimum_size.x = 80.0 if narrow else 120.0
	var go := _row_button(narrow)
	go.name = "Go"
	go.text = "Go"
	var at: Variant = null
	for pad: Node3D in get_tree().get_nodes_in_group("unlock_pads"):
		if pad.get("unlock_id") == u.id:
			at = pad.global_position
	go.disabled = at == null
	go.pressed.connect(func() -> void:
		AudioManager.play("click")
		close()
		var hud := get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("_go_to") and at != null:
			hud.call("_go_to", at))
	var row := _row(UnlockPad.icon_for(u), _name_label(u.display_name, narrow), [effect], go, narrow)
	row.name = "Stage_" + String(u.id)
	return row


func _build_upgrades() -> void:
	var later: Array = []
	var stage := next_stage()
	if stage != null and _group == _tabs[0]:
		_rows.add_child(_make_stage(stage))
	for u in GameState.upgrade_order:
		if u.tab != _group:
			continue
		# v4: an upgrade joins the shop when the farm has what it improves.
		if GameState.upgrade_available(u):
			_rows.add_child(_make_packet(u))
		else:
			later.append(u)
	for u: UpgradeData in later:
		_rows.add_child(_make_later(u))


# ---------------------------------------------------------------- upgrade rows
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
	var name_label := _name_label(u.display_name, narrow)
	var effect := UiKit.wrapped(effect_text(u, lvl), 16 if narrow else 17, "MutedLabel")
	effect.custom_minimum_size.x = 80.0 if narrow else 120.0
	# (play-test 12: what the next level takes, a building's levels rising from
	# logs and stone to planks and bricks)
	# Play-test 20: what it still needs; what was given before is kept.
	var mats := GameState.upgrade_materials(u, lvl)
	if lvl < u.max_level and not mats.is_empty():
		var missing := GameState.upgrade_missing(u)
		if missing.is_empty():
			effect.text = tr(effect.text) + "\n" + tr("Its materials are all in.")
		else:
			var needs: Array = []
			for key in missing:
				# (the finished sentence is translated: a template with %d is no key of its own)
				needs.append(tr("%d %s (have %d)" % [int(missing[key]), Tappable.item_name(StringName(key)), GameState.count_materials(StringName(key))]))
			effect.text = tr(effect.text) + "\n" + tr("Also needs ") + ", ".join(needs) + tr(", carried or in the hórreos")
			if missing.size() < mats.size() or missing.values() != mats.values():
				effect.text += tr(". It keeps what you gave it.")
	# Play-test 19: the building's own stage is also paid on the pad by its
	# door; what is sold inside waits for the stage that lets it go further.
	if u.building and lvl < u.max_level:
		effect.text = tr(effect.text) + "\n" + tr("The building's own stage: also paid on the pad by its door.")
	var cap := GameState.cap_upgrade(u)
	if cap != null and GameState.upgrade_capped(u):
		effect.text = tr(effect.text) + "\n" + tr("Waits for the next stage of the %s.") % tr(cap.display_name)
	# The Buy button: on the right of the row.
	var buy := _row_button(narrow)
	buy.name = "Buy"
	if lvl >= u.max_level:
		buy.text = "Full" if narrow else "Full grown"
		buy.disabled = true
	else:
		# tr(): the price is added after, so the whole text is no key of its own.
		# Play-test 20: when the level cannot be bought yet but some of its
		# materials are at hand, the button hands those over ("Give 5").
		buy.set_meta("narrow", narrow)
		_label_buy(buy, u)
		buy.pressed.connect(func() -> void:
			if GameState.buy_upgrade(u.id):
				AudioManager.play("kaching", 1.2, -4.0)
			elif GameState.deposit_upgrade_materials(u) > 0:
				AudioManager.play("thud", 1.1, -5.0)
				_rebuild(true))
		_buy_buttons[u.id] = buy
	var row := _row(u.icon, name_label, [_leaves(lvl, u.max_level, 13.0 if narrow else 22.0), effect], buy, narrow)
	row.name = "Packet_" + String(u.id)
	return row


## An upgrade that comes later: greyed out, with what brings it.
func _make_later(u: UpgradeData) -> Control:
	var narrow := UiScale.is_phone()
	var row := UiKit.panel("RowPanel")
	row.name = "Later_" + String(u.id)
	row.modulate = Color(1, 1, 1, 0.62)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	row.add_child(h)
	h.add_child(UiKit.icon_rect(u.icon, 36 if narrow else 44))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	v.add_child(_name_label(u.display_name, narrow))
	var why := UiKit.wrapped(_comes_with(u), 15 if narrow else 16, "MutedLabel")
	why.custom_minimum_size.x = 100.0
	v.add_child(why)
	return row


## "Comes with the Chicken Coop" (what the upgrade waits for).
static func _comes_with(u: UpgradeData) -> String:
	var need := StringName(Config.STATION_REQUIRES.get(u.tab, ""))
	if need == &"" or GameState.is_unlocked(need):
		need = u.requires
	if need == &"" or GameState.is_unlocked(need):
		for other in u.also_requires:
			if not GameState.is_unlocked(other):
				need = other
				break
	var what := String(need)
	if what.begins_with("restore_"):
		var r: RestorationData = GameState.restorations.get(StringName(what.trim_prefix("restore_")))
		if r != null:
			what = r.display_name
	else:
		var x: UnlockData = GameState.unlocks.get(need)
		if x != null:
			what = x.display_name
	return "Comes with: %s" % what


# ---------------------------------------------------------------- Workers Hut
func _build_hire() -> void:
	var hired := GameState.workers_hired()
	var slots := GameState.worker_slots()
	var head := UiKit.panel("RowPanel")
	head.name = "HutRoom"
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	head.add_child(hv)
	var room := UiKit.label("Workers %d/%d" % [hired, slots], 22, "NumberLabel")
	room.name = "Room"
	hv.add_child(room)
	var jobs := GameState.open_jobs()
	var note := ""
	if hired >= slots:
		note = "The hut is full. A Bigger Hut makes room for more workers."
	elif jobs.is_empty():
		note = "No job is waiting. New fields, workshops and pens bring new jobs."
	else:
		note = "New workers walk from here to their job."
	var nl := UiKit.wrapped(note, 16, "MutedLabel")
	nl.custom_minimum_size.x = 100.0
	hv.add_child(nl)
	_rows.add_child(head)
	for u in jobs:
		_rows.add_child(_make_hire(u))


func _make_hire(u: UnlockData) -> Control:
	var narrow := UiScale.is_phone()
	var h := _helper_of(u)
	var lines: Array = []
	var where := UiKit.wrapped("Works at: %s" % (h.workplace() if h != null else "?"), 16 if narrow else 17, "MutedLabel")
	where.custom_minimum_size.x = 80.0 if narrow else 120.0
	lines.append(where)
	if u.description != "" and not narrow:
		var what := UiKit.wrapped(u.description, 15, "MutedLabel")
		what.custom_minimum_size.x = 120.0
		lines.append(what)
	if u.heart_cost > 0:
		var hearts := UiKit.wrapped("Also needs %d hearts" % u.heart_cost, 16, "MutedLabel")
		hearts.custom_minimum_size.x = 80.0
		lines.append(hearts)
	var hire := _row_button(narrow)
	hire.name = "Buy"
	hire.text = tr("Hire\n" if narrow else "Hire  ") + GameState.format_money(GameState.remaining_cost(u))
	hire.pressed.connect(func() -> void:
		if GameState.hire_worker(u.id):
			AudioManager.play("kaching", 1.2, -4.0))
	_hire_buttons[u.id] = hire
	var row := _row(_face(u, narrow), _name_label(u.display_name, narrow), lines, hire, narrow)
	row.name = "Hire_" + String(u.id)
	return row


func _build_team() -> void:
	var list := GameState.hired_workers()
	if list.is_empty():
		var none := UiKit.wrapped("Nobody works here yet. Hire your first worker on the Hire tab.", 17, "MutedLabel")
		none.custom_minimum_size.x = 100.0
		_rows.add_child(none)
		return
	for u in list:
		var h := _helper_of(u)
		if h != null:
			_rows.add_child(_make_team(u, h))


func _make_team(u: UnlockData, h: Helper) -> Control:
	var narrow := UiScale.is_phone()
	var lvl := h.level()
	var info := UiKit.wrapped("Level %d / %d" % [lvl, Config.HELPER_LEVEL_MAX], 16 if narrow else 17, "MutedLabel")
	info.custom_minimum_size.x = 80.0
	var train := _row_button(narrow)
	train.name = "Buy"
	if lvl >= Config.HELPER_LEVEL_MAX:
		train.text = "Full" if narrow else "Full grown"
		train.disabled = true
	else:
		train.text = tr("Train\n" if narrow else "Train  ") + GameState.format_money(GameState.helper_level_cost(String(h.name)))
		train.pressed.connect(func() -> void: h.train())
		_train_buttons[String(h.name)] = train
	var row := _row(_face(u, narrow), _name_label(u.display_name, narrow),
		[_leaves(lvl, Config.HELPER_LEVEL_MAX, 13.0 if narrow else 22.0), info], train, narrow)
	row.name = "Team_" + String(h.name)
	return row


func _helper_of(u: UnlockData) -> Helper:
	var main := GameState.world()
	return main.get_node_or_null(u.target_node) as Helper if main != null else null


# ---------------------------------------------------------------- row layout
func _name_label(text: String, narrow: bool) -> Label:
	var name_label := UiKit.label(text, 20 if narrow else 24, "NumberLabel")
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return name_label


func _row_button(narrow: bool) -> Button:
	# Phones: a smaller font, so "Comprar" or "Trainieren" fits beside the text.
	var b := UiKit.button("", "green", BUY_MIN if narrow else Vector2(150, 58), 16 if narrow else 22)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## Play-test 4: a worker's row shows that worker's face (rendered once), not
## the tool of the job. Falls back to the job icon if the helper is missing.
func _face(u: UnlockData, narrow: bool) -> Control:
	var h := _helper_of(u)
	var px := 40.0 if narrow else 64.0
	if h == null:
		return UiKit.icon_rect(UpgradeStation.job_icon(u), px)
	var face := CharacterPortrait.new(false, 128)
	face.name = "Face"
	face.custom_minimum_size = Vector2(px, px)
	face.set_framing("face")
	face.set_look(h.look(), h.outfit())
	return face


## A packet row: icon (a texture or a ready control, such as a worker's face)
## and name, lines of detail, the button on the right. On a phone the icon and
## name share the first line; details and button below.
func _row(icon: Variant, name_label: Label, lines: Array, button: Button, narrow: bool) -> Control:
	var row := UiKit.panel("PacketPanel")
	row.custom_minimum_size.y = ROW_MIN_HEIGHT
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	if narrow:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		row.add_child(v)
		var top_line := HBoxContainer.new()
		top_line.add_theme_constant_override("separation", 8)
		top_line.add_child(icon if icon is Control else UiKit.icon_rect(icon, 40))
		top_line.add_child(name_label)
		v.add_child(top_line)
		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 8)
		v.add_child(bottom)
		for l: Control in lines:
			info.add_child(l)
		bottom.add_child(info)
		bottom.add_child(button)
		return row
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	row.add_child(h)
	h.add_child(icon if icon is Control else UiKit.icon_rect(icon, 64))
	info.add_child(name_label)
	for l: Control in lines:
		info.add_child(l)
	h.add_child(info)
	h.add_child(button)
	return row


## What an upgrade's button says and does now: "Buy $60" (what is left to
## pay), or "Give 5" while the level cannot be bought but 5 of the things it
## still needs are carried or stored.
func _label_buy(b: Button, u: UpgradeData) -> void:
	var narrow := bool(b.get_meta("narrow", false))
	var at_hand := 0 if GameState.can_buy_upgrade(u) else GameState.upgrade_materials_at_hand(u)
	if at_hand > 0:
		b.text = tr("Give\n" if narrow else "Give  ") + str(at_hand)
		b.disabled = false
	else:
		b.text = tr("Buy\n" if narrow else "Buy  ") + GameState.format_money(GameState.upgrade_remaining_cost(u))
		b.disabled = not GameState.can_buy_upgrade(u)


func _refresh_buttons() -> void:
	for id in _buy_buttons:
		var b: Button = _buy_buttons[id]
		if is_instance_valid(b):
			_label_buy(b, GameState.upgrade_defs[id])
	for id in _hire_buttons:
		var b: Button = _hire_buttons[id]
		if is_instance_valid(b):
			b.disabled = not GameState.can_hire(GameState.unlocks[id])
	for hname in _train_buttons:
		var b: Button = _train_buttons[hname]
		if is_instance_valid(b):
			b.disabled = not GameState.can_upgrade_helper(hname)
