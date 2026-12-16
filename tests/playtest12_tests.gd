extends RefCounted
## Play-test 12: buildings are built from logs, stone, planks and bricks, a
## little at first: the Woodlot and the Quarry open early and cheap, the Seed
## Hut is built on its own pad (the wheat seeds no longer raise it), and a
## building's upgrade levels take materials too, rising from logs and stone to
## planks and bricks. The Seed Hut has a sign that can be read, and the Train
## Station is walked through, out at its back door onto the platform.
## Called by tests/v5_tests.gd (also with --v5); `--p12` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _materials()
	await _seed_hut()
	await _upgrade_levels()
	await _station()
	await _roofs()


func _unlock_data(id: StringName) -> UnlockData:
	return GameState.unlocks[id] as UnlockData


func _materials() -> void:
	print("\n[play-test 12] every building takes materials, a little at first")
	await t._fresh(1.0)
	var wood := _unlock_data(&"gate_woodlot")
	var quarry := _unlock_data(&"gate_quarry")
	t.check(wood.money_cost <= 60 and quarry.money_cost <= 60 and wood.prerequisites.has(&"block_2"),
		"the Woodlot ($%d) and the Quarry ($%d) open early and cheap" % [wood.money_cost, quarry.money_cost])
	# Play-test 13: a building goes up for money alone (a wooden hut); its
	# upgrades take the materials (tests/playtest13_tests.gd).
	# Play-test 20: every building takes wood and stone, the first huts too
	# (a copse and a few field stones are on the farm from the start).
	var both := true
	for id: StringName in [&"seed_hut", &"stone_mill", &"house_kitchen", &"horreo_1", &"loading_bay", &"house_bakehouse", &"house_jam_room"]:
		var mats: Dictionary = _unlock_data(id).material_costs
		both = both and (mats.has("log") or mats.has("plank")) and (mats.has("stone") or mats.has("brick"))
	t.check(both, "(play-test 20) every building pad takes wood and stone")
	# Play-test 13: the Workers Hut comes before there is any wood: money only,
	# right after the wheat seeds; its Bigger Hut levels take the materials.
	var hut := _unlock_data(&"helper_hut")
	t.check(int(hut.material_costs.get("log", 0)) > 0 and int(hut.material_costs.get("stone", 0)) > 0 and hut.prerequisites == [&"seeds_wheat"],
		"the Workers Hut takes a few logs and stones, right after the wheat seeds (%s)" % [hut.prerequisites])
	# The guide sends the farmer to chop logs for the Workers Hut.
	GameState.unlock(&"block_2")
	GameState.unlock(&"seeds_wheat")
	GameState.unlock(&"gate_woodlot")
	GameState.money = 500
	var step := GoalTracker.call("_step_gather", {"log": 5}, t._player.global_position) as Dictionary
	t.check(String(step.get("key", "")).contains("tree") and step.get("pos") is Vector3, "short of logs, the guide points at a tree (%s)" % step.get("key", ""))
	for k in 5:
		t._player.stack.push(&"log")
	step = GoalTracker.call("_step_gather", {"log": 5}, t._player.global_position)
	t.check(step.is_empty(), "carrying them, it sends the farmer on to the pad")


func _seed_hut() -> void:
	print("\n[play-test 12] the Seed Hut is built on its pad, not by the wheat seeds")
	await t._fresh(1.0)
	var hut := t._node("World/Buildings/SeedHut") as InteriorBuilding
	GameState.unlock(&"block_2")
	GameState.unlock(&"seeds_wheat")
	await t._sim(1.0)
	var wheat := t._node("World/Buildings/SeedHut/StallWheat") as SeedStall
	t.check(not hut.is_standing() and wheat.is_visible_in_tree() and wheat.is_open(), "buying wheat seeds opens their counter in the open, beside the carrots'")
	var u := _unlock_data(&"seed_hut")
	var pad: UnlockPad = null
	for p: Node in t.get_tree().get_nodes_in_group("unlock_pads"):
		if p.get("unlock_id") == &"seed_hut":
			pad = p as UnlockPad
	t.check(pad != null and pad.is_visible_in_tree() and u.material_costs.has("log") and u.material_costs.has("stone"),
		"the hut's pad is out after the wheat seeds; it takes a few logs and stones (play-test 20)")
	GameState.money = 1000
	for key in u.material_costs:
		for k in int(u.material_costs[key]):
			t._player.stack.push(StringName(key))
	if pad != null:
		t._teleport(pad.global_position)
	await t._sim(4.0)
	await t._lapse_end()
	t.check(GameState.is_unlocked(&"seed_hut") and hut.is_standing(), "standing on it with $%d and its logs and stones builds the hut" % u.money_cost)
	var sign := hut.get_node_or_null("Shell/SeedSign") as Node3D
	var board := Vector2.ZERO
	if sign != null:
		var aabb := (sign as MeshInstance3D).get_aabb() if sign is MeshInstance3D else AABB()
		board = Vector2(aabb.size.x, aabb.size.y)
	t.check(sign != null and sign.is_visible_in_tree() and board.x >= 1.9 and board.y >= 2.0,
		"a signboard stands in front of it, %.1f m wide (the strip over the door was too small to read)" % board.x)
	# (play-test 16: a hanging sign with the name in big letters, no tiny packets)
	var label := sign.find_children("*", "Label3D", false, false) if sign != null else []
	t.check(label.size() == 1 and (label[0] as Label3D).pixel_size * 64.0 >= 0.25, "with the hut's name in big letters")


func _upgrade_levels() -> void:
	print("\n[play-test 12] a building's upgrade levels take logs and stone, then planks, then bricks")
	await t._fresh(1.0)
	var up := GameState.upgrade_defs[&"stone_mill_speed"] as UpgradeData
	var first := GameState.upgrade_materials(up, 0)
	var third := GameState.upgrade_materials(up, 2)
	var last := GameState.upgrade_materials(up, up.max_level - 1)
	t.check(first.has("log") and third.has("plank") and last.has("brick"), "Faster Stone Mill: %s, then %s ... %s" % [first, third, last])
	GameState.unlock(&"stone_mill")
	GameState.money = 100000
	t._player.stack.clear()
	t.check(not GameState.can_buy_upgrade(up), "without logs the first level cannot be bought")
	for k in int(first["log"]):
		t._player.stack.push(&"log")
	t.check(GameState.buy_upgrade(&"stone_mill_speed") and t._player.stack.count(&"log") == 0, "carrying %d logs it can, and they are used" % int(first["log"]))
	var hut := GameState.upgrade_defs[&"bigger_hut"] as UpgradeData
	t.check(not (hut.material_levels as Array).is_empty() and GameState.upgrade_materials(hut, 0).has("log"), "Bigger Hut too: its first level takes logs")


func _station() -> void:
	print("\n[play-test 12] the Train Station is walked through onto its platform")
	await t._fresh(1.0)
	GameState.complete_restoration(&"train_station")
	await t._sim(1.0)
	var site: Node3D = null
	for s: Node in t.get_tree().get_nodes_in_group("restoration_sites"):
		if (s.get("data") as RestorationData).id == &"train_station":
			site = s as Node3D
	var x := site.global_position.x
	var p: Player = t._player
	t._teleport(Vector3(x, 0, site.global_position.z + 3.0))
	await t._sim(0.3)
	for z: float in [site.global_position.z + 0.6, site.global_position.z - 2.6, site.global_position.z - 3.6, site.global_position.z - 4.6]:
		p.auto_move = Vector3(x, 0, z)
		await t._sim(2.0)
	p.auto_move = null
	var on := p.global_position
	t.check(on.z < site.global_position.z - 4.0 and on.y > 0.3, "in at the front door, out at the back, up the ramp: on the platform (%s)" % on)
	p.auto_move = Vector3(x + 8.0, 0, on.z)
	await t._sim(3.0)
	p.auto_move = Vector3(x, 0, on.z - 3.0)
	await t._sim(2.0)
	p.auto_move = null
	t.check(p.global_position.x < x + 4.8 and p.global_position.z > site.global_position.z - 5.6, "the platform's ends and edge keep the farmer off the tracks (%s)" % p.global_position)


func _roofs() -> void:
	print("\n[play-test 12] roofs come off at once, and only with the farmer past the wall")
	await t._fresh(1.0)
	for id: StringName in [&"block_2", &"seeds_wheat", &"gate_woodlot", &"gate_quarry", &"seed_hut"]:
		GameState.unlock(id)
	await t._sim(1.0)
	var hut := t._node("World/Buildings/SeedHut") as InteriorBuilding
	var roof := hut.get_node_or_null("Shell/Roof") as GeometryInstance3D
	# In the doorway, on the wall's line: still outside.
	t._teleport(hut.to_global(Vector3(hut.door_x, 0, hut.size.y * 0.5 + 0.1)))
	await t._sim(0.4)
	t.check(not hut.roof_hidden() and roof != null and roof.visible, "standing in the doorway the roof stays on")
	t._teleport(hut.global_position)
	await t._sim(0.25)
	t.check(hut.roof_hidden() and not roof.visible and roof.transparency == 0.0,
		"a step inside and it is off at once (no half-transparent roof drawn in the wrong order)")
	t._teleport(hut.to_global(Vector3(0, 0, hut.size.y * 0.5 + 3.0)))
	await t._sim(0.25)
	t.check(not hut.roof_hidden() and roof.visible and roof.transparency == 0.0, "well outside it is back at once")
