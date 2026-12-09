extends FitPanel
## "Welcome back" card with the offline earnings and a Collect button. One
## tap on Collect is the only way out: it has no close button and a tap
## outside does nothing.

var _amount: int = 0
var _amount_label: Label
var _detail: Label


func _init() -> void:
	super._init()
	title = "Welcome back!"
	card_min_size = Vector2(440, 0)
	show_close = false


func _ready() -> void:
	super._ready()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	_detail = UiKit.wrapped("", 19, "MutedLabel", true)
	content.add_child(_detail)
	_amount_label = UiKit.header("", 52)
	_amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_amount_label.add_theme_color_override("font_color", UiKit.LEAF_DARK)
	content.add_child(_amount_label)
	# Collect stays at the bottom of the panel, whatever the text above does.
	var buttons := footer
	var collect := UiKit.button("Collect", "green", Vector2(190, 64), 28)
	collect.name = "Collect"
	collect.pressed.connect(func() -> void: _collect(1))
	buttons.add_child(collect)
	# Stub for a future rewarded ad; hidden behind a feature flag.
	if Config.rewarded_x2_enabled:
		var double := UiKit.button("x2", "", Vector2(100, 62), 28)
		double.pressed.connect(func() -> void: _collect(2))
		buttons.add_child(double)


func show_earnings(amount: int, seconds: float) -> void:
	_amount = amount
	_amount_label.text = GameState.format_money(amount)
	var minutes := int(seconds / 60.0)
	@warning_ignore("integer_division")
	var away := "%d min" % minutes if minutes < 60 else "%dh %02dm" % [minutes / 60, minutes % 60]
	_detail.text = tr("Your helpers kept selling for %s") % away
	if GameState.pending_offline_capped:
		_detail.text += "\n" + tr("That is all the farm keeps while you are away (%s). Night Shift keeps more.") % GameState.format_money(SaveManager.offline_money_cap())
	open()


func _collect(multiplier: int) -> void:
	GameState.add_money(_amount * multiplier)
	GameState.pending_offline_earnings = 0
	AudioManager.play("kaching")
	close()
	SaveManager.save_game()
