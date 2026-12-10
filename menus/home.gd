extends MenuScreen
## Home screen: the "Sementeira" wooden sign swinging at the top, and the
## stacked buttons in the lower half. Continue is hidden until a save exists.

const SETTINGS := preload("res://menus/settings.tscn")
const CREDITS := preload("res://menus/credits.tscn")

var _sign: Control
var _logo: TextureRect
var _continue: Button
var _continue_info: Label
var _settings: FitPanel
var _credits: FitPanel
var _notice: FitPanel
var _stack: VBoxContainer
var _time: float = 0.0
var _credits_btn: Button
var _quit_btn: Button


func _ready() -> void:
	# Logo: painted wooden sign hanging from two ropes, gently swinging.
	_sign = Control.new()
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sign)
	for x: float in [-190.0, 190.0]:
		var rope := TextureRect.new()
		rope.texture = UiKit.tex("rope")
		rope.stretch_mode = TextureRect.STRETCH_TILE
		rope.size = Vector2(12, 60)
		rope.position = Vector2(x - 6.0, -8.0)
		rope.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sign.add_child(rope)
	_logo = TextureRect.new()
	_logo.texture = UiKit.tex("logo_sign")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sign.add_child(_logo)

	_stack = VBoxContainer.new()
	_stack.add_theme_constant_override("separation", 12)
	add_child(_stack)
	_continue = UiKit.button("Continue", "green", Vector2(300, 80), 32)
	_continue.pressed.connect(_on_continue)
	_stack.add_child(_continue)
	_continue_info = UiKit.label("", 16, "WoodLabel")
	_continue_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stack.add_child(_continue_info)
	var play := UiKit.button("Play", "", Vector2(300, 64), 28)
	play.pressed.connect(func() -> void:
		AudioManager.play("click")
		SceneRouter.go("slots"))
	_stack.add_child(play)
	var settings := UiKit.button("Settings", "", Vector2(300, 64), 28)
	settings.pressed.connect(func() -> void: open_overlay("settings"))
	_stack.add_child(settings)

	var credits := UiKit.button("Credits", "text", Vector2(96, 56), 20)
	credits.name = "CreditsButton"
	credits.anchor_top = 1.0
	credits.anchor_bottom = 1.0
	_credits_btn = credits
	credits.pressed.connect(func() -> void: open_overlay("credits"))
	add_child(credits)
	# Quit: desktop only (hidden on mobile and in browsers).
	if SceneRouter.can_quit():
		var quit := UiKit.button("Quit", "text", Vector2(96, 56), 20)
		quit.name = "QuitButton"
		quit.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		quit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_quit_btn = quit
		quit.pressed.connect(SceneRouter.quit)
		add_child(quit)

	_settings = SETTINGS.instantiate()
	add_child(_settings)
	# Play-test 13: Back returns to the home screen.
	_settings.call("set_outer_back", func() -> void: pass)
	_credits = CREDITS.instantiate()
	add_child(_credits)
	_arrange()
	refresh()


## Slot that Continue loads: the last played one (or the most recent save).
static func continue_slot() -> int:
	if SaveManager.slot_exists(ProfileManager.last_slot):
		return ProfileManager.last_slot
	var best := 0
	var best_time := -1
	for n in range(1, Config.SLOT_COUNT + 1):
		var s := SaveManager.summary(n)
		if not s.is_empty() and int(s["last_played_at"]) > best_time:
			best_time = int(s["last_played_at"])
			best = n
	return best


func continue_visible() -> bool:
	return _continue.visible


func refresh() -> void:
	var slot := continue_slot()
	_continue.visible = slot > 0
	_continue_info.visible = slot > 0
	if slot > 0:
		var s := SaveManager.summary(slot)
		_continue_info.text = "%s  ·  %s" % [s["farm_name"], SaveManager.format_play_time(int(s["play_time_s"]))]
	_arrange()
	# One-time message after a v2 save was moved into a slot.
	if ProfileManager.notices.has("v2_migrated"):
		var moved := int(ProfileManager.notices["v2_migrated"])
		ProfileManager.take_notice("v2_migrated")
		_notice = FitPanel.create("Welcome back", Vector2(460, 0))
		add_child(_notice)
		_notice.content.add_child(UiKit.wrapped("Your farm is safe in slot %d. Tap Change outfit in the pause menu to create your farmer." % moved, 20, "", true))
		var ok := UiKit.button("OK", "green", Vector2(0, 56))
		ok.pressed.connect(_notice.close)
		_notice.add_action(ok)
		_notice.open.call_deferred()


func notice_text() -> String:
	return (_notice.content.get_child(0) as Label).text if _notice != null else ""


func open_overlay(which: String) -> void:
	AudioManager.play("click")
	if which == "settings":
		_settings.open()
	else:
		_credits.open()


func _on_continue() -> void:
	AudioManager.play("click")
	var slot := continue_slot()
	if slot > 0:
		SceneRouter.play_slot(slot)


func apply_safe_area() -> void:
	super.apply_safe_area()
	if _stack != null:
		_arrange()


func _arrange() -> void:
	var view := size
	var s := safe()
	for b: Control in [_credits_btn, _quit_btn]:
		if b == null:
			continue
		b.offset_top = -64.0 - s.w
		b.offset_bottom = -8.0 - s.w
	if _credits_btn != null:
		_credits_btn.offset_left = EDGE + s.x
		_credits_btn.offset_right = EDGE + s.x + _credits_btn.get_combined_minimum_size().x
	if _quit_btn != null:
		_quit_btn.offset_right = -EDGE - s.z
		_quit_btn.offset_left = -EDGE - s.z - _quit_btn.get_combined_minimum_size().x
	var portrait := view.x < view.y
	_stack.reset_size()
	var stack := _stack.get_combined_minimum_size()
	_stack.size = stack
	# The sign takes what the button stack leaves free above it.
	var foot := 76.0 + s.w
	var logo_w := minf(view.x * 0.9, 560.0) if portrait else minf(view.x * 0.62, 560.0)
	var room := view.y - s.y - stack.y - foot - 44.0 - 16.0
	logo_w = clampf(minf(logo_w, room * 720.0 / 300.0), 180.0, 560.0)
	var logo_h := logo_w * 300.0 / 720.0
	_sign.position = Vector2(view.x * 0.5, 0)
	_logo.size = Vector2(logo_w, logo_h)
	_logo.position = Vector2(-logo_w * 0.5, 44.0 + s.y)
	# The ropes reach the top edge of the screen, above the safe area.
	var above := global_position.y if is_inside_tree() else 0.0
	for i in 2:
		var rope := _sign.get_child(i) as Control
		rope.position = Vector2((-0.5 if i == 0 else 0.5) * logo_w * 0.68 - 6.0, -8.0 - above)
		rope.size.y = 60.0 + s.y + above
	if not portrait and room < 120.0:
		# A phone on its side is too low for sign over buttons: sign on the
		# left, buttons on the right.
		logo_w = clampf(view.x * 0.42, 180.0, 420.0)
		logo_h = logo_w * 300.0 / 720.0
		_sign.position = Vector2(view.x * 0.27, 0)
		_logo.size = Vector2(logo_w, logo_h)
		_logo.position = Vector2(-logo_w * 0.5, maxf((view.y - logo_h) * 0.5 - 24.0, 44.0 + s.y))
		for i in 2:
			var rope := _sign.get_child(i) as Control
			rope.position.x = (-0.5 if i == 0 else 0.5) * logo_w * 0.68 - 6.0
			rope.size.y = _logo.position.y + 16.0 + above
		_stack.position = Vector2(view.x * 0.73 - stack.x * 0.5, maxf((view.y - stack.y) * 0.5, 8.0 + s.y))
		return
	# Centred in the lower half, never over the sign or the bottom buttons.
	var top := maxf(view.y * 0.5 + (view.y * 0.5 - stack.y) * 0.5 - 10.0, 44.0 + s.y + logo_h + 16.0)
	_stack.position = Vector2((view.x - stack.x) * 0.5, minf(top, view.y - stack.y - foot))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_sign.rotation = sin(_time * 1.1) * 0.022
