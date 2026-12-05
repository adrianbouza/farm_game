extends Control
## Settings: music, SFX, vibration toggles and reset save (with confirm).

var _toggles: Dictionary = {}
var _reset_btn: Button
var _confirm: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(420, 0)
	center.add_child(card)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	card.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margin.add_child(v)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := HudIconButton.new("close", UiKit.RED, 48.0)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)
	v.add_child(header)

	var entries: Array = [["music", "Music"], ["sfx", "Sound effects"], ["vibration", "Vibration"]]
	if Config.test_options_enabled:
		entries.append(["unlimited_money", "Unlimited money (test)"])
	for entry: Array in entries:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = entry[1]
		l.add_theme_font_size_override("font_size", 24)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 46)
		b.focus_mode = Control.FOCUS_NONE
		var key: String = entry[0]
		b.pressed.connect(func() -> void: _toggle(key))
		row.add_child(b)
		_toggles[key] = b
		v.add_child(row)

	_reset_btn = Button.new()
	_reset_btn.text = "Reset save"
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_style(_reset_btn, UiKit.RED)
	_reset_btn.pressed.connect(func() -> void:
		_reset_btn.visible = false
		_confirm.visible = true)
	v.add_child(_reset_btn)
	_confirm = HBoxContainer.new()
	_confirm.visible = false
	_confirm.add_theme_constant_override("separation", 10)
	var q := Label.new()
	q.text = "Erase all progress?"
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm.add_child(q)
	var yes := Button.new()
	yes.text = "Yes"
	yes.focus_mode = Control.FOCUS_NONE
	_style(yes, UiKit.RED)
	yes.pressed.connect(func() -> void: SaveManager.reset_game())
	_confirm.add_child(yes)
	var no := Button.new()
	no.text = "No"
	no.focus_mode = Control.FOCUS_NONE
	no.pressed.connect(func() -> void:
		_confirm.visible = false
		_reset_btn.visible = true)
	_confirm.add_child(no)
	v.add_child(_confirm)
	_refresh()


func _style(b: Button, col: Color) -> void:
	for state in ["normal", "hover", "pressed"]:
		var sb := UiKit.stylebox(col if state != "pressed" else col.darkened(0.12), 14)
		sb.border_color = col.darkened(0.3)
		sb.border_width_bottom = 4
		b.add_theme_stylebox_override(state, sb)


func _toggle(key: String) -> void:
	if key == "unlimited_money":
		GameState.set_unlimited_money(not GameState.is_unlimited_money())
	else:
		GameState.settings[key] = not bool(GameState.settings.get(key, true))
		AudioManager.apply_settings()
	AudioManager.play("click")
	SaveManager.save_game()
	_refresh()


func _refresh() -> void:
	for key in _toggles:
		var on: bool = GameState.settings.get(key, key != "unlimited_money")
		var b: Button = _toggles[key]
		b.text = "On" if on else "Off"
		_style(b, UiKit.GREEN if on else Color("b5ae9e"))


func open() -> void:
	_confirm.visible = false
	_reset_btn.visible = true
	_refresh()
	visible = true
	AudioManager.play("click")


func close() -> void:
	visible = false
	AudioManager.play("click", 0.9)
