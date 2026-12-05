extends Control
## "Welcome back" popup with the offline earnings and a Collect button.

var _amount: int = 0
var _amount_label: Label
var _detail: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	center.add_child(card)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	card.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(v)
	var title := Label.new()
	title.text = "Welcome back!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	v.add_child(title)
	_detail = Label.new()
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.add_theme_color_override("font_color", Color("8a6f55"))
	v.add_child(_detail)
	_amount_label = Label.new()
	_amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_amount_label.add_theme_font_size_override("font_size", 56)
	_amount_label.add_theme_color_override("font_color", UiKit.GREEN_DARK)
	v.add_child(_amount_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	v.add_child(buttons)
	var collect := Button.new()
	collect.text = "Collect"
	collect.custom_minimum_size = Vector2(180, 58)
	collect.focus_mode = Control.FOCUS_NONE
	collect.add_theme_font_size_override("font_size", 28)
	collect.pressed.connect(func() -> void: _collect(1))
	buttons.add_child(collect)
	# Stub for a future rewarded ad; hidden behind a feature flag in v1.
	if Config.rewarded_x2_enabled:
		var double := Button.new()
		double.text = "x2"
		double.custom_minimum_size = Vector2(100, 58)
		double.focus_mode = Control.FOCUS_NONE
		double.pressed.connect(func() -> void: _collect(2))
		buttons.add_child(double)


func show_earnings(amount: int, seconds: float) -> void:
	_amount = amount
	_amount_label.text = GameState.format_money(amount)
	var minutes := int(seconds / 60.0)
	@warning_ignore("integer_division")
	var away := "%d min" % minutes if minutes < 60 else "%dh %02dm" % [minutes / 60, minutes % 60]
	_detail.text = "Your helpers kept selling for %s" % away
	visible = true


func _collect(multiplier: int) -> void:
	GameState.add_money(_amount * multiplier)
	GameState.pending_offline_earnings = 0
	AudioManager.play("kaching")
	visible = false
	SaveManager.save_game()
