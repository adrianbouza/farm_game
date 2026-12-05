extends CanvasLayer
## Minimal HUD: money and hearts pills (top-right), the Farm Journal goal pill
## (top centre), settings + upgrades buttons (left edge), floating joystick,
## goal arrow, banners, the info card and the modal panels.

const JOYSTICK := preload("res://scenes/ui/joystick.tscn")
const UPGRADE_PANEL := preload("res://scenes/ui/upgrade_panel.tscn")
const SETTINGS := preload("res://scenes/ui/settings.tscn")
const WELCOME_BACK := preload("res://scenes/ui/welcome_back.tscn")
const DebugOverlay := preload("res://scripts/ui/debug_overlay.gd")

var _root: Control
var _money_pill: PanelContainer
var _money_label: Label
var _shown_money: float = 0.0
var _money_tween: Tween
var _pulse_tween: Tween
var _dot: Panel
var _arrow: Control
var _banner: PanelContainer
var _banner_label: Label
var _banner_tween: Tween
var _upgrade_panel: Control
var _settings: Control
var _welcome: Control
var _debug: Control
var _touches: Dictionary = {}
var _hearts_pill: PanelContainer
var _hearts_label: Label
var _goal_pill: PanelContainer
var _goal_label: Label
var _goal_icon: TextureRect
var _card: InfoCard
var _press_pos: Vector2 = Vector2.ZERO
var _press_ms: int = -100000
var _arrow_target: Variant = null    # world position the arrow leads to


func _ready() -> void:
	_apply_ui_scale()
	get_tree().root.size_changed.connect(_apply_ui_scale)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiKit.theme()
	add_child(_root)
	_root.add_child(JOYSTICK.instantiate())

	var safe := _safe_margins()

	# Money counter: white rounded pill, cash icon, bold number.
	_money_pill = PanelContainer.new()
	_money_pill.add_theme_stylebox_override("panel", UiKit.stylebox(Color.WHITE, 28, true))
	_money_pill.anchor_left = 1.0
	_money_pill.anchor_right = 1.0
	_money_pill.offset_right = -18.0 - safe.z
	_money_pill.offset_top = 16.0 + safe.y
	_money_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_money_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cash := TextureRect.new()
	cash.texture = UiKit.item_icon(&"cash")
	cash.custom_minimum_size = Vector2(44, 44)
	cash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(cash)
	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 34)
	h.add_child(_money_label)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(6, 0)
	h.add_child(pad)
	_money_pill.add_child(h)
	_root.add_child(_money_pill)
	_shown_money = GameState.money
	_set_money_text(_shown_money)

	# Reputation hearts, under the money.
	_hearts_pill = PanelContainer.new()
	_hearts_pill.add_theme_stylebox_override("panel", UiKit.stylebox(Color.WHITE, 22, true))
	_hearts_pill.anchor_left = 1.0
	_hearts_pill.anchor_right = 1.0
	_hearts_pill.offset_right = -18.0 - safe.z
	_hearts_pill.offset_top = 86.0 + safe.y
	_hearts_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hearts_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 6)
	hh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heart := TextureRect.new()
	heart.texture = UiKit.item_icon(&"heart")
	heart.custom_minimum_size = Vector2(30, 30)
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hh.add_child(heart)
	_hearts_label = Label.new()
	_hearts_label.add_theme_font_size_override("font_size", 24)
	_hearts_label.add_theme_color_override("font_color", Color("c2417a"))
	hh.add_child(_hearts_label)
	var hpad := Control.new()
	hpad.custom_minimum_size = Vector2(4, 0)
	hh.add_child(hpad)
	_hearts_pill.add_child(hh)
	_root.add_child(_hearts_pill)
	_on_hearts_changed(GameState.hearts)

	# Farm Journal: the current goal, top centre. Tap it to be shown the way.
	_goal_pill = PanelContainer.new()
	_goal_pill.add_theme_stylebox_override("panel", UiKit.stylebox(Color(1, 1, 1, 0.94), 22, true))
	_goal_pill.anchor_left = 0.5
	_goal_pill.anchor_right = 0.5
	_goal_pill.offset_top = 14.0 + safe.y
	_goal_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_goal_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_goal_pill.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_on_goal_tapped())
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 8)
	gh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gpad := Control.new()
	gpad.custom_minimum_size = Vector2(4, 0)
	gh.add_child(gpad)
	_goal_icon = TextureRect.new()
	_goal_icon.custom_minimum_size = Vector2(30, 30)
	_goal_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_goal_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gh.add_child(_goal_icon)
	_goal_label = Label.new()
	_goal_label.add_theme_font_size_override("font_size", 20)
	gh.add_child(_goal_label)
	var gpad2 := Control.new()
	gpad2.custom_minimum_size = Vector2(6, 0)
	gh.add_child(gpad2)
	_goal_pill.add_child(gh)
	_root.add_child(_goal_pill)

	# Left edge buttons.
	var settings_btn := HudIconButton.new("gear", UiKit.PURPLE)
	settings_btn.position = Vector2(16 + safe.x, 150)
	_root.add_child(settings_btn)
	var upgrade_btn := HudIconButton.new("upgrade", UiKit.GREEN)
	upgrade_btn.position = Vector2(16 + safe.x, 228)
	_root.add_child(upgrade_btn)
	_dot = Panel.new()
	_dot.add_theme_stylebox_override("panel", UiKit.stylebox(UiKit.RED, 10, false, Color.WHITE, 3))
	_dot.size = Vector2(20, 20)
	_dot.position = Vector2(50, -6)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upgrade_btn.add_child(_dot)

	# Next-goal arrow.
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.visible = false
	_arrow.draw.connect(_draw_arrow)
	_root.add_child(_arrow)

	# Banner ("Golden Acres unlocked!").
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", UiKit.stylebox(Color.WHITE, 26, true))
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.offset_top = 90.0
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	_banner_label = Label.new()
	_banner_label.add_theme_font_size_override("font_size", 36)
	_banner_label.add_theme_color_override("font_color", UiKit.GREEN_DARK)
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 22)
	bm.add_theme_constant_override("margin_right", 22)
	bm.add_child(_banner_label)
	_banner.add_child(bm)
	_root.add_child(_banner)

	# Info card (tap an object).
	_card = InfoCard.new()
	_root.add_child(_card)

	# Modal panels.
	_upgrade_panel = UPGRADE_PANEL.instantiate()
	_root.add_child(_upgrade_panel)
	_settings = SETTINGS.instantiate()
	_root.add_child(_settings)
	_welcome = WELCOME_BACK.instantiate()
	_root.add_child(_welcome)
	upgrade_btn.pressed.connect(func() -> void: _upgrade_panel.call("open"))
	settings_btn.pressed.connect(func() -> void: _settings.call("open"))

	if Config.debug_overlay_enabled:
		_debug = DebugOverlay.new()
		_debug.position = Vector2(100 + safe.x, 16 + safe.y)
		_root.add_child(_debug)

	EventBus.money_changed.connect(_on_money_changed)
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_dot())
	EventBus.banner.connect(show_banner)
	EventBus.hearts_changed.connect(_on_hearts_changed)
	EventBus.goal_changed.connect(_refresh_goal)
	EventBus.show_info.connect(func(t: Node) -> void: _card.open(t as Tappable))
	_refresh_goal()
	_refresh_dot()
	if GameState.pending_offline_earnings > 0:
		_welcome.call("show_earnings", GameState.pending_offline_earnings, GameState.pending_offline_seconds)


## Portrait screens get a larger UI scale so buttons stay thumb-sized.
func _apply_ui_scale() -> void:
	var win := DisplayServer.window_get_size()
	var factor := 1.7 if win.x < win.y else 1.0
	if not is_equal_approx(get_tree().root.content_scale_factor, factor):
		get_tree().root.content_scale_factor = factor


## Extra margins (left, top, right, bottom) for notches, in canvas units.
func _safe_margins() -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		return Vector4.ZERO
	var k := get_viewport().get_visible_rect().size.x / float(win.x)
	return Vector4(safe.position.x, safe.position.y, win.x - safe.end.x, win.y - safe.end.y) * k


# ---------------------------------------------------------------- money
func _set_money_text(v: float) -> void:
	_shown_money = v
	_money_label.text = GameState.format_money(int(round(v)))


func _on_money_changed(amount: int) -> void:
	var gain := amount > _shown_money
	if _money_tween != null:
		_money_tween.kill()
	_money_tween = create_tween()
	_money_tween.set_ignore_time_scale(true)
	_money_tween.tween_method(_set_money_text, _shown_money, float(amount), 0.3)
	if gain and (_pulse_tween == null or not _pulse_tween.is_running()):
		_money_pill.pivot_offset = _money_pill.size * 0.5
		_pulse_tween = create_tween()
		_pulse_tween.set_ignore_time_scale(true)
		_pulse_tween.tween_property(_money_pill, "scale", Vector2(1.12, 1.12), 0.08)
		_pulse_tween.tween_property(_money_pill, "scale", Vector2.ONE, 0.14)
	_refresh_dot()


func _refresh_dot() -> void:
	_dot.visible = GameState.any_upgrade_affordable()


func _on_hearts_changed(amount: int) -> void:
	_hearts_label.text = str(amount)


# ---------------------------------------------------------------- goal tracker
func _refresh_goal() -> void:
	var g := GoalTracker.current()
	_goal_pill.visible = g != null
	if g == null:
		return
	_goal_label.text = GoalTracker.text(g)
	_goal_icon.texture = GoalTracker.icon(g)
	_goal_icon.visible = _goal_icon.texture != null


## Pans the camera to the goal and shows the arrow until the player gets there.
func _on_goal_tapped() -> void:
	var g := GoalTracker.current()
	if g == null:
		return
	AudioManager.play("click")
	var pos: Variant = GoalTracker.target_position(g)
	if pos == null:
		return
	_arrow_target = pos
	EventBus.camera_focus.emit(pos, false)


# ---------------------------------------------------------------- banner
func show_banner(text: String) -> void:
	_banner_label.text = text
	_banner.visible = true
	_banner.modulate.a = 0.0
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_ignore_time_scale(true)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.2)
	_banner_tween.tween_interval(1.5)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.3)
	_banner_tween.tween_callback(func() -> void: _banner.visible = false)


# ---------------------------------------------------------------- goal arrow
func _draw_arrow() -> void:
	var pts := PackedVector2Array([Vector2(26, 0), Vector2(-14, -20), Vector2(-6, 0), Vector2(-14, 20)])
	_arrow.draw_colored_polygon(pts, Color("ffb13b"))
	pts.append(pts[0])
	_arrow.draw_polyline(pts, Color("3a2616"), 4.0, true)


func _process(_delta: float) -> void:
	_update_arrow()
	# Moving the joystick closes the info card.
	if _card.is_open() and GameState.joystick_vector != Vector2.ZERO:
		_card.close()


## The arrow leads to the current goal after its pill was tapped, until the
## player gets there (this replaces the v1 "cheapest pad" arrow).
func _update_arrow() -> void:
	var cam := get_viewport().get_camera_3d()
	var player := GameState.player()
	if _arrow_target == null or cam == null or player == null:
		_arrow.visible = false
		return
	var target: Vector3 = _arrow_target
	if player.global_position.distance_to(target) < 4.5:
		_arrow_target = null
		_arrow.visible = false
		return
	var view := get_viewport().get_visible_rect().size
	var screen := cam.unproject_position(target)
	var inner := Rect2(Vector2(40, 40), view - Vector2(80, 80))
	var bounce := absf(sin(Time.get_ticks_msec() * 0.006)) * 10.0
	if inner.has_point(screen):
		# On screen: hover above the target, pointing down at it.
		_arrow.position = screen + Vector2(0, -70.0 - bounce)
		_arrow.rotation = PI * 0.5
		_arrow.visible = true
		return
	var center := view * 0.5
	var dir := (screen - center).normalized()
	var edge := Rect2(Vector2(70, 70), view - Vector2(140, 140))
	var p := Vector2(clampf(screen.x, edge.position.x, edge.end.x), clampf(screen.y, edge.position.y, edge.end.y))
	_arrow.position = p + dir * bounce
	_arrow.rotation = dir.angle()
	_arrow.visible = true


# ---------------------------------------------------------------- tapping objects
## A tap is a press released within TAP_MAX_TIME that moved less than
## TAP_MAX_MOVE. It never moves the player (the joystick ignores it too).
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		_press_pos = event.position
		_press_ms = Time.get_ticks_msec()
		return
	var quick := Time.get_ticks_msec() - _press_ms <= int(Config.TAP_MAX_TIME * 1000.0)
	if quick and event.position.distance_to(_press_pos) < Config.TAP_MAX_MOVE:
		tap(event.position)


## Opens the card of whatever is under `screen_pos`; tapping empty ground closes it.
func tap(screen_pos: Vector2) -> Tappable:
	var hit := pick(screen_pos)
	if hit != null:
		_card.open(hit)
	else:
		_card.close()
	return hit


func pick(screen_pos: Vector2) -> Tappable:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var from := cam.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(screen_pos) * 400.0, Tappable.LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") as Tappable if not hit.is_empty() else null


func info_card() -> InfoCard:
	return _card


# ---------------------------------------------------------------- debug
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		toggle_debug()


func _input(event: InputEvent) -> void:
	# Three-finger tap opens the debug overlay on touch devices.
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = true
			if _touches.size() >= 3:
				toggle_debug()
		else:
			_touches.erase(event.index)


func toggle_debug() -> void:
	if _debug != null:
		_debug.visible = not _debug.visible
