class_name TipCard
extends PanelContainer
## Play-test 4: explains each new mechanic the first time it shows up (digging,
## scraps, seeds, regrowth, blocks, the Gardener, the Barn, animal scraps,
## workshop speed, the vehicles). A paper card at the bottom-left of the HUD:
## an icon, a title and two or three lines. A tap closes it; it also leaves on
## its own after a while. Each tip is shown once per farm (GameState.flags).
## Play-test 7: its cross turns the tips (and the guide) off, like the guide's.

const SHOW_TIME := 16.0
const START_DELAY := 2.5

## id -> [title, text, icon item]. Texts are translated, then formatted.
const TIPS := {
	# Play-test 5: the guide (Coach) walks the farmer through the farming
	# cycle step by step; these cards only add what a new thing changes, in
	# a sentence or two.
	"regrow": ["Crops grow back", "A planted cell gives %d harvests, then it goes wild again.", &"carrot"],
	"block": ["A new farm block", "The first seed you plant in a block sets its crop: one crop per block.", &"seed_wheat"],
	"new_seeds": ["New seeds", "%s seeds are on sale in the Seed Hut.", &"seed_wheat"],
	"gardener": ["The Gardener", "Digs worn-out cells, adds scraps and plants the same crop again.", &"scraps"],
	"mower": ["The Mower", "Cuts the tall grass and carries it to a Compost Bin.", &"cut_grass"],
	"barn": ["The Barn", "Walk in: every animal has a stall. Tap the Barn for its upgrades.", &"hay"],
	"animal_scraps": ["Animals make scraps too", "A pen sends scraps to the nearest green bin now and then.", &"scraps"],
	"workshop": ["A new workshop", "Tap it to see its recipe and to make it work faster.", &"flour"],
	"upgrades": ["Upgrades", "Tap a building to buy its upgrades, or open the hammer menu for all of them.", &"plank"],
	"wheelbarrow": ["The wheelbarrow", "It is parked by the Farmhouse. Step on its spot to take it, and step on the spot again to leave it there.", &"plank"],
	"bicycle": ["The bicycle", "Faster than walking, it hops over wooden fences (not stone walls) and carries 12 items in its basket. Take and park it by the Farmhouse.", &"plank"],
}
const WORKSHOPS := [&"stone_mill", &"sauce_kitchen", &"bakery", &"jam_cottage", &"dairy", &"hay_baler", &"loom"]
const PENS := [&"chicken_pen", &"cow_pen", &"pig_pen", &"sheep_pen"]

var _queue: Array = []          # [id, title, text, icon]
var _showing: String = ""
var _left: float = 0.0
var _poll: float = 0.0
var _icon: TextureRect
var _title: Label
var _text: Label


func _ready() -> void:
	theme_type_variation = "NotePanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_icon = UiKit.icon_rect(null, 48)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	_title = UiKit.header("", 22)
	_title.add_theme_color_override("font_color", UiKit.LEAF_DARK)
	col.add_child(_title)
	_text = UiKit.wrapped("", 17)
	_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	col.add_child(_text)
	var off := UiKit.close_button("Turn off the guide")
	off.name = "Off"
	off.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	off.pressed.connect(func() -> void:
		close()
		AudioManager.play("click")
		ProfileManager.set_setting("guide", false)
		EventBus.banner.emit(tr("Guide off. Turn it back on in Settings.")))
	row.add_child(off)
	var hint := UiKit.muted("Tap to close", 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(hint)
	for l: Label in [_title, _text, hint]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gui_input.connect(_on_input)
	EventBus.unlocked.connect(_on_unlocked)
	EventBus.upgrade_bought.connect(func(id: StringName, _l: int) -> void:
		if id == &"wheelbarrow" or id == &"bicycle":
			offer(String(id)))
	EventBus.restoration_finished.connect(func(id: StringName) -> void:
		if id == &"old_barn":
			offer("barn")
		elif id == &"sawmill" or id == &"kiln":
			offer("workshop"))
	_poll = START_DELAY


## The tip ids already shown on this farm.
static func seen(id: String) -> bool:
	return GameState.flags.has("tip_" + id)


## Queues tip `id` unless this farm has seen it. `arg` fills a %s / %d.
func offer(id: String, arg: Variant = null) -> void:
	var key := id if arg == null or id != "new_seeds" else id + "_" + str(arg)
	if seen(key) or not TIPS.has(id):
		return
	for q: Array in _queue:
		if q[0] == key:
			return
	if _showing == key:
		return
	var t: Array = TIPS[id]
	# Kept in English and translated when shown, as a finished sentence (a
	# template with a %d in it is no key of its own, see PatternTranslation).
	var text: String = t[1]
	if arg != null:
		text = text % arg
	var icon: StringName = t[2]
	if id == "new_seeds" and arg != null:
		icon = Field.seed_of(StringName(String(arg).to_lower()))
	_queue.append([key, t[0], text, icon])


func _on_unlocked(id: StringName) -> void:
	var s := String(id)
	if s.begins_with("block_"):
		offer("block")
		if id == &"block_2":
			offer("upgrades")
	elif s.begins_with("seeds_"):
		var crop: CropData = GameState.crops.get(StringName(s.trim_prefix("seeds_")))
		offer("new_seeds", crop.item.display_name if crop != null else s.trim_prefix("seeds_").capitalize())
	elif s.begins_with("gardener_"):
		offer("gardener")
	elif id == &"mower":
		offer("mower")
	elif id in WORKSHOPS:
		offer("workshop")
	elif id in PENS:
		offer("animal_scraps")


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		_check_fields()
	if _showing != "":
		_left -= delta
		if _left <= 0.0:
			close()
	elif not _queue.is_empty() and get_tree() != null and not get_tree().paused and Coach.enabled():
		_show(_queue.pop_front())
	_place()


## The farming tips follow what happens in the fields.
func _check_fields() -> void:
	if not is_inside_tree():
		return
	var fields := Field.owned(get_tree())
	if fields.is_empty():
		return
	var growing := 0
	for f in fields:
		growing += f.count_state(Field.GROWING)
	if growing > 0:
		offer("regrow", Field.harvests_per_planting())


func _show(q: Array) -> void:
	_showing = q[0]
	GameState.flags["tip_" + _showing] = true
	_title.text = q[1]
	_text.text = tr(q[2])
	_icon.texture = UiKit.item_icon(q[3])
	_icon.visible = _icon.texture != null
	_left = SHOW_TIME
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	AudioManager.play("pop", 1.4, -8.0)


func close() -> void:
	_showing = ""
	visible = false


## Is a tip on screen now (for the tests)?
func showing() -> String:
	return _showing


func _on_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and (e as InputEventMouseButton).pressed) or (e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed):
		close()
		accept_event()


## Bottom-left of the HUD, at most 440 wide (60% of a narrow screen).
func _place() -> void:
	var area := (get_parent() as Control).size if get_parent() is Control else Vector2.ZERO
	if area == Vector2.ZERO:
		return
	var w := minf(440.0, area.x * 0.6)
	custom_minimum_size.x = w
	reset_size()
	size.x = w
	position = Vector2(12.0, area.y - 12.0 - size.y)
