extends RefCounted
## Play-test 15: pads are tiles (PadTile): a chunky rounded tile with a big
## icon of what it is for and its price printed on it, pressing down while the
## farmer stands on it; the same look for buying, building sites, seed
## counters, the compost bin and drop zones.
## Called by tests/v5_tests.gd (also with --v5); `--p15` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _unlock_tiles()
	await _pressing()
	await _other_pads()
	_icons()


func _unlock_tiles() -> void:
	print("\n[play-test 15] an unlock pad is a tile with an icon and its price")
	await t._fresh(1.0)
	var pad := t._node("World/Pads/Pad_block_2") as UnlockPad
	t.check(pad.tile != null and pad.tile.style == "buy", "the pad is a tile")
	t.check(pad.find_children("*", "ProgressRing", true, false).all(func(r: ProgressRing) -> bool: return not r.visible), "no ring is drawn (the tile shows it)")
	var rope := false
	for mi: MeshInstance3D in pad.find_children("*", "MeshInstance3D", true, false):
		rope = rope or (mi.mesh != null and mi.mesh.resource_name.begins_with("rope_"))
	t.check(not rope, "no rope and pegs round it")
	var carrot: Texture2D = GameState.items[&"carrot"].icon
	t.check(pad.tile.icon_texture() == carrot, "it shows the crop the block grows")
	var price := GameState.format_money(GameState.remaining_cost(pad.data))
	t.check(pad.tile.caption_text() == price, "the price is printed on it (%s)" % pad.tile.caption_text())
	var site := t._node("World/Pads/Pad_hay_baler") as UnlockPad
	if site != null:
		t.check(site.tile.style == "site", "a building site's tile is sand on orange")
	# Locked pads say what they wait for, the icon greyed.
	GameState.money = 0
	await t._sim(0.2)
	t.check(pad.tile.caption_text() == price, "the price stays when the wallet is empty")


func _pressing() -> void:
	print("\n[play-test 15] standing on a tile presses it and fills it")
	await t._fresh(1.0)
	var pad := t._node("World/Pads/Pad_block_2") as UnlockPad
	GameState.add_money(pad.data.money_cost * 3)
	await t._sim(0.3)
	t.check(pad.tile.ready_pulse, "a pad the wallet can pay breathes")
	t._teleport(pad.global_position)
	await t._sim(0.6)
	t.check(pad.tile.is_pressed() and pad.border.active, "the farmer on it presses it down")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.6)
	t.check(not pad.tile.is_pressed(), "it springs back")


func _other_pads() -> void:
	print("\n[play-test 15] seed counters, the compost bin and drop zones are tiles too")
	await t._fresh(1.0)
	GameState.unlock(&"seed_hut")
	await t._sim(0.5)
	var stalls := t.get_tree().get_nodes_in_group("seed_stalls")
	var ok := not stalls.is_empty()
	for s: SeedStall in stalls:
		var tile := s.find_children("Tile", "PadTile", true, false)
		ok = ok and not tile.is_empty() and (tile[0] as PadTile).icon_texture() == UiKit.item_icon(s.crop_id)
	t.check(ok, "every seed counter's mat is a tile with its crop on it")
	var bins := t.get_tree().get_nodes_in_group("bins")
	var bin_ok := not bins.is_empty()
	for b: Node in bins:
		var tile := b.find_children("Tile", "PadTile", true, false)
		bin_ok = bin_ok and not tile.is_empty() and (tile[0] as PadTile).style == "bin"
	t.check(bin_ok, "the compost bin's pad is a brown tile")
	var zones := 0
	for z: TransferZone in t.get_tree().get_nodes_in_group("transfer_zones"):
		if z.show_marker:
			zones += 1
			if z.find_children("Tile", "PadTile", false, false).is_empty():
				zones = -999
	t.check(zones > 0, "drop zones are light tiles (%d)" % zones)


func _icons() -> void:
	print("\n[play-test 15] every pad has an icon")
	var missing: Array = []
	for u: UnlockData in GameState.unlock_order:
		if u.kind == &"preplaced":
			continue
		if UnlockPad.icon_for(u) == null:
			missing.append(String(u.id))
	t.check(missing.is_empty(), "an icon for every unlock (%s)" % [missing])
	for f: String in ["pad_horreo", "pad_seed_shed", "pad_mill", "pad_kitchen", "pad_bakery", "pad_pickup", "pad_van", "pad_chicken", "pad_cow", "pad_pig", "pad_sheep"]:
		if not ResourceLoader.exists("res://art/icons/%s.png" % f):
			missing.append(f)
	t.check(missing.is_empty(), "the buildings and animals have their own icons")
	var named := {"helper_hut": "up_hut", "seed_hut": "pad_seed_shed", "horreo_1": "pad_horreo", "chicken_pen": "pad_chicken", "gate_quarry": "stone"}
	var wrong: Array = []
	for id: String in named:
		var u: UnlockData = GameState.unlocks.get(StringName(id))
		var tex := UnlockPad.icon_for(u) if u != null else null
		if tex == null or not tex.resource_path.ends_with("/%s.png" % named[id]):
			wrong.append(id)
	t.check(wrong.is_empty(), "the Workers Hut, Seed Hut, hórreos, pens and gates show what they are (%s)" % [wrong])
