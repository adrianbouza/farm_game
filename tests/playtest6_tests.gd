extends RefCounted
## Play-test 6: the Bakery's recipes are its upgrades, the seed counters move
## to their own Seed Hut, the Workers Hut is built on a pad and rebuilt bigger,
## the market hall has a glass roof, the Farmhouse grows from a stone cottage
## into an L (Kitchen, then Bakehouse), stone walls are irregular and mossy,
## and the version 11 save migration.
## Called by tests/v5_tests.gd (also with --v5); `--p6` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _recipes()
	await _seed_hut()
	await _workers_hut()
	await _glass_roof()
	await _farmhouse()
	await _rubble()
	await _migration()


func _set_upgrade(id: StringName, level: int) -> void:
	GameState.upgrades[id] = level
	GameState.set("_stat_cache", {})
	EventBus.upgrade_bought.emit(id, level)


func _recipes() -> void:
	print("\n[play-test 6] the Bakery's recipes are bought at the Bakery")
	await t._fresh(1.0)
	t.check(not GameState.unlocks.has(&"bakery_empanada") and not GameState.unlocks.has(&"bakery_cake"), "no recipe pads any more")
	var empanada: UpgradeData = GameState.upgrade_defs.get(&"empanada_recipe")
	var cake: UpgradeData = GameState.upgrade_defs.get(&"cake_recipe")
	t.check(empanada != null and cake != null and empanada.tab == "Bakery" and cake.tab == "Bakery" and empanada.max_level == 1 and cake.max_level == 1,
		"the empanada and cake recipes are one-level upgrades on the Bakery's tab")
	t.check((GameState.unlocks[&"empanada_shelf"] as UnlockData).requires_upgrade.has("empanada_recipe")
		and (GameState.unlocks[&"cake_shelf"] as UnlockData).requires_upgrade.has("cake_recipe"), "each shelf waits for its recipe")
	for id: StringName in [&"seeds_potato", &"house_bakehouse", &"bakery"]:
		GameState.unlock(id)
	await t._sim(0.3)
	var oven := t._node("World/Buildings/Bakery") as ProcessingBuilding
	t.check(oven.recipe_active(0) and not oven.recipe_active(1) and not oven.recipe_active(2) and not (oven.outputs[&"empanada"] as Node3D).visible,
		"a new Bakery bakes bread only")
	t.check(GameState.upgrade_available(empanada) and not GameState.upgrade_available(cake), "the empanada recipe is on sale; the cake waits for the hens and the cows")
	_set_upgrade(&"empanada_recipe", 1)
	await t._sim(0.2)
	t.check(oven.recipe_active(1) and (oven.outputs[&"empanada"] as Node3D).visible and (oven.trays[&"potato"] as Node3D).visible,
		"with the recipe learnt the empanada's tray and table appear")
	GameState.unlock(&"chicken_pen")
	GameState.unlock(&"cow_pen")
	t.check(GameState.upgrade_available(cake), "with hens and cows the cake recipe is on sale")
	t.check(GameState.goals.any(func(g: GoalData) -> bool: return g.kind == &"upgrade" and g.target == &"cake_recipe"), "the Farm Journal asks for the cake recipe")


func _seed_hut() -> void:
	print("\n[play-test 6] the Seed Hut")
	await t._fresh(1.0)
	var hut := t._node("World/Buildings/SeedHut") as InteriorBuilding
	t.check(hut != null and hut.is_visible_in_tree() and hut.style == "seed_shed", "the Seed Hut stands from the start, a building to walk into")
	var n := 0
	for stall: SeedStall in t.get_tree().get_nodes_in_group("seed_stalls"):
		if hut.contains(stall.global_position) and hut.is_ancestor_of(stall):
			n += 1
	t.check(n == GameState.crops.size(), "it holds a counter for every crop (%d)" % n)
	var grass := t._node("World/Gather/TallGrass") as Node3D
	var mill := t._node("World/Sites/SiteWindmill") as Node3D
	var east := true
	for p: Vector2 in (grass.get("points") as PackedVector2Array):
		east = east and grass.to_global(Vector3(p.x, 0, p.y)).x > mill.global_position.x
	t.check(hut.global_position.x < mill.global_position.x and east,
		"it stands where the western tall grass was; the grass east of the Cruceiro stays")
	var clear := true
	var pts: PackedVector2Array = grass.get("points")
	for p: Vector2 in pts:
		clear = clear and not hut.contains(grass.to_global(Vector3(p.x, 0, p.y)))
	t.check(clear, "no tall grass grows inside it")
	t.check(is_equal_approx(StageBuilding.HALL_W, -12.4), "the market hall is back to its own size (no seed corner)")
	t._teleport(hut.global_position + Vector3(0, 0, 0.5))
	await t._sim(0.6)
	t.check(hut.roof_hidden(), "inside, its roof fades")


func _workers_hut() -> void:
	print("\n[play-test 6] the Workers Hut is built on a pad and rebuilt bigger")
	await t._fresh(1.0)
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	var pad := t._node("World/Pads/Pad_helper_hut") as Node3D
	t.check(not hut.is_visible_in_tree() and hut.contains(pad.global_position), "at first only its pad lies where the cabin will stand")
	t._teleport(pad.global_position)
	await t._sim(0.3)
	GameState.unlock(&"helper_hut")
	await t._sim(0.8)
	var player: Player = t._player
	t.check(not hut.contains(player.global_position) and player.global_position.z > hut.global_position.z,
		"the farmer who paid on the pad steps out of the cabin's door (not walled in among the beds)")
	var south := hut.position.z + hut.size.y * 0.5
	t.check(hut.is_visible_in_tree() and hut.grow_tier() == 0 and hut.size.x < 6.0, "it is built as a small cabin (%.1f x %.1f m)" % [hut.size.x, hut.size.y])
	var sizes: Array = [hut.size]
	var ok := hut.beds() == GameState.worker_slots()
	var still := true
	for lv in range(1, 8):
		_set_upgrade(&"bigger_hut", lv)
		await t._sim(0.15)
		ok = ok and hut.beds() == GameState.worker_slots()
		still = still and absf(hut.position.z + hut.size.y * 0.5 - south) < 0.01
		if not sizes.has(hut.size):
			sizes.append(hut.size)
	t.check(sizes.size() == 4, "Bigger Hut rebuilds it three times: %s" % str(sizes))
	var grew := true
	for i in range(1, sizes.size()):
		grew = grew and (sizes[i] as Vector2).x > (sizes[i - 1] as Vector2).x and (sizes[i] as Vector2).y >= (sizes[i - 1] as Vector2).y
	t.check(grew, "every rebuild is bigger")
	t.check(ok, "there is a bed for every worker at every level (%d at the end)" % hut.beds())
	t.check(still, "its front wall and door stay where they were")
	# At its biggest it stands clear of everything around it.
	await t._sim(0.2)
	var space := hut.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(hut.size.x + 0.6, 1.0, hut.size.y + 0.6)
	q.shape = box
	q.transform = Transform3D(Basis(), hut.global_position + Vector3(0, 0.8, 0))
	q.collision_mask = 1
	var hits: Array = []
	for hit: Dictionary in space.intersect_shape(q, 16):
		var col := hit["collider"] as Node
		if col != null and not hut.is_ancestor_of(col):
			hits.append(String(col.get_path()))
	t.check(hits.is_empty(), "the Bunkhouse stands clear of fences and buildings %s" % str(hits))
	# Walkers go round it: the bake waits for the walls to rise.
	await t._sim(1.2)
	var map := hut.get_world_3d().navigation_map
	var west := hut.to_global(Vector3(-hut.size.x * 0.5 - 1.5, 0, 0))
	var east := hut.to_global(Vector3(hut.size.x * 0.5 + 1.5, 0, 0))
	var through := false
	var path := NavigationServer3D.map_get_path(map, west, east, true)
	for i in range(1, path.size()):
		for k in 10:
			through = through or hut.contains(path[i - 1].lerp(path[i], k / 10.0))
	t.check(not through, "paths past the rebuilt hut go round it, not through its walls")
	var info: Dictionary = hut.call("_info")
	var named := false
	for r: Dictionary in info["rows"]:
		named = named or (r["label"] == "Building" and r["value"] == hut.grow_name())
	t.check(named and hut.grow_name() == "Bunkhouse", "its card names the building it is now")


func _glass_roof() -> void:
	print("\n[play-test 6] the market hall's glass roof")
	var glass := 0
	var glints := 0
	for part: Dictionary in StageBuilding.roof_parts(3):
		if (part["c"] as Color).is_equal_approx(StageBuilding.GLASS_PANE):
			glass += 1
		elif (part["c"] as Color).is_equal_approx(StageBuilding.GLINT):
			glints += 1
	t.check(glass >= 2 and glints > 4, "the hall's roof is glazed: glass on both slopes, catching the light (%d glints)" % glints)


func _farmhouse() -> void:
	print("\n[play-test 6] the Farmhouse grows from a cottage into an L")
	await t._fresh(1.0)
	var cottage := t._node("World/Buildings/Farmhouse") as InteriorBuilding
	var kitchen := t._node("World/Buildings/FarmhouseKitchen") as InteriorBuilding
	var bake := t._node("World/Buildings/Bakehouse") as InteriorBuilding
	t.check(cottage.is_visible_in_tree() and cottage.room == "loom" and cottage.size.x * cottage.size.y < 60.0,
		"the farm starts with a small stone cottage (%.0f m²): the Loom's room since play-test 7" % (cottage.size.x * cottage.size.y))
	t.check(not kitchen.is_visible_in_tree() and not bake.is_visible_in_tree(), "the Kitchen and the Bakehouse are not built yet")
	var pre := func(id: StringName) -> Array: return Array((GameState.unlocks[id] as UnlockData).prerequisites)
	t.check(pre.call(&"sauce_kitchen").has(&"house_kitchen") and pre.call(&"bakery").has(&"house_bakehouse"),
		"the Sauce Kitchen needs the Farmhouse Kitchen first, the Bakery the Bakehouse")
	t.check(pre.call(&"house_kitchen").has(&"seeds_tomato") and pre.call(&"house_bakehouse").has(&"seeds_potato"), "each wing comes with its crop")
	# The wing's pad is its own ground.
	var kpad := t._node("World/Pads/Pad_house_kitchen") as Node3D
	t.check(kitchen.contains(kpad.global_position), "the Kitchen's pad lies where it will stand")
	for id: StringName in [&"seeds_tomato", &"house_kitchen", &"seeds_potato", &"house_bakehouse"]:
		GameState.unlock(id)
	await t._sim(1.0)
	t.check(kitchen.is_visible_in_tree() and bake.is_visible_in_tree(), "built, the wings rise")
	var c := cottage.global_position
	var k := kitchen.global_position
	var b := bake.global_position
	var l_shape := absf(k.x - c.x) < 0.05 and k.z > c.z + cottage.size.y * 0.5 and absf(b.z - c.z) < 0.05 and b.x > c.x + cottage.size.x * 0.5
	t.check(l_shape, "the Kitchen is south of the cottage and the Bakehouse east of it: an L")
	var stone := true
	for ib: InteriorBuilding in [cottage, kitchen, bake]:
		stone = stone and ib.style == "farmhouse" and ib.link == &"farmhouse"
	t.check(stone, "all three are the Farmhouse's stone")
	# One house: inside any wing, every roof of the house fades.
	t._teleport(kitchen.global_position + Vector3(-2.6, 0, -1.6))
	await t._sim(0.8)
	t.check(kitchen.roof_hidden() and cottage.roof_hidden() and bake.roof_hidden(), "inside the Kitchen the whole house opens up")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.8)
	t.check(not kitchen.roof_hidden() and not cottage.roof_hidden(), "outside the roofs come back")
	# The doors line up: the cottage's south door opens into the Kitchen.
	var door := cottage.to_global(Vector3(cottage.door_x, 0, cottage.size.y * 0.5 + 0.6))
	t.check(kitchen.contains(door), "the cottage's door opens into the Kitchen")


func _rubble() -> void:
	print("\n[play-test 6] stone walls: irregular stones and moss")
	var parts := Rubble.face(true, 0.0, 6.0, 0.0, 0.0, 2.4, 5)
	var heights := {}
	var moss := 0
	for p: Dictionary in parts:
		var col: Color = p["c"]
		if Rubble.MOSS.any(func(m: Color) -> bool: return m.is_equal_approx(col)):
			moss += 1
		else:
			heights[snappedf((p["size"] as Vector3).y, 0.01)] = true
	t.check(heights.size() > 12, "the stones come in many sizes (%d heights), with no courses" % heights.size())
	t.check(moss > 6, "moss grows on the wall (%d tufts)" % moss)


func _migration() -> void:
	print("\n[play-test 6] version 10 saves")
	var data := {"version": 10, "money": 100, "hearts": 0,
		"unlocked": ["block_2", "seeds_tomato", "sauce_kitchen", "seeds_potato", "bakery", "bakery_empanada"],
		"partial_payments": {"bakery_cake": 700},
		"upgrades": {"bigger_hut": 4}, "goals_done": ["unlock_bakery_cake"], "flags": {}}
	var out := SaveManager.migrate(data)
	var owned: Array = out["unlocked"]
	var ups: Dictionary = out["upgrades"]
	t.check(int(out["version"]) == Config.SAVE_VERSION and Config.SAVE_VERSION >= 11, "a version 10 save becomes version 11 or later")
	t.check(not owned.has("bakery_empanada") and int(ups.get("empanada_recipe", 0)) == 1 and not ups.has("cake_recipe"), "a learnt empanada recipe becomes the Bakery's upgrade")
	t.check(int(out["money"]) == 800 and not (out["partial_payments"] as Dictionary).has("bakery_cake"), "what was paid on the cake pad is paid back")
	t.check(owned.has("house_kitchen") and owned.has("house_bakehouse"), "a farm with the range and the oven has the wings they stand in")
	t.check((out["goals_done"] as Array).has("upgrade_cake_recipe"), "the journal's cake goal keeps its tick")
	t.check(int(ups.get("bigger_hut", 0)) == 4, "the Workers Hut keeps its level (and its size follows it)")
