extends RefCounted
## Play-test 3, the "feel" fixes: a farm starts with $0, the checkout packs
## purchases into bags and boxes, happy customers fill a bar that gives
## hearts, no "walk faster" bar, lost animals only of kinds the farm keeps,
## no stray dash on the HUD tags, small pad badges (with a setting), tomato
## and kale plants that look different, the trash mark on the lid only.
## Called from tests/v5_tests.gd (also with --v5).

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _start_money()
	await _packing()
	await _happiness()
	await _no_speed_bar()
	await _lost_animals()
	_hud_tags()
	await _badges()
	await _plants()
	await _trash_mark()


# ---------------------------------------------------------------- 1
func _start_money() -> void:
	print("\n[play-test 3] a farm starts with $0")
	await t._fresh(1.0, true)
	var G := GameState
	var f := t._node("World/Fields/Block1") as Field
	# Play-test 8: it starts with exactly Block 1's price instead (no carrots).
	var b1_price := (G.unlocks[&"block_1"] as UnlockData).money_cost
	t.check(G.money == b1_price and G.starting_money() == b1_price, "a new farm starts with only the price of Block 1 ($%d)" % G.money)
	t.check(f.ripe_count(&"carrot") * Field.YIELD == 6, "six carrots are ripe at the start, so the first sale can come at once")


# ---------------------------------------------------------------- 2
func _carrier(id: StringName) -> CarrierData:
	for c: CarrierData in GameState.world_data.carriers:
		if c.id == id:
			return c
	return null


## A customer with `carrier` who takes `want` carrots from the shelf and
## stands first in the queue. Returns null if that took too long.
func _queued_customer(stand: FarmStand, carrier: CarrierData, want: int) -> Customer:
	var shelf := t._node("World/FarmStand/ShelfCarrot") as Shelf
	while shelf.total() < shelf.get_capacity():
		shelf.push(&"carrot")
	var c: Customer = stand.CUSTOMER_SCENE.instantiate()
	c.setup(stand, {&"carrot": want}, carrier)
	(stand.get("_customers") as Node3D).add_child(c)
	c.global_position = stand.checkout.slot_position(0) + Vector3(0, 0, 2.0)
	for i in 300:
		if shelf.total() < shelf.get_capacity():
			shelf.push(&"carrot")
		if c != null and is_instance_valid(c) and stand.checkout.queue.size() > 0 and stand.checkout.queue[0] == c and c.at_slot:
			return c
		await t._sim(0.1)
	return null


func _packing() -> void:
	print("\n[play-test 3] the checkout packs purchases into a bag or a box")
	await t._fresh(1.0)
	var stand := t._node("World/FarmStand") as FarmStand
	var checkout := stand.checkout
	stand.set_process(false)          # no other customers walk in
	for c in t.get_tree().get_nodes_in_group("customers"):
		c.queue_free()
	t._teleport(t.AWAY)
	t.check(Checkout.serve_time(5) > (0.5 + 0.03 * 5) * 1.5, "serving takes longer than before (%.2f s for 5 items)" % Checkout.serve_time(5))
	# A small basket goes into a paper bag.
	var c := await _queued_customer(stand, _carrier(&"basket"), 3)
	t.check(c != null, "a customer with a basket queues at the checkout")
	if c == null:
		stand.set_process(true)
		return
	var n := c.basket_size()
	var held := c.hands.total()
	await t._sim(1.0)
	t.check(checkout.current_pack() == null and c.basket_size() == n, "nothing is packed while nobody serves")
	t._teleport(checkout.serve_position())
	var took := 0.05 + Config.SERVE_TIME_PER_ITEM * 1.6       # game seconds of serving
	await t._sim(took)
	var pack := checkout.current_pack()
	t.check(pack != null and not pack.is_box and pack.name == "PaperBag", "a paper bag stands on the counter for %d items" % n)
	await t._sim(Config.ITEM_FLY_TIME + 0.05)
	took += Config.ITEM_FLY_TIME + 0.05
	t.check(pack != null and pack.items_in >= 1 and c.hands.total() < held, "the items hop one by one from the basket into the bag (%d in, %d left in the basket)" % [pack.items_in if pack != null else -1, c.hands.total()])
	# The farmer steps away: the packing pauses, nothing is lost.
	t._teleport(t.AWAY)
	var paused_in := pack.items_in if pack != null else -1
	await t._sim(0.6)
	t.check(checkout.current_pack() == pack and c.state != Customer.State.LEAVING and pack.items_in <= n and pack.items_in >= paused_in, "walking away pauses the packing")
	t._teleport(checkout.serve_position())
	for i in 80:
		if c.state == Customer.State.LEAVING:
			break
		await t._sim(0.05)
		took += 0.05
	t.check(c.state == Customer.State.LEAVING and c.parcel == pack and pack.closed, "the bag is closed and handed over; the customer leaves carrying it")
	t.check(pack != null and pack.items_in >= n, "every item went into the bag (%d of %d)" % [pack.items_in if pack != null else -1, n])
	t.check(took >= Checkout.serve_time(n) * 0.8, "paying took the packing time (%.1f s, at least %.1f s)" % [took, Checkout.serve_time(n)])
	# A big order goes into a cardboard box, and a better cashier packs faster.
	t._teleport(t.AWAY)
	await t._sim(0.3)
	var big := await _queued_customer(stand, _carrier(&"trolley"), 8)
	t.check(big != null and big.basket_size() >= PackBox.BOX_FROM, "a customer with a trolley queues with %d items" % (big.basket_size() if big != null else -1))
	if big != null:
		var items := big.basket_size()
		checkout.cashier_present = true
		checkout.cashier_mult = 2.0
		var fast := 0.3
		await t._sim(0.3)
		var box := checkout.current_pack()
		t.check(box != null and box.is_box and box.name == "PackBox", "a cardboard box for %d items" % items)
		for i in 120:
			if big.state == Customer.State.LEAVING:
				break
			await t._sim(0.05)
			fast += 0.05
		t.check(big.state == Customer.State.LEAVING and big.parcel == box and box.closed, "the Cashier helper packs and hands over the box too")
		t.check(fast < Checkout.serve_time(items) * 0.75, "a level that serves twice as fast packs in about half the time (%.1f s for %.1f s of work)" % [fast, Checkout.serve_time(items)])
		checkout.cashier_present = false
		checkout.cashier_mult = 1.0
	stand.set_process(true)


# ---------------------------------------------------------------- 3
func _happiness() -> void:
	print("\n[play-test 3] happy customers fill a bar that gives hearts")
	await t._fresh(1.0)
	var G := GameState
	var hud := t.get_tree().get_first_node_in_group("hud")
	var bar: HappyBar = hud.call("happy_bar") if hud != null else null
	t.check(bar != null and bar.is_visible_in_tree(), "the happiness bar sits on the hearts tag")
	G.hearts = 0
	EventBus.customer_left.emit(true)
	EventBus.customer_left.emit(true)
	EventBus.customer_left.emit(true)
	t.check(G.happiness == 3, "each happy customer adds a point (%d)" % G.happiness)
	EventBus.customer_left.emit(false)
	t.check(G.happiness == 3 - Config.SAD_POINTS, "a sad one takes a little away (%d)" % G.happiness)
	EventBus.customer_left.emit(false)
	EventBus.customer_left.emit(false)
	t.check(G.happiness == 0 and G.hearts == 0, "never below 0, and no other penalty")
	var got := [0]
	var on_full := func() -> void: got[0] += 1
	EventBus.happy_heart.connect(on_full)
	for i in Config.HAPPY_BAR_POINTS - 1:
		EventBus.customer_left.emit(true)
	t.check(G.hearts == 0 and is_equal_approx(G.happiness_fill(), float(Config.HAPPY_BAR_POINTS - 1) / Config.HAPPY_BAR_POINTS), "almost full: no heart yet")
	EventBus.customer_left.emit(true)
	t.check(G.hearts == 1 and G.happiness == 0 and got[0] == 1 and int(G.counters.get("happy_hearts", 0)) == 1, "a full bar gives 1 heart and starts over")
	EventBus.happy_heart.disconnect(on_full)
	await t._sim(1.2)
	t.check(is_equal_approx(bar.shown, 0.0) or bar.shown < 0.05, "the bar shows it empty again")
	t.check(Config.HAPPY_BAR_POINTS >= 30, "hearts do not come too fast: %d happy customers a heart" % Config.HAPPY_BAR_POINTS)
	# Saved, and older saves load with an empty bar.
	for i in 7:
		EventBus.customer_left.emit(true)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.build_save()))
	t.check(int(data.get("happiness", -1)) == 7, "the bar is saved")
	G.reset_state()
	SaveManager.apply_save(data, false)
	t.check(G.happiness == 7, "and loaded")
	data.erase("happiness")
	G.reset_state()
	SaveManager.apply_save(data, false)
	t.check(G.happiness == 0, "a save without it loads with an empty bar")


# ---------------------------------------------------------------- 4
func _no_speed_bar() -> void:
	print("\n[play-test 3] no filling bar to walk faster")
	await t._fresh(1.0)
	var e := Engagement.instance()
	var travel := Travel.instance()
	var player := t._player as Player
	t._teleport(Vector3(0, 0, 3.9))
	for i in 10:
		e.harvested(&"carrot", Vector3.ZERO)
	t.check(GameState.money > 0 and not GameState.boosts.has("combo_speed"), "a harvest combo still pays coins, but gives no speed boost")
	player.auto_move = Vector3(0, 0, 3.9) + Vector3(-6, 0, 0)
	await t._sim(1.5)
	var early := player.velocity.length()
	await t._sim(3.0)
	var later := player.velocity.length()
	player.auto_move = null
	t.check(absf(later - early) < 0.25 or later <= early, "walking longer does not make the farmer faster (%.2f then %.2f m/s)" % [early, later])
	t.check(travel.get_node_or_null("FlowMeter") == null and travel.find_children("FlowMeter", "", true, false).is_empty(), "no flow meter beside the farmer")
	t.check(not "combo_speed_bonus" in Config.engagement, "the combo speed setting is gone")
	t._teleport(Vector3(0, 0, 3.9))
	await t._sim(0.2)
	t.check(is_equal_approx(travel.speed_mult(), Travel.CRUISE) and Travel.CRUISE > 1.0, "instead, the farmer always walks a little faster (x%.2f on grass)" % travel.speed_mult())


# ---------------------------------------------------------------- 5
func _lost_animals() -> void:
	print("\n[play-test 3] lost animals only of kinds the farm keeps")
	await t._fresh(1.0)
	var G := GameState
	var travel := Travel.instance()
	t.check(travel.lost_kinds().is_empty() and travel.spawn_lost(Vector3(3.0, 0, 8.8)) == null, "no lost animal before any pen is built")
	travel.set("_lost_in", 0.0)
	await t._sim(0.3)
	t.check(travel.lost_animal() == null, "the timer brings none either")
	G.unlocked["chicken_pen"] = true
	t.check(travel.lost_kinds() == ["chicken"], "with the Chicken Coop: hens")
	var kinds := {}
	for i in 12:
		var a := travel.spawn_lost(Vector3(3.0, 0, 8.8))
		kinds[travel.get("_lost_kind")] = true
		if a != null:
			travel.send_home()
	t.check(kinds.keys() == ["chicken"], "only hens get lost (%s)" % str(kinds.keys()))
	G.unlocked["pig_pen"] = true
	kinds = {}
	for i in 30:
		var a := travel.spawn_lost(Vector3(3.0, 0, 8.8))
		kinds[travel.get("_lost_kind")] = true
		if a != null:
			travel.send_home()
	t.check(kinds.has("chicken") and kinds.has("pig") and not kinds.has("cow") and not kinds.has("sheep"), "with the Pig Sty: hens and piglets, never a calf or a lamb (%s)" % str(kinds.keys()))
	G.unlocked.erase("chicken_pen")
	G.unlocked.erase("pig_pen")


# ---------------------------------------------------------------- 6
func _hud_tags() -> void:
	print("\n[play-test 3] no stray dash on the money and hearts tags")
	var img := (load("res://ui/theme/tag_paper.png") as Texture2D).get_image()
	var hole := img.get_pixel(14, 30)
	var paper := img.get_pixel(48, 30)
	t.check(hole.is_equal_approx(paper) or (absf(hole.r - paper.r) < 0.05 and absf(hole.g - paper.g) < 0.05 and absf(hole.b - paper.b) < 0.05),
		"the paper tag has no punched hole (it read as a dash on the HUD and the toasts)")


# ---------------------------------------------------------------- 7
func _badges() -> void:
	print("\n[play-test 3] small pad badges, and a setting to hide them")
	await t._fresh(1.0)
	var G := GameState
	G.unlock(&"block_2")
	G.unlock(&"seeds_corn")          # (play-test 8: Block 3 grows corn and waits for its seeds)
	await t._sim(0.5)
	var shelf := t._node("World/FarmStand/ShelfCarrot") as Shelf
	var badge: Badge = shelf.get("_badge")
	t.check(badge != null and badge.find_children("*", "Sprite3D", true, false).all(func(s: Sprite3D) -> bool:
		return s.texture == null or not s.texture.resource_path.ends_with("sign_badge.png")), "a shelf's count is a small paper badge, not a board on a stick")
	t.check(Badge.PILL_HEIGHT <= 0.35 and badge.width() < 0.9, "the badge is compact (%.2f x %.2f m)" % [badge.width(), Badge.PILL_HEIGHT])
	var pad := t._node("World/Pads/Pad_block_3") as UnlockPad
	var tags := pad.find_children("*", "Sprite3D", true, false).filter(func(s: Sprite3D) -> bool:
		return s.texture != null and s.texture.resource_path.ends_with("price_tag.png"))
	var price := pad.get("_price") as Badge
	t.check(tags.is_empty() and price != null and price._label.text.begins_with("$"), "an unlock pad shows its price on a small badge (%s), no signpost" % (price._label.text if price != null else "?"))
	# The setting hides them; the farmer still sees the ones next to him.
	t.check(ProfileManager.get_setting("pad_labels") == true, "pad labels are on by default")
	t._teleport(t.AWAY)
	await t._sim(0.2)
	ProfileManager.set_setting("pad_labels", false)
	await t._sim(0.2)
	t.check(not badge.is_shown() and not (pad.get("_title") as Label3D).visible, "with Pad labels off the badges and names are hidden")
	t._teleport(shelf.global_position + Vector3(0, 0, -1.4))
	await t._sim(0.3)
	t.check(badge.is_shown(), "the farmer standing near still sees the shelf's badge")
	t.check((pad.get("_tap") as Tappable).collision_layer == Tappable.LAYER, "and tapping a pad still opens its card")
	ProfileManager.set_setting("pad_labels", true)
	await t._sim(0.2)
	t.check(badge.is_shown(), "turned back on, they show again")
	var settings: Node = load("res://menus/settings.tscn").instantiate()
	t.add_child(settings)
	await t.get_tree().process_frame
	settings.call("show_page", "hud")      # play-test 13: on the HUD page
	t.check((settings.get("_toggles") as Dictionary).has("pad_labels"), "Settings > HUD has a Pad labels switch")
	settings.queue_free()


# ---------------------------------------------------------------- 9
func _plants() -> void:
	print("\n[play-test 3] tomato and kale plants look different")
	var tomato: CropData = null
	var berry: CropData = null
	for c: CropData in GameState.world_data.crops:
		if c.id == &"tomato":
			tomato = c
		if c.id == &"kale":
			berry = c
	var tb := MeshKit.build(Models.parts("crop_tomato")).get_aabb()
	var sb := MeshKit.build(Models.parts("crop_kale")).get_aabb()
	t.check(tb.size.y > 0.95 and tb.size.y > tb.size.x * 1.6, "the tomato is a tall staked vine (%.2f m high, %.2f m wide)" % [tb.size.y, tb.size.x])
	# (play-test 24: the bed that grew strawberries, a low rosette with white
	# flowers, grows kale: a wide crown of blue-green leaves on a bare stalk)
	t.check(sb.size.y > 0.75 and sb.size.x > 0.8 and sb.size.x > tb.size.x * 1.2, "the kale is a wide crown on its stalk (%.2f m high, %.2f m wide; the tomato is %.2f m wide)" % [sb.size.y, sb.size.x, tb.size.x])
	# Growing plants are the ripe model, scaled: the shapes keep their proportions.
	t.check(tb.size.y / tb.size.x > 1.5 * sb.size.y / sb.size.x, "so they differ at every size while growing (%.2f against %.2f)" % [tb.size.y / tb.size.x, sb.size.y / sb.size.x])
	var reds := Models.parts("crop_kale").filter(func(p: Dictionary) -> bool: return (p["c"] as Color).is_equal_approx(Models.RED))
	var leaves := Models.parts("crop_kale").filter(func(p: Dictionary) -> bool: return [Models.KALE, Models.KALE_L, Models.KALE_D].has(p["c"] as Color))
	t.check(reds.is_empty() and leaves.size() >= 7 and Models.parts("crop_tomato").any(func(p: Dictionary) -> bool: return (p["c"] as Color).is_equal_approx(Models.RED)),
		"the kale is all blue-green leaves (%d), the tomato has its red fruit" % leaves.size())
	var whites := Models.parts("crop_potato").filter(func(p: Dictionary) -> bool: return (p["c"] as Color).is_equal_approx(Models.WHITE))
	t.check(whites.size() >= 5, "the white flowers are the potato plant's (%d petals)" % whites.size())
	t.check(tomato != null and berry != null and tomato.sprout_scene.resource_path.ends_with("crop_sprout_tomato.tscn") and berry.sprout_scene.resource_path.ends_with("crop_sprout_kale.tscn"),
		"each has its own seedling (a tomato seedling on a cane, a tiny kale rosette)")
	var ts := MeshKit.build(Models.parts("crop_sprout_tomato")).get_aabb()
	var ss := MeshKit.build(Models.parts("crop_sprout_kale")).get_aabb()
	t.check(ts.size.y > ss.size.y * 3.0, "the seedlings differ too (%.2f m and %.2f m high)" % [ts.size.y, ss.size.y])


# ---------------------------------------------------------------- 10
func _trash_mark() -> void:
	print("\n[play-test 3] the trash mark only on the bin's pad (play-test 16: not on the bin)")
	await t._fresh(1.0)
	var ok := true
	var n := 0
	for b in t.get_tree().get_nodes_in_group("bins"):
		n += 1
		var marks := 0
		for s in (b as Node).find_children("*", "Sprite3D", true, false):
			var spr := s as Sprite3D
			if spr.texture != null and spr.texture.resource_path.ends_with("trash.png"):
				marks += 1
				# Lying flat on the pad's tile: its face points up.
				if spr.global_transform.basis.z.normalized().y < 0.9 or not spr.get_parent().get_parent() is PadTile:
					ok = false
		if marks != 1:
			ok = false
	t.check(n >= 1 and ok, "every Compost Bin has one trash mark, on its pad, none on the bin (%d bins)" % n)
