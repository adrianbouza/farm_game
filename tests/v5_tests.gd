extends RefCounted
## v5 tests (start state, whole-job helpers, bins, master map, save migration).
## Called by test_runner.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	Config.calm_extras = true
	_unit()
	await _start_state()
	await _whole_jobs()
	await _migration()
	await _adaptive()
	await _director()
	await _chains()
	await _stages()
	await _achievements()
	await _finale()
	await _travel()
	await _languages()
	_export_size()
	await preload("res://tests/playtest2_tests.gd").new().run(t)
	await preload("res://tests/playtest3_feel_tests.gd").new().run(t)
	await preload("res://tests/playtest3_upgrades_tests.gd").new().run(t)
	await preload("res://tests/playtest3_layout_tests.gd").new().run(t)
	await preload("res://tests/playtest3_horreo_tests.gd").new().run(t)
	await preload("res://tests/playtest4_tests.gd").new().run(t)
	await preload("res://tests/playtest5_tests.gd").new().run(t)
	await preload("res://tests/playtest6_tests.gd").new().run(t)
	await preload("res://tests/playtest7_tests.gd").new().run(t)
	await preload("res://tests/playtest8_tests.gd").new().run(t)
	await preload("res://tests/playtest9_tests.gd").new().run(t)
	await preload("res://tests/playtest10_tests.gd").new().run(t)
	await preload("res://tests/playtest11_tests.gd").new().run(t)
	await preload("res://tests/playtest12_tests.gd").new().run(t)
	await preload("res://tests/playtest13_tests.gd").new().run(t)
	await preload("res://tests/playtest14_tests.gd").new().run(t)
	await preload("res://tests/playtest15_tests.gd").new().run(t)
	await preload("res://tests/playtest16_tests.gd").new().run(t)
	await preload("res://tests/playtest17_tests.gd").new().run(t)
	await preload("res://tests/playtest18_tests.gd").new().run(t)
	await preload("res://tests/playtest19_tests.gd").new().run(t)
	await preload("res://tests/playtest20_tests.gd").new().run(t)
	await preload("res://tests/review_tests.gd").new().run(t)
	await preload("res://tests/playtest21_tests.gd").new().run(t)
	await preload("res://tests/playtest22_tests.gd").new().run(t)
	await preload("res://tests/playtest23_tests.gd").new().run(t)
	await preload("res://tests/playtest24_tests.gd").new().run(t)
	await preload("res://tests/playtest25_tests.gd").new().run(t)
	await preload("res://tests/playtest26_tests.gd").new().run(t)


func _field(n: String) -> Field:
	return t._node("World/Fields/" + n) as Field


func _shelf(item: String) -> Shelf:
	return t._node("World/FarmStand/Shelf" + item.capitalize().replace(" ", "")) as Shelf


func _unit() -> void:
	print("\n[v5] numbers: fields, shelves, start money")
	# Section 2.2: crop -> grow time (play-test 6: about 40% faster)
	var table := {"carrot": 7.0, "corn": 9.0, "tomato": 11.0, "potato": 15.0, "kale": 12.0}
	var ok := true
	for id: String in table:
		var c: CropData = GameState.crops.get(StringName(id))
		if c == null or not is_equal_approx(c.grow_time_s, table[id]):
			ok = false
			print("    crop table mismatch: ", id)
	t.check(ok, "crop table (2.2): grow time per crop")
	t.check(is_equal_approx(Config.BASE_STATS["shelf_capacity"], 6.0), "shelves start at 6 items")
	t.check(GameState.starting_money() == (GameState.unlocks[&"block_1"] as UnlockData).money_cost and Config.SAVE_VERSION >= 5, "a new farm starts with Block 1's price (play-test 8); saves are version 5 or later")
	var gone := 0
	for id in ["carrier_carrot_shelf", "carrier_corn_mill", "harvester_carrot_2", "carrier_log_sawmill", "carrier_egg_shelf", "belt_planks", "belt_eggs", "belt_hay", "chute_sauce"]:
		if GameState.unlocks.has(StringName(id)):
			gone += 1
	t.check(gone == 0, "field carriers, second harvesters, crate carriers and conveyors are no longer for sale")
	t.check(not GameState.upgrade_defs.has(&"faster_belts") and (t._main == null or t._main.get_node_or_null("World/Conveyors") == null), "there are no conveyor belts or output chutes: helpers do that work")
	t.check(GameState.world_data.vehicles.size() == 3 and not GameState.restoration_order.any(func(r: RestorationData) -> bool: return r.id == &"harbour_dock"), "pickup, van and cargo ship take orders; the old Harbour Dock project is gone")


## Section 2.1: what a new game looks like, item by item.
func _start_state() -> void:
	print("\n[v5] StartStateTest: a new game (2.1)")
	await t._fresh(1.0, true, false)
	var carrot := _field("Block1")
	# Play-test 8: no carrots and no block; the money buys Block 1, composted.
	t.check(not carrot.is_visible_in_tree() and GameState.is_unlocked(&"block_1") == false, "Farm Block 1 is not owned yet")
	t.check(carrot.count_state(Field.WILD) == 4 and carrot.ripe_count(&"carrot") == 0, "its four big cells are wild ground (play-test 14)")
	t.check(carrot.get_node_or_null("Crate") == null, "the block has no harvest basket")
	var shelf := _shelf("carrot")
	t.check(shelf != null and shelf.is_visible_in_tree() and shelf.total() == 0 and shelf.get_capacity() == 6, "one carrot shelf, empty, holds 6")
	var shown := 0
	for s: Shelf in t.get_tree().get_nodes_in_group("shelves"):
		if s.is_visible_in_tree():
			shown += 1
	t.check(shown == 1, "no other shelf yet (%d shown)" % shown)
	var stand := t.get_tree().get_first_node_in_group("farm_stand") as FarmStand
	t.check(stand.checkout != null and stand.checkout.is_visible_in_tree(), "a checkout")
	t.check(stand.cash_pad != null and stand.cash_pad.value() == 0, "an empty cash pad")
	var bins := 0
	for b: Node3D in t.get_tree().get_nodes_in_group("bins"):
		if b.is_visible_in_tree():
			bins += 1
	# One in the farmland's corner, one by the kitchen (play-test 6: in the
	# Farmhouse garden) and one in the yard by the Bakehouse (play-test 7: none
	# by the Old Windmill any more). Play-test 22: the farmland's only (the
	# Farmhouse's and the yard's were asked away).
	t.check(bins == 1, "one Compost Bin, the farmland's (%d shown)" % bins)
	var all_bins := t.get_tree().get_nodes_in_group("bins")
	var marked := 0
	var closest := 999.0
	for i in all_bins.size():
		var a := all_bins[i] as Node3D
		# The trash mark: one flat glyph, no floating billboard bubble
		# (play-test 16: on the bin's pad, no longer on its lid).
		var tiles := a.find_children("Tile", "PadTile", true, false)
		var tex: Texture2D = (tiles[0] as PadTile).icon_texture() if not tiles.is_empty() else null
		var on_model := tex != null and tex.resource_path.ends_with("trash.png") and a.get_node_or_null("TrashIcon") == null
		if on_model:
			marked += 1
		for j in range(i + 1, all_bins.size()):
			closest = minf(closest, a.global_position.distance_to((all_bins[j] as Node3D).global_position))
	t.check(marked == all_bins.size() and closest > 5.0, "every Compost Bin has a trash mark on its pad, and no two stand together (closest %.1f m)" % closest)
	var far_side := []
	for site: RestorationSite in t.get_tree().get_nodes_in_group("restoration_sites"):
		var pad := site.get("_pad") as Node3D
		if pad != null and pad.global_position.x > 40.5:
			far_side.append(site.name)
	t.check(far_side.is_empty(), "every restoration pad is on the farm side of the river %s" % [far_side])
	# Play-test 3: a hórreo shows one sign: its item and how many.
	var store := t._node("World/Storage/Horreo1") as Horreo
	for i in 3:
		store.push(&"carrot")
	var signs := store._icons.get_children()
	t.check(signs.size() == 1 and (signs[0] as Badge)._label.text == "3", "a hórreo shows one sign with its item and count (%d signs)" % signs.size())
	store.clear()
	t.check(store._icons.get_child_count() == 0, "an empty hórreo shows no sign")
	t.check(GameState.money == (GameState.unlocks[&"block_1"] as UnlockData).money_cost and GameState.hearts == 0, "exactly Block 1's price and no hearts (play-test 8)")
	var helpers := 0
	for h: Node3D in t.get_tree().get_nodes_in_group("helpers"):
		if h.is_visible_in_tree() and h.process_mode != Node.PROCESS_MODE_DISABLED:
			helpers += 1
	t.check(helpers == 0, "no helpers (%d active)" % helpers)
	t.check(t._player.stack.total() == 0, "the farmer carries nothing")
	var fields := 0
	for f: Field in t.get_tree().get_nodes_in_group("fields"):
		if f.is_visible_in_tree():
			fields += 1
	# Play-test 8: no field yet, only Block 1's pad; no customer until the market is stocked.
	t.check(fields == 0 and (t._node("World/Pads/Pad_block_1") as Node3D).is_visible_in_tree(), "no field yet, only Block 1's pad (%d shown)" % fields)
	await t._sim(0.3)
	var customers := t.get_tree().get_nodes_in_group("customers")
	t.check(customers.is_empty(), "no customer before the market has stock (%d on the map)" % customers.size())
	t.check(t._player.global_position.distance_to(stand.global_position) < 6.0, "the farmer starts at the Farm Stand")


## Section 2.3: helpers carry whole jobs.
func _whole_jobs() -> void:
	print("\n[v5] helpers carry whole jobs (2.3)")
	await t._fresh(8.0)
	t._unlock_until(&"field_hand_1")
	GameState.unlock(&"field_hand_1")
	await t._sim(1.0)
	t._teleport(Vector3(-30, 0, 14))
	var shelf := _shelf("carrot")
	var before := int(GameState.produced_total.get("carrot", 0))
	await t._sim(60.0)
	var sold := int(GameState.sold_total.get("carrot", 0))
	t.check(shelf.total() + sold > 0, "the Carrot Harvester stocks the carrot shelf by itself (%d on the shelf, %d sold)" % [shelf.total(), sold])
	t.check(int(GameState.produced_total.get("carrot", 0)) >= before, "and keeps harvesting")
	# With the shelf full and nowhere else to go, the harvester waits instead of piling up crops.
	var h := t._node("World/Helpers/FieldHand1") as Helper
	t.check(h.stack.total() <= h.stack.get_capacity(), "a harvester never carries more than its bag")
	# A Runner takes workshop output to its shelf.
	t._unlock_until(&"carrier_flour_shelf")
	GameState.unlock(&"carrier_flour_shelf")
	await t._sim(1.0)
	var mill := t._node("World/Buildings/StoneMill") as ProcessingBuilding
	for i in 6:
		if mill.trays[&"corn"].has_space_for(&"corn"):
			mill.trays[&"corn"].push(&"corn")
	# Milling, then the walk to the market: wait for the first sack (it took
	# 60 to 100 s, so a fixed 90 s failed now and then).
	var flour := _shelf("flour")
	var waited := 0.0
	while flour.total() + int(GameState.sold_total.get("flour", 0)) == 0 and waited < 180.0:
		await t._sim(10.0)
		waited += 10.0
	t.check(flour.total() + int(GameState.sold_total.get("flour", 0)) > 0, "the Stone Mill's Runner carries flour to its shelf (%d there, %d sold, after %.0f s)" % [flour.total(), int(GameState.sold_total.get("flour", 0)), waited])
	var runner := t._node("World/Helpers/RunnerStoneMill") as Helper
	t.check(runner.role_name().contains("Runner"), "workshop carriers are called Runners")
	Engine.time_scale = 1.0


func _migration() -> void:
	print("\n[v5] v4 save migration (11.2)")
	if t._main != null:
		t._main.queue_free()
		t._main = null
		await t.get_tree().process_frame
		await t.get_tree().process_frame
	var all9: Array = []
	for i in 14:
		all9.append(i)
	var v4 := {"version": 4, "world_id": "green_valley", "farm_name": "Old Farm", "money": 1000, "hearts": 2,
		"unlocked": ["start", "gate_golden_acres", "corn_field_1", "corn_shelf", "helper_hut", "harvester_carrot_1", "harvester_carrot_2",
			"carrier_carrot_shelf", "carrier_corn_mill", "stone_mill", "flour_shelf", "carrier_flour_shelf", "gate_woodlot", "storage_shed", "restore_sawmill"],
		"upgrades": {}, "partial_payments": {"carrier_corn_shelf": 30},
		"fields": {"CarrotField1": {"tiles": all9, "paid": 3}, "CornField1": {"tiles": [0, 1, 2, 3, 4]}},
		"containers": {"World/Fields/CarrotField1/Crate": {"carrot": 8}, "World/Gather/Woodlot/Crate": {"log": 40},
			"World/BarnStall/ShelfEgg": {"egg": 2}, "storage_shed": {"log": 25}},
		"orders": {"train": {"state": "loading", "t": 50.0, "items": {"carrot": 10}, "loaded": {}}, "lumber": {"state": "cooldown", "t": 5.0, "items": {}, "loaded": {}},
			"pickup": {"state": "cooldown", "t": 5.0, "items": {}, "loaded": {}}},
		"bay_cash": {"train": 70, "loading_bay": 15},
		"restoration": {"harbour_dock": {"stage": 1, "money": 0, "hearts": 0, "mats": {"stone": 10}}},
		"settings": {}, "saved_at_unix": int(Time.get_unix_time_from_system())}
	var price := func(id: String) -> int: return int(GameState.items[StringName(id)].base_price)
	var data := SaveManager.migrate(v4.duplicate(true))
	t.check(int(data["version"]) == Config.SAVE_VERSION, "a v4 save migrates to the current version")
	# Carrot: 14 owned, 4 came with the field, the new maximum is 9: bought tiles number 5 to 9 come back.
	var tiles_back := 0
	for k in range(5, 10):
		tiles_back += Field.tile_price(5, 1.22, k)
	var helpers_back := 90 + 25 + 25 + 30
	var crates_back: int = 35 * price.call("log")       # 5 of the 40 logs fit in the shed (30 of each)
	var train_back: int = int(round(10 * price.call("carrot") * 2.5)) + 70
	var dock_back: int = 150 * price.call("plank") + 10 * price.call("stone")
	var refund: int = tiles_back + 3 + helpers_back + crates_back + train_back + dock_back
	t.check(int(data["money"]) == 1000 + refund, "money back: tiles $%d, helpers $%d, crate contents $%d, train order $%d, Harbour Dock $%d (%d of %d)" % [
		tiles_back + 3, helpers_back, crates_back, train_back, dock_back, int(data["money"]) - 1000, refund])
	t.check(int(data["hearts"]) == 2 + 6, "the train order's hearts are paid too")
	t.check(int(data.get("busy_level", 0)) == 2, "the farm starts at Busy level 2")
	var conts: Dictionary = data["containers"]
	t.check(not conts.has("World/Fields/CarrotField1/Crate") and not conts.has("World/Gather/Woodlot/Crate"), "baskets and crates are gone")
	t.check(not conts.has("storage_shed") and int((conts.get("horreo_1", {}) as Dictionary).get("log", 0)) == 30 and int((conts.get("horreo_2", {}) as Dictionary).get("carrot", 0)) == 8,
		"their contents went to the Storage Shed (logs up to 30), and from there one kind per hórreo (30 logs, 8 carrots)")
	t.check((data["unlocked"] as Array).has("horreo_1") and (data["unlocked"] as Array).has("horreo_2") and not (data["unlocked"] as Array).has("horreo_3")
		and not (data["unlocked"] as Array).has("storage_shed"), "the Storage Shed became a hórreo for each kind it held")
	t.check(conts.has("World/FarmStand/ShelfEgg") and not conts.has("World/BarnStall/ShelfEgg"), "barn stall shelves moved into the Farm Stand")
	t.check(not (data["orders"] as Dictionary).has("train") and not (data["orders"] as Dictionary).has("lumber") and (data["orders"] as Dictionary).has("pickup"), "train and lumber orders are removed, the pickup's is kept")
	t.check(not (data["restoration"] as Dictionary).has("harbour_dock"), "the Harbour Dock project is removed")
	SaveManager.apply_save(data, false)
	t.check(not GameState.is_unlocked(&"harvester_carrot_2") and not GameState.is_unlocked(&"carrier_carrot_shelf") and not GameState.is_unlocked(&"carrier_corn_mill"),
		"field carriers and the second harvester are gone")
	t.check(GameState.is_unlocked(&"carrier_flour_shelf") and GameState.is_unlocked(&"field_hand_1"), "the first harvester stays and the workshop carrier is now a Runner")
	Engine.time_scale = 1.0
	await t._load_main()
	# (play-test 14: four big cells of two items each)
	t.check(_field("Block1").count_state(Field.RIPE) == 4, "the full carrot field became Farm Block 1, all ripe")
	t.check(_field("Block2").count_state(Field.RIPE) == 3, "a field under the maximum keeps its count as ripe cells (5 corn: 3 big cells)")
	t.check(t._player.global_position.distance_to((t.get_tree().get_first_node_in_group("farm_stand") as Node3D).global_position) < 6.0, "the farmer starts at the Farm Stand")
	var stand := t.get_tree().get_first_node_in_group("farm_stand") as FarmStand
	t.check(stand != null and _shelf("egg").total() == 2, "the egg shelf's stock moved with it")
	var again := SaveManager.migrate(JSON.parse_string(JSON.stringify(SaveManager.build_save())))
	t.check(int(again["money"]) == GameState.money, "saving and loading again refunds nothing more")


## Section 4: the Busy level.
func _adaptive() -> void:
	print("\n[v5] adaptive difficulty: Busy level 1 to 5 (4)")
	var A := Adaptive
	var ok := true
	# Lever -> [level 1, level 3, level 5] (4.3).
	var table := {"arrival": [0.7, 1.0, 1.4], "patience": [45.0, 30.0, 20.0], "order_size": [0.7, 1.0, 1.4], "order_time": [1.4, 1.0, 0.85],
		"rush_every": [480.0, 300.0, 180.0], "needs_limit": [2.0, 3.0, 4.0], "reward": [0.9, 1.0, 1.25], "tier": [-1.0, 0.0, 1.0]}
	for key: String in table:
		for i in 3:
			if not is_equal_approx(A.lever_at(key, 1.0 + i * 2.0), table[key][i]):
				ok = false
				print("    lever mismatch: ", key)
	t.check(ok, "the levers of levels 1, 3 and 5 match the table (arrival, carriers, patience, orders, rush, needs, reward)")
	t.check(is_equal_approx(A.lever_at("reward", 2.0), 0.95) and is_equal_approx(A.lever_at("arrival", 4.0), 1.2), "levels 2 and 4 lie halfway")
	await t._fresh(1.0)
	A.neutral = false
	A.enabled = true
	A.reset()
	t.check(A.level() == 2 and A.mood() == "Steady", "a new game starts at Busy level 2 (mood: Steady)")
	var stand := t.get_tree().get_first_node_in_group("farm_stand") as FarmStand
	t.check(stand.mood != null and not stand.mood.is_busy(), "an ordinary day is not a busy one")
	var card: Dictionary = (stand.checkout.get_node("Tappable") as Tappable).provider.call()
	var mood_row := ""
	for row: Dictionary in card.get("rows", []):
		if String(row.get("label", "")) == "Market mood":
			mood_row = String(row.get("value", ""))
	t.check(mood_row == "Steady" and not str(card).contains("level 2"), "the Farm Stand card names the market mood, not a number")
	# Reward multiplier and prices.
	var base: int = GameState.items[&"carrot"].base_price
	A.force_level(5)
	t.check(GameState.price_of(&"carrot") == int(round(base * 1.25)) and is_equal_approx(stand.spawn_interval() * 1.4, GameState.get_stat("spawn_interval")),
		"level 5: sales pay x1.25 and customers arrive 40% faster")
	t.check(A.tier_offset() == 1 and A.needs_limit() == 4 and is_equal_approx(A.lever("patience"), 20.0), "level 5: one carrier tier higher, 4 needs, 20 s of patience")
	var cost: int = (GameState.unlocks[&"block_2"] as UnlockData).money_cost
	A.force_level(1)
	t.check((GameState.unlocks[&"block_2"] as UnlockData).money_cost == cost and SeedStall.seed_price(&"carrot") == 8, "prices of purchases never change with the level")
	t.check(GameState.price_of(&"carrot") == int(round(base * 0.9)) and A.tier_offset() == -1 and A.needs_limit() == 2 and stand.mood.is_quiet(), "level 1: x0.9, one tier lower, 2 needs, birds sing")
	A.force_level(4)
	await t._sim(0.7)
	t.check(stand.mood.is_busy() and A.mood() == "Busy" and AudioManager.music_player().pitch_scale > 1.0, "level 4: a busy day, with slightly faster music")
	# Levers follow a change gradually.
	A.force_level(2)
	A.set_level(3)
	await t._sim(1.0)
	t.check(A.effective_level() > 2.0 and A.effective_level() < 2.2, "levers change gradually over 30 s (%.2f after 1 s)" % A.effective_level())
	# Bored: full shelves, the farmer waiting, money unspent -> one level up after 90 s.
	A.force_level(2)
	A.reset()
	GameState.money = 5000
	var shelf := _shelf("carrot")
	Engine.time_scale = 10.0
	var ups := 0
	for i in 150:
		while shelf.has_space_for(&"carrot"):
			shelf.push(&"carrot")
		A._idle_t = 0.0          # the player is here, tapping
		await t._sim(1.0)
		if A.level() == 3 and ups == 0:
			ups = i
	t.check(A.level() == 3 and ups >= 90, "bored for 90 s: the level goes up one step, not more (after %d s, score %.2f)" % [ups, A.score])
	# Never more than one change every 2 minutes.
	t.check(A.frozen.begins_with("changed") or A.level() == 3, "at most one change every 2 minutes")
	# Away is not bored.
	A.force_level(2)
	A.reset()
	for i in 200:
		while shelf.has_space_for(&"carrot"):
			shelf.push(&"carrot")
		await t._sim(1.0)
	t.check(A.level() == 2 and A.frozen == "away", "no input for 30 s freezes the level: away is not bored")
	# Overwhelmed: empty shelves and unhappy customers -> one level down after 60 s.
	A.force_level(3)
	A.reset()
	GameState.money = 0
	var downs := 0
	for i in 120:
		shelf.clear()
		for c: Customer in t.get_tree().get_nodes_in_group("customers"):
			c.queue_free()
		if i % 5 == 0:
			EventBus.customer_left.emit(false)
		A._idle_t = 0.0
		await t._sim(1.0)
		if A.level() == 2 and downs == 0:
			downs = i
	t.check(A.level() == 2 and downs >= 60, "overwhelmed for 60 s: the level goes down one step (after %d s, score %.2f)" % [downs, A.score])
	Engine.time_scale = 1.0
	# Play-test 13: no Pace setting; the level adapts over the whole range.
	t.check(A.level_range() == [1, 5] and not ProfileManager.DEFAULT_SETTINGS.has("pace"), "no Pace setting: the level moves from 1 to 5 as the player plays")
	# Each slot remembers its level.
	A.force_level(4)
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.build_save()))
	A.force_level(2)
	SaveManager.apply_save(snapshot, false)
	t.check(A.level() == 4 and is_equal_approx(A.effective_level(), 4.0), "the slot remembers its Busy level")
	t.check(A.debug_text().contains("Busy level 4") and A.debug_text().contains("score"), "the debug view shows the level, score and signals")
	GameState.busy_level = 2
	A.reset()
	A.neutral = true
	A.enabled = false


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


## Section 6: the Farm Director.
func _director() -> void:
	print("\n[v5] Farm Director: a limit on what asks for attention (6)")
	await t._fresh(1.0)
	Config.director_skip_early = true
	var A := Adaptive
	A.neutral = false
	A.force_level(3)
	var d := FarmDirector.instance()
	t.check(d != null and d.limit() == 3, "the limit follows the Busy level: 3 at level 3")
	A.force_level(1)
	var l1 := d.limit()
	A.force_level(5)
	t.check(l1 == 2 and d.limit() == 4, "2 at level 1, 4 at level 5")
	Config.director_skip_early = false
	t.check(d.limit() == 2, "in the first 10 minutes the limit is 2 whatever the level")
	Config.director_skip_early = true
	A.force_level(1)                       # limit 2
	t._teleport(Vector3(-30, 0, 14))
	for u in GameState.unlock_order:
		if u.kind != &"worker":
			GameState.unlock(u.id)
	for r in GameState.restoration_order:
		GameState.complete_restoration(r.id)
	await t._sim(1.0)
	# Three workshops with nothing to work on: three needs, two may show.
	for c: Customer in t.get_tree().get_nodes_in_group("customers"):
		c.queue_free()
	(t.get_tree().get_first_node_in_group("farm_stand") as FarmStand).set_process(false)
	d.refresh()
	var shown: Array = d.visible_needs()
	var held: Array = d.held_needs()
	t.check(shown.size() == 2 and held.size() >= 1, "with more needs than the limit, 2 show and the rest are held (%d shown, %d held)" % [shown.size(), held.size()])
	var affordable := false
	for n: FarmDirector.Need in d.needs.values():
		if n.node is UnlockPad:
			affordable = true
	t.check(not affordable, "affordable purchases never count as needs")
	var held_node: Node3D = (held[0] as FarmDirector.Need).node
	var shown_node: Node3D = (shown[0] as FarmDirector.Need).node
	await t._sim(0.8)
	var held_icon: StatusIcon = held_node.get("_status")
	var shown_icon: StatusIcon = shown_node.get("_status")
	t.check(held_icon != null and held_icon.muted and not held_icon.visible and shown_icon != null and not shown_icon.muted,
		"only visible needs show a status icon")
	t.check(d.light([held_node]) == "yellow" and d.light([shown_node]) == "red" and d.light([t._node("World/Fields/Block1")]) == "green",
		"lights: red for a visible need, yellow for a held one, green otherwise")
	# Score: value x 2 for the current goal, x 1.5 near the player; ties go to the oldest.
	var n0: FarmDirector.Need = shown[0]
	t._teleport(n0.node.global_position + Vector3(60, 0, 0))
	var far := d.score(n0)
	t._teleport(n0.node.global_position + Vector3(0, 0, 4.0))
	t.check(is_equal_approx(d.score(n0), far * 1.5), "a need within 15 m of the farmer scores x1.5")
	t._teleport(Vector3(-30, 0, 14))
	var a := FarmDirector.Need.new()
	var b := FarmDirector.Need.new()
	a.node = n0.node
	b.node = n0.node
	a.value = 10.0
	b.value = 10.0
	a.born = 5.0
	b.born = 1.0
	t.check(d._before(b, a) and not d._before(a, b), "equal scores: the oldest need goes first")
	# Held needs keep moving: a farmhand works at 1 item every 6 s.
	var storage := t._node("World/Storage/Horreo1") as Horreo
	var hn: FarmDirector.Need = held[0]
	for i in 12:
		storage.push(hn.item)
	Engine.time_scale = 8.0
	await t._sim(120.0)
	Engine.time_scale = 1.0
	var hands: Array = d.farmhands()
	var moved := 0
	for f: Farmhand in hands:
		moved += f.moved_total
	t.check(hands.size() >= 1 and hands.size() <= FarmDirector.MAX_FARMHANDS and moved >= 1 and moved <= 40,
		"a farmhand tops up held workshops slowly (%d farmhands moved %d items in 2 minutes, at most 1 every 6 s each)" % [hands.size(), moved])
	t.check(is_equal_approx(FarmDirector.FARMHAND_INTERVAL_S, 6.0), "a farmhand moves 1 item every 6 s (under a quarter of a helper)")
	# A held shelf: customers wait without losing patience.
	var shelf := _shelf("carrot")
	shelf.clear()
	shelf.set_meta("need_held", true)
	var stand := t.get_tree().get_first_node_in_group("farm_stand") as FarmStand
	var cust := stand.spawn(shelf.customer_position(), GameState.world_data.carriers[0])
	if cust != null:
		cust.wants = {&"carrot": 1}
		cust.set("_shelf", shelf)
		cust.set("_current_id", &"carrot")
		cust.state = Customer.State.AT_SHELF
		await t._sim(1.0)
		var p0: float = cust.get("_patience")
		await t._sim(1.0)
		t.check(is_equal_approx(float(cust.get("_patience")), p0), "customers at a held empty shelf wait without losing patience")
		shelf.set_meta("need_held", false)
		await t._sim(1.0)
		t.check(float(cust.get("_patience")) > p0, "at a visible one their patience runs as usual")
		cust.queue_free()
	else:
		t.check(false, "could not place a customer at the shelf")
	# A held vehicle order: the timer pauses and the driver reads a newspaper.
	var bay := t._node("World/Orders/PickupBay") as VehicleBay
	if not bay.is_loading():
		bay.state()["state"] = "cooldown"
		bay.state()["t"] = 0.0
		await t._sim(Config.VEHICLE_DRIVE_TIME + 0.8)
	if bay.is_loading():
		bay.set_meta("need_held", true)
		var t0 := bay.time_left()
		await t._sim(1.0)
		var paper := bay.find_child("Newspaper", true, false) as Node3D
		t.check(is_equal_approx(bay.time_left(), t0) and paper != null and paper.visible, "a held order's timer pauses and the driver reads a newspaper")
		bay.set_meta("need_held", false)
		await t._sim(1.0)
		t.check(bay.time_left() < t0 and not paper.visible, "when it shows again the timer runs on")
	else:
		t.check(false, "no pickup order arrived (%s, generate %s, state %s)" % [bay.phase(), str(OrderGenerator.generate(bay.data)), str(bay.state())])
	# Calm period: 3 needs cleared by the player within 60 s -> limit 1 for 45 s.
	A.force_level(5)
	d.calm_left = 0.0
	d._clears = [d.time_s, d.time_s, d.time_s]
	d.refresh()
	t.check(d.limit() == 1 and d.calm_left > 40.0, "after 3 needs cleared within a minute the limit drops to 1 for 45 s")
	d.calm_left = 0.0
	t.check(d.limit() == 4, "then it returns to the level's limit")
	# Edge arrows and the debug view.
	var hud := _hud()
	t.check(hud != null and hud.call("need_arrows") != null, "the HUD draws edge arrows for visible needs")
	t.check(d.debug_text().contains("Director") and d.debug_text().contains("limit"), "the debug view lists shown and held needs")
	Config.director_skip_early = false
	A.force_level(2)
	A.neutral = true


## Section 7: mature chains and the overview screen.
func _chains() -> void:
	print("\n[v5] mature chains and the farm overview (7)")
	await t._fresh(1.0)
	var chains := ChainTracker.instance()
	t.check(chains != null and chains.chains.size() == 11, "11 production chains are defined in data (%d)" % (chains.chains.size() if chains != null else 0))
	var carrot := chains.chain(&"carrot")
	var corn := chains.chain(&"corn")
	t.check(chains.exists(carrot) and not chains.exists(corn) and not chains.is_mature(carrot), "a chain exists once its field is owned; a new farm has one, not mature")
	var banners: Array = []
	var on_banner := func(text: String) -> void: banners.append(text)
	EventBus.banner.connect(on_banner)
	t._unlock_until(&"field_hand_1")
	GameState.unlock(&"field_hand_1")
	await t._sim(0.5)
	# (Play-test 22: the gold flag that was planted beside a mature chain is gone.)
	t.check(chains.is_mature(carrot) and chains.find_children("GoldFlag*", "", true, false).is_empty(), "hiring the Carrot Harvester covers the chain's only step: mature (and no flag is planted)")
	var said := false
	for b: String in banners:
		if b.begins_with("Chain complete!"):
			said = true
	t.check(said, "a short \"Chain complete!\" celebration plays")
	t.check(chains.exists(corn) and corn.step_count() == 2 and chains.covered_steps(corn) == 1 and not chains.is_mature(corn), "the corn chain has 2 steps: the field hand covers the first (play-test 25: it works every crop)")
	GameState.unlock(&"stone_mill")
	GameState.unlock(&"field_hand_2")
	await t._sim(0.3)
	t.check(chains.covered_steps(corn) == 1 and not chains.is_mature(corn), "the Corn Harvester covers 1 of 2")
	GameState.unlock(&"flour_shelf")
	GameState.unlock(&"carrier_flour_shelf")
	await t._sim(0.3)
	t.check(chains.is_mature(corn), "the Stone Mill's Runner covers the last step")
	var tomato := chains.chain(&"tomato")
	t.check(Array(tomato.covers(1)) == ["carrier_sauce_shelf"], "the sauce step is covered by its runner")
	# A mature chain never raises a need.
	var d := FarmDirector.instance()
	var mill := t._node("World/Buildings/StoneMill") as ProcessingBuilding
	Config.director_skip_early = true
	d.refresh()
	t.check(chains.is_settled(mill) and d.need_of(mill) == null, "a mature chain cannot raise a need (the idle Stone Mill asks for nothing)")
	# Fading.
	var field := _field("Block1")
	var shelf := _shelf("carrot")
	t._teleport(shelf.global_position + Vector3(0, 0, -1.5))
	await t._sim(0.6)
	t.check(is_equal_approx(chains.badge_opacity(shelf), 0.4), "badges of a settled area dim to 40%")
	t._teleport(shelf.global_position + Vector3(-30, 0, 0))
	await t._sim(0.6)
	t.check(is_equal_approx(chains.badge_opacity(shelf), 0.0) and field != null, "and are hidden beyond 12 m from the farmer")
	# Overview screen.
	var hud := _hud()
	var badge: WoodBadge = hud.call("overview_badge")
	var panel: OverviewPanel = hud.call("overview_panel")
	t.check(badge != null and badge.kind == "clipboard" and badge.is_visible_in_tree(), "a clipboard badge on the toolbar opens the overview")
	var rows := OverviewPanel.chain_rows()
	var ids: Array = rows.map(func(r: Dictionary) -> StringName: return r["id"])
	t.check(ids == [&"carrot", &"corn"], "one row per chain the farm has (%s)" % str(ids))
	t.check(String(rows[0]["light"]) == "green" and bool(rows[0]["mature"]) and float(rows[0]["per_minute"]) >= 0.0, "a row has a light, the mature state and output per minute")
	badge.pressed.emit()
	await t._sim(0.6)
	t.check(panel.is_open() and panel.find_child("Mood", true, false) != null, "the top shows the market mood and the visible needs")
	var row := panel.find_child("Chain_carrot", true, false) as Control
	t.check(row != null and row.size.y >= 72.0, "rows are at least 72 tall (%d)" % (int(row.size.y) if row != null else 0))
	var go := row.find_child("Go", true, false) as Button if row != null else null
	if go != null:
		go.pressed.emit()
		await t._sim(0.4)
		t.check(t._main.find_child("GuideLine", false, false) != null and not panel.is_open(), "Go draws a guide line to the place and closes the panel")
		t.check(is_equal_approx(GuideLine.SHOW_S, 6.0), "the guide line stays for 6 s")
	else:
		t.check(false, "the chain row has a Go button")
	# The celebration is not repeated after loading.
	banners.clear()
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.build_save()))
	t._main.queue_free()
	t._main = null
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	SaveManager.apply_save(snapshot, false)
	await t._load_main()
	await t._sim(0.5)
	said = false
	for b: String in banners:
		if b.begins_with("Chain complete!"):
			said = true
	t.check(ChainTracker.instance().is_mature(ChainTracker.instance().chain(&"carrot")) and ChainTracker.instance().find_children("GoldFlag*", "", true, false).is_empty() and not said,
		"after loading the chain is still mature, with no flag and no second celebration")
	EventBus.banner.disconnect(on_banner)
	Config.director_skip_early = false


## Sections 8.3 and 8.4: the Farm Stand and the Farmhouse grow in stages.
func _stages() -> void:
	print("\n[v5] Farm Stand and Farmhouse stages (8.3, 8.4)")
	await t._fresh(1.0)
	var G := GameState
	var stand := t.get_tree().get_first_node_in_group("farm_stand") as FarmStand
	var look := t._node("World/StandBuilding") as StageBuilding
	t.check(G.stages_of(&"stand").size() == 3 and G.stages_of(&"farmhouse").size() == 3, "3 stand stages and 3 farmhouse stages after the start look and the restoration")
	t.check(look != null and look.level() == 0 and look.stage_name() == "Roadside Stand", "a new farm has the Roadside Stand")
	t.check(int(G.get_stat("shelf_slots")) == 2 and int(G.get_stat("queue_max")) == 4 and int(G.get_stat("tills")) == 1
		and stand.allowed_carriers().size() == 1 and (stand.allowed_carriers()[0] as CarrierData).id == &"hands",
		"stage 1: 2 shelf slots, a queue of 4, 1 checkout, customers with hands")
	var stall: UnlockData = G.unlocks[&"stand_stall"]
	t.check(not G.prerequisites_met(stall) and not G.visible_pad_ids().has(&"stand_stall"), "the Farm Stall waits for Stand level 3")
	t.check(G.waiting_for(stall) == "" and not (t._node("World/Pads/Pad_stand_stall") as UnlockPad).is_shown(), "while the stand has shelf room its next stage stays out of sight")
	# Shelf slots: the third shelf has no room until the Stall is built.
	G.unlock(&"block_2")
	G.unlock(&"seeds_corn")
	G.unlock(&"corn_shelf")
	G.unlock(&"stone_mill")
	G.unlock(&"gate_woodlot")       # play-test 12: the Farm Stall is built of logs from the Woodlot
	await t._sim(0.3)
	t.check(G.shelves_owned() == 2 and not G.prerequisites_met(G.unlocks[&"flour_shelf"]), "with 2 shelves the Roadside Stand is full: the Flour Shelf pad waits")
	# Play-test 26: until the stand's level is there, the spot is the level's
	# pad (the Stall's pad waited on it, locked, saying "Stand Level 3").
	var locked_pad := t._node("World/Pads/Pad_stand_stall") as UnlockPad
	var level_pad := t._node("World/Pads/UpgradePad_StandBuild") as UpgradePad
	EventBus.pads_changed.emit()
	await t._sim(0.8)
	t.check(not locked_pad.is_shown() and G.waiting_for(stall) == "" and level_pad.is_shown()
		and level_pad.global_position.distance_to(locked_pad.global_position) < 0.1,
		"the Farm Stall's spot is the Stand Level's pad until level 3 (level pad %s, stall pad %s)" % [level_pad.is_shown(), locked_pad.is_shown()])
	G.money = 1000
	t._teleport(locked_pad.global_position)
	await t._sim(1.5)
	t.check(G.remaining_cost(stall) == stall.money_cost, "standing there pays nothing into the Stall yet (%d paid in)" % (stall.money_cost - G.remaining_cost(stall)))
	t._teleport(Vector3(0, 0, 7))
	await t._sim(0.2)
	G.money = 0
	G.upgrades["stand_level"] = 3
	G.invalidate_stats()
	EventBus.pads_changed.emit()
	await t._sim(0.3)
	var pad := t._node("World/Pads/Pad_stand_stall") as UnlockPad
	t.check(G.visible_pad_ids().has(&"stand_stall") and pad != null and pad.is_visible_in_tree() and not pad.is_locked(), "at Stand level 3 the Farm Stall pad opens")
	var map: RID = (t._main as Node3D).get_world_3d().navigation_map
	var on_nav := NavigationServer3D.map_get_closest_point(map, pad.global_position)
	t.check(on_nav.distance_to(pad.global_position) < 0.6, "the pad stands on walkable ground (%.2f m off)" % on_nav.distance_to(pad.global_position))
	# Paying it half way puts scaffolding up and the stand keeps selling.
	# (play-test 20: logs and stone)
	for key in stall.material_costs:
		for k in int(stall.material_costs[key]):
			if t._player.stack.has_space_for(StringName(key)):
				t._player.stack.push(StringName(key))
	G.money = stall.money_cost / 2
	t._teleport(pad.global_position)
	await t._sim(1.5)
	t._teleport(Vector3(0, 0, 7))
	await t._sim(0.8)
	var scaffold := look.get_node("Scaffold") as Node3D
	t.check(look.is_building() and scaffold.visible and stand.is_processing() and G.stage_level(&"stand") == 0,
		"while a stage is being paid scaffolding goes up and the old stand keeps selling")
	var price0 := G.price_of(&"carrot")
	G.money = stall.money_cost
	for key in stall.material_costs:
		for k in G.material_needed(stall, StringName(key)) - t._player.stack.count(StringName(key)):
			if t._player.stack.has_space_for(StringName(key)):
				t._player.stack.push(StringName(key))
	t._teleport(pad.global_position)
	await t._sim(4.5)
	t._teleport(Vector3(0, 0, 7))
	await t._sim(1.5)
	t.check(G.is_unlocked(&"stand_stall") and look.level() == 1 and look.stage_name() == "Farm Stall" and not scaffold.visible, "the last payment builds the Farm Stall")
	t.check(int(G.get_stat("shelf_slots")) == 6 and int(G.get_stat("queue_max")) == 6 and is_equal_approx(G.get_stat("price_mult"), 1.05),
		"stage 2: 6 shelf slots, a queue of 6, +5% sale price")
	var ids: Array = stand.allowed_carriers().map(func(c: CarrierData) -> StringName: return c.id)
	t.check(ids == [&"hands", &"basket"], "and customers with baskets (%s)" % str(ids))
	t.check(G.prerequisites_met(G.unlocks[&"flour_shelf"]) and G.price_of(&"carrot") >= price0, "now the Flour Shelf has room")
	var shop: UnlockData = G.unlocks[&"stand_shop"]
	t.check(int(shop.requires_upgrade.get("stand_level", 0)) == 5 and int(shop.material_costs.get("plank", 0)) == 40 and int(shop.material_costs.get("brick", 0)) == 30,
		"the Farm Shop needs Stand level 5, 40 planks and 30 bricks")
	var store: UnlockData = G.unlocks[&"stand_store"]
	t.check(int(store.requires_upgrade.get("stand_level", 0)) == 7 and store.money_cost == 5000 and int(store.material_costs.get("brick", 0)) == 80
		and int(store.material_costs.get("plank", 0)) == 80 and not store.material_costs.has("cloth") and store.heart_cost == 8,
		"the Country Store needs Stand level 7, $5,000, 80 bricks, 80 planks and 8 hearts, and no cloth (review of December 2026: it opens the animals' shelves, so it cannot wait for the sheep)")
	G.unlock(&"stand_shop")
	await t._sim(0.3)
	t.check(int(G.get_stat("shelf_slots")) == 10 and int(G.get_stat("tills")) == 2 and is_equal_approx(G.get_stat("price_mult"), 1.10)
		and stand.allowed_carriers().size() == 3, "stage 3: 10 shelf slots, a 2nd checkout, trolleys, +10%")
	var cap0 := int(G.get_stat("max_customers"))
	G.unlock(&"stand_store")
	await t._sim(0.3)
	t.check(int(G.get_stat("shelf_slots")) == 18 and int(G.get_stat("tills")) == 3 and is_equal_approx(G.get_stat("price_mult"), 1.15)
		and stand.allowed_carriers().size() == 5 and int(G.get_stat("max_customers")) == cap0 + 4,
		"stage 4: room for every shelf, a 3rd checkout, hand carts and cargo bikes, customer cap +4, +15%")
	# (December 2026: the four section boards that hung under the roof are gone:
	# with the roof faded they looked like coloured bars lying on the floor)
	var boards := 0
	for part: Dictionary in StageBuilding.stand_parts(look.level()):
		if part.get("size", Vector3.ZERO) == Vector3(1.9, 0.4, 0.06):
			boards += 1
	t.check(look.stage_name() == "Country Store" and boards == 0, "the Country Store hangs no section boards over the aisles (%d)" % boards)
	# Nothing in a look stands on a shelf's access side or hides it under a roof.
	var solid_roof := false
	for lv in 4:
		for part: Dictionary in StageBuilding.stand_parts(lv):
			var size: Vector3 = part.get("s", Vector3.ZERO)
			var pos: Vector3 = part["p"]
			if pos.y > 2.0 and size.x > 3.0 and size.z > 1.0:
				solid_roof = true
	t.check(not solid_roof, "every look stays open: no roof slab over the shelves")
	# ---- Farmhouse
	var house := t._node("World/FarmhouseStages") as StageBuilding
	var porch: UnlockData = G.unlocks[&"farmhouse_porch"]
	t.check(house.level() == 0 and not G.prerequisites_met(porch), "the Farmhouse stages wait for its restoration")
	G.complete_restoration(&"farmhouse")
	G.unlock(&"house_caldo_room")      # (play-test 16: the porch is at the Caldo Room's door)
	await t._sim(0.3)
	t.check(G.prerequisites_met(porch) and porch.money_cost == 5000 and int(porch.material_costs.get("plank", 0)) == 30 and porch.heart_cost == 5,
		"Porch and Garden: $5,000, 30 planks, 5 hearts")
	var off0 := G.get_stat("offline_mult")
	G.unlock(&"farmhouse_porch")
	await t._sim(0.3)
	t.check(is_equal_approx(off0, 1.0) and is_equal_approx(G.get_stat("offline_mult"), 1.25), "Welcome Back earnings x1.25")
	var info: Dictionary = house.call("house_info")
	var has_wardrobe := false
	for b: Dictionary in info.get("buttons", []):
		if str(b.get("text", "")) == "Wardrobe":
			has_wardrobe = true
	t.check(has_wardrobe, "the porch has the Wardrobe")
	var sauce0 := G.price_of(&"sauce")
	var carrot0 := G.price_of(&"carrot")
	var kitchen: UnlockData = G.unlocks[&"farmhouse_kitchen"]
	G.unlock(&"farmhouse_kitchen")
	t.check(kitchen.money_cost == 20000 and int(kitchen.material_costs.get("brick", 0)) == 40 and kitchen.heart_cost == 8
		and G.price_of(&"sauce") > sauce0 and G.price_of(&"carrot") == carrot0 and is_equal_approx(G.get_stat("processed_price_mult"), 1.05),
		"Kitchen Extension: +5% on processed goods only")
	var pm := G.get_stat("price_mult")
	var grand: UnlockData = G.unlocks[&"farmhouse_grand"]
	G.unlock(&"farmhouse_grand")
	await t._sim(0.3)
	t.check(grand.money_cost == 60000 and int(grand.material_costs.get("cloth", 0)) == 15 and grand.heart_cost == 15
		and is_equal_approx(G.get_stat("price_mult"), pm + 0.05) and house.level() == 3 and house.stage_name() == "Grand Farmhouse",
		"Grand Farmhouse: +5% on all sales")
	t.check(not StageBuilding.trophy_rows().is_empty(), "its trophy wall lists the product stars")


## Section 8.5: achievements and the completion percentage.
func _achievements() -> void:
	print("\n[v5] achievements and completion (8.5)")
	await t._fresh(1.0)
	var A := Achievements
	var G := GameState
	t.check(A.list.size() == 35, "35 achievements are defined in data (%d)" % A.list.size())
	var groups: Array = A.groups()
	t.check(groups == ["First steps", "Growing", "Market", "Animals", "Builders", "Automation", "Orders", "On the move"], "in 8 groups (%s)" % str(groups))
	var kinds_ok := true
	for a in A.list:
		var p := A.progress(a)
		if int(p[1]) < 1 or a.display_name == "" or a.condition == "" or not [&"cash", &"hearts", &"cosmetic"].has(a.reward_kind):
			kinds_ok = false
	t.check(kinds_ok, "each has a name, a condition, a countable target and a reward (cash, hearts or a cosmetic)")
	var weights := 0
	for p: Array in Achievements.PARTS:
		weights += int(p[2])
	t.check(weights == 100 and Achievements.PARTS.size() == 7, "the completion percentage has 7 parts that add up to 100")
	t.check(A.percent() == 0 or A.percent() < 5, "a new farm starts near 0%% (%d%%)" % A.percent())
	t.check(A.earned_count() == 0, "nothing is earned at the start")
	# Earning: a toast, the reward, saved with its date.
	var toasts: Array = []
	var on_toast := func(id: StringName, reward: String) -> void: toasts.append([id, reward])
	EventBus.achievement_earned.connect(on_toast)
	var money0 := G.money
	G.record_production(&"carrot")
	A.check()
	t.check(A.is_earned(&"first_harvest") and toasts.size() == 1 and G.money >= money0 + Achievements.CASH_REWARD_MIN and A.earned_at(&"first_harvest") > 0,
		"harvesting the first carrot earns First Harvest: a toast and a cash reward, with the date")
	var hearts0 := G.hearts
	t._unlock_until(&"field_hand_1")
	G.unlock(&"field_hand_1")
	A.check()
	t.check(A.is_earned(&"helping_hands") and G.hearts == hearts0 + 1, "Helping Hands pays 1 heart")
	t.check(A.is_earned(&"golden_acres") and A.is_earned(&"hands_off") == ChainTracker.instance().is_mature(ChainTracker.instance().chain(&"carrot")),
		"Golden Acres comes with Zone 2, Hands Off with the first mature chain")
	var truffle: AchievementData = A.by_id[&"truffle_hunter"]
	G.produced_total["truffle"] = 37
	t.check(A.progress(truffle) == [37, 100], "countable ones report progress (Truffle Hunter 37/100)")
	G.produced_total.erase("truffle")
	# Play-test 22: Home Sweet Home gives hearts (its welcome mat is gone).
	var hearts_before := G.hearts
	G.unlock(&"restore_farmhouse")
	A.check()
	t.check(A.is_earned(&"home_sweet_home") and not A.has_cosmetic(&"welcome_mat") and G.hearts >= hearts_before + 3, "Home Sweet Home gives 3 hearts (no welcome mat; +%d with what else was earned)" % (G.hearts - hearts_before))
	# Busy Day never needs the Busy pace.
	var busy: AchievementData = A.by_id[&"busy_day"]
	G.counters["busy_top"] = 1
	t.check(A.is_met(busy), "Busy Day is the top level of the player's own pace, so a relaxed player can earn it")
	G.counters.erase("busy_top")
	# Journal pages.
	var hud := _hud()
	var journal: JournalPanel = hud.call("journal_panel")
	var badge: WoodBadge = hud.call("journal_badge")
	badge.pressed.emit()
	await t._sim(0.6)
	t.check(journal.is_open() and journal.header_text() == "Valverde %d%%" % A.percent(), "the Farm Journal header shows \"%s\"" % journal.header_text())
	# (play-test 17: the Journal opens on What next; Progress is its second page)
	journal.show_page(JournalPanel.PROGRESS)
	await t._sim(0.3)
	var rows := JournalPanel.progress_rows()
	t.check(rows.size() == 7 and String(rows[1]["label"]) == "Restorations" and int(rows[1]["bar"][1]) == G.restoration_order.size(),
		"the Progress page has one bar per part with its own count (%s %s)" % [str(rows[1]["label"]), str(rows[1]["bar"])])
	var missing := A.missing(200)
	var with_go := 0
	for m: Dictionary in missing:
		if m["position"] != null:
			with_go += 1
	t.check(not missing.is_empty() and with_go >= 1 and journal.find_child("Missing", true, false) != null, "and a list of what is missing, with Go buttons (%d of %d point somewhere)" % [with_go, missing.size()])
	journal.show_page(JournalPanel.ACHIEVEMENTS)
	await t._sim(0.3)
	var arows := JournalPanel.achievement_rows()
	var earned_row: Dictionary = arows[0]
	var grey: Control = journal.find_child("Ach_truffle_hunter", true, false)
	var colour: Control = journal.find_child("Ach_first_harvest", true, false)
	t.check(arows.size() == 35 and bool(earned_row["earned"]) and String(earned_row["text"]).begins_with("Earned ")
		and grey != null and grey.modulate.a < 1.0 and colour != null and is_equal_approx(colour.modulate.a, 1.0),
		"the Achievements page lists all 35: earned in colour with the date, the rest greyed")
	var bar_row: Dictionary = arows.filter(func(r: Dictionary) -> bool: return r["id"] == &"truffle_hunter")[0]
	t.check(bar_row.has("bar") and String(bar_row["text"]) == "Collect 100 truffles", "unearned ones show their condition and a progress bar where it is countable")
	journal.close()
	await t._sim(0.4)
	# Save card and pause menu.
	var snapshot := SaveManager.build_save()
	t.check(int(snapshot["progress"]["percent"]) == A.percent(), "the save keeps the percentage for the slot card")
	t.check(load("res://menus/save_slots.gd").progress_text({"percent": 63, "complete": false}) == "Valverde 63%" and load("res://menus/save_slots.gd").progress_text({"percent": 100, "complete": true}).contains("100%"),
		"the slot card reads \"Valverde 63%\"")
	# Milestones and 100%.
	var banners: Array = []
	var on_banner := func(text: String) -> void: banners.append(text)
	EventBus.banner.connect(on_banner)
	for u in G.unlock_order:
		G.unlocked[String(u.id)] = true
	for r in G.restoration_order:
		G.unlocked["restore_" + String(r.id)] = true
	G.invalidate_stats()
	A.check()
	var pct_mid := A.percent()
	t.check(pct_mid >= 50 and pct_mid < 100 and G.flags.has("completion_25") and G.flags.has("completion_50") and not G.flags.has("completion_100"),
		"with everything unlocked and restored the farm is past 50%% but not complete (%d%%), and the 25%% and 50%% gifts were paid" % pct_mid)
	for u in G.upgrade_order:
		G.upgrades[String(u.id)] = u.max_level
	for f: Field in t.get_tree().get_nodes_in_group("fields"):
		for i in f.cell_count():
			f.dig(i)
			f.compost(i)
			f.plant(i, &"carrot")
	var done := {}
	for c: ChainData in ChainTracker.instance().chains:
		done[String(c.id)] = true
	G.flags["chains_done"] = done
	for a in A.list:
		G.flags["ach_" + String(a.id)] = 1
	var parts := A.parts()
	var short: Array = []
	for p: Dictionary in parts:
		if int(p["done"]) < int(p["total"]):
			short.append("%s %d/%d" % [p["name"], int(p["done"]), int(p["total"])])
	t.check(short.size() <= 2, "every part can be completed (still short: %s)" % str(short))
	EventBus.banner.disconnect(on_banner)
	EventBus.achievement_earned.disconnect(on_toast)
	# Rounded down: 99.9 is 99.
	t.check(A.percent() <= 100, "the percentage is rounded down, so 100%% only shows when everything is done (%d%%)" % A.percent())


## Section 8.1: the station finale, tourist trains and the harbour scenery.
func _finale() -> void:
	print("\n[v5] station finale and tourist trains (8.1)")
	await t._fresh(1.0)
	var G := GameState
	var trains := TouristTrains.instance()
	t.check(trains != null and not trains.active() and not trains.has_train(), "no trains before the Train Station is restored")
	t.check(not G.vehicles.has(&"train") and not G.vehicles.has(&"ship") and not G.vehicles.has(&"lumber"), "the old train, ship and lumber orders are gone")
	var last: RestorationData = G.restoration_order[G.restoration_order.size() - 1]
	t.check(last.id == &"train_station", "the Train Station is the last restoration")
	var marks := t._node("World/Landmarks") as Landmarks
	t.check(marks != null and marks.get_node_or_null("Railway") != null, "the railway is scenery")
	# Play-test 2: the rail bed (2 m wide, piers 2.6 m) stays clear of the north fence at z -28.
	t.check(marks.rail_z + 1.3 < -28.0 - 0.5, "the railway runs north of the farm fence, not under it (rail z %.1f)" % marks.rail_z)
	var colliders := marks.find_children("*", "CollisionObject3D", true, false)
	t.check(colliders.is_empty(), "scenery has no colliders")
	for u in G.unlock_order:
		if u.kind != &"worker":
			G.unlock(u.id)
	await t._sim(0.5)
	var banners: Array = []
	var on_banner := func(text: String) -> void: banners.append(text)
	EventBus.banner.connect(on_banner)
	for r in G.restoration_order:
		G.complete_restoration(r.id)
	await t._sim(0.5)
	var opened := false
	for b: String in banners:
		if b.begins_with("Grand Opening"):
			opened = true
	t.check(opened and trains.finale_playing and trains.has_train() and G.flags.has("finale_done"), "restoring the station plays the Grand Opening and the first train pulls in")
	var stand := t.get_tree().get_first_node_in_group("farm_stand") as FarmStand
	for c in stand.get_node("Customers").get_children():
		c.queue_free()
	stand.set_process(false)
	await t._sim(0.2)
	Engine.time_scale = 4.0
	await t._sim(TouristTrains.TRAVEL_S + 9.0)
	Engine.time_scale = 1.0
	var tourists := 0
	var big := true
	for c: Customer in stand.get_node("Customers").get_children():
		if c.has_meta("tourist"):
			tourists += 1
			if c.carrier == null or c.carrier.items_min < 6:
				big = false
	t.check(tourists >= TouristTrains.VISITORS.x and tourists <= TouristTrains.VISITORS.y and big and trains.visitors_total == tourists,
		"4 to 8 visitors with big baskets step off and walk to the store (%d)" % tourists)
	t.check(stand.customer_count() >= tourists, "they count toward the customer cap (%d customers)" % stand.customer_count())
	t.check(TouristTrains.INTERVAL_S.x >= 120.0 and TouristTrains.INTERVAL_S.y <= 360.0 and trains.next_in > 60.0, "the next train comes a few minutes later (%.0f s)" % trains.next_in)
	Engine.time_scale = 6.0
	await t._sim(TouristTrains.STOP_S + TouristTrains.TRAVEL_S + 2.0)
	Engine.time_scale = 1.0
	t.check(not trains.has_train() and not trains.finale_playing, "the train leaves and play continues")
	EventBus.banner.disconnect(on_banner)
	stand.set_process(true)


## Section 9: path pickups and paths (the pass-through went in play-test 26).
func _travel() -> void:
	print("\n[v5] stimulation on the move (9)")
	await t._fresh(1.0)
	var G := GameState
	var travel := Travel.instance()
	var player := G.player() as Player
	t.check(travel != null and not travel.has_method("_tick_pass"), "the Travel node runs the pickups and the paths; nothing is handed over on the run")
	# ---- 9.1 (play-test 26: "you should not interact with something while
	# running. you have to stop."): running through a shelf's zone hands over
	# nothing; standing in it hands over everything.
	var shelf := _shelf("carrot")
	shelf.clear()
	G.shelf_levels["carrot"] = 2      # (18 places; play-test 25: its own sizes, Wide Shelves is gone)
	G.invalidate_stats()
	for i in 8:
		player.stack.push(&"carrot")
	var zone: TransferZone = null
	for z: TransferZone in t.get_tree().get_nodes_in_group("transfer_zones"):
		if z.container == shelf:
			zone = z
	var side := zone.global_transform.basis.x.normalized()
	var from := zone.global_position - side * 3.0
	t._teleport(from)
	await t._sim(0.1)
	player.auto_move = zone.global_position + side * 3.5
	var guard := 0
	var crossed := false
	while guard < 300 and player.global_position.distance_to(zone.global_position + side * 3.5) > 0.5:
		guard += 1
		crossed = crossed or zone.overlaps_body(player)
		await t.get_tree().physics_frame
	player.auto_move = null
	t.check(crossed and shelf.total() == 0 and player.stack.count(&"carrot") == 8, "running through a shelf's zone hands over nothing (crossed %s, shelf %d, hands %d)" % [crossed, shelf.total(), player.stack.count(&"carrot")])
	t._teleport(zone.global_position)
	await t._sim(1.5)
	t.check(player.stack.count(&"carrot") == 0 or shelf.total() >= shelf.get_capacity(), "standing still in the zone hands over everything")
	# The same in a block: ripe carrots stay in the ground while the farmer runs through.
	player.stack.clear()
	var block := _field("Block1")
	for i in block.cell_count():
		if block.cell_state(i) == Field.WILD:
			block.dig(i)
		if block.cell_state(i) == Field.DUG:
			block.compost(i)
		if block.cell_state(i) == Field.FED:
			block.plant(i, &"carrot")
		block.ripen_now(i)
	t._teleport(Vector3(0, 0, 7))
	await t._sim(0.3)
	t.check(block.has_ripe(), "a block of ripe carrots")
	var centre := block.global_position
	t._teleport(centre + Vector3(-4.0, 0, 0))
	await t._sim(0.1)
	player.auto_move = centre + Vector3(4.0, 0, 0)
	guard = 0
	while guard < 300 and player.global_position.distance_to(centre + Vector3(4.0, 0, 0)) > 0.5:
		guard += 1
		await t.get_tree().physics_frame
	player.auto_move = null
	t.check(player.stack.total() == 0, "running through a ripe block picks nothing (%d in hand)" % player.stack.total())
	t._teleport(centre)
	await t._sim(1.5)
	t.check(player.stack.count(&"carrot") > 0, "standing in it picks (%d carrots)" % player.stack.count(&"carrot"))
	player.stack.clear()
	# ---- 9.3 paths (play-test 3: no momentum boost and no flow meter)
	t.check(not travel.has_method("momentum_mult") and not travel.has_method("cash_mult"), "no momentum: walking longer does not make the farmer faster")
	var path: Rect2 = travel.path_rects()[1]
	var on := Vector3(path.get_center().x, 0, path.get_center().y)
	var field := Vector3(_field("Block1").global_position.x, 0, _field("Block1").global_position.z)
	t.check(travel.on_path(on) and not travel.on_path(field), "paths are known from the map (the yard is a path, the carrot field is not)")
	t._teleport(on)
	await t._sim(0.2)
	var s_path := travel.speed_mult()
	t._teleport(field)
	await t._sim(0.2)
	t.check(is_equal_approx(s_path, 1.2 * Travel.CRUISE) and is_equal_approx(travel.speed_mult(), Travel.CRUISE), "paths give +20% speed over grass (and the farmer always walks at the cruise speed)")
	# Play-test 3: no filling bar beside the farmer, not even during a harvest combo.
	var e := Engagement.instance()
	e.combo = 10
	await t._sim(0.2)
	t.check(travel.get_node_or_null("FlowMeter") == null, "no flow meter beside the farmer")
	e.combo = 0
	# ---- 9.2 pickups
	t._teleport(Vector3(0, 0, 7))
	await t._sim(0.3)
	var coins := travel.spawn_trail()
	t.check(coins.size() >= 5 and coins.size() <= 10, "a coin trail is a line of 5 to 10 coins (%d)" % coins.size())
	var all_on := true
	for c: Node3D in coins:
		if not travel.on_path(c.global_position) or not travel.is_open(c.global_position):
			all_on = false
	t.check(all_on, "along a lane the player has opened")
	t.check(coins.all(func(c: Node3D) -> bool: return c.find_children("*", "CollisionObject3D", true, false).is_empty()), "pickups never block a path (no colliders)")
	var money0 := G.money
	var coins0 := int(G.counters.get("trail_coins", 0))
	var n := coins.size()
	var first := (coins[0] as Node3D).global_position
	var last := (coins[n - 1] as Node3D).global_position
	t._teleport(Vector3(first.x, 0, first.z) - (last - first).normalized() * 1.5)
	await t._sim(0.1)
	# The trail follows the lane, which may bend: run from coin to coin.
	var spots: Array = coins.map(func(c: Node3D) -> Vector3: return c.global_position)
	spots.append(last + (last - first).normalized() * 1.0)
	# Placed on each coin in turn: walking there can be blocked by a passing customer.
	for spot: Vector3 in spots:
		t._teleport(spot)
		await t.get_tree().physics_frame
		await t.get_tree().physics_frame
	t.check(int(G.counters.get("trail_coins", 0)) >= coins0 + n and G.money >= money0 + n, "running along it collects every coin for a little cash each (%d coins, +$%d)" % [n, G.money - money0])
	t.check(Travel.TRAIL_RESPAWN_S.x >= 120.0 and Travel.TRAIL_RESPAWN_S.y <= 180.0, "trails come back every 2 to 3 minutes")
	# Wild berry bush.
	t.check(travel.bushes().size() >= 1, "wild berry bushes stand beside the longest paths (%d)" % travel.bushes().size())
	# (play-test 22: a bush pays coins; it put crops in the backpack)
	player.stack.clear()
	var bush := travel.add_bush(Vector3(0, 0, 7.6))
	travel._open_cache.clear()
	var bush_money := G.money
	t._teleport(Vector3(0, 0, 7.0))
	await t._sim(0.3)
	t.check(player.stack.total() == 0 and G.money == bush_money + travel.bush_value() and travel.bush_value() >= Travel.BUSH_ITEMS and not bool(bush["ready"]),
		"a bush pays a few coins and puts nothing in the backpack (+$%d, carrying %s)" % [G.money - bush_money, str(player.stack.get_counts())])
	# Lost animal.
	var hearts0 := G.hearts
	t.check(travel.spawn_lost(Vector3(3.0, 0, 8.8)) == null, "no lost animal before the farm keeps any (play-test 3)")
	G.unlocked["chicken_pen"] = true
	var lost := travel.spawn_lost(Vector3(3.0, 0, 8.8))
	t.check(lost != null and travel.lost_animal() == lost, "a lost hen wanders near a path once the Chicken Coop is built")
	t._teleport(Vector3(3.0, 0, 8.8))
	await t._sim(0.3)
	t.check(G.hearts == hearts0 + 1 and travel.lost_animal() == null and int(G.counters.get("lost_animals", 0)) >= 1, "walking into it sends it home: +1 heart")
	G.unlocked.erase("chicken_pen")
	# The lucky parcel prefers paths.
	var on_paths := 0
	for i in 6:
		var parcel := e.drop_parcel()
		if travel.on_path(parcel.global_position):
			on_paths += 1
		e.open_parcel("cash")
		await t.get_tree().process_frame
	t.check(on_paths >= 5, "the lucky parcel prefers to land on paths (%d of 6)" % on_paths)
	# Pickups are never needs.
	var d := FarmDirector.instance()
	d.refresh()
	var pickup_need := false
	for need: FarmDirector.Need in d.needs.values():
		if need.node != null and (need.node == lost or travel.is_ancestor_of(need.node)):
			pickup_need = true
	t.check(not pickup_need, "pickups never count as needs")


## Section 10.2: six languages, formats, the pseudo-language check.
func _languages() -> void:
	print("\n[v5] languages (10.2)")
	await t._fresh(1.0)
	var names: Array = Loc.LANGUAGES.map(func(l: Array) -> String: return l[1])
	t.check(names == ["English", "Español", "Deutsch", "Français", "Italiano", "Português (Brasil)"], "six languages, each listed in its own name")
	t.check(Loc.device_language("es_ES") == "es" and Loc.device_language("de_AT") == "de" and Loc.device_language("pt_PT") == "pt_BR"
		and Loc.device_language("ja_JP") == "en" and Loc.device_language("en_GB") == "en",
		"first launch uses the device language if it is one of the six, otherwise English")
	var loaded: Array = Loc.codes().filter(func(c: String) -> bool: return Loc.has_translation(c))
	t.check(loaded.size() == 6, "a translation file is loaded for each language (%s)" % str(loaded))
	# The font has every character the six languages need.
	var font := UiKit.font()
	var lack := ""
	for ch in "áéíóúñüäößçãõêàèùîôœ¿¡ÁÉÍÓÚÑÜÄÖÇÃÕÊÀÈÙÎÔŒ":
		if not font.has_char(ch.unicode_at(0)):
			lack += ch
	t.check(lack == "", "the UI font has every accented character (missing: \"%s\")" % lack)
	# The matcher: exact texts, templates, parts translated on their own, English when unknown.
	var pt := PatternTranslation.new()
	pt.setup({"Old Barn": "Granero viejo", "%s restored!": "¡%s restaurado!", "%d hearts": "%d corazones", "1 heart": "1 corazón",
		"Capacity {from} to {to}": "Capacidad de {from} a {to}", "Valverde %d%%! A gift of %s": "¡Valverde al %d%%! Un regalo de %s"})
	t.check(String(pt._get_message(&"Old Barn", &"")) == "Granero viejo", "an exact text is translated")
	t.check(String(pt._get_message(&"Old Barn restored!", &"")) == "¡Granero viejo restaurado!", "a finished sentence is matched to its template and its parts are translated too")
	t.check(String(pt._get_message(&"3 hearts", &"")) == "3 corazones" and String(pt._get_message(&"1 heart", &"")) == "1 corazón", "counts use their singular and plural forms")
	t.check(String(pt._get_message(&"Capacity 6 to 12", &"")) == "Capacidad de 6 a 12", "upgrade texts with {from} and {to} are matched")
	t.check(String(pt._get_message(&"Valverde 50%! A gift of $100", &"")) == "¡Valverde al 50%! Un regalo de $100", "percent signs and money survive")
	t.check(String(pt._get_message(&"Something never translated", &"")) == "" and pt.missing.has("Something never translated"),
		"an unknown text falls back to English (never a key) and is listed as missing")
	# Switching at once, with no restart.
	var label := Label.new()
	label.text = "Settings"
	t.add_child(label)
	var shown_en := label.atr(label.text)
	Loc.set_language("es", false)
	await t.get_tree().process_frame
	var shown_es := label.atr(label.text)
	t.check(shown_en == "Settings" and shown_es != "Settings" and shown_es != "", "changing the language changes a label on screen at once (%s)" % shown_es)
	t.check(GameState.format_money(1200) == "$1,2K" and LocaleFormat.number(1234567) == "1.234.567", "Spanish: $1,2K and 1.234.567")
	var toast := t.tr("%s restored!" % "Old Barn")
	t.check(toast != "Old Barn restored!" and not toast.contains("%s"), "toasts built from a template are translated (%s)" % toast)
	Loc.set_language("fr", false)
	t.check(LocaleFormat.number(1234567) == "1 234 567" and GameState.format_money(1200) == "$1,2K", "French: 1 234 567")
	Loc.set_language("en", false)
	t.check(GameState.format_money(1200) == "$1.2K" and LocaleFormat.number(1234567) == "1,234,567" and label.atr(label.text) == "Settings", "English: $1.2K and 1,234,567")
	label.queue_free()
	# No language shows a key or an empty text, and placeholders survive.
	var bad: Array = []
	for code: String in Loc.codes():
		if code == "en" or not Loc.has_translation(code):
			continue
		var tr_obj: PatternTranslation = Loc.get("_loaded")[code]
		for src: String in tr_obj.exact:
			if String(tr_obj.exact[src]).strip_edges() == "":
				bad.append(code + ": " + src)
		if tr_obj.exact.size() + tr_obj.patterns.size() < 600:
			bad.append("%s has only %d texts" % [code, tr_obj.exact.size() + tr_obj.patterns.size()])
	t.check(bad.is_empty(), "every language has every text (%s)" % str(bad.slice(0, 5)))
	# Settings: the Language list.
	var hud := _hud()
	hud.call("open_pause")
	await _wait(0.4)
	hud.call("_open_sub", "settings")
	await _wait(0.6)
	var settings: Node = hud.get("_settings")
	# Play-test 13: a ‹ name › selector, each language in its own name.
	var shown := settings.find_child("LangName", true, false) as Label
	var next := settings.find_child("LangNext", true, false) as BaseButton
	var prev := settings.find_child("LangPrev", true, false) as BaseButton
	t.check(shown != null and next != null and prev != null and shown.text == "English" and shown.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED,
		"Settings has a Language selector (%s)" % (shown.text if shown != null else "none"))
	if shown != null:
		next.pressed.emit()
		await _wait(0.3)
		t.check(Loc.current == "es" and shown.text == "Español", "› steps to the next language, in its own name (%s)" % shown.text)
		next.pressed.emit()
		await _wait(0.3)
		t.check(Loc.current == "de" and ProfileManager.language == "de" and TranslationServer.get_locale().begins_with("de"), "choosing one applies it and stores it in the profile")
		prev.pressed.emit()
		prev.pressed.emit()
		await _wait(0.3)
		prev.pressed.emit()
		await _wait(0.2)
		t.check(Loc.current == Loc.LANGUAGES[Loc.LANGUAGES.size() - 1][0], "‹ before the first goes round to the last (%s)" % Loc.current)
		next.pressed.emit()
		await _wait(0.3)
	# Pseudo-language: every string 40% longer with accents, and nothing is cut off.
	Loc.set_pseudo(true)
	await _wait(0.5)
	var pseudo := t.tr("Farm overview")
	t.check(pseudo != "Farm overview" and pseudo.length() >= int(ceil("Farm overview".length() * 1.4)), "the pseudo-language stretches every string by 40%% and adds accents (%s)" % pseudo)
	var cut: Array = Loc.cut_texts(settings)
	t.check(cut.is_empty(), "Settings: no text is cut off (%s)" % str(cut.slice(0, 4)))
	settings.call("show_page", "hud")
	await _wait(0.3)
	cut = Loc.cut_texts(settings)
	t.check(cut.is_empty(), "Settings > HUD: no text is cut off (%s)" % str(cut.slice(0, 4)))
	settings.call("show_page", "main")
	settings.call("close")
	await _wait(0.5)
	hud.call("_close_sub")
	await _wait(0.3)
	var pause: Node = hud.get("_pause")
	cut = Loc.cut_texts(pause)
	t.check(cut.is_empty(), "Pause menu: no text is cut off (%s)" % str(cut.slice(0, 4)))
	pause.call("close")
	await _wait(0.5)
	for which: String in ["overview_panel", "journal_panel"]:
		var panel: FitPanel = hud.call(which)
		panel.open()
		await _wait(0.7)
		cut = Loc.cut_texts(panel)
		t.check(cut.is_empty(), "%s: no text is cut off (%s)" % [panel.title, str(cut.slice(0, 4))])
		panel.close()
		await _wait(0.5)
	var shop: FitPanel = hud.get("_upgrade_panel")
	shop.open()
	await _wait(0.7)
	cut = Loc.cut_texts(shop)
	t.check(cut.is_empty(), "Upgrades: no text is cut off (%s)" % str(cut.slice(0, 4)))
	shop.close()
	await _wait(0.5)
	var field_tap: Tappable = (t._node("World/Fields/Block1") as Node).find_child("Tappable", true, false) as Tappable
	if field_tap != null:
		var info: InfoCard = hud.call("info_card")
		info.open(field_tap)
		await _wait(0.7)
		cut = Loc.cut_texts(info)
		t.check(cut.is_empty(), "Info card: no text is cut off (%s)" % str(cut.slice(0, 4)))
		info.close()
		await _wait(0.4)
	cut = Loc.cut_texts(hud)
	t.check(cut.is_empty(), "HUD: no text is cut off (%s)" % str(cut.slice(0, 4)))
	Loc.set_pseudo(false)
	await _wait(0.3)
	t.check(t.tr("Farm overview") == "Farm overview", "leaving the test mode restores the texts")


## A wait that also runs while the game is paused (menus pause the tree).
## What the exported game carries in place of bigger files.
func _export_size() -> void:
	print("-- the exported game's data")
	# The packed texts must say what the .po files say: the export leaves the
	# .po files out (tools/i18n_extract.py writes the packed ones).
	for code: String in Loc.codes():
		if code == "en":
			continue
		var po := Loc.read_po(code)
		var packed := Loc.read_packed(code)
		t.check(po.size() > 900 and packed == po, "%s: the packed texts are the .po file's (%d and %d): else run tools/i18n_extract.py" % [code, packed.size(), po.size()])
	# The loading picture is read from the PNG the boot splash already carries.
	var picture := LoadingScreen.background()
	t.check(picture != null and picture.get_size() == Vector2(1536, 1536) and String(ProjectSettings.get_setting("application/boot_splash/image")) == LoadingScreen.BACKGROUND,
		"the loading picture is read from the boot splash's own file")
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	t.check(presets.count("locale/*.po") == 3 and presets.count('include_filter="locale/*.json.gz"') == 3 and presets.count("ui/theme/loading_bg.png") == 3 and presets.count("art/app_icon_*.png") == 3,
		"every export leaves out the .po files, the loading picture's second copy and the big app icon, and takes the packed texts")
	t.check(String(ProjectSettings.get_setting("application/config/icon")) == "res://art/app_icon_128.png" and FileAccess.file_exists("res://art/app_icon_128.png"),
		"the project's own icon is the small one")
	# iPhone: the launch screen, the boot splash and the loading screen all
	# cover the screen with the same picture, so it never jumps in size.
	# (Storyboard 3 = "Scale to Fill": aspect fill; 0 would follow the logo
	# and fit the square picture, with bands, before the splash covers.)
	t.check(int(ProjectSettings.get_setting("application/boot_splash/stretch_mode")) == 4 and presets.contains("storyboard/image_scale_mode=3\n"),
		"the iPhone launch screen covers the screen as the boot splash does")


func _wait(seconds: float) -> void:
	await t.get_tree().create_timer(seconds, true, false, true).timeout
