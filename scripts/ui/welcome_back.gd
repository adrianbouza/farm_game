extends PaperCard
## "Welcome back" card with the offline earnings and a Collect button. One
## tap on Collect is the only way out: it cannot be swiped or tapped away.

var _amount: int = 0
var _amount_label: Label
var _detail: Label


func _init() -> void:
	super._init()
	title = "Welcome back!"
	card_min_size = Vector2(440, 0)
	dismissable = false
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
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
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
	_detail.text = "Your helpers kept selling for %s" % away
	open()


func _collect(multiplier: int) -> void:
	GameState.add_money(_amount * multiplier)
	GameState.pending_offline_earnings = 0
	AudioManager.play("kaching")
	close()
	SaveManager.save_game()
