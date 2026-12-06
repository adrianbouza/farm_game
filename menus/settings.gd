class_name SettingsPanel
extends PaperCard
## Settings card, shared by the home screen and the pause menu. Settings are
## global (ProfileManager), not per save slot. The v1 "reset save" is gone:
## deleting a slot replaces it.

var _values: Dictionary = {}      # key -> Label showing the value
var _choices: Dictionary = {}     # key -> {value: Button}
var _toggles: Dictionary = {}     # key -> Button


func _init() -> void:
	super._init()
	title = "Settings"
	card_min_size = Vector2(520, 0)


func _ready() -> void:
	super._ready()
	content.add_theme_constant_override("separation", 10)
	_slider("music_volume", "Music volume")
	_slider("sfx_volume", "Sound effects volume")
	_toggle("vibration", "Vibration")
	_choice("joystick", "Joystick side", [["floating", "Floating"], ["left", "Fixed left"], ["right", "Fixed right"]])
	_choice("graphics", "Graphics quality", [["auto", "Auto"], ["low", "Low"], ["medium", "Medium"], ["high", "High"]])
	_toggle("show_fps", "Show FPS")
	_choice("language", "Language", ProfileManager.LANGUAGES)
	if Config.test_options_enabled and SceneRouter.in_game():
		_toggle("god_mode", "God mode (test)")
	_refresh()


func _row(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := UiKit.label(text, 21, "NumberLabel")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	content.add_child(row)
	return row


func _slider(key: String, text: String) -> void:
	var row := _row(text)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.custom_minimum_size = Vector2(190, 44)
	s.focus_mode = Control.FOCUS_NONE
	s.value = int(ProfileManager.get_setting(key))
	row.add_child(s)
	var v := UiKit.label("", 21, "NumberLabel")
	v.custom_minimum_size = Vector2(46, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	_values[key] = v
	s.value_changed.connect(func(value: float) -> void:
		ProfileManager.set_setting(key, int(value))
		v.text = str(int(value)))
	s.drag_ended.connect(func(_changed: bool) -> void:
		if key == "sfx_volume":
			AudioManager.play("pop"))


func _toggle(key: String, text: String) -> void:
	var row := _row(text)
	var b := UiKit.button("", "", Vector2(104, 50), 21)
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


func _choice(key: String, text: String, options: Array) -> void:
	var row := _row(text)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	row.add_child(box)
	_choices[key] = {}
	for opt: Array in options:
		var b := Button.new()
		b.text = opt[1]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 44)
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
	for key in _choices:
		var current := String(ProfileManager.get_setting(key))
		for value in _choices[key]:
			(_choices[key][value] as Button).theme_type_variation = "TabButtonActive" if value == current else "TabButton"


func open() -> void:
	_refresh()
	super.open()
