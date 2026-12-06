extends RefCounted
## v4 tests (tile-by-tile fields, baskets, customer carriers, cash bundles,
## engagement systems, save migration, world checks). Called by test_runner.

const WorldChecks := preload("res://tests/world_checks.gd")

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	_unit()
	await _tiles()
	await _baskets()
	await _customers()
	await _engagement()
	await _migration()
	await _world()


func _unit() -> void:
	print("\n[v4] numbers: tiles, carriers, bundles, transfers")
	t.check(Field.tile_price(5, 1.22, 0) == 5 and Field.tile_price(5, 1.22, 1) == 6 and Field.tile_price(5, 1.22, 4) == 11, "tile price = first cost x 1.22 per tile ($5, $6, ... $11)")
	var table := {"carrot": [4, 16, 5], "wheat": [4, 16, 15], "tomato": [4, 12, 60], "pumpkin": [3, 9, 250], "strawberry": [4, 12, 800]}
	var ok := true
	for id: String in table:
		var c: CropData = GameState.crops.get(StringName(id))
		if c == null or c.start_tiles != table[id][0] or c.max_tiles != table[id][1] or c.first_tile_cost != table[id][2] or not is_equal_approx(c.tile_growth, 1.22):
			ok = false
			print("    crop table mismatch: ", id)
	t.check(ok, "field table: start tiles, max tiles and first price per crop")
	t.check(is_equal_approx(Config.BASE_STATS["player_capacity"], 10.0) and is_equal_approx(Config.BASE_STATS["player_speed"], 5.0)
		and is_equal_approx(Config.CASH_PICKUP_RADIUS, 2.5) and GameState.starting_money() == 0, "start: capacity 10, speed 5.0, cash radius 2.5 m, $0")
	t.check(is_equal_approx(Config.BASE_STATS["shelf_capacity"], 12.0) and is_equal_approx(Config.STAT_LIMITS["shelf_capacity"][1], 48.0)
		and is_equal_approx(Config.CUSTOMER_PATIENCE, 30.0) and Config.QUEUE_MAX == 6 and is_equal_approx(Config.CUSTOMER_TAKE_INTERVAL, 0.1), "shelves 12 to 48, patience 30 s, queue of 6, 0.1 s per item")
	t.check(is_equal_approx(Checkout.serve_time(0), 0.5) and is_equal_approx(Checkout.serve_time(30), 0.5 + 0.9), "checkout: 0.5 s + 0.03 s per item")
	t.check(CashPad.bundles_for(3) == [3, 0] and CashPad.bundles_for(10) == [10, 0] and CashPad.bundles_for(25) == [5, 2] and CashPad.bundles_for(30) == [0, 3],
		"cash: one bundle per item up to 10, then gold bundles worth 10 items")
	t.check(is_equal_approx(TransferZone.speed_up(0), 1.0) and is_equal_approx(TransferZone.speed_up(1), 0.9) and is_equal_approx(TransferZone.speed_up(40), 0.25),
		"transfers: each item 10% faster, down to a quarter")
	# Carriers.
	var carriers := GameState.world_data.carriers
	var expect := [["hands", 1, 2, 1, 1, 0, 10.0], ["basket", 3, 5, 1, 2, 2, 20.0], ["trolley", 6, 10, 2, 3, 4, 30.0], ["cart", 12, 18, 2, 4, 6, 25.0], ["bike", 20, 30, 3, 4, 8, 15.0]]
	ok = carriers.size() == 5
	for i in mini(carriers.size(), 5):
		var c: CarrierData = carriers[i]
		var e: Array = expect[i]
		if String(c.id) != e[0] or c.items_min != e[1] or c.items_max != e[2] or c.types_min != e[3] or c.types_max != e[4] or c.unlock_stand_level != e[5] or not is_equal_approx(c.mix_weight, e[6]):
			ok = false
			print("    carrier mismatch: ", c.id)
		if i > 0 and c.prop_scene == null:
			ok = false
	t.check(ok, "5 customer carriers: hands, wicker basket, trolley, hand cart, cargo bike (sizes, types, stand levels, props)")
	var m0 := CarrierData.mix(carriers, 0)
	var m2 := CarrierData.mix(carriers, 2)
	var m8 := CarrierData.mix(carriers, 8)
	t.check(m0.size() == 1 and m2.size() == 2 and is_equal_approx(m2[carriers[1]], 30.0) and is_equal_approx(m2[carriers[0]], 70.0), "a new carrier tier takes 30% of customers")
	t.check(m8.size() == 5 and is_equal_approx(m8[carriers[0]], 10.0) and is_equal_approx(m8[carriers[2]], 30.0) and is_equal_approx(m8[carriers[4]], 15.0), "stand level 8 mix is 10/20/30/25/15")
	var sl: UpgradeData = GameState.upgrade_defs.get(&"stand_level")
	var ts: UpgradeData = GameState.upgrade_defs.get(&"team_spirit")
	var pb: UpgradeData = GameState.upgrade_defs.get(&"piggy_bank")
	t.check(sl != null and sl.max_level >= 8 and ts != null and is_equal_approx(ts.effect_per_level, 0.05) and pb != null and pb.max_level == 5
		and not GameState.upgrade_defs.has(&"bigger_sign") and not GameState.upgrade_defs.has(&"coffee_machine"), "Stand Level, Team Spirit (+5%) and Piggy Bank (5 levels) replace Bigger Sign and Coffee Machine")
	ok = true
	for u in GameState.upgrade_order:
		if u.max_level == 1:
			continue     # one-off purchases (Wheelbarrow, Water Pump)
		if u.early_costs.size() != 3 or u.early_costs[0] > u.early_costs[1] or u.early_costs[1] > u.early_costs[2]:
			ok = false
			print("    no cheap levels: ", u.id, " ", u.early_costs)
	t.check(ok, "every levelled upgrade has 3 cheap first levels")
	t.check(not Config.dozing_enabled, "helpers do not doze off")
	var e := Config.engagement
	t.check(e != null and e.combo_steps == PackedInt32Array([10, 25, 50]) and e.combo_coin_mult == PackedInt32Array([1, 3, 8]) and is_equal_approx(e.rush_length_s, 40.0)
		and e.star_steps == PackedInt32Array([100, 1000, 10000]) and is_equal_approx(e.parcel_boost_time_s, 45.0), "engagement numbers come from data/engagement.tres")
	# Spawn geometry.
	t.check(SpawnPlanner.max_camera_size(0.44) > SpawnPlanner.max_camera_size(1.78), "tall screens zoom out further (minimum width)")
	var half: Array = SpawnPlanner.half_extents(20.0, 0.5)
	t.check(half[1] > half[2] and is_equal_approx((half[1] - half[2]) / (half[1] + half[2]), (Config.CAMERA_PORTRAIT_ANCHOR - 0.5) * 2.0), "portrait: the farmer sits at 55% from the top")
	var land: Array = SpawnPlanner.half_extents(20.0, 1.78)
	t.check(is_equal_approx(land[1], land[2]), "landscape: the farmer stays centred")


func _field(n: String) -> Field:
	return t._node("World/Fields/" + n)


func _tiles() -> void:
	print("\n[v4] fields grow tile by tile")
	await t._fresh(1.0)
	var f := _field("CarrotField1")
	t.check(f.tiles_owned() == 4 and f.max_tiles() == 16 and f.ripe_count() == 4, "a new carrot field has 4 of 16 tiles, all ripe")
	t.check(f.peg_tiles().size() == 2 and f.next_tile_cost() == 5, "the next 2 tiles show a peg; the first costs $5")
	t.check(not f.has_basket() and not f.crate.visible, "no crate beside the field before a Harvester is hired")
	var peg := f.peg_tiles()[1]
	# Not enough money: standing pays in what there is, nothing is tilled.
	GameState.money = 3
	t._teleport(f.peg_position(peg))
	await t._sim(1.0)
	t.check(GameState.money == 0 and f.tiles_owned() == 4 and f.tile_money_left() == 2, "$3 paid towards a $5 tile, $2 left on the peg")
	GameState.money = 10
	await t._sim(1.0)
	# $10 - $2, plus the $3 the Farm Journal pays for the 5th tile.
	t.check(f.tiles_owned() == 5 and f.owns(peg) and GameState.money == 8 + GameState.goals[0].reward_money, "the rest is paid and the tile flips (either peg can be bought)")
	t.check(t._player.stack.count(&"carrot") >= 1, "the new tile is ripe at once (the farmer standing on it harvested it)")
	t.check(f.next_tile_cost() == 6 and f.peg_tiles().size() == 2, "the next tile costs $6 and new pegs appear")
	# Walking across a peg buys nothing.
	GameState.money = 500
	var across := f.peg_position(f.peg_tiles()[0])
	t._teleport(across + Vector3(-2.5, 0, 0))
	t._player.auto_move = across + Vector3(2.5, 0, 0)
	await t._sim(1.2)
	t._player.auto_move = null
	t.check(f.tiles_owned() == 5 and GameState.money == 500, "walking across a peg spends nothing")
	# Milestone: the 8th tile also needs carrots.
	while f.tiles_owned() < 7:
		f.buy_tile(f.peg_tiles()[0])
	t.check(f.next_tile_materials().get("carrot", 0) == 4, "the 8th tile is a milestone that needs 4 carrots")
	t._player.stack.clear()
	t._teleport(f.peg_position(f.peg_tiles()[0]))
	await t._sim(1.5)
	t.check(f.tiles_owned() == 7 and f.tile_money_left() == 0, "money alone does not buy a milestone tile")
	for i in 4:
		t._player.stack.push(&"carrot")
	await t._sim(1.5)
	t.check(f.tiles_owned() == 8, "with the 4 carrots the milestone tile is tilled")
	t.check(GoalTracker.progress(GameState.goals[1])[0] == 8, "the Farm Journal counts tiles")
	# Save and load keeps the tiles.
	var owned: Array = (GameState.fields["CarrotField1"]["tiles"] as Array).duplicate()
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.build_save()))
	t._main.queue_free()
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	SaveManager.apply_save(snapshot, false)
	await t._load_main()
	f = _field("CarrotField1")
	var back: Array = GameState.fields["CarrotField1"]["tiles"]
	t.check(f.tiles_owned() == 8 and back.size() == owned.size() and owned.all(func(i: int) -> bool: return back.has(i)), "tiles survive save and load")
	# Full field: one-time reward and a gold border.
	t._teleport(t.AWAY)
	GameState.money = 0
	while not f.is_full():
		f.buy_tile(f.peg_tiles()[0])
	var reward := 10 * 16 * GameState.price_of(&"carrot")
	t.check(f.is_full() and f.peg_tiles().is_empty() and GameState.money == reward and f.has_gold_border(), "a full field pays 10 harvests of the whole field ($%d) and gets a gold border" % reward)
	t.check(f.full_field_reward() == reward and bool(f.state().get("rewarded", false)), "the reward is paid once")
	# Other fields come with their zone.
	var wheat := _field("WheatField1")
	t.check(not wheat.is_visible_in_tree(), "the wheat field is not there before its zone")
	GameState.unlock(&"gate_golden_acres")
	GameState.unlock(&"wheat_field_1")
	await t._sim(0.5)
	t.check(wheat.is_visible_in_tree() and wheat.tiles_owned() == 4 and wheat.next_tile_cost() == 15, "the wheat field arrives with 4 tiles; the next costs $15")
	t.check(not GameState.unlocks.has(&"carrot_field_2") and not t._main.has_node("World/Fields/CarrotField2"), "there is no Field 2 any more")


func _baskets() -> void:
	print("\n[v4] harvest baskets come with the worker")
	await t._fresh(1.0)
	var banners: Array = []
	var on_banner := func(text: String) -> void: banners.append(text)
	EventBus.banner.connect(on_banner)
	var f := _field("CarrotField1")
	t._unlock_until(&"harvester_carrot_1")
	await t._sim(0.5)
	t.check(not f.has_basket(), "still no basket with the Helper Hut alone")
	var carrier: UnlockData = GameState.unlocks[&"carrier_carrot_shelf"]
	t.check(carrier.prerequisites.has(&"harvester_carrot_1"), "a carrier can only be hired after that field's Harvester")
	GameState.unlock(&"harvester_carrot_1")
	await t._sim(0.6)
	t.check(f.has_basket() and f.crate.visible, "hiring the Harvester brings the harvest basket")
	t.check(banners.has("Your harvester fills this basket. Take from it or hire a carrier."), "first-time tip explains the basket")
	GameState.unlock(&"carrier_carrot_shelf")
	await t._sim(0.6)
	var line := false
	for n in t._main.find_children("RouteLine", "", true, false):
		line = true
	t.check(line, "hiring a carrier draws a dotted line from the basket to its destination")
	await t._sim(Config.ROUTE_LINE_TIME + 0.5)
	t.check(t._main.find_children("RouteLine", "", true, false).is_empty(), "the line fades after 5 s")
	GameState.unlock(&"gate_woodlot")
	await t._sim(0.5)
	var wood: GatherArea = t._node("World/Gather/Woodlot")
	t.check(not wood.has_basket(), "the Woodlot has no basket before the Lumberjack")
	GameState.unlock(&"helper_hut")
	GameState.unlock(&"lumberjack")
	await t._sim(0.6)
	t.check(wood.has_basket(), "the Lumberjack brings one")
	var crates := 0
	for n in t._main.get_node("World/Decor").get_children():
		if String(n.get("model_id")) == "crate" or String(n.scene_file_path).contains("crate"):
			crates += 1
	t.check(crates == 0, "no decorative crates left on the map")
	EventBus.banner.disconnect(on_banner)


func _customers() -> void:
	print("\n[v4] customers: carriers, orders, tips, cash")
	await t._fresh(1.0)
	var stand: FarmStand = t._node("World/FarmStand")
	var carriers := GameState.world_data.carriers
	t._teleport(t.AWAY)
	await t._sim(0.3)
	var first: Customer = stand.get_node("Customers").get_child(0) if stand.get_node("Customers").get_child_count() > 0 else null
	t.check(first != null and first.carrier != null and first.carrier.id == &"hands", "a customer is already walking in when the game starts (hands only at stand level 0)")
	var rig := t.get_tree().get_first_node_in_group("camera_rig") as CameraRig
	var hidden := true
	for p: Vector3 in stand.spawn_points():
		if SpawnPlanner.worst_distance_outside(p, rig.bounds()) < Config.SPAWN_MARGIN - 0.01:
			hidden = false
	t.check(hidden and not stand.spawn_points().is_empty(), "customers appear at least 10 m beyond anything a camera can show")
	# Orders follow the carrier.
	for id: StringName in [&"gate_golden_acres", &"wheat_field_1", &"wheat_shelf", &"gate_red_rows", &"tomato_field_1", &"tomato_shelf"]:
		GameState.unlock(id)
	await t._sim(0.4)
	var ok := true
	for c: CarrierData in carriers:
		for i in 30:
			var order := stand.make_order(c)
			var total := 0
			for id in order:
				total += int(order[id])
			if total < c.items_min or total > c.items_max or order.size() < 1 or order.size() > c.types_max:
				ok = false
	t.check(ok, "order sizes and product counts stay inside each carrier's range")
	# A trolley customer: visible prop, bubble with counts, tip for a full order.
	for s: Shelf in stand.active_shelves():
		while s.has_space_for(s.item.id):
			s.push(s.item.id)
	for c in stand.get_node("Customers").get_children():
		c.queue_free()
	await t._sim(0.2)
	stand.set_process(false)
	var shopper := stand.spawn(stand.global_position + Vector3(0, 0, 6.5), carriers[2])
	t.check(shopper != null and shopper.prop != null and shopper.order_total >= 6 and shopper.order_total <= 10, "a trolley customer pushes a trolley and wants 6-10 items")
	var labels := 0
	for n in shopper.get("_bubble").get_children():
		if n is Label3D:
			labels += 1
	t.check(labels == shopper.wants.size() and labels >= 2, "the bubble shows each product with its count")
	var wanted := shopper.order_total
	var checkout := stand.checkout
	Engine.time_scale = 4.0
	await t._sim(25.0)
	t.check(shopper.state == Customer.State.IN_QUEUE and shopper.basket_size() == wanted and shopper.hands.total() == wanted, "the trolley fills with all %d items" % wanted)
	t.check(GameState.money == 0 and GameState.cash_pad_value == 0, "nothing is paid while nobody is at the till")
	var value := 0
	for entry: Array in shopper.basket:
		value += GameState.price_of(entry[0])
	t._teleport(checkout.serve_position() + Vector3(1.8, 0, 0))
	await t._sim(3.0)
	Engine.time_scale = 1.0
	var tip := maxi(1, int(round(value * Config.TIP_RATE)))
	t.check(GameState.money + GameState.cash_pad_value == value + tip and checkout.tips_total == tip, "served from the wide zone: $%d plus a 10%% tip of $%d for the full order" % [value, tip])
	t.check(GameState.money == value + tip, "the cash flew to the farmer without stepping on the pad")
	# Leaving customers no longer count towards the limit.
	t.check(shopper.state == Customer.State.LEAVING and stand.customer_count() == 0, "a customer who is walking away does not block the next one")
	# Cash pad: bundles and reach.
	t._teleport(t.AWAY)
	await t._sim(0.2)
	stand.cash_pad.add_payment(50, stand.global_position, 5)
	stand.cash_pad.add_payment(500, stand.global_position, 24)
	await t._sim(0.6)
	t.check(stand.cash_pad.plain_bundles() == 5 + 4 and stand.cash_pad.gold_bundles() == 2 and GameState.cash_pad_value == 550, "a 5-item sale drops 5 bundles; a 24-item sale 2 gold and 4 plain")
	var pad_pos := stand.cash_pad.global_position
	t._teleport(pad_pos + Vector3(CashPad.HALF.x + 3.2, 0, 0))
	await t._sim(0.5)
	t.check(GameState.cash_pad_value == 550, "3.2 m away: the cash stays")
	t._teleport(pad_pos + Vector3(CashPad.HALF.x + 2.2, 0, 0))
	await t._sim(1.5)
	t.check(GameState.cash_pad_value == 0 and GameState.money == value + tip + 550, "inside 2.5 m it flies to the farmer")
	# Piggy bank.
	GameState.money = 1 << 40
	for up in GameState.upgrade_order:        # upgrades join the shop once this is owned
		if up.requires != &"":
			GameState.unlocked[String(up.requires)] = true
	GameState.buy_upgrade(&"piggy_bank")
	t.check(is_equal_approx(CashPad.pickup_radius(), 4.0), "Piggy Bank level 1 collects from 4 m")
	for i in 4:
		GameState.buy_upgrade(&"piggy_bank")
	t.check(is_inf(CashPad.pickup_radius()), "level 5 collects from anywhere")
	t._teleport(t.AWAY)
	stand.cash_pad.add_payment(7, stand.global_position, 1)
	var before := GameState.money
	await t._sim(1.0)
	t.check(GameState.money == before + 7, "and it does")
	# Stand level: more shelf room and bigger carriers.
	for i in 8:
		GameState.buy_upgrade(&"stand_level")
	t.check(stand.stand_level() >= 8 and CarrierData.mix(carriers, stand.stand_level()).size() == 5, "Stand Level 8 brings every carrier")
	for i in 6:
		GameState.buy_upgrade(&"wide_shelves")
	t.check(is_equal_approx(GameState.get_stat("shelf_capacity"), 48.0), "Wide Shelves: +6 per level up to 48")
	GameState.buy_upgrade(&"team_spirit")
	t.check(is_equal_approx(GameState.get_stat("helper_speed_mult"), 1.05), "Team Spirit: helpers 5% faster per level")
	stand.set_process(true)


func _engagement() -> void:
	print("\n[v4] combo, rush hour, lucky parcel, product stars, rings")
	await t._fresh(1.0)
	var fun: Engagement = t._node("Engagement")
	var stand: FarmStand = t._node("World/FarmStand")
	t._teleport(t.AWAY)
	# Harvest combo.
	var price := GameState.price_of(&"carrot")
	var speed0: float = GameState.boost("combo_speed")
	for i in 9:
		fun.harvested(&"carrot", Vector3.ZERO)
	t.check(fun.combo == 9 and GameState.money == 0 and is_equal_approx(speed0, 1.0), "9 harvests in a row: combo 9, no bonus yet")
	fun.harvested(&"carrot", Vector3.ZERO)
	t.check(GameState.money == price and is_equal_approx(GameState.boost("combo_speed"), 1.2) and GameState.boost_left("combo_speed") > 4.5, "combo 10: bonus coins (1x price) and +20% speed for 5 s")
	for i in 15:
		fun.harvested(&"carrot", Vector3.ZERO)
	t.check(GameState.money == price * 4, "combo 25 pays 3x the price")
	for i in 25:
		fun.harvested(&"carrot", Vector3.ZERO)
	t.check(GameState.money == price * 12 and fun.combo == 0, "combo 50 pays 8x and the run starts over")
	fun.harvested(&"carrot", Vector3.ZERO)
	await t._sim(Config.engagement.combo_window_s + 0.3)
	t.check(fun.combo == 0, "a pause ends the combo (nothing is lost)")
	# Rush hour.
	var normal := stand.spawn_interval()
	fun.start_rush()
	t.check(fun.rush_active() and is_equal_approx(stand.spawn_interval(), normal / 2.0), "rush hour: customers arrive twice as fast")
	var shelf: Shelf = t._node("World/FarmStand/ShelfCarrot")
	for i in 4:
		shelf.push(&"carrot")
	for c in stand.get_node("Customers").get_children():
		c.queue_free()
	stand.set_process(false)
	GameState.money = 0
	var shopper := stand.spawn(stand.global_position + Vector3(0, 0, 6.0), GameState.world_data.carriers[0])
	var n := shopper.order_total
	t._teleport(stand.checkout.serve_position())
	Engine.time_scale = 4.0
	await t._sim(14.0)
	Engine.time_scale = 1.0
	var pay := int(round(price * 1.5)) * n
	t.check(GameState.money + GameState.cash_pad_value == pay + maxi(1, int(round(pay * 0.1))), "and pay +50%% ($%d for %d carrots, plus the tip)" % [pay, n])
	GameState.rush_left = 0.2
	await t._sim(0.6)
	t.check(not fun.rush_active() and fun.rush_in >= Config.engagement.rush_every_min_s, "it ends after its 40 s and the next one is 4-6 minutes away")
	stand.set_process(true)
	# Lucky parcel.
	t._teleport(t.AWAY)
	GameState.money = 0
	var parcel := fun.drop_parcel(t.AWAY + Vector3(3, 0, 0))
	await t._sim(1.0)
	t.check(parcel != null and fun.parcel != null, "a lucky parcel waits on the ground (no countdown)")
	t._teleport(t.AWAY + Vector3(3, 0, 0))
	await t._sim(0.3)
	t.check(fun.parcel == null and fun.parcels_opened == 1, "walking into it opens it")
	GameState.money = 0
	GameState.boosts = {}
	fun.drop_parcel(t.AWAY)
	t.check(fun.open_parcel("cash") == "cash" and GameState.money == fun.parcel_cash() and GameState.money > 0, "prize 1: cash")
	fun.drop_parcel(t.AWAY)
	var stock := shelf.total()
	fun.open_parcel("items")
	t.check(shelf.total() == mini(stock + 10, shelf.get_capacity()), "prize 2: 10 free items on a shelf")
	fun.drop_parcel(t.AWAY)
	fun.open_parcel("boost")
	t.check((is_equal_approx(GameState.boost("speed"), 2.0) and GameState.boost_left("speed") > 44.0) or (is_equal_approx(GameState.boost("price"), 2.0) and GameState.boost_left("price") > 44.0),
		"prize 3: double speed or double prices for 45 s")
	GameState.boosts = {}
	GameState.invalidate_stats()
	# Product stars.
	var base := GameState.price_of(&"wheat")
	var earned: Array = []
	var on_star := func(id: StringName, level: int) -> void: earned.append([id, level])
	EventBus.star_earned.connect(on_star)
	for i in 99:
		GameState.record_sale(&"wheat", base, false)
	t.check(GameState.star_level(&"wheat") == 0, "99 sold: no star")
	GameState.record_sale(&"wheat", base, false)
	t.check(GameState.star_level(&"wheat") == 1 and earned == [[&"wheat", 1]], "100 sold: bronze star")
	GameState.sold_total["wheat"] = 10000
	t.check(GameState.star_level(&"wheat") == 3 and GameState.price_of(&"wheat") == int(round(base * 1.15)), "10,000 sold: gold star, +15% price")
	EventBus.star_earned.disconnect(on_star)
	# Progress rings and "Ready!".
	GameState.sold_total = {}
	GameState.money = 0
	var pad: UnlockPad = t._node("World/Pads/Pad_gate_golden_acres")
	var cost := pad.data.money_cost
	GameState.add_money(int(cost * 0.5))
	t.check(pad.ring != null and pad.ring.mood() == "" and is_equal_approx(pad.ring.progress, 0.5), "pad ring fills with the wallet (50%)")
	GameState.add_money(int(cost * 0.35))
	t.check(pad.ring.mood() == "pulse", "it pulses from 80%")
	GameState.add_money(cost)
	t.check(pad.ring.mood() == "glow", "and glows at 100%")
	var goal := GoalTracker.current()
	t.check(goal != null and goal.kind == &"tiles" and GoalTracker.is_ready(goal), "the goal note can say Ready! when the goal is affordable")
	GameState.money = 0
	t.check(not GoalTracker.is_ready(goal), "and not when it is not")


func _migration() -> void:
	print("\n[v4] v3 save migration")
	if t._main != null:
		t._main.queue_free()
		t._main = null
		await t.get_tree().process_frame
		await t.get_tree().process_frame
	var v3 := {"version": 3, "world_id": "green_valley", "farm_name": "Old Farm", "money": 1000, "hearts": 2,
		"unlocked": ["start", "carrot_field_2", "gate_golden_acres", "wheat_field_1", "wheat_field_2", "wheat_shelf", "helper_hut"],
		"upgrades": {"bigger_sign": 3, "coffee_machine": 2, "bigger_basket": 1},
		"partial_payments": {"tomato_field_2": 150, "cashier": 5000, "stone_mill": 10},
		"material_progress": {"tomato_field_2": {"wheat": 3}},
		"containers": {}, "settings": {}, "saved_at_unix": int(Time.get_unix_time_from_system())}
	var cashier_cost: int = (GameState.unlocks[&"cashier"] as UnlockData).money_cost
	var data := SaveManager.migrate(v3.duplicate(true))
	t.check(int(data["version"]) == 4 and Config.SAVE_VERSION == 4, "save version is 4")
	var refund := 40 + 400 + 150 + (5000 - cashier_cost)
	t.check(int(data["money"]) == 1000 + refund, "Field 2 purchases ($40 + $400), money paid into a removed pad ($150) and the overpaid Cashier come back ($%d)" % refund)
	SaveManager.apply_save(data, false)
	t.check(not GameState.is_unlocked(&"carrot_field_2") and not GameState.is_unlocked(&"wheat_field_2") and GameState.is_unlocked(&"wheat_field_1"), "the Field 2 ids are gone, everything else is kept")
	t.check(GameState.is_unlocked(&"cashier") and not GameState.partial_payments.has("cashier"), "a payment larger than the new price completes the purchase")
	t.check(int(GameState.partial_payments.get("stone_mill", 0)) == 10 and not GameState.partial_payments.has("tomato_field_2"), "smaller partial payments stay as they were")
	t.check(GameState.get_upgrade_level(&"stand_level") == 3 and GameState.get_upgrade_level(&"team_spirit") == 2 and GameState.get_upgrade_level(&"bigger_basket") == 1
		and not GameState.upgrades.has("bigger_sign") and not GameState.upgrades.has("coffee_machine"), "Bigger Sign became Stand Level 3, Coffee Machine became Team Spirit 2")
	t.check(GameState.sold_total.is_empty() and GameState.hearts == 2, "new counters start at zero, hearts kept")
	Engine.time_scale = 1.0
	await t._load_main()
	var carrot := _field("CarrotField1")
	var wheat := _field("WheatField1")
	t.check(carrot.is_full() and carrot.tiles_owned() == 16 and wheat.is_full() and wheat.tiles_owned() == 16, "fields owned in v3 are fully bought")
	t.check(carrot.has_gold_border() and GameState.money == 1000 + refund, "they get the gold border but no second reward")
	var again := SaveManager.migrate(JSON.parse_string(JSON.stringify(SaveManager.build_save())))
	t.check(int(again["money"]) == 1000 + refund, "saving and loading again refunds nothing more")
	GameState.unlock(&"gate_red_rows")
	GameState.unlock(&"tomato_field_1")
	await t._sim(0.5)
	t.check(_field("TomatoField1").tiles_owned() == 4, "a field bought after the update starts with its 4 tiles")


func _world() -> void:
	print("\n[v4] world: walking distances, fronts, spawn points, edges")
	await t._fresh(1.0)
	var main: Node3D = t._main
	t.check(main.has_node("World/Scenery") and main.get_node("World/Scenery").get_child_count() >= 2, "scenery ring outside the farm")
	var env: Environment = (main.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	t.check(env.fog_enabled, "distance haze is on")
	t.check((main.get_node("World/Sites/SiteRiverBridge") as Node3D).is_visible_in_tree(), "the broken footbridge is there from a new game")
	var ground := main.get_node("World/Ground")
	t.check((ground.get("water_rects") as Array).size() >= 2 and main.has_node("World/Decor/StoneBridge") or main.find_children("StoneBridge*", "", true, false).size() > 0, "the river and the stone road bridge exist")
	var road: Rect2 = ground.get("road_rect") if ground.get("road_rect") != null else Rect2()
	var rig := t.get_tree().get_first_node_in_group("camera_rig") as CameraRig
	var reach := 0.0
	for a: float in SpawnPlanner.ASPECTS:
		reach = maxf(reach, SpawnPlanner.view_extent(Vector3(1, 0, 0), SpawnPlanner.max_camera_size(a), a))
	t.check(road.size.x > 0.0 and road.end.x >= rig.bounds().end.x + reach + 40.0 and road.position.x <= rig.bounds().position.x - reach - 40.0,
		"the road runs at least 40 m past anything the camera shows")
	var lines: Array = await WorldChecks.new().run_all(main)
	var failed := 0
	for l: Dictionary in lines:
		if not bool(l["ok"]):
			failed += 1
			print("    ", l["text"])
	t.check(failed == 0 and lines.size() > 60, "walking distances, fronts and spawn points: %d checks, %d failed" % [lines.size(), failed])
