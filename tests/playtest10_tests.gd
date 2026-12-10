extends RefCounted
## Play-test 10: the Farmhouse and the Seed Hut are built as the farm grows
## (a plot and an open-air counter at first); the farmland's gaps open onto
## the tracks between the blocks; the Farmhouse's front wings are one storey
## under one lean-to roof falling to the road, with no glazed galería; the
## Farm Stand's upgrades have pads; every pad's border lights up and fills
## while the farmer stands on it.
## Called by tests/v5_tests.gd (also with --v5); `--p10` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _start_buildings()
	await _farmland_gaps()
	await _house()
	await _upgrade_pads()
	await _borders()


func _ib(name: String) -> InteriorBuilding:
	return t._node("World/Buildings/" + name) as InteriorBuilding


func _start_buildings() -> void:
	print("\n[play-test 10] a new farm has no Farmhouse and no Seed Hut yet")
	await t._fresh(1.0, true, false)
	var house := _ib("Farmhouse")
	var hut := _ib("SeedHut")
	for b: InteriorBuilding in [house, hut]:
		var shell := b.get_node("Shell") as Node3D
		var before := b.get_node_or_null("Before") as Node3D
		var body := b.get("_body") as StaticBody3D
		t.check(not b.is_standing() and not shell.visible and before != null and before.visible and body.collision_layer == 0,
			"%s: only its ground shows (no walls, no roof, nothing to bump into)" % b.name)
	var carrot := t._node("World/Buildings/SeedHut/StallCarrot") as SeedStall
	t.check(carrot.is_visible_in_tree() and carrot.is_open(), "the carrot seed counter stands in the open, ready to sell")
	GameState.unlock(&"house_kitchen")
	await t._sim(1.0)
	t.check(house.is_standing() and (house.get_node("Shell") as Node3D).visible and not house.get_node("Before").visible
		and (house.get("_body") as StaticBody3D).collision_layer != 0, "the Farmhouse is built with its Kitchen")
	GameState.unlock(&"seeds_wheat")
	await t._sim(1.0)
	t.check(hut.is_standing() and (hut.get_node("Shell") as Node3D).visible, "the Seed Hut is built with the wheat seeds")


func _farmland_gaps() -> void:
	print("\n[play-test 10] the farmland's gaps open onto the tracks between the blocks")
	await t._fresh(1.0)
	var map := (t._main as Node3D).get_world_3d().navigation_map
	var blocks: Array = []
	for f: Field in t.get_tree().get_nodes_in_group("fields"):
		if absf(f.global_position.z - 2.4) < 0.3:
			blocks.append(f.global_position.x)
	blocks.sort()
	var worst := 0.0
	for k in blocks.size() - 1:
		var x: float = (blocks[k] + blocks[k + 1]) * 0.5
		var a := NavigationServer3D.map_get_closest_point(map, Vector3(x, 0, 2.4))
		var b := NavigationServer3D.map_get_closest_point(map, Vector3(x, 0, 5.6))
		var path := NavigationServer3D.map_get_path(map, a, b, true)
		var d := 0.0
		for i in range(1, path.size()):
			d += path[i].distance_to(path[i - 1])
		if path.size() < 2 or path[path.size() - 1].distance_to(b) > 0.6:
			d = INF
		worst = maxf(worst, d)
	t.check(blocks.size() >= 5 and worst < 4.5, "from between two blocks the farmer walks straight out to the hall's lane (longest %.1f m)" % worst)


func _house() -> void:
	print("\n[play-test 10] the Farmhouse: two storeys at the back, one at the front under a lean-to, no galería")
	await t._fresh(1.0)
	for id: StringName in [&"house_kitchen", &"house_bakehouse", &"house_jam_room", &"farmhouse_porch", &"farmhouse_kitchen", &"farmhouse_grand"]:
		GameState.unlocked[String(id)] = true
	GameState.complete_restoration(&"farmhouse")
	EventBus.unlocked.emit(&"house_jam_room")
	await t._sim(0.5)
	var back := _ib("Bakehouse")
	var kitchen := _ib("FarmhouseKitchen")
	var jam := _ib("JamRoom")
	t.check(int(back.call("_house_state")) >= 4, "the house is restored and fully grown (state %d)" % int(back.call("_house_state")))
	var back_roof := (back.get("_roof") as MeshInstance3D).get_aabb()
	var jam_roof := (jam.get("_roof") as MeshInstance3D).get_aabb()
	var kit_roof := (kitchen.get("_roof") as MeshInstance3D).get_aabb()
	var sz := back.size.y * 0.5 + InteriorBuilding.WALL
	# (the eaves hang 0.46 m out; the galería stood 1 m out)
	t.check(back_roof.end.z <= sz + 0.6, "no glazed galería stands out of the Bakehouse's south face (to z %.2f, wall %.2f)" % [back_roof.end.z, sz])
	t.check(back_roof.end.y > back.back_height + InteriorBuilding.UPPER + 1.0, "the back range has its upper floor (roof up to %.1f m)" % back_roof.end.y)
	t.check(jam_roof.end.y < InteriorBuilding.LEAN_HIGH + 0.45 and jam_roof.end.y < back.back_height + InteriorBuilding.UPPER,
		"the Jam Room's roof is one low plane, no ridge (up to %.2f m)" % jam_roof.end.y)
	var north_y := _roof_y(jam, -0.3, -jam.size.y * 0.5 + 0.2)
	var south_y := _roof_y(jam, -0.3, jam.size.y * 0.5 + 0.1)
	t.check(north_y > south_y + 0.4, "it falls towards the road (%.2f m at the back, %.2f m over the south wall)" % [north_y, south_y])
	t.check(absf(_roof_y(kitchen, 1.5, 0.0) - _roof_y(jam, -0.3, 0.0)) < 0.02, "the Kitchen's roof is in the same plane")
	var past := kitchen.size.x * 0.5 + InteriorBuilding.WALL + 0.15
	t.check(_roof_y(kitchen, past, 0.0) == -INF and kit_roof.end.x < past,
		"the Kitchen's roof stops at its east wall, where the Jam Room's carries on (no overlap to flicker)")
	t.check(kitchen.back_height < back.back_height and not kitchen.upper_floor and not jam.upper_floor, "the front wings are one storey, lower than the back range")


## The roof's height at local (x, z), cast down onto the roof mesh's faces (-INF: no roof there).
func _roof_y(b: InteriorBuilding, x: float, z: float) -> float:
	var mesh := (b.get("_roof") as MeshInstance3D).mesh
	var best := -INF
	var faces := mesh.get_faces()
	var from := Vector3(x, 20.0, z)
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2])
		if hit != null and (hit as Vector3).y < 5.0:
			best = maxf(best, (hit as Vector3).y)
	return best


func _upgrade_pads() -> void:
	print("\n[play-test 10] the Farm Stand's upgrades have pads")
	await t._fresh(1.0, true, false)
	await t._sim(0.7)
	var pads: Array = t.get_tree().get_nodes_in_group(UpgradePad.GROUP)
	t.check(pads.size() == 4, "four upgrade pads stand by the market (%d)" % pads.size())
	t.check(pads.all(func(p: UpgradePad) -> bool: return not p.is_shown()), "none shows during the first steps (the first $10 is for Farm Block 1)")
	await t._fresh(1.0)
	GameState.money = 5000
	await t._sim(0.7)
	var level_pad := t._node("World/Pads/UpgradePad_stand_level") as UpgradePad
	var shelves_pad := t._node("World/Pads/UpgradePad_wide_shelves") as UpgradePad
	t.check(level_pad.is_shown() and not shelves_pad.is_shown(), "the Stand Level pad shows; Wide Shelves waits for the wheat shelf")
	var before := GameState.money
	var price := level_pad.cost()
	t._teleport(level_pad.global_position)
	await t._sim(0.25)
	t.check(level_pad.border.active, "standing on it lights its border")
	var waited := 0.0
	while GameState.get_upgrade_level(&"stand_level") < 1 and waited < 4.0:
		await t._sim(0.1)
		waited += 0.1
	t.check(GameState.get_upgrade_level(&"stand_level") == 1 and GameState.money == before - price,
		"standing on it buys the next level (%s, after %.1f s)" % [GameState.format_money(price), waited])
	t._teleport(level_pad.global_position + Vector3(0, 0, 4.0))
	await t._sim(0.25)
	t.check(not level_pad.border.active, "stepping off puts the border out")
	GameState.money = 1
	t._teleport(level_pad.global_position)
	await t._sim(2.5)
	t.check(GameState.get_upgrade_level(&"stand_level") == 1 and level_pad.border.stuck,
		"with too little money it buys nothing and the border turns red")


func _borders() -> void:
	print("\n[play-test 10] every pad's border shows which one the farmer is on")
	await t._fresh(1.0)
	GameState.money = 3
	await t._sim(0.3)
	var pad := t._node("World/Pads/Pad_block_2") as UnlockPad
	t.check(pad.is_shown(), "Farm Block 2's pad is on show")
	t._teleport(pad.global_position)
	await t._sim(0.15)
	t.check(pad.border.active and pad.border.visible, "standing on it lights its border at once")
	await t._sim(1.5)
	t.check(pad.border.armed and pad.paid_fraction() > 0.0 and pad.border.progress > 0.0,
		"the border fills as it pays (%.0f%% paid)" % (pad.paid_fraction() * 100.0))
	for other: UnlockPad in t.get_tree().get_nodes_in_group("unlock_pads"):
		if other != pad and is_instance_valid(other) and other.border != null and other.border.active:
			t.check(false, "%s's border is lit too" % other.name)
	t._teleport(pad.global_position + Vector3(0, 0, 4.0))
	await t._sim(0.2)
	t.check(not pad.border.active, "stepping off puts it out")
	var stall := t._node("World/Buildings/SeedHut/StallCarrot") as SeedStall
	t._teleport(stall.global_position)
	await t._sim(0.2)
	t.check(stall.border.active, "the seed counter's mat lights its border too")
