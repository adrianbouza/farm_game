extends RefCounted
## Play-test 25: "the upgrade system is confusing, there is a upgrade building
## and an upgrade other things in the same building. Also in the market there
## is an upgrade that points to another upgrade pad", and "whats the purpose
## of this [Wide Shelves] if each shelve is upgraded independently?".
## A panel sells improvements only; a building's own stage is paid on its pad
## outside and nowhere else; a row that waits for a stage says which; a shelf
## grows from its own card and Wide Shelves is gone.
## And: "the workers system is confusing aswell. epecially for farming. we
## dont know easily what a worker is doing. and why is he almost always
## waiting. There are workers that make little sense, like the constructor.
## And others have a little duty that gets complete too fast and become idle.
## Like the lumberjack." One field hand does a field's whole round on any
## crop; one labourer the yard's; each says what it is doing and why it waits.
## Called by tests/v5_tests.gd (also with --v5); `--p25` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _node)


func run(runner: Node) -> void:
	t = runner
	await _panels()
	_shelves()
	_old_saves()
	_roster()
	_old_workers()
	await _field_hand()
	await _labourers()


func _station(sname: String) -> UpgradeStation:
	for s: UpgradeStation in t.get_tree().get_nodes_in_group(UpgradeStation.GROUP):
		if String(s.name) == sname:
			return s
	return null


func _panels() -> void:
	print("-- play-test 25: a panel sells improvements; a building's stage is on its pad")
	await t._fresh(1.0)
	var G := GameState
	for u in G.unlock_order:
		G.unlock(u.id)
	G.money = 1000000
	EventBus.pads_changed.emit()
	await t._sim(0.5)
	var hud := t.get_tree().get_first_node_in_group("hud")
	var panel: FitPanel = hud.call("upgrade_panel")
	for pair: Array in [["SeedHut", "seed_hut_build"], ["WorkersHut", "bigger_hut"]]:
		var st := _station(pair[0])
		if st == null:
			t.check(false, "the %s has a station" % pair[0])
			continue
		var own: UpgradeData = G.upgrade_defs[StringName(pair[1])]
		t.check(own.building and st.upgrades().has(own) and not st.sold().has(own), "%s: its own stage (%s) is not among what it sells" % [st.title, own.display_name])
		hud.call("open_station", st)
		await t._sim(0.3)
		var rows: Node = panel.get("_rows")
		var stage_rows := 0
		for r in rows.get_children():
			if String(r.name).begins_with("Stage_") or String(r.name) == "Packet_" + String(pair[1]):
				stage_rows += 1
		t.check(stage_rows == 0, "%s: its panel has no row for the building's stage" % st.title)
		panel.close()
		await t._sim(0.2)
		# It is still paid on the pad by the door.
		var pad_found := false
		for pad: UpgradePad in t.get_tree().get_nodes_in_group(UpgradePad.GROUP):
			if pad.upgrade_id == own.id:
				pad_found = true
		t.check(pad_found, "%s: the stage has its pad outside" % st.title)
	# The market: no card that only points to the stage's pad.
	var counter := _station("Counter")
	G.unlocked.erase(&"stand_stall")
	hud.call("open_station", counter)
	await t._sim(0.3)
	var crows: Node = panel.get("_rows")
	var pointers := 0
	for r in crows.get_children():
		if String(r.name).begins_with("Stage_") or r.find_child("Go", true, false) != null:
			pointers += 1
	t.check(pointers == 0 and crows.get_child_count() >= 2 and not panel.has_method("next_stage"), "the Farm Stand's panel has no card that sends you to another pad (%d rows)" % crows.get_child_count())
	panel.close()
	await t._sim(0.2)
	# A level that waits for the building's next stage: locked, and it says which stage.
	var fert: UpgradeData = G.upgrade_defs[&"fertiliser"]
	G.upgrades.erase("seed_hut_build")
	G.upgrades["fertiliser"] = int(round(G.get_stat("seed_hut_cap")))
	G.invalidate_stats()
	G.upgrades["fertiliser"] = int(round(G.get_stat("seed_hut_cap")))
	G.invalidate_stats()
	t.check(G.upgrade_capped(fert) and not G.can_buy_upgrade(fert), "Fertiliser at level %d waits for the Warehouse's next stage" % G.get_upgrade_level(&"fertiliser"))
	var seed := _station("SeedHut")
	t.check(seed.affordable_count() >= 0 and not seed.sold().is_empty(), "the Warehouse still sells its seed upgrades")
	hud.call("open_station", seed)
	await t._sim(0.3)
	var row: Node = (panel.get("_rows") as Node).get_node_or_null("Packet_fertiliser")
	var buy := row.find_child("Buy", true, false) as Button if row != null else null
	var said := ""
	if row != null:
		for l in row.find_children("*", "Label", true, false):
			said += (l as Label).text + " | "
	t.check(buy != null and buy.disabled and buy.text == "Locked", "its button reads Locked (%s)" % (buy.text if buy != null else "?"))
	t.check(said.contains("Needs stage 1 of the Warehouse"), "and the row says which stage it needs, and where (%s)" % said.left(160))
	panel.close()
	await t._sim(0.2)
	# With the stage built the level can be bought again.
	G.upgrades["seed_hut_build"] = 1
	G.invalidate_stats()
	t.check(not G.upgrade_capped(fert), "the stage built, the level is on sale again")


func _shelves() -> void:
	print("-- play-test 25: a shelf grows from its own card; Wide Shelves is gone")
	var G := GameState
	t.check(not G.upgrade_defs.has(&"wide_shelves"), "there is no Wide Shelves upgrade")
	var by_stat := 0
	for u in G.upgrade_order:
		if u.stat_key == "shelf_capacity":
			by_stat += 1
	t.check(by_stat == 0 and is_equal_approx(Config.BASE_STATS["shelf_capacity"], 6.0), "no upgrade changes every shelf at once; a shelf starts at 6")
	t.check(Shelf.SIZE_MAX == 6 and Shelf.SIZE_STEP == 6 and Shelf.SIZE_PRICE.size() == 6 and Shelf.SIZE_FLOOR.size() == 6, "a shelf has six sizes of 6: up to 42")
	var shelf: Shelf = null
	for s: Shelf in t.get_tree().get_nodes_in_group("shelves"):
		if s.item != null and s.item.id == &"carrot":
			shelf = s
	if shelf == null:
		t.check(false, "the carrot shelf is there")
		return
	G.shelf_levels = {}
	var costs: Array = []
	G.money = 10000000
	while shelf.size_level() < Shelf.SIZE_MAX:
		costs.append(shelf.size_cost())
		shelf.enlarge()
	var rising := costs.size() == 6
	for i in range(1, costs.size()):
		rising = rising and int(costs[i]) > int(costs[i - 1])
	t.check(rising and int(costs[0]) <= 20 and shelf.get_capacity() == 42, "the carrot shelf's sizes cost %s and take it to %d" % [costs, shelf.get_capacity()])
	var boards := shelf.get_node_or_null("Boards") as MeshInstance3D
	t.check(boards != null and boards.get_aabb().size.y < 0.5, "six boards along its front, in %.2f m of height" % (boards.get_aabb().size.y if boards != null else 0.0))
	var card: Dictionary = (shelf.get_children().filter(func(c: Node) -> bool: return c is Tappable)[0] as Tappable).info()
	t.check((card.get("buttons", []) as Array).is_empty(), "full grown, its card has no button left")
	G.shelf_levels = {}
	shelf.call("_refresh_boards")


func _old_saves() -> void:
	print("-- play-test 25: a farm saved with Wide Shelves keeps its room")
	var a := SaveManager.migrate({"version": 17, "money": 100, "upgrades": {"wide_shelves": 2, "fertiliser": 1}, "shelf_levels": {"carrot": 1},
		"upgrade_progress": {"wide_shelves": {"money": 5}}})
	var la: Dictionary = a.get("shelf_levels", {})
	t.check(int(a.get("version", 0)) == Config.SAVE_VERSION and Config.SAVE_VERSION >= 18, "a version 17 save becomes version %d" % int(a.get("version", 0)))
	t.check(not (a["upgrades"] as Dictionary).has("wide_shelves") and int((a["upgrades"] as Dictionary).get("fertiliser", 0)) == 1 and not (a["upgrade_progress"] as Dictionary).has("wide_shelves"),
		"Wide Shelves leaves the save; the other upgrades stay")
	t.check(int(la.get("carrot", 0)) == 3 and int(la.get("corn", 0)) == 2 and int(la.get("cake", 0)) == 2 and la.size() == 17 and int(a.get("money", 0)) == 100,
		"its two levels became two sizes of every shelf (carrot %d, corn %d), and no money changed hands" % [int(la.get("carrot", 0)), int(la.get("corn", 0))])
	var b := SaveManager.migrate({"version": 17, "money": 100, "upgrades": {"wide_shelves": 6}, "shelf_levels": {"carrot": 3}})
	var lb: Dictionary = b.get("shelf_levels", {})
	t.check(int(lb.get("carrot", 0)) == 6 and int(lb.get("corn", 0)) == 6 and int(b.get("money", 0)) == 100 + 410 + 230 + 130,
		"sizes that do not fit are paid back (carrot %d, $%d)" % [int(lb.get("carrot", 0)), int(b.get("money", 0))])
	var c := SaveManager.migrate({"version": 17, "money": 7, "upgrades": {}, "shelf_levels": {"carrot": 2}})
	t.check(int((c.get("shelf_levels", {}) as Dictionary).get("carrot", 0)) == 2 and (c.get("shelf_levels", {}) as Dictionary).size() == 1 and int(c.get("money", 0)) == 7,
		"a farm without Wide Shelves is left as it was")


func _roster() -> void:
	print("-- play-test 25: four field hands and two labourers")
	var G := GameState
	var gone := ""
	var workers := 0
	for u in G.unlock_order:
		var id := String(u.id)
		if u.kind == &"worker":
			workers += 1
		if id.begins_with("harvester_") or id.begins_with("gardener_") or ["lumberjack", "builder", "quarry_worker"].has(id):
			gone += id + " "
	t.check(gone == "" and workers == 19, "no harvester, gardener, lumberjack, builder or quarry worker is left to hire (%d workers; %s)" % [workers, gone])
	var prices: Array = []
	var have := true
	for k in range(1, 5):
		var u: UnlockData = G.unlocks.get(StringName("field_hand_%d" % k))
		have = have and u != null and u.kind == &"worker" and String(u.target_node).get_file() == "FieldHand%d" % k
		prices.append(u.money_cost if u != null else -1)
	t.check(have and not G.unlocks.has(&"field_hand_5") and int(prices[0]) < int(prices[1]) and int(prices[1]) < int(prices[2]) and int(prices[2]) < int(prices[3]),
		"field hands 1 to 4, each dearer than the last (%s)" % str(prices))
	var l1: UnlockData = G.unlocks.get(&"labourer_1")
	var l2: UnlockData = G.unlocks.get(&"labourer_2")
	t.check(l1 != null and l2 != null and l1.prerequisites.has(&"restore_sawmill") and l2.prerequisites.has(&"restore_kiln") and not G.unlocks.has(&"labourer_3"),
		"two labourers: one when the Sawmill works again, one with the Kiln")
	var fo := Helper.outfit_for(&"harvester")
	var lo := Helper.outfit_for(&"labourer")
	t.check(fo != null and fo.display_name == "Field hand" and lo != null and lo.display_name == "Labourer" and lo.badge_icon != null
		and Helper.outfit_for(&"builder") == null and Helper.outfit_for(&"lumberjack") == null, "their clothes: the field hand's straw hat, the labourer's blue boiler suit")
	t.check(Helper.Job.size() == 7 and Helper.KINDS.size() == 7, "seven jobs (there were eight)")


func _old_workers() -> void:
	print("-- play-test 25: a farm saved with the old workers")
	var a := SaveManager.migrate({"version": 17, "money": 0, "unlocked": ["start", "helper_hut", "harvester_carrot_1", "harvester_corn_1", "gardener_1", "harvester_tomato_1",
		"gardener_2", "harvester_potato_1", "harvester_kale_1", "lumberjack", "builder", "quarry_worker", "cashier"],
		"helper_levels": {"HarvesterCarrot1": 3, "HarvesterKale1": 2, "Gardener2": 4, "Builder": 2, "QuarryWorker": 5, "Cashier": 2},
		"partial_payments": {}, "upgrades": {}})
	var have: Array = a.get("unlocked", [])
	var lv: Dictionary = a.get("helper_levels", {})
	var old := ""
	for id: String in have:
		if id.begins_with("harvester_") or id.begins_with("gardener_") or ["lumberjack", "builder", "quarry_worker"].has(id):
			old += id + " "
	for n: String in lv:
		if n.begins_with("Harvester") or n.begins_with("Gardener") or ["Lumberjack", "Builder", "QuarryWorker"].has(n):
			old += n + " "
	t.check(old == "" and have.has("cashier") and int(lv.get("Cashier", 0)) == 2, "no old worker is left in it, and the others stay (%s)" % old)
	var hands := 0
	var yard := 0
	for id: String in have:
		hands += 1 if id.begins_with("field_hand_") else 0
		yard += 1 if id.begins_with("labourer_") else 0
	t.check(hands == 4 and yard == 2 and have.has("field_hand_1") and have.has("field_hand_4") and have.has("labourer_1") and have.has("labourer_2"),
		"seven field workers became four field hands, three yard workers two labourers")
	t.check(int(lv.get("FieldHand3", 0)) == 2 and int(lv.get("FieldHand4", 0)) == 4 and int(lv.get("Labourer1", 0)) == 2 and int(lv.get("Labourer2", 0)) == 5 and not lv.has("FieldHand1"),
		"the dearest of the old workers are the new ones, with their training (%s)" % str(lv))
	# Paid back: carrot ($30 and two levels, $10 and $16), corn $40, tomato $130; the lumberjack $180.
	t.check(int(a.get("money", 0)) == 30 + 10 + 16 + 40 + 130 + 180, "the others are paid back, hire and training ($%d)" % int(a.get("money", 0)))
	var b := SaveManager.migrate({"version": 17, "money": 5, "unlocked": ["start", "helper_hut", "harvester_corn_1", "builder"], "helper_levels": {"HarvesterCorn1": 2},
		"partial_payments": {"gardener_1": 120}, "upgrades": {}})
	var hb: Array = b.get("unlocked", [])
	t.check(hb.has("field_hand_1") and hb.has("labourer_1") and not hb.has("field_hand_2") and int((b.get("helper_levels", {}) as Dictionary).get("FieldHand1", 0)) == 2
		and int(b.get("money", 0)) == 125 and not (b.get("partial_payments", {}) as Dictionary).has("gardener_1"),
		"one harvester and a builder: field hand 1 and labourer 1; the $120 paid in on the gardener's pad came back ($%d)" % int(b.get("money", 0)))


func _field_of(crop: StringName) -> Field:
	for f in Field.owned(t.get_tree()):
		if f.block_crop() == crop:
			return f
	return null


## Runs `seconds` of game time, collecting what `h` says it is doing.
func _watch(h: Helper, seconds: float, seen: Dictionary) -> void:
	var left := seconds
	while left > 0.0:
		await t._sim(0.5)
		left -= 0.5
		seen[h.status_text()] = true


func _said(seen: Dictionary, start: String) -> bool:
	for k: String in seen:
		if k.begins_with(start):
			return true
	return false


func _field_hand() -> void:
	print("-- play-test 25: one field hand does a field's whole round, on any crop")
	await t._fresh(8.0)
	var G := GameState
	t._unlock_until(&"field_hand_1")
	for id in [&"field_hand_1", &"seeds_corn", &"block_2", &"block_3", &"corn_shelf"]:
		G.unlock(id)
	await t._sim(1.0)
	t._teleport(Vector3(-30, 0, 14))
	var h := t._node("World/Helpers/FieldHand1") as Helper
	t.check(h != null and h.job == Helper.Job.FIELD_HAND and h.role_name() == "Field hand" and h.item_id == &"" and h.workplace() == "Farm blocks",
		"the first worker is a field hand, bound to no crop")
	if h == null:
		return
	# Carrots ripe on one block, corn on another.
	var carrots := _field_of(&"carrot")
	var corn := _field_of(&"corn")
	for f in Field.owned(t.get_tree()):
		if corn == null and f != carrots and f.block_crop() == &"":
			corn = f
	t.check(carrots != null and corn != null, "two blocks to work")
	if carrots == null or corn == null:
		return
	for i in corn.cell_count():
		if corn.cell_state(i) == Field.WILD:
			corn.dig(i)
		corn.compost(i)
		corn.plant(i, &"corn")
		corn.ripen_now(i)
	for i in carrots.cell_count():
		if carrots.cell_state(i) == Field.GROWING:
			carrots.ripen_now(i)
	G.money = 500
	var seen: Dictionary = {}
	var corn0 := int(G.sold_total.get("corn", 0))
	var carrot0 := int(G.sold_total.get("carrot", 0))
	var corn_out := 0
	var carrot_out := 0
	var took := 0.0
	# (as long as it needs, within reason: the walk to the stand is the long part)
	while took < 180.0 and (corn_out == 0 or carrot_out == 0):
		await _watch(h, 10.0, seen)
		took += 10.0
		corn_out = int(G.sold_total.get("corn", 0)) - corn0
		carrot_out = int(G.sold_total.get("carrot", 0)) - carrot0
		for s: Shelf in t.get_tree().get_nodes_in_group("shelves"):
			if s.item != null and s.item.id == &"corn":
				corn_out += s.total()
			if s.item != null and s.item.id == &"carrot":
				carrot_out += s.total()
	t.check(corn_out > 0 and carrot_out > 0, "it picks carrots and corn and stocks both shelves (%d carrots, %d corn)" % [carrot_out, corn_out])
	t.check(_said(seen, "Picking ") and _said(seen, "Carrying "), "and says so: %s" % ", ".join(seen.keys().slice(0, 6)))
	var info: Dictionary = h._info()
	var first: Dictionary = (info["rows"] as Array)[0]
	t.check(info["title"] == "Field hand" and first.get("label", "") == "Now" and str(first.get("value", "")) != "" and (info["rows"] as Array)[1].get("label", "") == "Level",
		"its card opens with what it is doing now (%s)" % str(first.get("value", "")))
	# Worn-out ground: dug, composted and sown again by the same worker.
	await _wear_out(carrots)
	t.check(carrots.count_state(Field.GROWING) + carrots.count_state(Field.RIPE) == 0, "the carrot block is worn out")
	while corn.has_ripe():            # nothing else to pick meanwhile
		corn.take_ripe()
	for k in 4:
		h.stack.push(&"scraps", h.global_position)
	G.money = 500
	seen.clear()
	await _watch(h, 70.0, seen)
	var growing := carrots.count_state(Field.GROWING) + carrots.count_state(Field.RIPE)
	t.check(growing > 0 and _said(seen, "Digging") and _said(seen, "Composting"), "it digs the worn-out block, composts it and sows carrots again (%d cells growing; %s)" % [growing, ", ".join(seen.keys().slice(0, 7))])
	# What is on its way: it waits by its work, and a bubble says what for.
	for f in [carrots, corn]:
		while (f as Field).has_ripe():
			(f as Field).take_ripe()
	while h.stack.total() > 0:        # (a load it could not put down would be its reason)
		h.stack.pop_id(h.stack.items[0])
	for pair: Array in [[carrots, &"carrot"], [corn, &"corn"]]:      # (and so would ground it cannot compost)
		var f := pair[0] as Field
		for i in f.cell_count():
			if f.cell_state(i) == Field.WILD:
				f.dig(i)
			if f.cell_state(i) == Field.DUG:
				f.compost(i)
			if f.cell_state(i) == Field.FED:
				f.plant(i, pair[1])
		# Just sown, and a long way from ripe (the test's clock runs fast).
		var timers: Variant = f.get("_timers")
		for i in f.cell_count():
			timers[i] = 9999.0
		f.set("_timers", timers)
	var waited := 0.0
	while waited < 40.0 and h.waiting() != Helper.Wait.SOON:
		await t._sim(0.5)
		waited += 0.5
	await t._sim(3.0)
	var bubble := h.get_node_or_null("Bubble") as Node3D
	var mark := bubble.get_node_or_null("Sign") as Label3D if bubble != null else null
	var stop := bubble.get_node_or_null("Stop") as Sprite3D if bubble != null else null
	var icon := bubble.get_node_or_null("Icon") as Sprite3D if bubble != null else null
	if h.waiting() == Helper.Wait.SOON:
		t.check(h.status_text().begins_with("Waiting for the ") and h.status_text().ends_with(" to ripen") and not h.is_resting(), "nothing ripe: \"%s\"" % h.status_text())
		t.check(bubble != null and bubble.visible and mark.visible and mark.text == "..." and not stop.visible and icon.texture == UiKit.item_icon(h.waits_for()),
			"a bubble over its head shows the crop it waits for, and three dots")
	else:
		t.check(false, "it waits for the crop to ripen (it says: %s)" % h.status_text())
	# No room for what is ripe: the crop and an orange mark; it stays by its work.
	var shelves: Array = []
	for s: Shelf in t.get_tree().get_nodes_in_group("shelves"):
		if s.item != null and (s.item.id == &"carrot" or s.item.id == &"corn"):
			shelves.append(s)
			s.visible = false
	for i in carrots.cell_count():
		if carrots.cell_state(i) == Field.GROWING:
			carrots.ripen_now(i)
	waited = 0.0
	while waited < 30.0 and h.waiting() != Helper.Wait.FULL:
		await t._sim(0.5)
		waited += 0.5
	await t._sim(Helper.REST_AFTER + 4.0)
	t.check(h.waiting() == Helper.Wait.FULL and h.status_text().begins_with("Nowhere to put the ") and not h.is_resting(), "crops ripe and their shelves gone: \"%s\"" % h.status_text())
	t.check(bubble.visible and stop.visible and not mark.visible and h.waits_for() != &"" and icon.texture == UiKit.item_icon(h.waits_for()) and h.global_position.distance_to(h.job_place()) < 2.5,
		"the crop under an orange mark, and it waits by the fields (%.1f m from its place)" % h.global_position.distance_to(h.job_place()))
	for s: Shelf in shelves:
		s.visible = true
	# What only the farmer can change: a red "!", and it goes to sit by the hut.
	await _wear_out(carrots)
	await _wear_out(corn)
	while h.stack.count(&"scraps") > 0:
		h.stack.pop_id(&"scraps")
	var hut := UpgradeStation.hut(t.get_tree())
	waited = 0.0
	while waited < 120.0 and not (h.is_resting() and h.velocity.length() < 0.05 and not h.has_destination()):
		await t._sim(0.5)
		waited += 0.5
	t.check(G.find_source(&"scraps", h.global_position) == null and h.waiting() == Helper.Wait.BLOCKED and h.status_text() == "No scraps to compost the dug ground",
		"dug ground and no scraps on the farm: \"%s\"" % h.status_text())
	t.check(h.is_resting() and hut != null and h.global_position.distance_to(hut.door_position()) < 9.0 and h.global_position.distance_to(h.rest_spot()) < 1.2,
		"it goes to sit by the Workers Hut (%.1f m from its door, after %.0f s)" % [h.global_position.distance_to(hut.door_position()) if hut != null else -1.0, waited])
	await t._sim(1.0)
	t.check(h.model.is_sitting() and mark.visible and mark.text == "!" and bubble.visible and icon.texture == UiKit.item_icon(&"scraps"),
		"sitting down, awake, under a picture of scraps and a red \"!\"")
	var now_row: Dictionary = (h._info()["rows"] as Array)[0]
	t.check(str(now_row.get("value", "")) == "No scraps to compost the dug ground", "and its card says why")
	# Scraps in its hands: it gets up and goes on.
	for k in 4:
		h.stack.push(&"scraps", h.global_position)
	waited = 0.0
	while waited < 20.0 and h.is_resting():
		await t._sim(0.5)
		waited += 0.5
	await t._sim(1.0)
	t.check(not h.is_resting() and h.waiting() == Helper.Wait.NONE and not bubble.visible and not h.model.is_sitting(), "given scraps, it is up and at work again (%s)" % h.status_text())
	Engine.time_scale = 1.0


## Harvests a block until nothing grows on it any more.
func _wear_out(f: Field) -> void:
	for round in 12:
		for i in f.cell_count():
			if f.cell_state(i) == Field.GROWING:
				f.ripen_now(i)
		await t._sim(0.2)             # (a crop ripens on the block's next tick)
		while f.has_ripe():
			f.take_ripe()


func _labourers() -> void:
	print("-- play-test 25: a labourer cuts wood, breaks stone and serves the building site")
	await t._fresh(8.0)
	var G := GameState
	for u in G.unlock_order:
		G.unlock(u.id)
	for r in G.restoration_order:
		G.complete_restoration(r.id)
	await t._sim(1.5)
	t._teleport(Vector3(-30, 0, 14))
	var a := t._node("World/Helpers/Labourer1") as Helper
	var b := t._node("World/Helpers/Labourer2") as Helper
	t.check(a != null and b != null and a.job == Helper.Job.LABOURER and a.role_name() == "Labourer" and a.is_visible_in_tree() and b.is_visible_in_tree(), "both labourers are on the farm")
	if a == null or b == null:
		return
	var logs0 := int(G.produced_total.get("log", 0))
	var stone0 := int(G.produced_total.get("stone", 0))
	var seen: Dictionary = {}
	var left := 90.0
	while left > 0.0:
		await t._sim(0.5)
		left -= 0.5
		seen[a.status_text()] = true
		seen[b.status_text()] = true
	var logs := int(G.produced_total.get("log", 0)) - logs0
	var stone := int(G.produced_total.get("stone", 0)) - stone0
	t.check(logs > 0 and stone > 0 and a.loops_done + b.loops_done > 0, "between them they cut %d logs and broke %d stones, in %d trips" % [logs, stone, a.loops_done + b.loops_done])
	t.check(_said(seen, "Cutting wood") and _said(seen, "Breaking stone") and _said(seen, "Carrying "), "and say so: %s" % ", ".join(seen.keys().slice(0, 8)))
	var woodlot := t._node("World/Gather/Woodlot") as GatherArea
	t.check(woodlot != null and woodlot.has_worker() and a.serves(woodlot), "the Woodlot's card names the labourer as its worker")
	Engine.time_scale = 1.0
