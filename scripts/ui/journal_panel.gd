class_name JournalPanel
extends FitPanel
## v5 (8.5): the Farm Journal. Its header shows the completion percentage
## ("Green Valley 63%"); the Progress page has one bar per part with its own
## count and a list of what is still missing, each with a Go button; the
## Achievements page lists every achievement in its group: earned ones in
## colour with the date, the others greyed with their condition and a
## progress bar where it can be counted.

signal go_pressed(world_pos: Vector3)

const PAGES := ["Progress", "Achievements"]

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
	_tabs = HBoxContainer.new()
	_tabs.name = "Tabs"
	_tabs.add_theme_constant_override("separation", 8)
	top.add_child(_tabs)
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
		rows.append({"label": "%s %d/%d" % [p["name"], int(p["done"]), int(p["total"])], "bar": [int(p["done"]), maxi(1, int(p["total"]))]})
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
	if page == 0:
		sig += str(progress_rows()) + str(Achievements.missing().map(func(m: Dictionary) -> String: return m["text"]))
	else:
		sig += str(achievement_rows())
	if sig == _signature and _list.get_child_count() > 0:
		return
	_signature = sig
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if page == 0:
		_build_progress()
	else:
		_build_achievements()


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
