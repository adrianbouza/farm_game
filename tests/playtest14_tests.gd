extends RefCounted
## Play-test 14: farm blocks of 2 x 2 big cells (two items a harvest); a new
## farm's block starts wild and the tutorial goes through the whole cycle;
## calmer loading and unloading with a stronger buzz; tapping the farmer opens
## their card; a new Bigger Hut icon; distinct faces and trousers, rounded
## soles, knees, and a softer run.
## Called by tests/v5_tests.gd (also with --v5); `--p14` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _grid()
	await _wild_start()
	await _transfers()
	await _farmer_card()
	_hut_icon()
	_faces_and_clothes()
	_gait()


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


func _block(k: int) -> Field:
	return t._node("World/Fields/Block%d" % k) as Field


func _grid() -> void:
	print("\n[play-test 14] farm blocks: 2 x 2 big cells, two items a harvest")
	await t._fresh(1.0)
	GameState.unlock(&"block_1")
	await t._sim(0.5)
	var f := _block(1)
	t.check(f.cell_count() == 4 and Field.GRID == 2, "a block has four cells")
	var gap := f.cell_position(0).distance_to(f.cell_position(1))
	t.check(is_equal_approx(gap, Field.PITCH) and Field.PITCH >= 1.4, "cells are %.1f m apart (were 1 m)" % gap)
	t.check(is_equal_approx(float(Field.SIZE), 3.0), "the block still covers 3 m")
	var round_trip := true
	for i in f.cell_count():
		round_trip = round_trip and f.cell_at(f.to_global(f.cell_position(i))) == i
	t.check(round_trip, "every cell is found where it stands")
	# A ripe cell gives two carrots.
	var player: Player = t._player
	player.stack.clear()
	for i in f.cell_count():
		if f.cell_state(i) == Field.WILD:
			f.dig(i)
		if f.cell_state(i) == Field.DUG:
			f.compost(i)
	f.plant(3, &"carrot")
	f.ripen_now(3)
	var before := int(GameState.produced_total.get("carrot", 0))
	t._teleport(f.to_global(f.cell_position(3)))
	await t._sim(1.5)
	t.check(player.stack.count(&"carrot") == Field.YIELD and Field.YIELD == 2, "harvesting one cell puts two carrots in the basket (%d)" % player.stack.count(&"carrot"))
	t.check(int(GameState.produced_total.get("carrot", 0)) - before == 2, "both count as produced")
	# An older save's 3 x 3 block becomes 2 x 2, keeping its most advanced cells.
	var nine: Array = []
	for k in 9:
		nine.append([Field.WILD, "", 0])
	nine[0] = [Field.DUG, "", 0]
	nine[5] = [Field.FED, "", 0]
	nine[8] = [Field.RIPE, "carrot", 3]
	var four := Field.from_nine(nine)
	t.check(four.size() == 4 and int(four[0][0]) == Field.DUG and int(four[1][0]) == Field.FED and int(four[2][0]) == Field.WILD
		and int(four[3][0]) == Field.RIPE and String(four[3][1]) == "carrot", "a saved 3 x 3 block loads as 2 x 2 (%s)" % [four])
	t._teleport(Vector3(0, 0, 14))


func _wild_start() -> void:
	print("\n[play-test 14] a new farm's block is wild; the tutorial starts with the grass")
	await t._fresh(1.0, true, false)
	var f := _block(1)
	var wild := true
	for c: Array in f.start_cells:
		wild = wild and int(c[0]) == Field.WILD
	t.check(wild and f.start_cells.size() == 4, "Block 1 starts as four wild cells")
	var sorted: Array = GameState.goals.duplicate()
	sorted.sort_custom(func(a: GoalData, b: GoalData) -> bool: return a.order < b.order)
	var order: Array = []
	for g: GoalData in sorted:
		if order.size() < 8:
			order.append(String(g.target))
	t.check(order == ["block_1", "cut_grass", "scraps", "dug", "composted", "planted", "stocked", "served"],
		"buy the block, cut grass, compost it, dig, spread scraps, plant, stock, serve (%s)" % [order])


func _transfers() -> void:
	print("\n[play-test 14] loading and unloading are calmer; every item buzzes")
	t.check(Config.DROP_INTERVAL >= 0.16 and float(Config.BASE_STATS["pickup_interval"]) >= 0.18, "an item every 0.16 s or so (was 0.08)")
	t.check(TransferZone.speed_up(30) >= 0.5, "a long transfer speeds up to about half the time, not a quarter")
	t.check(Config.ITEM_FLY_TIME >= 0.3, "items fly a slower arc")
	var src := FileAccess.get_file_as_string("res://scripts/components/transfer_zone.gd")
	t.check(src.contains("AudioManager.haptic()") and FileAccess.get_file_as_string("res://scripts/ai/player.gd").contains("AudioManager.haptic()"),
		"handing over and picking up each item buzz the phone")
	var am := FileAccess.get_file_as_string("res://autoload/audio_manager.gd")
	t.check(am.contains("func haptic(ms: int = 25, amplitude: float = 0.5)"), "the buzz is long enough to feel (25 ms)")
	# Quick Hands speeds up handing over too.
	await t._fresh(1.0)
	var slow: float = GameState.get_stat("pickup_interval")
	GameState.money = 1 << 40
	for i in 4:
		GameState.buy_upgrade(&"quick_hands")
	t.check(GameState.get_stat("pickup_interval") < slow, "Quick Hands shortens the interval (%.3f -> %.3f)" % [slow, GameState.get_stat("pickup_interval")])


func _farmer_card() -> void:
	print("\n[play-test 14] tapping the farmer opens their card")
	await t._fresh(1.0)
	var player: Player = t._player
	player.stack.clear()
	player.stack.push(&"carrot")
	player.stack.push(&"carrot")
	player.stack.push(&"log")
	t._teleport(Vector3(0, 0, 14))
	await t._sim(1.0)
	var cam := t.get_viewport().get_camera_3d()
	var at := cam.unproject_position(player.global_position + Vector3(0, 0.9, 0))
	var hud := _hud()
	var hit: Tappable = hud.call("tap", at)
	await t._sim(0.3)
	var card: InfoCard = hud.call("info_card")
	t.check(hit != null and hit.get_parent() == player and card.is_open(), "a tap on the farmer opens a card")
	var d: Dictionary = player.call("_info")
	t.check(String(d.get("title", "")) == AppearanceData.farmer_name(SaveManager.appearance) and d.get("portrait") is Dictionary, "it shows their name and their portrait")
	# (play-test 16: compact, beside the portrait: the load and its items)
	var counts: Array = []
	var bar: Array = []
	for row: Dictionary in d.get("side", []):
		if row.has("items"):
			for it: Array in row["items"]:
				counts.append(int(it[1]))
		if row.has("bar"):
			bar = row["bar"]
	counts.sort()
	t.check(counts == [1, 2] and bar.size() == 2 and int(bar[0]) == 3, "what they carry (%s, %s)" % [counts, bar])
	t.check(AppearanceData.farmer_name(AppearanceData.preset(1).to_dict()) == "Maya" and AppearanceData.farmer_name({"name": "Rosa"}) == "Rosa", "a ready-made farmer keeps their name")
	var portrait := card.find_children("*", "CharacterPortrait", true, false)
	t.check(not portrait.is_empty() and (portrait[0] as Control).visible, "the card shows the farmer")
	card.close()


func _hut_icon() -> void:
	print("\n[play-test 14] a new Bigger Hut icon")
	var parts: Array = Models.parts("up_hut")
	t.check(parts.size() >= 25, "a cabin with a gable roof, a chimney and two workers (%d parts)" % parts.size())
	var u: UpgradeData = GameState.upgrade_defs.get(&"bigger_hut")
	t.check(u != null and u.icon != null and u.icon.get_width() == 160, "the upgrade shows it")


func _faces_and_clothes() -> void:
	print("\n[play-test 14] faces and trousers tell people apart; soles are rounded")
	var styles := {}
	var mouths := {}
	for s: Dictionary in FaceKit.SETS:
		styles[s["eyes"]] = true
		mouths[s["mouth"]] = true
	t.check(styles.size() == FaceKit.SETS.size() and mouths.size() == FaceKit.SETS.size(), "every face has its own eyes and mouth")
	var imgs: Array = []
	for i in FaceKit.SETS.size():
		imgs.append(FaceKit.texture(i, &"neutral").get_image())
	var least := INF
	for a in imgs.size():
		for b in range(a + 1, imgs.size()):
			var diff := 0
			for y in range(0, FaceKit.H, 2):
				for x in range(0, FaceKit.W, 2):
					if absf((imgs[a] as Image).get_pixel(x, y).a - (imgs[b] as Image).get_pixel(x, y).a) > 0.5:
						diff += 1
			least = minf(least, diff)
	t.check(least > 60, "any two faces differ clearly (least %d px)" % least)
	var sig := {}
	for b: String in AppearanceData.BOTTOMS:
		sig[str(CharacterParts.hips(b).size()) + "/" + str(CharacterParts.leg(b, [], 1.0).size()) + "/" + str(CharacterParts.shin(b, [], 1.0).size())] = b
	t.check(sig.size() == AppearanceData.BOTTOMS.size(), "jeans, shorts, skirt and work trousers are built differently (%s)" % [sig.values()])
	var slab := false
	for b: String in AppearanceData.BOOTS:
		for p: Dictionary in CharacterParts.boot(b):
			if p.get("t", -1) == MeshKit.BOX and (p.get("size", Vector3.ONE) as Vector3).x > 0.2 and (p.get("size", Vector3.ONE) as Vector3).y < 0.06:
				slab = true
	t.check(not slab, "no boot stands on a flat slab")


func _gait() -> void:
	print("\n[play-test 14] knees and a softer run")
	var rig := CharacterRig.new()
	t.add_child(rig)
	rig.apply(AppearanceData.preset(0))
	t.check(rig.knee_l != null and rig.knee_l.get_parent() == rig.leg_l, "each leg has a knee")
	var most := 0.0
	var leans := 0.0
	for k in 40:
		rig.animate(0.03, 1.0)
		most = maxf(most, maxf(rig.knee_l.rotation.x, rig.knee_r.rotation.x))
		leans = maxf(leans, rig.body.rotation.x)
	t.check(most > 0.9, "running, a knee bends as the leg comes through (%.2f rad)" % most)
	t.check(leans > 0.15, "the farmer leans into a run")
	var thigh := 0.0
	for k in 40:
		rig.animate(0.03, 1.0)
		thigh = maxf(thigh, absf(rig.leg_l.rotation.x))
	t.check(thigh < 0.8, "the thighs swing less than the old stiff legs (%.2f rad)" % thigh)
	rig.play(&"celebrate")
	var tuck := 0.0
	for k in 20:
		rig.animate(0.03, 0.0)
		tuck = maxf(tuck, rig.knee_l.rotation.x)
	t.check(tuck > 0.8, "a celebration jump tucks the knees")
	rig.queue_free()
