extends Node
## Headless acceptance tests (Section 7.2 of the requirements document).
##
##   godot --headless --path . res://tests/test_runner.tscn -- --test
##
## Exit code 0 = all passed. Uses user://test_save.json, never the real save.

const MAIN := preload("res://worlds/green_valley/map.tscn")
const V4Tests := preload("res://tests/v4_tests.gd")
const V5Tests := preload("res://tests/v5_tests.gd")
const DebugOverlay := preload("res://scripts/ui/debug_overlay.gd")
## A spot on the farm away from every pad, shelf and field.
const AWAY := Vector3(-12.5, 0, 2.5)

var _main: Node3D
var _player: Player
var _failed: int = 0
var _passed: int = 0


func _ready() -> void:
	# --test makes Config.save_dir "user://test/", never the real saves.
	Config.unlock_camera_pan = false
	Config.dozing_enabled = false
	# Play-test 23: the tests were written for a farm that owns the whole map;
	# the tests of the land itself (playtest23_tests.gd) turn this off.
	GameState.land_all = true
	# Older tests count exact money: the Busy level levers stay at their base values.
	Adaptive.neutral = true
	Config.calm_extras = false             # the older tests count money to the dollar
	Adaptive.enabled = false
	_wipe_saves()
	Loc.set_language("en", false)          # the checks read English texts
	await get_tree().process_frame
	var only := Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--only="))
	if not OS.get_cmdline_user_args().has("--v4") and not OS.get_cmdline_user_args().has("--v5") and not OS.get_cmdline_user_args().has("--review") and not OS.get_cmdline_user_args().has("--p21") and not OS.get_cmdline_user_args().has("--p23") and not OS.get_cmdline_user_args().has("--p24") and not OS.get_cmdline_user_args().has("--p25") and not OS.get_cmdline_user_args().has("--p26") and not OS.get_cmdline_user_args().has("--p22") and not OS.get_cmdline_user_args().has("--p4") and not OS.get_cmdline_user_args().has("--p5") and not OS.get_cmdline_user_args().has("--p6") and not OS.get_cmdline_user_args().has("--p7") and not OS.get_cmdline_user_args().has("--p8") and not OS.get_cmdline_user_args().has("--p9") and not OS.get_cmdline_user_args().has("--p10") and not OS.get_cmdline_user_args().has("--p11") and not OS.get_cmdline_user_args().has("--p12") and not OS.get_cmdline_user_args().has("--p13") and not OS.get_cmdline_user_args().has("--p14") and not OS.get_cmdline_user_args().has("--p15") and not OS.get_cmdline_user_args().has("--p16") and not OS.get_cmdline_user_args().has("--p17") and not OS.get_cmdline_user_args().has("--p18") and not OS.get_cmdline_user_args().has("--p19") and not OS.get_cmdline_user_args().has("--p20") and not only:
		await _test_v3_front_end()
		await _test_slot_card_taps()
		await _test_mobile_layout()
		await UiChecks.run(self)          # v4 layout and music checks (tests/ui_checks.gd)
		await _test_v3_characters()
	GameState.load_world()
	SaveManager.current_slot = 1
	if OS.get_cmdline_user_args().has("--v5"):
		# Quick run of the v5 tests only.
		await V5Tests.new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p19"):
		# Quick run of the play-test 19 tests only.
		await preload("res://tests/playtest19_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--review"):
		# Quick run of the tests for the review of December 2026 only.
		await preload("res://tests/review_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p21"):
		# Quick run of the play-test 21 tests only.
		await preload("res://tests/playtest21_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p26"):
		# Quick run of the play-test 26 tests only.
		await preload("res://tests/playtest26_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p25"):
		# Quick run of the play-test 25 tests only.
		await preload("res://tests/playtest25_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p24"):
		# Quick run of the play-test 24 tests only.
		await preload("res://tests/playtest24_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p23"):
		# Quick run of the play-test 23 tests only.
		await preload("res://tests/playtest23_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p22"):
		# Quick run of the play-test 22 tests only.
		await preload("res://tests/playtest22_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p20"):
		# Quick run of the play-test 20 tests only.
		await preload("res://tests/playtest20_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p18"):
		# Quick run of the play-test 18 tests only.
		await preload("res://tests/playtest18_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p17"):
		# Quick run of the play-test 17 tests only.
		await preload("res://tests/playtest17_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p16"):
		# Quick run of the play-test 16 tests only.
		await preload("res://tests/playtest16_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p15"):
		# Quick run of the play-test 15 tests only.
		await preload("res://tests/playtest15_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p14"):
		# Quick run of the play-test 14 tests only.
		await preload("res://tests/playtest14_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p13"):
		# Quick run of the play-test 13 tests only.
		await preload("res://tests/playtest13_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p12"):
		# Quick run of the play-test 12 tests only.
		await preload("res://tests/playtest12_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p11"):
		# Quick run of the play-test 11 tests only.
		await preload("res://tests/playtest11_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p10"):
		# Quick run of the play-test 10 tests only.
		await preload("res://tests/playtest10_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p9"):
		# Quick run of the play-test 9 tests only.
		await preload("res://tests/playtest9_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p8"):
		# Quick run of the play-test 8 tests only.
		await preload("res://tests/playtest8_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p7"):
		# Quick run of the play-test 7 tests only.
		await preload("res://tests/playtest7_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p6"):
		# Quick run of the play-test 6 tests only.
		await preload("res://tests/playtest6_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p5"):
		# Quick run of the play-test 5 tests only.
		await preload("res://tests/playtest5_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--p4"):
		# Quick run of the play-test 4 tests only.
		await preload("res://tests/playtest4_tests.gd").new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--v4"):
		# Quick run of the v4 tests only.
		await V4Tests.new().run(self)
		Engine.time_scale = 1.0
		_wipe_saves()
		print("\n==== %d passed, %d failed ====" % [_passed, _failed])
		get_tree().quit(1 if _failed > 0 else 0)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			# One test function, for debugging: --only=_test_v2_gather_and_restore
			await call(arg.trim_prefix("--only="))
			Engine.time_scale = 1.0
			_wipe_saves()
			print("\n==== %d passed, %d failed ====" % [_passed, _failed])
			get_tree().quit(1 if _failed > 0 else 0)
			return
	_unit_tests()
	await _test_first_loop()
	await _test_v3_in_game()
	await _test_mixed_delivery()
	await _test_checkout_rules()
	await _test_partial_payment()
	await _test_build_site()
	await _test_data_driven()
	await _test_full_sequence_and_helpers()
	await _test_god_mode()
	await _test_v2_bin_storage_cards()
	await _test_v2_gather_and_restore()
	await _test_v2_animals()
	await _test_v2_orders()
	await V4Tests.new().run(self)
	await _test_v2_migration_and_goals()
	await _test_corrupt_save()
	await V5Tests.new().run(self)
	Config.calm_extras = false
	Engine.time_scale = 1.0
	_wipe_saves()
	print("\n==== %d passed, %d failed ====" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------- v3
func _wipe_saves() -> void:
	for n in range(1, Config.SLOT_COUNT + 1):
		SaveManager.delete_slot(n)
	for f in ["profile.json", "save.json", "save_v2_backup.json", "slots/slot_1.bak.json"]:
		if FileAccess.file_exists(Config.save_dir + f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Config.save_dir + f))
	SaveManager.close_slot()
	ProfileManager.reset()


func _slot_files() -> Array:
	var out: Array = []
	var d := DirAccess.open(SaveManager.slots_dir())
	if d != null:
		out = Array(d.get_files())
	out.sort()
	return out


func _screen(path: String) -> Control:
	# Menu screens live inside the safe area (v4), as in the front end.
	var holder := SafeAreaContainer.new()
	holder.theme = UiKit.theme()
	add_child(holder)
	var node: Control = (load(path) as PackedScene).instantiate()
	holder.add_child(node)
	return node


# ---------------------------------------------------------------- mobile / iOS
func _test_mobile_layout() -> void:
	print("\n[mobile] notches, on-screen keyboard, iOS preset")
	check(UiKit.safe_margins(get_viewport()) == Vector4.ZERO, "no safe-area margins on desktop")
	var safe := Vector4(44, 30, 36, 21)
	Config.fake_safe_margins = safe
	var view := get_viewport().get_visible_rect().size

	var name_screen := _screen("res://menus/name_farm.tscn")
	await get_tree().process_frame
	var back: Control = name_screen.get("_back")
	check(back.get_global_rect().position.is_equal_approx(Vector2(MenuScreen.EDGE + safe.x, MenuScreen.EDGE + safe.y)), "back button sits inside the safe area")
	var tab: Control = name_screen.get("_title_tab")
	check(is_equal_approx(tab.get_global_rect().position.y, MenuScreen.EDGE + safe.y), "screen title sits below the notch")

	var slots := _screen("res://menus/save_slots.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var slots_panel: FitPanel = slots.call("panel")
	var cards_rect := slots_panel.card.get_global_rect() if slots_panel != null else Rect2()
	check(slots_panel != null and slots_panel.is_open() and cards_rect.position.x >= safe.x and cards_rect.position.y >= safe.y and cards_rect.end.x <= view.x - safe.z + 0.5
		and cards_rect.end.y <= view.y - safe.w + 0.5, "save slot cards keep clear of notch and home indicator")

	var home := _screen("res://menus/home.tscn")
	await get_tree().process_frame
	var credits: Control = home.get_node("CreditsButton")
	var stack: Control = home.get("_stack")
	check(credits.get_global_rect().position.x >= safe.x and credits.get_global_rect().end.y <= view.y - safe.w,
		"home: Credits button inside the safe area")
	check(stack.get_global_rect().end.y <= view.y - safe.w + 0.5, "home: button stack above the home indicator")

	# Modal card: inside the safe area, then lifted above the keyboard.
	var card := FitPanel.create("Rename farm", Vector2(430, 0))
	home.add_child(card)
	var edit := LineEdit.new()
	card.content.add_child(edit)
	card.open()
	await get_tree().create_timer(0.6).timeout
	var safe_rect := Rect2(safe.x, safe.y, view.x - safe.x - safe.z, view.y - safe.y - safe.w)
	check(safe_rect.grow(0.5).encloses(card.card.get_global_rect()), "modal card keeps clear of the notch")
	Config.fake_keyboard_height = 300.0
	await get_tree().process_frame
	await get_tree().process_frame
	check(is_equal_approx(card.limits().end.y, view.y - 300.0), "modal card makes room for the keyboard")
	check(card.card.get_global_rect().end.y <= view.y - 300.0 + 0.5 and card.card.get_global_rect().position.y >= safe.y - 0.5,
		"modal card is above the keyboard")
	card.close()

	# Name your farm: the name field stays visible above the keyboard.
	await get_tree().process_frame
	await get_tree().process_frame
	check(is_equal_approx(name_screen.call("keyboard_lift"), 300.0), "Name your farm: card lifted above the keyboard")
	var name_edit: LineEdit = name_screen.get("_edit")
	check(name_edit.get_global_rect().end.y <= view.y - 300.0 + 0.5, "Name your farm: name field above the keyboard")
	Config.fake_keyboard_height = -1.0
	await get_tree().process_frame
	check(is_equal_approx(name_screen.call("keyboard_lift"), safe.w), "keyboard hidden: card back in place")
	Config.fake_safe_margins = null
	for n: Control in [name_screen, slots, home]:
		n.get_parent().queue_free()

	# iOS export preset and app icon.
	var presets := ConfigFile.new()
	var ios := ""
	if presets.load("res://export_presets.cfg") == OK:
		for sec in presets.get_sections():
			if presets.get_value(sec, "platform", "") == "iOS":
				ios = sec
	check(ios != "", "export_presets.cfg has an iOS preset")
	if ios != "":
		var opts := ios + ".options"
		check(presets.get_value(opts, "application/bundle_identifier", "") == "com.adriapps.sementeira", "iOS bundle id is com.adriapps.sementeira")
		check(presets.get_value(opts, "application/export_project_only", false) == true, "iOS preset exports the Xcode project (CI builds it)")
		check(String(presets.get_value(ios, "exclude_filter", "")).contains("tests/*"), "iOS export leaves out tests and dev tools")
		var icon_path := String(presets.get_value(opts, "icons/icon_1024x1024", ""))
		var img := Image.load_from_file(ProjectSettings.globalize_path(icon_path)) if icon_path != "" else null
		check(img != null and img.get_size() == Vector2i(1024, 1024) and img.detect_alpha() == Image.ALPHA_NONE,
			"app icon is 1024 x 1024 and opaque (App Store rule)")


func _test_v3_front_end() -> void:
	print("\n[v3] fresh install: home, save slots, new game flow")
	check(String(ProjectSettings.get_setting("application/run/main_scene")).ends_with("boot.tscn") or ResourceLoader.exists("res://boot.tscn"), "boot.tscn is the main scene")
	var home := _screen("res://menus/home.tscn")
	await get_tree().process_frame
	check(not home.call("continue_visible"), "fresh install: Continue is hidden")
	var slots := _screen("res://menus/save_slots.tscn")
	await get_tree().process_frame
	var empty := 0
	for n in range(1, Config.SLOT_COUNT + 1):
		if String(slots.call("card_for", n).name).begins_with("Empty"):
			empty += 1
	check(empty == 5, "Play shows five empty slots")

	# New game flow: nothing is written until Start farming.
	# (The draft is what SceneRouter.begin_new_game(2) prepares; the router
	# itself would swap this test scene for the front end.)
	SceneRouter.draft = {"slot": 2, "appearance": AppearanceData.preset(2).to_dict(), "farm_name": ""}
	SceneRouter.draft["farm_name"] = "A name that is far too long for a farm"
	check(_slot_files().is_empty() and not FileAccess.file_exists(ProfileManager.path()), "nothing on disk before Start farming")
	var name_screen := _screen("res://menus/name_farm.tscn")
	await get_tree().process_frame
	var name_script: GDScript = load("res://menus/name_farm.gd")
	var ok_names := true
	for i in 60:
		var nm: String = name_script.call("random_name")
		ok_names = ok_names and nm.length() <= Config.FARM_NAME_MAX and nm.ends_with("Farm")
	check(ok_names, "random farm names fit in %d characters" % Config.FARM_NAME_MAX)
	name_screen.get_parent().queue_free()
	var d := SceneRouter.draft
	check(SaveManager.create_slot(int(d["slot"]), String(d["farm_name"]), d["appearance"]), "Start farming creates the slot")
	check(_slot_files() == ["slot_2.json"], "slot file written by Start farming")
	var sum := SaveManager.summary(2)
	check(String(sum["farm_name"]).length() == Config.FARM_NAME_MAX, "farm name cut to %d characters" % Config.FARM_NAME_MAX)
	check(int(sum["money"]) == GameState.starting_money() and not sum.has("world_id") and GameState.world_data.id == &"green_valley", "new farm starts with the v1 starting state in Valverde")
	check(AppearanceData.from_dict(sum["appearance"]).equals(AppearanceData.preset(2)), "chosen look saved as player_appearance")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.slot_path(2)))
	check(int(raw["version"]) == Config.SAVE_VERSION and raw.has("play_time_s") and raw.has("created_at") and raw.has("last_played_at"), "slot file has the v3 fields")
	check(not raw.has("world_id"), "v5: a slot file names no world")
	SaveManager.close_slot()
	SceneRouter.draft = {}

	# Five farms, the sixth needs a deletion.
	for n in [1, 3, 4, 5]:
		SaveManager.create_slot(n, "Farm %d" % n, AppearanceData.preset(n).to_dict())
		SaveManager.close_slot()
	check(SaveManager.first_free_slot() == 0 and not SaveManager.create_slot(3, "Sixth", {}), "five farms fill the slots; a sixth is refused")
	slots.call("refresh")
	await get_tree().process_frame
	check(String(slots.call("message_text")).contains("Delete a farm"), "all slots full: a short message explains")
	check(String(slots.call("card_for", 4).get_meta("summary")["farm_name"]) == "Farm 4", "slot card shows the farm's data")
	check(ProfileManager.last_slot == 5, "profile remembers the last slot")
	home.call("refresh")
	check(home.call("continue_visible") and load("res://menus/home.gd").call("continue_slot") == 5, "Continue appears and points at the last played slot")

	# Rename and delete.
	SaveManager.rename_slot(4, "Clover Ridge Farm")
	check(String(SaveManager.summary(4)["farm_name"]) == "Clover Ridge Farm", "rename changes the farm name")
	var fake_thumb := Image.create(320, 180, false, Image.FORMAT_RGB8)
	fake_thumb.save_png(SaveManager.thumb_path(4))
	fake_thumb.save_png(SaveManager.thumb_path(5))
	var confirm: FitPanel = slots.call("ask_delete", 4)
	await get_tree().process_frame
	var hold := confirm.footer.get_node("DeleteForever") as HoldButton
	check((confirm.content.get_node("FarmName") as Label).text == "Clover Ridge Farm", "delete confirmation shows the farm name")
	hold.simulate_hold(0.5)
	check(SaveManager.slot_exists(4), "a short press on Delete forever does nothing")
	hold.simulate_hold(1.0)
	await get_tree().process_frame
	check(_slot_files() == ["slot_1.json", "slot_2.json", "slot_3.json", "slot_5.json", "slot_5.png"], "holding 1 s deletes only that slot's file and thumbnail")
	check(SaveManager.first_free_slot() == 4, "the freed slot can be used again")
	var bad := FileAccess.open(SaveManager.slot_path(4), FileAccess.WRITE)
	bad.store_string("{ not json")
	bad.close()
	check(SaveManager.summary(4).is_empty() and SaveManager.first_free_slot() == 4, "an unreadable slot shows as empty")
	check(SaveManager.create_slot(4, "Again", {}) and FileAccess.file_exists(SaveManager.slots_dir() + "slot_4.bak.json"), "starting a farm there keeps the broken file as a backup")
	SaveManager.delete_slot(4)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.slots_dir() + "slot_4.bak.json"))
	slots.get_parent().queue_free()
	home.get_parent().queue_free()

	print("\n[v5] one world")
	var world_folders: Array = []
	for folder in DirAccess.get_directories_at("res://worlds"):
		if ResourceLoader.exists("res://worlds/%s/world.tres" % folder):
			world_folders.append(folder)
	check(world_folders == ["green_valley"] and GameState.world_data != null and GameState.world_data.id == &"green_valley"
		and GameState.world_data.resource_path == GameState.WORLD_PATH, "Valverde is the whole game: one world file, loaded at start")
	check(not ResourceLoader.exists("res://menus/world_select.tscn") and not ResourceLoader.exists("res://menus/world_select.gd")
		and not ResourceLoader.exists("res://autoload/world_registry.gd") and get_tree().root.get_node_or_null("WorldRegistry") == null
		and not ProjectSettings.has_setting("autoload/WorldRegistry"), "no world select screen and no world registry exist")
	check(not SceneRouter.SCREENS.has("world_select") and SceneRouter.NEW_GAME_STEPS == ["slots", "farmer_editor", "name_farm"],
		"a new game goes slot, create your farmer, name your farm, farm")
	var world_props: Array = []
	for prop: Dictionary in GameState.world_data.get_property_list():
		world_props.append(String(prop["name"]))
	check(not world_props.has("coming_soon") and not world_props.has("unlock_requirement") and not ("unlocked_worlds" in ProfileManager) and not ("completed_worlds" in ProfileManager)
		and not ProfileManager.has_method("mark_completed"), "no Coming soon worlds, no world unlock requirements, no world lists in the profile")
	# A slot saved by an older version names a world: it is ignored.
	var with_world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.slot_path(1)))
	with_world["world_id"] = "snowy_peaks"
	SaveManager.write_atomic(SaveManager.slot_path(1), JSON.stringify(with_world))
	check(not SaveManager.summary(1).is_empty() and SaveManager.load_slot(1) and GameState.world_data.id == &"green_valley", "a slot that names another world loads as the farm it is")
	SaveManager.close_slot()

	print("\n[v3] settings live in the profile")
	ProfileManager.set_setting("music_volume", 35)
	ProfileManager.set_setting("vibration", false)
	ProfileManager.load_profile()
	check(int(ProfileManager.get_setting("music_volume")) == 35 and not bool(ProfileManager.get_setting("vibration")), "settings survive a restart (profile.json)")
	check(int(ProfileManager.DEFAULT_SETTINGS["music_volume"]) == 60 and int(ProfileManager.DEFAULT_SETTINGS["sfx_volume"]) == 80
		and not ProfileManager.DEFAULT_SETTINGS.has("joystick") and not bool(ProfileManager.DEFAULT_SETTINGS["show_fps"]), "setting defaults match the spec")
	# v5: the profile forgets worlds and learns a language.
	check(ProfileManager.language == "", "a new profile has no language chosen yet")
	ProfileManager.set_language("es")
	var old_profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProfileManager.path()))
	check(String(old_profile.get("language", "")) == "es" and not old_profile.has("unlocked_worlds") and not old_profile.has("completed_worlds"),
		"the profile stores the language and no list of worlds")
	old_profile["unlocked_worlds"] = ["green_valley", "desert_oasis"]
	old_profile["completed_worlds"] = ["green_valley"]
	old_profile.erase("language")
	old_profile["settings"]["language"] = "en"
	var pf := FileAccess.open(ProfileManager.path(), FileAccess.WRITE)
	pf.store_string(JSON.stringify(old_profile))
	pf.close()
	ProfileManager.load_profile()
	check(ProfileManager.language == "" and int(ProfileManager.get_setting("music_volume")) == 35 and not bool(ProfileManager.get_setting("vibration"))
		and not ProfileManager.settings.has("language"), "a v4 profile (with world lists, without a language) loads with its settings")
	ProfileManager.save_profile()
	var rewritten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProfileManager.path()))
	check(not rewritten.has("unlocked_worlds") and not rewritten.has("completed_worlds") and rewritten.has("language"), "saving it again drops the world lists")

	print("\n[v3] a v2 save moves into slot 1")
	_wipe_saves()
	var v2 := {"version": 2, "money": 4321, "hearts": 6, "unlocked": ["start", "carrot_field_2"], "upgrades": {"bigger_basket": 1},
		"settings": {"music": false, "sfx": true, "vibration": false}, "saved_at_unix": int(Time.get_unix_time_from_system())}
	var f := FileAccess.open(SaveManager.legacy_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify(v2))
	f.close()
	SaveManager.migrate_legacy()
	var moved := SaveManager.summary(1)
	# v4: the "Field 2" purchase no longer exists, so its $40 comes back.
	check(not moved.is_empty() and int(moved["money"]) == 4321 + 40 and String(moved["farm_name"]) == "A Miña Leira" and not moved.has("world_id")
		and int(moved["play_time_s"]) == 0, "v2 save appears in slot 1 as My Farm in Valverde")
	check(AppearanceData.from_dict(moved["appearance"]).equals(AppearanceData.preset(0)), "migrated farm gets preset 1 as its farmer")
	check(not FileAccess.file_exists(SaveManager.legacy_path()) and FileAccess.file_exists(Config.save_dir + "save_v2_backup.json"), "old file renamed to save_v2_backup.json")
	check(int(ProfileManager.get_setting("music_volume")) == 0 and not bool(ProfileManager.get_setting("vibration")), "v2 settings moved to the profile")
	var home2 := _screen("res://menus/home.tscn")
	await get_tree().process_frame
	check(String(home2.call("notice_text")).begins_with("Your farm is safe in slot 1"), "one-time message on the home screen")
	check(not ProfileManager.notices.has("v2_migrated"), "the message is shown only once")
	home2.get_parent().queue_free()
	check(SaveManager.load_slot(1) and GameState.money == 4321 + 40 and not GameState.is_unlocked(&"carrot_field_2"), "the migrated slot loads (Field 2 refunded)")
	_wipe_saves()
	await get_tree().process_frame


## Play-test bug: on a phone the red Delete button of a farm card played the
## farm. A tap on Delete or Rename asks; a tap elsewhere on the card plays.
## The taps go through the engine's input path, by mouse and by finger (a
## touch screen turns the touch into mouse events, emulate_mouse_from_touch).
func _test_slot_card_taps() -> void:
	print("\n[mobile] save slot cards: Delete and Rename by tap and by touch")
	FitPanel.animate = false
	for n in [1, 2]:
		SaveManager.create_slot(n, "Tap Test Farm %d" % n, AppearanceData.preset(n).to_dict())
		SaveManager.close_slot()
	var slots := _screen("res://menus/save_slots.tscn")
	for i in 4:
		await get_tree().process_frame
	var played: Array = []
	slots.set("play_action", func(n: int) -> void: played.append(n))
	var card: Control = slots.call("card_for", 1)
	for by_touch: bool in [false, true]:
		var how := "touch" if by_touch else "mouse"
		for which in ["Delete", "Rename"]:
			var b := card.find_child(which, true, false) as Control
			await _tap(b.get_global_rect().get_center(), by_touch)
			var dialog: FitPanel = slots.get("_confirm" if which == "Delete" else "_rename")
			check(dialog != null and dialog.is_open() and played.is_empty() and SaveManager.slot_exists(1),
				"%s on a farm card (%s) opens its dialog and does not play the farm" % [which, how])
			if dialog != null:
				dialog.close()
			await get_tree().process_frame
			card = slots.call("card_for", 1)
		# Elsewhere on the card (the farm name) the tap still plays.
		await _tap((card.find_child("FarmName", true, false) as Control).get_global_rect().get_center(), by_touch)
		check(played == [1], "a tap (%s) elsewhere on a farm card plays it, once (%s)" % [how, played])
		played.clear()
		await _tap((card.find_child("Play", true, false) as Control).get_global_rect().get_center(), by_touch)
		check(played == [1], "Play (%s) plays the farm once (%s)" % [how, played])
		played.clear()
	slots.get_parent().queue_free()
	FitPanel.animate = true
	_wipe_saves()
	await get_tree().process_frame


## A tap through the engine's input path: a mouse click, or a finger (the
## touch plus the mouse events the engine makes from it).
func _tap(canvas_pos: Vector2, by_touch: bool) -> void:
	# Input events come in window pixels; the UI is laid out in scaled units.
	var pos := get_tree().root.get_final_transform() * canvas_pos
	for pressed: bool in [true, false]:
		if by_touch:
			var touch := InputEventScreenTouch.new()
			touch.index = 0
			touch.pressed = pressed
			touch.position = pos
			Input.parse_input_event(touch)
		else:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pressed
			ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			ev.position = pos
			ev.global_position = pos
			Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame
	await get_tree().process_frame


func _test_v3_characters() -> void:
	print("\n[v3] characters and outfits")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var look := AppearanceData.random(rng)
	check(AppearanceData.from_dict(JSON.parse_string(JSON.stringify(look.to_dict()))).equals(look), "appearance survives a save round trip")
	check(AppearanceData.PRESETS.size() >= 6, "at least six presets")
	check(AppearanceData.count("body") == 3 and AppearanceData.count("skin") == 8 and AppearanceData.count("face") == 6 and AppearanceData.count("hair") == 7
		and AppearanceData.count("hat") == 6 and AppearanceData.count("top") == 5 and AppearanceData.count("bottom") == 4 and AppearanceData.count("boots") == 3
		and AppearanceData.count("extra") == 4, "every slot has the options from the spec")
	var seen := {}
	var jobs := [&"harvester", &"carrier", &"cashier", &"feeder", &"labourer", &"loader"]
	var complete := true
	for job: StringName in jobs:
		var o := Helper.outfit_for(job)
		complete = complete and o != null and o.hat != "" and o.prop_scene != null and o.badge_icon != null
		if o != null:
			seen["%s|%s" % [o.hat, o.top]] = true
	check(complete, "every job has an outfit with hat, tool and badge icon")
	check(seen.size() == jobs.size(), "no two jobs share hat and top")
	var rig := CharacterRig.new()
	add_child(rig)
	rig.apply(look, Helper.outfit_for(&"labourer"))
	var parts_ok := true
	for part in ["body", "head", "hat_node", "arm_l", "arm_r", "leg_l", "leg_r"]:
		parts_ok = parts_ok and rig.get(part) is Node3D
	check(parts_ok and rig.head.get_node_or_null("Face") != null, "the rig has one node per part and a face")
	var faces := {}
	for e: StringName in FaceKit.EXPRESSIONS:
		faces[FaceKit.texture(0, e).get_image().get_data().hex_encode().hash()] = true
	check(faces.size() == 5, "five different expressions")
	rig.express(&"surprised", 1.0)
	check(rig.current_expression() == &"surprised", "expressions can be flashed")
	rig.play(&"chop")
	check(rig.is_playing(&"chop"), "tool animation plays")
	rig.queue_free()
	var offenders: Array = []
	for dir_path in ["res://scripts/ai", "res://scripts/farm", "res://scripts/buildings", "res://scripts/world", "res://scripts/player", "res://autoload"]:
		var dd := DirAccess.open(dir_path)
		if dd == null:
			continue
		for file in dd.get_files():
			if file.ends_with(".gd"):
				var src := FileAccess.get_file_as_string(dir_path + "/" + file)
				if src.contains("COL_PLAYER ") or src.contains("HELPER_COLORS") or src.contains("CUSTOMER_COLORS") or src.contains("color_variant"):
					offenders.append(file)
	check(offenders.is_empty(), "gameplay code has no character colours %s" % str(offenders))


func _test_v3_in_game() -> void:
	print("\n[v3] in game: HUD, pause menu, hire moment")
	await _fresh()
	var hud := _main.get_node("HUD")
	await get_tree().process_frame
	await get_tree().process_frame
	var rects: Dictionary = hud.call("layout_rects")
	var view := get_viewport().get_visible_rect()
	var names := rects.keys()
	var clean := true
	for i in names.size():
		clean = clean and view.encloses(rects[names[i]])
		for j in range(i + 1, names.size()):
			if (rects[names[i]] as Rect2).intersects(rects[names[j]]):
				clean = false
				print("    overlap: ", names[i], " / ", names[j])
	check(clean, "plank, Menu badge, journal note and toolbar are on screen and do not overlap")
	var screen_center := view.size * 0.5
	var covered := false
	for k in names:
		covered = covered or (rects[k] as Rect2).has_point(screen_center)
	check(not covered, "no HUD element covers the player")
	check(hud.call("journal_open"), "the journal note starts unfolded")
	await get_tree().create_timer(5.6, true, false, true).timeout
	check(not hud.call("journal_open"), "it folds into the notebook icon after 5 s")
	hud.call("open_storage")
	var tap: Tappable = null
	for t in _main.find_children("Tappable", "", true, false):
		if t is Tappable and (t as Tappable).is_visible_in_tree():
			tap = t
			break
	if tap != null:
		hud.call("info_card").open(tap)
		await get_tree().create_timer(0.6, true, false, true).timeout
		var card_rect: Rect2 = hud.call("info_card")._paper.card.get_global_rect()
		# (review of December 2026: the card is in the middle, and the toolbar steps aside while the card is over it)
		check(view.encloses(card_rect) and (not card_rect.intersects(rects["toolbar"]) or not (hud.get("_toolbar") as Control).visible) and not card_rect.intersects(rects["menu"]), "an open info card is on screen, clear of the Menu badge, and the toolbar is not under it (%s: card %s, toolbar %s, menu %s)" % [tap.get_parent().name, card_rect, rects["toolbar"], rects["menu"]])
		hud.call("info_card").close()
	hud.call("open_pause")
	check(get_tree().paused, "the Menu badge pauses the game")
	hud.get("_pause").call("close")
	check(not get_tree().paused, "Resume continues")
	check(_player.model is CharacterRig and (_player.model as CharacterRig).appearance.equals(AppearanceData.from_dict(SaveManager.appearance)), "the player wears the saved look")
	SaveManager.set_appearance(AppearanceData.preset(5).to_dict())
	check((_player.model as CharacterRig).appearance.equals(AppearanceData.preset(5)), "Change outfit updates the player at once")
	# Hire moment: plain clothes, poof, then the work outfit.
	var hired: Helper = null
	var guard := 0
	while hired == null and guard < 40:
		guard += 1
		if not DebugOverlay.unlock_next():
			break
		for h: Helper in get_tree().get_nodes_in_group("helpers"):
			if h.is_being_hired():
				hired = h
	check(hired != null and (hired.model as CharacterRig).outfit == null, "a new helper arrives in plain clothes")
	if hired != null:
		await _sim(Config.HIRE_POOF_TIME + 0.4)
		var o := (hired.model as CharacterRig).outfit
		check(not hired.is_being_hired() and o != null and o.job_id == hired.outfit_id(), "after the poof it wears its job outfit")


# ---------------------------------------------------------------- helpers
func check(cond: bool, what: String) -> void:
	if cond:
		_passed += 1
		print("  PASS  ", what)
	else:
		_failed += 1
		print("  FAIL  ", what)


## A new game. Most tests count money from zero, so the money a farm starts
## with is taken away unless `keep_money` is set (the start-state test).
## Play-test 8: a new farm owns no block and has no customers until its
## tutorial is done. The older tests check the rules from the farm the game
## used to start with (Block 1 owned, with six ripe carrots, customers coming):
## `classic` gives them that. The play-test 8 tests start with `classic` off.
func _fresh(scale: float = 1.0, keep_money: bool = false, classic: bool = true) -> void:
	if _main != null:
		_main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	Engine.time_scale = scale
	GoalTracker.set_process(true)
	GameState.reset_state()
	if not keep_money:
		GameState.money = 0
	if classic:
		GameState.unlocked["block_1"] = true
		GameState.field_state("Block1")["cells"] = CLASSIC_CELLS.duplicate(true)
		GameState.flags["coach_done"] = true
		for g: String in ["unlock_block_1", "counter_planted_3", "counter_stocked_3", "counter_served_1"]:
			GameState.goals_done[g] = true
	await _load_main()


## Review of December 2026: the journal pays a goal as soon as it is met,
## whichever goal it shows. A test that counts money to the dollar while it
## unlocks things stops the journal until the next fresh farm.
func _no_goal_pay() -> void:
	GoalTracker.set_process(false)


## The cells Block 1 had on a new farm before play-test 8 (3 wild, 6 ripe
## carrots); play-test 14: one wild and three ripe big cells (6 carrots).
const CLASSIC_CELLS := [[0, "", 0], [4, "carrot", 3], [4, "carrot", 3], [4, "carrot", 3]]


func _load_main() -> void:
	_main = MAIN.instantiate()
	add_child(_main)
	_player = _main.get_node("Player")
	# Let the navigation mesh bake and sync.
	for i in 6:
		await get_tree().physics_frame


## Waits `seconds` of game time.
func _sim(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


## Play-test 20: waits for the buildings that are going up (BuildLapse) to
## stand: their finished walls and roofs are hidden until the last course.
func _lapse_end(limit: float = 12.0) -> void:
	var waited := 0.0
	while BuildLapse.running > 0 and waited < limit:
		await _sim(0.25)
		waited += 0.25
	await _sim(0.1)


func _teleport(pos: Vector3) -> void:
	_player.auto_move = null
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(pos.x, 0, pos.z)


func _node(path: String) -> Node:
	return _main.get_node(path)


func _unlock_until(id: StringName) -> void:
	for u in GameState.unlock_order:
		if u.id == id:
			return
		GameState.unlock(u.id)


# ---------------------------------------------------------------- unit tests
func _unit_tests() -> void:
	print("\n[unit] money format, upgrade costs, offline clamp")
	check(GameState.format_money(999) == "$999", "format $999")
	check(GameState.format_money(1200) == "$1.2K", "format $1.2K")
	check(GameState.format_money(34500) == "$34.5K", "format $34.5K")
	check(GameState.format_money(1200000) == "$1.2M", "format $1.2M")
	check(GameState.format_money(3400000000) == "$3.4B", "format $3.4B")
	check(GameState.unlock_order.size() >= 20, "unlock table loaded (%d entries)" % GameState.unlock_order.size())
	check(GameState.upgrade_order.size() == 35, "35 upgrades loaded (play-test 25 takes Wide Shelves away; play-test 22 adds Wooden Fences; play-test 4 adds a Faster ... upgrade per workshop, Hardy Seeds, Seed Deals and the Bicycle; play-test 6 the Bakery's two recipes; play-test 19 the Seed Hut's stages) (%d)" % GameState.upgrade_order.size())
	check(GameState.restoration_order.size() == 8 and GameState.vehicles.size() == 3 and GameState.animals.size() == 4,
		"8 restoration projects (the Harbour is back, the Warehouse became hórreos), 3 vehicles and 4 animals loaded")

	# Every upgrade: cost follows base x growth^level (2 s.f.) and the stat moves at once.
	var all_ok := true
	for u in GameState.upgrade_order:
		GameState.reset_state()
		GameState.money = 1 << 50
		if u.requires != &"":
			# v4: the upgrade joins the shop with this unlock.
			if GameState.buy_upgrade(u.id):
				all_ok = false
				print("    sold before it is on offer: ", u.id)
			GameState.unlocked[String(u.requires)] = true
		for need: StringName in u.also_requires:
			GameState.unlocked[String(need)] = true
		# Play-test 19: what a building's stage holds back (tested in
		# playtest19) is let go here: only prices and effects are checked.
		var cap := GameState.cap_upgrade(u)
		if cap != null:
			GameState.upgrades[String(cap.id)] = cap.max_level
		# (play-test 26: the Farm Stand's level waits for the stand's stages,
		# which are unlocks: tested in playtest26)
		if u.cap_stat == "stand_cap":
			for stage_id: String in ["stand_stall", "stand_shop", "stand_store"]:
				GameState.unlocked[stage_id] = true
			GameState.invalidate_stats()
		if not u.material_costs.is_empty():
			# Needs materials as well as money (covered in the storage test).
			if GameState.buy_upgrade(u.id):
				all_ok = false
				print("    bought without materials: ", u.id)
			continue
		# Play-test 12: levels that also take materials (tested in playtest12)
		# refuse without them; here only their prices and effects are checked.
		var mat_levels: Array = u.material_levels
		if not mat_levels.is_empty():
			if _player != null:
				_player.stack.clear()
			if GameState.buy_upgrade(u.id) and not GameState.upgrade_materials(u, 0).is_empty():
				all_ok = false
				print("    bought a level without its materials: ", u.id)
			u.material_levels = []
		for lvl in u.max_level:
			# v4: the first levels have fixed cheap prices, then the last of them grows.
			var early := u.early_costs.size()
			var expected := GameState.round_sig(u.base_cost * pow(u.growth, lvl), 2)
			if early > 0:
				expected = u.early_costs[lvl] if lvl < early else GameState.round_sig(u.early_costs[early - 1] * pow(u.growth, lvl - early + 1), 2)
			var before_money := GameState.money
			var before_stat := GameState.get_stat(u.stat_key)
			if GameState.upgrade_cost(u, lvl) != expected or not GameState.buy_upgrade(u.id):
				all_ok = false
				print("    cost/buy mismatch: ", u.id, " level ", lvl)
				break
			if before_money - GameState.money != expected:
				all_ok = false
			var after_stat := GameState.get_stat(u.stat_key)
			var limited: bool = Config.STAT_LIMITS.has(u.stat_key) and (
				is_equal_approx(after_stat, Config.STAT_LIMITS[u.stat_key][0]) or is_equal_approx(after_stat, Config.STAT_LIMITS[u.stat_key][1]))
			if not is_equal_approx(after_stat - before_stat, u.effect_per_level) and not limited:
				all_ok = false
				print("    stat mismatch: ", u.id, " level ", lvl, " ", before_stat, " -> ", after_stat)
		if GameState.buy_upgrade(u.id):
			all_ok = false   # must refuse above max level
		u.material_levels = mat_levels
	check(all_ok, "every upgrade: cheap first levels then cost x growth^level, stat changes immediately, stops at max")
	GameState.reset_state()
	GameState.money = 1 << 50
	for i in 17:
		GameState.buy_upgrade(&"bigger_basket")
	for i in 10:
		GameState.buy_upgrade(&"running_shoes")
		GameState.buy_upgrade(&"quick_hands")
	check(is_equal_approx(GameState.get_stat("player_capacity"), 44.0), "max capacity is 44 (starts at 10)")
	check(is_equal_approx(GameState.get_stat("player_speed"), 7.5), "max speed is 7.5 m/s (starts at 5.0)")
	check(is_equal_approx(GameState.get_stat("pickup_interval"), 0.08), "min pick-up interval is 0.08 s (play-test 14: calmer, starts at 0.18)")
	GameState.reset_state()

	var cap := GameState.get_stat("offline_cap_hours") * 3600.0
	check(SaveManager.offline_seconds(1000, 900) == 0.0, "offline time ignores clock going backwards")
	check(SaveManager.offline_seconds(1000, 1000 + 86400 * 3) == cap, "offline time capped at %d h" % int(cap / 3600.0))
	check(SaveManager.offline_seconds(1000, 1600) == 600.0, "offline time = now - saved_at")
	var migrated := SaveManager.migrate({"version": 0, "money": 5})
	check(int(migrated["version"]) == Config.SAVE_VERSION, "old save migrates to current version")


# ---------------------------------------------------------------- acceptance
func _test_first_loop() -> void:
	print("\n[accept] fresh save: harvest, stock, serve, collect within 30 s; stack <= capacity; MAX")
	await _fresh(2.0)
	var bot := FarmBot.new()
	bot.main = _main
	bot.player = _player
	add_child(bot)
	var cap := int(GameState.get_stat("player_capacity"))
	var over := false
	var elapsed := 0.0
	var earned_at := -1.0
	var field: Field = _node("World/Fields/Block1")
	var min_ripe := 16
	while elapsed < 30.0:
		await _sim(0.25)
		elapsed += 0.25
		if _player.stack.total() > cap:
			over = true
		min_ripe = mini(min_ripe, field.ripe_count(&"carrot"))
		if earned_at < 0.0 and GameState.money > 0:     # _fresh starts tests at $0
			earned_at = elapsed
	bot.queue_free()
	check(earned_at > 0.0, "cash collected from a served customer after %.1f s (limit 30 s)" % earned_at)
	check(not over, "stack never exceeded capacity (%d)" % cap)
	check(min_ripe < 6, "walking over ripe cells harvested them")
	_player.auto_move = null
	while not _player.stack.is_full():
		_player.stack.push(&"carrot")
	await _sim(0.3)
	check(_player.stack.total() == cap and _player.stack._max_label.visible, "FULL stamp shown on a full stack")


func _test_mixed_delivery() -> void:
	print("\n[accept] mixed stack: a target only takes what it accepts")
	await _fresh(2.0)
	var shelf: Shelf = _node("World/FarmStand/ShelfCarrot")
	for id: StringName in [&"carrot", &"corn", &"carrot", &"tomato", &"carrot"]:
		_player.stack.push(id)
	_teleport(shelf.to_global(Vector3(0, 0, -1.3)))
	await _sim(1.5)
	check(shelf.count(&"carrot") == 3 and shelf.total() == 3, "shelf received the 3 carrots only")
	check(_player.stack.count(&"corn") == 1 and _player.stack.count(&"tomato") == 1 and _player.stack.total() == 2,
		"corn and tomato stayed on the stack")
	# Target full: transfer pauses and nothing is lost.
	_player.stack.clear()
	while shelf.total() < shelf.get_capacity() - 3:
		shelf.push(&"carrot")
	for i in 4:
		_player.stack.push(&"carrot")
	await _sim(1.5)
	check(shelf.total() == shelf.get_capacity() and _player.stack.total() == 1, "full shelf pauses the transfer (%d/%d on shelf, 1 kept)" % [shelf.total(), shelf.get_capacity()])


func _test_checkout_rules() -> void:
	print("\n[accept] customers: served only when attended; leave after 30 s at an empty shelf")
	await _fresh(4.0)
	var state := {"unhappy": 0, "happy": 0}
	var on_left := func(happy: bool) -> void:
		state["happy" if happy else "unhappy"] += 1
	EventBus.customer_left.connect(on_left)
	_teleport(AWAY)
	# Arrivals and patience follow the busy level earlier tests left behind:
	# wait for the first one to give up rather than a fixed time.
	var waited := 0.0
	while state["unhappy"] == 0 and waited < 90.0:
		await _sim(5.0)
		waited += 5.0
	check(state["unhappy"] >= 1, "customer left unhappy after waiting at an empty shelf (after %.0f s)" % waited)
	check(GameState.cash_pad_value == 0 and state["happy"] == 0, "nothing was sold")
	var shelf: Shelf = _node("World/FarmStand/ShelfCarrot")
	var checkout: Checkout = _node("World/FarmStand/Checkout")
	for i in 8:
		shelf.push(&"carrot")
	await _sim(22.0)
	check(not checkout.queue.is_empty() and GameState.cash_pad_value == 0, "customers queue unserved while nobody is at the checkout")
	_teleport(checkout.to_global(Vector3(0, 0, -1.3)))
	await _sim(4.0)
	# v4: the cash pad is within reach of the till, so the money is collected at once.
	check(GameState.money + GameState.cash_pad_value > 0 and state["happy"] >= 1, "served as soon as the player stands in the checkout zone")
	EventBus.customer_left.disconnect(on_left)


func _test_partial_payment() -> void:
	print("\n[accept] unlock pads keep partial payments (leaving the pad and save/load)")
	await _fresh(1.0)
	_no_goal_pay()
	var pad: UnlockPad = _node("World/Pads/Pad_block_2")
	var u: UnlockData = GameState.unlocks[&"block_2"]
	var price := u.money_cost
	var part := price / 2      # v4: prices come from the pacing plan
	GameState.money = part
	_teleport(pad.global_position)
	await _sim(3.0)
	check(GameState.money == 0 and GameState.remaining_cost(u) == price - part, "drained $%d of $%d, tag shows $%d left" % [part, price, price - part])
	check(not GameState.is_unlocked(&"block_2"), "not unlocked yet")
	_teleport(AWAY)
	GameState.add_money(100)
	await _sim(1.0)
	check(GameState.remaining_cost(u) == price - part and GameState.money == 100, "leaving the pad stops the drain and keeps the payment")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.build_save()))
	_main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	SaveManager.apply_save(snapshot, false)
	await _load_main()
	check(GameState.remaining_cost(u) == price - part, "partial payment restored from the save")
	pad = _node("World/Pads/Pad_block_2")
	_teleport(pad.global_position)
	await _sim(3.0)
	check(GameState.is_unlocked(&"block_2") and GameState.money == 100 - (price - part), "paying the rest unlocks it for exactly $%d more" % (price - part))
	check((_node("World/Fields/Block2") as Node3D).is_visible_in_tree(), "the bought block appears")
	# Walking across a pad must not spend money.
	GameState.money = 1000
	var hut_pad: UnlockPad = _node("World/Pads/Pad_block_3")
	_teleport(hut_pad.global_position + Vector3(-3, 0, 0))
	_player.auto_move = hut_pad.global_position + Vector3(4, 0, 0)
	await _sim(2.0)
	_player.auto_move = null
	check(GameState.money == 1000, "walking across a pad spends nothing")


func _test_build_site() -> void:
	print("\n[accept] build sites take only their listed materials and complete when all counts are met")
	await _fresh(1.0)
	_unlock_until(&"hay_baler")
	GameState.complete_restoration(&"old_barn")
	await _sim(0.5)
	var pad: UnlockPad = _node("World/Pads/Pad_hay_baler")
	check(pad.is_shown(), "build site pad is visible")
	var u: UnlockData = GameState.unlocks[&"hay_baler"]
	var need := int(u.material_costs["plank"])
	GameState.money = 1 << 30
	for i in 17:
		GameState.buy_upgrade(&"bigger_basket")
	GameState.money = u.money_cost
	for i in need - 4:
		_player.stack.push(&"plank")
	for i in 3:
		_player.stack.push(&"corn")
	_teleport(pad.global_position)
	await _sim(4.0)
	check(not GameState.is_unlocked(&"hay_baler"), "money alone does not complete it")
	check(GameState.material_delivered(u, &"plank") == need - 4 and _player.stack.count(&"corn") == 3, "took %d planks, left the corn" % (need - 4))
	for i in 5:
		_player.stack.push(&"plank")
	# (play-test 20: every building takes wood and stone)
	for key in u.material_costs:
		if String(key) != "plank":
			for i in int(u.material_costs[key]):
				_player.stack.push(StringName(key))
	await _sim(4.0)
	check(GameState.is_unlocked(&"hay_baler"), "completed once %d planks, the stone and $%d were delivered" % [need, u.money_cost])
	check(_player.stack.count(&"plank") == 1 and _player.stack.count(&"corn") >= 3, "surplus plank and the corn were not taken")


func _test_data_driven() -> void:
	print("\n[accept] numbers come from data resources")
	var carrot: ItemData = load("res://data/items/carrot.tres")
	var old_price := carrot.base_price
	carrot.base_price = 7
	check(GameState.price_of(&"carrot") == int(round(7 * GameState.get_stat("price_mult"))), "changing base_price on carrot.tres changes the sale price ($%d, x%.2f price, star %d)" % [GameState.price_of(&"carrot"), GameState.get_stat("price_mult"), GameState.star_level(&"carrot")])
	carrot.base_price = old_price
	var crop: CropData = load("res://worlds/green_valley/data/crops/carrot.tres")
	check(is_equal_approx(crop.grow_time_s, 7.0) and GameState.crops[&"carrot"] == crop, "fields read grow time from the crop resource")


func _test_full_sequence_and_helpers() -> void:
	print("\n[accept] x20: whole unlock sequence via the debug tools, then helpers run 10 minutes unattended")
	await _fresh(20.0)
	_teleport(AWAY)
	var steps := 0
	while DebugOverlay.unlock_next():
		steps += 1
		await _sim(3.0)
	check(GameState.all_unlocked(), "all %d unlocks completed one by one" % steps)
	var helpers := get_tree().get_nodes_in_group("helpers")
	check(helpers.size() == 19, "19 helpers hired (%d): play-test 25 makes field hands of the harvesters and gardeners, labourers of the yard workers" % helpers.size())
	check(GameState.restoration_order.all(func(r: RestorationData) -> bool: return GameState.restoration_done(r.id)), "all 8 restoration projects completed")
	var hidden: Array = []
	for path in _main.gated:
		if not (_node(String(path)) as Node3D).is_visible_in_tree():
			hidden.append(String(path))
	check(hidden.is_empty(), "every gated object appeared (hidden: %s)" % str(hidden))
	GameState.add_hearts(50)
	# Play-test 4: new blocks are wild ground until the farmer plants them; plant
	# every crop on two blocks, as a player this far along would have (gardeners
	# then keep the cells going).
	var crops: Array = [&"carrot", &"corn", &"tomato", &"potato", &"kale"]
	var fields := Field.owned(get_tree())
	for k in fields.size():
		var f: Field = fields[k]
		for i in f.cell_count():
			if f.cell_state(i) == Field.WILD:
				f.dig(i)
			f.compost(i)
			# (play-test 8: every block grows its own crop)
			f.plant(i, f.block_crop() if f.block_crop() != &"" else crops[k % crops.size()])
	# Stock for the dynamic helpers that have no automatic supply line.
	for k in 4:
		var id: StringName = [&"log", &"plank", &"stone", &"brick"][k]
		for i in 30:
			(_node("World/Storage/Horreo%d" % (k + 1)) as Horreo).push(id)
	GameState.add_money(123456)
	# (play-test 25: every shelf at its third size; Wide Shelves is gone)
	for s3: Shelf in get_tree().get_nodes_in_group("shelves"):
		GameState.shelf_levels[String(s3.item.id)] = 3
	for i in 3:
		GameState.buy_upgrade(&"bigger_sign")
	# A farm this far along has spent on its helpers too.
	GameState.add_money(2000000)
	for h: Helper in helpers:
		for i in Config.HELPER_LEVEL_MAX:
			GameState.upgrade_helper(String(h.name))
	# The cargo ship's big random orders can take a whole product line's scarce
	# input (milk for the Dairy); this check is about helpers, so it stays docked.
	(_node("World/Orders/ShipBay") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var worst_move := 0.0
	var elapsed := 0.0
	# Orders are random: one can ask for something the farm barely makes
	# (wool from unhappy sheep), so track every vehicle that left with cargo.
	var departures: Array = []
	var with_cargo := [0]
	var on_finish := func(vehicle_id: StringName, completed: bool) -> void:
		var st: Dictionary = GameState.orders.get(String(vehicle_id), {})
		var loaded: Dictionary = st.get("loaded", {})
		if not loaded.is_empty():
			with_cargo[0] += 1
		departures.append("%s %s: loaded %s of %s" % [vehicle_id, "done" if completed else "expired", str(loaded), str(st.get("items", {}))])
	EventBus.order_finished.connect(on_finish)
	while elapsed < 600.0:
		await _sim(5.0)
		elapsed += 5.0
		for h: Helper in helpers:
			if h.state == Helper.State.MOVE_TO_SOURCE or h.state == Helper.State.MOVE_TO_TARGET:
				worst_move = maxf(worst_move, h.state_time)
	var idle: Array = []
	var by_job := {}
	for k in Helper.Job.size():
		by_job[k] = 0
	for h: Helper in helpers:
		# The builder has nothing left to build once everything is restored.
		# The Loom's runner waits for cloth: sheep share the baler's hay with the cows
		# and usually need the player's help (see the pens check below).
		# Play-test 3: the Dairy's runner has the same wait when the cows got no hay
		# (the Dairy made no cheese at all): that is the hay supply, not the runner.
		var no_cheese := h.name == &"RunnerDairy" and int(GameState.produced_total.get("cheese", 0)) == 0
		if h.loops_done == 0 and h.job != Helper.Job.LABOURER and h.name != &"RunnerLoom" and not no_cheese:
			idle.append(h.name)
		by_job[h.job] += h.loops_done
	check(by_job[3] > 0 and by_job[4] > 0 and by_job[6] > 0, "v2 helpers worked unattended: feeders (%d loops), gatherers (%d), loader (%d)" % [by_job[3], by_job[4], by_job[6]])
	var pens_ok := true
	for pen: AnimalPen in get_tree().get_nodes_in_group("pens"):
		print("    %s: happiness %d%%, feed %d, water %d, product %d" % [pen.name, int(pen.happiness() * 100.0), pen.feed.total(), pen.water.total(), pen.product.total()])
		# Sheep share the baler's hay with the cows and usually need the player's help.
		if GameState.produced_total.get(String(pen.data.product.id), 0) == 0 and pen.data.id != &"sheep":
			pens_ok = false
	print("    produced: ", GameState.produced_total)
	check(pens_ok, "chickens, cows and pigs produced while the farm ran itself")
	EventBus.order_finished.disconnect(on_finish)
	for d: String in departures:
		print("    order ", d)
	var completed := 0
	for key in ["orders_pickup", "orders_van"]:
		completed += int(GameState.counters.get(key, 0))
	# v5 (6.2): an order the Farm Director holds does not expire, so cargo
	# that is on a waiting vehicle counts too.
	for key: String in GameState.orders:
		if not ((GameState.orders[key] as Dictionary).get("loaded", {}) as Dictionary).is_empty():
			with_cargo[0] += 1
	check(with_cargo[0] > 0, "the loader filled vehicles alone (%d left with cargo, %d orders completed)" % [with_cargo[0], completed])
	check(by_job[0] > 0 and by_job[1] > 0 and by_job[2] > 0, "harvesters (%d loops), carriers (%d loops) and the cashier all worked" % [by_job[0], by_job[1]])
	check(idle.is_empty(), "every helper completed its job loop (idle: %s)" % str(idle))
	check(worst_move < 60.0, "no helper stuck while walking (longest walk %.0f s)" % worst_move)
	var stuck_customers := 0
	for c: Customer in get_tree().get_nodes_in_group("customers"):
		if c.global_position.y != 0.0:
			stuck_customers += 1
	check(stuck_customers == 0 and GameState.cash_pad_value > 0, "customers kept buying ($%d waiting on the cash pad)" % GameState.cash_pad_value)
	var sold_out := 0
	for s: Shelf in get_tree().get_nodes_in_group("shelves"):
		if s.total() == 0:
			sold_out += 1
	print("    shelves empty at the end: %d / 18, automated income %.1f $/s" % [sold_out, GameState.automated_income_per_second()])
	check(GameState.automated_income_per_second() > 0.0, "automated income is being tracked")
	for b: ProcessingBuilding in get_tree().get_nodes_in_group("buildings"):
		# These have a full helper/conveyor supply line; the rest need the player.
		if b.name in ["StoneMill", "SauceKitchen", "Bakery", "CaldoPot", "Sawmill", "Well", "HayBaler", "EggPacker"]:
			check(b.cycles_done > 0, "%s processed %d cycles" % [b.name, b.cycles_done])
		else:
			print("    %s processed %d cycles (player-fed)" % [b.name, b.cycles_done])

	print("\n[accept] close and reopen: money, unlocks, upgrades, containers restored; offline earnings capped")
	Engine.time_scale = 1.0
	# (the gardeners may be between two plantings of Block 1 right now: one
	# cell is planted for the growing-cells check below)
	var b1_now: Field = _node("World/Fields/Block1")
	if b1_now.count_state(Field.GROWING) + b1_now.ripe_count(&"") == 0:
		for i in b1_now.cell_count():
			b1_now.dig(i)
			b1_now.compost(i)
			if b1_now.plant(i, &"carrot"):
				break
	SaveManager.save_game()
	var money := GameState.money
	var unlocked := GameState.unlocked.size()
	var upgrades := GameState.upgrades.duplicate()
	var cash := GameState.cash_pad_value
	var containers := GameState.collect_containers()
	var rate := GameState.automated_income_per_second()
	var b1_was: Field = _node("World/Fields/Block1")
	var b1_live := b1_was.count_state(Field.GROWING) + b1_was.ripe_count(&"")
	_main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	# Pretend the game was closed ten hours ago.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.slot_path(1)))
	data["saved_at_unix"] = int(Time.get_unix_time_from_system()) - 36000
	var f := FileAccess.open(SaveManager.slot_path(1), FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	SaveManager.load_game()
	_main = MAIN.instantiate()
	add_child(_main)
	var restored := GameState.collect_containers()   # before anything moves
	_player = _main.get_node("Player")
	for i in 6:
		await get_tree().physics_frame
	check(GameState.money == money and GameState.cash_pad_value == cash, "money ($%d) and cash pad ($%d) restored" % [money, cash])
	check(GameState.unlocked.size() == unlocked and GameState.all_unlocked(), "unlocks restored")
	check(GameState.upgrades == upgrades, "upgrade levels restored")
	check(not containers.is_empty() and JSON.stringify(restored, "", true) == JSON.stringify(containers, "", true), "contents of %d containers restored" % containers.size())
	var cap_seconds := GameState.get_stat("offline_cap_hours") * 3600.0
	# The rate is re-measured from the restored income history.
	rate = GameState.automated_income_per_second()
	# v5 (8.4): the Farmhouse porch raises it.
	var expected := int(Config.OFFLINE_RATE * rate * cap_seconds * GameState.get_stat("offline_mult"))
	# Play-test 8: Night Shift caps the money too.
	expected = mini(expected, SaveManager.offline_money_cap())
	check(GameState.pending_offline_seconds == cap_seconds, "offline time capped at %.0f h" % (cap_seconds / 3600.0))
	check(GameState.pending_offline_earnings > 0 and absi(GameState.pending_offline_earnings - expected) <= maxi(2, expected / 50),
		"offline earnings = 50%% of automated income x capped time ($%d)" % GameState.pending_offline_earnings)
	check((_node("HUD") as CanvasLayer).get("_welcome").visible, "Welcome back popup is shown")
	var block1: Field = _node("World/Fields/Block1")
	check(b1_live >= 1 and block1.count_state(Field.GROWING) == 0 and block1.ripe_count(&"") >= b1_live,
		"growing cells load ripe (%d ripe, %d planted when saved)" % [block1.ripe_count(&""), b1_live])


func _test_god_mode() -> void:
	print("\n[test option] god mode")
	GameState.reset_state()
	GameState.money = 250
	GameState.hearts = 3
	GameState.set_god_mode(true)
	check(GameState.money == Config.GOD_MODE_MONEY and GameState.hearts == Config.GOD_MODE_HEARTS, "wallet and hearts are filled")
	var bought := 0
	for u in GameState.upgrade_order:
		while GameState.buy_upgrade(u.id):
			bought += 1
	var total_levels := 0
	for u in GameState.upgrade_order:
		total_levels += u.max_level
	check(bought == total_levels and GameState.money == Config.GOD_MODE_MONEY, "every upgrade bought to max (%d levels, material upgrades included), wallet still full" % bought)
	GameState.pay_into(GameState.unlocks[&"block_2"], 10)
	GameState.add_hearts(-5)
	check(GameState.money == Config.GOD_MODE_MONEY and GameState.hearts == Config.GOD_MODE_HEARTS, "paying money or hearts does not empty them")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.build_save()))
	SaveManager.apply_save(snapshot, false)
	check(GameState.is_god_mode() and GameState.money == Config.GOD_MODE_MONEY, "option survives save/load")
	GameState.set_god_mode(false)
	check(GameState.money == 250 and GameState.hearts == 3 and not GameState.is_god_mode(), "turning it off restores the real balance ($250, 3 hearts)")
	var old := {"version": 2, "money": 9, "settings": {"unlimited_money": true, "money_before_unlimited": 77}}
	SaveManager.apply_save(SaveManager.migrate(old), false)
	check(GameState.is_god_mode() and not GameState.settings.has("unlimited_money"), "a save with the old Unlimited money option loads in god mode")
	GameState.set_god_mode(false)
	check(GameState.money == 77, "and gives back the balance it remembered ($77)")

	# Standing on pads and sites is enough: they supply their own materials.
	await _fresh(1.0)
	GameState.set_god_mode(true)
	_unlock_until(&"hay_baler")
	GameState.complete_restoration(&"old_barn")
	await _sim(0.5)
	var pad: UnlockPad = _node("World/Pads/Pad_hay_baler")
	_teleport(pad.global_position)
	await _sim(3.5)
	check(GameState.is_unlocked(&"hay_baler"), "a build site completes with an empty stack (planks supplied)")
	GameState.unlock(&"gate_woodlot")
	await _sim(0.5)
	var site: RestorationSite = _node("World/Sites/SiteSawmill")
	_teleport((site.get("_pad") as Node3D).global_position)
	await _sim(9.0)
	check(GameState.restoration_done(&"sawmill") and _player.stack.count(&"log") == 0,
		"a restoration completes by standing on it with nothing in hand (logs and stone supplied, $1,500 paid)")
	GameState.complete_restoration(&"old_barn")
	GameState.complete_restoration(&"river_bridge")
	GameState.complete_restoration(&"farmhouse")
	GameState.complete_restoration(&"windmill")      # v5: the station is the last project
	await _sim(0.3)
	var station: RestorationSite = _node("World/Sites/SiteTrainStation")
	_teleport((station.get("_pad") as Node3D).global_position)
	await _sim(15.0)
	check(GameState.restoration_done(&"train_station"), "even the 15-heart Train Station is built by standing on it")
	_teleport(AWAY)
	var steps := 0
	while DebugOverlay.unlock_next() and steps < 900:
		steps += 1
	check(GameState.all_unlocked(), "everything can be unlocked in god mode")
	GameState.set_god_mode(false)
	GameState.reset_state()


func _test_corrupt_save() -> void:
	print("\n[accept] corrupted save is backed up and a new game starts")
	_main.queue_free()
	await get_tree().process_frame
	var f := FileAccess.open(SaveManager.slot_path(1), FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	SaveManager.load_game()
	check(GameState.money == GameState.starting_money() and not GameState.is_unlocked(&"block_1"), "new game started")
	var bak := SaveManager.slots_dir() + "slot_1.bak.json"
	check(FileAccess.file_exists(bak), "broken file copied to slot_1.bak.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bak))
	SaveManager.current_slot = 1
	_main = null


# ---------------------------------------------------------------- v2 acceptance
func _grow_basket(levels: int) -> void:
	var keep := GameState.money
	GameState.money = 1 << 40
	for i in levels:
		GameState.buy_upgrade(&"bigger_basket")
	GameState.money = keep


func _test_v2_bin_storage_cards() -> void:
	print("\n[v2] compost bin, storage shed, info cards")
	await _fresh(1.0)
	_no_goal_pay()
	var bin: DisposalBin = _node("World/Bins/BinFarmEast")
	GameState.money = 0
	for i in 6:
		_player.stack.push(&"carrot")
	_teleport((bin.get("_area") as Area3D).global_position)
	await _sim(0.3)
	check(_player.stack.total() == 6, "nothing is dumped while the bar first runs round the pad")
	await _sim(2.0)
	check(_player.stack.total() == 0 and bin.dumped_total == 6, "the whole stack is dumped (6 items)")
	check(GameState.money == 2, "20%% of the value is paid back ($%d for 6 carrots)" % GameState.money)
	# Play-test 4: scraps are the fields' compost, so a bin makes them from the start.
	check(bin.get_source_container(&"scraps") != null and bin.scraps.count(&"scraps") >= 3, "every 2 dumped items make 1 Scraps, pigs or not (%d)" % bin.scraps.count(&"scraps"))

	# Play-test 3: hórreos. One kind of item each; push in at the north pad,
	# pull out at the south pad; an empty one takes anything.
	GameState.unlock(&"horreo_1")
	await _sim(0.3)
	var hor: Horreo = _node("World/Storage/Horreo1")
	check(hor.is_visible_in_tree() and not (_node("World/Storage/Horreo2") as Node3D).is_visible_in_tree(), "the first hórreo is built, the second is not")
	_teleport(AWAY)
	await _sim(0.3)
	for i in 3:
		_player.stack.push(&"carrot")
	for i in 5:
		_player.stack.push(&"corn")
	_teleport(hor.push_zone.global_position)
	await _sim(1.5)
	check(hor.count(&"corn") == 5 and hor.item_id() == &"corn", "the push pad stores the top item's kind (corn)")
	check(_player.stack.count(&"carrot") == 3 and hor.count(&"carrot") == 0, "a hórreo holding corn refuses carrots")
	_teleport(AWAY)
	await _sim(0.3)
	_player.stack.clear()
	_teleport(hor.pull_zone.global_position)
	await _sim(2.0)
	check(_player.stack.count(&"corn") == 5 and hor.total() == 0, "the pull pad moves the items onto the stack")
	_teleport(AWAY)
	await _sim(0.3)
	check(hor.item_id() == &"" and hor.has_space_for(&"carrot"), "an empty hórreo takes anything again")
	_player.stack.clear()
	for i in 3:
		_player.stack.push(&"carrot")
	_teleport(hor.pull_zone.global_position)
	await _sim(1.0)
	check(_player.stack.count(&"carrot") == 3 and hor.total() == 0, "the pull pad never stores anything")
	_teleport(AWAY)
	await _sim(0.3)
	_player.stack.clear()
	for i in Config.HORREO_CAPACITY + 10:
		if hor.has_space_for(&"carrot"):
			hor.push(&"carrot")
	check(hor.count(&"carrot") == Config.HORREO_CAPACITY and not hor.has_space_for(&"carrot"), "a hórreo holds %d of its item" % Config.HORREO_CAPACITY)
	check(Horreo.best_for(get_tree(), &"carrot") == null, "with the only hórreo full, carrots have nowhere to go")
	GameState.unlock(&"horreo_2")
	await _sim(0.3)
	var hor2: Horreo = _node("World/Storage/Horreo2")
	check(Horreo.best_for(get_tree(), &"carrot") == hor2, "carrots overflow into the empty second hórreo")
	hor2.push(&"stone")
	check(Horreo.best_for(get_tree(), &"stone") == hor2 and Horreo.best_for(get_tree(), &"brick") == null, "materials go to the hórreo that holds them; no room for a third kind")
	hor.clear()
	hor2.clear()
	# Material-cost upgrade: needs the planks (carried or stored).
	GameState.money = 50000
	var barrow: UpgradeData = GameState.upgrade_defs[&"wheelbarrow"]
	if barrow.requires != &"":
		GameState.unlocked[String(barrow.requires)] = true     # v4: in the shop once this is owned
	check(not GameState.buy_upgrade(&"wheelbarrow"), "Wheelbarrow cannot be bought without 30 planks")
	for i in 30:
		hor.push(&"plank")
	var cap_before := _player.stack.get_capacity()
	check(GameState.buy_upgrade(&"wheelbarrow") and hor.count(&"plank") == 0 and GameState.vehicle() == &"wheelbarrow" and _player.stack.get_capacity() == cap_before + 40,
		"Wheelbarrow takes 30 planks from storage; pushing it adds 40 capacity")
	GameState.set_vehicle(&"")

	# Info cards.
	var hud := _node("HUD")
	var cam := get_viewport().get_camera_3d()
	var missing: Array = []
	var seen := 0
	for t: Tappable in _main.find_children("*", "Tappable", true, false):
		var d := t.info()
		seen += 1
		if String(d.get("title", "")) == "" or not d.has("rows"):
			missing.append(str(t.get_path()))
	check(seen > 80 and missing.is_empty(), "all %d tappable objects describe themselves (missing: %s)" % [seen, str(missing.slice(0, 4))])
	_teleport(AWAY)
	await _sim(1.0)
	var field: Node3D = _node("World/Fields/Block1")
	var before := _player.global_position
	var hit: Tappable = hud.call("tap", cam.unproject_position(field.global_position + Vector3(0, 0.3, 0)))
	await _sim(0.4)
	var card: InfoCard = hud.call("info_card")
	check(hit != null and hit.get_parent() == field and card.is_open(), "tapping a farm block opens its info card")
	check(_player.global_position.distance_to(before) < 0.01, "the tap did not move the player")
	GameState.joystick_vector = Vector2(1, 0)
	await _sim(0.4)
	GameState.joystick_vector = Vector2.ZERO
	check(not card.is_open(), "moving the joystick closes the card")


func _test_v2_gather_and_restore() -> void:
	print("\n[v2] woodlot, restoration stages, builder")
	await _fresh(1.0)
	_no_goal_pay()
	_grow_basket(12)       # capacity 30
	var site: RestorationSite = _node("World/Sites/SiteSawmill")
	check(not site.is_active(), "the sawmill ruin waits until the Woodlot is open")
	GameState.unlock(&"gate_woodlot")
	await _sim(0.5)
	var area: GatherArea = _node("World/Gather/Woodlot")
	var tree := Vector3(area.points[0].x, 0, area.points[0].y)
	_teleport(tree + Vector3(1.1, 0, 0))
	await _sim(1.0)
	var early := _player.stack.count(&"log")
	await _sim(1.5)
	check(early >= 2 and early < 4 and _player.stack.count(&"log") == 4, "a tree gives 1 log per 0.35 s, 4 in total (%d after 1 s)" % early)
	check(area.ready_count() == 11, "the chopped tree is a stump (11 of 12 left)")
	Engine.time_scale = 10.0
	await _sim(32.0)
	Engine.time_scale = 1.0
	check(area.ready_count() == 11 and _player.stack.count(&"log") == 8, "it regrew after 30 s and was chopped again")
	_teleport(AWAY)
	await _sim(0.3)
	while _player.stack.total() > 0:
		_player.stack.pop_matching(func(_x: StringName) -> bool: return true)

	# Play-test 20: no rubble to clear. Stage 1 of 2 asks for its logs and
	# stone at once, and the ruin is what the shack goes up on.
	var pad: Node3D = site.get("_pad")
	check(site.stage() == 1 and site.total_stages() == 2 and site.ruin_shown(), "the site starts at stage 1 of 2, its ruin standing: no rubble to clear")
	for i in 3:
		_player.stack.push(&"log")
	_teleport(pad.global_position)
	await _sim(3.0)
	check(site.stage() == 1 and _player.stack.total() == 0, "standing on the pad hands over what it asks for, and pays nothing back")
	var delivered := int(site.state()["mats"].get("log", 0))
	check(delivered == 3 and int(site.get("_shown")) >= 1, "delivered logs make pieces of the building appear (%d logs, %d pieces)" % [delivered, int(site.get("_shown"))])
	for i in 5:
		_player.stack.push(&"log")
	for i in int((site.data.stages[0] as Dictionary)["materials"].get("stone", 0)):
		_player.stack.push(&"stone")
	await _sim(4.5)
	var shown := int(site.get("_shown"))
	check(int(site.state()["mats"].get("log", 0)) == 8 and shown >= 5 and shown < 10, "8 of 12 logs and the stone: %d of 10 pieces stand" % shown)
	# Save and load in the middle of a stage.
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.build_save()))
	_main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	SaveManager.apply_save(snapshot, false)
	await _load_main()
	site = _node("World/Sites/SiteSawmill")
	check(site.stage() == 1 and int(site.state()["mats"].get("log", 0)) == 8 and int(site.get("_shown")) == shown, "stage and progress restored from the save")
	for i in 4:
		_player.stack.push(&"log")
	_player.stack.push(&"carrot")
	var sawmill_money := int((site.data.stages[1] as Dictionary).get("money", 0))    # v4: from the pacing plan
	GameState.money = sawmill_money + 500
	_teleport((site.get("_pad") as Node3D).global_position)
	await _sim(2.5)
	check(site.stage() == 2 and _player.stack.count(&"carrot") == 1, "stage 2 of 2 reached; unrelated items stay on the stack")
	await _sim(7.0)
	check(GameState.restoration_done(&"sawmill") and GameState.money == 500, "paying $%d finishes the Sawmill shack" % sawmill_money)
	await _sim(0.5)
	check((_node("World/Buildings/Sawmill") as Node3D).is_visible_in_tree(), "its effect applies: the Sawmill works")
	var mill: ProcessingBuilding = _node("World/Buildings/Sawmill")
	mill.trays[&"log"].push(&"log")
	await _sim(4.0 * 1.75 + 1.0)      # play-test 4: workshops are 1.75x slower
	check(mill.outputs[&"plank"].count(&"plank") == 2, "1 log becomes 2 planks")
	check(not (_node("World/Zones/GateBarnyard") as ZoneGate).is_open, "the Barnyard is still closed")
	GameState.complete_restoration(&"old_barn")
	await _sim(0.5)
	check((_node("World/Zones/GateBarnyard") as ZoneGate).is_open and (_node("World/Buildings/Well") as Node3D).is_visible_in_tree(), "restoring the Old Barn opens the Barnyard")

	# Builder: carries materials from a crate to the active site on its own.
	GameState.unlock(&"helper_hut")
	GameState.unlock(&"block_2")
	GameState.unlock(&"seeds_corn")
	GameState.unlock(&"gate_quarry")
	GameState.unlock(&"horreo_1")
	GameState.unlock(&"labourer_1")
	var bridge: RestorationSite = _node("World/Sites/SiteRiverBridge")
	bridge.finish_stage()
	var kiln: RestorationSite = _node("World/Sites/SiteKiln")
	kiln.finish_stage()
	await _sim(0.3)
	# v5: there are no crates; the builder takes materials from storage (a hórreo).
	for i in 12:
		(_node("World/Storage/Horreo1") as Horreo).push(&"stone")
	Engine.time_scale = 10.0
	await _sim(200.0)      # v5: storage is a long walk from the kiln
	Engine.time_scale = 1.0
	var hauled := int(kiln.state()["mats"].get("stone", 0))
	check(hauled >= 8 or kiln.stage() >= 2, "the labourer hauled stone to the kiln site (%d delivered, stage %d)" % [hauled, kiln.stage() + 1])


func _test_v2_animals() -> void:
	print("\n[v2] animals")
	await _fresh(1.0)
	GameState.complete_restoration(&"old_barn")
	GameState.unlock(&"chicken_pen")
	await _sim(0.5)
	var pen: AnimalPen = _node("World/Pens/ChickenPen")
	check(pen.is_visible_in_tree() and pen.animal_count() == 3, "the coop starts with 3 chickens")
	for i in 10:
		pen.feed.push(&"corn")
	await _sim(9.0)
	check(pen.product.total() == 0 and pen.feed.total() == 10, "no water: nothing is produced, no feed is eaten")
	for i in 10:
		pen.water.push(&"water")
	await _sim(8.5)
	var eggs := pen.product.total()
	check(eggs == 3 and pen.feed.total() == 7 and pen.water.total() == 7, "3 chickens laid 3 eggs in one cycle, using 1 corn + 1 water each (%d eggs)" % eggs)
	GameState.unlock(&"chicken_extra_1")
	await _sim(0.2)
	check(pen.animal_count() == 4, "the extra-animal pad adds a chicken")
	while pen.product.has_space_for(&"egg"):
		pen.product.push(&"egg")
	var feed_before := pen.feed.total()
	await _sim(9.0)
	check(pen.feed.total() == feed_before, "production pauses while the product spot is full")
	var buckets: Array = []
	for i in int(Config.HAPPINESS_WINDOW / Config.HAPPINESS_BUCKET):
		buckets.append(1.0)
	GameState.pens[pen.pen_id()] = {"buckets": buckets, "heart_t": Config.HEART_INTERVAL - 0.5}
	var hearts := GameState.hearts
	await _sim(1.0)
	check(pen.is_happy() and GameState.hearts == hearts + 1, "a pen above 80%% happiness earns a heart every 5 minutes (%d%%)" % int(pen.happiness() * 100.0))
	GameState.pens[pen.pen_id()] = {"buckets": [], "heart_t": 0.0}
	await _sim(0.2)
	check(not pen.is_happy(), "a new pen is not happy yet")


func _test_v2_orders() -> void:
	print("\n[v2] vehicle orders")
	await _fresh(1.0)
	_no_goal_pay()
	_grow_basket(17)     # capacity 40
	GameState.unlock(&"loading_bay")
	await _sim(0.5)
	var bay: VehicleBay = _node("World/Orders/PickupBay")
	var pad: CashPad = _node("World/Orders/BayCashPad")
	check(bay.is_visible_in_tree() and pad.is_visible_in_tree() and bay.phase() == "cooldown", "the Loading Bay is open and waits for a vehicle")
	bay.state()["t"] = 0.0
	await _sim(Config.VEHICLE_DRIVE_TIME + 0.6)
	var order := bay.order_items()
	check(bay.is_loading() and order.size() == 1 and order.has("carrot"), "the pickup only asks for what the farm makes (%s)" % str(order))
	var n := int(order.get("carrot", 0))
	check(n >= 10 and n <= 30, "order size within the pickup's 10-30 items (%d)" % n)
	for i in n:
		_player.stack.push(&"carrot")
	var wallet := GameState.money + pad.value()
	_teleport((bay.slots[0]["root"] as Node3D).global_position)
	Engine.time_scale = 4.0
	await _sim(8.0)
	Engine.time_scale = 1.0
	check(bay.phase() != "loading" and GameState.hearts == 1, "a full order completes and pays 1 heart")
	# v4: the cash flies to the farmer from 2.5 m, so pad + wallet is what counts.
	var paid := GameState.money + pad.value() - wallet
	check(paid == int(round(n * GameState.price_of(&"carrot") * 1.5)), "bonus cash (1.5x shelf value) is paid at the bay ($%d)" % paid)
	check(int(GameState.counters.get("orders_pickup", 0)) == 1, "the completed order is counted")
	# Time-out: loaded goods are paid at shelf price, no hearts.
	_teleport(AWAY)
	await _sim(Config.VEHICLE_DRIVE_TIME + 0.3)
	bay.state()["t"] = 0.0
	await _sim(Config.VEHICLE_DRIVE_TIME + 0.6)
	var before := pad.value() + GameState.money
	for i in 3:
		_player.stack.push(&"carrot")
	_teleport((bay.slots[0]["root"] as Node3D).global_position)
	await _sim(1.5)
	check(bay.loaded(&"carrot") == 3, "3 carrots loaded")
	bay.state()["t"] = 0.05
	await _sim(0.5)
	check(pad.value() + GameState.money == before + 3 * GameState.price_of(&"carrot") and GameState.hearts == 1, "timed out: paid shelf price for what was loaded, no hearts")
	# Skip.
	_teleport(AWAY)
	await _sim(Config.VEHICLE_DRIVE_TIME + 0.3)
	bay.state()["t"] = 0.0
	await _sim(Config.VEHICLE_DRIVE_TIME + 0.6)
	before = pad.value()
	bay.skip_order()
	check(bay.phase() == "leaving" and pad.value() == before, "Skip order sends the vehicle away without a reward")
	check(not GameState.vehicles.has(&"ship") and not GameState.vehicles.has(&"train") and not GameState.vehicles.has(&"lumber"),
		"v5: no cargo ship, train or lumber truck orders")


func _test_v2_migration_and_goals() -> void:
	print("\n[v2] v1 save migration")
	if _main != null:
		_main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	var v1 := {"version": 1, "money": 1234, "unlocked": ["start", "carrot_field_2", "helper_hut"], "upgrades": {"bigger_basket": 2},
		"partial_payments": {}, "material_progress": {}, "containers": {"World/FarmStand/ShelfCarrot": {"carrot": 4}}, "cash_pad_value": 7,
		"income_history": [], "settings": {}, "saved_at_unix": int(Time.get_unix_time_from_system()), "some_future_key": 1}
	SaveManager.apply_save(SaveManager.migrate(v1), false)
	check(GameState.money == 1234 + Config.WELCOME_GIFT_MONEY + 40 and GameState.hearts == 0, "money kept (+$500 gift, +$40 for the old Field 2), hearts start at 0")
	check(GameState.is_unlocked(&"helper_hut") and GameState.get_upgrade_level(&"bigger_basket") == 2 and GameState.cash_pad_value == 7, "unlocks, upgrades and the cash pad kept")
	check(GameState.restoration.is_empty() and not GameState.restoration_done(&"sawmill"), "every restoration starts at its first stage")
	Engine.time_scale = 1.0
	await _load_main()
	var crate: GiftCrate = _node("World/GiftCrate")
	check(crate.visible and crate.count(&"log") == Config.WELCOME_GIFT_LOGS, "a gift crate with 20 logs waits by the road")
	check((_node("World/FarmStand/ShelfCarrot") as Shelf).count(&"carrot") == 4, "container contents kept")
	var money := GameState.money
	await _sim(1.0)
	check(GoalTracker.current() != null and GoalTracker.current().kind == &"counter", "the Farm Journal starts with the new dig / compost / plant goals")
	check(GameState.money == money, "goals that were already met pay no reward")
