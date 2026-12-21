extends RefCounted
## Play-test 17: Galicia builds in stone (buildings start as granite ruins,
## are mended under thatch, then built properly; the restorations' ruins are
## broken stone walls; the Old Barn is granite), the Farm Journal opens on
## "What next" (the farm's level, the goal and its pay, what can be paid for
## and what the farm saves up for) and ends with "How it works", the goal
## note shows what the goal pays and how far it is, and the farm has a level.
## Called by tests/v5_tests.gd (also with --v5); `--p17` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	_ruin_parts()
	await _stone_farm()
	await _what_next()
	await _goal_note()
	await _levels()


## The tallest and lowest top among the stones of `parts` (boxes).
func _tops(parts: Array) -> Vector2:
	var lo := INF
	var hi := 0.0
	for p: Dictionary in parts:
		if p.has("size") and Rubble.STONES.has(p["c"]):
			var top: float = (p["p"] as Vector3).y + (p["size"] as Vector3).y * 0.5
			lo = minf(lo, top)
			hi = maxf(hi, top)
	return Vector2(lo, hi)


func _ruin_parts() -> void:
	print("\n[play-test 17] ruins are broken walls of field stone")
	var box := Rect2(-2.5, -2.0, 5.0, 4.0)
	var ruin := BuildingLook.ruin(box, 2.2, 7)
	var stones := 0
	var moss := 0
	var out := false
	for p: Dictionary in ruin:
		if Rubble.STONES.has(p["c"]):
			stones += 1
		if Rubble.MOSS.has(p["c"]) or BuildingLook.IVY.has(p["c"]):
			moss += 1
		var at: Vector3 = p["p"]
		out = out or absf(at.x) > 3.6 or absf(at.z) > 3.1 or at.y > 2.6
	var tops := _tops(ruin)
	t.check(stones > 80 and moss > 10 and not out, "a ruin is stone on stone, with moss and ivy, inside its footprint (%d stones, %d of green)" % [stones, moss])
	t.check(tops.y <= 2.3 and tops.y >= 1.4 and tops.x < 0.6, "its walls stand at every height, to %.1f m at the corner that is left" % tops.y)
	var same := BuildingLook.ruin(box, 2.2, 7)
	t.check(same.size() == ruin.size() and (same[40]["p"] as Vector3).is_equal_approx(ruin[40]["p"]), "the same ruin looks the same every time")
	# A wall is a gap where its height says so.
	var gap := BuildingLook.broken_wall(true, 0.0, 4.0, 0.0, 0.3, func(u: float) -> float: return 0.0 if u > 1.5 and u < 2.5 else 1.2, 3)
	var in_gap := false
	for p: Dictionary in gap:
		var x: float = (p["p"] as Vector3).x
		in_gap = in_gap or (x > 1.75 and x < 2.25 and p.has("size"))
	t.check(not gap.is_empty() and not in_gap, "a doorway is left open")
	var low := BuildingLook.remnant(box, Vector2(-1, -1), 1.8, 5)
	var low_tops := _tops(low)
	var far_high := false
	for p: Dictionary in low:
		var at: Vector3 = p["p"]
		if p.has("size") and Rubble.STONES.has(p["c"]) and at.x > 0.5 and at.y + (p["size"] as Vector3).y * 0.5 > 0.75:
			far_high = true
	t.check(low_tops.y > 1.2 and not far_high, "before it is paid for, a building is a course or two of stone and one standing corner")
	var ring := BuildingLook.round_ruin(1.6, 2.2, 9)
	var far := 0.0
	for p: Dictionary in ring:
		if p.has("size") and (p["p"] as Vector3).y > 0.6:
			far = maxf(far, Vector2((p["p"] as Vector3).x, (p["p"] as Vector3).z).length())
	t.check(ring.size() > 60 and far < 2.0 and far > 1.2, "a tower's ruin is a ring (%.1f m)" % far)
	t.check(BuildingLook.tier(PackedStringArray()) == BuildingLook.BUILT and BuildingLook.RUIN < BuildingLook.PATCHED and BuildingLook.PATCHED < BuildingLook.BUILT,
		"ruin, mended, built, fine: in that order")


func _stone_farm() -> void:
	print("\n[play-test 17] the farm is stone")
	await t._fresh(1.0)
	var G := GameState
	var seed := t._node("World/Buildings/SeedHut") as InteriorBuilding
	var before := t._node("World/Buildings").get_node_or_null("HelperHutRuin") as MeshInstance3D
	var mill0 := t._node("World/Buildings").get_node_or_null("StoneMillRuin") as MeshInstance3D
	t.check(before != null and before.is_visible_in_tree() and before.get_aabb().size.y > 1.0 and before.get_aabb().size.y < 2.6 and mill0 != null,
		"before the Workers Hut and the Stone Mill are paid for, their ruins lie there, one corner standing (%.1f m)" % (before.get_aabb().size.y if before != null else 0.0))
	t.check(not seed.is_standing() and seed.get_node_or_null("Before") != null, "the seed counter stands in the old seed store's ruin")
	for id: StringName in [&"block_2", &"seeds_wheat", &"seed_hut", &"helper_hut", &"stone_mill"]:
		G.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.6)
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	var mill := t._node("World/Buildings/StoneMill") as ProcessingBuilding
	var walls := seed.get("_wall_mesh") as MeshInstance3D
	var roof := seed.get("_roof") as MeshInstance3D
	t.check(seed.is_standing() and seed.call("_ruin") and walls.get_aabb().size.y < seed.back_height + 0.2 and walls.get_aabb().size.y > 1.4,
		"paid for, it is that ruin put to use: broken walls %.1f m high" % walls.get_aabb().size.y)
	t.check(roof != null and roof.get_aabb().size.z < seed.size.y * 0.75, "open to the sky at the front, a lean-to over the back")
	var front := true
	for seg: Array in seed.call("_segments"):
		if seg.size() <= 4 and seg[1] > 0.0 and seg[2] > seg[3]:
			for k in 5:
				front = front and float(seed.call("_ruin_top", seg[0] - seg[2] * 0.5 + seg[2] * k / 4.0, seg[1], false)) <= seed.front_height + 0.01
	t.check(front, "its front walls stay low: the counters show from the camera")
	t.check(hut.call("_ruin") and mill.look_tier() == BuildingLook.RUIN, "the Workers Hut and the Stone Mill start the same way")
	t.check(t._node("World/Buildings").get_node_or_null("HelperHutRuin") == null and t._node("World/Buildings").get_node_or_null("StoneMillRuin") == null,
		"and the old ruin is gone once the building is there")
	var mill_parts := BuildingLook.ruin_model("water_mill", Models.parts("water_mill"))
	var tiles := 0
	# (play-test 22: its lean-to is old uralita; the roof it will have is new sheets)
	for p: Dictionary in mill_parts:
		var col: Color = p["c"]
		if col.is_equal_approx(ModelsV2.URALITA) or col.is_equal_approx(ModelsV2.URALITA_D) or col.is_equal_approx(ModelsV2.HORREO_TILE) or col.is_equal_approx(ModelsV2.HORREO_TILE_D):
			tiles += 1
	t.check(tiles == 0 and _tops(mill_parts).y <= 2.3, "the mill's ruin has no whole roof and no whole wall")
	# Restorations.
	var stone_sites := 0
	for site: RestorationSite in t.get_tree().get_nodes_in_group("restoration_sites"):
		if RestorationSite.STONE_RUINS.has(String(site.data.id)):
			var parts: Array = site.call("_ruin_parts")
			var n := 0
			for p: Dictionary in parts:
				if Rubble.STONES.has(p["c"]):
					n += 1
			if n > 40:
				stone_sites += 1
	t.check(stone_sites == RestorationSite.STONE_RUINS.size(), "the Sawmill, the Kiln, the Cruceiro and the Station are stone ruins before their works (%d)" % stone_sites)
	# The Old Barn.
	G.complete_restoration(&"old_barn")
	await t._sim(0.6)
	var barn: InteriorBuilding = null
	for ib: Node in t.get_tree().get_nodes_in_group("interior_buildings"):
		if (ib as InteriorBuilding).style == "barn":
			barn = ib as InteriorBuilding
	if barn == null:
		for ib: Node in t._node("World/Buildings").get_children():
			if ib is InteriorBuilding and (ib as InteriorBuilding).style == "barn":
				barn = ib as InteriorBuilding
	var colours: Dictionary = barn.call("_colours") if barn != null else {}
	# (Play-test 18: the Old Barn kept its red boards; it was granite for one
	# play-test. Play-test 22: the player had it built of concrete blocks.)
	t.check(barn != null and not barn.call("_stone") and (colours["wall"] as Color) == ModelsV2.BLOCK and (colours["trim"] as Color) == ModelsV2.BLOCK_L,
		"the Old Barn is not granite: concrete blocks, cast concrete for its beam and pillars")


func _what_next() -> void:
	print("\n[play-test 17] the Farm Journal opens on what to do next")
	await t._fresh(1.0)
	var G := GameState
	G.unlock(&"block_1")
	EventBus.pads_changed.emit()
	await t._sim(0.5)
	G.add_money(30 - G.money)
	var hud: Node = t.get_tree().get_first_node_in_group("hud")
	var journal: JournalPanel = hud.call("journal_panel")
	var data := JournalPanel.next_rows(t.get_tree())
	var block: UnlockData = G.unlocks[&"block_2"]
	var ready_ids: Array = (data["ready"] as Array).map(func(o: Dictionary) -> StringName: return o["id"])
	var saving_ids: Array = (data["saving"] as Array).map(func(o: Dictionary) -> StringName: return o["id"])
	t.check(G.money >= block.money_cost and ready_ids.has(&"block_2"), "with $%d, Farm Block 2 ($%d) is among what can be paid for now" % [G.money, block.money_cost])
	var dear := true
	for o: Dictionary in data["saving"]:
		dear = dear and not bool(o["ready"])
	var sorted := true
	var saving: Array = data["saving"]
	for i in range(1, saving.size()):
		sorted = sorted and int(saving[i - 1]["short"]) <= int(saving[i]["short"])
	t.check(dear and sorted and saving.size() <= FarmOptions.SAVING_MAX, "what it saves up for comes after, the nearest first (%d)" % saving.size())
	var entry: Dictionary = (data["ready"] as Array).filter(func(o: Dictionary) -> bool: return o["id"] == &"block_2")[0]
	var cash: Dictionary = entry["costs"][0]
	t.check(str(entry["text"]) != "" and int(cash["need"]) == block.money_cost and int(cash["have"]) == block.money_cost and entry["position"] is Vector3,
		"each says what it does, what it takes and where it is")
	G.add_money(-G.money)
	await t._sim(0.2)
	var poor := FarmOptions.list(t.get_tree())
	var b2: Dictionary = poor.filter(func(o: Dictionary) -> bool: return o["id"] == &"block_2")[0]
	t.check(not bool(b2["ready"]) and int(b2["short"]) == block.money_cost and not FarmOptions.any_ready(t.get_tree()), "with an empty purse nothing is ready")
	G.add_money(block.money_cost)
	await t._sim(0.8)
	t.check((hud.call("journal_badge") as WoodBadge).has_dot(), "the Journal's badge shows a dot when a pad can be paid for")
	(hud.call("journal_badge") as WoodBadge).pressed.emit()
	await t._sim(0.6)
	t.check(journal.is_open() and journal.page == JournalPanel.NEXT and journal.find_child("Ready_block_2", true, false) != null
		and journal.find_child("Goal", true, false) != null and journal.find_child("Level", true, false) != null,
		"the Journal opens on What next: the level, the goal, the pads")
	var went: Array = []
	var catch := func(pos: Vector3) -> void: went.append(pos)
	journal.go_pressed.connect(catch)
	var row := journal.find_child("Ready_block_2", true, false)
	var go: Button = null
	for b: Node in row.find_children("*", "Button", true, false):
		go = b as Button
	if go != null:
		go.pressed.emit()
	await t._sim(0.4)
	journal.go_pressed.disconnect(catch)
	t.check(go != null and went.size() == 1 and not journal.is_open(), "its Go button leads there and closes the Journal")
	journal.open()
	journal.show_page(JournalPanel.GUIDE_PAGE)
	await t._sim(0.3)
	var entries := journal.find_children("Guide_*", "PanelContainer", true, false)
	var art := true
	for e: Array in JournalPanel.GUIDE:
		art = art and JournalPanel.guide_icon(e[0]) != null and String(e[2]).length() < 220
	t.check(entries.size() == JournalPanel.GUIDE.size() and entries.size() >= 8 and art, "How it works: %d short entries, each with a picture" % entries.size())
	journal.show_page(JournalPanel.PROGRESS)
	await t._sim(0.3)
	var rows := JournalPanel.progress_rows()
	t.check(journal.find_child("Part", true, false) != null and not String(rows[0]["label"]).contains("/"), "the Progress page names each part once (the bar has the count)")
	journal.close()
	await t._sim(0.3)
	# The pad's card.
	var pad: UnlockPad = null
	for p: Node in t.get_tree().get_nodes_in_group("unlock_pads"):
		if p.get("unlock_id") == &"block_2":
			pad = p as UnlockPad
	var info: Dictionary = pad.call("_info")
	var last: Dictionary = (info["rows"] as Array)[-1]
	t.check(last.has("note") and InfoCard.make_row(last) is Label and String(G.unlocks[&"block_2"].description).begins_with("Four"),
		"a pad's card says how to pay on a line of its own; a block is four cells")


func _goal_note() -> void:
	print("\n[play-test 17] the goal note shows its pay and how far it is")
	await t._fresh(1.0)
	var G := GameState
	var hud: Node = t.get_tree().get_first_node_in_group("hud")
	G.unlock(&"block_1")
	EventBus.pads_changed.emit()
	await t._sim(1.0)
	var g := GoalTracker.current()
	var reward := hud.get("_note_reward") as Label
	t.check(g != null and g.reward_money > 0 and reward.text == "+" + G.format_money(g.reward_money) and reward.visible, "the note ends with what the goal pays (%s)" % reward.text)
	t.check(is_zero_approx(float(hud.call("note_fraction"))), "its bar is empty at first")
	G.counters[String(g.target)] = 0
	G.produced_total[String(g.target)] = g.count - 1 if g.kind == &"produce" else 0
	await t._sim(1.0)
	if g.kind == &"produce":
		t.check(is_equal_approx(float(hud.call("note_fraction")), float(g.count - 1) / g.count), "and fills with the goal (%d%%)" % int(float(hud.call("note_fraction")) * 100.0))
	# A pad's goal fills as the money comes in.
	var u: UnlockData = G.unlocks[&"block_2"]
	var goal := GoalData.new()
	goal.kind = &"unlock"
	goal.target = &"block_2"
	goal.count = 1
	G.add_money(-G.money)
	var f0: float = hud.call("goal_fraction", goal)
	G.add_money(int(u.money_cost / 2))
	var f1: float = hud.call("goal_fraction", goal)
	G.add_money(u.money_cost)
	var f2: float = hud.call("goal_fraction", goal)
	t.check(is_zero_approx(f0) and f1 > 0.4 and f1 < 0.6 and is_equal_approx(f2, 1.0), "a pad's bar fills as the purse does (%d%%, %d%%, %d%%)" % [int(f0 * 100), int(f1 * 100), int(f2 * 100)])
	# The pay flies to the purse.
	var root := hud.get("_root") as Control
	var before := root.get_child_count()
	EventBus.goal_done.emit(25)
	await t._sim(0.1)
	t.check(root.get_child_count() == before + 5, "a goal's pay flies to the purse as coins")
	await t._sim(1.2)
	t.check(root.get_child_count() == before, "and they are gone when they land")


func _levels() -> void:
	print("\n[play-test 17] the farm has a level")
	await t._fresh(1.0)
	var G := GameState
	t.check(FarmLevel.level_of(0) == 1 and FarmLevel.level_of(24) == 1 and FarmLevel.level_of(25) == 2 and FarmLevel.level_of(100) == 3 and FarmLevel.level_of(2025) == 10,
		"levels come quickly at first, then slower (25, 100, 225... points)")
	t.check(FarmLevel.title(1) == "Aprendiz" and FarmLevel.title(7) == "Labrego" and FarmLevel.title(99) == "Señor do pazo", "each stretch of levels has a Galician name")
	var p0 := FarmLevel.points()
	G.sold_total["carrot"] = int(G.sold_total.get("carrot", 0)) + 7
	t.check(FarmLevel.points() == p0 + 7, "a sale is a point")
	G.goals_done["test_goal"] = true
	t.check(FarmLevel.points() == p0 + 7 + FarmLevel.GOAL, "a goal is %d" % FarmLevel.GOAL)
	G.goals_done.erase("test_goal")
	var eng := Engagement.instance()
	var was := Config.calm_extras
	Config.calm_extras = true
	eng.call("_check_level")             # (the level the farm has is not celebrated)
	var seen := int(G.counters.get("farm_level", 0))
	var parties: int = eng.farm_levels
	var banners: Array = []
	var catch := func(text: String) -> void: banners.append(text)
	EventBus.banner.connect(catch)
	G.sold_total["carrot"] = int(G.sold_total.get("carrot", 0)) + FarmLevel.start_of(seen + 1)
	var money := G.money
	eng.call("_check_level")
	var money_after := G.money
	eng.call("_check_level")             # (once: not again for the same level)
	EventBus.banner.disconnect(catch)
	Config.calm_extras = was
	var said := false
	for b: String in banners:
		said = said or b.contains(FarmLevel.title())
	t.check(seen >= 1 and FarmLevel.level() > seen and eng.farm_levels == parties + 1 and said and int(G.counters["farm_level"]) == FarmLevel.level(),
		"going up a level is celebrated once, with its name (level %d)" % FarmLevel.level())
	t.check(money_after == money, "a level pays nothing (the prices' pacing stays as it is)")
	var hud: Node = t.get_tree().get_first_node_in_group("hud")
	await t._sim(0.8)
	var chip := (hud.call("journal_badge") as WoodBadge).get_node("Level") as Label
	t.check(chip.text == str(FarmLevel.level()), "the Journal's badge wears the level (%s)" % chip.text)
	var bar := FarmLevel.progress()
	t.check(int(bar[0]) >= 0 and int(bar[0]) < int(bar[1]), "and the Journal shows how far the next one is (%d/%d)" % [int(bar[0]), int(bar[1])])
