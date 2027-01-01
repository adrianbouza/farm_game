extends RefCounted
## Play-test 22: a Galician cruceiro where the Old Windmill stood; workers
## carry less than the farmer and walk slower; the guide leads through a
## workshop's product step by step ("Make plank here" was a dead end); the
## folded goal is a "?" badge; the guide points at a bin's drop pad; berry
## bushes pay coins (they put carrots in the backpack); no two pads on the
## ground lie across each other; the Seed Hut has no parasol, no upgrade
## pad at its door and no lean-to over its first stage; seed comes in sacks;
## the two bins on the grass by the Farmhouse are gone, the Stone Mill's
## too, and the Sheep Meadow's stands in a row against its wall; the Train
## Station's ruin is walked into (an invisible box stood round it); no fence
## round the crop fields; the Seed Hut is called the Store.
## Called by tests/v5_tests.gd (also with --v5); `--p22` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _cruceiro()
	await _workers()
	await _planks()
	await _goal_badge()
	await _bin_pad()
	await _bushes()
	await _pads()
	await _seed_hut()
	await _seed_sacks()
	await _house_bins()
	await _station_ruin()
	await _open_fields()
	await _store()
	_no_mat()
	await _bins_row()
	await _hire_pads()
	await _pad_icons()
	await _mill_pad()
	await _well()
	await _works_paths()
	await _held_shelf()
	await _stone_guide()
	await _house_scaffold()
	await _works_yard()
	await _reroof()
	await _no_bunting()
	await _hire_icons()
	await _uralita()
	await _oven_wall()
	await _block_barn()
	await _sliding_doors()
	await _loom_wall()
	await _no_gold_flags()
	await _wire_fences()
	await _tiles()


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


func _cruceiro() -> void:
	print("\n[play-test 22] a cruceiro where the Old Windmill stood")
	await t._fresh(1.0)
	var G := GameState
	var r := G.restorations.get(&"windmill") as RestorationData
	t.check(r != null and r.display_name == "Cruceiro" and r.model == "cruceiro", "the project is the Cruceiro (%s, model %s)" % [r.display_name, r.model])
	var parts: Array = Models.parts("cruceiro")
	var box := MeshKit.build(parts, "model_cruceiro").get_aabb() if not parts.is_empty() else AABB()
	t.check(parts.size() > 20 and box.size.y > 5.0 and box.size.x < 3.6 and box.size.z < 3.6,
		"its model is a tall, slim cross on steps (%d parts, %.1f m high, %.1f m wide)" % [parts.size(), box.size.y, box.size.x])
	t.check(Models.parts("windmill").is_empty(), "the windmill's model is gone")
	var wood := 0
	for p: Dictionary in parts:
		if [Models.WOOD, Models.WOOD_D, Models.WOOD_L, ModelsV2.ROOF_RED].has(p["c"]):
			wood += 1
	t.check(wood == 0, "it is all granite: no wood, no roof")
	var mats := {}
	for st: Dictionary in r.stages:
		for id in (st.get("materials", {}) as Dictionary):
			mats[String(id)] = true
	t.check(mats.has("stone") and not mats.has("cloth") and not mats.has("corn"), "it is built of stone, not of sailcloth and corn (%s)" % ", ".join(mats.keys()))
	var site := t._node("World/Sites/SiteWindmill") as RestorationSite
	var ruin: Array = site.call("_ruin_parts")
	var top := 0.0
	for p: Dictionary in ruin:
		top = maxf(top, (p["p"] as Vector3).y)
	t.check(RestorationSite.STONE_RUINS.get("windmill") == "cross" and ruin.size() > 50 and top < 2.2, "its ruin is fallen steps and a stump, not a tower (%d parts, %.1f m high)" % [ruin.size(), top])
	var before := G.get_stat("max_customers")
	var mill := G.get_stat("mill_speed_mult")
	G.complete_restoration(&"windmill")
	await t._sim(0.3)
	t.check(is_equal_approx(G.get_stat("max_customers"), before + 2.0) and is_equal_approx(G.get_stat("mill_speed_mult"), mill),
		"raised again it brings 2 more customers at a time, and leaves the mill as it is (%d to %d)" % [int(before), int(G.get_stat("max_customers"))])
	var goal: GoalData = null
	for g: GoalData in G.goals:
		if g.kind == &"restore" and g.target == &"windmill":
			goal = g
	t.check(goal != null and goal.text.contains("Cruceiro"), "the journal asks for it by name (%s)" % (goal.text if goal != null else "-"))


func _workers() -> void:
	print("\n[play-test 22] workers carry less than the farmer and walk slower")
	await t._fresh(1.0)
	var G := GameState
	t._no_goal_pay()
	G.unlock(&"helper_hut")
	G.unlock(&"field_hand_1")
	await t._sim(0.5)
	var h := t._node("World/Helpers/FieldHand1") as Helper
	t.check(h != null, "a harvester is hired")
	if h == null:
		return
	var farmer_carry := int(G.get_stat("player_capacity"))
	var farmer_speed: float = G.get_stat("player_speed")
	var worst := [0, 0.0]
	for lv in range(1, Config.HELPER_LEVEL_MAX + 1):
		G.helper_levels["FieldHand1"] = lv
		worst[0] = maxi(worst[0], h._carry_capacity())
		worst[1] = maxf(worst[1], h.walk_speed())
	t.check(worst[0] < farmer_carry and worst[0] <= Helper.carry_limit(), "at every level it carries less than the farmer (at most %d, the farmer %d)" % [worst[0], farmer_carry])
	t.check(worst[1] < farmer_speed * 0.9 and worst[1] <= Helper.speed_limit() + 0.001, "and walks slower (at most %.2f m/s, the farmer %.2f)" % [worst[1], farmer_speed])
	# Team Spirit at its top level changes nothing about that.
	G.upgrades[&"team_spirit"] = (G.upgrade_defs[&"team_spirit"] as UpgradeData).max_level
	G.set("_stat_cache", {})
	t.check(h.walk_speed() < farmer_speed * 0.9, "Team Spirit does not make it faster than the farmer (%.2f m/s)" % h.walk_speed())
	await t._sim(0.4)
	t.check(h.speed <= Helper.speed_limit() + 0.001, "on its way to work too (%.2f m/s)" % h.speed)
	# A fitter farmer raises what a worker may do.
	var cap0 := Helper.carry_limit()
	var pace0 := Helper.speed_limit()
	G.upgrades[&"bigger_basket"] = 5
	G.upgrades[&"running_shoes"] = 4
	G.set("_stat_cache", {})
	t.check(Helper.carry_limit() > cap0 and Helper.speed_limit() > pace0 and h._carry_capacity() < int(G.get_stat("player_capacity")),
		"a bigger basket and faster shoes for the farmer raise the workers' limits (%d items, %.2f m/s)" % [Helper.carry_limit(), Helper.speed_limit()])
	G.helper_levels["FieldHand1"] = 1
	t.check(h._carry_capacity() == Config.HARVESTER_CARRY and is_equal_approx(h.walk_speed(), G.get_stat("helper_speed") * G.get_stat("helper_speed_mult") * Config.HELPER_LEVEL_MULT[0]),
		"a new hire is as before (%d items, %.2f m/s)" % [h._carry_capacity(), h.walk_speed()])


func _planks() -> void:
	print("\n[play-test 22] the guide leads through a workshop's product, step by step")
	await t._fresh(1.0)
	var G := GameState
	t._no_goal_pay()
	G.unlock(&"gate_woodlot")
	G.complete_restoration(&"sawmill")
	await t._sim(0.6)
	var mill := t._node("World/Buildings/Sawmill") as ProcessingBuilding
	var player: Player = t._player
	t.check(mill != null and mill.is_visible_in_tree() and GoalTracker.call("_maker_of", &"plank") == mill, "the Sawmill stands")
	if mill == null:
		return
	mill.set_process(false)          # (the saw waits: each state is looked at as it is)
	var from := player.global_position
	var tray := mill.trays[&"log"] as PileContainer
	var out := mill.outputs[&"plank"] as PileContainer
	# Nothing on the tray, nothing carried: fetch logs.
	player.stack.clear()
	var step: Dictionary = GoalTracker.call("_step_make", mill, &"plank", from, 20, false)
	t.check(String(step["key"]).contains("chop logs") and step["pos"] != null, "no logs anywhere: the guide sends the farmer to a tree (%s)" % step["key"])
	# Logs carried: onto the tray.
	for i in 4:
		player.stack.push(&"log")
	step = GoalTracker.call("_step_make", mill, &"plank", from, 20, false)
	t.check(step["key"] == "Put the %s on the tray here" and step["icon"] == &"log" and (step["pos"] as Vector3).distance_to(tray.global_position) < 0.1,
		"carrying logs: put them on the Sawmill's tray (%s)" % step["key"])
	# Enough on the tray for what is asked: wait.
	player.stack.clear()
	for i in 3:
		tray.push(&"log")
	step = GoalTracker.call("_step_make", mill, &"plank", from, 6, false)
	t.check(step["key"] == "Wait here while the %s is made", "enough logs on the tray: wait for the planks (%s)" % step["key"])
	step = GoalTracker.call("_step_make", mill, &"plank", from, 20, false)
	t.check(String(step["key"]).contains("chop logs"), "not enough for 20 planks: more logs (%s)" % step["key"])
	# The pile full: nothing more is made until some planks are taken.
	while out.total() + 2 <= out.get_capacity():
		out.push(&"plank")
	step = GoalTracker.call("_step_make", mill, &"plank", from, 20, false)
	t.check(out.get_capacity() < 20 and step["key"] == "The pile is full: pick up the %s" and (step["pos"] as Vector3).distance_to(out.global_position) < 0.1,
		"the pile holds %d planks, fewer than the 20 asked for: full, the guide says to pick them up (%s)" % [out.get_capacity(), step["key"]])
	# For a building's materials: what lies made is picked up.
	step = GoalTracker.call("_step_gather", {"plank": 8}, from)
	t.check(step["key"] == "Pick up the %s here" and step["arg"] == "Plank", "planks a building needs, lying made: pick them up (%s)" % step["key"])
	# The goal itself, from start to end.
	mill.set_process(true)
	out.clear()
	tray.clear()
	G.produced_total.erase("plank")
	var goal: GoalData = null
	for g: GoalData in G.goals:
		if g.kind == &"produce" and g.target == &"plank":
			goal = g
	t.check(goal != null and goal.count == 20, "the journal's goal: saw 20 planks")
	if goal == null:
		return
	Engine.time_scale = 8.0
	var guard := 0
	var keys := {}
	while not GoalTracker.is_met(goal) and guard < 400:
		guard += 1
		var s: Dictionary = GoalTracker.call("_step_make", mill, &"plank", player.global_position, goal.count - int(GoalTracker.progress(goal)[0]), false)
		keys[String(s["key"])] = true
		# The farmer does what the guide says.
		match String(s["key"]):
			"Put the %s on the tray here":
				while player.stack.count(&"log") > 0 and tray.has_space_for(&"log"):
					player.stack.pop_id(&"log")
					tray.push(&"log")
			"The pile is full: pick up the %s":
				out.clear()
			"Wait here while the %s is made":
				pass
			_:
				for i in 5:
					if player.stack.has_space_for(&"log"):
						player.stack.push(&"log")
		await t._sim(0.5)
	Engine.time_scale = 1.0
	t.check(GoalTracker.is_met(goal) and keys.has("The pile is full: pick up the %s") and keys.has("Wait here while the %s is made"),
		"following the guide, the 20 planks get sawn (through: %s)" % ", ".join(keys.keys()))
	for key: String in ["Pick up the %s here", "The pile is full: pick up the %s", "Wait here while the %s is made", "Put the %s on the tray here"]:
		var en: String = key % "Plank"
		Loc.set_language("es", false)
		var es := TranslationServer.translate(en)
		Loc.set_language("en", false)
		t.check(String(es) != en and String(es) != "", "\"%s\" is translated (%s)" % [en, es])


func _goal_badge() -> void:
	print("\n[play-test 22] the folded goal is a question mark")
	await t._fresh(1.0)
	var hud := _hud()
	var badge := hud.get("_note_badge") as WoodBadge
	var journal := hud.get("_journal_btn") as WoodBadge
	t.check(badge != null and badge.kind == "help" and journal != null and journal.kind == "notebook",
		"the goal's badge is a \"?\", the Farm Journal keeps its notebook (%s, %s)" % [badge.kind if badge != null else "-", journal.kind if journal != null else "-"])
	hud.call("_set_note_open", false)
	await t._sim(0.3)
	t.check(badge.visible and not bool(hud.call("journal_open")), "folded, the goal shows as that badge")
	badge.pressed.emit()
	await t._sim(0.3)
	t.check(bool(hud.call("journal_open")), "a tap on it unfolds the goal again")


func _bin_pad() -> void:
	print("\n[play-test 22] the guide points at the bin's drop pad")
	await t._fresh(1.0)
	var player: Player = t._player
	var side := 0
	var bad := 0
	for bin: DisposalBin in t.get_tree().get_nodes_in_group("bins"):
		var area := bin.get("_area") as Area3D
		if bin.pad_position().distance_to(bin.to_global(DisposalBin.SIDE_PAD)) < 0.05:
			side += 1
		if area == null or bin.pad_position().distance_to(area.global_position) > 0.05:
			bad += 1
	t.check(bad == 0 and side >= 1, "every bin knows where its drop pad is (%d with the pad at their side)" % side)
	# The farmland's bin, beside its row of blocks: the pad is at its side.
	var near := t._node("World/Bins/BinFarmEast") as DisposalBin
	t._teleport(near.global_position + Vector3(0, 0, 3.0))
	await t._sim(0.2)
	for bin: DisposalBin in t.get_tree().get_nodes_in_group("bins"):
		if bin.is_visible_in_tree() and bin.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position):
			near = bin
	player.stack.clear()
	player.stack.push(&"cut_grass")
	var step: Dictionary = GoalTracker.call("_step_scraps", player.global_position)
	var front := near.to_global(Vector3(0, 0, 1.45))
	t.check((step["pos"] as Vector3).distance_to(near.pad_position()) < 0.05 and (step["pos"] as Vector3).distance_to(front) > 1.0,
		"carrying cut grass, the guide points at the pad at the bin's side (it pointed %.1f m off, in front of it)" % front.distance_to(near.pad_position()))
	var goal: GoalData = null
	for g: GoalData in GameState.goals:
		if g.kind == &"produce" and g.target == &"scraps":
			goal = g
	var where: Variant = GoalTracker.target_position(goal) if goal != null else null
	t.check(where is Vector3 and (where as Vector3).distance_to(near.pad_position()) < 0.05, "and the goal's arrow leads to that pad too")
	# Standing there, the grass goes in.
	t._teleport(near.pad_position())
	await t._sim(1.6)
	t.check(player.stack.count(&"cut_grass") == 0, "standing where the guide points, the grass goes into the bin")


func _bushes() -> void:
	print("\n[play-test 22] a berry bush pays coins: nothing lands in the backpack")
	await t._fresh(1.0)
	t._no_goal_pay()
	var G := GameState
	var player: Player = t._player
	var travel := t.get_tree().get_first_node_in_group("travel") as Travel
	if travel == null:
		travel = t._main.find_child("Travel", true, false) as Travel
	t.check(travel != null and not travel.has_method("bush_item"), "a bush gives no crop any more")
	if travel == null:
		return
	# (the older tests run without the roadside extras)
	var extras := Config.calm_extras
	Config.calm_extras = true
	player.stack.clear()
	player.stack.push(&"log")
	var money := G.money          # (read first: the farmer may be standing right there)
	var bush: Dictionary = travel.add_bush(Vector3(0, 0, 7.6))
	travel.set("_open_cache", {})
	# (a bush is there once the ground's walking map is ready, a moment after the farm loads)
	var waited := 0.0
	while not travel.is_open_cached(bush["node"] as Node3D) and waited < 6.0:
		await t._sim(0.2)
		waited += 0.2
		travel.set("_open_cache", {})          # (an answer given too early is not kept)
	t._teleport(Vector3(0, 0, 7.0))
	await t._sim(0.4)
	t.check(not bool(bush["ready"]) and G.money == money + travel.bush_value() and travel.bush_value() == Travel.BUSH_ITEMS * G.price_of(&"carrot"),
		"walking past a bush pays what three carrots sell for (+$%d)" % (G.money - money))
	t.check(player.stack.count(&"carrot") == 0 and player.stack.total() == 1, "and the backpack holds what it held (%s)" % str(player.stack.get_counts()))
	# Every bush on the farm, one after another.
	var carrots := 0
	for b: Dictionary in travel.bushes():
		b["ready"] = true
		(b["node"] as Node3D).visible = true
		t._teleport((b["node"] as Node3D).global_position + Vector3(0.4, 0, 0.4))
		await t._sim(0.3)
		carrots += player.stack.count(&"carrot")
	t.check(carrots == 0, "no bush on the farm puts carrots in the backpack (%d bushes)" % travel.bushes().size())
	Config.calm_extras = extras


func _pads() -> void:
	print("\n[play-test 22] no two pads on the ground lie across each other")
	await t._fresh(1.0)
	var checks: Object = (load("res://tests/world_checks.gd") as GDScript).new()
	checks.set("_main", t._main)
	var tiles: Array = checks.call("pad_tiles")
	var bad: Array = []
	for i in tiles.size():
		for j in range(i + 1, tiles.size()):
			var a: Array = tiles[i]
			var b: Array = tiles[j]
			var cut: Rect2 = (a[1] as Rect2).intersection(b[1] as Rect2)
			if cut.size.x >= 0.06 and cut.size.y >= 0.06 and bool(checks.call("_tiles_meet", a, b)):
				bad.append("%s / %s" % [a[0], b[0]])
	t.check(tiles.size() > 150 and bad.is_empty(), "%d pad tiles, none across another that is on the ground with it (%s)" % [tiles.size(), ", ".join(bad.slice(0, 3))])
	# The till's zone and the tables beside it (the pair in the report).
	var serve: Rect2
	var tables: Array = []
	for e: Array in tiles:
		if String(e[0]).ends_with("Checkout/ServeZone"):
			serve = e[1]
		elif String(e[0]).contains("FarmStand/Shelf"):
			tables.append(e)
	var across := 0
	for e: Array in tables:
		var cut: Rect2 = serve.intersection(e[1] as Rect2)
		if cut.size.x > 0.02 and cut.size.y > 0.02:
			across += 1
	t.check(serve.size.x > 3.0 and tables.size() >= 6 and across == 0, "the till's zone touches no table's drop pad (%d tables; it lay across the carrots' and the flour's)" % tables.size())
	t.check(Checkout.ZONE.y < 1.25 and absf(Checkout.ZONE_Z + Checkout.ZONE.y * 0.5 + 0.8) < 0.01, "it ends at the counter's back (%.1f m deep)" % Checkout.ZONE.y)
	# The farmer still serves from behind the counter.
	var checkout := t._node("World/FarmStand/Checkout") as Checkout
	t._teleport(checkout.to_global(Vector3(0, 0, -1.0)))
	await t._sim(0.3)
	t.check(checkout.is_attended(), "standing behind the counter still serves")
	# Seed mats: five in the hut, side by side.
	var mats: Array = []
	for e: Array in tiles:
		if String(e[0]).contains("SeedHut/Stall"):
			mats.append(e[1])
	var gaps := 0
	for i in mats.size():
		for j in range(i + 1, mats.size()):
			var cut: Rect2 = (mats[i] as Rect2).intersection(mats[j] as Rect2)
			if cut.size.x > 0.06 and cut.size.y > 0.06:
				gaps += 1
	t.check(mats.size() == 5 and gaps == 0 and (mats[0] as Rect2).size.x < 1.7, "the Seed Hut's five mats lie side by side (%.2f m tiles)" % (mats[0] as Rect2).size.x)


func _seed_hut() -> void:
	print("\n[play-test 22] the Seed Hut: no parasol, no upgrade pad at the door")
	await t._fresh(1.0)
	var hut := t._node("World/Buildings/SeedHut") as InteriorBuilding
	# Before it is built: the counter on its deck, the sacks and the old walls.
	var top := 0.0
	var canopy := 0
	for p: Dictionary in hut.call("_before_parts"):
		top = maxf(top, (p["p"] as Vector3).y)
		if p["c"] == Color("5f9a5b") or p["c"] == Color("f2ede1"):
			canopy += 1
	t.check(canopy == 0 and top < 2.0, "the open-air seed counter has no parasol beside it (nothing above %.1f m)" % top)
	# Built: neither pad within a step of the doorway.
	GameState.unlock(&"seeds_corn")
	GameState.unlock(&"seed_hut")
	await t._sim(0.6)
	var d0 := hut.door_x - hut.door_width * 0.5
	var d1 := hut.door_x + hut.door_width * 0.5
	var texts: Array = []
	var clear := true
	for pad_name: String in ["UpgradePad_SeedHut", "UpgradePad_SeedHutBuild"]:
		var pad := t._node("World/Pads/" + pad_name) as Node3D
		var at := hut.to_local(pad.global_position)
		var gap := maxf(at.x - PadTile.SIDE * 0.5 - d1, d0 - (at.x + PadTile.SIDE * 0.5))
		clear = clear and pad.is_visible_in_tree() and gap > 0.6
		texts.append("%.1f m" % gap)
	t.check(clear, "the upgrades' pad inside and the rebuilding pad outside are both to one side of the door (%s clear of it)" % ", ".join(texts))
	# Its first stage, the ruin put to use, is open to the sky: no small roof
	# of thatch over the counters (the Workers Hut keeps the one over its beds).
	var roof := hut.get_node_or_null("Shell/Roof") as MeshInstance3D
	t.check(bool(hut.call("_ruin")) and (hut.call("_roof_parts") as Array).is_empty() and roof != null and roof.mesh == null,
		"the Seed Hut's first stage has no roof at all")
	GameState.unlock(&"helper_hut")
	await t._sim(0.4)
	var workers := t._node("World/Buildings/HelperHut") as InteriorBuilding
	t.check(workers != null and bool(workers.call("_ruin")) and (workers.call("_roof_parts") as Array).size() > 6, "the Workers Hut's keeps its lean-to over the beds")
	GameState.upgrades["seed_hut_build"] = 1
	EventBus.upgrade_bought.emit(&"seed_hut_build", 1)
	EventBus.pads_changed.emit()
	await t._sim(0.6)
	roof = hut.get_node_or_null("Shell/Roof") as MeshInstance3D
	t.check(hut.look_tier() == BuildingLook.PATCHED and roof != null and roof.mesh != null and roof.mesh.get_aabb().size.x > hut.size.x,
		"mended, it gets its whole roof of thatch (%.1f m wide)" % (roof.mesh.get_aabb().size.x if roof != null and roof.mesh != null else 0.0))
	# The way in is open: the farmer walks from the grass outside to the carrots' counter.
	var outside := hut.to_global(Vector3(hut.door_x, 0, hut.size.y * 0.5 + 1.6))
	var inside := hut.to_global(Vector3(hut.door_x, 0, hut.size.y * 0.5 - 1.2))
	var map := (t._main as Node3D).get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, outside, inside, true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	var end := (path[path.size() - 1] - inside) if path.size() > 0 else Vector3(9, 0, 9)
	end.y = 0.0          # (the walking map lies a little above the ground)
	t.check(path.size() >= 2 and end.length() < 0.4 and length < 4.0, "the door is where the farmer walks in (%.1f m from outside to inside)" % length)


func _seed_sacks() -> void:
	print("\n[play-test 22] seed comes in sacks")
	await t._fresh(1.0)
	var burlap := [ModelsV2.BURLAP, ModelsV2.BURLAP_L, ModelsV2.BURLAP_D]
	var bad: Array = []
	for crop: StringName in GameState.crops:
		var parts: Array = Models.parts("item_seed_" + String(crop))
		var box := MeshKit.build(parts, "model_item_seed_" + String(crop)).get_aabb()
		var cloth := 0
		var colour := false
		for p: Dictionary in parts:
			if burlap.has(p["c"]):
				cloth += 1
			colour = colour or (p["c"] as Color).is_equal_approx(ModelsV2.SEED_COLOURS[String(crop)])
		var item := GameState.items[Field.seed_of(crop)] as ItemData
		# A sack stands taller than it is wide (the packet lay flat, 6 cm high).
		if cloth < 4 or not colour or box.size.y < 0.4 or box.size.y < box.size.x or item.stack_height < 0.3:
			bad.append(String(crop))
	t.check(bad.is_empty() and GameState.crops.size() == 5, "every crop's seed is a tied burlap sack with the crop's colour on its label (%s)" % ", ".join(bad))
	var stall := t._node("World/Buildings/SeedHut/StallCarrot") as SeedStall
	if stall == null:
		for n in t.get_tree().get_nodes_in_group("seed_stalls"):
			if (n as SeedStall).crop_id == &"carrot":
				stall = n
	var counter: Array = stall.call("_counter_parts")
	var sacks := 0
	var heaps := 0
	var top := 0.0
	for p: Dictionary in counter:
		if p["c"] == ModelsV2.BURLAP_L:
			sacks += 1          # (a rolled top each)
		if p["t"] == MeshKit.SPHERE and not burlap.has(p["c"]):
			heaps += 1
		top = maxf(top, (p["p"] as Vector3).y)
	t.check(sacks == 3 and heaps >= 3 and top < 1.3, "a seed counter is three open sacks of seed on a low bench (%d sacks, %.1f m high)" % [sacks, top])
	# The icon is the sack too (painted from the model by devtools/render_icons).
	var icon := (GameState.items[&"seed_carrot"] as ItemData).icon.get_image()
	if icon.is_compressed():
		icon.decompress()
	var cols := {}
	for y in range(0, icon.get_height(), 2):
		for x in range(0, icon.get_width(), 2):
			var px := icon.get_pixel(x, y)
			if px.a > 0.9 and px.r > 0.6 and px.g > 0.5 and px.b > 0.35 and px.b < 0.68 and px.r - px.b > 0.12 and px.r - px.g < 0.2:
				cols[Vector2i(x, y)] = true
	t.check(cols.size() > 600, "the seeds' icon is painted as a sack (%d pixels of burlap)" % cols.size())
	# Buying still gives one, and it still sows a block.
	var player: Player = t._player
	player.stack.clear()
	GameState.money = 100
	t.check(stall.buy_into(player.stack) and player.stack.count(&"seed_carrot") == 1, "standing on the mat still buys one sack")


func _house_bins() -> void:
	print("\n[play-test 22] no bins on the grass by the Farmhouse")
	await t._fresh(1.0)
	# Where the two stood: the garden corner and the Bakehouse's east wall.
	var near := 0
	var shown := 0
	var closest := INF
	for bin: DisposalBin in t.get_tree().get_nodes_in_group("bins"):
		for spot: Vector3 in [Vector3(-31.0, 0, 18.9), Vector3(-20.3, 0, 9.3)]:
			var d := bin.global_position.distance_to(spot)
			closest = minf(closest, d)
			if d < 8.0:
				near += 1
		if bin.is_visible_in_tree():
			shown += 1
	t.check(t.get_node_or_null("/root/Main/World/Bins/BinKitchen") == null and t._main.find_child("BinKitchen", true, false) == null and t._main.find_child("BinYard", true, false) == null,
		"the Farmhouse's bin and the yard's are gone")
	t.check(near == 0 and t.get_tree().get_nodes_in_group("bins").size() == 10, "no bin where they stood (the nearest is %.0f m off)" % closest)
	t.check(shown == 1, "a new farm has one bin: the farmland's (%d)" % shown)
	# The Stone Mill's is gone too; the Sheep Meadow's stands against its west
	# wall, its pad, the bin and its scraps in one row along it.
	t.check(t._main.find_child("BinMill", true, false) == null, "the Stone Mill's bin is gone: nine on the map")
	var sheep := t._node("World/Bins/BinSheepMeadow") as DisposalBin
	var wall_x := 47.5
	var pad := sheep.to_global(DisposalBin.SIDE_PAD)
	var pile := sheep.to_global(DisposalBin.SIDE_SCRAPS)
	t.check(sheep.global_position.x - wall_x < 1.3 and absf(pad.x - sheep.global_position.x) < 0.05 and absf(pile.x - sheep.global_position.x) < 0.05
			and (pad.z - sheep.global_position.z) * (pile.z - sheep.global_position.z) < 0.0,
		"the Sheep Meadow's bin stands %.1f m from its west wall, pad and scraps either side of it along the wall" % (sheep.global_position.x - wall_x))
	# The five still sheep that stood about the meadow (they read as bushes
	# shaped like sheep) are gone; its trees, bush and flowers stay.
	var still := 0
	var green := 0
	for n: Node3D in t._node("World/Decor").get_children():
		if n.global_position.x < 47.5 or n.global_position.x > 66.5:
			continue
		if String(n.get("model_id")) == "sheep_far":
			still += 1
		elif ["tree", "bush", "flowers"].has(String(n.get("model_id"))):
			green += 1
	t.check(still == 0 and green >= 4, "no still sheep stand about the Sheep Meadow (its %d trees, bushes and flowers stay)" % green)
	# The guide still finds a bin for what is carried.
	var player: Player = t._player
	player.stack.clear()
	player.stack.push(&"cut_grass")
	var step: Dictionary = GoalTracker.call("_step_scraps", player.global_position)
	var east := t._node("World/Bins/BinFarmEast") as DisposalBin
	t.check(step.get("pos") is Vector3 and (step["pos"] as Vector3).distance_to(east.pad_position()) < 0.05, "the guide sends cut grass to the farmland's bin")


func _station_ruin() -> void:
	print("\n[play-test 22] the Train Station's ruin is walked into: no invisible wall")
	await t._fresh(1.0)
	t._no_goal_pay()
	for u in GameState.unlock_order:
		GameState.unlock(u.id)
	await t._sim(1.0)
	var site := t._node("World/Sites/SiteTrainStation") as RestorationSite
	var body := site.get("_body") as StaticBody3D
	var player: Player = t._player
	# What blocks: the standing walls, not one box as big as the station and its platform.
	var pad := Rect2(site.pad_offset.x - PadTile.SIDE * 0.5, site.pad_offset.z - PadTile.SIDE * 0.5, PadTile.SIDE, PadTile.SIDE)
	var on_pad := 0.0
	var widest := 0.0
	var shapes := 0
	for c in body.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.is_queued_for_deletion():
			continue
		shapes += 1
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		var r := Rect2(cs.position.x - sz.x * 0.5, cs.position.z - sz.z * 0.5, sz.x, sz.z)
		widest = maxf(widest, minf(sz.x, sz.z))
		var cut := r.intersection(pad)
		on_pad = maxf(on_pad, minf(cut.size.x, cut.size.y))
	t.check(site.is_visible_in_tree() and shapes >= 4 and widest < 0.5 and on_pad < 0.2,
		"its ruin stops the farmer with %d stretches of wall, none thicker than %.1f m, none on its pad" % [shapes, widest])
	# The farmer stands on the middle of the pad (the box reached 0.7 m from its far edge).
	var mid := site.to_global(site.pad_offset)
	t._teleport(mid)
	await t._sim(0.5)
	t.check(player.global_position.distance_to(mid) < 0.15, "the farmer stands in the middle of its pad (%.2f m off)" % player.global_position.distance_to(mid))
	# Beside the east wall, where the box ended in thin air.
	var beside := site.to_global(Vector3(4.4, 0, -1.6))
	t._teleport(beside)
	await t._sim(0.5)
	t.check(player.global_position.distance_to(beside) < 0.15, "and a step outside its east wall")
	# In through the doorway, onto the ruin's floor.
	var door := site.to_global(Vector3(0, 0, 2.6))
	t._teleport(door)
	await t._sim(0.3)
	player.auto_move = site.to_global(Vector3(0, 0, -1.6))
	await t._sim(3.0)
	player.auto_move = null
	var inside := site.to_local(player.global_position)
	t.check(inside.z < -0.8 and absf(inside.x) < 1.0, "the farmer walks in through its doorway (%.1f m inside)" % (1.1 - inside.z))
	# Its walls do stop the farmer.
	player.auto_move = site.to_global(Vector3(-6.0, 0, -1.6))
	await t._sim(3.0)
	player.auto_move = null
	t.check(site.to_local(player.global_position).x > -3.4, "and is stopped by its west wall from inside (x %.1f)" % site.to_local(player.global_position).x)
	# Being built: the walls of the finished hall, as when it is done.
	t._teleport(mid)
	(GameState.restoration_state(&"train_station")["mats"] as Dictionary)["plank"] = 40
	EventBus.restoration_changed.emit(&"train_station")
	site.call("_reveal", false)
	await t._sim(0.4)
	t.check(site.get("_body_mode") == "walls" and body.get_child_count() == ModelsV2.colliders("station").size() and player.global_position.distance_to(mid) < 0.15,
		"with the first planks laid, it blocks like the finished station: its walls (%d pieces), the pad still free" % body.get_child_count())
	# The Sawmill's ruin too; a tower's and the cross keep their one box.
	var saw := t._node("World/Sites/SiteSawmill") as RestorationSite
	var cross := t._node("World/Sites/SiteWindmill") as RestorationSite
	t.check(saw.get("_body_mode") == "ruin" and (saw.get("_body") as Node).get_child_count() >= 3 and cross.get("_body_mode") == "box" and (cross.get("_body") as Node).get_child_count() == 1,
		"the Sawmill's ruin is walked into as well; the Cruceiro's steps are one block")


func _open_fields() -> void:
	print("\n[play-test 22] no fence round the crop fields")
	await t._fresh(1.0)
	var space := (t._main as Node3D).get_world_3d().direct_space_state
	# The farmland's four sides (x -12.3 to 18.3, z -4.1 to 4.4), crossed every metre.
	var hits := 0
	var rays := 0
	for i in 30:
		var x := -11.8 + i
		for z: float in [-4.1, 4.4]:
			rays += 1
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 0.6, z - 0.8), Vector3(x, 0.6, z + 0.8), 1)
			if not space.intersect_ray(q).is_empty():
				hits += 1
	for i in 8:
		var z2 := -3.6 + i
		for x2: float in [-12.3, 18.3]:
			rays += 1
			var q2 := PhysicsRayQueryParameters3D.create(Vector3(x2 - 0.8, 0.6, z2), Vector3(x2 + 0.8, 0.6, z2), 1)
			if not space.intersect_ray(q2).is_empty():
				hits += 1
	t.check(hits == 0 and rays == 76, "nothing stands on the farmland's edge (%d of %d crossings blocked)" % [hits, rays])
	var rails := 0
	for n in t._node("World/Fences").get_children():
		var at := (n as Node3D).global_position
		if at.x > -13.0 and at.x < 19.0 and at.z > -4.8 and at.z < 5.1:
			rails += 1
	t.check(rails == 0 and t._node("World/Fences").get_child_count() >= 10, "no fence posts or rails there (%d; the other fences stand: %d pieces)" % [rails, t._node("World/Fences").get_child_count()])
	# The farmer walks off a block straight to the tall grass behind it.
	var player: Player = t._player
	t._teleport(Vector3(2.0, 0, -3.0))
	await t._sim(0.3)
	player.auto_move = Vector3(2.0, 0, -6.5)
	await t._sim(3.0)
	player.auto_move = null
	t.check(player.global_position.z < -5.8, "the farmer walks north off the fields where the fence stood (z %.1f)" % player.global_position.z)


func _store() -> void:
	print("\n[play-test 22] the Seed Hut is the Warehouse, and has no sign on a post")
	await t._fresh(1.0)
	var hut := t._node("World/Buildings/SeedHut") as InteriorBuilding
	var u := GameState.unlocks[&"seed_hut"] as UnlockData
	var goals: Array = []
	var old := 0
	for g: GoalData in GameState.goals:
		if g.text.contains("Seed Hut") or g.text.contains("the Store"):
			old += 1
		if g.text.contains("the Warehouse"):
			goals.append(g.text)
	t.check(hut.title == "Warehouse" and u.display_name == "Warehouse" and (GameState.upgrade_defs[&"seed_hut_build"] as UpgradeData).display_name == "Warehouse",
		"the building, its pad and its rebuilding are called Warehouse")
	t.check(old == 0 and goals.has("Build the Warehouse") and goals.has("Buy corn seeds in the Warehouse") and goals.size() >= 6, "the journal says so too (%d goals)" % goals.size())
	var texts := 0
	for d: UnlockData in GameState.unlock_order:
		if d.description.contains("the Store") or d.display_name == "Store":
			texts += 1
	for id in GameState.upgrade_defs:
		if (GameState.upgrade_defs[id] as UpgradeData).description.contains("the Store"):
			texts += 1
	t.check(texts == 0, "no pad or upgrade still says Store (%d do)" % texts)
	Loc.set_language("es", false)
	var es := [String(TranslationServer.translate("Warehouse")), String(TranslationServer.translate("Build the Warehouse")), String(TranslationServer.translate("Buy %s seeds: stand on their mat in the Warehouse"))]
	Loc.set_language("en", false)
	t.check(es[0] == "Almacén" and es[1].contains("Almacén") and es[2].contains("almacén") and es[2].contains("%s"), "in Spanish it is the Almacén (%s)" % ", ".join(es))
	t.check(String(TranslationServer.translate("Country Store")) == "Country Store", "the market's Country Store keeps its own name")
	# Its sign on a post: gone, from the plot, the ruin and the built hut.
	var signs := hut.find_children("SeedSign", "", true, false).size()
	GameState.unlock(&"seeds_corn")
	GameState.unlock(&"seed_hut")
	await t._sim(0.6)
	await t._lapse_end()
	signs += hut.find_children("SeedSign", "", true, false).size()
	var lvl: int = (GameState.upgrade_defs[&"seed_hut_build"] as UpgradeData).max_level
	GameState.upgrades["seed_hut_build"] = lvl
	EventBus.upgrade_bought.emit(&"seed_hut_build", lvl)
	await t._sim(0.6)
	await t._lapse_end()
	signs += hut.find_children("SeedSign", "", true, false).size()
	var labels := 0
	for l: Node in hut.find_children("*", "Label3D", true, false):
		if (l as Label3D).text == "Warehouse" or (l as Label3D).text == "Store":
			labels += 1
	t.check(hut.is_standing() and signs == 0 and labels == 0, "no signboard on a post stands in front of it, as a ruin or built (%d signs, %d boards with its name)" % [signs, labels])


func _no_mat() -> void:
	print("\n[play-test 22] no welcome mat in front of the Farmhouse")
	var was: bool = GameState.flags.has("cosmetic_welcome_mat")
	GameState.flags["cosmetic_welcome_mat"] = true          # (a farm that earned it before)
	var parts: Array = StageBuilding.cosmetic_parts(&"farmhouse")
	if not was:
		GameState.flags.erase("cosmetic_welcome_mat")
	var a := Achievements.by_id[&"home_sweet_home"] as AchievementData
	t.check(parts.is_empty(), "a farm that earned the mat has nothing lying at the Farmhouse's door (%d parts)" % parts.size())
	t.check(a.reward_kind == &"hearts" and a.reward_amount == 3, "Home Sweet Home gives 3 hearts instead (%s)" % a.reward_kind)


## Everything built and nobody hired: the farm as the pads and bins must fit it.
func _built_farm() -> void:
	await t._fresh(1.0)
	t._no_goal_pay()
	for u in GameState.unlock_order:
		if u.kind != &"worker":
			GameState.unlock(u.id)
	for r in GameState.restoration_order:
		GameState.complete_restoration(r.id)
	for id: String in ["bigger_hut", "seed_hut_build"]:
		var lvl: int = (GameState.upgrade_defs[StringName(id)] as UpgradeData).max_level
		GameState.upgrades[id] = lvl
		EventBus.upgrade_bought.emit(StringName(id), lvl)
	await t._sim(1.5)


## What stands in a ball of `r` metres at `at` ("" when nothing does).
func _solid_at(at: Vector3, r: float, skip: Node = null) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = r
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, r + 0.15, 0))      # (clear of the ground)
	q.collision_mask = 1
	for hit: Dictionary in (t._main as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 8):
		var col := hit["collider"] as Node
		if col != null and (skip == null or not skip.is_ancestor_of(col)):
			return String(t._main.get_path_to(col))
	return ""


func _bins_row() -> void:
	print("\n[play-test 22] every bin is one row, the bin in the middle")
	await _built_farm()
	var crooked: Array = []
	var blocked: Array = []
	var bins := 0
	for bin: DisposalBin in t.get_tree().get_nodes_in_group("bins"):
		bins += 1
		var mid := bin.global_position
		var pad := bin.pad_position()
		var pile := bin.scraps.global_position
		var a := Vector2(pad.x - mid.x, pad.z - mid.z)
		var b := Vector2(pile.x - mid.x, pile.z - mid.z)
		# One line through the bin; its pad and its scraps on opposite sides of it.
		if absf(a.cross(b)) > 0.05 or a.dot(b) >= 0.0 or a.length() < 1.2 or b.length() < 1.2:
			crooked.append(String(bin.name))
		# Its pad, and the spot beside the row the scraps are taken from, are free to stand on.
		for spot: Vector3 in [pad, bin.scraps.to_global(bin.scraps.access_offset)]:
			var what := _solid_at(spot, 0.3)
			if what != "":
				blocked.append("%s: %s" % [bin.name, what])
	t.check(bins == 10 and crooked.is_empty(), "all %d bins: pad, bin and scraps in one straight row, the bin between them%s" % [bins, "" if crooked.is_empty() else " (not " + ", ".join(crooked) + ")"])
	t.check(blocked.is_empty(), "each has its pad and the walk past its scraps clear%s" % ("" if blocked.is_empty() else ": " + ", ".join(blocked)))
	# The six that were an L or had the bin at the row's end stand along a fence or a wall.
	var edges := {"BinWorkshopsEast": Vector2(18.3, NAN), "BinWoodlot": Vector2(-42.0, NAN), "BinQuarry": Vector2(-14.0, NAN),
		"BinKiln": Vector2(NAN, -19.5), "BinBarnyardWest": Vector2(NAN, 4.4), "BinBarn": Vector2(NAN, -8.0)}
	var far: Array = []
	for name: String in edges:
		var bin2 := t._node("World/Bins/" + name) as DisposalBin
		var e: Vector2 = edges[name]
		var d := absf(bin2.global_position.x - e.x) if not is_nan(e.x) else absf(bin2.global_position.z - e.y)
		var row := bin2.global_transform.basis.x
		# (the row runs along that edge)
		if d > 1.35 or absf(row.x if not is_nan(e.x) else row.z) > 0.1:
			far.append("%s %.2f m" % [name, d])
	t.check(far.is_empty(), "the six that were crooked lie along their fence or wall%s" % ("" if far.is_empty() else ": " + ", ".join(far)))


func _hire_pads() -> void:
	print("\n[play-test 22] no worker's hiring pad lies across a building")
	await _built_farm()
	var things: Array = []      # [name, position, radius]
	for n: Node3D in t._node("World/Decor").get_children():
		things.append(["decoration " + String(n.name), n.global_position, 0.3])
	for g: Node in t._node("World/Gather").get_children():
		for c: Node in g.get_children():
			if c is Node3D and not (c is Area3D) and (c as Node3D).global_position.distance_to((g as Node3D).global_position) > 0.01:
				things.append(["%s %s" % [g.name, c.name], (c as Node3D).global_position, 0.45])
	var half := PadTile.SIDE * 0.5
	var bad: Array = []
	var pads := 0
	for pad: UnlockPad in t.get_tree().get_nodes_in_group("unlock_pads"):
		if pad.data == null or pad.data.kind != &"worker":
			continue
		pads += 1
		var at := pad.global_position
		# Walls, fences, wells, counters: nothing solid inside the tile.
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(PadTile.SIDE - 0.04, 1.0, PadTile.SIDE - 0.04)
		q.shape = box
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.6, 0))
		q.collision_mask = 1
		for hit: Dictionary in (t._main as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 8):
			var col := hit["collider"] as Node
			if col != null and not pad.is_ancestor_of(col):
				bad.append("%s lies across %s" % [pad.data.id, String(t._main.get_path_to(col)).right(44)])
		# Signs, trees, stones, tall grass, flower pots.
		for th: Array in things:
			var p: Vector3 = th[1]
			if absf(p.x - at.x) < half + float(th[2]) and absf(p.z - at.z) < half + float(th[2]):
				bad.append("%s has %s on it" % [pad.data.id, th[0]])
	for line: String in bad:
		print("    ", line)
	t.check(pads == 19 and bad.is_empty(), "%d hiring pads, with every building at its biggest: none across a wall, a well, a sign, a stone or the tall grass (%d are)" % [pads, bad.size()])
	# Where the ones that were moved lie now.
	var store := t._node("World/Buildings/SeedHut") as InteriorBuilding
	var front := store.global_position.z + store.size.y * 0.5
	var in_yard: Array = []
	for id: String in ["field_hand_4", "field_hand_2"]:
		var p2 := _pad_of(id)
		if p2 != null and absf(p2.global_position.x - store.global_position.x) < store.size.x * 0.5 + 0.3 + half and p2.global_position.z - half < front + 0.3:
			in_yard.append(id)
	t.check(in_yard.is_empty(), "none in the Store's front wall (the potato harvester's and the gardeners' were)%s" % ("" if in_yard.is_empty() else ": " + ", ".join(in_yard)))
	var well := t._node("World/Buildings/Well") as Node3D
	var baker := _pad_of("carrier_bread_shelf")
	t.check(baker != null and absf(baker.global_position.x - well.global_position.x) > half + 0.95 + 0.3, "the Bakery runner's stands clear of the Well (%.1f m from its middle)" % absf(baker.global_position.x - well.global_position.x))


func _pad_of(id: String) -> UnlockPad:
	for pad: UnlockPad in t.get_tree().get_nodes_in_group("unlock_pads"):
		if pad.data != null and String(pad.data.id) == id:
			return pad
	return null


func _pad_icons() -> void:
	print("\n[play-test 22] upgrade pads: a house and an arrow, or a farmhand; a gear for the menu")
	await _built_farm()
	await t._sim(0.8)
	var wrong: Array = []
	var houses := 0
	var hands := 0
	for n: Node in t._main.find_children("UpgradePad_*", "", true, false):
		var pad := n as UpgradePad
		if pad == null:
			continue
		var st := pad.station()
		var worker := not pad.pays() and st != null and st.hires
		# (play-test 26: the house and the arrow only where the building itself
		# grows; crossed tools on a pad that opens a panel of improvements)
		var want: Texture2D = UpgradePad.BUILDING_ICON if pad.pays() else (UpgradePad.WORKER_ICON if worker else UpgradePad.IMPROVE_ICON)
		if pad.pad_icon() != want or (pad.is_shown() and pad.tile.icon_texture() != want):
			wrong.append(String(pad.name))
		if worker:
			hands += 1
		elif pad.pays():
			houses += 1
	t.check(wrong.is_empty() and hands == 1 and houses == 3, "%d pads that upgrade a building show the house and its arrow, the Workers Hut's the farmhand, the others tools%s" % [houses, "" if wrong.is_empty() else " (not " + ", ".join(wrong) + ")"])
	t.check(UpgradePad.BUILDING_ICON != UpgradePad.WORKER_ICON and UpgradePad.IMPROVE_ICON != UpgradePad.BUILDING_ICON and UpgradePad.BUILDING_ICON.get_width() >= 128, "pictures of their own (%d px)" % UpgradePad.BUILDING_ICON.get_width())
	var hud := t.get_tree().get_first_node_in_group("hud")
	var menu := hud.get("_menu_btn") as WoodBadge
	t.check(menu != null and menu.kind == "gear", "the menu button is a gear (%s)" % (menu.kind if menu != null else "none"))


func _mill_pad() -> void:
	print("\n[play-test 22] the Stone Mill's upgrade has a pad")
	await t._fresh(1.0)
	t._no_goal_pay()
	var pad := t._node("World/Pads/UpgradePad_Mill") as UpgradePad
	await t._sim(0.8)
	# (play-test 26: it opens the mill's panel; it paid the level itself, under the house and the arrow)
	t.check(pad != null and not pad.pays() and String(pad.station().name) == "StoneMillUpgrades" and not pad.is_shown(), "it opens the mill's panel; no pad before the mill is built")
	for id: StringName in [&"block_2", &"seeds_corn", &"stone_mill"]:
		GameState.unlock(id)
	await t._sim(1.2)
	var mill := t._node("World/Buildings/StoneMill") as ProcessingBuilding
	var at := pad.global_position
	var tray := (mill.trays[&"corn"] as Node3D).global_position
	t.check(pad.is_shown() and at.distance_to(mill.global_position) < 5.5 and at.distance_to(tray) < 3.0,
		"with the mill built, its pad lies beside the corn tray (%.1f m from the mill)" % at.distance_to(mill.global_position))
	# Off the path up to the mill (x 34.2 to 36.4) and clear of everything solid.
	t.check(at.x - PadTile.SIDE * 0.5 >= 36.39 and _solid_at(at, PadTile.SIDE * 0.5) == "", "off the path and on clear grass (%s)" % _solid_at(at, PadTile.SIDE * 0.5))
	# Standing on it opens the panel, where Faster Stone Mill is bought.
	var data := GameState.upgrade_defs[&"stone_mill_speed"] as UpgradeData
	var hud := t.get_tree().get_first_node_in_group("hud")
	var panel: FitPanel = hud.call("upgrade_panel")
	t._teleport(at)
	await t._sim(2.0)
	t.check(panel.is_open() and panel.call("station") == pad.station() and pad.station().sold().has(data),
		"standing on it opens the Stone Mill's panel, which sells Faster Stone Mill")
	panel.close()
	t._teleport(t.AWAY)
	await t._sim(0.3)


func _well() -> void:
	print("\n[play-test 22] the Well draws a bucket only while someone stands on its pad")
	await t._fresh(1.0)
	t._no_goal_pay()
	GameState.complete_restoration(&"old_barn")
	await t._sim(0.6)
	var well := t._node("World/Buildings/Well") as ProcessingBuilding
	var out := well.outputs[&"water"] as PileContainer
	var player: Player = t._player
	await t._sim(8.0)
	t.check(well.on_demand and well.cycles_done == 0 and out.total() == 0 and not well.is_working(), "left alone for 8 s it draws nothing (%d buckets)" % out.total())
	var rack := 0
	for c: Node in out.get_children():
		if c is MeshInstance3D and not (c is PadBorder):
			rack += 1
	var tile: PadTile = null
	for c: Node in out.get_children():
		if c is PadTile:
			tile = c as PadTile
	t.check(rack == 0 and tile != null and tile.icon_texture() == UiKit.item_icon(&"water") and out.global_position.distance_to(well.global_position) < 2.2,
		"no rack of buckets: a pad with a bucket on it, %.1f m from the well" % out.global_position.distance_to(well.global_position))
	# The farmer steps on: the first bucket takes a cycle, then one after the other.
	var cycle := well.cycle_time(well.recipes[0])
	player.stack.clear()
	t._teleport(out.global_position)
	await t._sim(cycle * 0.5)
	var early := player.stack.count(&"water")
	var half_way := well.draw_progress()
	await t._sim(cycle * 0.5 + 0.5)
	var first := player.stack.count(&"water")
	t.check(early == 0 and half_way > 0.2 and first == 1, "on the pad: nothing after %.1f s (the bucket %d%% up), one bucket after %.1f s" % [cycle * 0.5, int(half_way * 100.0), cycle + 0.5])
	await t._sim(cycle * 2.0)
	var more := player.stack.count(&"water")
	t.check(more >= 2 and more <= 4, "staying there draws one after the other (%d in %.1f s)" % [more, cycle * 3.0 + 0.5])
	# Stepping off: the draw stops, nothing is left standing on the pad.
	t._teleport(out.global_position + Vector3(6.0, 0, 0))
	await t._sim(cycle * 3.0)
	t.check(player.stack.count(&"water") == more and out.total() == 0 and not well.is_working(), "stepping off stops it: no bucket is left behind (%d on the pad)" % out.total())
	# Workers: it is still where water is fetched, and a feeder fills the trough from it.
	t.check(GameState.find_source(&"water", player.global_position) == out, "workers still find their water there")
	for id: StringName in [&"helper_hut", &"chicken_pen"]:
		GameState.unlock(id)
	await t._sim(0.5)
	var pen := t._node("World/Pens/ChickenPen") as AnimalPen
	GameState.unlock(&"feeder_chicken")
	player.stack.clear()
	Engine.time_scale = 10.0
	await t._sim(90.0)
	Engine.time_scale = 1.0
	t.check(pen.water.total() > 0 or pen.product.total() > 0, "the Chickens' feeder draws at the Well and waters them (%d in the trough, %d drawn in all)" % [pen.water.total(), well.cycles_done])
	t.check(out.total() <= 1, "and no stock builds up at the Well (%d)" % out.total())


## After the six items both pacing bots stood still for half an hour, at the
## Farmhouse's works. Their body grows with the first walls (after play-test
## 20), and the navigation mesh was not baked again: the way across the garden
## still led straight through them, for the workers too.
func _works_paths() -> void:
	print("\n[play-test 22] the paths go round the Farmhouse's works once they stand")
	await t._fresh(1.0)
	var site := t._node("World/Sites/SiteFarmhouse") as RestorationSite
	var body := site.get("_body") as StaticBody3D
	var player := t._player as Player
	for id: StringName in site.data.prerequisites:
		GameState.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(1.5)
	player.stack.clear()
	var first: Dictionary = site.data.stages[0]["materials"]
	for key in first:
		for i in int(int(first[key]) / 2):
			if player.stack.has_space_for(StringName(key)):
				player.stack.push(StringName(key))
	t._teleport(site.to_global(site.pad_offset))
	await t._sim(4.0)
	t._teleport(Vector3(0, 0, 14))
	await t._sim(1.5)
	var shape := body.get_child(0) as CollisionShape3D
	var size: Vector3 = (shape.shape as BoxShape3D).size
	var mid := shape.global_position
	var map := player.get_world_3d().navigation_map
	var from := Vector3(mid.x - size.x * 0.5 - 1.3, 0, mid.z)
	var to := Vector3(mid.x + size.x * 0.5 + 1.3, 0, mid.z)
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	var through := 0
	for i in path.size() - 1:
		for k in 9:
			var p := path[i].lerp(path[i + 1], k / 8.0)
			if absf(p.x - mid.x) < size.x * 0.5 and absf(p.z - mid.z) < size.z * 0.5:
				through += 1
	t.check(body.collision_layer == 1 and path.size() >= 3 and through == 0,
		"with the first walls up, the way from one side to the other goes round them (%d points, %d inside the walls)" % [path.size(), through])
	# ... and somebody who follows it gets there.
	t._teleport(from)
	await t._sim(0.3)
	for p in path:
		var steps := 0
		while Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length() > 0.35 and steps < 20:
			player.auto_move = Vector3(p.x, 0, p.z)
			await t._sim(0.1)
			steps += 1
	player.auto_move = null
	var short := Vector2(player.global_position.x - to.x, player.global_position.z - to.z).length()
	t.check(short < 0.8, "the farmer who follows that way arrives (%.2f m short)" % short)



## After the six items a pacing bot stood at the till for half an hour with $2:
## seven customers, each at an empty shelf the Farm Director held back, none
## losing patience, none leaving, the carrot shelf full beside them.
func _held_shelf() -> void:
	print("\n[play-test 22] customers do not stand at a held shelf for ever")
	await t._fresh(1.0)
	for id: StringName in [&"block_2", &"seeds_corn", &"block_3", &"corn_shelf"]:
		GameState.unlock(id)
	await t._sim(0.6)
	var stand := t.get_tree().get_first_node_in_group("farm_stand") as FarmStand
	var corn := stand.shelf_for(&"corn")
	var carrot := stand.shelf_for(&"carrot")
	corn.clear()
	carrot.clear()
	for i in 6:
		carrot.push(&"carrot")
	# (nobody else comes in, and the Director does not take the mark off again)
	stand.set_process(false)
	FarmDirector.instance().set_physics_process(false)
	for c in t.get_tree().get_nodes_in_group("customers"):
		c.queue_free()
	await t._sim(0.2)
	var left := [0]
	var on_left := func(_happy: bool) -> void: left[0] += 1
	EventBus.customer_left.connect(on_left)
	var only := stand.spawn(corn.customer_position(), GameState.world_data.carriers[0])
	var both := stand.spawn(corn.customer_position(), GameState.world_data.carriers[0])
	for c: Customer in [only, both]:
		c.wants = {&"corn": 2} if c == only else {&"corn": 1, &"carrot": 2}
		c.set("_shelf", corn)
		c.set("_current_id", &"corn")
		c.state = Customer.State.AT_SHELF
	Engine.time_scale = 6.0
	var waited := 0.0
	while waited < Config.CUSTOMER_HELD_WAIT * 0.7:
		corn.set_meta("need_held", true)
		await t._sim(1.0)
		waited += 1.0
	var patient: bool = only.state == Customer.State.AT_SHELF and both.state == Customer.State.AT_SHELF and float(only.get("_patience")) < 2.0
	while waited < Config.CUSTOMER_HELD_WAIT + 25.0:
		corn.set_meta("need_held", true)
		await t._sim(1.0)
		waited += 1.0
	Engine.time_scale = 1.0
	corn.set_meta("need_held", false)
	EventBus.customer_left.disconnect(on_left)
	stand.set_process(true)
	FarmDirector.instance().set_physics_process(true)
	t.check(patient, "for the first minute they wait at the held shelf as before, patience untouched")
	var gone: bool = not is_instance_valid(only) or only.state == Customer.State.LEAVING
	t.check(gone and left[0] == 0, "after %d s the one who wanted nothing else goes home, with no complaint (%d complaints)" % [int(Config.CUSTOMER_HELD_WAIT), left[0]])
	var bought: int = both.basket_size() if is_instance_valid(both) else -1
	t.check(bought == 2 or (is_instance_valid(both) and both.state != Customer.State.AT_SHELF and carrot.total() <= 4),
		"the other one goes on to the carrots on the next shelf (%d in the basket, %d left on the shelf)" % [bought, carrot.total()])
	for c in [only, both]:
		if is_instance_valid(c):
			c.queue_free()


## "This instruction is wrongly pointed": for "Break 3 stones from the Field
## Stones" the guide said "Make Stone here" with its ring among the crops (the
## Field Stones' node stands at the middle of the farm, its rocks do not).
func _stone_guide() -> void:
	print("\n[play-test 22] the guide points at a rock for stones, at a tree for logs")
	await t._fresh(1.0)
	t._no_goal_pay()
	var player: Player = t._player
	for id: StringName in [&"log", &"stone"]:      # (in the journal's order)
		var goal: GoalData = null
		for g in GameState.goals:
			if goal == null and g.kind == &"produce" and g.target == id:
				goal = g
		for g in GameState.goals:
			if g == goal:
				break
			GameState.goals_done[String(g.id)] = true
		var area := t._node("World/Gather/FieldStones" if id == &"stone" else "World/Gather/Copse") as GatherArea
		player.stack.clear()
		var step: Dictionary = GoalTracker.coach_step()
		var at: Variant = step.get("pos")
		var near := INF
		for p in area.points:
			if at is Vector3:
				near = minf(near, Vector2((at as Vector3).x - area.global_position.x - p.x, (at as Vector3).z - area.global_position.z - p.y).length())
		t.check(GoalTracker.current() == goal and at is Vector3 and near < 1.3,
			"'%s': the guide's ring is beside a %s (%.1f m from it)" % [goal.text, "rock" if id == &"stone" else "tree", near])
		t.check(String(step.get("key", "")) == GoalTracker.GATHER_TEXT[id], "... and says '%s'" % step.get("key", ""))
		var where: Variant = GoalTracker.target_position(goal)
		t.check(where is Vector3 and (where as Vector3).distance_to(at) < 0.1, "the journal's arrow points at the same place")




## Play-test 22: "the farmhouse animation building creates structures with no
## sense whatsoever, like andamios not even close to the house, and even in the
## middle of the road". Two things did. The scaffold of the house's stages (the
## porch, the pantry, the Grand Farmhouse) was placed for the L-shaped house of
## play-test 6: since the house is a square and its stages' node stands turned
## on the east wall, its two frames stood out in the yard and across the
## farm's wall, on the road.
func _house_scaffold() -> void:
	print("\n[play-test 22] the Farmhouse's scaffold stands against the house")
	await t._fresh(1.0)
	var stages := t._node("World/FarmhouseStages") as StageBuilding
	var scaffold := stages.get_node("Scaffold") as MeshInstance3D
	var box := scaffold.get_aabb()
	t.check(scaffold.position.is_zero_approx() and not scaffold.visible, "it is the stages' own, and hidden while nothing is being built")
	# In the node's space: +z out from the east wall, +x north along it. The
	# porch strip runs from the farm's wall (-5.2) to 2.8, and is 3.4 deep.
	t.check(box.position.z >= 0.2 and box.end.z <= 1.7, "it hugs the wall: from %.2f to %.2f m out from it (its frames reached 7 m out)" % [box.position.z, box.end.z])
	t.check(box.position.x >= -5.0 and box.end.x <= 2.8, "along the wall it stays between the farm's wall and the Bakehouse's door (%.1f to %.1f)" % [box.position.x, box.end.x])
	t.check(box.end.x <= -1.5, "and clear of the front door and its pergola (it ends %.1f m south of the door)" % -box.end.x)
	# On the map: inside the farm's wall, on no path.
	var world := scaffold.global_transform * box
	var house := t._node("World/Buildings/CaldoRoom") as InteriorBuilding
	var east := house.global_position.x + house.size.x * 0.5 + InteriorBuilding.WALL
	var south := house.global_position.z + house.size.y * 0.5 + InteriorBuilding.WALL
	t.check(world.position.x >= east - 0.05 and world.end.x <= east + 1.75 and world.end.z <= south + 0.05 and world.position.z >= house.global_position.z - house.size.y * 0.5,
		"on the map it stands on the Caldo Room's east wall, inside the farm (x %.1f to %.1f, z %.1f to %.1f)" % [world.position.x, world.end.x, world.position.z, world.end.z])
	var pad := Vector3.ZERO
	for p: UnlockPad in t.get_tree().get_nodes_in_group("unlock_pads"):
		if p.data != null and p.data.id == &"farmhouse_porch":
			pad = p.global_position
	t.check(pad != Vector3.ZERO and (pad.x - world.end.x) > 1.5, "the stage's pad in the yard is clear of it (%.1f m)" % (pad.x - world.end.x))
	# It goes up while a stage is being paid, and comes down when it is built.
	for id: StringName in [&"helper_hut", &"gate_quarry", &"seeds_tomato", &"house_kitchen", &"seeds_potato", &"house_bakehouse", &"seeds_kale"]:
		GameState.unlock(id)
	GameState.complete_restoration(&"farmhouse")
	GameState.unlock(&"house_caldo_room")
	await t._sim(0.8)
	await t._lapse_end()
	GameState.partial_payments["farmhouse_porch"] = 100
	await t._sim(0.8)
	t.check(stages.is_building() and scaffold.visible, "part paid, the scaffold goes up")
	GameState.unlock(&"farmhouse_porch")
	await t._sim(0.8)
	await t._lapse_end()
	t.check(not scaffold.visible and stages.level() == 1, "built, it comes down")


## ... and the restoration's works were a scaffold tower with a ladder, going
## up pole by pole on its own in the grass, metres from the walls it was for
## (the cottage is a ruin, or stands with its Kitchen, across the garden).
## They are a builders' yard now: what is paid for is stacked by the house.
func _works_yard() -> void:
	print("\n[play-test 22] the Farmhouse's works are a yard of materials, no tower in the grass")
	await t._fresh(1.0)
	var site := t._node("World/Sites/SiteFarmhouse") as RestorationSite
	var parts: Array = Models.parts(site.data.model)
	var box := MeshKit.build(parts, "model_" + site.data.model).get_aabb()
	var tall := 0
	for part: Dictionary in parts:
		if int(part["t"]) == MeshKit.BOX and (part["size"] as Vector3).y > 1.0:
			tall += 1
	t.check(parts.size() >= 40 and box.size.y <= 1.2 and tall == 0, "%d parts, nothing over %.1f m: no poles, no tower (it stood 3.3 m)" % [parts.size(), box.size.y])
	var sheets := 0
	for part: Dictionary in parts:
		if ModelsV2.is_sheet(part["c"]):
			sheets += 1
	t.check(sheets >= 10, "sheets of uralita wait in it for the roof (%d parts)" % sheets)
	# On the Caldo Room's ground (the garden), which waits for the works.
	var caldo := t._node("World/Buildings/CaldoRoom") as InteriorBuilding
	var world := site.global_transform * box
	var g0 := caldo.global_position - Vector3(caldo.size.x * 0.5, 0, caldo.size.y * 0.5)
	var g1 := caldo.global_position + Vector3(caldo.size.x * 0.5, 0, caldo.size.y * 0.5)
	t.check(world.position.x >= g0.x and world.end.x <= g1.x and world.position.z >= g0.z and world.end.z <= g1.z,
		"the yard lies inside the garden (x %.1f to %.1f, z %.1f to %.1f)" % [world.position.x, world.end.x, world.position.z, world.end.z])
	t.check(world.position.z - g0.z < 0.6, "along the house's side of it (%.1f m from the wall line)" % (world.position.z - g0.z))
	var pad := site.to_global(site.pad_offset)
	t.check(world.position.x - (pad.x + site.pad_size.x * 0.5) > 0.5, "beside its pad, not on it (%.1f m)" % (world.position.x - (pad.x + site.pad_size.x * 0.5)))
	# The garden's two doors stay clear: the Kitchen's east door and the Bakehouse's south one.
	var kitchen := t._node("World/Buildings/FarmhouseKitchen") as InteriorBuilding
	var bake := t._node("World/Buildings/Bakehouse") as InteriorBuilding
	var kdoor := kitchen.to_global(Vector3(kitchen.size.x * 0.5 + InteriorBuilding.WALL + 0.8, 0, kitchen.east_door_z))
	var bdoor := bake.to_global(Vector3(bake.door_x, 0, bake.size.y * 0.5 + InteriorBuilding.WALL + 0.8))
	var grown := world.grow(0.6)
	t.check(not grown.has_point(Vector3(kdoor.x, world.position.y + 0.1, kdoor.z)) and not grown.has_point(Vector3(bdoor.x, world.position.y + 0.1, bdoor.z)), "and off both of the garden's doors")


## The house itself shows its restoration: the new roof and the upper floor go
## up on the old roof course by course (the old roof was swapped for the new
## one in a blink).
func _reroof() -> void:
	print("\n[play-test 22] restored, the Farmhouse's new roof goes up on the old one")
	await t._fresh(1.0)
	for id: StringName in [&"helper_hut", &"gate_quarry", &"seeds_tomato", &"house_kitchen"]:
		GameState.unlock(id)
	await t._sim(0.8)
	await t._lapse_end()
	var cottage := t._node("World/Buildings/Farmhouse") as InteriorBuilding
	var kitchen := t._node("World/Buildings/FarmhouseKitchen") as InteriorBuilding
	t.check(cottage.is_standing() and int(cottage.call("_house_state")) == 0 and BuildLapse.running == 0, "with its Kitchen the old cottage stands, under its old roof")
	var old_roof := cottage.get("_roof") as MeshInstance3D
	var old_top := (cottage.global_transform * old_roof.get_aabb()).end.y
	t._teleport(Vector3(0, 0, 14))
	GameState.complete_restoration(&"farmhouse")
	await t._sim(0.1)
	var roof := cottage.get("_roof") as MeshInstance3D
	t.check(BuildLapse.playing(cottage) and BuildLapse.playing(kitchen) and roof != old_roof and not roof.visible, "the works done, its roof and the Kitchen's go up as a time-lapse")
	await t._lapse_end()
	roof = cottage.get("_roof") as MeshInstance3D
	var top := (cottage.global_transform * roof.get_aabb()).end.y
	t.check(not BuildLapse.playing(cottage) and roof.visible and int(cottage.call("_house_state")) == 1 and top > old_top + 1.0,
		"then the new roof stands, an upper floor higher (%.1f m, was %.1f)" % [top, old_top])
	# From a ruin, the whole house goes up once (not the walls, then the roof again).
	await t._fresh(1.0)
	t._teleport(Vector3(0, 0, 14))
	cottage = t._node("World/Buildings/Farmhouse") as InteriorBuilding
	GameState.complete_restoration(&"farmhouse")
	await t._sim(0.1)
	var lapses := cottage.find_children("BuildLapse*", "", false, false).size()
	t.check(cottage.is_standing() and lapses == 1, "from its ruin the house goes up in one time-lapse (%d)" % lapses)
	await t._lapse_end()
	t.check((cottage.get("_roof") as MeshInstance3D).visible, "and its roof shows at the end")


## Play-test 22: "remove the two posts with the decorative cord with hanging
## colour papers": the bunting across the market hall on a busy day.
func _no_bunting() -> void:
	print("\n[play-test 22] no bunting over the Farm Stand")
	await t._fresh(1.0)
	var stand := t.get_tree().get_first_node_in_group("farm_stand") as FarmStand
	var mood := stand.mood
	Adaptive.neutral = false
	Adaptive.enabled = true
	Adaptive.reset()
	Adaptive.force_level(5)
	await t._sim(0.8)
	var tall := 0
	for mi: Node in mood.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).is_visible_in_tree() and (mi as MeshInstance3D).get_aabb().size.y > 2.0:
			tall += 1
	t.check(mood.get_node_or_null("Bunting") == null and tall == 0, "on the busiest day no posts and no cord of flags stand over the hall")
	# (play-test 23: nor the "Busy day!" board on its post)
	t.check(mood.is_busy() and mood.get_node_or_null("BusySign") == null and mood.find_children("*", "Label3D", true, false).is_empty() and mood.find_children("*", "MeshInstance3D", true, false).is_empty(),
		"it is a busy day, and no sign post says so")
	Adaptive.force_level(2)
	await t._sim(0.8)
	t.check(not mood.is_busy(), "and goes on an ordinary day")
	Adaptive.neutral = true
	Adaptive.reset()


## Play-test 22: "the workers pad should be a shape of a person not the item
## it refers to".
func _hire_icons() -> void:
	print("\n[play-test 22] a pad that hires a worker shows a person")
	await _built_farm()
	await t._sim(0.8)
	var pads := 0
	var wrong: Array = []
	var jobs := {}
	for pad: UnlockPad in t.get_tree().get_nodes_in_group("unlock_pads"):
		if pad.data == null:
			continue
		var worker := pad.data.kind == &"worker"
		if worker:
			pads += 1
			var job := UnlockPad.icon_for(pad.data)
			if job != null:
				jobs[job] = true
			if UnlockPad.tile_icon_for(pad.data) != UpgradePad.WORKER_ICON or (pad.is_shown() and pad.tile != null and pad.tile.icon_texture() != UpgradePad.WORKER_ICON):
				wrong.append(String(pad.data.id))
		elif UnlockPad.tile_icon_for(pad.data) == UpgradePad.WORKER_ICON:
			wrong.append(String(pad.data.id) + " (no worker)")
	t.check(pads >= 10 and wrong.is_empty(), "%d hiring pads show the farmhand, and no other pad does%s" % [pads, "" if wrong.is_empty() else " (not " + ", ".join(wrong) + ")"])
	t.check(jobs.size() >= 4 and not jobs.has(UpgradePad.WORKER_ICON), "the lists that name the workers keep the pictures of their jobs (%d of them)" % jobs.size())


## Play-test 22: "building ceilings should be made of uralita": the grey
## corrugated sheets of fibre cement. Every building's roof, new or mended;
## the hórreos keep their tiles.
func _uralita() -> void:
	print("\n[play-test 22] the roofs are uralita")
	await _built_farm()
	var M := ModelsV2
	var old_roofs: Array = [M.HORREO_TILE, M.HORREO_TILE_D, Color("6b7480"), Color("525a66"), Color("5d6672"), Color("4a525d"), Color("7a5a3c"), Color("94705a"),
		BuildingLook.THATCH[0], BuildingLook.THATCH[1], BuildingLook.THATCH[2]]
	var is_old := func(col: Color) -> bool:
		for c: Color in old_roofs:
			if absf(col.r - c.r) + absf(col.g - c.g) + absf(col.b - c.b) < 0.02:
				return true
		return false
	var count := func(parts: Array) -> Array:      # [sheet parts, parts in an old roof colour, ribs]
		var out := [0, 0, 0]
		for part: Dictionary in parts:
			# (a building at its last version has clay tiles where the sheets were: see _tiles)
			if M.is_sheet(part["c"]) or M.is_tile(part["c"]):
				out[0] += 1
				if int(part["t"]) == MeshKit.BOX and minf((part["size"] as Vector3).x, (part["size"] as Vector3).z) <= 0.14 and (part["size"] as Vector3).y <= 0.06:
					out[2] += 1
			elif is_old.call(part["c"]):
				out[1] += 1
		return out
	# The buildings walked into: the Farmhouse's four rooms, the Workers Hut, the Warehouse, the Old Barn.
	var houses := 0
	var bad: Array = []
	for b: Node in t.get_tree().get_nodes_in_group("interiors"):
		var ib := b as InteriorBuilding
		if not ib.is_standing():
			continue
		var c: Array = count.call(ib.call("_roof_parts"))
		houses += 1
		if c[0] < 8 or c[2] < 6 or c[1] > 0:
			bad.append("%s (%d sheets, %d ribs, %d old)" % [ib.name, c[0], c[2], c[1]])
	t.check(houses >= 7 and bad.is_empty(), "%d buildings that are walked into have a roof of ribbed sheets%s" % [houses, "" if bad.is_empty() else ": not " + ", ".join(bad)])
	var barn := t._node("World/Buildings/Barn") as InteriorBuilding
	var walls: Dictionary = barn.call("_colours")
	t.check(barn != null and M.is_sheet(walls["roof"]) and (walls["wall"] as Color) == M.BLOCK, "the Old Barn too, on its walls of blocks")
	# The workshops and cabins that are models.
	bad.clear()
	var models := ["water_mill", "sheep_cabin", "caldo_house", "sawmill", "dairy", "loom", "old_barn", "farmhouse", "cottage"]
	for id: String in models:
		var c: Array = count.call(Models.parts(id))
		if c[0] < 8 or c[2] < 6 or c[1] > 0:
			bad.append("%s (%d sheets, %d ribs, %d old)" % [id, c[0], c[2], c[1]])
	t.check(bad.is_empty(), "%d models have one too%s" % [models.size(), "" if bad.is_empty() else ": not " + ", ".join(bad)])
	# Mended, not built: old sheets, dark and mossy (it was thatch).
	var mended: Array = BuildingLook.patched(Models.parts("sawmill"))
	var olds := 0
	var news := 0
	for part: Dictionary in mended:
		var col: Color = part["c"]
		if col.is_equal_approx(M.URALITA_OLD) or col.is_equal_approx(M.URALITA_OLD_D):
			olds += 1
		elif col.is_equal_approx(M.URALITA) or col.is_equal_approx(M.URALITA_D):
			news += 1
	var c_mended: Array = count.call(mended)
	t.check(olds >= 8 and news == 0 and c_mended[1] == 0, "a mended workshop has old sheets, no thatch (%d old, %d new)" % [olds, news])
	var lean: Array = count.call(BuildingLook.lean_to(AABB(Vector3(-2, 0, -2), Vector3(4, 2.6, 4))))
	t.check(lean[0] >= 6 and lean[1] == 0, "a ruin put to use has a lean-to of them (%d parts)" % lean[0])
	t.check(M.URALITA.s < 0.1 and M.URALITA.get_luminance() > 0.65 and M.URALITA_OLD.get_luminance() < M.URALITA.get_luminance() - 0.08, "new sheets are light grey, old ones darker")
	# The hórreos keep their tiles.
	var horreo: Array = count.call(Models.parts("horreo"))
	t.check(horreo[0] == 0 and horreo[1] >= 3, "the hórreos keep their tiles")
	# A stone is not a sheet (one of the wall's greys is 0.02 from a rib's).
	t.check(Rubble.STONES.all(func(col: Color) -> bool: return not M.is_sheet(col) and not M.is_tile(col)), "none of the wall's stones is taken for a sheet or a tile")


## Play-test 22: "this oven should be against the wall". The Bakery's oven
## stood in the middle of the Bakehouse; it backs onto the north wall now, its
## flue up the wall and its chimney over it. Its trays and tables keep their
## rows in the room.
func _oven_wall() -> void:
	print("\n[play-test 22] the Bakery's oven stands against the Bakehouse's wall")
	await t._fresh(1.0)
	for id: StringName in [&"seeds_tomato", &"house_kitchen", &"seeds_potato", &"house_bakehouse", &"bakery", &"empanada_recipe", &"cake_recipe"]:
		if GameState.unlocks.has(id):
			GameState.unlock(id)
	for id: String in ["empanada_recipe", "cake_recipe"]:
		if GameState.upgrade_defs.has(StringName(id)):
			GameState.upgrades[id] = 1
			EventBus.upgrade_bought.emit(StringName(id), 1)
	await t._sim(0.8)
	await t._lapse_end()
	var oven := t._node("World/Buildings/Bakery") as ProcessingBuilding
	var room := t._node("World/Buildings/Bakehouse") as InteriorBuilding
	var box := MeshKit.build(Models.parts("bread_oven"), "model_bread_oven").get_aabb()
	var at := room.to_local(oven.global_position)
	var wall := -room.size.y * 0.5
	var gap := at.z + box.position.z - wall
	t.check(gap >= 0.0 and gap < 0.15, "its back is %.2f m from the north wall (it stood 1.75 m out, in the middle of the room)" % gap)
	t.check(absf(at.x - InteriorBuilding.OVEN_FLUE.x) < 0.1 and absf(at.z - 0.75 - InteriorBuilding.OVEN_FLUE.y) < 0.1, "the house's chimney stands over its flue")
	var clear := true
	var inside := true
	var rows := 0.0
	var n := 0
	for group: Dictionary in [oven.trays, oven.outputs]:
		for id: StringName in group:
			var p := room.to_local((group[id] as Node3D).global_position)
			inside = inside and room.contains((group[id] as Node3D).global_position) and p.z > wall + 0.8
			clear = clear and (absf(p.x - at.x) > box.size.x * 0.5 + 0.5 or p.z > at.z + box.end.z + 0.5)
			rows += p.z
			n += 1
	t.check(n >= 5 and inside and clear, "its %d trays and tables stand in the room, clear of the oven and of the wall" % n)
	t.check(absf(rows / maxf(n, 1.0)) < 0.6, "in rows across the middle of the room, as before (%.2f m off it)" % (rows / maxf(n, 1.0)))
	# "move the oven out of the middle of the door. move it left": nothing of
	# it stands in front of the back door, and the helpers who fill the far
	# trays still stand inside the room.
	var jamb := room.north_door_x - room.north_door_width * 0.5
	var east := at.x + box.end.x
	var west := INF
	for id: StringName in oven.outputs:
		east = maxf(east, room.to_local((oven.outputs[id] as Node3D).global_position).x + 0.75)
	for id: StringName in oven.trays:
		west = minf(west, room.to_local((oven.trays[id] as ItemContainer).to_global((oven.trays[id] as ItemContainer).access_offset)).x)
	t.check(east <= jamb - 0.3, "the oven and its tables end %.2f m west of the back door's opening (the bread table stood 0.5 m into it)" % (jamb - east))
	var far := room.to_global(Vector3(west, 0, 0))
	var on_nav := NavigationServer3D.map_get_closest_point((t._main as Node3D).get_world_3d().navigation_map, far)
	t.check(west >= -room.size.x * 0.5 + 0.45 and Vector2(on_nav.x - far.x, on_nav.z - far.z).length() < 0.15,
		"a helper at the far trays stands %.2f m from the cottage's wall, where the floor can be walked" % (west + room.size.x * 0.5))
	# The farmer walks from the yard door to the oven's mouth.
	var player := t._player as Player
	var mouth := oven.to_global(Vector3(0, 0, box.end.z + 0.7))
	t._teleport(room.to_global(Vector3(room.size.x * 0.5 - 1.0, 0, room.east_door_z)))
	await t._sim(0.3)
	var map := (t._main as Node3D).get_world_3d().navigation_map
	for step in 40:
		var path := NavigationServer3D.map_get_path(map, player.global_position, mouth, true)
		var next := mouth
		for q in path:
			if Vector2(q.x - player.global_position.x, q.z - player.global_position.z).length() > 0.35:
				next = q
				break
		player.auto_move = Vector3(next.x, 0, next.z)
		await t._sim(0.25)
		if player.global_position.distance_to(mouth) < 0.5:
			break
	player.auto_move = null
	t.check(player.global_position.distance_to(mouth) < 0.6, "the farmer walks up to its mouth (%.2f m from it)" % player.global_position.distance_to(mouth))


## Play-test 22: "i want the barn building to be made with this concrete brick
## typical of galicia" (a photo of a hollow concrete block). The Old Barn's
## walls are bare blocks in running bond, inside and out, with cast concrete
## for the ring beam and the corner pillars. The restoration's works and the
## pad's picture are blocks too; the app's icon keeps the red barn.
func _block_barn() -> void:
	print("\n[play-test 22] the Old Barn is built of concrete blocks")
	var M := ModelsV2
	await _built_farm()
	var barn := t._node("World/Buildings/Barn") as InteriorBuilding
	var c: Dictionary = barn.call("_colours")
	var wall: Color = c["wall"]
	t.check(wall == M.BLOCK and wall.s < 0.15 and wall.v > 0.7 and (c["wall_d"] as Color) == M.BLOCK_D and (c["trim"] as Color) == M.BLOCK_L,
		"its walls are grey block, darker joints, lighter cast concrete (%s)" % wall.to_html(false))
	t.check(M.is_sheet(c["roof"]) and not M.is_sheet(wall), "under uralita, which the blocks are not taken for")
	var red := 0
	var beds := 0
	var ups := 0
	var bed_ys: Dictionary = {}
	var odd: Dictionary = {}
	var even: Dictionary = {}
	var course: float = barn.call("_block_course")
	var north := -barn.size.y * 0.5 - InteriorBuilding.WALL * 0.5
	for p: Dictionary in barn.call("_wall_parts"):
		var col: Color = p["c"]
		var sz: Vector3 = p.get("size", Vector3.ZERO)
		var at: Vector3 = p["p"]
		if col.s > 0.5 and col.h < 0.05:
			red += 1
		if col != M.BLOCK_D or absf(at.z - north) > 0.01:
			continue
		if sz.x > 1.0:
			beds += 1
			bed_ys[snappedf(at.y, 0.01)] = true
		elif sz.y > 0.1:
			ups += 1
			var k := int(floor(at.y / course))
			(odd if k % 2 == 1 else even)[snappedf(at.x, 0.01)] = true
	t.check(red == 0, "no red boards are left in its walls")
	var courses := int(round(barn.back_height / course))
	t.check(absf(course - M.BLOCK_H) < 0.05 and bed_ys.size() == courses - 1, "the back wall is %d courses of blocks %.2f m high" % [courses, course])
	var bond := not odd.is_empty() and not even.is_empty()
	for x: float in odd:
		bond = bond and not even.has(x) and (even.has(snappedf(x - M.BLOCK_LEN * 0.5, 0.01)) or even.has(snappedf(x + M.BLOCK_LEN * 0.5, 0.01)))
	t.check(bond and ups > 100, "laid in running bond: the joints of one course over the middle of the blocks below (%d upright joints)" % ups)
	var thick := 0.0
	for p: Dictionary in barn.call("_wall_parts"):
		if (p["c"] as Color) == M.BLOCK_D and absf((p["p"] as Vector3).z - north) < 0.01:
			thick = maxf(thick, (p.get("size", Vector3.ZERO) as Vector3).z)
	t.check(thick > InteriorBuilding.WALL and thick < InteriorBuilding.WALL + 0.05, "the joints show on both faces of the wall: the blocks are bare inside too")
	var roof: Array = barn.call("_roof_parts")
	var front := roof.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.BLOCK_D and (p["p"] as Vector3).z > barn.size.y * 0.5)
	var reds := roof.filter(func(p: Dictionary) -> bool: return (p["c"] as Color).s > 0.5 and (p["c"] as Color).h < 0.05)
	t.check(front.size() > 40 and reds.is_empty(), "from outside the front wall is blocks up to the eaves, with no red door left on it")
	# The works on the restoration's site, and the picture on its pad.
	var model: Array = Models.parts("old_barn")
	var blocks := model.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.BLOCK).size()
	var joints := model.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.BLOCK_D).size()
	var boards := model.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.ROOF_RED or (p["c"] as Color) == Color("b04439")).size()
	t.check(blocks >= 24 and joints > 60 and boards == 0, "the barn the works raise is blocks too (%d joints, no red boards)" % joints)
	var img := (load("res://art/icons/restore_old_barn.png") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	var grey := 0
	var red_px := 0
	var seen := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var px := img.get_pixel(x, y)
			if px.a < 0.5:
				continue
			seen += 1
			if px.s < 0.15 and px.v > 0.55:
				grey += 1
			elif px.s > 0.5 and px.h < 0.05:
				red_px += 1
	t.check(seen > 0 and grey > seen * 0.5 and red_px < seen * 0.03, "the picture on its pad is a grey barn (%d%% grey, %d%% red)" % [grey * 100 / maxi(seen, 1), red_px * 100 / maxi(seen, 1)])
	t.check(Models.parts("app_icon_barn").filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.ROOF_RED).size() > 0,
		"the red barn of boards is kept as a model (the app's icon showed it until play-test 24)")


## Play-test 22: "this cloth machine should be against the wall". The Loom
## stood in the middle of the old cottage; its back is to the north wall now,
## between the spinning wheel and the hearth. The wool's tray and the cloth's
## pallet keep their places in the room.
func _loom_wall() -> void:
	print("\n[play-test 22] the Loom stands against the cottage's wall")
	await _built_farm()
	var loom := t._node("World/Buildings/Loom") as ProcessingBuilding
	var room := t._node("World/Buildings/Farmhouse") as InteriorBuilding
	var box := MeshKit.build(Models.parts(loom.model_id), "model_" + loom.model_id).get_aabb()
	var at := room.to_local(loom.global_position)
	var wall := -room.size.y * 0.5
	var gap := at.z + box.position.z - wall
	t.check(loom.is_visible_in_tree() and gap >= 0.0 and gap < 0.15, "its back is %.2f m from the north wall (it stood 1.7 m out, in the middle of the room)" % gap)
	t.check(at.x + box.position.x > -room.size.x * 0.5 + 1.7 and at.x + box.end.x < room.size.x * 0.5 - 1.85, "between the spinning wheel's corner and the hearth")
	var inside := true
	var clear := true
	var n := 0
	for group: Dictionary in [loom.trays, loom.outputs]:
		for id: StringName in group:
			var p := room.to_local((group[id] as Node3D).global_position)
			inside = inside and room.contains((group[id] as Node3D).global_position) and absf(p.z + 0.6) < 0.05
			# (the tray's tile is 1.7 m deep; the loom's front posts stand 0.55 m before its middle)
			clear = clear and p.z - 0.85 > at.z + 0.55
			n += 1
	t.check(n == 2 and inside and clear, "the wool's tray and the cloth's pallet lie where they did, in front of its frame")
	# (the pad is gone once the Loom is built: its place as the map has it)
	var st := (load("res://worlds/green_valley/map.tscn") as PackedScene).get_state()
	var pad_at := Vector3.INF
	for i in st.get_node_count():
		if st.get_node_name(i) == &"Pad_loom":
			for k in st.get_node_property_count(i):
				if st.get_node_property_name(i, k) == &"transform":
					pad_at = room.to_local((st.get_node_property_value(i, k) as Transform3D).origin)
	t.check(pad_at != Vector3.INF and absf(pad_at.x - at.x) < 0.05 and absf(pad_at.z - 1.3) < 0.05, "its pad lies where it did too (%.1f, %.1f)" % [pad_at.x, pad_at.z])
	# The farmer walks from the cottage's east door up to the bench.
	var player := t._player as Player
	var bench := loom.to_global(Vector3(0, 0, box.end.z + 0.6))
	t._teleport(room.to_global(Vector3(room.size.x * 0.5 - 0.8, 0, room.east_door_z)))
	await t._sim(0.3)
	var map := (t._main as Node3D).get_world_3d().navigation_map
	for step in 40:
		var path := NavigationServer3D.map_get_path(map, player.global_position, bench, true)
		var next := bench
		for q in path:
			if Vector2(q.x - player.global_position.x, q.z - player.global_position.z).length() > 0.35:
				next = q
				break
		player.auto_move = Vector3(next.x, 0, next.z)
		await t._sim(0.25)
		if player.global_position.distance_to(bench) < 0.5:
			break
	player.auto_move = null
	t.check(player.global_position.distance_to(bench) < 0.6, "the farmer walks up to it (%.2f m from its bench)" % player.global_position.distance_to(bench))


## Play-test 22: "remove this flags" (a gold flag on a wooden pole). A chain
## whose every step is automated was given one beside it; it is celebrated
## once, as before, and nothing is planted.
func _no_gold_flags() -> void:
	print("\n[play-test 22] no gold flags beside the chains that run by themselves")
	await _built_farm()
	var chains := ChainTracker.instance()
	var mature := 0
	for c: ChainData in chains.chains:
		if chains.is_mature(c):
			mature += 1
	if mature == 0:
		# Hire what the carrots' chain asks for.
		for u in GameState.unlock_order:
			if u.kind == &"worker" or u.kind == &"helper":
				GameState.unlock(u.id)
		await t._sim(1.5)
		for c: ChainData in chains.chains:
			if chains.is_mature(c):
				mature += 1
	var flags := (t._main as Node).find_children("GoldFlag*", "", true, false)
	t.check(mature > 0 and flags.is_empty(), "%d chains run by themselves and no flag stands by any" % mature)
	t.check(not chains.has_method("has_flag") and not chains.has_method("_plant_flag"), "the tracker plants none")


## Play-test 22: "i want the doors for the warehouse and barn to be the
## typical galician metal sliding doors" (a photo: a frame of galvanised tube,
## ribbed sheet, three rails). Each has one leaf as wide as its doorway, slid
## open along the wall under its track. The Workers Hut keeps its plank leaves.
func _sliding_doors() -> void:
	print("\n[play-test 22] the Barn and the Warehouse have galvanised sliding doors")
	var M := ModelsV2
	await _built_farm()
	for path: String in ["World/Buildings/Barn", "World/Buildings/SeedHut"]:
		var b := t._node(path) as InteriorBuilding
		var roof: Array = b.call("_roof_parts")
		var face := b.size.y * 0.5 + InteriorBuilding.WALL
		var sheet: Dictionary = {}
		var rails := 0
		var track: Dictionary = {}
		var planks := 0
		for p: Dictionary in roof:
			var col: Color = p["c"]
			var at: Vector3 = p["p"]
			var sz: Vector3 = p.get("size", Vector3.ZERO)
			if at.z < face:
				continue
			if col == M.GALV and sz.x > 1.0:
				sheet = p
			elif col == M.GALV_L and sz.x > 1.0 and sz.y < 0.06:
				rails += 1
			elif col == M.GALV_TRACK and sz.x > 1.0:
				track = p
			elif (col == Models.WOOD) and sz.y > 1.5 and at.z > face + 0.05:
				planks += 1
		var name := String(b.title)
		t.check(not sheet.is_empty() and rails == 3 and planks == 0, "%s: one leaf of ribbed sheet with three rails across it, and no leaves of boards" % name)
		if sheet.is_empty() or track.is_empty():
			t.check(false, "%s: the leaf hangs from a track" % name)
			continue
		var leaf_at: Vector3 = sheet["p"]
		var leaf_w: float = (sheet["size"] as Vector3).x + 0.12
		var side: float = b.sliding_door_side()
		var open := absf(leaf_at.x - b.door_x) - b.door_width
		t.check(absf(leaf_w - b.door_width) < 0.05 and open >= 0.0 and open < 0.2 and signf(leaf_at.x - b.door_x) == side,
			"%s: as wide as the doorway (%.1f m) and slid clear of it, to the %s" % [name, leaf_w, "east" if side > 0.0 else "west"])
		var t_at: Vector3 = track["p"]
		var t_w: float = (track["size"] as Vector3).x
		t.check(t_at.x - t_w * 0.5 <= minf(b.door_x, leaf_at.x) - b.door_width * 0.5 and t_at.x + t_w * 0.5 >= maxf(b.door_x, leaf_at.x) + b.door_width * 0.5
			and t_at.y > leaf_at.y + (sheet["size"] as Vector3).y * 0.5, "%s: its track runs over the doorway and over the leaf" % name)
		t.check(leaf_at.x + side * leaf_w * 0.5 * side <= b.size.x * 0.5 + InteriorBuilding.WALL + 0.01 and leaf_at.x - leaf_w * 0.5 >= -b.size.x * 0.5 - InteriorBuilding.WALL - 0.01,
			"%s: the open leaf stays on the wall" % name)
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	var hut_roof: Array = hut.call("_roof_parts")
	t.check(hut_roof.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.GALV).is_empty() and hut.door_leaf() >= 0.3, "the Workers Hut keeps its two plank leaves")
	var model: Array = Models.parts("old_barn")
	t.check(model.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.GALV).size() >= 1 and model.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.GALV_TRACK).size() >= 1,
		"the barn the works raise has the sliding door too, shut")
	# Mended only, the Warehouse's door is an old one.
	var old: Array = M.sliding_door(Vector3.ZERO, 2.0, 2.2, 2.1, true)
	t.check(old.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.RUST).size() >= 2 and old.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.GALV).is_empty(),
		"a mended building's is dull, with rust at its foot")


## Play-test 22: "I want the fences to be a 'staca' with horizontal wires. the
## gates should be bed 'matreses' something typical in rural galicia. this
## fences can be upgraded to the current wood ones". Every wooden fence is
## stakes and three wires, every gate and yard door an old bed frame, until
## the Wooden Fences upgrade (the Farmhouse's Farm tab) is bought.
func _wire_fences() -> void:
	print("\n[play-test 22] fences of stakes and wire, gates of old bed frames, until Wooden Fences is bought")
	var M := ModelsV2
	await _built_farm()
	var u := GameState.upgrade_defs.get(&"wood_fences") as UpgradeData
	t.check(u != null and u.max_level == 1 and String(u.tab) == "Farm" and GameState.upgrade_cost(u, 0) == 3000 and int(GameState.upgrade_materials(u, 0).get("plank", 0)) == 40,
		"Wooden Fences is one upgrade in the Farmhouse's Farm tab: $3000 and 40 planks")
	t.check(not Fence.wooden(), "a farm starts without it")
	var fences := (t._main as Node).find_children("*", "Fence", true, false)
	# (the footbridge's two rails are rails whatever the farm's fences are)
	var bridge := fences.filter(func(f: Fence) -> bool: return f.rails)
	fences = fences.filter(func(f: Fence) -> bool: return not f.rails)
	t.check(bridge.size() == 2 and bridge.all(func(f: Fence) -> bool: return f.get("_wooden") == true and f.global_position.x > 39.0), "the footbridge keeps its two wooden rails")
	var wire_ok := fences.size() >= 15
	var stakes := 0
	for f: Fence in fences:
		var parts: Array = f.parts(Fence.wooden())
		var wires := parts.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.WIRE)
		var rails := parts.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == Config.COL_WOOD)
		var own := parts.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.STAKE or (p["c"] as Color) == M.STAKE_D).size() / 2
		stakes += own
		wire_ok = wire_ok and wires.size() == 3 and rails.is_empty() and own == f.post_points().size() and f.get("_wooden") == false
		for w: Dictionary in wires:
			wire_ok = wire_ok and absf((w["size"] as Vector3).x - f.length) < 0.01 and (w["size"] as Vector3).y <= 0.02
	t.check(wire_ok, "%d fences are stakes (%d of them) and three wires each, with no rails" % [fences.size(), stakes])
	var f0 := fences[0] as Fence
	var body := f0.find_children("*", "StaticBody3D", true, false)
	t.check(body.size() == 1 and (body[0] as Node).is_in_group("wood_fences"), "they stop the farmer as before (and the bicycle still hops them)")
	# "fence wired should be way thinner": the wires are a mesh of their own, without the outline.
	var thin := 0
	for mi: MeshInstance3D in f0.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override == MeshKit.material("flat") and mi.get_aabb().size.y < 0.7:
			thin += 1
	t.check(thin == 1 and M.WIRE_THICK <= 0.02, "the wires are %.0f mm thick and drawn without an outline (it made bars of them)" % (M.WIRE_THICK * 1000.0))
	var gates := t.get_tree().get_nodes_in_group("zone_gates")
	var doors := t.get_tree().get_nodes_in_group("swing_doors")
	var somier: Array = M.somier(ZoneGate.SOMIER)
	var frame := somier.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.SOMIER).size()
	var mesh := somier.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.WIRE).size()
	var box := MeshKit.build(somier, "t_somier").get_aabb()
	t.check(frame >= 8 and mesh >= 12 and box.size.x > 3.0 and box.size.x < 3.3 and box.size.y > 0.7 and box.size.y < 1.0,
		"a gate is one bed frame on its side, as long as the gap: a frame of tube with its legs, a wire mesh (%.2f x %.2f m)" % [box.size.x, box.size.y])
	# "the mattress door should be one sheet": one frame on one post, not two leaves.
	var gates_ok := gates.size() >= 4 and doors.size() >= 2
	for g: ZoneGate in gates:
		var hung := 0
		for pv: Node in g.get("_pivots"):
			hung += pv.get_child_count()
		gates_ok = gates_ok and g.single() and hung == 1 and g.leaf_segments(1.0).size() == 1 and absf(g.reach() - ZoneGate.SOMIER) < 0.01 and g.hold() > ZoneGate.SOMIER
	for d: SwingDoor in doors:
		var hung := 0
		for pv: Node in d.get("_pivots"):
			hung += pv.get_child_count()
		gates_ok = gates_ok and d.single() and hung == 1 and d.hold() > d.somier_length() and absf(d.somier_length() - (d.width - 0.2)) < 0.12 \
			and d.leaf_parts(false).filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.SOMIER).size() >= 8
	t.check(gates_ok, "%d gates and %d yard doors hang one bed frame each, on one post" % [gates.size(), doors.size()])
	# Open, the frame crosses no fence (it reaches twice as far as a wooden leaf).
	var crossing: Array = []
	for g: ZoneGate in gates:
		for side: float in [1.0, -1.0]:
			for seg: Array in g.leaf_segments(side):
				var a: Vector3 = seg[0]
				var b: Vector3 = seg[1]
				for k in range(3, 11):
					var at := a.lerp(b, k / 10.0)
					var hit := _solid_at(at, 0.04, g)
					if hit != "" and not crossing.has(String(g.name) + ": " + hit):
						crossing.append(String(g.name) + ": " + hit)
	t.check(crossing.is_empty(), "pushed open either way, no gate's frame stands in a fence or a wall%s" % ("" if crossing.is_empty() else " (" + ", ".join(crossing) + ")"))
	# Buying the upgrade.
	GameState.money = 3000
	t.check(not GameState.can_buy_upgrade(u), "money alone does not buy it: it takes planks")
	# (the planks are waived here, as in god mode: what is checked is what the upgrade does)
	GameState.settings["god_mode"] = true
	var bought := GameState.buy_upgrade(&"wood_fences")
	GameState.settings["god_mode"] = false
	await t._sim(0.3)
	var wood_ok := bought and Fence.wooden()
	for f: Fence in fences:
		var parts: Array = f.parts(Fence.wooden())
		wood_ok = wood_ok and f.get("_wooden") == true and parts.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == Config.COL_WOOD).size() == 2 \
			and parts.filter(func(p: Dictionary) -> bool: return (p["c"] as Color) == M.WIRE).is_empty()
	for g: ZoneGate in gates:
		wood_ok = wood_ok and int(g.get("_gate_wood")) == 1 and not g.single() and g.leaf_segments(1.0).size() == 2 and absf(g.hold() - ZoneGate.HOLD) < 0.001
	for d: SwingDoor in doors:
		wood_ok = wood_ok and int(d.get("_leaves_wood")) == 1 and not d.single()
	t.check(wood_ok, "bought, every fence is posts and two rails again and every gate a wooden one")
	t.check(not GameState.can_buy_upgrade(u) and GameState.get_upgrade_level(&"wood_fences") == 1, "it is bought once")
	await t._fresh(1.0)
	var again := (t._main as Node).find_children("*", "Fence", true, false)
	t.check(not Fence.wooden() and again.size() > 0 and (again[0] as Fence).get("_wooden") == false, "a new farm starts with stakes and wire again")


## Play-test 22: "The first versions of the buildings should have 'uralita'
## roof but the latest should have the typical red-orange tiles of galicia".
## A building with versions (the Warehouse, the Workers Hut, the Stone Mill)
## has clay tiles at its last one; the Farmhouse as the Grand Farmhouse. The
## Old Barn, which has one version, keeps its uralita.
func _tiles() -> void:
	print("\n[play-test 22] uralita on a building's first versions, clay tiles on its last")
	var M := ModelsV2
	t.check(M.TILE.h < 0.07 and M.TILE.s > 0.6 and M.TILE.r > 0.75 and M.TILE.g > 0.3 and not M.is_sheet(M.TILE) and M.is_tile(M.TILE_D), "the tiles are red-orange (%s)" % M.TILE.to_html(false))
	await t._fresh(1.0)
	t._no_goal_pay()
	for id: StringName in [&"helper_hut", &"seed_hut", &"stone_mill", &"seeds_corn"]:
		if GameState.unlocks.has(id):
			GameState.unlock(id)
	await t._sim(0.5)
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	var shed := t._node("World/Buildings/SeedHut") as InteriorBuilding
	var roof_of := func(b: InteriorBuilding) -> String:
		var sheets := 0
		var tiles := 0
		for p: Dictionary in b.call("_roof_parts"):
			if M.is_sheet(p["c"]):
				sheets += 1
			elif M.is_tile(p["c"]):
				tiles += 1
		return "tiles" if tiles > 8 and sheets == 0 else ("sheets" if sheets > 8 and tiles == 0 else "%d sheets, %d tiles" % [sheets, tiles])
	var steps: Array = []
	var max_lvl: int = (GameState.upgrade_defs[&"seed_hut_build"] as UpgradeData).max_level
	for lvl in range(1, max_lvl + 1):
		GameState.upgrades["seed_hut_build"] = lvl
		GameState.set("_stat_cache", {})
		EventBus.upgrade_bought.emit(&"seed_hut_build", lvl)
		EventBus.pads_changed.emit()
		await t._sim(0.3)
		await t._lapse_end()
		steps.append(roof_of.call(shed))
	t.check(steps.size() == 3 and steps[0] == "sheets" and steps[1] == "sheets" and steps[2] == "tiles", "the Warehouse: old sheets mended, new sheets built, tiles at its last version (%s)" % ", ".join(steps))
	var hut_max: int = (GameState.upgrade_defs[&"bigger_hut"] as UpgradeData).max_level
	GameState.upgrades["bigger_hut"] = BuildingLook.BUILT_AT
	GameState.set("_stat_cache", {})
	EventBus.upgrade_bought.emit(&"bigger_hut", BuildingLook.BUILT_AT)
	await t._sim(0.3)
	await t._lapse_end()
	var hut_built: String = roof_of.call(hut)
	GameState.upgrades["bigger_hut"] = hut_max
	GameState.set("_stat_cache", {})
	EventBus.upgrade_bought.emit(&"bigger_hut", hut_max)
	await t._sim(0.3)
	await t._lapse_end()
	t.check(hut_built == "sheets" and roof_of.call(hut) == "tiles", "the Workers Hut: %s when built, %s at its last version" % [hut_built, roof_of.call(hut)])
	# A workshop that is a model: the Stone Mill.
	var count := func(parts: Array) -> Vector2i:
		var n := Vector2i.ZERO
		for p: Dictionary in parts:
			if M.is_sheet(p["c"]):
				n.x += 1
			elif M.is_tile(p["c"]):
				n.y += 1
		return n
	var built: Vector2i = count.call(BuildingLook.parts_of("water_mill", BuildingLook.BUILT))
	var fine: Vector2i = count.call(BuildingLook.parts_of("water_mill", BuildingLook.FINE))
	var mended: Vector2i = count.call(BuildingLook.parts_of("water_mill", BuildingLook.PATCHED))
	t.check(built.x > 4 and built.y == 0 and fine.y == built.x and fine.x == 0 and mended.y == 0, "the Stone Mill: %d sheets built, the same %d parts in tiles at its last version" % [built.x, fine.y])
	# The Farmhouse: uralita until it is the Grand Farmhouse.
	GameState.complete_restoration(&"farmhouse")
	for id: StringName in [&"house_kitchen", &"house_bakehouse", &"house_caldo_room"]:
		GameState.unlock(id)
	await t._sim(0.6)
	await t._lapse_end()
	var rooms: Array = []
	for b: Node in t.get_tree().get_nodes_in_group("interiors"):
		if (b as InteriorBuilding).style == "farmhouse" and (b as InteriorBuilding).is_standing():
			rooms.append(b)
	var before: Array = rooms.map(func(b: InteriorBuilding) -> String: return roof_of.call(b))
	for id: StringName in [&"farmhouse_porch", &"farmhouse_kitchen"]:
		GameState.unlock(id)
	await t._sim(0.6)
	await t._lapse_end()
	var mid: Array = rooms.map(func(b: InteriorBuilding) -> String: return roof_of.call(b))
	GameState.unlock(&"farmhouse_grand")
	await t._sim(0.8)
	await t._lapse_end()
	var after: Array = rooms.map(func(b: InteriorBuilding) -> String: return roof_of.call(b))
	t.check(rooms.size() == 4 and before.all(func(x: String) -> bool: return x == "sheets") and mid.all(func(x: String) -> bool: return x == "sheets"),
		"the Farmhouse's %d rooms have sheets when it is restored, and with its porch and pantry (%s)" % [rooms.size(), ", ".join(mid)])
	t.check(InteriorBuilding.house_tiled() and after.all(func(x: String) -> bool: return x == "tiles"), "the Grand Farmhouse has tiles on all of them (%s)" % ", ".join(after))
	# The Old Barn has one version.
	GameState.complete_restoration(&"sawmill")
	GameState.complete_restoration(&"old_barn")
	await t._sim(0.6)
	await t._lapse_end()
	var barn := t._node("World/Buildings/Barn") as InteriorBuilding
	t.check(barn.is_standing() and roof_of.call(barn) == "sheets", "the Old Barn keeps its uralita")

