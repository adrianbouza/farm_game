class_name JournalPanel
extends FitPanel
## v5 (8.5): the Farm Journal. Its header shows the completion percentage
## ("Green Valley 63%"); the Progress page has one bar per part with its own
## count and a list of what is still missing, each with a Go button; the
## Achievements page lists every achievement in its group: earned ones in
## colour with the date, the others greyed with their condition and a
## progress bar where it can be counted.
##
## Play-test 17: it opens on "What next": the farm's level, the goal with
## its reward, then everything that can be paid for now and what the farm is
## saving up for (FarmOptions), each with what it does, what it takes and a
## Go button. And a last page, "How it works": the rules of the farm in a
## few lines each, to read whenever one likes (nothing pops up).

signal go_pressed(world_pos: Vector3)

const PAGES := ["What next", "Progress", "Achievements", "How it works"]
const NEXT := 0
const PROGRESS := 1
const ACHIEVEMENTS := 2
const GUIDE_PAGE := 3
## "How it works": [icon (an item's, or a file in art/icons), title, text].
const GUIDE := [
	["carrot", "The field", "Stand in a farm block to work it: its four cells are dug, then take one scrap each, then one bag of seed sows them all. A cell gives several harvests, then goes wild again. A block grows one crop: its sign shows which."],
	["scraps", "Scraps", "Take cut grass to a Compost Bin: it comes out as scraps, one for one. Anything else dumped there makes scraps too, only fewer."],
	["seed_carrot", "Seeds", "A seed counter gives one bag each time you step onto its mat. One bag sows a whole block: stand in it and its composted cells are sown one after another, the others as soon as they are fed."],
	["cash", "Selling", "Stock the shelves of the Farm Stand. Customers take what they want and pay at the counter: stand behind it to serve them, then walk over the cash."],
	["pad_horreo", "Pads", "A tile with a price is something to buy. Stand on it: your money goes in, with any materials it asks for. Walking across spends nothing, and what you have paid is kept."],
	["icon_workers", "Workers", "Workers are hired on a pad beside their work: a field, a workshop, a pen. Each one needs a bed in the Workers Hut, where they are trained."],
	["up_tools", "Upgrades", "Three ways in: the hammer, a tap on the building, or its pads. The pad outside, by the door, pays for the building's next stage. The pad inside opens what is sold there. Workshops and hórreos have no pad: tap them."],
	["stone", "Ruins", "Every building goes up on its ruin and takes wood and stone: logs and stone first, from the Old Copse and the Field Stones, then planks and bricks. A pad keeps what you bring it."],
	["heart", "Hearts", "Happy customers fill the bar beside the heart: a full bar is a heart. Orders pay hearts too. Some pads and upgrades cost hearts."],
	["shelf", "Tap anything", "Tap anything on the farm to read what it does, what it needs and how full it is. A shelf's card makes it bigger, a farm block's improves its soil."],
]

var page: int = 0
var _tabs: HBoxContainer
var _list: VBoxContainer
var _signature: String = ""
var _slow: float = 0.0


func _init() -> void:
	super._init()
	title = "Farm Journal"
	card_min_size = Vector2(560, 0)


func _ready() -> void:
	super._ready()
	# (four tabs: a strip that scrolls sideways on a narrow phone)
	var strip := UiKit.scroll_list(true)
	strip.name = "TabStrip"
	top.add_child(strip)
	_tabs = HBoxContainer.new()
	_tabs.name = "Tabs"
	_tabs.add_theme_constant_override("separation", 8)
	strip.add_child(_tabs)
	for i in PAGES.size():
		var b := UiKit.tab_button(PAGES[i], null, 120.0)
		b.name = "Tab_" + PAGES[i]
		b.toggle_mode = true
		b.pressed.connect(show_page.bind(i))
		_tabs.add_child(b)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	content.add_child(_list)


func header_text() -> String:
	var name := GameState.world_data.display_name if GameState.world_data != null else "Farm"
	return "%s %d%%" % [name, Achievements.percent()]


func open() -> void:
	page = NEXT          # (what to do next is what one opens the Journal for)
	_signature = ""
	_refresh()
	super.open()


func show_page(i: int) -> void:
	page = clampi(i, 0, PAGES.size() - 1)
	_signature = ""
	_refresh()


func _process(delta: float) -> void:
	if not is_open():
		return
	_slow += delta / maxf(Engine.time_scale, 0.001)
	if _slow >= 1.0:
		_slow = 0.0
		_refresh()


## The Progress page as data: one {label, bar} per part.
static func progress_rows() -> Array:
	var rows: Array = []
	for p: Dictionary in Achievements.parts():
		# (the name alone: the bar's own count stands beside it; with the count
		# in it too, the name was read twice and was never translated)
		rows.append({"label": str(p["name"]), "bar": [int(p["done"]), maxi(1, int(p["total"]))]})
	return rows


## The Achievements page as data: [{group, id, name, earned, text, bar?}].
static func achievement_rows() -> Array:
	var rows: Array = []
	for a in Achievements.list:
		var got := Achievements.is_earned(a.id)
		var row := {"group": a.group, "id": a.id, "name": a.display_name, "earned": got, "reward": Achievements.reward_text(a)}
		if got:
			row["text"] = "Earned " + LocaleFormat.date(Achievements.earned_at(a.id))
		else:
			row["text"] = a.condition
			var p := Achievements.progress(a)
			if int(p[1]) > 1:
				row["bar"] = p
		rows.append(row)
	return rows


func _refresh() -> void:
	set_title(header_text())
	for i in _tabs.get_child_count():
		(_tabs.get_child(i) as Button).button_pressed = i == page
	var sig := str(page)
	if page == NEXT:
		sig += str(next_rows(get_tree()))
	elif page == PROGRESS:
		sig += str(progress_rows()) + str(Achievements.missing().map(func(m: Dictionary) -> String: return m["text"]))
	elif page == ACHIEVEMENTS:
		sig += str(achievement_rows())
	if sig == _signature and _list.get_child_count() > 0:
		return
	_signature = sig
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if page == NEXT:
		_build_next()
	elif page == PROGRESS:
		_build_progress()
	elif page == ACHIEVEMENTS:
		_build_achievements()
	else:
		_build_guide()


# ---------------------------------------------------------------- what next (play-test 17)
## The "What next" page as data: {level, title, bar, goal, ready, saving}.
## `goal`: {text, bar, reward, position} or null. `ready`, `saving`: lists
## of FarmOptions.
static func next_rows(tree: SceneTree) -> Dictionary:
	var out := {"level": FarmLevel.level(), "title": FarmLevel.title(), "bar": FarmLevel.progress(), "goal": null}
	var g := GoalTracker.current()
	if g != null:
		var pr := GoalTracker.progress(g)
		out["goal"] = {"text": GoalTracker.text(g), "bar": [int(pr[0]), maxi(1, int(pr[1]))], "reward": g.reward_money,
			"position": GoalTracker.target_position(g)}
	var all := FarmOptions.list(tree)
	out["ready"] = FarmOptions.ready(all).map(_plain)
	out["saving"] = FarmOptions.saving(all).map(_plain)
	return out


## An option without what cannot be compared or printed (its node).
static func _plain(o: Dictionary) -> Dictionary:
	var q := o.duplicate()
	q.erase("station")
	return q


func _go_button(pos: Variant) -> Button:
	if pos == null:
		return null
	var at: Vector3 = pos
	return InfoCard.make_button({"text": "Go", "action": func() -> void:
		go_pressed.emit(at)
		close()}, false)


## A heading of the What next page. It wraps: in German and French "You can
## pay for this now" is wider than a narrow phone's panel.
func _section(text: String) -> Label:
	var head := UiKit.wrapped(text, 22, "HeaderLabel")
	head.custom_minimum_size.x = 120.0
	return head


func _build_next() -> void:
	var data := next_rows(get_tree())
	# The farm's level.
	var bar: Array = data["bar"]
	var level_words := tr("Level %d · %s")
	var lvl := InfoCard.make_row({"label": level_words % [int(data["level"]), str(data["title"])], "bar": bar, "icon": guide_icon("restore_farmhouse")}, true)
	lvl.name = "Level"
	_list.add_child(lvl)
	# The goal.
	if data["goal"] != null:
		var g: Dictionary = data["goal"]
		_list.add_child(_section("Your goal"))
		# Its words in full (they say the count), its bar, what it pays.
		var goal := UiKit.panel("RowPanel")
		goal.name = "Goal"
		goal.custom_minimum_size.y = InfoCard.ROW_WITH_BUTTON
		var gh := HBoxContainer.new()
		gh.add_theme_constant_override("separation", 8)
		goal.add_child(gh)
		var gcol := VBoxContainer.new()
		gcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gcol.add_theme_constant_override("separation", 2)
		gh.add_child(gcol)
		var words := UiKit.wrapped(tr(str(g["text"])), 17, "NumberLabel")
		words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		words.custom_minimum_size.x = 90.0
		gcol.add_child(words)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		gcol.add_child(line)
		var track := ProgressBar.new()
		track.show_percentage = false
		track.custom_minimum_size = Vector2(50, 14)
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		track.max_value = float(g["bar"][1])
		track.value = float(g["bar"][0])
		line.add_child(track)
		if int(g["reward"]) > 0:
			var pay := UiKit.label("+" + GameState.format_money(int(g["reward"])), 17, "NumberLabel")
			pay.name = "Reward"
			pay.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			pay.add_theme_color_override("font_color", Color("3f8a2e"))
			line.add_child(pay)
		var go := _go_button(g["position"])
		# Review of December 2026: "Later" puts the goal behind the others (it is
		# still paid when it is met), so a goal the player leaves does not hold
		# the journal.
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", 6)
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if go != null:
			side.add_child(go)
		if GoalTracker.can_put_off():
			var later := UiKit.button("Later", "", Vector2(96, 44), 16)
			later.name = "Later"
			later.pressed.connect(func() -> void:
				AudioManager.play("click")
				GoalTracker.later()
				_refresh())
			side.add_child(later)
		if side.get_child_count() > 0:
			gh.add_child(side)
		else:
			side.free()
		_list.add_child(goal)
	var ready: Array = data["ready"]
	var saving: Array = data["saving"]
	if not ready.is_empty():
		_list.add_child(_section("You can pay for this now"))
		for o: Dictionary in ready:
			_list.add_child(_option_row(o))
	if not saving.is_empty():
		_list.add_child(_section("Saving up for"))
		for o: Dictionary in saving:
			_list.add_child(_option_row(o))
	if ready.is_empty() and saving.is_empty():
		_list.add_child(UiKit.wrapped("Nothing to buy just now. Keep the shelves full and the next pad will come.", 18, "", true))


## One option: its picture, its name and what it does, what it takes (each
## cost in green once it is at hand) and a Go button.
func _option_row(o: Dictionary) -> Control:
	var panel := UiKit.panel("RowPanel")
	panel.name = ("Ready_" if bool(o["ready"]) else "Saving_") + String(o["id"])
	panel.custom_minimum_size.y = InfoCard.ROW_WITH_BUTTON
	# Its picture, its name and Go on a line; what it does and what it takes
	# under them, across the whole row (a narrow phone: beside the button the
	# words were a column a few letters wide).
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	col.add_child(h)
	if o.get("icon") != null:
		var icon := UiKit.icon_rect(o["icon"], 32.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(icon)
	# (In English: the label translates the finished sentence, see PatternTranslation.)
	var title := str(o["title"])
	if o.has("level"):
		title = "%s, level %d" % [title, int(o["level"])]
	elif o.has("stage"):
		title = "%s, stage %d of %d" % [title, int(o["stage"][0]), int(o["stage"][1])]
	# (Everything wraps: no text is ever cut off, in any language.)
	var name_label := UiKit.wrapped(title, 18, "NumberLabel")
	name_label.custom_minimum_size.x = 64.0       # (a 360 px phone: 32 + 64 + the button's 96)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(name_label)
	var go := _go_button(o.get("position"))
	if go != null:
		h.add_child(go)
	if str(o.get("text", "")) != "":
		var text := UiKit.wrapped(str(o["text"]), 15, "MutedLabel")
		text.custom_minimum_size.x = 120.0
		col.add_child(text)
	var costs := HFlowContainer.new()
	costs.add_theme_constant_override("h_separation", 10)
	costs.add_theme_constant_override("v_separation", 0)
	for c: Dictionary in o["costs"]:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 3)
		chip.add_child(UiKit.icon_rect(c["icon"], 22.0))
		var met := int(c["have"]) >= int(c["need"])
		var is_cash: bool = c["icon"] == UiKit.item_icon(&"cash")
		var amount := "%s/%s" % [GameState.format_money(int(c["have"])), GameState.format_money(int(c["need"]))] if is_cash else "%d/%d" % [int(c["have"]), int(c["need"])]
		var n := UiKit.label(amount, 16, "NumberLabel")
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		n.add_theme_color_override("font_color", Color("3f8a2e") if met else UiKit.INK)
		chip.add_child(n)
		costs.add_child(chip)
	col.add_child(costs)
	return panel


# ---------------------------------------------------------------- how it works (play-test 17)
func _build_guide() -> void:
	for i in GUIDE.size():
		var e: Array = GUIDE[i]
		var panel := UiKit.panel("RowPanel")
		panel.name = "Guide_%d" % i
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		panel.add_child(h)
		var icon := UiKit.icon_rect(guide_icon(e[0]), 40.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(icon)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		h.add_child(col)
		var head := UiKit.wrapped(e[1], 19, "NumberLabel")
		head.custom_minimum_size.x = 120.0
		col.add_child(head)
		var text := UiKit.wrapped(e[2], 16)
		text.custom_minimum_size.x = 120.0
		col.add_child(text)
		_list.add_child(panel)


static func guide_icon(name: String) -> Texture2D:
	var path := "res://art/icons/%s.png" % name
	return load(path) if ResourceLoader.exists(path) else UiKit.item_icon(StringName(name))


func _build_progress() -> void:
	for row: Dictionary in progress_rows():
		var r := InfoCard.make_row(row, true)
		r.name = "Part"
		_list.add_child(r)
	var missing := Achievements.missing()
	if missing.is_empty():
		_list.add_child(UiKit.wrapped("Everything in Green Valley is done. Thank you for playing!", 18, "", true))
		return
	_list.add_child(UiKit.header("Still to do", 22))
	for m: Dictionary in missing:
		var row := {"label": str(m["text"])}
		if m["position"] != null:
			var pos: Vector3 = m["position"]
			row["button"] = {"text": "Go", "action": func() -> void:
				go_pressed.emit(pos)
				close()}
		else:
			row["value"] = ""
		var r := InfoCard.make_row(row, false)
		r.name = "Missing"
		_list.add_child(r)


func _build_achievements() -> void:
	var group := ""
	for row: Dictionary in achievement_rows():
		if str(row["group"]) != group:
			group = str(row["group"])
			_list.add_child(UiKit.header(group, 22))
		var data := {"label": "%s\n%s" % [row["name"], row["text"]]}
		if row.has("bar"):
			var b: Array = row["bar"]
			data["label"] = "%s %d/%d\n%s" % [row["name"], int(b[0]), int(b[1]), row["text"]]
			data["bar"] = b
		else:
			data["value"] = str(row["reward"])
		var r := InfoCard.make_row(data, true)
		r.name = "Ach_" + String(row["id"])
		# Earned ones in colour, the others greyed.
		r.modulate = Color(1, 1, 1, 1) if bool(row["earned"]) else Color(0.72, 0.72, 0.72, 0.85)
		_list.add_child(r)
