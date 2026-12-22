extends CanvasLayer
## The in-game HUD in the wood-and-paper farm look, laid out phone-first
## (v4, Section 2.3). Every element sits in a corner; the middle of the screen
## belongs to the farmer and the joystick.
##   top-left     money and hearts as paper tags on a wooden plank
##   top-right    the Menu badge (barn): pause menu with settings
##   under plank  the Farm Journal note: one line, at most 60% of the screen
##                wide; folds into a 56 x 56 "?" badge after 5 s
##   bottom-right toolbar (Orders, Storage, Overview, Journal): a column up
##                the right edge in portrait, a row in landscape. Play-test 3:
##                upgrades are bought at the buildings (UpgradeStation), so
##                there is no Upgrades badge any more.
##   top centre   banners, toasts and "+$" tickets (banner_box), placed so they
##                never cover the plank, the Menu badge or the journal note
## Everything lives inside a SafeAreaContainer and is laid out again whenever
## UiScale reports a new size or orientation (see _layout).

const JOYSTICK := preload("res://scenes/ui/joystick.tscn")
const UPGRADE_PANEL := preload("res://scenes/ui/upgrade_panel.tscn")
const SETTINGS := preload("res://menus/settings.tscn")
const WELCOME_BACK := preload("res://scenes/ui/welcome_back.tscn")
const PAUSE_MENU := preload("res://menus/pause.tscn")
const ORDERS_PANEL := preload("res://scenes/ui/orders_panel.tscn")
const DebugOverlay := preload("res://scripts/ui/debug_overlay.gd")
const OrdersPanel := preload("res://scripts/ui/orders_panel.gd")

const EDGE := 12.0
const BADGE := 64.0              # toolbar and Menu badges (v4: at least 64)
const BADGE_GAP := 12.0          # between neighbouring badges (v4: at least 12)
const NOTE_BADGE := 56.0
const NOTE_SHARE := 0.6          # the journal note is at most 60% of the screen wide
const NOTE_TEXT := 18
const TOAST_TEXT := 22
const JOURNAL_IDLE := 5.0        # seconds before the note folds into an icon
const MAX_TICKETS := 3

var _root: Control
var _safe: SafeAreaContainer
var _area: Control
var _joystick: Control
var _plank: PanelContainer
var _ropes: Array = []
var _money_tag: PanelContainer
var _money_label: Label
var _shown_money: float = 0.0
var _money_tween: Tween
var _pulse_tween: Tween
var _hearts_label: Label
var _hearts_tag: PanelContainer
var _hearts_icon: Control
var _happy_bar: HappyBar           # play-test 3: happy customers fill it, a full bar is a heart
var _menu_btn: WoodBadge
var _toolbar: BoxContainer
var _orders_btn: WoodBadge
var _overview_btn: WoodBadge
var _wardrobe: bool = false
var _journal_btn: WoodBadge
var _journal: JournalPanel
var _overview: OverviewPanel
var _need_arrows: NeedArrows
var _storage_btn: WoodBadge
var _upgrades_btn: WoodBadge
## Play-test 3: feeds the info card with every hórreo (it has no shape, so it
## is never tapped in the world).
var _storage_tap: Tappable
var _note: PanelContainer
var _note_label: Label
var _asked_until: int = 0
var _note_icon: TextureRect
var _note_tack: TextureRect
var _note_badge: WoodBadge
## Play-test 17: what the goal pays, at the end of its note, and how far it
## is (a thin bar along the note's foot; for a pad: how much of its price is
## paid or in the purse, so it fills as the money comes in).
var _note_reward: Label
var _note_pays: bool = false
var _note_frac: float = 0.0
## The farm's level, on the Journal's badge.
var _level_chip: Label
var _note_idle: float = 0.0
var _note_open: bool = true
var _fps: Label
var _arrow: Control
var _banner_box: VBoxContainer
var _ticket_box: VBoxContainer
var _banner: PanelContainer
## Play-test 11: the toast at the top has no room beside the guide's card
## (see guide_yields).
var _guide_hit: bool = false
var _banner_label: Label
var _banner_tween: Tween
var _upgrade_panel: FitPanel
var _settings: FitPanel
var _welcome: FitPanel
var _pause: FitPanel
var _orders: FitPanel
var _editor: FarmerEditor
var _editor_host: SafeAreaContainer
var _debug: Control
var _touches: Dictionary = {}
var _card: InfoCard
var _press_pos: Vector2 = Vector2.ZERO
var _press_ms: int = -100000
var _arrow_target: Variant = null    # world position the arrow leads to
var _slow: float = 0.0
var _sub_screen: bool = false        # settings / outfit opened from the pause menu
var _sub_dismissed: bool = false     # play-test 13: closed with its X, not Back
var _banners_queued: bool = false
var _coach: Coach


func _ready() -> void:
	add_to_group("hud")
	# Menus keep working while the farm is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiKit.theme()
	add_child(_root)
	_joystick = JOYSTICK.instantiate()
	_joystick.process_mode = Node.PROCESS_MODE_PAUSABLE
	_joystick.set("blocked_at", covers)
	_root.add_child(_joystick)
	_safe = SafeAreaContainer.new()
	_root.add_child(_safe)
	_area = Control.new()
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(_area)

	# ---- top-left: plank with the money and hearts tags, hung by two ropes.
	for i in 2:
		var rope := TextureRect.new()
		rope.texture = UiKit.tex("rope")
		rope.stretch_mode = TextureRect.STRETCH_TILE
		rope.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_area.add_child(rope)
		_ropes.append(rope)
	_plank = UiKit.panel("PlankPanel")
	# A touch that starts on the plank is not a joystick touch.
	_plank.mouse_filter = Control.MOUSE_FILTER_STOP
	var plank_style := UiKit.theme().get_stylebox("panel", "PlankPanel").duplicate() as StyleBox
	plank_style.content_margin_left = 12.0
	plank_style.content_margin_right = 12.0
	plank_style.content_margin_top = 5.0
	plank_style.content_margin_bottom = 11.0
	_plank.add_theme_stylebox_override("panel", plank_style)
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 6)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plank.add_child(tags)
	_money_tag = _tag(tags, IconView.new("sack", 30.0))
	_money_label = UiKit.label("", 24, "NumberLabel")
	_money_tag.get_child(0).add_child(_money_label)
	_hearts_icon = UiKit.icon_rect(UiKit.item_icon(&"heart"), 28.0)
	var hearts_tag := _tag(tags, _hearts_icon)
	_hearts_tag = hearts_tag
	_hearts_label = UiKit.label("", 24, "NumberLabel")
	_hearts_label.add_theme_color_override("font_color", Color("b83b29"))
	hearts_tag.get_child(0).add_child(_hearts_label)
	_happy_bar = HappyBar.new()
	_happy_bar.name = "HappyBar"
	hearts_tag.get_child(0).add_child(_happy_bar)
	_area.add_child(_plank)
	_shown_money = GameState.money
	_set_money_text(_shown_money)
	_on_hearts_changed(GameState.hearts)

	# ---- top-right: one Menu badge.
	_menu_btn = WoodBadge.new("gear", BADGE)        # (play-test 22: a gear; it was a barn)
	_menu_btn.tooltip_text = "Menu"
	_area.add_child(_menu_btn)
	_fps = UiKit.label("", 16, "WoodLabel")
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_area.add_child(_fps)

	# ---- under the plank: Farm Journal note pinned with a tack, one line.
	_note = UiKit.panel("NotePanel")
	_note.mouse_filter = Control.MOUSE_FILTER_STOP
	_note.custom_minimum_size = Vector2(NOTE_BADGE, NOTE_BADGE)
	_note.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_on_goal_tapped())
	var nh := HBoxContainer.new()
	nh.add_theme_constant_override("separation", 8)
	nh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_icon = UiKit.icon_rect(null, 32.0)
	_note_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nh.add_child(_note_icon)
	_note_label = UiKit.label("", NOTE_TEXT)
	_note_label.clip_text = true
	_note_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_note_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nh.add_child(_note_label)
	_note_reward = UiKit.label("", 17, "NumberLabel")
	_note_reward.name = "Reward"
	_note_reward.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_note_reward.add_theme_color_override("font_color", Color("3f8a2e"))
	_note_reward.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_note_reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_reward.visible = false
	nh.add_child(_note_reward)
	_note.add_child(nh)
	_note.draw.connect(_draw_note_bar)
	_area.add_child(_note)
	_note_tack = UiKit.icon_rect(UiKit.tex("tack"), 22.0)
	_area.add_child(_note_tack)
	# Play-test 22: the folded goal is a "?" (it was a notebook, the Farm
	# Journal's own badge in the toolbar: two buttons alike for two things).
	_note_badge = WoodBadge.new("help", NOTE_BADGE)
	_note_badge.name = "GoalBadge"
	_note_badge.tooltip_text = "What next?"
	_note_badge.visible = false
	_note_badge.pressed.connect(func() -> void:
		AudioManager.play("click")
		_set_note_open(true)
		_coach.ask())
	_area.add_child(_note_badge)
	# v5 (8.5): the journal itself (progress and achievements) opens from its own badge.
	_journal_btn = WoodBadge.new("notebook", BADGE)
	_journal_btn.name = "JournalBadge"
	_journal_btn.tooltip_text = "Farm Journal"
	_level_chip = UiKit.label("1", 15, "NumberLabel")
	_level_chip.name = "Level"
	_level_chip.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_level_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_chip.add_theme_color_override("font_color", Color("fff6e0"))
	var chip_box := StyleBoxFlat.new()
	chip_box.bg_color = Color("4a7f3a")
	chip_box.border_color = Color("3a2a1c")
	chip_box.set_border_width_all(2)
	chip_box.set_corner_radius_all(11)
	chip_box.content_margin_left = 6
	chip_box.content_margin_right = 6
	_level_chip.add_theme_stylebox_override("normal", chip_box)
	_journal_btn.add_child(_level_chip)

	# ---- bottom-right: toolbar of three round badges (column or row).
	_toolbar = BoxContainer.new()
	_toolbar.mouse_filter = Control.MOUSE_FILTER_STOP
	_toolbar.add_theme_constant_override("separation", int(BADGE_GAP))
	_orders_btn = WoodBadge.new("truck", BADGE)
	_orders_btn.tooltip_text = "Orders"
	_storage_btn = WoodBadge.new("crate", BADGE)
	_storage_btn.tooltip_text = "Storage"
	# v5 (7.3): the farm overview.
	_overview_btn = WoodBadge.new("clipboard", BADGE)
	_overview_btn.name = "OverviewBadge"
	_overview_btn.tooltip_text = "Farm overview"
	# Play-test 5: every building's upgrades, from one menu.
	_upgrades_btn = WoodBadge.new("hammer", BADGE)
	_upgrades_btn.name = "UpgradesBadge"
	_upgrades_btn.tooltip_text = "Upgrades"
	for b: WoodBadge in [_upgrades_btn, _orders_btn, _storage_btn, _overview_btn, _journal_btn]:
		_toolbar.add_child(b)
	_area.add_child(_toolbar)

	# Next-goal arrow.
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.visible = false
	_arrow.draw.connect(_draw_arrow)
	_root.add_child(_arrow)

	# ---- top centre: banners. The toast ("Golden Acres unlocked!") is a
	# paper ticket; other systems add their own banners with banner_box().
	_banner_box = VBoxContainer.new()
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_box.add_theme_constant_override("separation", 6)
	_banner_box.minimum_size_changed.connect(_queue_banners)
	_area.add_child(_banner_box)
	_banner = UiKit.panel("TagPanel")
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_banner.visible = false
	_banner_label = UiKit.header("", TOAST_TEXT)
	_banner_label.add_theme_color_override("font_color", UiKit.LEAF_DARK)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.add_child(_banner_label)
	_banner_box.add_child(_banner)

	# "+$" tickets on a phone held upright: beside the goal note, where the
	# top row has no room left (see show_ticket).
	_ticket_box = VBoxContainer.new()
	_ticket_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticket_box.add_theme_constant_override("separation", 4)
	_ticket_box.minimum_size_changed.connect(_queue_banners)
	_area.add_child(_ticket_box)

	# (Play-test 13: the tip card at the bottom-left is gone: the guide's card
	# at the top is the only box of instructions.)
	# Play-test 5: the guide ("go here, do this").
	_coach = Coach.new()
	_coach.name = "Coach"
	_coach.process_mode = Node.PROCESS_MODE_PAUSABLE
	_area.add_child(_coach)

	# Info card (tap an object) and the paper-card panels.
	_card = InfoCard.new()
	_root.add_child(_card)
	_upgrade_panel = UPGRADE_PANEL.instantiate()
	_root.add_child(_upgrade_panel)
	_orders = ORDERS_PANEL.instantiate()
	_root.add_child(_orders)
	_overview = OverviewPanel.new()
	_overview.name = "OverviewPanel"
	_root.add_child(_overview)
	_overview.go_pressed.connect(_go_to)
	_journal = JournalPanel.new()
	_journal.name = "JournalPanel"
	_root.add_child(_journal)
	_journal.go_pressed.connect(_go_to)
	_need_arrows = NeedArrows.new()
	_need_arrows.name = "NeedArrows"
	_root.add_child(_need_arrows)
	_root.move_child(_need_arrows, 0)
	_welcome = WELCOME_BACK.instantiate()
	_root.add_child(_welcome)
	_pause = PAUSE_MENU.instantiate()
	_root.add_child(_pause)
	_settings = SETTINGS.instantiate()
	_root.add_child(_settings)
	_orders_btn.pressed.connect(func() -> void: _orders.open())
	_overview_btn.pressed.connect(func() -> void: _overview.open())
	_journal_btn.pressed.connect(func() -> void: _journal.open())
	EventBus.achievement_earned.connect(func(id: StringName, reward: String) -> void:
		var a: AchievementData = Achievements.by_id.get(id)
		if a != null:
			show_banner("Achievement: %s  (%s)" % [a.display_name, reward]))
	_storage_btn.pressed.connect(open_storage)
	_upgrades_btn.pressed.connect(open_upgrades_menu)
	_menu_btn.pressed.connect(open_pause)
	_pause.closed.connect(_on_pause_closed)
	_pause.connect("settings_requested", _open_sub.bind("settings"))
	_pause.connect("outfit_requested", _open_sub.bind("outfit"))
	_pause.connect("home_requested", _save_and_go_home)
	_settings.closed.connect(_close_sub)
	# Play-test 13: Back returns to the pause menu; the close button goes
	# straight back to the farm.
	_settings.call("set_outer_back", func() -> void: pass)
	_settings.dismissed.connect(func() -> void: _sub_dismissed = true)

	if Config.debug_overlay_enabled:
		_debug = DebugOverlay.new()
		_debug.theme = UiKit.theme()
		_root.add_child(_debug)

	EventBus.money_changed.connect(_on_money_changed)
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_dots())
	EventBus.banner.connect(show_banner)
	EventBus.hearts_changed.connect(_on_hearts_changed)
	EventBus.happy_heart.connect(_on_happy_heart)
	EventBus.goal_changed.connect(_refresh_goal)
	EventBus.goal_done.connect(_on_goal_done)
	EventBus.order_changed.connect(func(_id: StringName) -> void: _refresh_dots())
	EventBus.show_info.connect(func(t: Node) -> void: _card.open(t as Tappable))
	ProfileManager.settings_changed.connect(_layout)
	Loc.language_changed.connect(func(_code: String) -> void: _layout.call_deferred())
	UiScale.layout_changed.connect(_on_resized)
	_area.resized.connect(_layout)
	_refresh_goal()
	_refresh_dots()
	_layout()
	_layout.call_deferred()
	if GameState.pending_offline_earnings > 0:
		_welcome.call("show_earnings", GameState.pending_offline_earnings, GameState.pending_offline_seconds)


func _tag(parent: Control, icon: Control) -> PanelContainer:
	var tag := UiKit.panel("TagPanel")
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)
	tag.add_child(h)
	parent.add_child(tag)
	return tag


# ---------------------------------------------------------------- layout
func _on_resized() -> void:
	_layout.call_deferred()


## Extra margins (left, top, right, bottom) for notches, in logical units.
func _safe_margins() -> Vector4:
	return UiKit.safe_margins(get_viewport())


func is_portrait() -> bool:
	var s := get_viewport().get_visible_rect().size
	return s.x < s.y


## Places every HUD element for the current window. Positions are relative
## to the safe area (`_area`), so nothing here adds notch margins itself.
func _layout() -> void:
	if _root == null or _area == null:
		return
	var view := get_viewport().get_visible_rect().size
	var area := _area.size
	if area.x <= 0.0 or area.y <= 0.0:
		return
	var safe := _safe_margins()
	var portrait := view.x < view.y

	# Plank, top-left, hanging from two ropes that reach the top of the screen.
	_plank.reset_size()
	var plank_size := _plank.get_combined_minimum_size()
	_plank.size = plank_size
	_plank.position = Vector2(EDGE, EDGE)
	for i in 2:
		var rope: TextureRect = _ropes[i]
		rope.size = Vector2(12, safe.y + EDGE + 10.0)
		rope.position = Vector2(EDGE + (22.0 if i == 0 else plank_size.x - 34.0), -safe.y)
	var plank_line := _plank.position.y + plank_size.y

	# Menu badge, top-right.
	_menu_btn.position = Vector2(area.x - EDGE - _menu_btn.size.x, EDGE)
	_fps.visible = bool(ProfileManager.get_setting("show_fps"))
	_fps.size = Vector2(120, 24)
	_fps.position = Vector2(area.x - EDGE - 120.0, _menu_btn.position.y + _menu_btn.size.y + 2.0)

	# Journal note: directly under the plank, left-aligned, one line.
	var chrome := _note.get_theme_stylebox("panel").get_minimum_size().x + (40.0 if _note_icon.visible else 0.0)
	# v5 (10.2): measured in the language on screen; a long goal gets smaller letters first.
	var note_shown := _note_label.atr(_note_label.text)
	var text_w := UiKit.font_regular().get_string_size(note_shown, HORIZONTAL_ALIGNMENT_LEFT, -1, NOTE_TEXT).x + 4.0
	var note_max := minf(view.x * NOTE_SHARE, area.x - EDGE * 2.0)
	# Play-test 17: what the goal pays, where there is room for it beside the
	# goal's words at their full size (a narrow phone: the Journal says it).
	var pay_w := UiKit.font().get_string_size(_note_reward.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 12.0
	_note_reward.visible = _note_pays and text_w + pay_w <= note_max - chrome
	if _note_reward.visible:
		chrome += pay_w
	var note_font := NOTE_TEXT
	if text_w > note_max - chrome and note_max - chrome > 24.0:
		note_font = maxi(int(floor(NOTE_TEXT * (note_max - chrome) / text_w)), int(NOTE_TEXT * 0.65))
		text_w = UiKit.font_regular().get_string_size(note_shown, HORIZONTAL_ALIGNMENT_LEFT, -1, note_font).x + 4.0
	_note_label.add_theme_font_size_override("font_size", note_font)
	_note_label.custom_minimum_size.x = maxf(minf(text_w, note_max - chrome), 24.0)
	_note.reset_size()
	var note_size := _note.get_combined_minimum_size()
	_note.size = note_size
	_note.position = Vector2(EDGE, plank_line + 8.0)
	_note_tack.size = Vector2(22, 22)
	_note_tack.position = _note.position + Vector2(10.0, -8.0)
	_note_badge.position = _note.position

	# Toolbar: bottom-right; a column in portrait, a row in landscape.
	_toolbar.vertical = portrait
	_toolbar.reset_size()
	var bar := _toolbar.get_combined_minimum_size()
	_toolbar.size = bar
	_toolbar.position = Vector2(area.x - bar.x - EDGE, area.y - bar.y - EDGE)

	_place_banners()
	var origin := _area.global_position
	_joystick.set("safe", safe)
	_joystick.set("toolbar", Rect2(_toolbar.position + origin, bar))
	# Review of December 2026: the info card stands in the middle of the screen
	# like every other panel, and the toolbar steps aside while the card is
	# over it (see _process). It used to keep clear of the toolbar: on a phone
	# that left it the top half of the screen, off centre and scrolling.
	_joystick.queue_redraw()
	if _debug != null:
		_debug.position = origin + Vector2(EDGE, _note.position.y + NOTE_BADGE + 8.0)


## Rectangles of the fixed HUD elements, in screen units (layout tests).
func layout_rects() -> Dictionary:
	var note: Control = _note if _note_open else _note_badge
	var rects := {"plank": _plank.get_global_rect(), "menu": _menu_btn.get_global_rect(), "journal": note.get_global_rect(),
		"toolbar": _toolbar.get_global_rect()}
	if _ticket_box.get_child_count() > 0:
		rects["tickets"] = _ticket_box.get_global_rect()
	return rects


## True if a screen position is on a HUD element. The joystick ignores
## touches that start there, and so do taps on the world.
func covers(pos: Vector2) -> bool:
	for c: Control in [_plank, _menu_btn, _note, _note_badge, _toolbar, _coach]:
		if c == _coach and guide_yields():
			continue
		if c != null and c.visible and c.get_global_rect().has_point(pos):
			return true
	return _card.covers(pos)


# ---------------------------------------------------------------- banners
## Container for top-centre banners (toasts, countdowns). Add a Control to
## it and it is stacked under the safe-area inset, centred, and kept clear of
## the plank, the Menu badge and the journal note. Give the child
## `size_flags_horizontal = Control.SIZE_SHRINK_CENTER`, keep it narrower
## than banner_max_width(), and leave mouse_filter on IGNORE unless it is a
## button.
func banner_box() -> VBoxContainer:
	return _banner_box


func banner_max_width() -> float:
	# Between the plank and the Menu badge when there is room (tablets,
	# desktop, phones on their side); otherwise the full width, lower down.
	var gap := _menu_btn.position.x - (_plank.position.x + _plank.size.x) - 28.0
	if gap >= 240.0:
		return gap
	return maxf(_area.size.x - EDGE * 2.0, 100.0)


func _toast_text_size() -> int:
	return 18 if UiScale.is_phone() else TOAST_TEXT


func _queue_banners() -> void:
	if _banners_queued or not is_inside_tree():
		return
	_banners_queued = true
	(func() -> void:
		_banners_queued = false
		_place_banners()).call_deferred()


## Top centre, as high as possible without touching another HUD element.
func _place_banners() -> void:
	var area := _area.size
	# Tickets beside the note (phone, upright): right-aligned on the note's row.
	_ticket_box.reset_size()
	var tickets := _ticket_box.get_combined_minimum_size()
	_ticket_box.size = tickets
	_ticket_box.position = Vector2(area.x - EDGE - tickets.x, _note.position.y + 6.0)
	_banner_box.reset_size()
	var box := _banner_box.get_combined_minimum_size()
	_banner_box.size = box
	var x := (area.x - box.x) * 0.5
	var y := EDGE
	# Centred on the screen; if a long plank is in the way, centred in the
	# free part of the top row instead.
	var row_from := _plank.position.x + _plank.size.x + 14.0
	var row_to := _menu_btn.position.x - 14.0
	if box.x <= row_to - row_from:
		x = clampf(x, row_from, row_to - box.x)
	var obstacles: Array = [_plank, _menu_btn]
	if _ticket_box.get_child_count() > 0:
		obstacles.append(_ticket_box)
	if _fps.visible:
		obstacles.append(_fps)
	if _note.visible:
		obstacles.append(_note)
	if _note_badge.visible:
		obstacles.append(_note_badge)
	# Play-test 11: the guide's card is taller than the note was. A toast goes
	# beside it if there is room, or else over it while the card fades out.
	_guide_hit = false
	if _coach != null and _coach.visible:
		var card := Rect2(_coach.position, _coach.size)
		if Rect2(x, y, box.x, maxf(box.y, 44.0)).grow(6.0).intersects(card):
			if card.end.x + 14.0 + box.x <= row_to:
				x = card.end.x + 14.0
			else:
				_guide_hit = true
		if not _guide_hit:
			obstacles.append(_coach)
	for attempt in obstacles.size() + 1:
		var moved := false
		var r := Rect2(x, y, box.x, maxf(box.y, 44.0)).grow(6.0)
		for o: Control in obstacles:
			var other := Rect2(o.position, o.size)
			if r.intersects(other):
				y = other.end.y + 8.0
				moved = true
				break
		if not moved:
			break
	_banner_box.position = Vector2(x, y)


## True when the top row has no room for banners (a phone held upright):
## toasts then go under the goal note and tickets beside it.
func _top_row_full() -> bool:
	return banner_max_width() >= _area.size.x - EDGE * 2.0 - 0.5 and UiScale.is_phone()


## A short "+$12" paper ticket at the top centre (v4: tickets are shown
## there instead of over the farm). On a phone held upright it goes beside the
## goal note, one at a time, so that a toast under the note stays small.
func show_ticket(text: String) -> void:
	var beside := _top_row_full()
	var home: VBoxContainer = _ticket_box if beside else _banner_box
	var live := 0
	for c in _banner_box.get_children() + _ticket_box.get_children():
		if c.is_in_group("hud_ticket"):
			live += 1
	if live >= (1 if beside else MAX_TICKETS):
		return
	var ticket := UiKit.panel("TagPanel")
	ticket.add_to_group("hud_ticket")
	ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticket.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ticket.add_child(UiKit.label(text, 22, "NumberLabel"))
	home.add_child(ticket)
	var tw := ticket.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(0.7)
	tw.tween_property(ticket, "modulate:a", 0.0, 0.3)
	tw.tween_callback(ticket.queue_free)


func show_banner(text: String) -> void:
	_banner_label.text = text
	var px := _toast_text_size()
	_banner_label.add_theme_font_size_override("font_size", px)
	var text_w := UiKit.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 6.0
	var chrome := _banner.get_theme_stylebox("panel").get_minimum_size().x + 2.0
	_banner_label.custom_minimum_size.x = minf(text_w, minf(banner_max_width(), 520.0) - chrome)
	_banner.visible = true
	_banner.modulate.a = 0.0
	_queue_banners()
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_ignore_time_scale(true)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.2)
	_banner_tween.tween_interval(1.5)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.3)
	_banner_tween.tween_callback(func() -> void: _banner.visible = false)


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
	_money_tween.tween_callback(_layout)
	if gain and (_pulse_tween == null or not _pulse_tween.is_running()):
		_money_tag.pivot_offset = _money_tag.size * 0.5
		_pulse_tween = create_tween()
		_pulse_tween.set_ignore_time_scale(true)
		_pulse_tween.tween_property(_money_tag, "scale", Vector2(1.12, 1.12), 0.08)
		_pulse_tween.tween_property(_money_tag, "scale", Vector2.ONE, 0.14)
	_refresh_dots()


## Red berry dots: a vehicle is waiting, the farm needs a hand. (Upgrades
## show their own sign over the building that sells them.)
func _refresh_dots() -> void:
	_orders_btn.set_dot(OrdersPanel.any_waiting(get_tree()))
	# Play-test 17: the Journal's dot: a pad or a restoration stage can be
	# paid in full; and the farm's level on its badge.
	_journal_btn.set_dot(GameState.world() != null and FarmOptions.any_ready(get_tree()))
	_level_chip.text = str(FarmLevel.level()) if GameState.world() != null else "1"
	_level_chip.reset_size()
	_level_chip.position = Vector2(0.0, _journal_btn.size.y - _level_chip.size.y)       # (bottom-left, inside the badge: the dot is top-right)
	_update_note_bar()
	var director := FarmDirector.instance()
	_overview_btn.set_dot(director != null and not director.visible_needs().is_empty())
	var to_buy := false
	for s: UpgradeStation in get_tree().get_nodes_in_group(UpgradeStation.GROUP):
		to_buy = to_buy or s.ready_to_buy
	_upgrades_btn.set_dot(to_buy)


func _on_hearts_changed(amount: int) -> void:
	_hearts_label.text = str(amount)
	_layout.call_deferred()


func happy_bar() -> HappyBar:
	return _happy_bar


## Play-test 3: the happiness bar is full. A heart pops out of it, hops into
## the hearts counter and the tag gives a little pulse.
func _on_happy_heart() -> void:
	AudioManager.play("happy", 1.3, -4.0)
	if not _happy_bar.is_visible_in_tree():
		return
	var heart := UiKit.icon_rect(UiKit.item_icon(&"heart"), 30.0)
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart.size = Vector2(30, 30)
	heart.pivot_offset = Vector2(15, 15)
	_root.add_child(heart)
	heart.global_position = _happy_bar.get_global_rect().get_center() - Vector2(15, 15)
	heart.scale = Vector2(0.3, 0.3)
	var target := _hearts_icon.get_global_rect().get_center() - Vector2(15, 15)
	var tw := heart.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(heart, "scale", Vector2(1.5, 1.5), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(heart, "global_position", heart.global_position + Vector2(0, 26), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(heart, "global_position", target, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(heart, "scale", Vector2.ONE, 0.3)
	tw.tween_callback(func() -> void:
		heart.queue_free()
		_hearts_tag.pivot_offset = _hearts_tag.size * 0.5
		var pulse := _hearts_tag.create_tween()
		pulse.set_ignore_time_scale(true)
		pulse.tween_property(_hearts_tag, "scale", Vector2(1.18, 1.18), 0.09)
		pulse.tween_property(_hearts_tag, "scale", Vector2.ONE, 0.16))


# ---------------------------------------------------------------- journal
func _refresh_goal() -> void:
	var g := GoalTracker.current()
	if g == null:
		_note.visible = false
		_note_tack.visible = false
		_note_badge.visible = false
		_queue_banners()
		return
	var text := GoalTracker.text(g)
	# v4: the note says so when the goal can be paid for right now.
	if GoalTracker.is_ready(g):
		text = tr("Ready! ") + tr(text)
	_update_note_bar()
	if text != _note_label.text:
		_note_label.text = text
		_note_icon.texture = GoalTracker.icon(g)
		_note_icon.visible = _note_icon.texture != null
		_note_reward.text = "+" + GameState.format_money(g.reward_money)
		_note_pays = g.reward_money > 0
		_set_note_open(true)      # a new goal unfolds the note
		_layout.call_deferred()


## How far the goal is, 0..1. A pad's: what is paid of its price plus what
## the purse holds towards the rest; anything else: its own count.
static func goal_fraction(g: GoalData) -> float:
	if g == null:
		return 0.0
	if g.kind == &"unlock":
		var u: UnlockData = GameState.unlocks.get(g.target)
		if u != null and u.money_cost > 0 and not GameState.is_unlocked(u.id):
			var left := GameState.remaining_cost(u)
			var price := maxi(1, GameState.money_price(u))
			return clampf(float(price - left + mini(GameState.money, left)) / price, 0.0, 1.0)
	var pr := GoalTracker.progress(g)
	return clampf(float(pr[0]) / maxf(float(pr[1]), 1.0), 0.0, 1.0)


func _update_note_bar() -> void:
	var f := goal_fraction(GoalTracker.current())
	if not is_equal_approx(f, _note_frac):
		_note_frac = f
		_note.queue_redraw()


func note_fraction() -> float:
	return _note_frac


func _draw_note_bar() -> void:
	var w := _note.size.x - 16.0
	if w <= 4.0:
		return
	var y := _note.size.y - 7.0
	_note.draw_rect(Rect2(8.0, y, w, 3.0), Color(0.36, 0.27, 0.17, 0.22))
	if _note_frac > 0.0:
		_note.draw_rect(Rect2(8.0, y, w * _note_frac, 3.0), Color("5aa843"))


## Play-test 17: a goal's pay flies, coin by coin, from its note to the purse.
func _on_goal_done(reward: int) -> void:
	if reward <= 0 or not is_inside_tree() or _money_tag == null:
		return
	var from := (_note if _note.visible else _note_badge).get_global_rect().get_center()
	var to := _money_tag.get_global_rect().get_center()
	for i in 5:
		var coin := UiKit.icon_rect(UiKit.item_icon(&"cash"), 26.0)
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.size = Vector2(26, 26)
		_root.add_child(coin)
		coin.global_position = from - Vector2(13, 13)
		coin.modulate.a = 0.0
		var side := Vector2(randf_range(-36.0, 36.0), randf_range(14.0, 40.0))
		var tw := coin.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_interval(0.06 * i)
		tw.tween_property(coin, "modulate:a", 1.0, 0.05)
		tw.tween_property(coin, "global_position", from - Vector2(13, 13) + side, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(coin, "global_position", to - Vector2(13, 13), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(coin.queue_free)


func _set_note_open(open: bool) -> void:
	_note_open = open
	_note_idle = 0.0
	_sync_note()
	_queue_banners()


## Play-test 11: the guide's card takes the note's place while it is up (one
## box at a time: the card says the goal too).
func _sync_note() -> void:
	var has_goal := GoalTracker.current() != null
	var guide_up := _coach != null and _coach.visible
	var want := [_note_open and has_goal and not guide_up, _note_open and has_goal and not guide_up, not _note_open and has_goal and not guide_up]
	if [_note.visible, _note_tack.visible, _note_badge.visible] == want:
		return
	_note.visible = want[0]
	_note_tack.visible = want[1]
	_note_badge.visible = want[2]
	_queue_banners()


## Where the guide's card goes: the note's place, under the plank, at most
## NOTE_SHARE of the screen wide (or the width between the edge and the menu).
func guide_slot() -> Rect2:
	var view := get_viewport().get_visible_rect().size
	var area := _area.size
	var w := minf(maxf(view.x * NOTE_SHARE, 300.0), _menu_btn.position.x - 14.0 - EDGE)
	if _ticket_box.get_child_count() > 0 and _ticket_box.visible:
		w = minf(w, maxf(260.0, _ticket_box.position.x - 12.0 - EDGE))
	return Rect2(_note.position, Vector2(minf(w, area.x - EDGE * 2.0), 0.0))


## True while a toast shows over the guide's card (the card fades out).
func guide_yields() -> bool:
	return _guide_hit and _banner != null and _banner.visible


func journal_open() -> bool:
	return _note_open


## The goal note opens into the guide's card (play-test 13: what the "?" badge
## did), pans the camera to the goal and shows the arrow until the player gets there.
func _on_goal_tapped() -> void:
	var g := GoalTracker.current()
	if g == null:
		return
	_note_idle = 0.0
	_coach.ask()
	var pos: Variant = GoalTracker.target_position(g)
	if pos == null:
		return
	_arrow_target = pos
	EventBus.camera_focus.emit(pos, false)


# ---------------------------------------------------------------- toolbar
## The hórreos from anywhere: what each one holds. Taking items out still
## needs a walk to a hórreo's pull pad.
func open_storage() -> void:
	if Horreo.built(get_tree()).is_empty():
		AudioManager.play("unhappy", 1.0, -8.0)
		show_banner("Build a hórreo first")
		return
	if _storage_tap == null:
		_storage_tap = Tappable.new()
		_storage_tap.name = "HorreoOverview"
		_storage_tap.provider = Horreo.overview_info
		_storage_tap.collision_layer = 0
		_storage_tap.monitoring = false
		add_child(_storage_tap)
	_card.open(_storage_tap, true)


# ---------------------------------------------------------------- upgrade stations (play-test 3)
## The upgrade panel of one building: its own upgrades only (and at the
## Workers Hut, hiring and training).
func open_station(station: Node) -> void:
	if _upgrade_panel.is_open() or _pause.is_open() or _sub_screen:
		return
	_card.close()
	_upgrade_panel.call("open_station", station)


## Play-test 5: the Upgrades menu, a list of every building that sells upgrades.
func open_upgrades_menu() -> void:
	if _upgrade_panel.is_open() or _pause.is_open() or _sub_screen:
		return
	_card.close()
	_upgrade_panel.call("open_menu")


func upgrades_badge() -> WoodBadge:
	return _upgrades_btn


func upgrade_panel() -> FitPanel:
	return _upgrade_panel


# ---------------------------------------------------------------- pause menu
func open_pause() -> void:
	_card.close()
	SceneRouter.set_pause("menu", true)
	_pause.open()


func _on_pause_closed() -> void:
	if not _sub_screen:
		SceneRouter.set_pause("menu", false)


## Settings or the farmer editor, reached from the pause menu.
func _open_sub(which: String) -> void:
	_sub_screen = true
	_pause.close()
	if which == "settings":
		_settings.open()
		return
	if _editor_host == null:
		_editor_host = SafeAreaContainer.new()
		_editor_host.name = "EditorHost"
		_root.add_child(_editor_host)
	# Built each time, for the device and orientation of the moment.
	_editor = FarmerEditor.new()
	_editor.show_cancel = true
	_editor.done.connect(func(look: Dictionary) -> void:
		SaveManager.set_appearance(look)
		_close_sub())
	_editor.cancelled.connect(_close_sub)
	_editor_host.visible = true
	_editor_host.add_child(_editor)
	_editor.edit(SaveManager.appearance)


## v5 (8.4): the wardrobe at the Farmhouse porch.
func open_wardrobe() -> void:
	if _card != null:
		_card.close()
	_open_sub("editor")
	_wardrobe = true


func _close_sub() -> void:
	if not _sub_screen:
		return
	_sub_screen = false
	if _sub_dismissed:
		_sub_dismissed = false
		SceneRouter.set_pause("menu", false)
		return
	if _editor != null:
		_editor_host.visible = false
		_editor.queue_free()
		_editor = null
	if _wardrobe:
		_wardrobe = false
		return
	_pause.open()


func _save_and_go_home() -> void:
	# Hide the menu first so the slot thumbnail shows the farm, not the card.
	_pause.visible = false
	await RenderingServer.frame_post_draw
	SceneRouter.save_and_return_home()


# ---------------------------------------------------------------- overview (v5, 7.3)
func overview_panel() -> OverviewPanel:
	return _overview


func journal_panel() -> JournalPanel:
	return _journal


func journal_badge() -> WoodBadge:
	return _journal_btn


func overview_badge() -> WoodBadge:
	return _overview_btn


func need_arrows() -> NeedArrows:
	return _need_arrows


## "Go": the camera glances at the place and a dotted line leads there for 6 s.
func _go_to(world_pos: Vector3) -> void:
	_arrow_target = world_pos
	_asked_until = Time.get_ticks_msec() + int(GuideLine.SHOW_S * 1000.0)
	EventBus.camera_focus.emit(world_pos, false)
	var player := GameState.player()
	var main := GameState.world()
	if player != null and main != null:
		GuideLine.draw(main, player.global_position, world_pos, GuideLine.SHOW_S)


## True while a line the player asked for ("Go") is on the ground: the guide
## does not draw its own over it.
func asked_the_way() -> bool:
	return Time.get_ticks_msec() < _asked_until


# ---------------------------------------------------------------- the guide (play-test 5)
func coach() -> Coach:
	return _coach


## The arrow leads to `world_pos` until the farmer gets there.
func point_at(world_pos: Vector3) -> void:
	_arrow_target = world_pos


## Where the guide's line goes: the bottom of the screen between the left
## edge and the toolbar.
func coach_area() -> Rect2:
	var area := _area.size
	var right := _toolbar.position.x - 12.0 if not _toolbar.vertical else area.x - EDGE
	var bottom := area.y - EDGE
	if _toolbar.vertical:
		right = _toolbar.position.x - 12.0
	# Phones: the joystick's corner stays free.
	var left := EDGE
	return Rect2(left, 0.0, maxf(160.0, right - left), bottom)


# ---------------------------------------------------------------- goal arrow
func _draw_arrow() -> void:
	var pts := PackedVector2Array([Vector2(26, 0), Vector2(-14, -20), Vector2(-6, 0), Vector2(-14, 20)])
	_arrow.draw_colored_polygon(pts, UiKit.GOLD)
	pts.append(pts[0])
	_arrow.draw_polyline(pts, UiKit.INK, 5.0, true)


func _process(delta: float) -> void:
	_update_arrow()
	var real := delta / maxf(Engine.time_scale, 0.001)
	# The goal note folds into its "?" badge after a few idle seconds.
	if _note_open and not get_tree().paused:
		_note_idle += real
		if _note_idle >= JOURNAL_IDLE:
			_set_note_open(false)
	_sync_note()
	_slow += real
	if _slow >= 0.5:
		_slow = 0.0
		_refresh_dots()
		if _fps.visible:
			_fps.text = "%d FPS" % int(Engine.get_frames_per_second())
	# Moving the joystick closes the info card.
	if _card.is_open() and GameState.joystick_vector != Vector2.ZERO:
		_card.close()
	# Review of December 2026: the toolbar steps aside while the card is over it.
	var under := _card.is_open() and _card.paper().card.get_global_rect().grow(6.0).intersects(_toolbar.get_global_rect())
	if _toolbar.visible == under:
		_toolbar.visible = not under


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
	if quick and event.position.distance_to(_press_pos) < Config.TAP_MAX_MOVE and not covers(event.position):
		tap(event.position)


## Opens the card of whatever is under `screen_pos`; tapping empty ground closes it.
func tap(screen_pos: Vector2) -> Tappable:
	var hit := pick(screen_pos)
	# Play-test 11: a building that sells upgrades opens them at once (its
	# card is a button away in the panel: "Details").
	var station := UpgradeStation.of_building(hit.get_parent()) if hit != null else null
	if hit != null and hit.on_tap.is_valid():
		_card.close()
		hit.on_tap.call()
	elif station != null:
		AudioManager.play("click", 1.05)
		open_station(station)
	elif hit != null:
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
	# Play-test 7: a room whose roof is off lets the tap through to what stands
	# in it (the Loom, the range, a stall), and answers only if nothing does.
	var fallback: Tappable = null
	var skip: Array[RID] = []
	for i in 8:
		query.exclude = skip
		var hit := cam.get_world_3d().direct_space_state.intersect_ray(query)
		var tap := hit.get("collider") as Tappable if not hit.is_empty() else null
		if tap == null or not tap.passes_through():
			return tap if tap != null else fallback
		if fallback == null:
			fallback = tap
		skip.append(tap.get_rid())
	return fallback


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
