class_name SettingsPanel
extends FitPanel
## Settings card, shared by the home screen and the pause menu. Settings are
## global (ProfileManager), not per save slot. The v1 "reset save" is gone:
## deleting a slot replaces it.

var _values: Dictionary = {}      # key -> Label showing the value
var _choices: Dictionary = {}     # key -> {value: Button}
var _languages: Dictionary = {}
var _toggles: Dictionary = {}     # key -> Button


func _init() -> void:
	super._init()
	title = "Settings"
	card_min_size = Vector2(520, 0)


func _ready() -> void:
	super._ready()
	content.add_theme_constant_override("separation", 12)
	_slider("music_volume", "Music volume")
	_slider("sfx_volume", "Sound effects volume")
	_toggle("vibration", "Vibration")
	_choice("joystick", "Joystick side", [["floating", "Floating"], ["left", "Fixed left"], ["right", "Fixed right"]])
	_choice("graphics", "Graphics quality", [["auto", "Auto"], ["low", "Low"], ["medium", "Medium"], ["high", "High"]])
	# v5 (4.2): how busy the farm may get. Relaxed keeps the Busy level at 1 to 3, Busy at 3 to 5.
	_choice("pace", "Pace", [["relaxed", "Relaxed"], ["normal", "Normal"], ["busy", "Busy"]])
	# Play-test 3: hide the badges over pads and shelves for a clean map (they
	# still show beside the farmer, and tapping a pad opens its card).
	_toggle("pad_labels", "Pad labels")
	# Play-test 7: the guide and the tips (their own button turns them off).
	_toggle("guide", "Guide and tips")
	_language()
	_toggle("show_fps", "Show FPS")
	if Config.test_options_enabled and SceneRouter.in_game():
		_toggle("god_mode", "God mode (test)")
	_refresh()


## A row with the setting's name on the left. Sliders and choices put their
## control on a second line, so everything fits a 400-unit phone.
func _row(text: String, stacked: bool = false) -> BoxContainer:
	var row := BoxContainer.new()
	row.vertical = stacked
	row.add_theme_constant_override("separation", 4 if stacked else 12)
	var l := UiKit.label(text, 20, "NumberLabel")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	content.add_child(row)
	return row


## Volume slider: shows and stores 0 to 100.
func _slider(key: String, text: String) -> void:
	var row := _row(text, true)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	row.add_child(line)
	var s := HSlider.new()
	s.name = "Slider_" + key
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.custom_minimum_size = Vector2(160, UiScale.MIN_TAP)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE
	s.value = int(ProfileManager.get_setting(key))
	line.add_child(s)
	var v := UiKit.label("", 22, "NumberLabel")
	v.custom_minimum_size = Vector2(46, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(v)
	_values[key] = v
	s.value_changed.connect(func(value: float) -> void:
		ProfileManager.set_setting(key, int(value))
		v.text = str(int(value)))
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
func _language() -> void:
	var row := _row("Language", true)
	var box := HFlowContainer.new()
	box.name = "Languages"
	box.add_theme_constant_override("h_separation", int(UiScale.MIN_GAP))
	box.add_theme_constant_override("v_separation", int(UiScale.MIN_GAP))
	row.add_child(box)
	for l: Array in Loc.LANGUAGES:
		var b := UiKit.tab_button(l[1], null, 64.0)
		b.name = "Lang_" + String(l[0])
		# A language's own name is never translated.
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var code: String = l[0]
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			Loc.set_language(code)
			_refresh())
		box.add_child(b)
		_languages[code] = b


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
		(_values[key] as Label).text = str(int(ProfileManager.get_setting(key)))
	for key in _toggles:
		var on: bool = GameState.is_god_mode() if key == "god_mode" else bool(ProfileManager.get_setting(key))
		var b: Button = _toggles[key]
		b.text = "On" if on else "Off"
		b.theme_type_variation = "GreenButton" if on else ""
	for code in _languages:
		(_languages[code] as Button).theme_type_variation = "TabButtonActive" if code == Loc.current else "TabButton"
	for key in _choices:
		var current := String(ProfileManager.get_setting(key))
		for value in _choices[key]:
			(_choices[key][value] as Button).theme_type_variation = "TabButtonActive" if value == current else "TabButton"


func open() -> void:
	_refresh()
	super.open()
