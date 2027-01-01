extends RefCounted
## Review of December 2026 (docs/game-review-2026-12.md): a field block draws
## only the crops that grow on it; a full stand says what it waits for; the
## journal no longer stops at a goal the player skips; tall grass never fills
## the basket; prices rise along the journal; the menus opened by a tap stand
## in the middle of the screen.
## Called by tests/v5_tests.gd (also with --v5); `--review` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _fields_draw_what_grows()
	await _full_stand()
	_journal_order()
	await _journal_pays_in_any_order()
	_prices()
	await _grass()
	await _small_fixes()
	await _cards()


func _fields_draw_what_grows() -> void:
	print("\n[review] a field block draws only the crops that grow on it")
	await t._fresh(1.0)
	GameState.unlock(&"block_1")
	await t._sim(0.2)
	var f := t._node("World/Fields/Block1") as Field
	var per := Field.CLUSTER.size()
	# What should be drawn, from the cells: plants by crop and age, and the kinds of soil.
	var wrong := func() -> String:
		var want := {}
		var soils := {}
		for i in f.cell_count():
			var s := f.cell_state(i)
			soils[mini(s, Field.FED)] = true
			var look := -1
			if s == Field.RIPE:
				look = 2 if f._golden[i] == 1 else 1
			elif s == Field.GROWING:
				look = 1 if f._plant_growing(i) else 0
			if look >= 0:
				var key := "%s %d" % [f.cell_crop(i), look]
				want[key] = int(want.get(key, 0)) + per
		var out := ""
		var meshes := 0
		for id: StringName in GameState.crops:
			for look in 3:
				var key := "%s %d" % [id, look]
				var n := f.plants_drawn(id, look)
				meshes += 1 if n > 0 else 0
				if n != int(want.get(key, 0)):
					out += "%s: %d drawn, %d expected; " % [key, n, int(want.get(key, 0))]
		var shown := 0
		var soil_shown := 0
		for g in f.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := g as MultiMeshInstance3D
			if mmi.visible and mmi.multimesh.visible_instance_count != 0:
				shown += 1
		soil_shown = shown - meshes
		if soil_shown != soils.size():
			out += "%d soil meshes shown for %d kinds of soil; " % [soil_shown, soils.size()]
		return out if out != "" else "ok %d" % shown
	var r := str(wrong.call())
	t.check(r.begins_with("ok"), "a new block: only what its cells show is drawn (%s)" % r)
	for i in f.cell_count():
		f.dig(i)
		f.compost(i)
		f.plant(i, &"carrot")
	await t._sim(0.1)
	r = str(wrong.call())
	t.check(r.begins_with("ok") and int(r.split(" ")[1]) <= 3,
		"every cell planted with carrots: the soil and the carrots, three meshes at most of the eighteen (%s)" % r)
	for i in f.cell_count():
		f.ripen_now(i)
	await t._sim(0.3)
	r = str(wrong.call())
	var ripe := f.plants_drawn(&"carrot", 1) + f.plants_drawn(&"carrot", 2)
	t.check(r.begins_with("ok") and ripe == f.cell_count() * per and f.plants_drawn(&"carrot", 0) == 0,
		"all ripe: %d ripe plants and no sprout (%s, %d ripe)" % [f.cell_count() * per, r, ripe])
	var before := ripe
	f.harvest_near(f.to_global(f.cell_position(0)), 0.5)
	await t._sim(0.1)
	r = str(wrong.call())
	ripe = f.plants_drawn(&"carrot", 1) + f.plants_drawn(&"carrot", 2)
	t.check(r.begins_with("ok") and f.cell_state(0) != Field.RIPE and ripe == before - per,
		"one cell harvested: its ripe plants are no longer drawn (%s, %d ripe)" % [r, ripe])
	# A cell that grows: its plants stay in the mesh and get bigger.
	f.plant(0, &"carrot")
	var mmi_ripe: MultiMeshInstance3D = (f._plants[&"carrot"] as Array)[1]
	if f.cell_state(0) == Field.GROWING:
		f._timers[0] = f._totals[0] * (1.0 - Config.SPROUT_PHASE) * 0.9
		await t._sim(0.2)
		r = str(wrong.call())
		# (the headless renderer keeps no instance transforms: the cell's own basis is read)
		var small := f._bases[0].get_scale().y < Field.PLANT_SCALE * 0.9 and mmi_ripe.multimesh.visible_instance_count == f.cell_count() * per
		t.check(r.begins_with("ok") and small, "a growing cell is drawn small among the ripe ones (%s)" % r)
	# The heaviest plants: a few hundred triangles each is plenty at this distance.
	for c: CropData in GameState.crops.values():
		var m := Field._scene_mesh(c.ripe_scene)
		var tris := 0
		for s in m.get_surface_count():
			tris += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		t.check(tris <= 3000, "a ripe %s plant has %d triangles (3,000 at most)" % [c.id, tris])


func _pad(id: String) -> UnlockPad:
	return t._node("World/Pads/Pad_" + id) as UnlockPad


func _level(id: StringName, n: int) -> void:
	GameState.upgrades[String(id)] = n
	GameState.set("_stat_cache", {})
	EventBus.upgrade_bought.emit(id, n)
	EventBus.pads_changed.emit()


func _full_stand() -> void:
	print("\n[review] a full stand says what it waits for")
	await t._fresh(1.0)
	GameState.flags["coach_done"] = true
	for id in [&"block_1", &"block_2", &"seeds_corn", &"corn_shelf", &"helper_hut", &"gate_woodlot", &"gate_quarry", &"stone_mill", &"flour_shelf",
			&"seeds_tomato", &"tomato_shelf", &"house_kitchen", &"sauce_kitchen", &"sauce_shelf", &"seeds_potato", &"potato_shelf", &"house_bakehouse", &"bakery"]:
		GameState.unlock(id)
	_level(&"stand_level", 3)
	GameState.unlock(&"stand_stall")
	EventBus.pads_changed.emit()
	await t._sim(1.0)
	var bread: UnlockData = GameState.unlocks[&"bread_shelf"]
	var shop: UnlockData = GameState.unlocks[&"stand_shop"]
	t.check(GameState.shelves_owned() == 6 and int(GameState.get_stat("shelf_slots")) == 6, "the stall's six places are taken (%d of %d)" % [GameState.shelves_owned(), int(GameState.get_stat("shelf_slots"))])
	t.check(GameState.waiting_for(bread) == "Farm Shop", "the bread shelf waits for the Farm Shop ('%s')" % GameState.waiting_for(bread))
	var pad := _pad("bread_shelf")
	t.check(pad != null and pad.is_shown() and pad.is_locked(), "its pad is shown, locked (it was hidden)")
	var paid := GameState.remaining_cost(bread)
	GameState.money = 5000
	t._teleport(pad.global_position)
	await t._sim(1.5)
	t.check(GameState.remaining_cost(bread) == paid and not GameState.is_unlocked(&"bread_shelf"), "and takes no money while it waits")
	t._teleport(pad.global_position + Vector3(0, 0, 6))
	var card: Dictionary = pad.call("_info")
	var needs := ""
	for r: Dictionary in card.get("rows", []):
		if str(r.get("label", "")) == "Needs":
			needs = str(r.get("value", ""))
	t.check(needs == "Farm Shop", "its card says: Needs Farm Shop ('%s')" % needs)
	# (play-test 26: the Farm Shop's pad waited here, locked, for "Stand Level
	# 5"; the stand's level is paid on that spot now, and the Shop's pad comes
	# when the level is there)
	var level_pad := t._node("World/Pads/UpgradePad_StandBuild") as UpgradePad
	t.check(GameState.waiting_for(shop) == "" and not _pad("stand_shop").is_shown() and level_pad.is_shown()
		and level_pad.global_position.distance_to(_pad("stand_shop").global_position) < 0.1,
		"on the Farm Shop's spot lies the pad of the stand's level, which the Shop waits for (level pad %s)" % level_pad.is_shown())
	# The journal's step for the shelf names the Farm Shop, and points at its pad.
	for g: GoalData in GameState.goals:
		if g.kind != &"unlock" or g.target != &"bread_shelf":
			GameState.goals_done[String(g.id)] = true
	var step := GoalTracker.coach_step()
	t.check(str(step.get("key", "")) == "First: %s" and str(step.get("arg", "")) == "Farm Shop" and step.get("pos") is Vector3
		and (step["pos"] as Vector3).distance_to(_pad("stand_shop").global_position) < 0.5,
		"the journal's step for the bread shelf: First: Farm Shop, at the Farm Shop's pad (%s %s)" % [step.get("key", ""), step.get("arg", "")])
	_level(&"stand_level", 5)
	GameState.unlock(&"stand_shop")
	EventBus.pads_changed.emit()
	await t._sim(1.0)
	t.check(GameState.waiting_for(bread) == "" and GameState.visible_pad_ids().has(&"bread_shelf") and not pad.is_locked(),
		"with the Farm Shop built the bread shelf can be bought (%d places)" % int(GameState.get_stat("shelf_slots")))
	# The Country Store: where the animals' products are sold, at the start of their line.
	var store: UnlockData = GameState.unlocks[&"stand_store"]
	var dear := 0
	for id in [&"cow_pen", &"dairy", &"pig_pen", &"sheep_pen", &"loom"]:
		dear = maxi(dear, 1 if (GameState.unlocks[id] as UnlockData).money_cost <= store.money_cost else 0)
	t.check(not store.material_costs.has("cloth") and dear == 0,
		"the Country Store takes no cloth and costs less than the Cow Barn (%s)" % GameState.format_money(store.money_cost))


## Follows the journal goal by goal: what each goal asks for can be done when
## its turn comes.
func _journal_order() -> void:
	print("\n[review] the journal's order can be followed")
	GameState.reset_state()
	var G := GameState
	var done := {}            # unlock and "restore_x" ids the journal has asked for so far
	var late := ""
	var no_room := ""
	var shelves := 1
	var slots := int(Config.BASE_STATS["shelf_slots"])
	var goal_of := {}
	for g: GoalData in G.goals:
		if g.kind == &"unlock":
			goal_of[g.target] = true
		elif g.kind == &"restore":
			goal_of[StringName("restore_" + String(g.target))] = true
	for g: GoalData in G.goals:
		if g.kind == &"restore":
			var r: RestorationData = G.restorations[g.target]
			for p: StringName in r.prerequisites:
				if goal_of.has(p) and not done.has(p):
					late += "%s before %s; " % [g.text, p]
			done[StringName("restore_" + String(g.target))] = true
		elif g.kind == &"unlock":
			var u: UnlockData = G.unlocks[g.target]
			for p: StringName in u.prerequisites:
				if goal_of.has(p) and not done.has(p):
					late += "%s before %s; " % [g.text, p]
			if u.kind == &"shelf":
				if shelves >= slots:
					no_room += "%s (%d of %d); " % [g.text, shelves, slots]
				shelves += 1
			slots += int(u.stat_effects.get("shelf_slots", 0))
			done[g.target] = true
	t.check(late == "", "no goal comes before a goal it needs (%s)" % late)
	t.check(no_room == "", "the stand has a free place when a shelf's goal comes (%s)" % no_room)
	var missing := ""
	for u: UnlockData in G.unlock_order:
		if (u.kind == &"shelf" or u.stage_group == &"stand") and not goal_of.has(u.id):
			missing += String(u.id) + " "
	t.check(missing == "", "every shelf and every stage of the stand has a goal (%s)" % missing)
	var ids := {}
	var twice := ""
	for g: GoalData in G.goals:
		if ids.has(g.id):
			twice += String(g.id) + " "
		ids[g.id] = true
	t.check(twice == "", "every goal has an id of its own (%s)" % twice)


func _journal_pays_in_any_order() -> void:
	print("\n[review] the journal pays a goal when it is met, in any order")
	await t._fresh(1.0, false, false)
	await t._sim(1.0)
	var first := GoalTracker.current()
	var logs: Array = GameState.goals.filter(func(g: GoalData) -> bool: return g.kind == &"produce" and g.target == &"log")
	var pay := 0
	for g: GoalData in logs:
		pay += g.reward_money
	var before := GameState.money
	GameState.produced_total["log"] = 12
	await t._sim(1.0)
	var closed := logs.all(func(g: GoalData) -> bool: return GameState.goals_done.has(String(g.id)))
	t.check(closed and GameState.money == before + pay, "logs chopped ahead of their turn: both log goals are paid (+%s)" % GameState.format_money(GameState.money - before))
	t.check(GoalTracker.current() == first, "and the journal still shows its first goal (%s)" % first.text)
	# Later.
	t.check(not GoalTracker.can_put_off(), "during the first steps a goal cannot be put off")
	GoalTracker.later()
	t.check(GoalTracker.current() == first, "(Later does nothing then)")
	GameState.flags["coach_done"] = true
	GoalTracker.later()
	var second := GoalTracker.current()
	t.check(second != first and not GameState.goals_done.has(String(first.id)), "Later: the journal shows the next goal (%s); the first stays open" % second.text)
	before = GameState.money
	GameState.unlock(first.target)
	await t._sim(1.0)
	t.check(GameState.goals_done.has(String(first.id)) and GameState.money == before + first.reward_money and GoalTracker.later_ids().is_empty(),
		"a goal put off is still paid when it is met (+%s)" % GameState.format_money(GameState.money - before))
	# Everything else put off: the journal comes back to the oldest.
	var guard := 0
	second = GoalTracker.current()
	while guard < 200:
		guard += 1
		GoalTracker.later()
	var open := GameState.goals.filter(func(g: GoalData) -> bool: return not GameState.goals_done.has(String(g.id))).size()
	t.check(GoalTracker.current() != null and GoalTracker.later_ids().size() == open, "every goal put off: the journal still shows one (%s)" % GoalTracker.current().text)
	# The journal's page has the button.
	var hud := t.get_tree().get_first_node_in_group("hud")
	GameState.flags.erase(GoalTracker.LATER)
	var shown := GoalTracker.current()
	var journal: Node = hud.call("journal_panel") if hud != null and hud.has_method("journal_panel") else null
	if journal != null:
		journal.call("open")
		await t._sim(0.3)
		var btn := journal.find_child("Later", true, false) as Button
		t.check(btn != null and btn.is_visible_in_tree(), "the journal's goal has a Later button")
		if btn != null:
			btn.pressed.emit()
			await t._sim(0.3)
			t.check(GoalTracker.current() != shown, "pressing it shows the next goal (%s)" % GoalTracker.current().text)
		journal.call("close")
		await t._sim(0.3)
	# A farm loaded with goals already met (a goal added by an update): closed, not paid.
	GoalTracker.reset()
	GameState.flags.erase(GoalTracker.LATER)
	var late: GoalData = null
	for g: GoalData in GameState.goals:
		if g.kind == &"produce" and g.target == &"plank":
			late = g
	GameState.produced_total["plank"] = late.count
	before = GameState.money
	await t._sim(1.0)
	t.check(GameState.goals_done.has(String(late.id)) and GameState.money == before, "a goal already met when the farm is loaded is closed without a reward")


func _prices() -> void:
	print("\n[review] prices rise along the farm")
	var G := GameState
	for kind: StringName in [&"field", &"seeds", &"shelf", &"building"]:
		var last := 0
		var falls := ""
		var line := ""
		for u: UnlockData in G.unlock_order:
			if u.kind != kind or u.track != &"main" and kind != &"field":
				continue
			line += "%d " % u.money_cost
			if u.money_cost < last:
				falls += "%s %d after %d; " % [u.id, u.money_cost, last]
			last = u.money_cost
		t.check(falls == "", "%s prices never fall (%s%s)" % [kind, line, falls])
	var seeds := (G.unlocks[&"seeds_kale"] as UnlockData).money_cost
	var cheap := ""
	for id in [&"house_caldo_room", &"caldo_pot", &"caldo_shelf", &"carrier_caldo_shelf"]:
		if (G.unlocks[id] as UnlockData).money_cost < seeds:
			cheap += "%s %d; " % [id, (G.unlocks[id] as UnlockData).money_cost]
	t.check(cheap == "", "the caldo line costs no less than the kale seeds, %s (%s)" % [G.format_money(seeds), cheap])
	# (play-test 25: the gardeners are field hands now, like the harvesters)
	var g1 := (G.unlocks[&"field_hand_3"] as UnlockData).money_cost
	var g2 := (G.unlocks[&"field_hand_4"] as UnlockData).money_cost
	t.check(g1 <= 2 * (G.unlocks[&"carrier_sauce_shelf"] as UnlockData).money_cost and g2 <= 5 * (G.unlocks[&"carrier_bread_shelf"] as UnlockData).money_cost,
		"the field hands cost what the workers hired beside them cost (%s, %s)" % [G.format_money(g1), G.format_money(g2)])


func _grass() -> void:
	print("\n[review] tall grass: cut standing in it, whatever the journal asks (play-test 26)")
	await t._fresh(1.0, false, false)
	GameState.flags["coach_done"] = true
	var player: Player = GameState.player()
	var area := t._node("World/Gather/TallGrass") as GatherArea
	var copse: GatherArea = null
	for a: GatherArea in t.get_tree().get_nodes_in_group("gather_areas"):
		if a.item_id() == &"log" and a.gate_id == &"":
			copse = a
	t.check(GatherArea.grass_wanted(t.get_tree()) > 0 and area.player_gathers(), "first steps (the journal asks for grass): the farmer cuts it")
	for g: GoalData in GameState.goals:
		if g.kind == &"produce" and (g.target == &"cut_grass" or g.target == &"scraps"):
			GameState.goals_done[String(g.id)] = true
	# The user: "sometimes we cant do something because we have another goal,
	# for example i found that sometimes i cant collect grass".
	t.check(GatherArea.grass_wanted(t.get_tree()) == 0 and area.player_gathers(), "no block yet and the goals done: the farm wants none, the farmer may still cut it")
	# Running through the tall grass cuts none (it filled the basket on the way to the copse).
	var spot := area.nearest_ready(player.global_position)
	t._teleport(spot + Vector3(-3.5, 0, 0))
	await t._sim(0.1)
	player.auto_move = spot + Vector3(3.5, 0, 0)
	var guard := 0
	while guard < 300 and player.global_position.distance_to(spot + Vector3(3.5, 0, 0)) > 0.5:
		guard += 1
		await t.get_tree().physics_frame
	player.auto_move = null
	t.check(player.stack.count(&"cut_grass") == 0, "running through the tall grass cuts none (%d)" % player.stack.count(&"cut_grass"))
	t._teleport(area.nearest_ready(player.global_position))
	await t._sim(2.5)
	t.check(player.stack.count(&"cut_grass") > 0, "standing in it cuts it, with no goal asking (%d)" % player.stack.count(&"cut_grass"))
	var card: Dictionary = area.call("_info")
	var note := ""
	for r: Dictionary in card.get("rows", []):
		note += str(r.get("note", ""))
	t.check(note == "", "the grass's card has no \"leaves it standing\" note any more")
	while player.stack.total() > 0:
		player.stack.pop_matching(func(_x: StringName) -> bool: return true)
	# The way to the copse: the basket keeps its room for logs.
	var room: int = player.stack.get_capacity() - player.stack.total()
	t._teleport(copse.nearest_ready(player.global_position) + Vector3(0.9, 0, 0))
	await t._sim(4.0)
	t.check(room == player.stack.get_capacity() and player.stack.count(&"log") > 0, "then the copse: the whole basket is free for logs (%d logs)" % player.stack.count(&"log"))
	while player.stack.total() > 0:
		player.stack.pop_matching(func(_x: StringName) -> bool: return true)
	# What the farm wants (the mower and the pacing bot go by it): a block of
	# four wild cells wants four scraps, and never more than half a basket.
	GameState.unlock(&"block_1")
	await t._sim(0.3)
	var f := t._node("World/Fields/Block1") as Field
	var wild := f.count_state(Field.WILD) + f.count_state(Field.DUG)
	t.check(wild > 0 and GatherArea.grass_wanted(t.get_tree()) == wild, "a new block with %d wild cells wants %d cut grass" % [wild, GatherArea.grass_wanted(t.get_tree())])
	t._teleport(t.AWAY)
	await t._sim(0.2)
	for id in [&"block_2", &"block_3", &"block_4", &"block_5"]:
		GameState.unlock(id)
	await t._sim(0.4)
	var half := maxi(player.stack.get_capacity() / 2, 4)
	t.check(Field.scraps_needed(t.get_tree()) > half and GatherArea.grass_wanted(t.get_tree()) == half,
		"five blocks want %d scraps: %d cut grass is wanted, half a basket of %d" % [Field.scraps_needed(t.get_tree()), GatherArea.grass_wanted(t.get_tree()), player.stack.get_capacity()])
	for i in half:
		player.stack.push(&"cut_grass")
	t.check(GatherArea.grass_wanted(t.get_tree()) == 0 and area.player_gathers(), "with %d in the basket the farm wants no more (the farmer may cut on)" % half)
	while player.stack.total() > 0:
		player.stack.pop_matching(func(_x: StringName) -> bool: return true)


func _small_fixes() -> void:
	print("\n[review] small fixes")
	var cells := 0
	for u: UnlockData in GameState.unlock_order:
		if u.kind == &"field":
			cells += Field.GRID * Field.GRID
	var top := int(Config.engagement.combo_steps[Config.engagement.combo_steps.size() - 1])
	var flow: AchievementData = null
	for a: AchievementData in Achievements.list:
		if a.param == &"combo_best":
			flow = a
	t.check(flow != null and flow.target == top and top <= cells / 2, "the top harvest combo, %d, is within reach of a farm of %d cells, and In the Flow asks for it" % [top, cells])
	t.check(not (GameState.unlocks[&"block_1"] as UnlockData).description.contains("nine"), "Farm Block 1 no longer speaks of nine cells")
	# A material before its workshop.
	await t._fresh(1.0)
	t.check(GameState.maker_to_build(&"plank") == "Sawmill" and GameState.maker_to_build(&"brick") == "Brick Kiln" and GameState.maker_to_build(&"log") == "",
		"planks need the Sawmill and bricks the Brick Kiln first; logs need nothing ('%s', '%s')" % [GameState.maker_to_build(&"plank"), GameState.maker_to_build(&"brick")])
	for id in [&"block_2", &"seeds_corn", &"gate_woodlot", &"gate_quarry", &"helper_hut", &"stone_mill", &"flour_shelf", &"seeds_tomato", &"house_kitchen", &"sauce_kitchen", &"seeds_potato"]:
		GameState.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.6)
	var card: Dictionary = _pad("house_bakehouse").call("_info")
	var first := ""
	for r: Dictionary in card.get("rows", []):
		if str(r.get("label", "")) == "First":
			first = str(r.get("value", ""))
	t.check(first == "Sawmill", "the Bakehouse's pad (planks, no Sawmill yet) says: First Sawmill ('%s')" % first)
	GameState.complete_restoration(&"sawmill")
	await t._sim(0.6)
	t.check(GameState.maker_to_build(&"plank") == "", "with the Sawmill restored planks need nothing first")


## The user's report with the review: the card of the cashier stood in the top
## half of a phone, short and scrolling. Cards are in the middle now, the
## toolbar steps aside for them, and sideways their rows stand two abreast.
func _cards() -> void:
	print("\n[review] a tapped thing's card stands in the middle and needs no scrolling")
	await t._fresh(1.0)
	for id in [&"block_2", &"seeds_corn", &"helper_hut", &"cashier", &"stone_mill"]:
		GameState.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.8)
	var root := t.get_tree().root
	var old_size := root.size
	var old_anim := FitPanel.animate
	FitPanel.animate = false
	var hud := t.get_tree().get_first_node_in_group("hud")
	var info: InfoCard = hud.call("info_card")
	var bar := hud.get("_toolbar") as Control
	var taps := {}
	for h: Node in t.get_tree().get_nodes_in_group("helpers"):
		if String(h.name) == "Cashier":
			taps["the cashier"] = h.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is Tappable)
	for b: Node in t.get_tree().get_nodes_in_group("buildings"):
		if String(b.name) == "StoneMill":
			taps["the Stone Mill"] = b.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is Tappable)
	for sh: Shelf in t.get_tree().get_nodes_in_group("shelves"):
		if sh.item != null and sh.item.id == &"carrot":
			taps["the carrot shelf"] = sh.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is Tappable)
	t.check(taps.size() == 3 and taps.values().all(func(a: Array) -> bool: return a.size() > 0), "the cashier, the Stone Mill and the carrot shelf can be tapped (%s)" % str(taps.keys()))
	for size: Vector2i in [Vector2i(390, 844), Vector2i(844, 390)]:
		root.size = size
		for i in 4:
			await t.get_tree().process_frame
		var view := t.get_viewport().get_visible_rect().size
		var m := UiKit.safe_margins(t.get_viewport())
		var centre := Vector2(m.x + (view.x - m.x - m.z) * 0.5, m.y + (view.y - m.y - m.w) * 0.5)
		for what: String in taps:
			if (taps[what] as Array).is_empty():
				continue
			info.open(taps[what][0])
			for i in 6:
				await t.get_tree().process_frame
			var paper := info.paper()
			var r := paper.card.get_global_rect()
			var scrolls := paper.body().more_below() or paper.body().more_above() or paper.body().scroll.get_v_scroll_bar().visible
			t.check(absf(r.get_center().x - centre.x) <= 1.5 and absf(r.get_center().y - centre.y) <= 1.5 and not scrolls,
				"%dx%d: the card of %s is in the middle of the screen and does not scroll (%s, middle %s%s)" % [size.x, size.y, what, r, centre, (", scrolls: %.0f needed in %.0f" % [paper.content.get_combined_minimum_size().y, paper.body().size.y]) if scrolls else ""])
			if scrolls:
				for c: Control in paper.content.get_children() + info.get("_rows").get_children() + paper.footer.get_children():
					print("      ", c.get_class(), " ", c.size, " ", c.get_child_count())
			var over := r.grow(6.0).intersects(bar.get_global_rect())
			t.check(bar.visible != over, "%dx%d: the toolbar %s while the card of %s is open" % [size.x, size.y, "steps aside" if over else "stays", what])
			if size.x > size.y:
				var paired := 0
				for line in info.get("_rows").get_children():
					if line is HBoxContainer and line.get_child_count() == 2:
						paired += 1
				# (play-test 25: a worker's "Now" row has the card's whole width;
				# the rows that share a line are the others)
				var halves := 0
				for row: Dictionary in ((taps[what][0] as Tappable).info().get("rows", []) as Array):
					if not row.has("note") and not bool(row.get("wide", false)):
						halves += 1
				t.check(info.two_columns() and paired >= mini(2, halves / 2) and paired >= 1, "%dx%d: sideways, the rows of %s stand two abreast (%d lines of two)" % [size.x, size.y, what, paired])
			info.close()
			for i in 3:
				await t.get_tree().process_frame
			t.check(bar.visible, "%dx%d: the toolbar is back when the card of %s is closed" % [size.x, size.y, what])
	root.size = old_size
	FitPanel.animate = old_anim
	for i in 3:
		await t.get_tree().process_frame
