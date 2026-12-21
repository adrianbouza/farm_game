extends RefCounted
## Play-test 8: a new farm buys its first block with the money it starts with,
## plants carrots and stocks the market before the first customer comes (the
## tutorial ends when they are served; the "?" brings the guide back later).
## Every block grows its own crop. The bicycle is slower, the crop signs and the
## seed prices bigger, the train's visitors step off clear of the platform, the
## hay loft keeps its bales inside, opened gates swing shut behind you, the
## farmer and the workers carry on a frame on their backs, the offline money is
## capped by Night Shift, and the version 13 save migration.
## Called by tests/v5_tests.gd (also with --v5); `--p8` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _tutorial()
	await _fixed_crops()
	_looks()
	await _train()
	await _hay_loft()
	await _gates()
	await _backpacks()
	_offline()
	_migration()


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


func _block(k: int) -> Field:
	return t._node("World/Fields/Block%d" % k) as Field


func _stand() -> FarmStand:
	return t.get_tree().get_first_node_in_group("farm_stand") as FarmStand


func _tutorial() -> void:
	print("\n[play-test 8] a new farm: buy the first block, plant, stock, the first customer")
	await t._fresh(1.0, true, false)
	var b1 := _block(1)
	var price := int((GameState.unlocks[&"block_1"] as UnlockData).money_cost)
	t.check(price > 0 and GameState.money == price, "a new farm has exactly the first block's price ($%d of $%d)" % [GameState.money, price])
	t.check(not b1.is_visible_in_tree() and Field.owned(t.get_tree()).is_empty(), "it owns no block and no carrots yet")
	var g := GoalTracker.current()
	t.check(g != null and g.target == &"block_1", "the first goal is to buy it")
	await t._sim(1.0)
	var coach: Coach = _hud().call("coach")
	t.check(coach.showing().begins_with("Stand on the marked pad"), "the guide sends the farmer to its pad (%s)" % coach.showing())
	t.check(SeedStall.free_when_broke(&"carrot"), "carrot seeds are free until it is bought (the money is for the block)")
	await t._sim(6.0)
	t.check(_stand().customer_count() == 0, "no customers come yet")
	# Buy it on its pad.
	# (Play-test 21: the pad is in the block, and a farmer standing in a block
	# digs it; "Dig 3 wild cells" then pays, so the money is read the moment
	# the block is bought.)
	t._teleport(b1.global_position)
	for _k in 40:
		if GameState.is_unlocked(&"block_1"):
			break
		await t._sim(0.1)
	t.check(GameState.is_unlocked(&"block_1") and GameState.money < price, "standing on its pad buys the block ($%d of $%d left)" % [GameState.money, price])
	await t._sim(4.0)
	t.check(b1.is_visible_in_tree() and b1.count_state(Field.WILD) == 0, "and the farmer, standing in it, digs its wild ground (%d wild)" % b1.count_state(Field.WILD))
	t._teleport(Vector3(0, 0, 14))
	await t._sim(1.0)
	# Play-test 14: the block starts wild; the tutorial goes through the whole
	# farming cycle before the seeds.
	# (standing on it after buying, the farmer may already have dug a cell)
	t.check(b1.cell_count() == 4 and b1.count_state(Field.WILD) + b1.count_state(Field.DUG) == 4, "its four big cells are wild ground (%d wild)" % b1.count_state(Field.WILD))
	var g2 := GoalTracker.current()
	t.check(g2 != null and g2.target == &"cut_grass", "the next goal is to cut tall grass (%s)" % (g2.id if g2 != null else &"-"))
	t.check(String(coach.showing()).contains("grass"), "the guide sends the farmer into the tall grass (%s)" % coach.showing())
	GameState.record_production(&"cut_grass", 3)
	await t._sim(0.5)
	GameState.record_production(&"scraps", 3)
	await t._sim(0.5)
	for i in 3:
		b1.dig(i)
	await t._sim(0.5)
	for i in 3:
		b1.compost(i)
	await t._sim(1.0)
	t.check(GameState.goals_done.has("produce_cut_grass") and GameState.goals_done.has("produce_scraps") and GameState.goals_done.has("counter_dug_3")
		and GameState.goals_done.has("counter_composted_3"), "grass, scraps, digging and composting come first")
	t.check(b1.count_state(Field.FED) == 3 and _stand().customer_count() == 0, "three cells are ready for seed and still no customer")
	t.check(String(coach.showing()).contains("seeds") or String(coach.showing()).contains("plant"), "the guide moves on to carrot seeds (%s)" % coach.showing())
	for i in 3:
		b1.plant(i, &"carrot")
	await t._sim(0.5)
	t.check(GameState.goals_done.has("counter_planted_3"), "three carrots planted")
	await t._sim(4.0)
	t.check(_stand().customer_count() == 0, "with the market empty, still nobody comes")
	# Stock the market.
	var shelf := t._node("World/FarmStand/ShelfCarrot") as Shelf
	for k in 3:
		shelf.push(&"carrot")
	await t._sim(1.0)
	t.check(GameState.goals_done.has("counter_stocked_3"), "three carrots on their table")
	t.check(_stand().customer_count() == 1, "the moment the market is stocked the first customer comes (%d)" % _stand().customer_count())
	t.check(Coach.first_steps(), "the tutorial goes on until they are served")
	await t._sim(5.0)
	t.check(_stand().customer_count() <= 1, "nobody else comes meanwhile")
	# Serve them at the till.
	var co: Checkout = _stand().checkout
	t._teleport(co.serve_position())
	var waited := 0.0
	while not GameState.flags.has("coach_done") and waited < 60.0:
		await t._sim(1.0)
		waited += 1.0
	t.check(GameState.flags.has("coach_done") and not Coach.first_steps(), "serving the first customer ends the tutorial (%.0f s)" % waited)
	await t._sim(1.5)
	t.check(coach.showing() == "", "after it the guide keeps quiet")
	coach.ask()
	await t._sim(1.0)
	t.check(coach.showing() != "", "tapping the goal note brings the guide back")
	await t._sim(15.0)
	t.check(coach.showing() != "", "and it stays, step after step")
	coach.turn_off()
	await t._sim(1.0)
	t.check(coach.showing() == "" and Coach.enabled(), "putting it away leaves the guide on")
	# Customers come by themselves now.
	shelf.clear()
	for k in 8:
		shelf.push(&"carrot")
	var most := 0
	for k in 25:
		await t._sim(1.0)
		most = maxi(most, _stand().customer_count())
	t.check(most >= 1, "customers keep coming after the tutorial")
	t._teleport(Vector3(0, 0, 14))


func _fixed_crops() -> void:
	print("\n[play-test 8] every block grows its own crop")
	await t._fresh(1.0)
	var crops := {}
	for k in range(1, 11):
		crops[k] = _block(k).crop
	t.check(crops[1] == &"carrot" and crops[2] == &"carrot" and crops[3] == &"wheat" and crops[4] == &"tomato" and crops[7] == &"pumpkin" and crops[8] == &"strawberry",
		"each block has its crop: carrots, wheat, tomatoes, pumpkins, strawberries (%s)" % crops)
	var pre := func(id: StringName) -> Array: return Array((GameState.unlocks[id] as UnlockData).prerequisites)
	t.check(pre.call(&"block_3").has(&"seeds_wheat") and pre.call(&"block_4").has(&"seeds_tomato") and pre.call(&"block_7").has(&"seeds_pumpkin")
		and pre.call(&"block_8").has(&"seeds_strawberry"), "a crop's first block comes after its seeds")
	GameState.unlock(&"block_2")
	GameState.unlock(&"seeds_wheat")
	GameState.unlock(&"block_3")
	await t._sim(0.5)
	var b3 := _block(3)
	for i in b3.cell_count():
		b3.dig(i)
		b3.compost(i)
	t.check(not b3.plant(0, &"carrot") and b3.plant(1, &"wheat"), "the wheat block takes wheat seed, not carrots")
	var sign := b3.get("_sign") as Node3D
	var b2 := _block(2)
	t.check((b2.get("_sign") as Node3D).visible and b2.block_crop() == &"carrot", "its sign shows its crop before anything is planted")
	t.check(sign.visible and b3.block_crop() == &"wheat", "and keeps showing it")
	t.check(Field.SIGN_ICON >= 0.7, "the sign's picture is big (%.2f m, was 0.44)" % Field.SIGN_ICON)
	t.check(not GameState.unlocks[&"block_3"].description.contains("first packet"), "the block's text no longer says the first packet sets it")


func _looks() -> void:
	print("\n[play-test 8] the bicycle, the seed counters")
	t.check(Config.BIKE_SPEED_MULT <= 1.35, "the bicycle is slower (x%.2f, was x1.6)" % Config.BIKE_SPEED_MULT)
	var bins_near := 0
	var hut := t._node("World/Buildings/SeedHut") as Node3D
	for b: Node in t.get_tree().get_nodes_in_group("bins"):
		if (b as Node3D).global_position.distance_to(hut.global_position) < 7.5:
			bins_near += 1
	t.check(bins_near == 0, "no bin by the Seed Hut")
	var stall: SeedStall = t.get_tree().get_nodes_in_group("seed_stalls")[0]
	var label := stall.get("_price_label") as Label3D
	t.check(label != null and label.font_size >= 64, "the seed price is big enough to read (%d)" % (label.font_size if label else 0))
	# (play-test 16: the crop picture and the price are on the counter's tile)
	var tile := stall.find_children("Tile", "PadTile", true, false)[0] as PadTile
	var icon := tile.get_node("Press/Icon") as Sprite3D
	t.check(icon.pixel_size * icon.texture.get_height() >= 0.8, "the counter's crop picture is big (on its tile)")


func _train() -> void:
	print("\n[play-test 8] the train's visitors step off clear of the station")
	await t._fresh(1.0)
	GameState.complete_restoration(&"train_station")
	await t._sim(1.0)
	var trains := TouristTrains.instance()
	var at := trains.exit_point()
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.35
	q.shape = s
	q.transform = Transform3D(Basis(), at + Vector3(0, 0.6, 0))
	q.collision_mask = 1
	var hits: Array = (t._main as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 4)
	t.check(hits.is_empty(), "nothing solid where they step off (%s)" % [hits.map(func(h: Dictionary) -> String: return (h["collider"] as Node).get_parent().name)])
	# (to a market table: entry_position() is a random point on the road)
	var goal := (t._node("World/FarmStand/ShelfCarrot") as Node3D).global_position + Vector3(0, 0, 1.2)
	var path := NavigationServer3D.map_get_path((t._main as Node3D).get_world_3d().navigation_map, at, goal, true)
	var end_ok := path.size() > 1 and path[path.size() - 1].distance_to(goal) < 1.5
	t.check(end_ok, "from there they can walk to the market")


func _hay_loft() -> void:
	print("\n[play-test 8] the hay loft keeps its bales inside")
	await t._fresh(1.0)
	GameState.complete_restoration(&"old_barn")
	await t._sim(0.5)
	var loft := t._node("World/Buildings/Barn/HayLoft") as HayLoft
	var hay: PileContainer = loft.hay
	while hay.has_space_for(&"hay"):
		hay.push(&"hay")
	await t._sim(0.3)
	var top := 0.0
	var out := 0
	for i in hay.total():
		var p := loft.to_local(hay.to_global(hay.slot_position(i)))
		top = maxf(top, p.y)
		if absf(p.x) > HayLoft.BAY.x * 0.5 - 0.2 or absf(p.z - HayLoft.BAY_Z) > HayLoft.BAY.y * 0.5 - 0.15:
			out += 1
	t.check(top < 1.4 and out == 0, "a full loft (40 bales) stands inside its boards, at most four high (top %.2f m, %d outside)" % [top, out])
	# Drop hay on the left mat, take it from the right one.
	hay.clear()
	var player: Player = t._player
	player.stack.clear()
	for k in 4:
		player.stack.push(&"hay")
	t._teleport(loft.to_global(Vector3(-0.75, 0, 1.2)))
	await t._sim(3.0)
	var stored := hay.total()
	t.check(stored == 4 and player.stack.count(&"hay") == 0, "hay dropped on the left mat goes into the loft (%d)" % stored)
	t._teleport(loft.to_global(Vector3(0.75, 0, 1.2)))
	await t._sim(3.0)
	t.check(player.stack.count(&"hay") >= 1 and hay.total() < 4, "and is taken from the right one (%d in hand)" % player.stack.count(&"hay"))
	t._teleport(Vector3(0, 0, 14))
	player.stack.clear()


func _gates() -> void:
	print("\n[play-test 8] opened gates swing open and shut")
	await t._fresh(1.0)
	var gate := t._node("World/Zones/GateWoodlot") as ZoneGate
	GameState.unlock(&"gate_woodlot")
	await t._sim(2.5)
	t.check(gate.is_open and gate.is_visible_in_tree() and not gate.swung_open(), "a bought gate stands shut while nobody is near it")
	t.check((gate.get("_body") as StaticBody3D).collision_layer == 0, "it never blocks the way")
	# (Play-test 18: it is pushed: into it, then through.)
	t._teleport(gate.to_global(Vector3(0, 0, 0.3)))
	await t._sim(0.1)
	t._teleport(gate.to_global(Vector3(0, 0, -0.3)))
	await t._sim(0.5)
	t.check(gate.swung_open(), "walking into it pushes it open")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(1.5)
	t.check(not gate.swung_open(), "and it falls shut behind")


func _backpacks() -> void:
	print("\n[play-test 8] a carrying frame on the back")
	await t._fresh(1.0)
	var player: Player = t._player
	var pack := player.get_node_or_null("Backpack") as Node3D
	t.check(pack != null and pack.visible, "the farmer carries on a frame on their back")
	var shelf_y := 0.585 + 0.025
	t.check(pack != null and absf(player.stack.position.y - shelf_y) < 0.05 and absf(player.stack.position.z + 0.44) < 0.05, "the stack sits on its shelf, not in the air")
	GameState.unlock(&"helper_hut")
	GameState.unlock(&"harvester_carrot_1")
	await t._sim(1.0)
	var with_pack := 0
	for h: Node in t.get_tree().get_nodes_in_group("helpers"):
		if h is Helper and (h as Node3D).is_visible_in_tree() and h.get_node_or_null("Backpack") != null:
			with_pack += 1
	t.check(with_pack >= 1, "so do the workers (%d)" % with_pack)


func _offline() -> void:
	print("\n[play-test 8] the money kept while away is capped by Night Shift")
	var was := int(GameState.upgrades.get(&"night_shift", 0))
	GameState.upgrades[&"night_shift"] = 0
	var low := SaveManager.offline_money_cap()
	GameState.upgrades[&"night_shift"] = 6
	var top := SaveManager.offline_money_cap()
	GameState.upgrades[&"night_shift"] = was
	t.check(low < top and top == 4000, "the cap grows with Night Shift, $4K at the top level ($%d to $%d)" % [low, top])
	var up: UpgradeData = GameState.upgrade_defs.get(&"night_shift")
	t.check(up != null and up.max_level == 6, "Night Shift has six levels")


func _migration() -> void:
	print("\n[play-test 8] version 12 saves")
	var data := {"version": 12, "money": 100, "hearts": 0, "unlocked": ["block_2"], "flags": {}, "goals_done": []}
	var out := SaveManager.migrate(data)
	t.check(int(out["version"]) == Config.SAVE_VERSION and Config.SAVE_VERSION >= 13, "a version 12 save becomes version 13")
	t.check((out["unlocked"] as Array).has("block_1"), "a farm from before owns Block 1")
	t.check((out["flags"] as Dictionary).has("coach_done") and (out["goals_done"] as Array).has("counter_served_1"), "and skips the new tutorial (its customers keep coming)")
