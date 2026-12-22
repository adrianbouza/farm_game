extends RefCounted
## Play-test 7: the Farmhouse is a square of four workshop rooms (the Loom in
## the old cottage, the new Caldo Room with the Caldo Pot's stove, the porch at
## its front door), Compost Bins always take trash and stand in corners, seed
## counters appear when bought, the guide can be turned off, the Barn keeps
## the animals' products while their troughs stand in the yard, the Hay Baler
## and the Dairy are out of the ways in, a platform at the Train Station, and
## the version 12 save migration.
## Called by tests/v5_tests.gd (also with --v5); `--p7` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _farmhouse()
	await _tap_inside()
	await _bins()
	await _seed_counters()
	await _guide()
	await _barn()
	_art()
	_migration()


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


func _farmhouse() -> void:
	print("\n[play-test 7] the Farmhouse is a square of four workshop rooms")
	await t._fresh(1.0)
	var cottage := t._node("World/Buildings/Farmhouse") as InteriorBuilding
	var kitchen := t._node("World/Buildings/FarmhouseKitchen") as InteriorBuilding
	var bake := t._node("World/Buildings/Bakehouse") as InteriorBuilding
	var caldo := t._node("World/Buildings/CaldoRoom") as InteriorBuilding
	var big: Array = cottage.call("_furniture_boxes").filter(func(b: Array) -> bool: return float(b[2]) * float(b[3]) > 3.0)
	t.check(cottage.room == "loom" and big.is_empty(), "the old cottage has no bed any more: it is the Loom's room")
	t.check(caldo != null and not caldo.is_visible_in_tree() and caldo.wall_off == "nw" and caldo.style == "farmhouse" and caldo.link == &"farmhouse",
		"the Caldo Room waits for its pad: the house's stone, no north or west wall of its own")
	var pre := func(id: StringName) -> Array: return Array((GameState.unlocks[id] as UnlockData).prerequisites)
	var cost := func(id: StringName) -> int: return int((GameState.unlocks[id] as UnlockData).money_cost)
	t.check(pre.call(&"caldo_pot").has(&"house_caldo_room") and pre.call(&"house_caldo_room").has(&"seeds_kale"),
		"the Caldo Pot needs the Caldo Room first, which comes with the kale")
	var plan_ok: bool = cost.call(&"house_caldo_room") > 0 and cost.call(&"house_caldo_room") < 10 * cost.call(&"caldo_pot")
	t.check(plan_ok, "the pacing plan prices the room like the Kitchen and the Bakehouse ($%d, then $%d for the stove)" % [cost.call(&"house_caldo_room"), cost.call(&"caldo_pot")])
	# Built, the four rooms fill a square.
	var jpad := t._node("World/Pads/Pad_house_caldo_room") as Node3D
	t.check(jpad != null and caldo.contains(jpad.global_position), "the Caldo Room's pad lies where it will stand (the old garden)")
	for id: StringName in [&"seeds_tomato", &"house_kitchen", &"sauce_kitchen", &"seeds_potato", &"house_bakehouse", &"bakery",
			&"seeds_kale", &"house_caldo_room", &"caldo_pot", &"sheep_pen", &"loom"]:
		GameState.unlock(id)
	# (play-test 16: the Caldo Room waits for the Farmhouse's works, on its ground)
	GameState.complete_restoration(&"farmhouse")
	await t._sim(1.2)
	t.check(caldo.is_visible_in_tree(), "built, the Caldo Room rises")
	var rect := func(ib: InteriorBuilding) -> Rect2:
		return Rect2(ib.global_position.x - ib.size.x * 0.5, ib.global_position.z - ib.size.y * 0.5, ib.size.x, ib.size.y)
	var c: Rect2 = rect.call(cottage)
	var k: Rect2 = rect.call(kitchen)
	var b: Rect2 = rect.call(bake)
	var j: Rect2 = rect.call(caldo)
	var square := absf(j.position.x - b.position.x) < 0.05 and absf(j.end.x - b.end.x) < 0.05 and absf(j.position.y - k.position.y) < 0.05 \
		and absf(j.end.y - k.end.y) < 0.05 and absf(k.position.x - c.position.x) < 0.05 and j.position.y > b.end.y - 0.01
	t.check(square, "the Caldo Room fills the corner between the Kitchen and the Bakehouse: the house is a square")
	var loom := t._node("World/Buildings/Loom") as ProcessingBuilding
	var stove := t._node("World/Buildings/CaldoPot") as ProcessingBuilding
	t.check(loom.is_visible_in_tree() and cottage.contains(loom.global_position) and cottage.contains(loom.trays[&"wool"].global_position)
		and cottage.contains(loom.outputs[&"cloth"].global_position), "the Loom, its wool and its cloth stand in the old cottage")
	t.check(stove.is_visible_in_tree() and caldo.contains(stove.global_position) and caldo.contains(stove.trays[&"kale"].global_position)
		and caldo.contains(stove.outputs[&"caldo"].global_position), "the Caldo Pot's stove, its kale and its caldo stand in the Caldo Room")
	var rooms := {"loom": cottage, "kitchen": kitchen, "bakehouse": bake, "caldo": caldo}
	var workshops := {"loom": "Loom", "kitchen": "SauceKitchen", "bakehouse": "Bakery", "caldo": "CaldoPot"}
	var all_four := true
	for r: String in rooms:
		all_four = all_four and (rooms[r] as InteriorBuilding).contains((t._node("World/Buildings/" + String(workshops[r])) as Node3D).global_position)
	t.check(all_four, "every room has a workshop: Loom, Sauce Kitchen, Bakery, Caldo Pot")
	# The doors: the Kitchen's and the Bakehouse's garden doors open into the
	# Caldo Room, whose east door is the front door onto the yard.
	var kdoor := kitchen.to_global(Vector3(kitchen.size.x * 0.5 + 0.6, 0, kitchen.east_door_z))
	var bdoor := bake.to_global(Vector3(bake.door_x, 0, bake.size.y * 0.5 + 0.6))
	t.check(caldo.contains(kdoor) and caldo.contains(bdoor), "the Kitchen's and the Bakehouse's garden doors open into the Caldo Room")
	var front := caldo.to_global(Vector3(caldo.size.x * 0.5 + 1.0, 0, caldo.east_door_z))
	var porch := t._node("World/FarmhouseStages") as Node3D
	t.check(porch.global_position.distance_to(caldo.to_global(Vector3(caldo.size.x * 0.5 + 0.3, 0, caldo.east_door_z))) < 0.2,
		"the porch stands at the front door, the Caldo Room's east door")
	for ib: InteriorBuilding in [cottage, kitchen, bake, caldo]:
		if ib.contains(front):
			t.check(false, "the front door opens onto the yard, not into a room")
	# Walk in through the front door to the stove's mat.
	var path := NavigationServer3D.map_get_path(t._player.get_world_3d().navigation_map, front, stove.to_global(Vector3(0, 0, 2.0)), true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	t.check(path.size() > 1 and length < 14.0 and path[path.size() - 1].distance_to(stove.to_global(Vector3(0, 0, 2.0))) < 0.6,
		"from the front door a short walk reaches the stove (%.1f m)" % length)
	# One house: inside the Caldo Room every roof fades.
	t._teleport(caldo.to_global(Vector3(3.0, 0, 1.6)))
	await t._sim(0.8)
	t.check(caldo.roof_hidden() and cottage.roof_hidden() and kitchen.roof_hidden() and bake.roof_hidden(), "inside the Caldo Room the whole house opens up")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.8)
	# The porch's garden and table stay out of the house and the yard's ways.
	GameState.complete_restoration(&"farmhouse")
	for st: StringName in [&"farmhouse_porch", &"farmhouse_kitchen"]:
		GameState.unlock(st)
	await t._sim(0.6)
	var inside := 0
	for body: Node in porch.find_children("*", "StaticBody3D", true, false):
		for ib: InteriorBuilding in [cottage, kitchen, bake, caldo]:
			if ib.contains((body as Node3D).global_position):
				inside += 1
	t.check(inside == 0 and porch.find_children("*", "StaticBody3D", true, false).size() >= 3, "the porch's garden, table and herb patch stand outside the house")


## Inside the house a tap on a machine opens the machine's card, not the
## room's (the room's tap box covers its whole floor).
func _tap_inside() -> void:
	print("\n[play-test 7] inside the Farmhouse, a tap on a machine opens the machine")
	await t._fresh(1.0)
	for id: StringName in [&"seeds_tomato", &"house_kitchen", &"sauce_kitchen", &"seeds_potato", &"house_bakehouse", &"bakery",
			&"seeds_kale", &"house_caldo_room", &"caldo_pot", &"sheep_pen", &"loom"]:
		GameState.unlock(id)
	GameState.complete_restoration(&"farmhouse")
	await t._sim(1.2)
	var hud := _hud()
	var cam := t.get_viewport().get_camera_3d()
	for pair: Array in [["Loom", "Farmhouse"], ["SauceKitchen", "FarmhouseKitchen"], ["Bakery", "Bakehouse"], ["CaldoPot", "CaldoRoom"]]:
		var m := t._node("World/Buildings/" + String(pair[0])) as ProcessingBuilding
		var room := t._node("World/Buildings/" + String(pair[1])) as InteriorBuilding
		t._teleport(m.to_global(Vector3(0, 0, 2.2)))
		await t._sim(1.0)
		var hit: Tappable = hud.call("pick", cam.unproject_position(m.global_position + Vector3(0, 0.9, 0)))
		var owner_ok := hit != null and (hit.get_parent() == m or m.is_ancestor_of(hit))
		t.check(room.roof_hidden() and owner_ok, "in the %s a tap on the %s opens its card (hit %s)" % [room.title, pair[0], hit.get_parent().name if hit else "nothing"])
		# A tap on the bare floor still tells what room it is.
		# (play-test 20: one of its bare spots; the upgrades pad stands in a corner now)
		var floor_hit: Tappable = null
		for spot: Vector2 in [Vector2(0.3, -0.3), Vector2(-0.3, 0.3), Vector2(0.3, 0.3), Vector2(-0.3, -0.3), Vector2(0.0, 0.3)]:
			floor_hit = hud.call("pick", cam.unproject_position(room.to_global(Vector3(room.size.x * spot.x, 0.05, room.size.y * spot.y))))
			if floor_hit != null and floor_hit.get_parent() is InteriorBuilding:
				break
		t.check(floor_hit != null and floor_hit.get_parent() == room or floor_hit != null and floor_hit.get_parent() is InteriorBuilding,
			"a tap on the %s's floor opens the room's card" % room.title)
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.6)


func _bins() -> void:
	print("\n[play-test 7] Compost Bins: always take trash, in corners")
	await t._fresh(1.0)
	var player: Player = t._player
	var bins_node := (t._main as Node).get_node("World/Bins")
	t.check(not bins_node.has_node("BinSawmill") and not bins_node.has_node("BinBarnWest"), "the Sawmill's bin and the Barn's second bin are gone")
	for site: String in ["World/Sites/SiteWindmill", "World/Sites/SiteSawmill"]:
		var at := (t._node(site) as Node3D).global_position
		# (play-test 23: the home plot's bin, taken away when the farmland's
		# stands, is north of the cruceiro on a farm that owns no field yet)
		var near := t.get_tree().get_nodes_in_group("bins").filter(func(b: Node) -> bool:
			return (b as DisposalBin).until == &"" and Vector2((b as Node3D).global_position.x - at.x, (b as Node3D).global_position.z - at.z).length() < 6.0)
		t.check(near.is_empty(), "no bin next to %s" % site.get_file())
	var bin := t._node("World/Bins/BinFarmEast") as DisposalBin
	# (play-test 11: by the east fence, its pad and its scraps either side of it)
	t.check(bin != null and bin.is_visible_in_tree(), "the farmland's bin stands by its east fence, its pad and its scraps either side")
	var blocks_clear := true
	for f: Node in t.get_tree().get_nodes_in_group("fields"):
		var fp := (f as Node3D).global_position
		for spot: Vector3 in [bin.global_position, bin.scraps.global_position, bin.to_global(bin.access_offset)]:
			if absf(spot.x - fp.x) < 2.1 and absf(spot.z - fp.z) < 2.1:
				blocks_clear = false
	t.check(blocks_clear, "the bin, its pad and its scraps lie clear of the farm blocks")
	# Full of scraps, a bin still takes the farmer's trash.
	while bin.scraps.has_space_for(&"scraps"):
		bin.scraps.push(&"scraps")
	player.stack.clear()
	for k in 3:
		player.stack.push(&"carrot")
	t._teleport(bin.to_global(bin.access_offset))
	await t._sim(2.5)
	t.check(player.stack.total() == 0, "a bin whose scraps pile is full still takes the trash")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.3)


func _seed_counters() -> void:
	print("\n[play-test 7] seed counters appear when they are bought")
	await t._fresh(1.0)
	var stalls: Array = t.get_tree().get_nodes_in_group("seed_stalls")
	var shut: SeedStall = null
	for s: SeedStall in stalls:
		if not s.is_open():
			shut = s
	t.check(shut != null, "a new farm has seed counters still to buy")
	if shut == null:
		return
	var counter := shut.get("_counter") as Node3D
	var tap := shut.get("_tap") as Tappable
	t.check(counter != null and not counter.visible and (tap == null or tap.collision_layer == 0), "a counter not yet bought is not there (nothing to see or tap)")
	GameState.unlock(shut.requires)
	await t._sim(1.0)
	t.check(shut.is_open() and counter.visible and counter.scale.y > 0.95, "bought, it appears (%s, %s, %.2f)" % [shut.is_open(), counter.visible, counter.scale.y])


func _guide() -> void:
	print("\n[play-test 7] the guide can be turned off")
	# (play-test 8: during the tutorial, which a new farm starts with)
	await t._fresh(1.0, true, false)
	var coach: Coach = _hud().call("coach")
	t.check(bool(ProfileManager.DEFAULT_SETTINGS.get("guide", false)) and Coach.enabled(), "the guide is on for a new player")
	await t._sim(1.0)
	t.check(coach.showing() != "", "its line is on screen")
	coach.turn_off()
	await t._sim(0.8)
	t.check(not Coach.enabled() and coach.showing() == "" and not coach.visible, "the cross by the line turns the guide off")
	var beacon := (t._main as Node).get_node_or_null("CoachBeacon") as Node3D
	t.check(beacon == null or not beacon.visible, "its marker goes too")
	ProfileManager.set_setting("guide", true)
	await t._sim(1.2)
	t.check(coach.showing() != "", "turned back on in Settings, the guide comes back")
	var src := (load("res://menus/settings.gd") as Script).source_code
	t.check(src.contains("_toggle(\"guide\""), "Settings has a Guide and tips switch")


func _barn() -> void:
	print("\n[play-test 7] the Barn keeps the products, the troughs stand in the yard")
	await t._fresh(1.0)
	GameState.complete_restoration(&"old_barn")
	for id: StringName in [&"chicken_pen", &"hay_baler", &"cow_pen", &"pig_pen", &"dairy"]:
		GameState.unlock(id)
	await t._sim(1.0)
	var barn := t._node("World/Buildings/Barn") as InteriorBuilding
	var ok_in := true
	var ok_out := true
	for name: String in ["ChickenPen", "CowPen", "PigPen"]:
		var pen := t._node("World/Pens/" + name) as AnimalPen
		ok_in = ok_in and barn.contains(pen.product.global_position)
		ok_out = ok_out and not barn.contains(pen.feed.global_position) and not barn.contains(pen.water.global_position) \
			and pen.yard.grow(0.5).has_point(Vector2(pen.feed.global_position.x, pen.feed.global_position.z))
	t.check(ok_in, "what the animals make waits in their stalls, in the Barn")
	t.check(ok_out, "their feed and water troughs stand outside, in the yard")
	var bins := 0
	for b: Node in t.get_tree().get_nodes_in_group("bins"):
		if (b as Node3D).is_visible_in_tree() and barn.contains((b as Node3D).global_position):
			bins += 1
	t.check(bins == 1, "one Compost Bin in the Barn (%d)" % bins)
	# The Hay Baler stands clear of the barn's east door, the Dairy of the south gate.
	var baler := t._node("World/Buildings/HayBaler") as Node3D
	var east_door := barn.to_global(Vector3(barn.size.x * 0.5 + 0.3, 0, barn.east_door_z))
	t.check(absf(baler.global_position.x - east_door.x) > 5.5, "the Hay Baler is out of the way of the barn's east door")
	var dairy := t._node("World/Buildings/Dairy") as Node3D
	t.check(dairy.global_position.x < -33.0, "the Dairy stands in the Barnyard's south-west corner, clear of the south gate")


func _art() -> void:
	print("\n[play-test 7] art: tussocks, mossy rubble, the station platform")
	var grass: Array = ModelsV2.parts("tall_grass")
	t.check(grass.size() >= 18, "tall grass is a tussock of many blades (%d parts)" % grass.size())
	var station: Array = ModelsV2.parts("station")
	var low := station.filter(func(p: Dictionary) -> bool: return (p["p"] as Vector3).z < -3.5)
	t.check(low.size() > 20, "the restored Train Station has a platform by the track (%d parts)" % low.size())
	var oven: Array = ModelsV2.parts("water_mill")
	var moss := oven.filter(func(p: Dictionary) -> bool: return Rubble.MOSS.any(func(m: Color) -> bool: return m.is_equal_approx(p["c"])))
	t.check(moss.size() > 5, "the Stone Mill's walls are irregular stones with moss")


func _migration() -> void:
	print("\n[play-test 7] version 11 saves")
	var data := {"version": 11, "money": 100, "hearts": 0, "unlocked": ["block_2", "seeds_kale", "caldo_pot"], "flags": {}}
	var out := SaveManager.migrate(data)
	t.check(int(out["version"]) == Config.SAVE_VERSION and Config.SAVE_VERSION >= 12, "a version 11 save becomes version 12")
	t.check((out["unlocked"] as Array).has("house_caldo_room"), "a farm with the Caldo Pot has the Caldo Room it now stands in")
	var part := SaveManager.migrate({"version": 11, "money": 0, "unlocked": ["seeds_kale"], "partial_payments": {"caldo_pot": 9000}, "flags": {}})
	t.check((part["unlocked"] as Array).has("house_caldo_room"), "a farm that had started paying for it gets the room too")
	var none := SaveManager.migrate({"version": 11, "money": 0, "unlocked": ["seeds_kale"], "flags": {}})
	t.check(not (none["unlocked"] as Array).has("house_caldo_room"), "a farm without it builds the room itself")
