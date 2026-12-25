class_name SettingsPanel
extends FitPanel
## Settings card, shared by the home screen and the pause menu. Settings are
## global (ProfileManager), not per save slot. The v1 "reset save" is gone:
## deleting a slot replaces it.
## Play-test 13: two pages. The main one has sound, vibration, graphics and the
## language (a ‹ name › selector); "HUD" opens the second, with the map's pad
## labels, the guide and the FPS counter, and a Back button to the first. The
## joystick always floats and the pace always adapts: those settings are gone.

const MAIN := "main"
const HUD := "hud"

var page: String = MAIN
var _values: Dictionary = {}      # key -> Label showing the value
var _units: Dictionary = {}       # key -> what follows the number ("%")
var _choices: Dictionary = {}     # key -> {value: Button}
var _toggles: Dictionary = {}     # key -> Button
var _language_name: Label
## Where Back on the main page goes (the pause menu); empty on the home screen.
var _outer_back: Callable = Callable()


func _init() -> void:
	super._init()
	title = "Settings"
	card_min_size = Vector2(520, 0)


func _ready() -> void:
	super._ready()
	content.add_theme_constant_override("separation", 12)
	_build()


## Where Back goes from the main page (an empty Callable: no Back there).
func set_outer_back(action: Callable) -> void:
	_outer_back = action
	if page == MAIN:
		set_back(action)


func show_page(p: String) -> void:
	page = p
	_build()
	_queue_place()


func _build() -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	_values.clear()
	_units.clear()
	_choices.clear()
	_toggles.clear()
	_language_name = null
	if page == HUD:
		set_title("HUD")
		set_back(show_page.bind(MAIN))
		# Play-test 3: hide the badges over pads and shelves for a clean map (they
		# still show beside the farmer, and tapping a pad opens its card).
		_toggle("pad_labels", "Pad labels")
		# Play-test 7: the guide and the tips (their own button turns them off).
		_toggle("guide", "Guide and tips")
		_toggle("show_fps", "Show FPS")
	else:
		set_title("Settings")
		set_back(_outer_back)
		_slider("music_volume", "Music volume")
		_slider("sfx_volume", "Sound effects volume")
		_toggle("vibration", "Vibration")
		# Play-test 24: how much of the farm the camera shows (100% is the usual view).
		_slider(ProfileManager.CAMERA_KEY, "Camera distance", ProfileManager.CAMERA_NEAR, ProfileManager.CAMERA_FAR, ProfileManager.CAMERA_STEP, "%")
		_choice("graphics", "Graphics quality", [["auto", "Auto"], ["low", "Low"], ["medium", "Medium"], ["high", "High"]])
		_language()
		var hud := UiKit.button("HUD", "", Vector2(0, 56), 22)
		hud.name = "HudPage"
		hud.pressed.connect(func() -> void:
			AudioManager.play("click")
			show_page(HUD))
		content.add_child(hud)
		if Config.test_options_enabled and SceneRouter.in_game():
			_toggle("god_mode", "God mode (test)")
	_refresh()


## A row with the setting's name on the left. Sliders and choices put their
## control on a second line, so everything fits a 400-unit phone.
func _row(text: String, stacked: bool = false) -> BoxContainer:
	var row := BoxContainer.new()
	row.vertical = stacked
	# (2 under a stacked row's name, 4 before play-test 24: with the camera's
	# row the card still fits an upright phone without scrolling)
	row.add_theme_constant_override("separation", 2 if stacked else 12)
	var l := UiKit.label(text, 20, "NumberLabel")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	content.add_child(row)
	return row


## A slider that shows and stores whole numbers: a volume (0 to 100), or the
## camera's distance (70% to 130%).
func _slider(key: String, text: String, from: int = 0, to: int = 100, step: int = 5, unit: String = "") -> void:
	var row := _row(text, true)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	row.add_child(line)
	var s := HSlider.new()
	s.name = "Slider_" + key
	s.min_value = from
	s.max_value = to
	s.step = step
	s.custom_minimum_size = Vector2(160, UiScale.MIN_TAP)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE
	s.value = int(ProfileManager.get_setting(key))
	line.add_child(s)
	var v := UiKit.label("", 22, "NumberLabel")
	v.custom_minimum_size = Vector2(46 if unit == "" else 66, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# (a number: nothing to translate)
	v.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.add_child(v)
	_values[key] = v
	_units[key] = unit
	s.value_changed.connect(func(value: float) -> void:
		ProfileManager.set_setting(key, int(value))
		v.text = str(int(value)) + unit)
	s.drag_ended.connect(func(_changed: bool) -> void:
		if key == "sfx_volume":
			AudioManager.play("pop"))


func _toggle(key: String, text: String) -> void:
	var row := _row(text)
	var b := UiKit.button("", "", Vector2(104, 56), 20)
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		if key == "god_mode":
			GameState.set_god_mode(not GameState.is_god_mode())
			SaveManager.save_game()
		else:
			ProfileManager.set_setting(key, not bool(ProfileManager.get_setting(key)))
		_refresh())
	row.add_child(b)
	_toggles[key] = b


## v5 (10.2): each language in its own name; choosing one updates every screen at once.
## Play-test 13: a selector, ‹ Español ›, rather than a button for each.
func _language() -> void:
	var row := _row("Language", true)
	var line := HBoxContainer.new()
	line.name = "Languages"
	line.add_theme_constant_override("separation", int(UiScale.MIN_GAP))
	row.add_child(line)
	var prev := WoodBadge.new("prev", 56.0, "wood")
	prev.name = "LangPrev"
	prev.pressed.connect(step_language.bind(-1))
	line.add_child(prev)
	var plate := UiKit.panel("RowPanel")
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.custom_minimum_size = Vector2(80, 56)       # fits a 360-wide phone
	line.add_child(plate)
	_language_name = UiKit.label("", 22, "NumberLabel")
	_language_name.name = "LangName"
	_language_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_language_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# "Português (Brasil)" wraps on a narrow phone rather than widen the card.
	_language_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A language's own name is never translated.
	_language_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	plate.add_child(_language_name)
	var next := WoodBadge.new("next", 56.0, "wood")
	next.name = "LangNext"
	next.pressed.connect(step_language.bind(1))
	line.add_child(next)


## Back on the HUD page returns to the main page (the panel stays open).
func go_back() -> void:
	if page == HUD:
		AudioManager.play("click")
		show_page(MAIN)
		return
	super.go_back()


## The next (+1) or previous (-1) language, round the list.
func step_language(dir: int) -> void:
	var codes: Array = Loc.LANGUAGES.map(func(l: Array) -> String: return l[0])
	var i := codes.find(Loc.current)
	Loc.set_language(String(codes[posmod(i + dir, codes.size())]))
	_refresh()


func _choice(key: String, text: String, options: Array) -> void:
	var row := _row(text, true)
	# The options wrap onto a second line on a narrow phone.
	var box := HFlowContainer.new()
	box.add_theme_constant_override("h_separation", int(UiScale.MIN_GAP))
	box.add_theme_constant_override("v_separation", int(UiScale.MIN_GAP))
	row.add_child(box)
	_choices[key] = {}
	for opt: Array in options:
		var b := UiKit.tab_button(opt[1], null, 64.0)
		var value: String = opt[0]
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			ProfileManager.set_setting(key, value)
			_refresh())
		box.add_child(b)
		_choices[key][value] = b


func _refresh() -> void:
	for key in _values:
		(_values[key] as Label).text = str(int(ProfileManager.get_setting(key))) + String(_units.get(key, ""))
	for key in _toggles:
		var on: bool = GameState.is_god_mode() if key == "god_mode" else bool(ProfileManager.get_setting(key))
		var b: Button = _toggles[key]
		b.text = "On" if on else "Off"
		b.theme_type_variation = "GreenButton" if on else ""
	if _language_name != null:
		for l: Array in Loc.LANGUAGES:
			if l[0] == Loc.current:
				_language_name.text = l[1]
	for key in _choices:
		var current := String(ProfileManager.get_setting(key))
		for value in _choices[key]:
			(_choices[key][value] as Button).theme_type_variation = "TabButtonActive" if value == current else "TabButton"


func open() -> void:
	if page != MAIN:
		page = MAIN
		_build()
	_refresh()
	super.open()
