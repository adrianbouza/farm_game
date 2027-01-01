extends RefCounted
## Play-test 19: the Seed Hut has no beds (any upgrade put the workers' beds
## in it); a bag of seed sows the four cells of a block; upgrades are reached
## in three ways (the Upgrades menu, a tap on the building, a pad): a pad
## outside a building pays its own next stage, a pad inside opens what is
## sold there, things with no inside have no pad; the Seed Hut has stages of
## its own that let its upgrades go further; a shelf is made bigger from its card.
## Called by tests/v5_tests.gd (also with --v5); `--p19` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _beds()
	await _bags()
	await _pads()
	await _stages()
	await _shelves()
	await _progress()


func _pad(pad_name: String) -> UpgradePad:
	return t._node("World/Pads/" + pad_name) as UpgradePad


func _buy(id: StringName, levels: int = 1) -> void:
	for i in levels:
		GameState.upgrades[String(id)] = GameState.get_upgrade_level(id) + 1
		GameState.set("_stat_cache", {})
		EventBus.upgrade_bought.emit(id, GameState.get_upgrade_level(id))


func _beds() -> void:
	print("\n[play-test 19] only the Workers Hut has beds")
	await t._fresh(1.0)
	for id: StringName in [&"block_1", &"block_2", &"seeds_corn", &"seed_hut", &"helper_hut"]:
		GameState.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.6)
	var seed := t._node("World/Buildings/SeedHut") as InteriorBuilding
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	_buy(&"fertiliser")
	_buy(&"bigger_basket")
	_buy(&"seed_hut_build")
	await t._sim(0.4)
	t.check(seed.get_node_or_null("Beds") == null, "upgrades bought while the Seed Hut stands put no beds in it")
	t.check(hut.get_node_or_null("Beds") != null and hut.beds() == 3, "the Workers Hut has its three beds")
	_buy(&"bigger_hut")
	await t._sim(1.2)
	t.check(seed.get_node_or_null("Beds") == null and hut.beds() == 6, "Bigger Hut adds beds to the Workers Hut only (%d)" % hut.beds())


func _bags() -> void:
	print("\n[play-test 19] a bag of seed sows the four cells of a block")
	await t._fresh(1.0, false, false)
	GameState.unlock(&"block_1")
	EventBus.pads_changed.emit()
	await t._sim(0.4)
	var f := t._node("World/Fields/Block1") as Field
	var player := t._player as Player
	t._teleport(Vector3(0, 0, 14))
	for i in f.cell_count():
		f.dig(i)
	t.check(Field.BAG_CELLS == 4 and f.count_state(Field.DUG) == 4, "a block has four cells, all dug")
	t.check(SeedStall.seed_price(&"carrot") == 8 and SeedStall.seed_price(&"corn") == 12, "a bag costs what four one-cell packets did ($%d carrots, $%d corn)" % [SeedStall.seed_price(&"carrot"), SeedStall.seed_price(&"corn")])
	f.compost(0)
	f.compost(1)
	t.check(not f.wants_bag(&"corn") and f.wants_bag(&"carrot") and f.sow(&"corn") == -1, "a block takes a bag of its own crop only")
	player.stack.clear()
	player.stack.push(&"seed_carrot")
	player.stack.push(&"seed_carrot")
	t._teleport(f.to_global(f.cell_position(0)))
	await t._sim(1.2)
	t.check(f.cell_state(0) == Field.GROWING and f.cell_state(1) == Field.GROWING, "standing in the block with a bag plants every composted cell of the block")
	t.check(player.stack.count(&"seed_carrot") == 1 and f.seed_left() == 2, "one bag is opened, and seed for two cells stays with the block (%d bags left, seed for %d)" % [player.stack.count(&"seed_carrot"), f.seed_left()])
	var planted := int(GameState.counters.get("planted", 0))
	f.compost(2)
	t.check(f.cell_state(2) == Field.GROWING and f.seed_left() == 1, "a cell composted later is planted from the same bag at once")
	t._teleport(f.to_global(f.cell_position(3)))
	await t._sim(0.4)
	t.check(player.stack.count(&"seed_carrot") == 1 and f.cell_state(3) == Field.DUG, "the second bag is not opened while the block has seed left")
	f.compost(3)
	t.check(f.count_state(Field.GROWING) == 4 and f.seed_left() == 0, "the fourth cell uses the bag up")
	t.check(int(GameState.counters.get("planted", 0)) - planted == 2, "every cell still counts as planted")
	# The seed left is saved with the block.
	f.state()["seed"] = 3
	f.state()["seed_crop"] = "carrot"
	t.check(f.seed_left() == 3 and f.seed_crop() == &"carrot" and not f.wants_bag(&"carrot"), "seed left on a block is kept in its saved state")
	f.state()["seed"] = 0
	var info: Dictionary = (t._node("World/Buildings/SeedHut").get_parent().get_tree().get_nodes_in_group("seed_stalls")[0] as SeedStall).call("_info")
	t.check(String(info.get("description", "")).contains("whole block") or String(info.get("description", "")).contains("Not for sale"), "the seed counter's card says a bag sows a whole block")


func _pads() -> void:
	print("\n[play-test 19] upgrade pads: outside for the building, inside for what it sells")
	await t._fresh(1.0, false, false)
	var G := GameState
	var pads := t.get_tree().get_nodes_in_group(UpgradePad.GROUP)
	var inside := 0
	var outside := 0
	var stations := {}
	for p: UpgradePad in pads:
		stations[String(p.station().name)] = true
		if p.pays():
			outside += 1
			# (play-test 26: the Stone Mill's opens its panel; only buildings' own upgrades are paid on a pad)
			t.check(p.data.building, "the pad outside the %s pays the building's own upgrade (%s)" % [p.station().title, p.upgrade_id])
		else:
			inside += 1
	# (play-test 26: the Stone Mill's pad opens its panel; the Farm Stand's level has the third pad outside)
	t.check(inside == 6 and outside == 3, "six pads that open a panel, three outside: the huts' own stages and the Farm Stand's level (%d, %d)" % [inside, outside])
	var with_inside := ["Farmhouse", "WorkersHut", "SeedHut", "OldBarn", "Counter", "StoneMillUpgrades"]
	var extra := []
	for s: UpgradeStation in t.get_tree().get_nodes_in_group(UpgradeStation.GROUP):
		if stations.has(String(s.name)) != with_inside.has(String(s.name)):
			extra.append(String(s.name))
	t.check(extra.is_empty(), "the other workshops, hórreos and the Loading Bay have no pad: they are tapped %s" % str(extra))
	var hut_in := _pad("UpgradePad_Hut")
	var hut_out := _pad("UpgradePad_HutBuild")
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	t.check(hut.on_floor(hut_in.global_position) and not hut.on_floor(hut_out.global_position), "the hut's own pad is outside its walls, the other one inside")
	var seed := t._node("World/Buildings/SeedHut") as InteriorBuilding
	t.check(seed.on_floor(_pad("UpgradePad_SeedHut").global_position) and not seed.on_floor(_pad("UpgradePad_SeedHutBuild").global_position), "the same at the Seed Hut")
	await t._sim(0.3)
	var shown := 0
	for p: UpgradePad in pads:
		if p.is_shown():
			shown += 1
	t.check(shown == 0, "no upgrade pad during the first steps (%d)" % shown)
	G.flags["coach_done"] = true
	for id: StringName in [&"block_1", &"block_2", &"seeds_corn", &"seed_hut", &"helper_hut"]:
		G.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(1.2)
	t.check(hut_in.is_shown() and hut_out.is_shown() and _pad("UpgradePad_Stand").is_shown(), "after them, the pads of the buildings that stand show")
	t.check(not _pad("UpgradePad_Barn").is_shown() and not _pad("UpgradePad_Farmhouse").is_shown(), "the Old Barn's and the Farmhouse's wait for their walls: a ruin has no inside")
	G.unlock(&"house_kitchen")
	EventBus.pads_changed.emit()
	await t._sim(1.2)
	var house := t._node("World/Buildings/Farmhouse") as InteriorBuilding
	t.check(_pad("UpgradePad_Farmhouse").is_shown() and house.on_floor(_pad("UpgradePad_Farmhouse").global_position), "the Farmhouse's shows on its floor once the house stands")
	# The inside pad opens the building's panel.
	var hud := t.get_tree().get_first_node_in_group("hud")
	var panel: FitPanel = hud.call("upgrade_panel")
	t._teleport(hut_in.global_position)
	await t._sim(0.8)
	t.check(panel.is_open() and panel.call("station") == hut_in.station(), "standing on the pad inside the Workers Hut opens its panel (hiring and training)")
	panel.close()
	await t._sim(0.8)
	t.check(not panel.is_open(), "closed, it stays closed while the farmer stands there")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.3)
	t._teleport(hut_in.global_position)
	await t._sim(0.8)
	t.check(panel.is_open(), "a step off and on opens it again")
	panel.close()
	# The outside pad pays the next stage: money and materials.
	var player := t._player as Player
	player.stack.clear()
	G.money = 1000
	t._teleport(hut_out.global_position)
	await t._sim(3.5)
	# (play-test 20: the pad keeps what it is given: the money goes in, the
	# level waits for its logs and stone)
	t.check(G.get_upgrade_level(&"bigger_hut") == 0 and G.money == 1000 - 60, "without the logs and stone the hut's pad takes the money and waits ($%d)" % G.money)
	t.check(hut_out.border.active, "its border shows the farmer is on it")
	var hut_mats := G.upgrade_materials(G.upgrade_defs[&"bigger_hut"])
	for key in hut_mats:
		for i in int(hut_mats[key]):
			player.stack.push(StringName(key))
	await t._sim(3.0)
	# (the farmer still stands there: after a moment the next stage starts to take its money)
	t.check(G.get_upgrade_level(&"bigger_hut") == 1 and G.money + G.upgrade_paid(G.upgrade_defs[&"bigger_hut"]) == 1000 - 60 and player.stack.total() == 0,
		"with them the level is paid: $60, logs and stone (level %d, $%d, %d carried)" % [G.get_upgrade_level(&"bigger_hut"), G.money, player.stack.total()])
	t._teleport(Vector3(0, 0, 14))
	await t._sim(1.5)
	t.check(hut.grow_tier() == 1 and hut.look_tier() == BuildingLook.PATCHED, "the hut is rebuilt bigger and mended")
	t.check(hut.on_floor(hut_in.global_position) and not hut.on_floor(hut_out.global_position), "both pads are still on their side of the wall")
	# A tap and the menu still lead to the same panel.
	hud.call("open_station", hut_in.station())
	await t._sim(0.3)
	t.check(panel.is_open() and panel.call("station") == hut_in.station(), "a tap on the building opens the same panel")
	panel.close()
	hud.call("open_upgrades_menu")
	await t._sim(0.3)
	t.check(panel.is_open() and panel.call("is_menu"), "and the Upgrades menu lists the buildings")
	panel.close()
	await t._sim(0.2)


func _stages() -> void:
	print("\n[play-test 19] the Seed Hut's own stages")
	await t._fresh(1.0)
	var G := GameState
	G.flags["coach_done"] = true
	for id: StringName in [&"block_1", &"block_2", &"seeds_corn", &"seed_hut", &"helper_hut", &"block_3"]:
		G.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.8)
	var seed := t._node("World/Buildings/SeedHut") as InteriorBuilding
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	var build: UpgradeData = G.upgrade_defs[&"seed_hut_build"]
	var fert: UpgradeData = G.upgrade_defs[&"fertiliser"]
	t.check(build.building and build.max_level == 3 and (G.upgrade_defs[&"bigger_hut"] as UpgradeData).building, "the Seed Hut and the Workers Hut each have an upgrade of their own")
	t.check(seed.look_tier() == BuildingLook.RUIN, "just paid for, the Seed Hut is the ruin put to use")
	_buy(&"fertiliser", 3)
	_buy(&"team_spirit", 3)
	await t._sim(0.4)
	t.check(seed.look_tier() == BuildingLook.RUIN and hut.look_tier() == BuildingLook.RUIN, "what is sold inside no longer rebuilds a hut")
	G.money = 100000
	var player := t._player as Player
	player.stack.clear()
	for i in 6:
		player.stack.push(&"log")
	# (play-test 20: the first stage takes stone too)
	for i in int(G.upgrade_materials(build).get("stone", 0)):
		player.stack.push(&"stone")
	t.check(G.upgrade_capped(fert) and not G.can_buy_upgrade(fert) and G.cap_upgrade(fert) == build, "Fertiliser stops at level 3 until the hut's next stage")
	t.check(not G.upgrade_capped(G.upgrade_defs[&"seed_deals"]), "an upgrade under the cap is sold as before")
	# The pad by the door pays the stage.
	var pad := _pad("UpgradePad_SeedHutBuild")
	t.check(pad.is_shown() and pad.tile.caption_text().contains("90"), "the pad by the Seed Hut's door asks $90 (%s)" % pad.tile.caption_text())
	t._teleport(pad.global_position)
	await t._sim(3.5)
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.5)
	# (the sixth log is over: carried still, or already given to the next stage)
	t.check(G.get_upgrade_level(&"seed_hut_build") == 1 and seed.look_tier() == BuildingLook.PATCHED
		and player.stack.count(&"log") + G.upgrade_delivered(build, &"log") == 1 and player.stack.count(&"stone") == 0,
		"standing on it mends the hut for $90, 5 logs and its stone (level %d, %d logs left)" % [G.get_upgrade_level(&"seed_hut_build"), player.stack.count(&"log")])
	t.check(not G.upgrade_capped(fert) and int(G.get_stat("seed_hut_cap")) == 6, "and Fertiliser can go on to level 6")
	_buy(&"seed_hut_build")
	await t._sim(0.4)
	t.check(seed.look_tier() == BuildingLook.BUILT, "the second stage builds it in stone")
	_buy(&"seed_hut_build")
	await t._sim(0.6)
	t.check(seed.look_tier() == BuildingLook.FINE and not pad.is_shown(), "the third makes it fine, and the pad goes: the hut is fully grown")
	t.check(not G.upgrade_capped(fert) and int(G.get_stat("seed_hut_cap")) >= fert.max_level, "nothing sold inside is held back any more")
	# The panel: the building's stage first; a stage pad's row at the Farm Stand.
	var hud := t.get_tree().get_first_node_in_group("hud")
	var panel: FitPanel = hud.call("upgrade_panel")
	G.upgrades.erase("seed_hut_build")
	G.set("_stat_cache", {})
	hud.call("open_station", pad.station())
	await t._sim(0.3)
	var rows: Node = panel.get("_rows")
	var first := rows.get_child(0) if rows.get_child_count() > 0 else null
	# (play-test 25: the hut's own stage is on its pad outside and not in the list)
	t.check(first != null and rows.get_node_or_null("Packet_seed_hut_build") == null and rows.get_node_or_null("Packet_fertiliser") != null,
		"the Seed Hut's panel lists what it sells, not the hut's own stage (first row %s)" % (first.name if first != null else &"-"))
	panel.close()
	await t._sim(0.2)
	G.unlock(&"gate_woodlot")
	EventBus.pads_changed.emit()
	await t._sim(0.3)
	hud.call("open_station", _pad("UpgradePad_Stand").station())
	await t._sim(0.3)
	rows = panel.get("_rows")
	# (play-test 25: no card that only points to the stage's pad outside)
	t.check(rows.get_node_or_null("Stage_stand_stall") == null and rows.get_child_count() >= 2, "the Farm Stand's panel has no card for its next stage (%d rows)" % rows.get_child_count())
	panel.close()
	await t._sim(0.2)


func _shelves() -> void:
	print("\n[play-test 19] a shelf is made bigger from its card")
	await t._fresh(1.0)
	var G := GameState
	var shelf: Shelf = null
	for s: Shelf in t.get_tree().get_nodes_in_group("shelves"):
		if s.item.id == &"carrot":
			shelf = s
	t.check(shelf != null and shelf.get_capacity() == 6 and shelf.size_level() == 0, "the carrot shelf holds 6")
	G.money = 0
	t.check(not shelf.can_enlarge() and not shelf.enlarge(), "a bigger shelf costs money ($%d)" % shelf.size_cost())
	var card: Dictionary = (shelf.get_children().filter(func(c: Node) -> bool: return c is Tappable)[0] as Tappable).info()
	t.check((card.get("buttons", []) as Array).size() == 1 and String(card["buttons"][0]["text"]).contains("+6"), "its card has the button")
	G.money = 5000
	var cost := shelf.size_cost()
	t.check(shelf.enlarge() and shelf.get_capacity() == 12 and G.money == 5000 - cost, "bought, it holds 6 more (%d) for $%d" % [shelf.get_capacity(), cost])
	t.check(shelf.get_node_or_null("Boards") != null, "and shows a new board along its front")
	# (play-test 25: six sizes, and no Wide Shelves beside them)
	G.money = 100000
	for i in Shelf.SIZE_MAX - 1:
		shelf.enlarge()
	t.check(shelf.size_level() == Shelf.SIZE_MAX and Shelf.SIZE_MAX == 6 and not shelf.enlarge() and shelf.get_capacity() == 42, "six sizes, then it is full grown (%d)" % shelf.get_capacity())
	t.check(int(G.shelf_levels.get("carrot", 0)) == 6, "the size is saved with the farm")
	var data := SaveManager.build_save()
	t.check(int((data.get("shelf_levels", {}) as Dictionary).get("carrot", 0)) == 6, "and written to the save file")
	G.shelf_levels = {}
	SaveManager.apply_save(data, false)
	t.check(int(G.shelf_levels.get("carrot", 0)) == 6, "and read back from it")


func _progress() -> void:
	print("\n[play-test 19] the way through the game")
	await t._fresh(1.0)
	var G := GameState
	# Everything on offer can be reached: an upgrade that is capped names a
	# building stage that exists and is sold at the same building.
	var ok := true
	for u in G.upgrade_order:
		if u.cap_stat == "":
			continue
		# (play-test 26: the Farm Stand's level is held back by the stand's
		# stages, which are built on the same pad: they lift it to its top)
		if u.cap_stat == "stand_cap":
			var top := int(Config.BASE_STATS.get("stand_cap", 0))
			for s in G.unlock_order:
				top += int(s.stat_effects.get("stand_cap", 0))
			if top < u.max_level:
				ok = false
			continue
		var b := G.cap_upgrade(u)
		if b == null or b.tab != u.tab or int(Config.BASE_STATS.get(u.cap_stat, 0)) + b.max_level * int(b.effect_per_level) < u.max_level:
			ok = false
	t.check(ok, "every capped upgrade has a building stage, sold beside it, that lets it reach its top level")
	# An older farm keeps the look its Seed Hut had earned.
	var old := {"version": 13, "upgrades": {"fertiliser": 2, "seed_deals": 1}, "unlocked": ["block_1", "seed_hut"]}
	var out: Dictionary = SaveManager.migrate(old)
	t.check(int(out["version"]) == Config.SAVE_VERSION and Config.SAVE_VERSION >= 14 and int((out["upgrades"] as Dictionary).get("seed_hut_build", 0)) == 2,
		"a version 13 farm whose Seed Hut was built in stone keeps it: stage %d" % int((out["upgrades"] as Dictionary).get("seed_hut_build", 0)))
	var plain: Dictionary = SaveManager.migrate({"version": 13, "upgrades": {"bigger_basket": 3}})
	t.check(not (plain["upgrades"] as Dictionary).has("seed_hut_build"), "a farm with no seed upgrades starts at the ruin")
	for id: String in ["unlock_seed_hut", "unlock_helper_hut", "counter_shelf_enlarged_1", "upgrade_seed_hut_build"]:
		var found := false
		for g in G.goals:
			if String(g.id) == id:
				found = true
		t.check(found, "the Farm Journal has the goal %s" % id)
	var said := false
	for r: Array in JournalPanel.GUIDE:
		if String(r[2]).contains("bag") and String(r[2]).contains("block"):
			said = true
	t.check(said, "How it works explains the seed bag")
