class_name UiChecks
extends Node
## Automated layout and music checks (v4, Sections 2.5 and 3; v5, Sections
## 10.3 to 10.5).
##
## Loads the HUD in game, every panel and every menu screen at 360x640,
## 390x844, 844x390, 768x1024 and 1920x1080 and fails if a Control is outside
## the safe area, overlaps another HUD Control, or is under the minimum sizes
## of v4 Section 2.2. Every panel is a FitPanel: its top and bottom edges and
## its close button must be inside the safe area without scrolling, within
## 92% x 88% of it (720 wide at most), and nothing may be a bottom sheet.
## Then checks how panels, lists and the joystick behave, the loading screen
## and the music rules.
##
## Part of the full suite (tests/test_runner.gd calls UiChecks.run), or alone:
##   godot --headless --path . res://tests/ui_checks.tscn -- --test

const MAIN := "res://worlds/green_valley/map.tscn"
const SIZES: Array[Vector2i] = [Vector2i(360, 640), Vector2i(390, 844), Vector2i(844, 390), Vector2i(768, 1024), Vector2i(1920, 1080)]
## Pretend notch and home indicator (logical units), so the safe area matters.
const SAFE_PORTRAIT := Vector4(0, 44, 0, 30)
const SAFE_LANDSCAPE := Vector4(44, 0, 44, 21)
const MENUS := {
	"home": "res://menus/home.tscn", "save slots": "res://menus/save_slots.tscn",
	"farmer editor": "res://menus/farmer_editor.tscn", "name farm": "res://menus/name_farm.tscn",
}

var _runner: Node
var _passed: int = 0
var _failed: int = 0
var _main: Node3D
var _hud: Node
var _holder: Control


## The one call made by the full suite.
static func run(runner: Node) -> void:
	var checks := UiChecks.new()
	checks._runner = runner
	runner.add_child(checks)
	await checks.run_all()
	checks.queue_free()


func _ready() -> void:
	if _runner != null:
		return
	# Run alone (tests/ui_checks.tscn).
	Config.unlock_camera_pan = false
	Config.dozing_enabled = false
	_wipe()
	await get_tree().process_frame
	await run_all()
	_wipe()
	print("\n==== %d passed, %d failed ====" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func check(cond: bool, what: String) -> void:
	if _runner != null:
		_runner.call("check", cond, what)
	elif cond:
		_passed += 1
		print("  PASS  ", what)
	else:
		_failed += 1
		print("  FAIL  ", what)


func _wipe() -> void:
	for n in range(1, Config.SLOT_COUNT + 1):
		SaveManager.delete_slot(n)
	if FileAccess.file_exists(ProfileManager.path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileManager.path()))
	SaveManager.close_slot()
	ProfileManager.reset()


func run_all() -> void:
	var root := get_tree().root
	var old_size := root.size
	FitPanel.animate = false
	if "--phones" in OS.get_cmdline_user_args():
		# Only the phone check below (ui_checks.tscn -- --test --phones).
		await _phones_every_language()
		FitPanel.animate = true
		Config.fake_safe_margins = null
		root.size = old_size
		_wipe()
		return
	await _audio()
	_wipe()
	for size in SIZES:
		await _resize(size)
		_scale(size)
		await _in_game(size)
		await _menus(size)
		await _loading_layout(size)
	await _phones_every_language()
	await _behaviour()
	await _fit_panel_rules()
	await _loading()
	await _free_main()
	Config.fake_safe_margins = null
	Config.fake_keyboard_height = -1.0
	Input.emulate_touch_from_mouse = false
	FitPanel.animate = true
	root.size = old_size
	_wipe()
	SceneRouter.draft = {}
	await _frames(3)


# ---------------------------------------------------------------- helpers
func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Real seconds, also while the game is paused.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _resize(size: Vector2i) -> void:
	get_tree().root.size = size
	Config.fake_safe_margins = SAFE_PORTRAIT if size.x < size.y else SAFE_LANDSCAPE
	await _frames(3)


func _view() -> Vector2:
	return get_viewport().get_visible_rect().size


func _safe_rect() -> Rect2:
	var m := UiKit.safe_margins(get_viewport())
	var v := _view()
	return Rect2(m.x, m.y, v.x - m.x - m.z, v.y - m.y - m.w)


## Height of the pretend on-screen keyboard: about 40% of a portrait screen,
## half of a landscape one.
func _keyboard(size: Vector2i) -> float:
	return roundf(_view().y * (0.4 if size.x < size.y else 0.5))


func _name(size: Vector2i) -> String:
	return "%dx%d" % [size.x, size.y]


func _mouse(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev, true)


func _mouse_move(pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = rel
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(ev, true)


func _touch(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressed
	ev.position = pos
	get_viewport().push_input(ev, true)


func _touch_drag(pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = pos
	ev.relative = rel
	ev.velocity = rel * 60.0
	ev.screen_relative = rel
	ev.screen_velocity = rel * 60.0
	get_viewport().push_input(ev, true)


func _report(problems: Array, what: String) -> void:
	for i in mini(problems.size(), 400):
		print("      ", problems[i])
	check(problems.is_empty(), what)


func _free_main() -> void:
	if _main != null:
		get_tree().paused = false
		SceneRouter.set_pause("menu", false)
		_main.queue_free()
		_main = null
		_hud = null
		await _frames(2)


func _load_main() -> void:
	await _free_main()
	Engine.time_scale = 1.0
	SaveManager.current_slot = 1
	GameState.reset_state()
	_main = (load(MAIN) as PackedScene).instantiate()
	add_child(_main)
	for i in 6:
		await get_tree().physics_frame
	_hud = _main.get_node("HUD")
	await _frames(3)


# ---------------------------------------------------------------- audit
## Everything a finger can press.
static func _tappable(c: Control) -> bool:
	return (c is BaseButton or c is Slider or c is LineEdit) and c.mouse_filter != Control.MOUSE_FILTER_IGNORE


## Minimum sizes and safe area for every visible Control under `root`.
func _audit(root: Node, safe_rect: Rect2) -> Array:
	var problems: Array = []
	var taps: Array = []
	_walk(root, false, false, safe_rect, problems, taps, Rect2(Vector2.ZERO, _view()))
	# Neighbouring tappables keep a gap of 12 (the parts a list has scrolled
	# out of sight do not count).
	for i in taps.size():
		for j in range(i + 1, taps.size()):
			var a: Control = taps[i][0]
			var b: Control = taps[j][0]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			var ra: Rect2 = taps[i][1]
			var rb: Rect2 = taps[j][1]
			if ra.grow(UiScale.MIN_GAP - 0.5).intersects(rb):
				problems.append("gap under 12: %s / %s  %s %s" % [a.get_path(), b.name, ra, rb])
	return problems


func _walk(n: Node, scrolled: bool, in_button: bool, safe_rect: Rect2, problems: Array, taps: Array, clip: Rect2) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Control:
		var c := n as Control
		var r := c.get_global_rect()
		var tappable := _tappable(c)
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is Button:
			text = (c as Button).text
		if tappable:
			var seen := r.intersection(clip)
			if seen.size.x > 1.0 and seen.size.y > 1.0:
				taps.append([c, seen])
			if r.size.x < UiScale.MIN_TAP - 0.5 or r.size.y < UiScale.MIN_TAP - 0.5:
				problems.append("tappable under 56x56: %s %s" % [c.get_path(), r.size])
		if text != "" and c.get_theme_font_size("font_size") < UiScale.MIN_BODY_TEXT:
			problems.append("text under 16: %s (%d) '%s'" % [c.get_path(), c.get_theme_font_size("font_size"), text.left(24)])
		# ("Dot" is the red berry marker of a badge, not an icon.)
		if in_button and c is TextureRect and c.name != "Dot" and (c as TextureRect).texture != null and minf(r.size.x, r.size.y) < UiScale.MIN_BUTTON_ICON - 0.5:
			problems.append("button icon under 32x32: %s %s" % [c.get_path(), r.size])
		if not scrolled and (tappable or text != "" or c is ScrollContainer) and r.size.x > 0.0 and r.size.y > 0.0 \
				and not safe_rect.grow(0.5).encloses(r):
			problems.append("outside the safe area: %s %s (safe %s)" % [c.get_path(), r, safe_rect])
		if c is ScrollContainer or c.clip_contents:
			clip = clip.intersection(r)
		if c is ScrollContainer:
			scrolled = true
		if c is BaseButton:
			in_button = true
	for ch in n.get_children():
		_walk(ch, scrolled, in_button, safe_rect, problems, taps, clip)


## The one rule of v5, Section 10.5, for an open panel: as large as its
## content needs, at most 92% of the safe-area width (720 units at most) and
## 88% of its height, in the centre of the safe area, its top and bottom
## edges and its close button inside the safe area without scrolling; title
## bar fixed at the top, footer fixed at the bottom.
func _card_problems(card: FitPanel) -> Array:
	var problems: Array = []
	var safe := _safe_rect()
	if card == null or not card.is_open():
		problems.append("not open")
		return problems
	var r := card.card.get_global_rect()
	var max_w := minf(safe.size.x * FitPanel.WIDTH_SHARE, FitPanel.MAX_WIDTH)
	var max_h := safe.size.y * FitPanel.height_share(safe.size.y)
	if r.size.x > max_w + 0.5:
		problems.append("panel width %.1f is over %.1f (92%% of the safe area, 720 at most)" % [r.size.x, max_w])
		_widest(card.card, max_w - 50.0, problems)
	if r.size.y > max_h + 0.5:
		problems.append("panel height %.1f is over %.1f (88%% of the safe area, 95%% on a short screen)" % [r.size.y, max_h])
	if r.position.y < safe.position.y - 0.5:
		problems.append("the top edge is outside the safe area: %s (safe %s)" % [r, safe])
	if r.end.y > safe.end.y + 0.5:
		problems.append("the bottom edge is outside the safe area: %s (safe %s)" % [r, safe])
	if r.position.x < safe.position.x - 0.5 or r.end.x > safe.end.x + 0.5:
		problems.append("the panel is partly off screen sideways: %s (safe %s)" % [r, safe])
	# (review of December 2026: the info card too: the toolbar steps aside for it)
	var centre := safe.get_center()
	if UiKit.keyboard_height(get_viewport()) <= 0.0 and (absf(r.get_center().x - centre.x) > 1.5 or absf(r.get_center().y - centre.y) > 1.5):
		problems.append("the panel is not in the centre of the safe area: %s (centre %s)" % [r, centre])
	var title := card.get("_tab_label") as Label
	if title != null and title.is_visible_in_tree() and title.get_theme_font_size("font_size") < UiScale.MIN_PANEL_TITLE:
		problems.append("panel title under 24")
	var bar := card.get("_header") as Control
	if not r.grow(0.5).encloses(bar.get_global_rect()) or bar.get_global_rect().position.y > r.position.y + 48.0:
		problems.append("the title bar is not fixed at the top of the panel: %s in %s" % [bar.get_global_rect(), r])
	var close := card.close_button()
	if close != null and close.is_visible_in_tree():
		var cr := close.get_global_rect()
		if cr.size.x < 55.5 or cr.size.y < 55.5:
			problems.append("close button under 56x56: %s" % cr.size)
		if not safe.grow(0.5).encloses(cr):
			problems.append("close button outside the safe area: %s" % cr)
		if cr.end.x < r.end.x - 48.0 or cr.position.y > r.position.y + 48.0 or cr.end.x > r.end.x + 0.5:
			problems.append("close button is not at the top-right of the panel: %s in %s" % [cr, r])
	elif card.show_close:
		problems.append("no close button")
	if card.footer.is_visible_in_tree():
		var fr := card.footer.get_global_rect()
		if not r.grow(0.5).encloses(fr) or fr.end.y < r.end.y - 48.0:
			problems.append("the footer is not fixed at the bottom of the panel: %s in %s" % [fr, r])
	if card.body() != null:
		var br := card.body().get_global_rect()
		if not r.grow(0.5).encloses(br):
			problems.append("the body reaches outside the panel: %s in %s" % [br, r])
		if card.body().scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			problems.append("the body scrolls sideways")
	# No bottom sheet, whatever it is called.
	for n in card.find_children("*", "", true, false):
		if String(n.name).to_lower().contains("sheet") or (n.get_script() != null and String((n.get_script() as Script).resource_path).contains("sheet")):
			problems.append("a sheet is left in the panel: %s" % n.get_path())
	return problems


## Names what keeps a panel from being as narrow as it should be.
func _widest(n: Node, limit: float, problems: Array) -> void:
	for ch in n.get_children():
		if ch is Control and (ch as Control).visible and (ch as Control).get_combined_minimum_size().x > limit:
			problems.append("   too wide: %s min %s" % [ch.get_path(), (ch as Control).get_combined_minimum_size()])
			_widest(ch, limit, problems)


func _panel(card: FitPanel, what: String) -> void:
	await _frames(4)
	var problems := _card_problems(card)
	problems.append_array(_audit(card, _safe_rect()))
	_report(problems, what)


# ---------------------------------------------------------------- scale
func _scale(size: Vector2i) -> void:
	print("\n[v4 ui] %s" % _name(size))
	var view := _view()
	var phone := mini(size.x, size.y) < 600
	var units := UiScale.PHONE_UNITS if phone else UiScale.TABLET_UNITS
	check(UiScale.is_phone() == phone and UiScale.is_portrait() == (size.x < size.y)
		and is_equal_approx(get_tree().root.content_scale_factor, UiScale.factor),
		"%s: %s, %s" % [_name(size), "phone" if phone else "tablet/desktop", "portrait" if size.x < size.y else "landscape"])
	check(absf(minf(view.x, view.y) - units) < 0.75, "%s: the shortest side is %d units (it is %.1f)" % [_name(size), int(units), minf(view.x, view.y)])


# ---------------------------------------------------------------- HUD and panels in game
func _hud_problems(with_banner: bool) -> Array:
	var problems: Array = []
	var view := _view()
	var safe := _safe_rect()
	var rects: Dictionary = _hud.call("layout_rects")
	# Play-test 11: while the guide's card is up the note is hidden (the card
	# is in its place); a toast with no room beside the card shows over it as
	# the card fades out.
	if not (_hud.get("_note") as Control).visible and not (_hud.get("_note_badge") as Control).visible:
		rects.erase("journal")
	var coach: Control = _hud.call("coach")
	if coach.visible and not (with_banner and _hud.call("guide_yields")):
		rects["guide"] = coach.get_global_rect()
	if with_banner:
		rects["banner"] = (_hud.call("banner_box") as Control).get_global_rect()
	var fps := _hud.get("_fps") as Control
	if fps.visible:
		rects["fps"] = fps.get_global_rect()
	# The middle of the screen, where the farmer stands.
	var middle := Rect2(view * Vector2(0.35, 0.38), view * Vector2(0.3, 0.24))
	var names := rects.keys()
	for i in names.size():
		var r: Rect2 = rects[names[i]]
		if not safe.grow(0.5).encloses(r):
			problems.append("%s outside the safe area: %s (safe %s)" % [names[i], r, safe])
		# (the guide's card may reach a little way into the middle, like a toast,
		# so long as it ends above 45% of the height: the farmer stands at 50%)
		var guide_ok := String(names[i]) == "guide" and r.end.y <= view.y * 0.45
		if (r.intersects(middle) and not guide_ok) or (String(names[i]) == "banner" and r.end.y > view.y * 0.45):
			problems.append("%s reaches the middle of the screen: %s" % [names[i], r])
		for j in range(i + 1, names.size()):
			if r.intersects(rects[names[j]]):
				problems.append("%s overlaps %s: %s %s" % [names[i], names[j], r, rects[names[j]]])
	return problems


func _hud_checks(size: Vector2i) -> void:
	var tag := _name(size)
	var view := _view()
	var safe := _safe_rect()
	var rects: Dictionary = _hud.call("layout_rects")
	var plank: Rect2 = rects["plank"]
	var menu: Rect2 = rects["menu"]
	var note: Rect2 = rects["journal"]
	var bar: Rect2 = rects["toolbar"]
	_report(_hud_problems(false), "%s HUD: inside the safe area, no overlap, nothing in the middle" % tag)
	check(plank.position.x - safe.position.x < 20.0 and plank.position.y - safe.position.y < 20.0, "%s HUD: money and hearts plank top-left" % tag)
	check(safe.end.x - menu.end.x < 20.0 and menu.position.y - safe.position.y < 20.0 and menu.size.x >= 64.0 and menu.size.y >= 64.0,
		"%s HUD: Menu badge top-right, at least 64x64" % tag)
	check(_hud.call("journal_open") and note.position.y >= plank.end.y and note.position.y - plank.end.y < 16.0 and absf(note.position.x - plank.position.x) < 1.0
		and note.size.x <= view.x * 0.6 + 0.5 and note.size.y <= 60.0,
		"%s HUD: goal note directly under the plank, left-aligned, one line, at most 60%% wide (%.0f of %.0f)" % [tag, note.size.x, view.x])
	check(safe.end.x - bar.end.x < 20.0 and safe.end.y - bar.end.y < 20.0 and (bar.size.y > bar.size.x) == (size.x < size.y),
		"%s HUD: toolbar bottom-right, %s" % [tag, "a column (portrait)" if size.x < size.y else "a row (landscape)"])
	var badges: Array = []
	for b in (_hud.get("_toolbar") as Control).get_children():
		if b is Control and (b as Control).visible:
			badges.append((b as Control).get_global_rect())
	var badge_ok := badges.size() >= 3
	for i in badges.size():
		var r: Rect2 = badges[i]
		badge_ok = badge_ok and r.size.x >= 64.0 and r.size.y >= 64.0
		if i > 0:
			var prev: Rect2 = badges[i - 1]
			badge_ok = badge_ok and maxf(r.position.x - prev.end.x, r.position.y - prev.end.y) >= 12.0
	check(badge_ok, "%s HUD: toolbar badges at least 64x64 with a gap of 12" % tag)
	check((_hud.get("_money_label") as Label).get_theme_font_size("font_size") >= UiScale.MIN_HUD_NUMBER
		and (_hud.get("_hearts_label") as Label).get_theme_font_size("font_size") >= UiScale.MIN_HUD_NUMBER
		and (_hud.get("_note_label") as Label).get_theme_font_size("font_size") >= UiScale.MIN_BODY_TEXT, "%s HUD: numbers at least 22, goal text at least 16" % tag)
	_report(_audit(_hud.get("_area"), safe), "%s HUD: minimum sizes" % tag)

	# Toast and "+$" ticket: top centre, under the safe inset, never over the goal.
	_hud.call("show_banner", "Golden Acres unlocked! A new field is ready")
	_hud.call("show_ticket", "+$12")
	await _frames(4)
	var banner: Rect2 = (_hud.call("banner_box") as Control).get_global_rect()
	var problems := _hud_problems(true)
	if absf(banner.get_center().x - safe.get_center().x) > safe.size.x / 6.0:
		problems.append("banner is not at the top centre: %s" % banner)
	_report(problems, "%s HUD: toast and +$ ticket at the top centre, clear of the goal note" % tag)

	# The note folds into a 56x56 notebook badge; a tap unfolds it again.
	_hud.call("_set_note_open", false)
	await _frames(4)
	var folded: Rect2 = (_hud.call("layout_rects") as Dictionary)["journal"]
	problems = _hud_problems(true)
	if folded.size.x < 55.5 or folded.size.y < 55.5 or folded.size.x > 64.0:
		problems.append("folded note is not a 56x56 badge: %s" % folded)
	_report(problems, "%s HUD: folded goal note is a 56x56 badge under the plank" % tag)
	(_hud.get("_note_badge") as BaseButton).emit_signal("pressed")
	await _frames(2)
	check(_hud.call("journal_open"), "%s HUD: a tap on the notebook badge unfolds the note" % tag)
	await _wait(1.3)


func _first_tappable() -> Tappable:
	for t in _main.find_children("Tappable", "", true, false):
		if t is Tappable and (t as Tappable).is_visible_in_tree():
			return t
	return null


func _in_game(size: Vector2i) -> void:
	var tag := _name(size)
	await _load_main()
	GameState.add_money(123456)
	await _wait(0.5)
	await _hud_checks(size)

	var upgrades: FitPanel = _hud.get("_upgrade_panel")
	upgrades.open()
	await _panel(upgrades, "%s panel: upgrades" % tag)
	var rows_ok := true
	var rows := 0
	for row in upgrades.find_children("Packet*", "", true, false):
		var buy := (row as Node).find_child("Buy", true, false) as Control
		var rr := (row as Control).get_global_rect()
		rows += 1
		if buy == null or rr.size.y < 72.0 or buy.size.x < 96.0 or buy.size.y < 56.0 or buy.get_global_rect().get_center().x < rr.get_center().x:
			rows_ok = false
			print("      row ", (row as Node).name, " ", rr.size, " buy ", buy.size if buy != null else Vector2.ZERO)
	check(rows > 0 and rows_ok, "%s upgrades: rows at least 72 tall, Buy button on the right at least 96x56 (%d rows)" % [tag, rows])
	var strip := upgrades.find_child("TabStrip", true, false) as ScrollContainer
	var tabs_ok := strip != null and strip.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
	if strip != null:
		for tab in strip.find_children("*", "Button", true, false):
			tabs_ok = tabs_ok and (tab as Control).size.y >= 56.0
	check(tabs_ok, "%s upgrades: tabs are a horizontally scrolling strip of 56-tall tabs" % tag)
	upgrades.close()

	var orders: FitPanel = _hud.get("_orders")
	orders.open()
	await _panel(orders, "%s panel: orders" % tag)
	orders.close()

	_hud.call("open_pause")
	var pause: FitPanel = _hud.get("_pause")
	await _panel(pause, "%s panel: pause" % tag)
	_hud.call("_open_sub", "settings")
	var settings: FitPanel = _hud.get("_settings")
	await _panel(settings, "%s panel: settings" % tag)
	settings.close()
	await _frames(2)
	_hud.call("_open_sub", "outfit")
	await _frames(6)
	var editor: FarmerEditor = _hud.get("_editor")
	var editor_problems := _card_problems(editor.panel())
	editor_problems.append_array(_audit(editor, _safe_rect()))
	_report(editor_problems, "%s panel: farmer editor (change outfit)" % tag)
	editor.emit_signal("cancelled")
	await _frames(2)
	pause.close()
	await _frames(2)
	check(not get_tree().paused, "%s: the game runs again after the pause menu" % tag)

	# Welcome back: only the Collect button closes it.
	var welcome: FitPanel = _hud.get("_welcome")
	welcome.call("show_earnings", 12345, 5400.0)
	await _panel(welcome, "%s panel: welcome back" % tag)
	_mouse(Vector2(_view().x * 0.5, _safe_rect().position.y + 14.0), true)
	_mouse(Vector2(_view().x * 0.5, _safe_rect().position.y + 14.0), false)
	await _frames(2)
	var still_open := welcome.is_open() and not welcome.close_button().is_visible_in_tree()
	var collect := welcome.find_child("Collect", true, false) as BaseButton
	var in_footer := collect != null and welcome.footer.is_ancestor_of(collect)
	var before := GameState.money
	collect.emit_signal("pressed")
	await _frames(2)
	check(still_open and in_footer and not welcome.is_open() and GameState.money == before + 12345,
		"%s welcome back: no close button, a tap outside does nothing, one tap on Collect (fixed at the bottom) closes it" % tag)

	# Info card: a panel in the centre that does not dim the farm; a tap outside closes it.
	var tap := _first_tappable()
	var info: InfoCard = _hud.call("info_card")
	if tap != null:
		info.open(tap)
		await _panel(info.paper(), "%s panel: info card" % tag)
		check(not info.paper().modal and info.paper().get("_dim") == null and not get_tree().paused, "%s info card: the farm keeps running behind it" % tag)
		var card_rect := info.paper().card.get_global_rect()
		check(info.covers(card_rect.get_center()) and not info.covers(card_rect.position - Vector2(6, 6)), "%s info card: taps on the card are not taps on the farm" % tag)
		_mouse(card_rect.get_center(), true)
		await _frames(1)
		var kept := info.is_open()
		_mouse(card_rect.get_center(), false)
		# (above the card, or beside it where a tall card leaves no room above)
		var outside_point := Vector2(card_rect.get_center().x, card_rect.position.y - 10.0)
		if outside_point.y < 4.0:
			outside_point = Vector2(card_rect.position.x - 8.0, card_rect.get_center().y)
		_mouse(outside_point, true)
		await _frames(2)
		check(kept and not info.is_open(), "%s info card: a tap on it keeps it open, a tap outside closes it" % tag)
		_mouse(outside_point, false)
		await _frames(2)
		info.close()
		await _frames(1)
		info.open(tap)
		await _frames(3)
		info.paper().close_button().emit_signal("pressed")
		await _frames(2)
		check(not info.is_open(), "%s info card: the close button closes it" % tag)
	else:
		check(false, "%s: something to tap in the world" % tag)

	# World-space badge text.
	var smallest := 1000.0
	var seen := 0
	await _frames(2)
	for b in _main.find_children("*", "Node3D", true, false):
		if b is Badge and (b as Badge).is_visible_in_tree():
			seen += 1
			smallest = minf(smallest, (b as Badge).text_size_on_screen())
	check(seen > 0 and smallest >= UiScale.MIN_WORLD_TEXT - 0.05, "%s world badges: text at least 14 on screen (%d badges, smallest %.1f)" % [tag, seen, smallest])
	await _free_main()


# ---------------------------------------------------------------- menu screens
func _open_screen(path: String) -> Control:
	if _holder != null:
		_holder.queue_free()
		await _frames(2)
	_holder = Control.new()
	_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_holder.theme = UiKit.theme()
	add_child(_holder)
	var safe := SafeAreaContainer.new()
	_holder.add_child(safe)
	var node: Control = (load(path) as PackedScene).instantiate()
	safe.add_child(node)
	await _frames(5)
	return node


func _close_screen() -> void:
	if _holder != null:
		_holder.queue_free()
		_holder = null
		await _frames(2)


func _menu_audit(screen: Control, what: String) -> void:
	var problems: Array = []
	if screen is MenuScreen and (screen as MenuScreen).uses_panel():
		problems.append_array(_card_problems((screen as MenuScreen).panel()))
	elif screen is FarmerEditor:
		problems.append_array(_card_problems((screen as FarmerEditor).panel()))
	problems.append_array(_audit(screen, _safe_rect()))
	_report(problems, what)


func _menus(size: Vector2i) -> void:
	var tag := _name(size)
	_wipe()
	SceneRouter.draft = {"slot": 2, "appearance": AppearanceData.preset(1).to_dict(), "farm_name": ""}
	for key: String in MENUS:
		var screen := await _open_screen(MENUS[key])
		await _menu_audit(screen, "%s menu: %s" % [tag, key])
		if key == "home":
			for overlay in ["settings", "credits"]:
				screen.call("open_overlay", overlay)
				await _frames(4)
				var card: FitPanel = null
				for c in screen.find_children("*", "Control", true, false):
					if c is FitPanel and (c as FitPanel).is_open():
						card = c
				if card == null:
					check(false, "%s menu: %s opens" % [tag, overlay])
					continue
				await _panel(card, "%s menu: %s" % [tag, overlay])
				card.close()
				await _frames(2)
	# Save slots with farms in them.
	for n in [1, 2, 4]:
		SaveManager.create_slot(n, "Sunny Hollow Farm %d" % n, AppearanceData.preset(n).to_dict())
		SaveManager.close_slot()
	var slots := await _open_screen(MENUS["save slots"])
	await _menu_audit(slots, "%s menu: save slots with three farms" % tag)
	# One card per row on an upright phone, two where the panel is wide.
	var per_row := 2 if _view().x >= 600.0 else 1
	var rows_ok := true
	for n in range(1, Config.SLOT_COUNT + 1):
		var r: Rect2 = (slots.call("card_for", n) as Control).get_global_rect()
		var first: Rect2 = (slots.call("card_for", n - (n - 1) % per_row) as Control).get_global_rect()
		rows_ok = rows_ok and absf(r.position.y - first.position.y) < 1.0 and (n == 1 or (n - 1) % per_row != 0 or r.position.y > (slots.call("card_for", n - 1) as Control).get_global_rect().position.y + 10.0)
	check(rows_ok, "%s save slots: %d card%s per row" % [tag, per_row, "" if per_row == 1 else "s"])
	# v5: a card shows the farm, not a world.
	var filled: Control = slots.call("card_for", 2)
	var has_all := true
	for part in ["Thumbnail", "Portrait", "FarmName", "Money", "Hearts", "PlayTime", "Progress"]:
		has_all = has_all and filled.find_child(part, true, false) != null
	var world_words := false
	for l in filled.find_children("*", "Label", true, false):
		world_words = world_words or (l as Label).text.to_lower().contains("world")
	check(has_all and not world_words and (filled.find_child("Progress", true, false) as Label).text.begins_with("Green Valley "),
		"%s save slots: a card shows farm name, portrait, money, hearts, play time and progress, and no world" % tag)
	var confirm: FitPanel = slots.call("ask_delete", 2)
	await _panel(confirm, "%s menu: delete farm dialog" % tag)
	confirm.close()
	await _frames(2)
	slots.call("_ask_rename", 1, "Sunny Hollow Farm 1")
	await _frames(4)
	var rename: FitPanel = null
	for c in slots.find_children("*", "Control", true, false):
		if c is FitPanel and (c as FitPanel).is_open() and c != confirm and c != (slots as MenuScreen).panel():
			rename = c
	if rename != null:
		await _panel(rename, "%s menu: rename farm dialog" % tag)
		# Text fields move above the keyboard.
		var keys := _keyboard(size)
		Config.fake_keyboard_height = keys
		await _frames(4)
		var edit := rename.find_children("*", "LineEdit", true, false)[0] as Control
		check(edit.get_global_rect().end.y <= _view().y - keys + 0.5 and edit.get_global_rect().position.y >= _safe_rect().position.y - 0.5, "%s rename farm: the text field is above the keyboard" % tag)
		var shrunk := rename.card.get_global_rect()
		var save_btn := rename.find_child("Save", true, false) as Control
		check(shrunk.end.y <= _view().y - keys + 0.5 and shrunk.position.y >= _safe_rect().position.y - 0.5
			and _safe_rect().grow(0.5).encloses(rename.close_button().get_global_rect())
			and save_btn != null and save_btn.get_global_rect().end.y <= _view().y - keys + 0.5,
			"%s rename farm: the whole panel, its close button and Save stand above the keyboard" % tag)
		Config.fake_keyboard_height = -1.0
		rename.close()
	else:
		check(false, "%s menu: rename dialog opens" % tag)
	await _close_screen()
	# Name your farm: the field stays above the keyboard.
	var name_screen := await _open_screen(MENUS["name farm"])
	var keyboard := _keyboard(size)
	Config.fake_keyboard_height = keyboard
	await _frames(4)
	var name_edit: LineEdit = name_screen.get("_edit")
	check(name_edit.get_global_rect().end.y <= _view().y - keyboard + 0.5 and name_edit.get_global_rect().position.y >= _safe_rect().position.y - 0.5,
		"%s name farm: the text field is above the keyboard" % tag)
	Config.fake_keyboard_height = -1.0
	await _close_screen()
	if size.x < size.y and UiScale.is_phone():
		var editor: FarmerEditor = await _open_screen(MENUS["farmer editor"])
		var parts: Array = editor.split_rects()
		var top: Rect2 = parts[0]
		var bottom: Rect2 = parts[1]
		var share := top.size.y / maxf(top.size.y + bottom.size.y, 1.0)
		check(top.end.y <= bottom.position.y + 0.5 and share > 0.34 and share < 0.46,
			"%s farmer editor: character in the top 40%%, options in the bottom 60%% (%.0f%%)" % [tag, share * 100.0])
		await _close_screen()
	_wipe()
	SceneRouter.draft = {}


# ---------------------------------------------------------------- behaviour
func _behaviour() -> void:
	print("\n[v5 ui] panels, lists and the joystick (390x844)")
	await _resize(Vector2i(390, 844))
	await _load_main()
	GameState.add_money(50)
	await _wait(0.4)
	var view := _view()
	var outside := Vector2(view.x * 0.5, _safe_rect().position.y + 14.0)

	# Panels close with their close button; a tap outside does nothing
	# (info cards are the one exception, checked with the info card).
	var upgrades: FitPanel = _hud.get("_upgrade_panel")
	upgrades.open()
	await _frames(4)
	_mouse(outside, true)
	_mouse(outside, false)
	await _frames(2)
	check(upgrades.is_open(), "panel: a tap outside does not close it")
	upgrades.close_button().emit_signal("pressed")
	await _frames(2)
	check(not upgrades.is_open(), "panel: the close button closes it")

	# Lists scroll by finger drag, with momentum, even when the drag starts on a button.
	Input.emulate_touch_from_mouse = true
	# v4: upgrades join the shop as the farm grows. Own what they ask for, so
	# the list is long enough to scroll.
	for u in GameState.upgrade_order:
		if u.requires != &"" and not GameState.is_unlocked(u.requires):
			GameState.unlocked[String(u.requires)] = true
	upgrades.open()
	await _frames(5)
	var list := upgrades.body().scroll
	var buy := upgrades.find_child("Buy", true, false) as Control
	GoalTracker.set_process(false)      # (the things owned above meet journal goals, which pay)
	var money := GameState.money
	var start := buy.get_global_rect().get_center()
	# (On a touch screen the engine turns the finger into these mouse events.)
	_mouse(start, true)
	var pos := start
	for i in 8:
		pos += Vector2(0, -22)
		_mouse_move(pos, Vector2(0, -22))
		await _frames(1)
	var dragged := list.scroll_vertical
	_mouse(pos, false)
	await _frames(8)
	check(dragged > 60, "upgrade list: scrolls with a finger drag that starts on a Buy button (%d)" % dragged)
	check(list.scroll_vertical > dragged, "upgrade list: keeps moving after the finger lifts (momentum, %d to %d)" % [dragged, list.scroll_vertical])
	check(GameState.money == money, "upgrade list: the drag bought nothing")
	list.scroll_vertical = 0
	await _frames(2)
	_mouse(start, true)
	_mouse(start, false)
	await _frames(2)
	check(GameState.money < money, "upgrade list: a plain tap on Buy still buys")
	GoalTracker.set_process(true)
	# Play-test 3: the Workers Hut's panel has the most tabs (Hire, Team, Hut).
	upgrades.close()
	upgrades.call("open_station", UpgradeStation.hut(_hud.get_tree()))
	await _frames(5)
	var strip := upgrades.find_child("TabStrip", true, false) as ScrollContainer
	var overflow := (strip.get_child(0) as Control).size.x - strip.size.x
	start = strip.get_global_rect().get_center()
	_mouse(start, true)
	pos = start
	for i in 6:
		pos += Vector2(-24, 0)
		_mouse_move(pos, Vector2(-24, 0))
		await _frames(1)
	_mouse(pos, false)
	await _frames(2)
	check(strip.scroll_horizontal > mini(40, int(overflow) - 2), "upgrade tabs: the strip scrolls sideways with a finger drag when the tabs are wider than the panel (%d, %d wider)" % [strip.scroll_horizontal, int(overflow)])
	Input.emulate_touch_from_mouse = false
	upgrades.close()
	await _frames(3)

	# Joystick area = the screen minus the HUD.
	var joystick: Control = _hud.get("_joystick")
	var rects: Dictionary = _hud.call("layout_rects")
	var started := false
	for key in rects:
		var p: Vector2 = (rects[key] as Rect2).get_center()
		_mouse(p, true)
		started = started or joystick.call("is_active")
		_mouse_move(p + Vector2(40, 40), Vector2(40, 40))
		started = started or GameState.joystick_vector != Vector2.ZERO
		_mouse(p + Vector2(40, 40), false)
		await _frames(1)
		joystick.call("release")
	await _frames(2)
	for card: FitPanel in [_hud.get("_upgrade_panel"), _hud.get("_orders"), _hud.get("_pause")]:
		if card.is_open():
			card.close()
	_hud.call("info_card").close()
	SceneRouter.set_pause("menu", false)
	await _frames(2)
	check(not started, "joystick: ignores touches that start on a HUD element")
	var free := Vector2(view.x * 0.35, view.y * 0.62)
	check(not _hud.call("covers", free), "joystick: the middle of the screen is free of HUD")
	_mouse(free, true)
	var active: bool = joystick.call("is_active")
	_mouse_move(free + Vector2(60, 0), Vector2(60, 0))
	var moving := GameState.joystick_vector.x > 0.5
	# The drag ends on the Menu badge: the badge must not fire.
	var menu_pos: Vector2 = (rects["menu"] as Rect2).get_center()
	_mouse_move(menu_pos, menu_pos - free)
	_mouse(menu_pos, false)
	await _frames(2)
	check(active and moving, "joystick: a touch anywhere else starts it")
	check(not get_tree().paused and not (_hud.get("_pause") as FitPanel).is_open() and GameState.joystick_vector == Vector2.ZERO,
		"HUD: a joystick drag that ends on the Menu badge does not press it")
	await _free_main()


# ---------------------------------------------------------------- music (Section 3)
func _audio() -> void:
	print("\n[v4 audio] music")
	var player := AudioManager.music_player()
	var stream := load(AudioManager.MUSIC_PATH) as AudioStreamOggVorbis
	# Play-test 10: about two minutes (52 bars at 108 bpm), not an 18-second loop.
	check(stream != null and stream.loop and absf(stream.get_length() - 115.56) < 0.3, "music is a two-minute OGG Vorbis file that loops (%.1f s)" % (stream.get_length() if stream != null else 0.0))
	var world := GameState.world_data
	check(world != null and world.music != null and world.music.resource_path == AudioManager.MUSIC_PATH and not ResourceLoader.exists("res://audio/music.wav"),
		"Green Valley points at music.ogg; the old WAV is gone")
	check(player != null and player.bus == "Music" and player.process_mode == Node.PROCESS_MODE_ALWAYS and player.get_parent() == AudioManager
		and AudioManager.process_mode == Node.PROCESS_MODE_ALWAYS, "one music player in AudioManager, on the Music bus, running while paused")
	var players := 0
	for c in AudioManager.get_children():
		if c is AudioStreamPlayer and (c as AudioStreamPlayer).bus == "Music":
			players += 1
	check(players == 1, "there is only one music player")
	# v5, Section 10.4, step 2. The engine's list: Ambient 0, Multi Route 1,
	# Play and Record 2, Playback 3, Record 4, Solo Ambient 5.
	check(int(ProjectSettings.get_setting("audio/general/ios/session_category", -1)) == 3 and bool(ProjectSettings.get_setting("audio/general/ios/mix_with_others", false)),
		"iOS: Playback session (heard with the silent switch on), mixing with the user's audio")
	# Step 3: the music is in every export. All three presets export every
	# resource with the same filters, and the world data points at the file.
	var presets := ConfigFile.new()
	var filters: Array = []
	if presets.load("res://export_presets.cfg") == OK:
		for sec in presets.get_sections():
			if presets.has_section_key(sec, "platform"):
				filters.append([presets.get_value(sec, "export_filter", ""), presets.get_value(sec, "include_filter", ""), presets.get_value(sec, "exclude_filter", "")])
	var same_filters := filters.size() == 3
	for f: Array in filters:
		same_filters = same_filters and f == filters[0] and f[0] == "all_resources" and not String(f[2]).contains("audio")
	check(same_filters, "iOS, Android and Web export every resource with the same filters (audio is not left out)")
	ProfileManager.set_setting("music_volume", 60)

	# First input starts the music; a start made at boot counts for nothing.
	if not AudioManager.is_unlocked():
		player.stop()
		check(not AudioManager.music_playing(), "before the first input nothing is assumed to be playing")
		var ev := InputEventScreenTouch.new()
		ev.pressed = true
		ev.position = Vector2(10, 10)
		AudioManager._input(ev)
		check(AudioManager.is_unlocked() and AudioManager.music_playing(), "the first touch starts the music")
	else:
		check(true, "before the first input nothing is assumed to be playing (already unlocked by an earlier test)")
		check(AudioManager.is_unlocked(), "the first touch starts the music")

	# v3 bug: asking for the same track returned early, so nothing retried.
	player.stop()
	AudioManager.play_music(world.music)
	check(AudioManager.music_playing(), "play_music with the current track starts it again when it is not playing")

	# Watchdog.
	player.stop()
	check(AudioManager.watchdog() and AudioManager.music_playing(), "watchdog: starts the music when it should be playing and is not")
	await _wait(1.2)
	player.stop()
	await _wait(AudioManager.WATCHDOG_INTERVAL + 0.4)
	check(AudioManager.music_playing() and AudioManager.last_event().contains("watchdog"), "watchdog: runs by itself every 2 s")
	get_tree().paused = true
	player.stop()
	await _wait(AudioManager.WATCHDOG_INTERVAL + 0.4)
	check(AudioManager.music_playing(), "watchdog: also while the game is paused")
	get_tree().paused = false
	ProfileManager.set_setting("music_volume", 0)
	check(not player.playing and not AudioManager.watchdog() and not player.playing, "music volume 0: the music stops and the watchdog leaves it off")
	ProfileManager.set_setting("music_volume", 60)
	check(AudioManager.music_playing(), "music volume back up: the music plays again")
	await _wait(1.2)

	# Focus out pauses with a 1 s fade; focus in resumes.
	AudioManager.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(0.4)
	var fading := player.playing and not player.stream_paused and player.volume_db < -1.0
	await _wait(0.9)
	check(fading and player.stream_paused and not AudioManager.watchdog(), "focus out: the music fades for 1 s and pauses; the watchdog does not restart it")
	AudioManager.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(AudioManager.music_playing() and player.volume_db < -1.0, "focus in: the music resumes, fading in")
	await _wait(1.2)
	check(player.volume_db > -0.5, "the fade in ends at full volume")
	AudioManager.notification(NOTIFICATION_APPLICATION_PAUSED)
	check(player.stream_paused, "app paused: the music pauses at once")
	AudioManager.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(AudioManager.music_playing(), "app resumed: the music resumes")
	await _wait(1.2)

	# The master mute of the background state can never stay stuck.
	SaveManager.call("_set_background", true)
	check(AudioServer.is_bus_mute(0) and get_tree().paused and not AudioManager.music_playing(), "background: master bus muted, game and music paused")
	SaveManager.call("_set_background", false)
	check(not AudioServer.is_bus_mute(0) and not get_tree().paused and AudioManager.music_playing(), "back in front: unmuted, running, music playing")
	SaveManager.call("_set_background", true)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	AudioManager._input(touch)
	check(not AudioServer.is_bus_mute(0) and not get_tree().paused and AudioManager.music_playing(),
		"a missed 'resumed' notification: the next touch unmutes, unpauses and restarts the music")
	SaveManager.call("_set_background", true)
	AudioManager.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not AudioServer.is_bus_mute(0), "focus in clears the master mute")
	SaveManager.call("_set_background", false)
	AudioServer.set_bus_mute(0, true)
	AudioManager.watchdog()
	check(not AudioServer.is_bus_mute(0), "the watchdog clears a master mute left behind")
	await _wait(1.2)

	# Track change: 1 s out, 1 s in.
	var other := AudioManager.get_stream("fanfare")
	AudioManager.play_music(other)
	await _wait(0.5)
	var out := player.volume_db < -1.0 and player.stream == world.music
	await _wait(0.8)
	var swapped := player.stream != world.music and player.playing and player.volume_db < -1.0
	await _wait(1.2)
	check(out and swapped and player.volume_db > -0.5, "track change: the old track fades out for 1 s, the new one fades in")
	AudioManager.play_music(world.music)
	await _wait(2.4)
	check(player.stream == world.music and AudioManager.music_playing(), "and back to the farm theme")

	# Volumes: whole numbers from 0 to 100; anything else goes back to the defaults.
	var bad := [0.6, 1, 1.0, true, "loud", -5, 150, 37.5, null]
	var all_reset := true
	for v: Variant in bad:
		all_reset = all_reset and ProfileManager.valid_volume(v, 60) == 60
	check(all_reset and ProfileManager.valid_volume(35, 60) == 35 and ProfileManager.valid_volume(0, 60) == 0 and ProfileManager.valid_volume(100.0, 60) == 100,
		"volume values: 0 to 100 kept, everything else replaced by the default")
	ProfileManager.set_setting("music_volume", 45)
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProfileManager.path()))
	raw["settings"]["music_volume"] = 0.6
	raw["settings"]["sfx_volume"] = true
	var f := FileAccess.open(ProfileManager.path(), FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	ProfileManager.load_profile()
	check(int(ProfileManager.get_setting("music_volume")) == 60 and int(ProfileManager.get_setting("sfx_volume")) == 80,
		"a profile with volumes from an older scale loads with music 60 and effects 80")
	ProfileManager.set_setting("music_volume", 250)
	check(int(ProfileManager.get_setting("music_volume")) == 100, "a volume above 100 is clamped")
	ProfileManager.set_setting("music_volume", 60)
	var music_bus := AudioServer.get_bus_index("Music")
	check(absf(AudioServer.get_bus_volume_db(music_bus) - linear_to_db(0.6)) < 0.01 and not AudioServer.is_bus_mute(music_bus), "music 60 sets the Music bus to 60%")

	# Settings sliders.
	var card: FitPanel = (load("res://menus/settings.tscn") as PackedScene).instantiate()
	add_child(card)
	await _frames(2)
	var sliders_ok := true
	for key in ["music_volume", "sfx_volume"]:
		var s := card.find_child("Slider_" + key, true, false) as Range
		sliders_ok = sliders_ok and s != null and s.min_value == 0.0 and s.max_value == 100.0 and int(s.value) == int(ProfileManager.get_setting(key))
	check(sliders_ok, "settings: the two volume sliders go from 0 to 100")
	card.queue_free()

	# v5, Section 10.4, step 5: back from the background or an interruption on
	# a phone, the stream is started again, once, from where it was.
	AudioManager.restart_on_resume_override = true
	await _wait(0.6)
	var at := AudioManager.music_position()
	var starts := AudioManager.music_starts()
	AudioManager.notification(NOTIFICATION_APPLICATION_PAUSED)
	AudioManager.notification(NOTIFICATION_APPLICATION_RESUMED)
	AudioManager.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(AudioManager.music_playing() and AudioManager.music_starts() == starts + 1 and AudioManager.last_event().contains("restart"),
		"phone, back from the background: the music is started again, once (%d starts, last event: %s)" % [AudioManager.music_starts() - starts, AudioManager.last_event()])
	await _wait(0.3)
	check(AudioManager.music_position() >= at - 0.05 and AudioManager.music_position() < at + 2.0, "and it goes on from where it was (%.2f s, now %.2f s)" % [at, AudioManager.music_position()])
	AudioManager.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(1.2)
	starts = AudioManager.music_starts()
	AudioManager.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(AudioManager.music_playing() and AudioManager.music_starts() == starts + 1, "phone, after an interruption (focus out, focus in): started again")
	AudioManager.restart_on_resume_override = false
	await _wait(1.2)

	# Step 4: the debug lines. The playback position must keep growing.
	var line := AudioManager.debug_line()
	check(line.contains("music playing: yes") and line.contains("bus: 60%") and line.contains("last: "), "debug overlay line: music playing, bus volume, last audio event")
	check(line.contains("pos: ") and line.contains(" of %.1f s" % (load(AudioManager.MUSIC_PATH) as AudioStream).get_length()) and line.contains("(%.1f dB" % linear_to_db(0.6)), "debug overlay line: playback position, stream length, Music bus volume in dB")
	var pos_a := AudioManager.music_position()
	await _wait(0.5)
	check(AudioManager.music_position() > pos_a, "the playback position grows while the music plays (%.2f to %.2f s)" % [pos_a, AudioManager.music_position()])
	var overlay: Control = (load("res://scripts/ui/debug_overlay.gd") as GDScript).new()
	overlay.theme = UiKit.theme()
	add_child(overlay)
	overlay.visible = true
	await _frames(3)
	check(overlay.has_method("stats_text") and String(overlay.call("stats_text")).contains("music playing: yes") and String(overlay.call("stats_text")).contains("pos: "), "the debug overlay shows those lines")
	# Step 6: Test sound, a short tone on the Music bus.
	var test_button := overlay.find_child("TestSound", true, false) as BaseButton
	check(test_button != null and test_button.text == "Test sound", "the debug overlay has a Test sound button")
	if test_button != null:
		test_button.emit_signal("pressed")
		var tone := AudioManager.get_node_or_null("TestTone") as AudioStreamPlayer
		check(tone != null and tone.bus == "Music" and tone.playing and tone.stream.get_length() > 0.3 and tone.stream.get_length() < 1.0 and AudioManager.music_playing(),
			"Test sound plays a short tone on the Music bus, over the music")
		await _wait(1.2)
		check(not is_instance_valid(tone) or tone.is_queued_for_deletion(), "the tone's player is gone when it has played")
	overlay.queue_free()
	await _frames(1)


# ---------------------------------------------------------------- phones, every language
## Play-test bug: on a phone some menus were wider or taller than the screen,
## so their close / back button could not be reached. On the smallest phone,
## upright and on its side, with a notch on every side, in every language:
## each panel stays inside the safe area with its close button, and each
## front-end screen keeps its back button and title inside it, clear of
## the content.
const PHONE_NOTCH := Vector4(44, 30, 36, 21)


func _phone_fit(card: FitPanel) -> Array:
	var problems: Array = []
	if card == null or not card.is_open():
		return ["not open"]
	var safe := _safe_rect().grow(0.5)
	var r := card.card.get_global_rect()
	if not safe.encloses(r):
		problems.append("panel %s outside the safe area %s" % [r, _safe_rect()])
	var close := card.close_button()
	if card.show_close and (close == null or not close.is_visible_in_tree() or not safe.encloses(close.get_global_rect())
			or not r.grow(0.5).encloses(close.get_global_rect())):
		problems.append("close button %s not inside the panel and the safe area" % (close.get_global_rect() if close != null else Rect2()))
	if card.footer.is_visible_in_tree() and not r.grow(0.5).encloses(card.footer.get_global_rect()):
		problems.append("footer %s sticks out of the panel" % card.footer.get_global_rect())
	# The panel's last resort (the body scrolls sideways) must not be needed.
	if card.body() != null and card.body().scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		problems.append("the content is wider than the panel (%.0f)" % card.content.get_combined_minimum_size().x)
		_widest(card.content, card.body_room() - 40.0, problems)
	return problems


func _phone_panel(card: FitPanel, what: String, failures: Array) -> void:
	await _frames(4)
	for p in _phone_fit(card):
		failures.append("%s: %s" % [what, p])
	if card != null and card.is_open():
		for p in _button_text_problems(card):
			failures.append("%s: %s" % [what, p])


## The text a Label or Button shows (translated unless it opts out).
static func _shown_text(c: Control, text: String) -> String:
	return text if c.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED else c.atr(text)


## Width of the widest line of the text as shown.
static func _text_width(c: Control, text: String) -> float:
	var widest := 0.0
	for line in _shown_text(c, text).split("\n"):
		widest = maxf(widest, c.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x)
	return widest


## Play-test 3: every button's text fits its button, in every language. No
## button text is wider than the room inside the button (clipped or cut with
## "..."), no caption inside a button sticks out of it or is cut, and no
## button is cut off sideways by the panel or list around it.
func _button_text_problems(root: Node) -> Array:
	var problems: Array = []
	var buttons := root.find_children("*", "BaseButton", true, false)
	if root is BaseButton:
		buttons.append(root)
	for n in buttons:
		var b := n as BaseButton
		if not b.is_visible_in_tree():
			continue
		var br := b.get_global_rect()
		if br.size.x < 1.0 or br.size.y < 1.0:
			continue
		if b is Button and (b as Button).text != "":
			var btn := b as Button
			var room := br.size.x - btn.get_theme_stylebox("normal").get_minimum_size().x
			if btn.icon != null:
				room -= btn.icon.get_width() + btn.get_theme_constant("h_separation")
			var w := _text_width(btn, btn.text)
			if btn.autowrap_mode == TextServer.AUTOWRAP_OFF and w > room + 1.0:
				problems.append("button text wider than its button: %s '%s' (%.0f in %.0f)" % [btn.get_path(), _shown_text(btn, btn.text), w, room])
		for l in b.find_children("*", "Label", true, false):
			var lab := l as Label
			if not lab.is_visible_in_tree() or lab.text == "":
				continue
			var lr := lab.get_global_rect()
			if not br.grow(1.0).encloses(lr):
				problems.append("text sticks out of its button: %s '%s' %s in %s" % [lab.get_path(), _shown_text(lab, lab.text), lr, br])
			elif lab.autowrap_mode == TextServer.AUTOWRAP_OFF and _text_width(lab, lab.text) > lr.size.x + 1.0:
				problems.append("button text is cut: %s '%s' (%.0f in %.0f)" % [lab.get_path(), _shown_text(lab, lab.text), _text_width(lab, lab.text), lr.size.x])
		# Not cut off sideways by a clipping parent (a list scrolls up and down
		# only; a strip that scrolls sideways may hide part of a button).
		var p := b.get_parent()
		while p is Control:
			var pc := p as Control
			if pc is ScrollContainer and (pc as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				break
			if pc.clip_contents or pc is ScrollContainer:
				var cr := pc.get_global_rect()
				if br.position.x < cr.position.x - 1.0 or br.end.x > cr.end.x + 1.0:
					problems.append("button cut off sideways: %s %s in %s" % [b.get_path(), br, cr])
				break
			p = p.get_parent()
	return problems


func _phones_every_language() -> void:
	print("\n[mobile] every panel and menu fits a phone in every language, and every button's text fits its button")
	# Play-test 3: and on a desktop window, where the button text checks run too.
	for size: Vector2i in [Vector2i(360, 640), Vector2i(640, 360), Vector2i(1280, 720)]:
		await _resize(size)
		Config.fake_safe_margins = PHONE_NOTCH if size.x < 1000 else Vector4.ZERO
		await _frames(3)
		await _load_main()
		GameState.add_money(123456)
		# Play-test 3: a Workers Hut with workers to hire and a team to train.
		for id in [&"block_2", &"seeds_wheat", &"wheat_shelf", &"helper_hut", &"harvester_carrot_1"]:
			GameState.unlock(id)
		await _wait(0.3)
		for l: Array in Loc.LANGUAGES:
			var code: String = l[0]
			Loc.set_language(code, false)
			await _frames(2)
			var tag := "%s %s" % [_name(size), code]
			var failures: Array = []
			# In game.
			# Play-test 3: the upgrade panel of every building, every tab
			# (the Workers Hut: Hire, Team and its own upgrades).
			var upgrades: FitPanel = _hud.get("_upgrade_panel")
			for st: UpgradeStation in _hud.get_tree().get_nodes_in_group("upgrade_stations"):
				upgrades.call("open_station", st)
				for tab: String in upgrades.call("tabs"):
					upgrades.call("_select_tab", tab)
					await _phone_panel(upgrades, "%s %s" % [st.name, tab], failures)
				upgrades.close()
			for key in ["_orders", "_journal", "_overview"]:
				var p: FitPanel = _hud.get(key)
				p.open()
				await _phone_panel(p, key.trim_prefix("_"), failures)
				if p is JournalPanel:
					for page in range(1, JournalPanel.PAGES.size()):
						p.call("show_page", page)
						await _phone_panel(p, "journal " + JournalPanel.PAGES[page], failures)
				p.close()
			_hud.call("open_pause")
			var pause: FitPanel = _hud.get("_pause")
			await _phone_panel(pause, "pause", failures)
			_hud.call("_open_sub", "settings")
			await _phone_panel(_hud.get("_settings"), "settings", failures)
			(_hud.get("_settings") as FitPanel).close()
			await _frames(2)
			_hud.call("_open_sub", "outfit")
			await _frames(4)
			var editor: FarmerEditor = _hud.get("_editor")
			await _phone_panel(editor.panel(), "change outfit", failures)
			editor.emit_signal("cancelled")
			await _frames(2)
			pause.close()
			var welcome: FitPanel = _hud.get("_welcome")
			welcome.call("show_earnings", 12345, 5400.0)
			await _phone_panel(welcome, "welcome back", failures)
			welcome.close()
			for p in _button_text_problems(_hud):
				failures.append("HUD: %s" % p)
			var info: InfoCard = _hud.call("info_card")
			for t in _main.find_children("*", "Area3D", true, false):
				if t is Tappable and (t as Tappable).is_visible_in_tree() and (t as Tappable).collision_layer != 0:
					info.open(t)
					await _phone_panel(info.paper(), "info card " + String(t.name), failures)
					info.close()
					await _frames(1)
			# Front end.
			var home := await _open_screen(MENUS["home"])
			await _frames(2)
			for p in _button_text_problems(home):
				failures.append("home: %s" % p)
			for overlay in ["settings", "credits"]:
				home.call("open_overlay", overlay)
				await _frames(2)
				for c in home.find_children("*", "Control", true, false):
					if c is FitPanel and (c as FitPanel).is_open():
						await _phone_panel(c, "home " + overlay, failures)
						(c as FitPanel).close()
				await _frames(2)
			for n in range(1, Config.SLOT_COUNT + 1):
				SaveManager.create_slot(n, "Sunny Hollow Farm %d" % n, AppearanceData.preset(n).to_dict())
				SaveManager.close_slot()
			var slots := await _open_screen(MENUS["save slots"])
			await _phone_panel((slots as MenuScreen).panel(), "save slots", failures)
			for p in _button_text_problems(slots):
				failures.append("save slots: %s" % p)
			await _phone_panel(slots.call("ask_delete", 2), "delete farm", failures)
			(slots.get("_confirm") as FitPanel).close()
			slots.call("_ask_rename", 1, "Sunny Hollow Farm 1")
			await _phone_panel(slots.get("_rename"), "rename farm", failures)
			(slots.get("_rename") as FitPanel).close()
			_wipe()
			SceneRouter.draft = {"slot": 2, "appearance": AppearanceData.preset(1).to_dict(), "farm_name": ""}
			var maker: FarmerEditor = await _open_screen(MENUS["farmer editor"])
			await _phone_panel(maker.panel(), "create your farmer", failures)
			var name_screen := await _open_screen(MENUS["name farm"])
			await _frames(3)
			var back: Control = name_screen.get("_back")
			var title: Control = name_screen.get("_title_tab")
			var name_card: Control = name_screen.get("_card")
			var safe := _safe_rect().grow(0.5)
			if not safe.encloses(back.get_global_rect()) or not safe.encloses(title.get_global_rect()) or not safe.encloses(name_card.get_global_rect()):
				failures.append("name farm: back %s, title %s or card %s outside the safe area" % [back.get_global_rect(), title.get_global_rect(), name_card.get_global_rect()])
			if title.get_global_rect().intersects(back.get_global_rect()) or name_card.get_global_rect().intersects(back.get_global_rect().merge(title.get_global_rect())):
				failures.append("name farm: back %s, title %s and card %s overlap" % [back.get_global_rect(), title.get_global_rect(), name_card.get_global_rect()])
			for p in _button_text_problems(name_screen):
				failures.append("name farm: %s" % p)
			await _close_screen()
			SceneRouter.draft = {}
			_report(failures, "%s: every panel and its close button, and every menu's back button, are inside the safe area; every button's text fits" % tag)
	Loc.set_language("en", false)
	await _free_main()
	await _frames(2)


# ---------------------------------------------------------------- panels (v5, Section 10.5)
func _rows(panel: FitPanel, n: int) -> void:
	for i in n:
		var row := UiKit.panel("RowPanel")
		row.name = "Row%d" % i
		row.custom_minimum_size.y = 72.0
		row.add_child(UiKit.label("Row %d" % (i + 1), 18))
		panel.content.add_child(row)


func _fit_panel_rules() -> void:
	print("\n[v5 ui] the panel rule")
	for size: Vector2i in [Vector2i(390, 844), Vector2i(844, 390)]:
		var tag := _name(size)
		await _resize(size)
		var holder := Control.new()
		holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(holder)
		var panel := FitPanel.create("A panel", Vector2(440, 0))
		holder.add_child(panel)
		_rows(panel, 2)
		var ok := UiKit.button("Confirm", "green")
		ok.name = "Confirm"
		panel.add_action(ok)
		panel.open()
		await _frames(5)
		var safe := _safe_rect()
		var max_h := safe.size.y * FitPanel.height_share(safe.size.y)
		var small := panel.card.get_global_rect()
		var fits_small := size.x > size.y or small.size.y < max_h - 40.0
		_report(_card_problems(panel), "%s panel rule: a short panel is as tall as its content and in the centre" % tag)
		check(fits_small and (size.x > size.y or (not panel.body().more_below() and not panel.body().scroll.get_v_scroll_bar().visible)),
			"%s panel rule: content that fits shows no fade and no scroll bar (%.0f of %.0f)" % [tag, small.size.y, max_h])

		# Content changes: the panel grows to the limit and only the body scrolls.
		_rows(panel, 28)
		await _frames(5)
		var tall := panel.card.get_global_rect()
		var body := panel.body()
		_report(_card_problems(panel), "%s panel rule: with content that is too tall the panel stays inside the limits" % tag)
		check(absf(tall.size.y - floorf(max_h)) < 1.5 and body.scroll.get_v_scroll_bar().visible and body.scroll.get_v_scroll_bar().size.x <= 12.0
			and body.more_below() and not body.more_above(),
			"%s panel rule: at the limit only the body scrolls: thin scroll bar, fade at the bottom edge (%.0f of %.0f)" % [tag, tall.size.y, max_h])
		var bar_before := (panel.get("_header") as Control).get_global_rect()
		var foot_before := panel.footer.get_global_rect()
		body.scroll.scroll_vertical = 100000
		await _frames(3)
		check(body.more_above() and not body.more_below() and (panel.get("_header") as Control).get_global_rect().is_equal_approx(bar_before)
			and panel.footer.get_global_rect().is_equal_approx(foot_before) and panel.card.get_global_rect().is_equal_approx(tall)
			and tall.grow(0.5).encloses(ok.get_global_rect()) and safe.grow(0.5).encloses(panel.close_button().get_global_rect()),
			"%s panel rule: scrolled to the end: fade at the top edge; title bar, close button and footer have not moved" % tag)

		# The keyboard: the panel shrinks to stand above it.
		var keys := _keyboard(size)
		Config.fake_keyboard_height = keys
		await _frames(4)
		var above := panel.card.get_global_rect()
		check(above.end.y <= _view().y - keys + 0.5 and above.position.y >= safe.position.y - 0.5 and above.size.y < tall.size.y
			and safe.grow(0.5).encloses(panel.close_button().get_global_rect()) and ok.get_global_rect().end.y <= _view().y - keys + 0.5,
			"%s panel rule: with the keyboard up the panel shrinks to fit above it, close button and footer included" % tag)
		Config.fake_keyboard_height = -1.0
		await _frames(4)
		check(panel.card.get_global_rect().is_equal_approx(tall), "%s panel rule: keyboard down: back to its size" % tag)

		# Rotation: fitted again for the new screen.
		var turned := Vector2i(size.y, size.x)
		await _resize(turned)
		await _frames(4)
		_report(_card_problems(panel), "%s panel rule: fitted again after the screen turns to %s" % [tag, _name(turned)])
		await _resize(size)
		await _frames(4)

		# Content changes the other way: rows go away, the panel shrinks.
		for c in panel.content.get_children():
			if c.get_index() >= 1:
				panel.content.remove_child(c)
				c.queue_free()
		await _frames(5)
		var shrunk := panel.card.get_global_rect()
		_report(_card_problems(panel), "%s panel rule: fitted again when the content gets shorter" % tag)
		check(shrunk.size.y < tall.size.y - 40.0 or size.x > size.y, "%s panel rule: the panel shrinks with its content (%.0f to %.0f)" % [tag, tall.size.y, shrunk.size.y])

		# Closing: the close button; a tap outside only where it is asked for.
		var outside := Vector2(_view().x * 0.5, safe.position.y + 6.0)
		_mouse(outside, true)
		_mouse(outside, false)
		await _frames(2)
		var stayed := panel.is_open()
		panel.tap_outside_closes = true
		_mouse(outside, true)
		_mouse(outside, false)
		await _frames(2)
		check(stayed and not panel.is_open(), "%s panel rule: a tap outside closes only a panel that asks for it" % tag)
		holder.queue_free()
		await _frames(2)

	# The v4 sheets are gone for good: no class, no file, no mention in code.
	var needle_a := "Bottom" + "Sheet"
	var needle_b := "bottom" + "_sheet"
	var classes := false
	for c: Dictionary in ProjectSettings.get_global_class_list():
		classes = classes or String(c["class"]).to_lower().contains("sheet")
	var hits: Array = []
	_scan("res://", needle_a, needle_b, hits)
	for h: String in hits:
		print("      ", h)
	check(not classes and hits.is_empty() and not ResourceLoader.exists("res://scripts/ui/" + needle_b + ".gd"),
		"no bottom sheet is left: no class, no file and no mention in scripts, scenes or resources")
	check(not ResourceLoader.exists("res://scripts/ui/paper_card.gd") and ResourceLoader.exists("res://scripts/ui/fit_panel.gd"), "one panel base: fit_panel.gd")


func _scan(dir_path: String, needle_a: String, needle_b: String, hits: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.begins_with(".") and sub != "docs" and sub != "build":
			_scan(dir_path.path_join(sub), needle_a, needle_b, hits)
	for f in dir.get_files():
		var path := dir_path.path_join(f)
		if f.contains(needle_b) or f.contains(needle_a):
			hits.append(path)
		elif f.get_extension() in ["gd", "tscn", "tres", "godot", "cfg"]:
			var text := FileAccess.get_file_as_string(path)
			if text.contains(needle_a) or text.contains(needle_b):
				hits.append(path)


# ---------------------------------------------------------------- loading screen (v5, Section 10.3)
func _loading_layout(size: Vector2i) -> void:
	var tag := _name(size)
	var screen := SceneRouter.loading_screen()
	screen.show_now(true, AppearanceData.preset(2).to_dict())
	var up_at_once: bool = screen.is_showing() and (screen.get("_root") as Control).visible and is_equal_approx((screen.get("_root") as Control).modulate.a, 1.0)
	await _frames(4)
	var safe := _safe_rect()
	var problems: Array = []
	var parts := {"logo": screen.get("_logo"), "farmer": screen.get("_farmer"), "tip": screen.get("_tip_panel"), "bar": screen.get("_bar")}
	var names := parts.keys()
	for i in names.size():
		var c: Control = parts[names[i]]
		var r := c.get_global_rect()
		if not c.is_visible_in_tree() or r.size.x < 8.0 or r.size.y < 8.0:
			problems.append("%s is not shown: %s" % [names[i], r])
		if not safe.grow(0.5).encloses(r):
			problems.append("%s outside the safe area: %s (safe %s)" % [names[i], r, safe])
		for j in range(i + 1, names.size()):
			if r.grow(-0.5).intersects((parts[names[j]] as Control).get_global_rect()):
				problems.append("%s overlaps %s" % [names[i], names[j]])
	var picture := (screen.get("_root") as Control).find_child("Illustration", true, false) as TextureRect
	if picture == null or picture.texture == null or not picture.get_global_rect().encloses(Rect2(Vector2.ZERO, _view())):
		problems.append("the farm illustration does not cover the screen")
	if (screen.get("_tip_label") as Label).get_theme_font_size("font_size") < UiScale.MIN_BODY_TEXT:
		problems.append("tip text under 16")
	_report(problems, "%s loading screen: illustration, logo, farmer, tip and bar inside the safe area, no overlap" % tag)
	check(up_at_once, "%s loading screen: up in the same frame it is asked for, with no fade in" % tag)
	screen.hide_now()
	await _frames(1)


func _loading() -> void:
	print("\n[v5] loading screen")
	var screen := SceneRouter.loading_screen()
	# Boot splash = the loading screen's picture.
	var splash := String(ProjectSettings.get_setting("application/boot_splash/image", ""))
	check(splash == LoadingScreen.BACKGROUND and ResourceLoader.exists(splash) and int(ProjectSettings.get_setting("application/boot_splash/stretch_mode", 1)) == 4
		and bool(ProjectSettings.get_setting("application/boot_splash/show_image", true)),
		"the boot splash is the loading screen's farm illustration, covering the screen")
	check(screen != null and screen.layer >= 100 and screen.process_mode == Node.PROCESS_MODE_ALWAYS and not screen.is_showing(),
		"one loading screen lives in SceneRouter, above everything, and runs while the game is paused")
	var boot := FileAccess.get_file_as_string("res://boot.gd")
	check(boot.find("SceneRouter.cover_boot()") != -1 and boot.find("SceneRouter.cover_boot()") < boot.find("go_home"), "the boot scene puts it up before its first frame")

	# The farmer runs on the spot with a small stack of carrots.
	screen.show_now(true, AppearanceData.preset(1).to_dict())
	var farmer: CharacterPortrait = screen.get("_farmer")
	var carrots := farmer.rig.get_node_or_null("Carrots")
	check(farmer.run_ratio > 0.5 and farmer.carry == CharacterRig.Carry.STACK and carrots != null and carrots.get_child_count() >= 2 and carrots.get_child_count() <= 5,
		"loading screen: the farmer runs on the spot carrying a small stack of carrots")
	var leg := farmer.rig.leg_l.rotation
	await _frames(6)
	check(not farmer.rig.leg_l.rotation.is_equal_approx(leg), "loading screen: the farmer is moving")
	# Tips: from one list, a new one every 4 s; none on the way back home.
	var first_tip := screen.tip_text()
	check(LoadingScreen.TIPS.size() >= 5 and LoadingScreen.TIPS.has(first_tip) and is_equal_approx(LoadingScreen.TIP_INTERVAL, 4.0), "loading screen: a tip from the list (%d tips)" % LoadingScreen.TIPS.size())
	await _wait(LoadingScreen.TIP_INTERVAL + 0.3)
	check(screen.tip_text() != first_tip and LoadingScreen.TIPS.has(screen.tip_text()), "loading screen: the tip changes after 4 s")
	screen.hide_now()
	screen.show_now(false)
	await _frames(2)
	check(screen.tip_text() == "" and not (screen.get("_tip_panel") as Control).is_visible_in_tree() and (screen.get("_bar") as Control).is_visible_in_tree(),
		"loading screen: the switch back to the home screen shows no tips")
	screen.hide_now()

	# The bar follows real loading progress, on a background thread.
	var path := "res://menus/front_end.tscn"
	screen.show_now(true)
	check(is_zero_approx(screen.progress()), "loading screen: the bar starts empty")
	var cached := ResourceLoader.has_cached(path)
	var seen: Array = [0.0]
	var watcher := func() -> void: seen.append(screen.progress())
	get_tree().process_frame.connect(watcher)
	var packed: PackedScene = await screen.load_scene(path, 0.0, 0.85)
	get_tree().process_frame.disconnect(watcher)
	var rising := true
	for i in range(1, seen.size()):
		rising = rising and float(seen[i]) >= float(seen[i - 1])
	check(packed != null and is_equal_approx(screen.progress(), 0.85) and rising,
		"loading screen: the scene is loaded in the background (%s) and the bar only moves forward (%d frames)" % ["threaded" if LoadingScreen.threads_available() and not cached else "already cached", seen.size()])
	check(LoadingScreen.threads_available() == OS.has_feature("threads"), "threads are used where the platform has them")
	screen.set_progress(0.4)
	check(is_equal_approx(screen.progress(), 0.85), "loading screen: the bar never goes back")
	screen.hide_now()
	# Where threads do not exist (single-threaded Web): file by file, between frames.
	LoadingScreen.force_no_threads = true
	screen.show_now(true)
	var stepped: PackedScene = await screen.call("_load_in_steps", "res://menus/home.tscn", 0.0, 0.85)
	var plain: PackedScene = await screen.load_scene("res://menus/credits.tscn", 0.0, 0.85)
	LoadingScreen.force_no_threads = false
	check(not LoadingScreen.threads_available() or OS.has_feature("threads"), "(no-thread switch back off)")
	check(stepped != null and plain != null and is_equal_approx(screen.progress(), 0.85), "loading screen: without threads the scene still loads, step by step, and the bar still fills")
	screen.hide_now()

	# At least 0.8 s on screen, then a 0.3 s fade.
	check(is_equal_approx(LoadingScreen.MIN_VISIBLE, 0.8) and is_equal_approx(LoadingScreen.FADE_OUT, 0.3), "loading screen: 0.8 s at least, 0.3 s fade")
	var root_ctl: Control = screen.get("_root")
	screen.show_now(true)
	screen.set_progress(1.0)
	var t0 := Time.get_ticks_msec()
	screen.hide_after_min()
	await _wait(0.55)
	var held := screen.is_showing() and not screen.is_fading() and is_equal_approx(root_ctl.modulate.a, 1.0)
	await _wait(0.4)
	var fading := screen.is_showing() and screen.is_fading() and root_ctl.modulate.a < 1.0 and root_ctl.modulate.a > 0.0
	while screen.is_showing() and Time.get_ticks_msec() - t0 < 3000:
		await _frames(1)
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	check(held and fading and not screen.is_showing() and not root_ctl.visible and took >= 1.05 and took < 1.6,
		"loading screen: a load that is done at once still shows it for 0.8 s, then it fades for 0.3 s (%.2f s in all)" % took)
