extends PaperCard
## Orders board, opened from the toolbar: every vehicle bay with its active
## order, what is still missing and the timer. Read-only; loading still
## happens at the bay.

var _list: VBoxContainer
var _slow: float = 0.0
var _signature: String = ""


func _init() -> void:
	super._init()
	title = "Orders"
	card_min_size = Vector2(520, 460)


func _ready() -> void:
	super._ready()
	var view := get_viewport_rect().size
	card.custom_minimum_size = Vector2(minf(520.0, view.x - 24.0), minf(460.0, view.y - 120.0))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)


## Bays the player owns (their vehicles come and go).
static func active_bays(tree: SceneTree) -> Array:
	var out: Array = []
	for b: VehicleBay in tree.get_nodes_in_group("vehicle_bays"):
		if b.is_visible_in_tree():
			out.append(b)
	return out


static func any_waiting(tree: SceneTree) -> bool:
	for b: VehicleBay in active_bays(tree):
		if b.is_loading():
			return true
	return false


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


func _refresh() -> void:
	var bays := active_bays(get_tree())
	var sig := ""
	var infos: Array = []
	for b: VehicleBay in bays:
		var d: Dictionary = b.call("_info")
		infos.append(d)
		sig += str(d.get("title", "")) + str(d.get("rows", []))
	if sig == _signature and _list.get_child_count() > 0:
		return
	_signature = sig
	for c in _list.get_children():
		c.queue_free()
	if infos.is_empty():
		var none := UiKit.muted("No vehicles visit yet. Unlock the Loading Bay and trucks will come with orders.", 18)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(none)
		return
	for d: Dictionary in infos:
		_list.add_child(UiKit.header(str(d.get("title", "")), 24))
		for row: Dictionary in d.get("rows", []):
			if str(row.get("label", "")) == "Loader" or str(row.get("label", "")) == "If time runs out":
				continue
			_list.add_child(InfoCard.make_row(row, true))
