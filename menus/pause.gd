extends FitPanel
## In-game pause menu (opened from the Menu badge): Resume, Settings, Change
## outfit, Save and return to the home screen. The game is paused while it or
## one of its sub-screens is open.

signal settings_requested
signal outfit_requested
signal home_requested

var _farm: Label


func _init() -> void:
	super._init()
	title = "Paused"
	card_min_size = Vector2(400, 0)


func _ready() -> void:
	super._ready()
	content.add_theme_constant_override("separation", 12)
	_farm = UiKit.header("", 28)
	_farm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_farm.clip_text = true
	_farm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(_farm)
	var resume := UiKit.button("Resume", "green", Vector2(0, 64), 26)
	resume.pressed.connect(close)
	content.add_child(resume)
	var settings := UiKit.button("Settings", "", Vector2(0, 56))
	settings.pressed.connect(func() -> void: settings_requested.emit())
	content.add_child(settings)
	var outfit := UiKit.button("Change outfit", "", Vector2(0, 56))
	outfit.pressed.connect(func() -> void: outfit_requested.emit())
	content.add_child(outfit)
	var home := UiKit.button("Save and go to home screen", "", Vector2(0, 56), 20)
	home.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # v5 (10.2): a long translation wraps
	home.pressed.connect(func() -> void: home_requested.emit())
	content.add_child(home)
	content.add_child(UiKit.wrapped("The farm also saves by itself every few seconds.", 16, "MutedLabel", true))


func open() -> void:
	_farm.text = "%s  ·  %d%%" % [SaveManager.farm_name, Achievements.percent()]
	super.open()
