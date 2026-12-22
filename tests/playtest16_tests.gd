extends RefCounted
## Play-test 16: the Farmhouse is built by its restoration (its works and pad
## by the cottage's plot), coin trails run single file down the middle of a
## lane, the Compost Bin's trash mark is on its pad, the farmer's card fits a
## phone held sideways, every pad is the same tile, buildings start as a
## lean-to, and the farmer carries a load with the arms low.
## Called by tests/v5_tests.gd (also with --v5); `--p16` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _farmhouse()
	await _coin_trails()
	await _pads()
	await _farmer_card()
	await _one_packet()
	_carry_pose()


func _farmhouse() -> void:
	print("\n[play-test 16] the Farmhouse rises when it is restored")
	await t._fresh(1.0)
	var house := t._node("World/Buildings/Farmhouse") as InteriorBuilding
	var site := t._node("World/Sites/SiteFarmhouse") as RestorationSite
	t.check(house != null and not house.is_standing(), "at first the Farmhouse is a plot")
	var pad_at := site.to_global(site.pad_offset)
	var d := Vector2(pad_at.x - house.global_position.x, pad_at.z - house.global_position.z)
	t.check(absf(d.x) < house.size.x * 0.5 + 3.0 and absf(d.y) < house.size.y * 0.5 + 3.0,
		"its restoration's pad is by the cottage's plot (%.1f, %.1f m off its middle)" % [d.x, d.y])
	GameState.complete_restoration(&"farmhouse")
	await t._sim(0.5)
	t.check(house.is_standing(), "restored, the cottage stands")
	var porch: UnlockData = GameState.unlocks.get(&"farmhouse_porch")
	t.check(porch != null and porch.prerequisites.has(&"house_caldo_room"), "the porch (at the Caldo Room's door) waits for the house to be whole")
	var caldo: UnlockData = GameState.unlocks.get(&"house_caldo_room")
	t.check(caldo != null and caldo.prerequisites.has(&"restore_farmhouse"), "the Caldo Room waits for the works on its ground to be done")
	await t._fresh(1.0)
	GameState.unlock(&"house_kitchen")
	await t._sim(0.5)
	t.check((t._node("World/Buildings/Farmhouse") as InteriorBuilding).is_standing(), "the Kitchen, built first, raises the cottage it leans on")


func _coin_trails() -> void:
	print("\n[play-test 16] coin trails run single file")
	await t._fresh(1.0)
	var travel := Travel.instance()
	for k in 8:
		travel.spawn_trail()
	var trails: Array = travel.trails()
	var close := false
	for i in trails.size():
		for j in range(i + 1, trails.size()):
			for a: Node3D in trails[i]:
				for b: Node3D in trails[j]:
					close = close or Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length() < 2.0
	t.check(trails.size() >= 2 and not close, "no trail runs beside another (%d trails)" % trails.size())


func _pads() -> void:
	print("\n[play-test 16] every pad is the same tile")
	await t._fresh(1.0)
	GameState.unlock(&"block_1")
	GameState.unlock(&"seeds_corn")
	await t._sim(0.5)
	var sizes := {}
	for tile: PadTile in t.get_tree().root.find_children("Tile", "PadTile", true, false):
		if tile.style != "drop":
			sizes[tile.size] = true
	t.check(sizes.size() == 1 and sizes.has(PadTile.STANDARD), "one size for all (%s)" % [sizes.keys()])
	var stall := t.get_tree().get_first_node_in_group("seed_stalls") as SeedStall
	var stall_tile := stall.find_children("Tile", "PadTile", true, false)[0] as PadTile
	t.check(stall_tile.caption_text() != "" and stall_tile.icon_texture() == UiKit.item_icon(stall.crop_id), "a seed counter's price and crop are on its tile")
	var sprites := 0
	for s: Sprite3D in stall.find_children("*", "Sprite3D", true, false):
		if s.billboard != BaseMaterial3D.BILLBOARD_DISABLED and s.visible:
			sprites += 1
	t.check(sprites == 0, "no sign floats over a seed counter")
	var bin := t.get_tree().get_first_node_in_group("bins") as Node3D
	var bin_tile := bin.find_children("Tile", "PadTile", true, false)[0] as PadTile
	t.check(bin_tile.icon_texture() != null and bin_tile.icon_texture().resource_path.ends_with("trash.png"), "the Compost Bin's pad shows the trash mark")
	var icon := bin_tile.get_node("Press/Icon") as Sprite3D
	t.check(icon.global_basis.z.normalized().y > 0.9 and absf(icon.global_rotation_degrees.y - Config.CAMERA_YAW_DEG) < 1.0,
		"upright for the camera, though the bin is turned")


func _farmer_card() -> void:
	print("\n[play-test 16] the farmer's card is compact")
	await t._fresh(1.0)
	var player: Player = t._player
	player.stack.clear()
	player.stack.push(&"carrot")
	var d: Dictionary = player.call("_info")
	t.check((d.get("rows", []) as Array).is_empty() and not (d.get("side", []) as Array).is_empty(), "what the farmer carries is beside the portrait")
	var row := InfoCard.side_row({"items": [[UiKit.item_icon(&"carrot"), 2]]})
	t.check(row is HFlowContainer and row.get_child_count() == 1, "carried items are icons with their counts")
	row.free()


func _one_packet() -> void:
	print("\n[play-test 16] a seed counter sells one packet a visit")
	await t._fresh(1.0)
	GameState.add_money(500)
	var stall := t._node("World/Buildings/SeedHut/StallCarrot") as SeedStall
	var player: Player = t._player
	player.stack.clear()
	t._teleport(stall.global_position)
	await t._sim(3.0)
	t.check(player.stack.count(&"seed_carrot") == 1, "three seconds on the mat: one packet (%d)" % player.stack.count(&"seed_carrot"))
	for k in 3:
		t._teleport(stall.global_position + Vector3(0, 0, 3.0))
		await t._sim(0.3)
		t._teleport(stall.global_position)
		await t._sim(0.9)
	t.check(player.stack.count(&"seed_carrot") == 4, "four visits: four packets, one for each cell of a block (%d)" % player.stack.count(&"seed_carrot"))


func _carry_pose() -> void:
	print("\n[play-test 16] a load is carried with the arms low")
	var rig := CharacterRig.new()
	t.add_child(rig)
	rig.apply(AppearanceData.preset(0))
	var highest := 0.0
	for i in 40:
		rig.animate(0.05, 1.0, CharacterRig.Carry.STACK)
		highest = minf(highest, minf(rig.arm_l.rotation.x, rig.arm_r.rotation.x))
	t.check(highest > -0.6, "running with a load, the arms never go up (lowest angle %.2f)" % highest)
	rig.play(&"pick")
	var before := rig.arm_l.rotation.x
	rig.animate(0.05, 0.0, CharacterRig.Carry.STACK)
	t.check(absf(rig.arm_l.rotation.x - before) < 0.4 and not rig.get("_prop_in_hand"), "a harvest is a reach with one hand, no tool, the other keeps the load")
	for i in 10:
		rig.animate(0.05, 0.0, CharacterRig.Carry.STACK)
	rig.play(&"chop")
	var a0 := rig.arm_r.rotation.x
	rig.animate(0.02, 0.0, CharacterRig.Carry.STACK)
	t.check(absf(rig.arm_r.rotation.x - a0) < 0.6, "a tool action blends in, the arms do not jump")
	rig.queue_free()
