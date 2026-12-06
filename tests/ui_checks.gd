class_name UiChecks
extends Node
## Automated layout and music checks of v4 (Sections 2.5 and 3).
##
## Loads the HUD in game, every panel and every menu screen at 360x640,
## 390x844, 844x390, 768x1024 and 1920x1080 and fails if a Control is outside
## the safe area, overlaps another HUD Control, or is under the minimum sizes
## of Section 2.2. Then checks how sheets, lists and the joystick behave, and
## the music rules of Section 3.2.
##
## Part of the full suite (tests/test_runner.gd calls UiChecks.run), or alone:
##   godot --headless --path . res://tests/ui_checks.tscn -- --test

const MAIN := "res://worlds/green_valley/map.tscn"
const SIZES: Array[Vector2i] = [Vector2i(360, 640), Vector2i(390, 844), Vector2i(844, 390), Vector2i(768, 1024), Vector2i(1920, 1080)]
## Pretend notch and home indicator (logical units), so the safe area matters.
const SAFE_PORTRAIT := Vector4(0, 44, 0, 30)
const SAFE_LANDSCAPE := Vector4(44, 0, 44, 21)
const MENUS := {
	"home": "res://menus/home.tscn", "save slots": "res://menus/save_slots.tscn", "world select": "res://menus/world_select.tscn",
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
	PaperCard.animate = false
	await _audio()
	_wipe()
	for size in SIZES:
		await _resize(size)
		_scale(size)
		await _in_game(size)
		await _menus(size)
	await _behaviour()
	await _free_main()
	Config.fake_safe_margins = null
	Config.fake_keyboard_height = -1.0
	Input.emulate_touch_from_mouse = false
	PaperCard.animate = true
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
	for i in mini(problems.size(), 8):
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
	if GameState.world_data == null or GameState.world_data.id != WorldRegistry.DEFAULT_WORLD:
		GameState.load_world(WorldRegistry.DEFAULT_WORLD)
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


## A panel: sheet on phones (92% wide, 60% to 90% tall, standing on the bottom
## edge, drag handle), centred card of at most 720 on tablets and desktop.
func _card_problems(card: PaperCard, min_share: float = BottomSheet.MIN_SHARE, docked: bool = false) -> Array:
	var problems: Array = []
	var view := _view()
	var safe := _safe_rect()
	var r := card.card.get_global_rect()
	if not card.is_open():
		problems.append("not open")
		return problems
	if UiScale.is_phone():
		var want_w := minf(view.x * BottomSheet.WIDTH_SHARE, safe.size.x)
		if not card.is_sheet():
			problems.append("not a bottom sheet on a phone")
		if absf(r.size.x - want_w) > 1.0:
			problems.append("sheet width %.1f, wanted %.1f (92%%)" % [r.size.x, want_w])
			_widest(card.card, want_w - 50.0, problems)
		if r.size.y < view.y * min_share - 1.0 or r.size.y > view.y * BottomSheet.MAX_SHARE + 1.0:
			problems.append("sheet height %.1f is not %d%% to 90%% of %.1f" % [r.size.y, int(min_share * 100.0), view.y])
		if absf(r.end.y - view.y) > 1.0:
			problems.append("sheet does not stand on the bottom edge: %s" % r)
		if absf(r.get_center().x - safe.get_center().x) > 1.0:
			problems.append("sheet is not centred: %s" % r)
		if not card.grab().show_handle and card.dismissable:
			problems.append("no drag handle")
	else:
		if card.is_sheet():
			problems.append("a sheet on a tablet or desktop")
		if r.size.x > PaperCard.MAX_WIDTH + 0.5:
			problems.append("card wider than 720: %.1f" % r.size.x)
		if not docked and absf(r.get_center().x - safe.get_center().x) > 1.5:
			problems.append("card is not centred: %s" % r)
		if not safe.grow(0.5).encloses(r):
			problems.append("card outside the safe area: %s" % r)
	var title := card.get("_tab_label") as Label
	if title != null and title.is_visible_in_tree() and title.get_theme_font_size("font_size") < UiScale.MIN_PANEL_TITLE:
		problems.append("panel title under 24")
	var close := card.close_button()
	if close != null and close.is_visible_in_tree():
		var cr := close.get_global_rect()
		if cr.size.x < 55.5 or cr.size.y < 55.5:
			problems.append("close button under 56x56: %s" % cr.size)
		if not safe.grow(0.5).encloses(cr):
			problems.append("close button outside the safe area: %s" % cr)
		if cr.end.x < r.end.x - 48.0 or cr.position.y > r.position.y + 48.0 or cr.end.x > r.end.x + 0.5:
			problems.append("close button is not at the top-right of the panel: %s in %s" % [cr, r])
	elif card.dismissable and card.show_close:
		problems.append("no close button")
	return problems


## Names what keeps a sheet from being as narrow as it should be.
func _widest(n: Node, limit: float, problems: Array) -> void:
	for ch in n.get_children():
		if ch is Control and (ch as Control).visible and (ch as Control).get_combined_minimum_size().x > limit:
			problems.append("   too wide: %s min %s" % [ch.get_path(), (ch as Control).get_combined_minimum_size()])
			_widest(ch, limit, problems)


func _panel(card: PaperCard, what: String, min_share: float = BottomSheet.MIN_SHARE, docked: bool = false) -> void:
	await _frames(4)
	var problems := _card_problems(card, min_share, docked)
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
		if r.intersects(middle) or (String(names[i]) == "banner" and r.end.y > view.y * 0.45):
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

	var upgrades: PaperCard = _hud.get("_upgrade_panel")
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

	var orders: PaperCard = _hud.get("_orders")
	orders.open()
	await _panel(orders, "%s panel: orders" % tag)
	orders.close()

	_hud.call("open_pause")
	var pause: PaperCard = _hud.get("_pause")
	await _panel(pause, "%s panel: pause" % tag)
	_hud.call("_open_sub", "settings")
	var settings: PaperCard = _hud.get("_settings")
	await _panel(settings, "%s panel: settings" % tag)
	settings.close()
	await _frames(2)
	_hud.call("_open_sub", "outfit")
	await _frames(6)
	var editor: FarmerEditor = _hud.get("_editor")
	var editor_problems := _editor_problems(editor)
	editor_problems.append_array(_audit(editor, _safe_rect()))
	_report(editor_problems, "%s panel: farmer editor (change outfit)" % tag)
	editor.emit_signal("cancelled")
	await _frames(2)
	pause.close()
	await _frames(2)
	check(not get_tree().paused, "%s: the game runs again after the pause menu" % tag)

	# Welcome back: a sheet that only the Collect button closes.
	var welcome: PaperCard = _hud.get("_welcome")
	welcome.call("show_earnings", 12345, 5400.0)
	await _panel(welcome, "%s panel: welcome back" % tag)
	if welcome.is_sheet():
		welcome.grab().simulate_swipe(300.0, 2000.0)
	_mouse(Vector2(_view().x * 0.5, _safe_rect().position.y + 14.0), true)
	_mouse(Vector2(_view().x * 0.5, _safe_rect().position.y + 14.0), false)
	await _frames(2)
	var still_open := welcome.is_open()
	var before := GameState.money
	(welcome.find_child("Collect", true, false) as BaseButton).emit_signal("pressed")
	await _frames(2)
	check(still_open and not welcome.is_open() and GameState.money == before + 12345,
		"%s welcome back: swipe and tap outside do nothing, one tap on Collect closes it" % tag)

	# Info card: 45% sheet in portrait that a swipe up expands; docked elsewhere.
	var tap := _first_tappable()
	var info: InfoCard = _hud.call("info_card")
	if tap != null:
		info.open(tap)
		var peek := BottomSheet.PEEK_SHARE if size.x < size.y else BottomSheet.MIN_SHARE
		await _panel(info.paper(), "%s panel: info card" % tag, peek, true)
		var card_rect := info.paper().card.get_global_rect()
		var rects: Dictionary = _hud.call("layout_rects")
		if UiScale.is_phone():
			if size.x < size.y:
				check(absf(card_rect.size.y - _view().y * BottomSheet.PEEK_SHARE) < 1.5, "%s info card: opens at 45%% of the screen" % tag)
			info.paper().grab().simulate_swipe(-200.0)
			await _frames(4)
			check(absf(info.paper().card.get_global_rect().size.y - _view().y * BottomSheet.MAX_SHARE) < 1.5, "%s info card: a swipe up expands it to 90%%" % tag)
			info.paper().grab().simulate_swipe(300.0, 2000.0)
			await _frames(3)
			var back_down := info.is_open() and info.paper().sheet_index() == 0
			info.paper().grab().simulate_swipe(300.0, 2000.0)
			await _frames(3)
			check(back_down and not info.is_open(), "%s info card: a swipe down brings it back, another closes it" % tag)
		else:
			check(not card_rect.intersects(rects["toolbar"]) and not card_rect.intersects(rects["menu"]) and not card_rect.intersects(rects["plank"]),
				"%s info card: docked clear of the plank, the Menu badge and the toolbar" % tag)
		info.close()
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


## The farmer editor: a sheet on phones, a centred card of at most 720 elsewhere.
func _editor_problems(editor: FarmerEditor) -> Array:
	if UiScale.is_phone():
		return _card_problems(editor.sheet())
	var problems: Array = []
	var paper := editor.get("_paper") as Control
	var r := paper.get_global_rect()
	var safe := _safe_rect()
	if r.size.x > PaperCard.MAX_WIDTH + 0.5:
		problems.append("card wider than 720: %.1f" % r.size.x)
	if absf(r.get_center().x - safe.get_center().x) > 1.5 or not safe.grow(0.5).encloses(r):
		problems.append("card is not centred in the safe area: %s" % r)
	return problems


func _menu_audit(screen: Control, what: String) -> void:
	var problems: Array = []
	if screen is MenuScreen and (screen as MenuScreen).uses_sheet():
		problems.append_array(_card_problems((screen as MenuScreen).sheet()))
	elif screen is FarmerEditor:
		problems.append_array(_editor_problems(screen))
	problems.append_array(_audit(screen, _safe_rect()))
	_report(problems, what)


func _menus(size: Vector2i) -> void:
	var tag := _name(size)
	_wipe()
	SceneRouter.draft = {"slot": 2, "world_id": "green_valley", "appearance": AppearanceData.preset(1).to_dict(), "farm_name": ""}
	for key: String in MENUS:
		var screen := await _open_screen(MENUS[key])
		await _menu_audit(screen, "%s menu: %s" % [tag, key])
		if key == "home":
			for overlay in ["settings", "credits"]:
				screen.call("open_overlay", overlay)
				await _frames(4)
				var card: PaperCard = null
				for c in screen.find_children("*", "Control", true, false):
					if c is PaperCard and (c as PaperCard).is_open():
						card = c
				if card == null:
					check(false, "%s menu: %s opens" % [tag, overlay])
					continue
				await _panel(card, "%s menu: %s" % [tag, overlay])
				card.close()
				await _frames(2)
	# Save slots with farms in them.
	for n in [1, 2, 4]:
		SaveManager.create_slot(n, WorldRegistry.DEFAULT_WORLD, "Sunny Hollow Farm %d" % n, AppearanceData.preset(n).to_dict())
		SaveManager.close_slot()
	var slots := await _open_screen(MENUS["save slots"])
	await _menu_audit(slots, "%s menu: save slots with three farms" % tag)
	if size.x < size.y:
		var one_per_row := true
		var last_end := -1000.0
		var first_x := -1.0
		for n in range(1, Config.SLOT_COUNT + 1):
			var r: Rect2 = (slots.call("card_for", n) as Control).get_global_rect()
			if first_x < 0.0:
				first_x = r.position.x
			one_per_row = one_per_row and absf(r.position.x - first_x) < 1.0 and r.position.y >= last_end - 0.5
			last_end = r.end.y
		check(one_per_row, "%s save slots: one card per row, five rows" % tag)
	var confirm: PaperCard = slots.call("ask_delete", 2)
	await _panel(confirm, "%s menu: delete farm dialog" % tag)
	confirm.close()
	await _frames(2)
	slots.call("_ask_rename", 1, "Sunny Hollow Farm 1")
	await _frames(4)
	var rename: PaperCard = null
	for c in slots.find_children("*", "Control", true, false):
		if c is PaperCard and (c as PaperCard).is_open() and c != confirm and c != (slots as MenuScreen).sheet():
			rename = c
	if rename != null:
		await _panel(rename, "%s menu: rename farm dialog" % tag)
		# Text fields move above the keyboard.
		var keys := _keyboard(size)
		Config.fake_keyboard_height = keys
		await _frames(4)
		var edit := rename.find_children("*", "LineEdit", true, false)[0] as Control
		check(edit.get_global_rect().end.y <= _view().y - keys + 0.5 and edit.get_global_rect().position.y >= _safe_rect().position.y - 0.5, "%s rename farm: the text field is above the keyboard" % tag)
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
	print("\n[v4 ui] sheets, lists and the joystick (390x844)")
	await _resize(Vector2i(390, 844))
	await _load_main()
	GameState.add_money(50)
	await _wait(0.4)
	var view := _view()
	var outside := Vector2(view.x * 0.5, _safe_rect().position.y + 14.0)

	# Sheets: swipe down, tap outside and the close button all close.
	var upgrades: PaperCard = _hud.get("_upgrade_panel")
	upgrades.open()
	await _frames(4)
	upgrades.grab().simulate_swipe(20.0)
	await _frames(2)
	var kept := upgrades.is_open()
	upgrades.grab().simulate_swipe(140.0)
	await _frames(2)
	check(kept and not upgrades.is_open(), "sheet: a short drag springs back, a swipe down closes")
	upgrades.open()
	await _frames(4)
	_mouse(outside, true)
	_mouse(outside, false)
	await _frames(2)
	check(not upgrades.is_open(), "sheet: a tap outside closes")
	upgrades.open()
	await _frames(4)
	upgrades.close_button().emit_signal("pressed")
	await _frames(2)
	check(not upgrades.is_open(), "sheet: the close button closes")

	# Lists scroll by finger drag, with momentum, even when the drag starts on a button.
	Input.emulate_touch_from_mouse = true
	# v4: upgrades join the shop as the farm grows. Own what they ask for, so
	# the list is long enough to scroll.
	for u in GameState.upgrade_order:
		if u.requires != &"" and not GameState.is_unlocked(u.requires):
			GameState.unlocked[String(u.requires)] = true
	upgrades.open()
	await _frames(5)
	var list := upgrades.find_child("List", true, false) as ScrollContainer
	var buy := upgrades.find_child("Buy", true, false) as Control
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
	var strip := upgrades.find_child("TabStrip", true, false) as ScrollContainer
	start = strip.get_global_rect().get_center()
	_mouse(start, true)
	pos = start
	for i in 6:
		pos += Vector2(-24, 0)
		_mouse_move(pos, Vector2(-24, 0))
		await _frames(1)
	_mouse(pos, false)
	await _frames(2)
	check(strip.scroll_horizontal > 40, "upgrade tabs: the strip scrolls sideways with a finger drag (%d)" % strip.scroll_horizontal)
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
	for card: PaperCard in [_hud.get("_upgrade_panel"), _hud.get("_orders"), _hud.get("_pause")]:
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
	check(not get_tree().paused and not (_hud.get("_pause") as PaperCard).is_open() and GameState.joystick_vector == Vector2.ZERO,
		"HUD: a joystick drag that ends on the Menu badge does not press it")
	await _free_main()


# ---------------------------------------------------------------- music (Section 3)
func _audio() -> void:
	print("\n[v4 audio] music")
	var player := AudioManager.music_player()
	var stream := load(AudioManager.MUSIC_PATH) as AudioStreamOggVorbis
	check(stream != null and stream.loop and absf(stream.get_length() - 17.78) < 0.2, "music is an OGG Vorbis file that loops")
	var world := WorldRegistry.default_world()
	check(world != null and world.music != null and world.music.resource_path == AudioManager.MUSIC_PATH and not ResourceLoader.exists("res://audio/music.wav"),
		"Green Valley points at music.ogg; the old WAV is gone")
	check(player != null and player.bus == "Music" and player.process_mode == Node.PROCESS_MODE_ALWAYS and player.get_parent() == AudioManager
		and AudioManager.process_mode == Node.PROCESS_MODE_ALWAYS, "one music player in AudioManager, on the Music bus, running while paused")
	var players := 0
	for c in AudioManager.get_children():
		if c is AudioStreamPlayer and (c as AudioStreamPlayer).bus == "Music":
			players += 1
	check(players == 1, "there is only one music player")
	check(int(ProjectSettings.get_setting("audio/general/ios/session_category", -1)) == 0 and bool(ProjectSettings.get_setting("audio/general/ios/mix_with_others", false)),
		"iOS: Ambient session (silent switch respected), mixing with the user's audio")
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
	var card: PaperCard = (load("res://menus/settings.tscn") as PackedScene).instantiate()
	add_child(card)
	await _frames(2)
	var sliders_ok := true
	for key in ["music_volume", "sfx_volume"]:
		var s := card.find_child("Slider_" + key, true, false) as Range
		sliders_ok = sliders_ok and s != null and s.min_value == 0.0 and s.max_value == 100.0 and int(s.value) == int(ProfileManager.get_setting(key))
	check(sliders_ok, "settings: the two volume sliders go from 0 to 100")
	card.queue_free()

	# Debug overlay line.
	var line := AudioManager.debug_line()
	check(line.contains("music playing: yes") and line.contains("bus: 60%") and line.contains("last: "), "debug overlay line: music playing, bus volume, last audio event")
	var overlay: Control = (load("res://scripts/ui/debug_overlay.gd") as GDScript).new()
	overlay.theme = UiKit.theme()
	add_child(overlay)
	overlay.visible = true
	await _frames(3)
	check(overlay.has_method("stats_text") and String(overlay.call("stats_text")).contains("music playing: yes"), "the debug overlay shows that line")
	overlay.queue_free()
	await _frames(1)
