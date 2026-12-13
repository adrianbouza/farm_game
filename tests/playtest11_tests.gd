extends RefCounted
## Play-test 11: a farm block's soil is improved level by level until its
## crops regrow on their own; a bin's pad and a seed mat work one item at a
## time with a bar round the pad (faster while the farmer stands still, from
## the start again after stepping off); the farmland's bins sit in a row with
## a walkway past them; tapping a building opens its upgrades (the Farm
## Stand's upgrade pads are gone); the guide is one card with a "Got it"
## button.
## Called by tests/v5_tests.gd (also with --v5); `--p11` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _soil()
	await _bin_loading()
	await _seed_loading()
	await _farm_bins()
	await _tap_upgrades()
	await _guide()


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


func _soil() -> void:
	print("\n[play-test 11] a farm block's soil is improved until its crops regrow on their own")
	await t._fresh(1.0)
	var f := t._node("World/Fields/Block1") as Field
	var base := Field.harvests_per_planting()
	t.check(f.soil_level() == 0 and f.harvests_here() == base, "a block starts on plain soil (%d harvests per planting)" % base)
	var card: Dictionary = f.call("_info")
	var buttons: Array = card.get("buttons", [])
	t.check(buttons.size() == 1 and String(buttons[0]["text"]).begins_with("Improve soil"), "its card has an Improve soil button (%s)" % (buttons[0]["text"] if not buttons.is_empty() else "none"))
	GameState.money = 0
	t.check(not f.improve_soil() and f.soil_level() == 0, "it costs money (%s)" % GameState.format_money(f.soil_cost()))
	GameState.money = 1000000
	var growing := -1
	for i in f.cell_count():
		if f.cell_state(i) >= Field.GROWING:
			growing = i
			break
	var left_before := f.harvests_left(growing) if growing >= 0 else 0
	var paid := f.soil_cost()
	t.check(f.improve_soil() and f.soil_level() == 1 and GameState.money == 1000000 - paid and f.harvests_here() == base + 2,
		"level 1: %d harvests per planting, for %s" % [f.harvests_here(), GameState.format_money(paid)])
	t.check(growing < 0 or f.harvests_left(growing) == left_before + 2, "crops already in the ground get the extra harvests too")
	f.improve_soil()
	f.improve_soil()
	t.check(f.soil_level() == 3 and f.harvests_here() == base + 10, "level 3: %d harvests per planting (fewer and fewer replantings)" % f.harvests_here())
	f.improve_soil()
	t.check(f.soil_level() == Field.SOIL_MAX and f.regrows() and f.soil_cost() == 0, "the top level: the crops regrow on their own")
	card = f.call("_info")
	t.check((card.get("buttons", []) as Array).is_empty(), "and the card has nothing more to buy")
	# A cell planted now never wears out.
	var i := growing
	var picked := 0
	for k in 12:
		f.ripen_now(i)
		await t._sim(0.1)
		if f.harvest_near(f.to_global(f.cell_position(i)), 0.2) != &"":
			picked += 1
	t.check(picked >= 10 and f.cell_state(i) >= Field.GROWING, "%d harvests later the cell is still growing" % picked)
	t.check(int(GameState.field_state("Block1").get("soil", 0)) == Field.SOIL_MAX, "the level is kept in the save")


func _bin_loading() -> void:
	print("\n[play-test 11] a bin's pad dumps one item at a time, a bar running round it")
	await t._fresh(1.0)
	var bin := t._node("World/Bins/BinFarmEast") as DisposalBin
	var player: Player = t._player
	for k in 6:
		player.stack.push(&"carrot")
	t._teleport(bin.to_global(bin.access_offset))
	await t._sim(0.3)
	t.check(player.stack.total() == 6 and bin.border.active and bin.border.progress > 0.2, "standing on it, the bar runs round the pad before anything goes (%.0f%%)" % (bin.border.progress * 100.0))
	await t._sim(0.45)
	t.check(player.stack.total() == 5, "when it is full the top item goes (%d left)" % player.stack.total())
	var first := PadLoader.FIRST
	var second := PadLoader.FIRST * PadLoader.FACTOR
	t.check(second < first and bin.loader.streak == 1, "and the next one loads faster (%.2f s, then %.2f s)" % [first, second])
	await t._sim(1.2)
	t.check(player.stack.total() <= 1, "staying still, the rest go quicker and quicker (%d left)" % player.stack.total())
	for k in 4:
		player.stack.push(&"carrot")
	t._teleport(bin.to_global(bin.access_offset) + Vector3(-3.0, 0, 0))
	await t._sim(0.2)
	t.check(bin.loader.streak == 0 and not bin.border.active, "stepping off puts the bar out and loses the speed")
	var n := player.stack.total()
	t._teleport(bin.to_global(bin.access_offset))
	await t._sim(0.35)
	t.check(player.stack.total() == n, "back on the pad, the first item loads slowly again")


func _seed_loading() -> void:
	print("\n[play-test 11] a seed mat sells one packet at a time, a bar running round it")
	await t._fresh(1.0)
	GameState.money = 1000
	var stall := t._node("World/Buildings/SeedHut/StallCarrot") as SeedStall
	var player: Player = t._player
	var before := player.stack.count(&"seed_carrot")
	t._teleport(stall.global_position)
	await t._sim(0.3)
	t.check(player.stack.count(&"seed_carrot") == before and stall.border.active and stall.border.progress > 0.2, "the bar runs round the mat before the first packet")
	await t._sim(0.5)
	t.check(player.stack.count(&"seed_carrot") == before + 1, "then one packet")
	# (play-test 16: one packet a visit; the next takes a step off and on)
	await t._sim(1.0)
	t.check(player.stack.count(&"seed_carrot") == before + 1 and stall.border.progress >= 1.0, "and no more while the farmer stays on the mat")
	t._teleport(stall.global_position + Vector3(0, 0, 3.0))
	await t._sim(0.3)
	t._teleport(stall.global_position)
	await t._sim(0.9)
	t.check(player.stack.count(&"seed_carrot") == before + 2, "stepping off and on again buys the next")


func _farm_bins() -> void:
	print("\n[play-test 11] the farmland's bins: bin in the middle, pad and scraps either side, a walkway past them")
	await t._fresh(1.0)
	for name: String in ["BinFarmEast", "BinFarmWest"]:
		var bin := t._node("World/Bins/" + name) as DisposalBin
		var pad := bin.to_global(bin.access_offset)
		var pile := bin.scraps.global_position
		var mid := bin.global_position
		t.check(bin.side_pad and absf(pad.x - mid.x) < 0.1 and absf(pile.x - mid.x) < 0.1 and pad.z < mid.z and pile.z > mid.z,
			"%s: pad to the north, scraps to the south, in one row" % name)
		var nearest := INF
		for f: Field in t.get_tree().get_nodes_in_group("fields"):
			var edge := absf(f.global_position.x - mid.x) - Field.SIZE * 0.5 - 0.75     # (the row is 1.5 m wide)
			nearest = minf(nearest, edge)
		t.check(nearest >= 1.2, "%s: %.1f m of walkway between the row and the blocks" % [name, nearest])


func _tap_upgrades() -> void:
	print("\n[play-test 11] tapping a building opens its upgrades")
	await t._fresh(1.0)
	t.check(t._main.get_node_or_null("World/Pads/UpgradePad_stand_level") == null, "the Farm Stand's upgrade pads are gone")
	await t._sim(0.3)
	var hud := _hud()
	var counter := t._node("World/FarmStand/Checkout") as Node3D
	var cam := t.get_viewport().get_camera_3d()
	EventBus.camera_focus.emit(counter.global_position, true)
	await t._sim(1.0)
	var at := cam.unproject_position(counter.global_position + Vector3(0, 0.8, 0))
	hud.call("tap", at)
	await t._sim(0.4)
	var panel: Node = hud.call("upgrade_panel")
	var station: UpgradeStation = panel.call("station") if panel.call("is_open") else null
	t.check(station != null and station.title == "Farm Stand", "a tap on the till opens the Farm Stand's upgrades (%s)" % (station.title if station != null else "nothing"))
	var details := (panel.get("footer") as Node).get_node_or_null("Details")
	t.check(details != null, "its Details button leads to the stand's card")
	panel.call("close")
	await t._sim(0.4)


func _guide() -> void:
	print("\n[play-test 11] the guide is one card with a Got it button")
	await t._fresh(1.0, true, false)
	await t._sim(1.0)
	var hud := _hud()
	var coach: Coach = hud.call("coach")
	var note := hud.get("_note") as Control
	t.check(coach.visible and coach.showing() != "" and not note.visible, "the guide's card is up and the goal note gives it its place (one box)")
	t.check(coach.get_node_or_null("GotIt") == null and coach.find_child("GotIt", true, false) != null and coach.find_child("Off", true, false) == null,
		"its button says Got it (no cross)")
	var goal := coach.find_child("Goal", true, false) as Label
	t.check(goal != null and goal.visible and goal.text != "", "it names the goal over the step (%s)" % (goal.text if goal != null else ""))
	var step := coach.showing()
	coach.got_it()
	await t._sim(0.5)
	t.check(not coach.visible and Coach.enabled(), "Got it puts the step away; the guide stays on")
	t.check(note.visible or (hud.get("_note_badge") as Control).visible, "the goal note comes back")
	hud.call("_on_goal_tapped")
	await t._sim(0.5)
	t.check(coach.visible and coach.showing() == step, "tapping the goal note brings the step back (play-test 13: no ? badge)")
	coach.got_it()
	GameState.unlock(&"block_1")
	await t._sim(1.0)
	t.check(coach.visible and coach.showing() != step, "the next step comes up by itself during the first steps (%s)" % coach.showing())
	var r := coach.get_global_rect()
	var view := t.get_viewport().get_visible_rect().size
	t.check(r.position.y < view.y * 0.4 and r.size.x <= view.x * 0.62, "the card sits at the top left, where the note was")
