extends MenuScreen
## Last step of a new game: name the farm (pre-filled with a random name, max
## 20 characters, dice for another) and press Start farming. This button is
## the first thing that writes to disk.

const FIRST := ["Sunny", "Misty", "Golden", "Happy", "Mossy", "Windy", "Cosy", "Lucky", "Maple", "Clover", "Honey", "Berry", "Willow", "Daisy", "Amber"]
const SECOND := ["Hollow", "Acres", "Meadow", "Creek", "Hill", "Grove", "Brook", "Ridge", "Patch", "Fields"]

var _edit: LineEdit
var _portrait: CharacterPortrait
var _start: Button
var _center: CenterContainer
var _card: PanelContainer
var _lift: float = 0.0


func _ready() -> void:
	add_back(func() -> void:
		SceneRouter.draft["farm_name"] = _edit.text
		SceneRouter.go(SceneRouter.NEW_GAME_STEPS[1]))
	add_title("Name your farm")
	var center := CenterContainer.new()
	_center = center
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	_card = card
	card.custom_minimum_size = Vector2(minf(460.0, UiScale.view_size().x - 24.0), 0)
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	_portrait = CharacterPortrait.new(true, 320)
	_portrait.set_framing("full")
	_portrait.custom_minimum_size = Vector2(0, 190)
	v.add_child(_portrait)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	v.add_child(row)
	_edit = LineEdit.new()
	_edit.max_length = Config.FARM_NAME_MAX
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.custom_minimum_size = Vector2(0, 58)
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.placeholder_text = "Farm name"
	if UiScale.is_phone():
		_edit.add_theme_font_size_override("font_size", 20)      # 20 characters fit the field
	row.add_child(_edit)
	var dice := WoodBadge.new("dice", 58.0)
	dice.tooltip_text = "Another name"
	dice.pressed.connect(func() -> void:
		AudioManager.play("pop", 1.2, -5.0)
		_edit.text = random_name())
	row.add_child(dice)
	v.add_child(UiKit.wrapped("Up to %d characters. You can rename the farm later." % Config.FARM_NAME_MAX, 16, "MutedLabel"))
	_start = UiKit.button("Start farming", "green", Vector2(0, 72), 30)
	UiKit.wrap_words(_start)     # a long translation wraps, the card stays on screen
	_start.pressed.connect(start)
	v.add_child(_start)
	refresh()


## Keeps the card above the on-screen keyboard (and clear of notches). The
## portrait folds away when there is not enough room above the keyboard.
func _process(_delta: float) -> void:
	if _center == null or not is_visible_in_tree():
		return
	var s := safe()
	var view := get_viewport_rect().size
	# How far the keyboard rises above the bottom of this screen (which is
	# the bottom of the safe area), in screen units.
	var below := view.y - (global_position.y + size.y)
	var kb := UiKit.keyboard_height(get_viewport())
	_lift = maxf(kb, below + s.w)
	# Below the back button and the title, so the card never covers them.
	var top := s.y + EDGE + BACK_SIZE + 4.0
	var bottom := maxf(kb - below, s.w)
	if not is_equal_approx(_center.offset_top, top) or not is_equal_approx(_center.offset_bottom, -bottom):
		_center.offset_top = top
		_center.offset_bottom = -bottom
	var card_w := minf(460.0, size.x - 24.0)
	if not is_equal_approx(_card.custom_minimum_size.x, card_w):
		_card.custom_minimum_size.x = card_w
	var room := size.y - top - bottom
	var want_portrait := room >= _card.get_combined_minimum_size().y + (0.0 if _portrait.visible else 200.0)
	if _portrait.visible != want_portrait:
		_portrait.visible = want_portrait


## Room kept free at the bottom of the screen (keyboard or home indicator),
## in screen units.
func keyboard_lift() -> float:
	return _lift


static func random_name() -> String:
	for attempt in 20:
		var n := "%s %s Farm" % [FIRST[randi() % FIRST.size()], SECOND[randi() % SECOND.size()]]
		if n.length() <= Config.FARM_NAME_MAX:
			return n
	return "Sunny Hollow Farm"


func refresh() -> void:
	if _edit == null:
		return
	var saved := String(SceneRouter.draft.get("farm_name", ""))
	_edit.text = saved if saved != "" else random_name()
	var look: Variant = SceneRouter.draft.get("appearance", {})
	_portrait.set_look(AppearanceData.from_dict(look if typeof(look) == TYPE_DICTIONARY else {}))
	_portrait.react()


func farm_name() -> String:
	return _edit.text


func start() -> void:
	AudioManager.play("fanfare", 1.0, -6.0)
	SceneRouter.draft["farm_name"] = _edit.text
	_start.disabled = true
	if not await SceneRouter.start_farming():
		_start.disabled = false
