extends RefCounted
## Play-test 5: one crop per block, tall grass and cut grass (bins make no
## scraps on their own), the guide's steps, upgrades without pads (tap a
## building or the Upgrades menu), bigger hórreos, the walk-in Farmhouse and
## Workers Hut, the water mill, the market's seed corner and wall units, the
## Egg Packer's removal and the version 10 save migration.
## Called by tests/v5_tests.gd (also with --v5); `--p5` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _one_crop()
	await _tall_grass()
	await _coach()
	await _upgrades()
	await _buildings()
	await _migration()
	await _languages()


func _block(k: int) -> Field:
	return t._node("World/Fields/Block%d" % k) as Field


func _first(f: Field, state: int) -> int:
	for i in f.cell_count():
		if f.cell_state(i) == state:
			return i
	return -1


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


func _one_crop() -> void:
	print("\n[play-test 5] one crop per farm block")
	await t._fresh(1.0)
	var f := _block(1)
	var player: Player = t._player
	player.stack.clear()
	t.check(f.block_crop() == &"carrot" and f.accepts(&"carrot") and not f.accepts(&"tomato"), "the first block grows carrots, and only carrots")
	var i := _first(f, Field.WILD)
	f.dig(i)
	f.compost(i)
	t.check(f.cell_state(i) == Field.FED and not f.plant(i, &"tomato") and f.cell_state(i) == Field.FED, "another crop's seed is refused in a block that grows something")
	t.check(f.plant(i, &"carrot") and f.cell_crop(i) == &"carrot", "the block's own seed is planted")
	# The farmer plants the block's seed, wherever it is in the stack.
	player.stack.push(Field.seed_of(&"carrot"))
	player.stack.push(Field.seed_of(&"tomato"))
	t.check(player.seed_for(f) == Field.seed_of(&"carrot"), "the farmer picks the block's seed out of the stack")
	GameState.unlock(&"block_2")
	await t._sim(0.3)
	var g := _block(2)
	# Play-test 8: every block's crop is fixed; Block 2 grows carrots too.
	t.check(g.block_crop() == &"carrot" and g.accepts(&"carrot") and not g.accepts(&"tomato"), "an empty block already has its crop")
	var j := _first(g, Field.WILD)
	g.dig(j)
	g.compost(j)
	t.check(not g.plant(j, &"tomato") and g.plant(j, &"carrot") and g.block_crop() == &"carrot", "a packet never changes it")
	t.check(g.get_node_or_null("Sign") != null or g.find_children("*", "Sprite3D", true, false).size() > 0, "a stake shows the block's crop")
	player.stack.clear()


## The open bin nearest the tall grass (the one the guide sends cut grass to).
func _grass_bin(area: GatherArea) -> DisposalBin:
	var from := area.nearest_ready(area.global_position)
	var best: DisposalBin = null
	for b: DisposalBin in t.get_tree().get_nodes_in_group("bins"):
		if b.is_visible_in_tree() and (best == null or b.global_position.distance_squared_to(from) < best.global_position.distance_squared_to(from)):
			best = b
	return best


func _tall_grass() -> void:
	print("\n[play-test 5] tall grass, cut grass and the Compost Bin")
	await t._fresh(1.0)
	var area := t._node("World/Gather/TallGrass") as GatherArea
	var bin := _grass_bin(area)
	var player: Player = t._player
	player.stack.clear()
	t.check(area != null and area.item_id() == &"cut_grass" and not area.node_data.solid and area.has_ready(), "tall grass grows behind the farmland, and the farmer walks through it")
	# Play-test 7: no bin by the Old Windmill any more; the farmland's is the nearest.
	t.check(bin != null and bin.is_visible_in_tree() and bin.global_position.distance_to(area.nearest_ready(bin.global_position)) < 20.0, "a Compost Bin is open from the start, a short walk from the tall grass (%s)" % (bin.name if bin else "none"))
	bin.scraps.clear()
	await t._sim(7.0)
	t.check(bin.scraps.total() == 0, "a bin makes no scraps on its own")
	t._teleport(area.nearest_ready(player.global_position))
	await t._sim(2.5)
	var cut := player.stack.count(&"cut_grass")
	t.check(cut >= 1, "walking into the tall grass cuts it (%d cut grass at %s)" % [cut, player.global_position])
	t.check(int(GameState.produced_total.get("cut_grass", 0)) >= 1, "cut grass counts for the journal")
	# In the bin: the grass first, one scrap each, then the rest (play-test 7:
	# a bin always takes everything).
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.2)
	player.stack.clear()
	player.stack.push(&"carrot")
	for k in 3:
		player.stack.push(&"cut_grass")
	player.stack.push(&"carrot")
	t._teleport(bin.to_global(Vector3(0, 0, 1.45)))
	await t._sim(3.0)
	t.check(player.stack.total() == 0, "the bin takes the cut grass and the rest of the stack")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.8)
	t.check(bin.scraps.count(&"scraps") + player.stack.count(&"scraps") == 4, "three cut grass make three scraps, two carrots one more (%d)" % (bin.scraps.count(&"scraps") + player.stack.count(&"scraps")))
	var hay := load("res://worlds/green_valley/data/recipes/hay.tres") as RecipeData
	t.check(hay != null and hay.inputs.has("cut_grass") and not hay.inputs.has("wheat"), "the Hay Baler presses cut grass, not wheat")
	t.check(GameState.unlocks.has(&"mower"), "a Mower can be hired for the tall grass")
	t.check(not (GameState.items[&"cut_grass"] as ItemData).sellable, "cut grass cannot be sold")
	player.stack.clear()


func _step() -> String:
	return String(GoalTracker.coach_step().get("key", ""))


func _coach() -> void:
	print("\n[play-test 5] the guide: go here, do this")
	await t._fresh(1.0)
	var player: Player = t._player
	var coach: Coach = _hud().call("coach")
	# Play-test 8: past the tutorial the guide shows when asked with the "?".
	coach.ask()
	var f := _block(1)
	player.stack.clear()
	await t._sim(1.0)
	var step := GoalTracker.coach_step()
	var area := t._node("World/Gather/TallGrass") as GatherArea
	t.check(String(step["key"]) == "Walk into the tall grass to cut it" and step["pos"] != null
		and (step["pos"] as Vector3).distance_to(area.nearest_ready(player.global_position)) < 0.1, "a new farm is sent to the tall grass")
	t.check(coach.showing() != "" and coach.visible, "the guide's line is on screen (asked for)")
	var beacon := (t._main as Node).get_node_or_null("CoachBeacon") as Node3D
	t.check(beacon != null and beacon.visible and beacon.global_position.distance_to(step["pos"]) < 0.2, "a marker stands on the spot")
	t.check(not TipCard.TIPS.has("farming"), "the long farming card is gone")
	GameState.goals_done["produce_cut_grass"] = true
	player.stack.push(&"cut_grass")
	# (play-test 6: from the grass, where the farmer is when carrying it)
	t._teleport(area.nearest_ready(area.global_position))
	await t._sim(0.1)
	player.stack.clear()
	player.stack.push(&"cut_grass")
	step = GoalTracker.coach_step()
	var bin := _grass_bin(t._node("World/Gather/TallGrass") as GatherArea)
	t.check(String(step["key"]).begins_with("Carry the cut grass to the green bin") and (step["pos"] as Vector3).distance_to(bin.to_global(Vector3(0, 0, 1.45))) < 0.5,
		"carrying cut grass: to the bin's pad (%s, %s)" % [step["key"], step["pos"]])
	player.stack.clear()
	GameState.goals_done["produce_scraps"] = true
	t.check(_step().begins_with("Walk over the wild ground"), "then: dig the wild ground")
	GameState.goals_done["counter_dug_3"] = true
	var i := _first(f, Field.WILD)
	f.dig(i)
	t.check(_step() == "Walk into the tall grass to cut it", "a dug cell and no scraps anywhere: back to the grass")
	bin.scraps.push(&"scraps")
	t.check(_step() == "Pick up the scraps beside the green bin", "scraps at a bin: pick them up")
	player.stack.push(&"scraps")
	step = GoalTracker.coach_step()
	t.check(String(step["key"]) == "Walk over the dug cells to spread the scraps" and (step["pos"] as Vector3).distance_to(f.to_global(f.cell_position(i))) < 0.1,
		"carrying scraps: to the dug cell")
	player.stack.clear()
	f.compost(i)
	GameState.goals_done["counter_composted_3"] = true
	# (play-test 8: planting is now the second goal; ask for it again here)
	GameState.goals_done.erase("counter_planted_3")
	GameState.money = 100
	step = GoalTracker.coach_step()
	var stall := t._node("World/Buildings/SeedHut/StallCarrot") as Node3D
	t.check(String(step["key"]).begins_with("Buy carrot seeds") and (step["pos"] as Vector3).distance_to(stall.global_position) < 0.1, "a composted cell: buy seeds in the Seed Hut")
	player.stack.push(Field.seed_of(&"carrot"))
	t.check(_step() == "Walk over the dark, composted cells to plant your seeds", "carrying seeds: plant them")
	player.stack.clear()
	f.plant(i, &"carrot")
	GameState.goals_done["counter_planted_3"] = true
	# Next goal: Farm Block 2, which costs money.
	GameState.money = 0
	GameState.cash_pad_value = 0
	f.ripen_now(i)
	t.check(_step() == "Walk over the ripe crops to harvest them", "no money for the next thing: harvest")
	player.stack.push(&"carrot")
	step = GoalTracker.coach_step()
	t.check(String(step["key"]) == "Put the %s on its table in the market" and String(step["arg"]) == "Carrot", "carrying carrots: to their table")
	player.stack.clear()
	GameState.cash_pad_value = 12
	t.check(_step() == "Collect your money at the till", "money waiting: to the till")
	GameState.cash_pad_value = 0
	GameState.money = 5000
	step = GoalTracker.coach_step()
	t.check(String(step["key"]) == "Stand on the marked pad to pay for: %s" and step["pos"] != null, "enough money: to the pad")
	GameState.goals_done["unlock_block_2"] = true
	GameState.goals_done["unlock_seeds_wheat"] = true
	await t._sim(1.0)
	t.check(coach.showing() != "", "asked for, the guide stays on step after step")
	coach.turn_off()
	GameState.money = 0


func _upgrades() -> void:
	print("\n[play-test 5] upgrades: tap a building or use the menu, no pads")
	await t._fresh(1.0)
	var home := t._node("World/Stations/Farmhouse") as UpgradeStation
	t.check(home.get_node_or_null("Mat") == null and home.get_node_or_null("Area") == null and home.get_node_or_null("Marker") != null,
		"a station has no mat to stand on, only an arrow")
	GameState.money = 0
	await t._sim(0.6)
	t.check(not home.ready_to_buy and not (home.get_node("Marker") as Node3D).visible, "with nothing to buy no arrow floats over the Farmhouse")
	GameState.money = 100000
	await t._sim(0.6)
	t.check(home.ready_to_buy and (home.get_node("Marker") as Node3D).visible, "with something to buy the arrow shows")
	t.check(UpgradeStation.for_building(t._node("World/Buildings/Farmhouse")) == home, "the Farmhouse's card opens its upgrades")
	var seeds := t._node("World/Stations/SeedHut") as UpgradeStation
	t.check(UpgradeStation.for_building(t._node("World/Buildings/SeedHut/StallCarrot")) == seeds, "a seed counter's card opens the Seed Hut's upgrades")
	var hud := _hud()
	var badge: Control = hud.call("upgrades_badge")
	t.check(badge != null and badge.is_visible_in_tree(), "the toolbar has an Upgrades badge")
	hud.call("open_upgrades_menu")
	await t._sim(0.3)
	var panel: FitPanel = hud.call("upgrade_panel")
	var rows := panel.find_children("Station*", "", true, false)
	var open := UpgradeStation.open_stations(t.get_tree())
	t.check(panel.is_open() and bool(panel.call("is_menu")) and rows.size() == open.size() and open.size() >= 3,
		"the Upgrades menu lists every building that sells upgrades (%d)" % rows.size())
	(panel.get("_menu_buttons")["Farmhouse"] as Button).pressed.emit()
	await t._sim(0.3)
	t.check(panel.call("station") == home and not bool(panel.call("is_menu")), "a row opens that building's upgrades")
	panel.call("close")
	await t._sim(0.2)
	# Hórreos: their own upgrade.
	var store := t._node("World/Stations/Horreos") as UpgradeStation
	t.check(not store.is_open(), "the hórreos' upgrades wait for the first hórreo")
	GameState.unlock(&"horreo_1")
	await t._sim(0.4)
	var h := t._node("World/Storage/Horreo1") as Horreo
	t.check(store.is_open() and UpgradeStation.for_building(h) == store, "tapping a hórreo opens the hórreos' upgrades")
	var before := h.get_capacity()
	var up: UpgradeData = GameState.upgrade_defs[&"horreo_capacity"]
	GameState.money = 1000000
	GameState.upgrades[&"horreo_capacity"] = 1
	GameState.set("_stat_cache", {})
	t.check(before == 80 and h.get_capacity() == 100, "Bigger Hórreos: a hórreo holds 20 more a level (%d -> %d)" % [before, h.get_capacity()])
	t.check(t._node("World/Storage").get_child_count() >= 9, "there are nine hórreos (a third row where the hut stood)")
	GameState.upgrades.erase(&"horreo_capacity")
	GameState.set("_stat_cache", {})
	GameState.money = 0


func _buildings() -> void:
	print("\n[play-test 5] the Farmhouse, the Workers Hut, the mill, the market")
	await t._fresh(1.0)
	var house := t._node("World/Buildings/Farmhouse") as InteriorBuilding
	var player: Player = t._player
	t.check(house != null and house.style == "farmhouse" and house.is_visible_in_tree(), "the Farmhouse is a building to walk into")
	t.check(int(house.call("_house_state")) == 0, "it starts under its old roof")
	# Play-test 6: the oven and the range stand in the wings built onto the cottage.
	for id: StringName in [&"seeds_tomato", &"house_kitchen", &"sauce_kitchen", &"seeds_pumpkin", &"house_bakehouse", &"bakery"]:
		GameState.unlock(id)
	await t._sim(0.4)
	var oven := t._node("World/Buildings/Bakery") as ProcessingBuilding
	var range_ := t._node("World/Buildings/SauceKitchen") as ProcessingBuilding
	var bakehouse := t._node("World/Buildings/Bakehouse") as InteriorBuilding
	var kitchen := t._node("World/Buildings/FarmhouseKitchen") as InteriorBuilding
	t.check(bakehouse.contains(oven.global_position) and kitchen.contains(range_.global_position), "the Bakery's oven is in the Bakehouse, the Sauce Kitchen's range in the Farmhouse Kitchen")
	var inside := true
	for pair: Array in [[oven, bakehouse], [range_, kitchen]]:
		var b: ProcessingBuilding = pair[0]
		var room: InteriorBuilding = pair[1]
		for id: StringName in b.trays:
			inside = inside and room.contains((b.trays[id] as Node3D).global_position)
		for id: StringName in b.outputs:
			inside = inside and room.contains((b.outputs[id] as Node3D).global_position)
	t.check(inside, "their trays and tables are inside too")
	t.check(not house.roof_hidden(), "from outside the roof is on")
	t._teleport(house.to_global(Vector3(-1.6, 0, 1.4)))
	await t._sim(0.6)
	t.check(house.roof_hidden() and house.room == "loom", "the old cottage (the Loom's room since play-test 7): inside, the roof fades")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.6)
	GameState.complete_restoration(&"farmhouse")
	await t._sim(0.4)
	t.check(int(house.call("_house_state")) == 1 and not house.roof_hidden(), "the restoration gives it a new roof and an upper floor")
	# The Workers Hut: beds.
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	t.check(not hut.is_visible_in_tree(), "the Workers Hut waits for its pad")
	GameState.unlock(&"helper_hut")
	await t._sim(0.5)
	t.check(hut.is_visible_in_tree() and hut.style == "hut" and hut.beds() == GameState.worker_slots() and hut.get_node_or_null("Beds") != null,
		"the Workers Hut has a bed for each worker it has room for (%d)" % hut.beds())
	var slots := GameState.worker_slots()
	GameState.upgrades[&"bigger_hut"] = 1
	GameState.set("_stat_cache", {})
	EventBus.upgrade_bought.emit(&"bigger_hut", 1)
	await t._sim(0.2)
	t.check(hut.beds() > slots, "Bigger Hut adds beds (%d -> %d)" % [slots, hut.beds()])
	GameState.upgrades.erase(&"bigger_hut")
	GameState.set("_stat_cache", {})
	# The mill, the egg packer, the market.
	GameState.unlock(&"seeds_wheat")
	GameState.unlock(&"stone_mill")
	await t._sim(0.3)
	var mill := t._node("World/Buildings/StoneMill") as ProcessingBuilding
	t.check(mill.model_id == "water_mill" and mill.global_position.x > 36.0 and Models.SPINNER_ALWAYS.has("water_mill"), "the Stone Mill is a water mill on the river bank, its wheel always turning")
	var spinner := mill.get("_spinner") as Node3D
	var turn := spinner.basis if spinner != null else Basis()
	await t._sim(0.5)
	t.check(spinner != null and not spinner.basis.is_equal_approx(turn), "the wheel turns while the mill is idle")
	t.check((t._main as Node).get_node_or_null("World/Buildings/EggPacker") == null and not GameState.unlocks.has(&"egg_packer") and not GameState.items.has(&"carton"),
		"the Egg Packer and its cartons are gone")
	# Play-test 6: the counters moved on from the market's seed corner to the Seed Hut.
	var seed_hut := t._node("World/Buildings/SeedHut") as InteriorBuilding
	var in_hut := 0
	for stall: SeedStall in t.get_tree().get_nodes_in_group("seed_stalls"):
		if seed_hut.contains(stall.global_position):
			in_hut += 1
	t.check((t._main as Node).get_node_or_null("World/Buildings/SeedShed") == null and in_hut == GameState.crops.size(),
		"the seed counters stand in the Seed Hut (%d of %d)" % [in_hut, GameState.crops.size()])
	var units := 0
	for s: Shelf in t.get_tree().get_nodes_in_group("shelves"):
		if s.wall_unit:
			units += 1
	t.check(units == 6 and (t._node("World/FarmStand/ShelfMilk") as Shelf).wall_unit, "six units stand against the hall's back wall (the fridge among them)")
	t.check(is_equal_approx(Config.CUSTOMER_SPEED, 2.7), "customers walk slower than the farmer")
	# The journal asks for a product's shelf right after its seeds or its workshop.
	var order: Array = []
	for g: GoalData in GameState.goals:
		order.append(String(g.target))
	var after := func(first: String, then: String) -> bool: return order.find(then) == order.find(first) + 1 and order.has(first)
	t.check(after.call("seeds_tomato", "tomato_shelf") and after.call("sauce_kitchen", "sauce_shelf") and after.call("stone_mill", "flour_shelf")
		and after.call("seeds_pumpkin", "pumpkin_shelf") and after.call("seeds_strawberry", "strawberry_shelf"),
		"the Farm Journal asks for every new product's shelf before the next step")


func _migration() -> void:
	print("\n[play-test 5] version 9 saves: the Egg Packer and cartons are paid back")
	var carrot := int((GameState.items[&"carrot"] as ItemData).base_price)
	var data := {"version": 9, "money": 100, "hearts": 0,
		"unlocked": ["block_2", "egg_packer", "carton_shelf", "runner_egg_packer"],
		"upgrades": {"egg_packer_speed": 2, "bigger_basket": 1},
		"containers": {"some_shelf": {"carton": 3, "egg": 2}, "only_cartons": {"carton": 1}},
		"orders": {"pickup": {"state": "loading", "t": 0.0, "items": {"carton": 2}, "loaded": {"carton": 1, "carrot": 2}},
			"van": {"state": "loading", "t": 0.0, "items": {"carrot": 4}, "loaded": {"carrot": 1}}},
		"goals_done": ["counter_dug_3"], "sold_total": {"carton": 5, "egg": 3}, "flags": {}}
	var w := GameState.world_data
	var expect := 100 + int(w.removed_unlocks[&"egg_packer"]) + int(w.removed_unlocks[&"carton_shelf"]) + int(w.removed_unlocks[&"runner_egg_packer"]) \
		+ int((w.removed_upgrades[&"egg_packer_speed"] as Array)[1]) + 4 * 54 + (54 + 2 * carrot)
	var out := SaveManager.migrate(data)
	t.check(int(out["version"]) == Config.SAVE_VERSION and Config.SAVE_VERSION >= 10, "a version 9 save becomes version 10 or later")
	t.check(int(out["money"]) == expect, "the packer, its shelf, runner and upgrade, and every carton are paid back ($%d of $%d)" % [int(out["money"]), expect])
	var owned: Array = out["unlocked"]
	t.check(owned.has("block_2") and not owned.has("egg_packer") and not owned.has("carton_shelf") and not owned.has("runner_egg_packer"), "what is gone leaves the save; the rest stays")
	t.check(not (out["upgrades"] as Dictionary).has("egg_packer_speed") and int(out["upgrades"]["bigger_basket"]) == 1, "the other upgrades are kept")
	var conts: Dictionary = out["containers"]
	t.check(not conts.has("only_cartons") and not (conts["some_shelf"] as Dictionary).has("carton") and int(conts["some_shelf"]["egg"]) == 2, "cartons leave the shelves, eggs stay")
	t.check(String(out["orders"]["pickup"]["state"]) == "cooldown" and String(out["orders"]["van"]["state"]) == "loading", "an order for cartons is cancelled; other orders go on")
	t.check((out["goals_done"] as Array).has("produce_cut_grass") and bool((out["flags"] as Dictionary).get("coach_done", false)), "a running farm skips the tall-grass lessons and the first-steps guide")
	t.check(not (out["sold_total"] as Dictionary).has("carton"), "cartons leave the books")


func _languages() -> void:
	print("\n[play-test 5] the guide, the tips and the goal note in another language")
	await t._fresh(1.0)
	Loc.set_language("es", false)
	var player: Player = t._player
	player.stack.clear()
	var goal := GoalTracker.current()
	t.check(GoalTracker.text(goal) == "Corta 3 de hierba alta: 0/3", "a goal with a counter is translated (%s)" % GoalTracker.text(goal))
	var card := _hud().find_child("TipCard", true, false) as TipCard
	card.offer("regrow", 4)
	await t._sim(0.6)
	var body := (card.get("_text") as Label).text
	t.check(card.showing() == "regrow" and body == "Una celda plantada da 4 cosechas y luego vuelve a ser salvaje.", "a tip with a number in it is translated (%s)" % body)
	card.close()
	for g: String in ["produce_cut_grass", "produce_scraps", "counter_dug_3", "counter_composted_3", "counter_planted_3"]:
		GameState.goals_done[g] = true
	GameState.money = 0
	player.stack.push(&"carrot")
	await t._sim(0.8)
	var coach: Coach = _hud().call("coach")
	var line := (coach.get("_label") as Label).text
	t.check(line == "Pon Zanahoria en su mesa del mercado", "the guide's line with a name in it is translated (%s)" % line)
	player.stack.clear()
	_hud().call("open_upgrades_menu")
	await t._sim(0.3)
	var panel: FitPanel = _hud().call("upgrade_panel")
	var english := 0
	for l in panel.find_children("*", "Label", true, false):
		var shown := (l as Label).atr((l as Label).text) if (l as Label).auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else (l as Label).text
		if shown.contains("to buy now") or shown.contains("finished") or shown.contains("Workers and"):
			english += 1
	t.check(english == 0, "the Upgrades menu's rows are translated")
	panel.call("close")
	Loc.set_language("en", false)
