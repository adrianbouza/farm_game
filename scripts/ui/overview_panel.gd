class_name OverviewPanel
extends FitPanel
## v5 (7.3): the farm overview, opened from the clipboard badge. The top lists
## the visible needs in the Farm Director's order and the market mood; below,
## one row per production chain: its products, a light (green = mature or
## running, yellow = a held need, red = a visible need), output per minute and
## a Go button that draws a guide line to the place for 6 s.

signal go_pressed(world_pos: Vector3)

const ROW_HEIGHT := 72.0
const LIGHTS := {"green": Color("6baf3c"), "yellow": Color("f2c14e"), "red": Color("ef5350")}

var _list: VBoxContainer
var _slow: float = 0.0
var _signature: String = ""


func _init() -> void:
	super._init()
	title = "Farm overview"
	card_min_size = Vector2(560, 0)


func _ready() -> void:
	super._ready()
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	content.add_child(_list)


func open() -> void:
	_signature = ""
	_refresh()
	super.open()


func _process(delta: float) -> void:
	if not is_open():
		return
	_slow += delta / maxf(Engine.time_scale, 0.001)
	if _slow >= 0.5:
		_slow = 0.0
		_refresh()


## Rows as data (also used by tests): [{id, name, items, light, per_minute, mature, steps, covered}].
static func chain_rows() -> Array:
	var out: Array = []
	var chains := ChainTracker.instance()
	var director := FarmDirector.instance()
	if chains == null:
		return out
	var main := GameState.world()
	for c in chains.chains:
		if not chains.exists(c):
			continue
		var nodes: Array = []
		for path in c.nodes:
			var n := main.get_node_or_null(path)
			if n != null:
				nodes.append(n)
		out.append({"id": c.id, "name": c.display_name, "items": c.items, "mature": chains.is_mature(c),
			"light": director.light(nodes) if director != null else "green",
			"per_minute": chains.output_per_minute(c), "steps": c.step_count(), "covered": chains.covered_steps(c),
			"place": chains.place_of(c)})
	return out


func _refresh() -> void:
	var director := FarmDirector.instance()
	var needs: Array = director.visible_needs() if director != null else []
	var rows := chain_rows()
	var sig := Adaptive.mood()
	for n: FarmDirector.Need in needs:
		sig += n.text()
	for r: Dictionary in rows:
		sig += "%s%s%.0f%d" % [r["id"], r["light"], float(r["per_minute"]), int(r["covered"])]
	if sig == _signature and _list.get_child_count() > 0:
		return
	_signature = sig
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var mood := UiKit.label("Market mood: %s" % Adaptive.mood(), 22)
	mood.name = "Mood"
	mood.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # a long translation wraps on a phone
	mood.custom_minimum_size.x = 120.0
	_list.add_child(mood)
	if needs.is_empty():
		var calm := UiKit.wrapped("Nothing needs you right now.", 18, "MutedLabel")
		calm.name = "NoNeeds"
		_list.add_child(calm)
	else:
		for n: FarmDirector.Need in needs:
			_list.add_child(_need_row(n))
	_list.add_child(UiKit.header("Chains", 24))
	for r: Dictionary in rows:
		_list.add_child(_chain_row(r))
	_queue_place()


func _need_row(n: FarmDirector.Need) -> Control:
	var panel := UiKit.panel("RowPanel")
	panel.name = "Need"
	panel.custom_minimum_size.y = ROW_HEIGHT
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	h.add_child(_light("red"))
	var text := UiKit.wrapped(n.text(), 20)
	text.custom_minimum_size.x = 80.0
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(text)
	h.add_child(_go_button(n.node.global_position))
	return panel


func _chain_row(r: Dictionary) -> Control:
	var panel := UiKit.panel("RowPanel")
	panel.name = "Chain_" + String(r["id"])
	panel.custom_minimum_size.y = ROW_HEIGHT
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	panel.add_child(h)
	h.add_child(_light(String(r["light"])))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 0)
	# The products: beside the name, or above it on a phone (where a long
	# chain would make the row wider than the screen), wrapping if need be.
	var icons: Container = h
	if UiScale.is_phone():
		icons = HFlowContainer.new()
		icons.add_theme_constant_override("h_separation", 8)
		col.add_child(icons)
	for id: StringName in r["items"]:
		var icon := TextureRect.new()
		icon.texture = UiKit.item_icon(id)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(34, 34)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icons.add_child(icon)
	var title_label := UiKit.label(String(r["name"]), 20)
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(title_label)
	var state := "Runs by itself" if bool(r["mature"]) else "%d of %d steps covered" % [int(r["covered"]), int(r["steps"])]
	var state_label := UiKit.wrapped("%s  ·  %.1f per minute" % [state, float(r["per_minute"])], 16, "MutedLabel")
	state_label.custom_minimum_size.x = 80.0
	col.add_child(state_label)
	h.add_child(col)
	h.add_child(_go_button(r["place"]))
	return panel


func _light(kind: String) -> Control:
	var dot := Panel.new()
	dot.name = "Light_" + kind
	var style := StyleBoxFlat.new()
	style.bg_color = LIGHTS.get(kind, LIGHTS["green"])
	style.set_corner_radius_all(11)
	style.set_border_width_all(3)
	style.border_color = UiKit.INK
	dot.add_theme_stylebox_override("panel", style)
	dot.custom_minimum_size = Vector2(22, 22)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return dot


func _go_button(at: Vector3) -> Button:
	var b := UiKit.button("Go", "", Vector2(72, 56), 20)
	b.name = "Go"
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiKit.wrap_words(b)      # "Y aller" may take two lines on a phone
	b.pressed.connect(func() -> void:
		go_pressed.emit(at)
		close())
	return b
