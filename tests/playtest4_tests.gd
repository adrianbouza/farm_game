extends RefCounted
## Play-test 4: the round upgrade pad (no sign over the entrance), worker faces
## in the Workers Hut, output tables that show their goods after a load; the
## farming cycle (dig, compost, plant, regrow), the Seed Shed's stalls, scraps
## from bins and animals, the vehicles at the Farmhouse, the Barn, workshop
## speed upgrades, the tip cards and the stone boundary walls.
## Called by tests/v5_tests.gd (also with --v5).

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _upgrade_pad()
	await _worker_faces()
	await _tables_after_load()
	await _farming_cycle()
	await _seed_stalls()
	await _scraps()
	await _vehicles()
	await _barn()
	_workshop_speed()
	await _tips()
	await _walls()


func _upgrade_pad() -> void:
	print("\n[play-test 4] nothing floats over a building until something can be bought")
	await t._fresh(1.0)
	var st := t._node("World/Stations/Farmhouse") as UpgradeStation
	t.check(st.get_node_or_null("Badge") == null and st.find_children("*", "Sprite3D", true, false).is_empty(),
		"no icon floats over the building's entrance")
	GameState.money = 0
	await t._sim(0.6)
	t.check(not st.ready_to_buy and not (st.get_node("Marker") as Node3D).visible, "with nothing to buy there is no arrow")
	GameState.money = 100000
	await t._sim(0.6)
	t.check(st.ready_to_buy and (st.get_node("Marker") as Node3D).visible, "with something to buy an arrow floats over the roof")


func _worker_faces() -> void:
	print("\n[play-test 4] the Workers Hut shows each worker's face")
	await t._fresh(1.0)
	GameState.money = 100000
	GameState.unlock(&"helper_hut")
	GameState.unlock(&"harvester_carrot_1")
	for id: StringName in [&"block_2", &"seeds_wheat", &"wheat_shelf"]:
		GameState.unlock(id)
	await t._sim(0.3)
	(t._node("World/Stations/WorkersHut") as UpgradeStation).open_panel()
	await t._sim(0.3)
	var panel: FitPanel = t.get_tree().get_first_node_in_group("hud").call("upgrade_panel")
	panel.call("_select_tab", "Team")
	var faces := panel.find_children("Face", "CharacterPortrait", true, false)
	t.check(faces.size() == 1, "the Team tab shows the worker's face, not a tool (%d faces)" % faces.size())
	panel.call("_select_tab", "Hire")
	t.check(panel.find_children("Face", "CharacterPortrait", true, false).size() > 0, "the Hire tab shows who will come")
	panel.call("close")


func _tables_after_load() -> void:
	print("\n[play-test 4] goods on output tables after loading a save")
	await t._fresh(1.0)
	var pile := PileContainer.new()
	pile.persistent = false
	pile.set_item_type(&"jam")
	pile.capacity = 6
	t.get_tree().current_scene.add_child(pile)
	for i in 3:
		pile.push(&"jam")
	Furniture.dress_output(pile, &"jam")     # as a workshop does, after restoring the saved jars
	var top := Furniture.top("table")
	var ok := true
	for vis in pile.visuals:
		ok = ok and vis != null and vis.dest.y >= top - 0.01
	t.check(ok, "jars restored before the table is set up still sit on the table (top %.2f)" % top)
	pile.queue_free()


func _block(k: int) -> Field:
	return t._node("World/Fields/Block%d" % k) as Field


func _first(f: Field, state: int) -> int:
	for i in f.cell_count():
		if f.cell_state(i) == state:
			return i
	return -1


func _farming_cycle() -> void:
	print("\n[play-test 4] farming: dig, add scraps, plant, regrow")
	await t._fresh(1.0)
	var f := _block(1)
	var player: Player = t._player
	player.stack.clear()
	var i := _first(f, Field.WILD)
	t.check(i != -1 and f.cell_count() == 9, "a block is 3 x 3 cells and a new farm has wild ground to dig")
	t._teleport(f.to_global(f.cell_position(i)))
	await t._sim(1.0)
	t.check(f.cell_state(i) == Field.DUG, "standing on wild ground digs it")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.2)
	player.stack.push(&"scraps")
	t._teleport(f.to_global(f.cell_position(i)))
	await t._sim(1.0)
	t.check(f.cell_state(i) == Field.FED and player.stack.count(&"scraps") == 0, "walking over a dug cell with scraps composts it")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.2)
	player.stack.push(Field.seed_of(&"carrot"))
	t._teleport(f.to_global(f.cell_position(i)))
	await t._sim(1.0)
	t.check(f.cell_state(i) == Field.GROWING and f.cell_crop(i) == &"carrot", "walking over a composted cell with the block's seed plants it")
	t.check(f.harvests_left(i) == Field.harvests_per_planting(), "a planted cell gives %d harvests" % Field.harvests_per_planting())
	t._teleport(Vector3(0, 0, 14))
	# Harvest it again and again: it regrows until it is worn out.
	var n := 0
	for k in Field.harvests_per_planting() + 1:
		f.call("ripen_now", i)
		await t._sim(0.1)
		if f.cell_state(i) == Field.RIPE and f.harvest_near(f.to_global(f.cell_position(i)), 0.3, &"carrot") != &"":
			n += 1
	t.check(n == Field.harvests_per_planting() and f.cell_state(i) == Field.WILD and f.cell_crop(i) == &"carrot",
		"the cell regrows %d times, then goes wild again (it remembers the crop)" % n)


func _seed_stalls() -> void:
	print("\n[play-test 4] seed counters: one per crop, packets on the stack")
	await t._fresh(1.0)
	var shed: Node = t._node("World/Buildings/SeedHut")
	var carrot := shed.get_node("StallCarrot") as SeedStall
	var wheat := shed.get_node("StallWheat") as SeedStall
	var player: Player = t._player
	player.stack.clear()
	t.check(carrot.is_open() and not wheat.is_open(), "carrot seeds are on sale from the start; wheat seeds wait for their pad")
	GameState.money = 100
	t.check(carrot.buy_into(player.stack) and GameState.money == 100 - carrot.price() and player.stack.count(Field.seed_of(&"carrot")) == 1,
		"buying a packet costs its price and puts it on the stack")
	GameState.money = 0
	t.check(carrot.buy_into(player.stack) and player.stack.count(Field.seed_of(&"carrot")) == 2 and GameState.money == 0,
		"with an empty wallet carrot seeds are free (a farm can always start again)")
	t.check(not wheat.buy_into(player.stack), "a closed stall sells nothing")
	GameState.unlock(&"seeds_wheat")
	await t._sim(0.2)
	GameState.money = 0      # an achievement may have paid a reward
	t.check(wheat.is_open() and not wheat.buy_into(player.stack), "the wheat stall opens with its pad; wheat seeds are never free")
	GameState.money = 100
	player.stack.clear()
	t._teleport(carrot.global_position)
	await t._sim(1.0)
	t.check(player.stack.count(Field.seed_of(&"carrot")) >= 2, "standing on the mat buys packets one by one (%d)" % player.stack.count(Field.seed_of(&"carrot")))


func _scraps() -> void:
	print("\n[play-test 4] scraps: bins make them, animals make them, the farmer takes what the fields need")
	await t._fresh(1.0)
	var bin := t._node("World/Bins/BinFarmEast") as DisposalBin
	var player: Player = t._player
	player.stack.clear()
	while bin.scraps.has_space_for(&"scraps"):
		bin.scraps.push(&"scraps")
	var need := Field.scraps_needed(t.get_tree())
	var zone := bin.scraps.find_children("*", "TransferZone", false, false)[0] as TransferZone
	t._teleport(zone.global_position)
	await t._sim(3.0)
	t.check(need > 0 and player.stack.count(&"scraps") == mini(need, player.stack.get_capacity()),
		"the farmer picks up only the scraps the fields can use (%d of %d)" % [player.stack.count(&"scraps"), need])
	t._teleport(Vector3(0, 0, 14))
	# Animals: every PEN_SCRAPS_EVERY products a pen sends scraps to a bin.
	GameState.complete_restoration(&"old_barn")
	GameState.unlock(&"chicken_pen")
	await t._sim(0.3)
	var pen := t._node("World/Pens/ChickenPen") as AnimalPen
	var barn_bin: DisposalBin = null
	var best := INF
	for b in t.get_tree().get_nodes_in_group("bins"):
		var d := (b as Node3D).global_position.distance_to(pen.global_position)
		if (b as Node3D).is_visible_in_tree() and d < best:
			best = d
			barn_bin = b
	barn_bin.scraps.clear()
	var before := barn_bin.scraps.total()
	for k in Config.PEN_SCRAPS_EVERY * 2:
		pen.call("_drop_scraps", pen.global_position)
	t.check(barn_bin.scraps.total() - before == 2, "every %d products a pen puts scraps on the nearest bin (%s)" % [Config.PEN_SCRAPS_EVERY, barn_bin.name])


func _vehicles() -> void:
	print("\n[play-test 4] the wheelbarrow and the bicycle park at the Farmhouse")
	await t._fresh(1.0)
	var dock := t._node("World/Buildings/VehicleDock") as VehicleDock
	var player: Player = t._player
	var base := player.stack.get_capacity()
	t.check(dock.is_visible_in_tree(), "the vehicle dock stands by the Farmhouse")
	GameState.upgrades[&"wheelbarrow"] = 1
	GameState.set("_stat_cache", {})
	EventBus.upgrade_bought.emit(&"wheelbarrow", 1)
	await t._sim(0.2)
	t.check(GameState.vehicle() == &"wheelbarrow" and player.has_wheelbarrow() and player.stack.get_capacity() > base,
		"a new wheelbarrow is ready to use and carries more (%d -> %d)" % [base, player.stack.get_capacity()])
	var spot: Vector3 = dock.to_global(VehicleDock.SPOTS[&"wheelbarrow"])
	t._teleport(spot)
	await t._sim(0.6)
	t.check(GameState.vehicle() == &"" and player.stack.get_capacity() == base, "stepping on its spot parks it")
	t._teleport(spot + Vector3(0, 0, 4))
	await t._sim(0.4)
	t._teleport(spot)
	await t._sim(0.6)
	t.check(GameState.vehicle() == &"wheelbarrow", "stepping on the spot again takes it")
	t._teleport(spot + Vector3(0, 0, 4))
	await t._sim(0.4)
	GameState.upgrades[&"bicycle"] = 1
	GameState.set("_stat_cache", {})
	EventBus.upgrade_bought.emit(&"bicycle", 1)
	var bike: Vector3 = dock.to_global(VehicleDock.SPOTS[&"bicycle"])
	t._teleport(bike)
	await t._sim(0.6)
	t.check(GameState.vehicle() == &"wheelbarrow", "one vehicle at a time: the bicycle waits until the wheelbarrow is parked")
	t._teleport(spot + Vector3(0, 0, 4))
	await t._sim(0.4)
	t._teleport(spot)
	await t._sim(0.6)
	t._teleport(spot + Vector3(0, 0, 4))
	await t._sim(0.4)
	t._teleport(bike)
	await t._sim(0.6)
	t.check(GameState.vehicle() == &"bicycle" and player.riding_bike(), "then the farmer rides the bicycle")
	var free: Array = player.get("_fence_free")
	var walls := 0
	for b in free:
		if (b as Node).get_parent() is StoneWall:
			walls += 1
	t.check(free.size() > 10 and walls == 0, "on the bicycle the farmer hops wooden fences (%d), never stone walls" % free.size())
	var data := {"upgrades": {"wheelbarrow": 1}, "flags": {}}
	SaveManager.call("_migrate_v9", data)
	t.check(String((data["flags"] as Dictionary).get("vehicle", "")) == "wheelbarrow", "an old save with a wheelbarrow starts with it in hand")
	GameState.set_vehicle(&"")


func _barn() -> void:
	print("\n[play-test 4] the Barn: stalls inside, a shared yard, the hay loft")
	await t._fresh(1.0)
	GameState.complete_restoration(&"old_barn")
	for id: StringName in [&"chicken_pen", &"cow_pen", &"pig_pen"]:
		GameState.unlock(id)
	await t._sim(0.3)
	var barn := t._node("World/Buildings/Barn") as InteriorBuilding
	t.check(barn.is_visible_in_tree(), "the restored Barn stands")
	var ok := true
	var yards: Array = []
	for name: String in ["ChickenPen", "CowPen", "PigPen"]:
		var pen := t._node("World/Pens/" + name) as AnimalPen
		ok = ok and pen.is_stall()
		yards.append(pen.yard)
	t.check(ok and yards[0] == yards[1] and yards[1] == yards[2], "chickens, cows and pigs have stalls and share one yard")
	var loft := barn.get_node("HayLoft") as HayLoft
	loft.hay.clear()
	t.check(loft.get_source_container(&"hay") == null and loft.get_dest_container(&"hay") == loft.hay, "an empty hay loft takes hay and gives none")
	loft.hay.push(&"hay")
	t.check(loft.get_source_container(&"hay") == loft.hay and GameState.find_source(&"hay", loft.global_position) != null,
		"a loft with hay is a source the feeders find")


func _workshop_speed() -> void:
	print("\n[play-test 4] workshops work slower; their pads make them faster")
	var b := t._node("World/Buildings/SauceKitchen") as ProcessingBuilding
	var r: RecipeData = b.recipes[0]
	GameState.upgrades.erase(&"sauce_kitchen_speed")
	GameState.set("_stat_cache", {})
	var slow := b.cycle_time(r)
	GameState.upgrades[&"sauce_kitchen_speed"] = 2
	GameState.set("_stat_cache", {})
	var fast := b.cycle_time(r)
	GameState.upgrades.erase(&"sauce_kitchen_speed")
	GameState.set("_stat_cache", {})
	t.check(b.speed_stat == "sauce_kitchen_speed_mult" and is_equal_approx(fast, slow / 1.5),
		"two Faster Sauce Kitchen levels: %.1f s -> %.1f s a batch" % [slow, fast])
	t.check(t._main.get_node_or_null("World/Stations/SauceKitchenUpgrades") != null, "the Sauce Kitchen sells its own upgrades")


func _tips() -> void:
	print("\n[play-test 4] each new mechanic is explained once")
	await t._fresh(1.0)
	var card := t.get_tree().get_first_node_in_group("hud").find_child("TipCard", true, false) as TipCard
	await t._sim(TipCard.START_DELAY + 0.6)
	t.check(card.showing() == "" and not card.visible, "a new farm shows no card: the guide leads the first steps (play-test 5)")
	GameState.unlock(&"block_2")
	await t._sim(TipCard.START_DELAY + 0.6)
	t.check(card.showing() == "block" and card.visible, "buying a farm block explains it")
	t.check(GameState.flags.has("tip_block"), "a tip that was shown is remembered with the farm")
	t.check((card.get("_queue") as Array).any(func(q: Array) -> bool: return q[0] == "upgrades"), "the Upgrades tip waits its turn")
	card.close()
	card.offer("block")
	t.check(not (card.get("_queue") as Array).any(func(q: Array) -> bool: return q[0] == "block"), "a tip is never shown twice")


func _walls() -> void:
	print("\n[play-test 4] the farm's limits are Galician stone walls")
	var walls: Array = (t._main as Node).get_node("World/Walls").get_children()
	var all_stone: bool = walls.all(func(w: Node) -> bool: return w is StoneWall)
	var length := 0.0
	for w in walls:
		length += (w as StoneWall).length
	t.check(walls.size() > 10 and all_stone and length > 300.0, "%d stone wall runs, %.0f m around the property" % [walls.size(), length])
	var wood := t.get_tree().get_nodes_in_group("wood_fences")
	t.check(wood.size() > 10 and wood.all(func(b: Node) -> bool: return not (b.get_parent() is StoneWall)), "the fences inside stay wooden")
