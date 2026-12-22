extends RefCounted
## Play-test 13: the game is called Sementeira; the joystick is clear glass and
## always floats; there is no Pace setting (the farm's busyness adapts); the
## map labels, the guide and the FPS counter are on a "HUD" page of Settings;
## a panel reached from another has a Back button; the language is a selector.
## Then: buildings go up for money alone as poor wooden huts, and their own
## upgrades (money and materials) rebuild them; the Farmhouse's works open
## early; the home screen's farm is tidy (no fence across a field).
## Called by tests/v5_tests.gd (also with --v5); `--p13` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _name()
	await _settings_pages()
	await _settings_back()
	await _upgrades_back()
	await _joystick()
	await _workers_hut()
	await _money_first()
	await _huts_rebuilt()
	await _farmhouse_early()
	await _showcase()
	await _no_help_badge()


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


## A wait that also runs while the game is paused (menus pause the tree).
func _wait(seconds: float) -> void:
	await t.get_tree().create_timer(seconds, true, false, true).timeout


func _name() -> void:
	print("\n[play-test 13] the game is called Sementeira")
	t.check(String(ProjectSettings.get_setting("application/config/name")) == "Sementeira", "the project is named Sementeira")
	var credits: Node = load("res://menus/credits.tscn").instantiate()
	t.add_child(credits)
	await t.get_tree().process_frame
	var named := false
	for l in credits.find_children("*", "Label", true, false):
		named = named or (l as Label).text == "Sementeira"
	t.check(named, "the credits say Sementeira")
	credits.queue_free()
	var logo := UiKit.tex("logo_sign")
	t.check(logo != null and logo.get_width() == 720, "the home screen's sign is painted with the new name")
	# On a computer the farms of the old name are brought over once; never in tests.
	t.check(ProfileManager.OLD_FOLDER_NAME == "Harvest Haul" and Config.save_dir != "user://", "test runs never copy the old folder's saves")


func _settings_pages() -> void:
	print("\n[play-test 13] Settings: no joystick side, no Pace, a HUD page, a language selector")
	var s: Node = load("res://menus/settings.tscn").instantiate()
	t.add_child(s)
	await t.get_tree().process_frame
	var toggles: Dictionary = s.get("_toggles")
	var choices: Dictionary = s.get("_choices")
	t.check(not choices.has("joystick") and not choices.has("pace") and not ProfileManager.DEFAULT_SETTINGS.has("joystick")
		and not ProfileManager.DEFAULT_SETTINGS.has("pace"), "no Joystick side and no Pace setting")
	t.check(choices.has("graphics") and toggles.has("vibration") and s.find_child("LangName", true, false) != null
		and s.find_child("HudPage", true, false) != null and not toggles.has("pad_labels") and not toggles.has("show_fps"),
		"the main page: sound, vibration, graphics, the language selector and a HUD button")
	var panel := s as FitPanel
	panel.open()
	await t.get_tree().process_frame
	(s.find_child("HudPage", true, false) as Button).pressed.emit()
	await t.get_tree().process_frame
	toggles = s.get("_toggles")
	t.check(s.get("page") == "hud" and toggles.has("pad_labels") and toggles.has("guide") and toggles.has("show_fps") and toggles.size() == 3
		and panel.title == "HUD" and panel.back_button().visible, "HUD opens a page with the map labels, the guide and the FPS counter, and a Back button")
	panel.back_button().pressed.emit()
	await t.get_tree().process_frame
	t.check(s.get("page") == "main" and panel.is_open() and (s.get("_choices") as Dictionary).has("graphics"), "Back goes to the main page, in the same card")
	t.check(not panel.back_button().visible, "on the home screen's main page there is nothing to go back to here")
	var lang0 := Loc.current
	s.call("step_language", 1)
	var shown := (s.find_child("LangName", true, false) as Label).text
	t.check(Loc.current != lang0 and shown == Loc.LANGUAGES[(Loc.LANGUAGES.map(func(l: Array) -> String: return l[0]).find(Loc.current))][1],
		"the selector steps to the next language and shows its own name (%s)" % shown)
	s.call("step_language", -1)
	t.check(Loc.current == lang0, "and back")
	panel.close()
	s.queue_free()
	await t.get_tree().process_frame
	t.check(Adaptive.level_range() == [Adaptive.MIN_LEVEL, Adaptive.MAX_LEVEL], "the farm's busyness adapts over the whole range, from %d to %d" % [Adaptive.MIN_LEVEL, Adaptive.MAX_LEVEL])


func _settings_back() -> void:
	print("\n[play-test 13] in the game: Back from Settings to the pause menu, the cross to the farm")
	await t._fresh(1.0)
	var hud := _hud()
	var pause := hud.get("_pause") as FitPanel
	var settings := hud.get("_settings") as FitPanel
	hud.call("open_pause")
	await _wait(0.3)
	pause.emit_signal("settings_requested")
	await _wait(0.4)
	t.check(settings.is_open() and settings.back_button().visible and not pause.is_open(), "Settings from the pause menu has a Back button")
	settings.back_button().pressed.emit()
	await _wait(0.4)
	t.check(not settings.is_open() and pause.is_open() and t.get_tree().paused, "Back returns to the pause menu")
	pause.emit_signal("settings_requested")
	await _wait(0.4)
	settings.call("show_page", "hud")
	settings.back_button().pressed.emit()
	await _wait(0.3)
	t.check(settings.is_open() and settings.get("page") == "main", "from the HUD page, Back goes to Settings first")
	settings.close_button().pressed.emit()
	await _wait(0.4)
	t.check(not settings.is_open() and not pause.is_open() and not t.get_tree().paused, "the cross goes straight back to the farm")


func _upgrades_back() -> void:
	print("\n[play-test 13] Upgrades: Back from a building to the menu, and from its card to its upgrades")
	await t._fresh(1.0)
	var hud := _hud()
	var up := hud.get("_upgrade_panel") as FitPanel
	hud.call("open_upgrades_menu")
	await _wait(0.3)
	t.check(up.is_open() and bool(up.call("is_menu")) and not up.back_button().visible, "the Upgrades menu has no Back (it is the first screen)")
	var st: UpgradeStation = UpgradeStation.open_stations(t.get_tree())[0]
	var open_btn: Button = (up.get("_menu_buttons") as Dictionary).get(String(st.name))
	open_btn.pressed.emit()
	await _wait(0.3)
	t.check(up.is_open() and up.call("station") == st and up.back_button().visible, "a building opened from the menu has a Back button (%s)" % st.title)
	var details := up.find_child("Details", true, false) as Button
	var card := hud.call("info_card") as InfoCard
	if details != null:
		details.pressed.emit()
		await _wait(0.4)
		t.check(card.is_open() and not up.is_open() and card.paper().back_button().visible, "its Details card has a Back button too")
		card.paper().back_button().pressed.emit()
		await _wait(0.4)
		t.check(up.is_open() and up.call("station") == st and not card.is_open(), "which returns to the building's upgrades")
	up.back_button().pressed.emit()
	await _wait(0.3)
	t.check(up.is_open() and bool(up.call("is_menu")) and not up.back_button().visible, "and Back there returns to the menu, in the same panel")
	up.close()
	await _wait(0.3)
	hud.call("open_station", st)
	await _wait(0.3)
	t.check(up.is_open() and not up.back_button().visible, "a building opened by tapping it has no Back (nothing came before)")
	up.close()
	await _wait(0.3)
	EventBus.show_info.emit(st.building_card() if st.building_card() != null else null)
	await _wait(0.3)
	t.check(not card.is_open() or not card.paper().back_button().visible, "a card opened from the farm has no Back")
	card.close()
	await _wait(0.3)


func _joystick() -> void:
	print("\n[play-test 13] the joystick: clear glass, always floating")
	var joy := _hud().get("_joystick") as Control
	t.check(not joy.has_method("mode") and not joy.has_method("fixed_center"), "it has no fixed positions any more: it appears where the thumb lands")
	var glass: Color = joy.get_script().get_script_constant_map().get("GLASS", Color.BLACK)
	t.check(glass == Color(1, 1, 1), "drawn in see-through white glass, not wood")


func _workers_hut() -> void:
	print("\n[play-test 13] the Workers Hut's pad is there early, before the Woodlot")
	await t._fresh(1.0)
	var G := GameState
	var order: Array = []
	for id: StringName in [&"block_1", &"block_2", &"seeds_corn", &"block_3", &"corn_shelf"]:
		if G.visible_pad_ids().has(&"helper_hut"):
			break
		G.unlock(id)
		order.append(id)
		await t._sim(0.3)
	var pad := t._node("World/Pads/Pad_helper_hut") as UnlockPad
	t.check(G.visible_pad_ids().has(&"helper_hut") and pad != null and pad.is_visible_in_tree() and not pad.is_locked()
		and not G.is_unlocked(&"gate_woodlot"), "its pad shows once %s are bought, with the Woodlot still shut" % ", ".join(order))
	var u := G.unlocks[&"helper_hut"] as UnlockData
	G.money = u.money_cost
	# (play-test 20: a few logs and stones, from the copse and the field stones)
	for key in u.material_costs:
		for k in int(u.material_costs[key]):
			t._player.stack.push(StringName(key))
	t._teleport(pad.global_position)
	await t._sim(4.5)
	t.check(G.is_unlocked(&"helper_hut"), "and $%d with a few logs and stones builds it, the Woodlot still shut" % u.money_cost)



func _money_first() -> void:
	print("\n[play-test 13] a building takes money, wood and stone (play-test 20); its upgrades take materials too")
	var G := GameState
	var bad: Array = []
	var ids: Array = [&"seed_hut", &"helper_hut", &"stone_mill", &"house_kitchen", &"house_bakehouse", &"house_caldo_room", &"loading_bay"]
	for k in range(1, 10):
		ids.append(StringName("horreo_%d" % k))
	for id: StringName in ids:
		var u := G.unlocks.get(id) as UnlockData
		# (play-test 20: money, and wood and stone)
		var mats: Dictionary = u.material_costs if u != null else {}
		if u == null or u.money_cost <= 0 or not (mats.has("log") or mats.has("plank")) or not (mats.has("stone") or mats.has("brick")):
			bad.append(id)
	t.check(bad.is_empty(), "the first build of every building and hórreo takes money, wood and stone (%s)" % ", ".join(bad))
	bad.clear()
	for id: StringName in [&"fertiliser", &"hardy_seeds", &"seed_deals", &"golden_crops", &"bigger_hut", &"team_spirit", &"stone_mill_speed",
			&"sauce_kitchen_speed", &"horreo_capacity", &"better_deals", &"big_troughs", &"empanada_recipe", &"cake_recipe"]:
		var up := G.upgrade_defs.get(id) as UpgradeData
		if up == null or (G.upgrade_materials(up, 0).is_empty() or G.upgrade_cost(up, 0) <= 0):
			bad.append(id)
	t.check(bad.is_empty(), "every upgrade sold at a building asks for materials and money from its first level (%s)" % ", ".join(bad))
	var first := G.upgrade_materials(G.upgrade_defs[&"fertiliser"] as UpgradeData, 0)
	t.check(first.keys() == ["log"] and int(first["log"]) <= 4, "the first levels ask for very little: %s" % str(first))


func _set_levels(ids: Array, n: int) -> void:
	for id: StringName in ids:
		GameState.upgrades[String(id)] = n
		EventBus.upgrade_bought.emit(id, n)
	EventBus.pads_changed.emit()
	await t._sim(0.2)


func _huts_rebuilt() -> void:
	print("\n[play-test 13] a ruin first, rebuilt by its upgrades")
	await t._fresh(1.0)
	var G := GameState
	for id: StringName in [&"block_2", &"seeds_corn", &"seed_hut", &"helper_hut", &"stone_mill", &"gate_woodlot", &"horreo_1"]:
		G.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.5)
	var seed := t._node("World/Buildings/SeedHut") as InteriorBuilding
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	var mill := t._node("World/Buildings/StoneMill") as ProcessingBuilding
	var horreo := t.get_tree().get_first_node_in_group("storage") as Horreo
	# (play-test 17: all stone: a ruin put to use, mended under thatch after
	# one level, built properly after two)
	t.check(seed != null and seed.look_tier() == BuildingLook.RUIN and seed.call("_stone") and seed.call("_ruin"), "the new Seed Hut is a stone ruin put to use")
	t.check(hut != null and hut.look_tier() == BuildingLook.RUIN, "so is the new Workers Hut")
	t.check(mill != null and mill.look_tier() == BuildingLook.RUIN and mill.get_node("Model") != null, "and the new Stone Mill")
	t.check(horreo != null and horreo.get("_look") == BuildingLook.PATCHED, "and the first hórreo is a mended one (granite legs, old boards, thatch)")
	var walls_before := (seed.get("_wall_mesh") as MeshInstance3D).mesh
	# (play-test 19: a hut's look follows its own stages, paid on the pad by its door)
	await _set_levels([&"seed_hut_build"], 1)
	t.check(seed.look_tier() == BuildingLook.PATCHED and seed.call("_poor") and (seed.get("_wall_mesh") as MeshInstance3D).mesh != walls_before,
		"the Seed Hut's first stage mends it: whole walls under an old roof")
	await _set_levels([&"seed_hut_build"], 2)
	t.check(seed.look_tier() == BuildingLook.BUILT and seed.call("_stone") and not seed.call("_poor"), "a second builds it properly")
	await _set_levels([&"stone_mill_speed"], 2)
	t.check(mill.look_tier() == BuildingLook.BUILT, "two Faster Stone Mill levels rebuild the mill")
	await _set_levels([&"horreo_capacity"], 2)
	t.check(horreo.get("_look") == BuildingLook.BUILT, "two Bigger Hórreos levels rebuild the hórreos under tiles")
	await _set_levels([&"seed_hut_build"], 3)
	t.check(seed.look_tier() == BuildingLook.FINE, "at its last stage it gets flower pots and a pennant")
	await _set_levels([&"bigger_hut"], 2)
	t.check(hut.look_tier() == BuildingLook.BUILT and hut.call("_stone"), "Bigger Hut rebuilds the Workers Hut")
	var mended := BuildingLook.patched([MeshKit.box(Vector3.ONE, Vector3.ZERO, ModelsV2.GRANITE[0]), MeshKit.box(Vector3.ONE, Vector3.ZERO, ModelsV2.HORREO_TILE),
		MeshKit.box(Vector3.ONE, Vector3.ZERO, Color("b5432f"))])
	t.check((mended[0]["c"] as Color) == ModelsV2.GRANITE[0] and BuildingLook.THATCH.has(mended[1]["c"]) and (mended[2]["c"] as Color) != Color("b5432f"),
		"mended: the stone stays stone, the tiles are thatch, paint and wood are old boards")
	var lean := BuildingLook.lean_to(AABB(Vector3(-2, 0, -1.5), Vector3(4, 3, 3)))
	# (play-test 22: old sheets of uralita; it was thatch)
	var straw := 0
	var sheets := 0
	for p: Dictionary in lean:
		if BuildingLook.THATCH.has(p["c"]):
			straw += 1
		if (p["c"] as Color).is_equal_approx(ModelsV2.URALITA_OLD) or (p["c"] as Color).is_equal_approx(ModelsV2.URALITA_OLD_D):
			sheets += 1
	t.check(lean.size() > 6 and sheets >= 3 and straw == 0, "the ruin's cover is a lean-to of old uralita on posts")


func _farmhouse_early() -> void:
	print("\n[play-test 13] the Farmhouse's works open early")
	var G := GameState
	var r := G.restorations.get(&"farmhouse") as RestorationData
	t.check(r != null and r.prerequisites.has(&"helper_hut") and r.prerequisites.has(&"gate_quarry") and not r.prerequisites.has(&"restore_river_bridge"),
		"they open with the Workers Hut and the Quarry, not after the Footbridge (%s)" % str(r.prerequisites if r != null else []))
	var s0: Dictionary = r.stages[0] if r != null else {}
	t.check(int(s0.get("money", 0)) > 0 and (s0.get("materials", {}) as Dictionary).has("log"), "the first stage asks for money and a few logs and stones")
	await t._fresh(1.0)
	for id: StringName in [&"block_2", &"seeds_corn", &"helper_hut", &"gate_woodlot", &"gate_quarry"]:
		G.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.5)
	var site: Node3D = null
	for n in t.get_tree().get_nodes_in_group("restoration_sites"):
		if n.get("data") != null and (n.get("data") as RestorationData).id == &"farmhouse":
			site = n
	t.check(G.restoration_available(r) and site != null and site.is_visible_in_tree(), "its site shows on the farm once they are built")


func _showcase() -> void:
	print("\n[play-test 13] the home screen's farm")
	var sc: Node3D = (load(GameState.world_data.showcase_scene) as PackedScene).instantiate()
	var script := sc.get_script() as Script
	var spots: Array = script.get_script_constant_map()["FIELD_SPOTS"]
	var half: Vector2 = script.get_script_constant_map()["FIELD_SIZE"] * 0.5 + Vector2(0.5, 0.5)
	var pen_c: Vector3 = script.get_script_constant_map()["PEN_CENTER"]
	var pen_h: Vector2 = script.get_script_constant_map()["PEN_HALF"]
	var pen := Rect2(pen_c.x - pen_h.x, pen_c.z - pen_h.y, pen_h.x * 2.0, pen_h.y * 2.0)
	var paths: Array = script.get_script_constant_map()["PATHS"]
	var clash: Array = []
	for i in spots.size():
		var f := Rect2((spots[i] as Vector3).x - half.x, (spots[i] as Vector3).z - half.y, half.x * 2.0, half.y * 2.0)
		if f.intersects(pen):
			clash.append("field %d / pen" % i)
		for p: Rect2 in paths:
			if f.intersects(p):
				clash.append("field %d / path" % i)
		for j in range(i + 1, spots.size()):
			var g := Rect2((spots[j] as Vector3).x - half.x, (spots[j] as Vector3).z - half.y, half.x * 2.0, half.y * 2.0)
			if f.intersects(g):
				clash.append("field %d / field %d" % [i, j])
	t.check(clash.is_empty(), "no fence, path or field runs across a field (%s)" % ", ".join(clash))
	var missing: Array = []
	for id in sc.get("building_models"):
		if Models.parts(String(id)).is_empty() and not ResourceLoader.exists("res://scenes/models/%s.tscn" % id):
			missing.append(id)
	t.check(missing.is_empty(), "every building on it has a model (%s)" % ", ".join(missing))
	sc.free()



func _no_help_badge() -> void:
	print("\n[play-test 13] no ? badge: the goal note opens the guide")
	await t._fresh(1.0)
	GameState.flags["coach_done"] = true
	var hud := _hud()
	var coach: Coach = hud.call("coach")
	await t._sim(1.0)
	t.check(hud.find_child("HelpBadge", true, false) == null and coach.get("help") == null, "there is no ? badge beside the goal note")
	t.check(coach.showing() == "", "after the first steps the guide's card waits")
	var badge := hud.get("_note_badge") as WoodBadge
	hud.call("_set_note_open", false)
	await t._sim(0.3)
	t.check(badge.visible, "the goal note folds into its notebook")
	badge.pressed.emit()
	await t._sim(1.0)
	t.check(coach.visible and coach.showing() != "", "tapping the notebook opens the guide's card with the step (%s)" % coach.showing())
	coach.got_it()
	await t._sim(0.5)
	hud.call("_set_note_open", true)
	await t._sim(0.3)
	(hud.get("_note") as Control).gui_input.emit(_click())
	await t._sim(1.0)
	t.check(coach.visible and coach.showing() != "", "and so does tapping the goal note")


func _click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e
