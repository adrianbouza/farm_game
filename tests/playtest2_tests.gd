extends RefCounted
## Play-test 2 fixes: the railway clear of the fence, the Harbour as a project
## with cargo ships, and helpers that level up one by one.
## Called by test_runner (also with --v5).

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _harbour()
	await _market_hall()
	await _helper_levels()
	_migration()


## A point is blocked for the farmer when a fence (or any solid body) is there.
func _solid_at(p: Vector3) -> bool:
	var space := (t._main as Node3D).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.3
	q.shape = s
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.6, 0))
	q.collision_mask = 1
	return not space.intersect_shape(q, 4).is_empty()


func _harbour() -> void:
	print("\n[play-test 2] the Harbour project and the cargo ship")
	await t._fresh(1.0)
	var G := GameState
	var r: RestorationData = null
	for x in G.restoration_order:
		if x.id == &"harbour":
			r = x
	t.check(r != null and r.prerequisites.has(&"horreo_3"), "the Harbour is a restoration project again (after the third hórreo)")
	t.check(G.vehicles.has(&"cargo_ship"), "a cargo ship takes orders")
	var site := t._node("World/Sites/SiteHarbour") as Node3D
	var bay := t._node("World/Orders/ShipBay") as Node3D
	t.check(site != null and bay != null and not bay.visible, "the ship's quay waits for the Harbour")
	# The yard is open from the road: the fence has a gap and the build pad is inside the walls.
	var walk: Rect2 = (t._node("World/Ground") as Ground).walk_rect
	var pad := site.to_global(site.get("pad_offset") as Vector3)
	t.check(walk.has_point(Vector2(pad.x, pad.z)) and pad.z > 28.0, "the Harbour's build pad is in the walkable harbour yard (%.1f, %.1f)" % [pad.x, pad.z])
	# (Play-test 5: the road and the yard lie further south.)
	t.check(not _solid_at(Vector3(34.0, 0, 28.0)) and _solid_at(Vector3(30.0, 0, 28.0)), "the south fence has a gate into the harbour yard")
	# The farmer really walks there: out of the yard onto the road, along it and through the gate.
	var player := t._player as Player
	t._teleport(Vector3(24.0, 0, 16.0))
	player.auto_move = Vector3(27.0, 0, 24.5)
	await t._sim(2.5)
	player.auto_move = Vector3(34.0, 0, 24.5)
	await t._sim(2.5)
	player.auto_move = pad
	await t._sim(3.0)
	t.check(player.global_position.distance_to(Vector3(pad.x, 0, pad.z)) < 1.5, "the farmer can walk from the farm to the Harbour pad (%.1f m away)" % player.global_position.distance_to(Vector3(pad.x, 0, pad.z)))
	player.auto_move = null
	# Built: the quay opens and every container slot is on the quay side of the yard.
	for u in G.unlock_order:
		if u.kind != &"worker":
			G.unlock(u.id)
	for x in G.restoration_order:
		if x.id != &"train_station":
			G.complete_restoration(x.id)
	await t._sim(0.5)
	t.check(bay.visible, "restoring the Harbour brings the cargo ship's quay")
	var slots_ok := true
	for i in 4:
		var sp := bay.to_global(Vector3((i - 1.5) * float(bay.get("slot_spacing")), 0, float(bay.get("slot_offset"))))
		if not walk.has_point(Vector2(sp.x, sp.z)) or sp.x < 37.0 or sp.x > 41.0 or sp.z < 28.0 or sp.z > 42.0:
			slots_ok = false
			print("    slot %d at %s" % [i, sp])
	t.check(slots_ok, "the ship's four container slots are on the quay, inside the yard")


func _market_hall() -> void:
	print("\n[play-test 2] the market hall")
	await t._fresh(1.0)
	var G := GameState
	var shelves: Array = t._main.find_children("Shelf*", "Shelf", true, false)
	var closest := 99.0
	for a: Shelf in shelves:
		for b: Shelf in shelves:
			if a != b:
				closest = minf(closest, a.global_position.distance_to(b.global_position))
	t.check(shelves.size() == 17 and closest >= 2.6, "17 shelves, at least 2.6 m apart so their signs do not overlap (%.2f m)" % closest)
	var look := t._node("World/StandBuilding") as StageBuilding
	var walls := func() -> int: return look.find_children("*", "StaticBody3D", true, false).size()
	t.check(walls.call() == 0, "the Roadside Stand has no walls")
	G.add_money(1 << 30)
	for i in 3:
		G.buy_upgrade(&"stand_level")
	G.unlock(&"stand_stall")
	await t._sim(0.4)
	# Play-test 5: doors on the farm side and one in each other wall (play-test 6:
	# the seed corner moved out to the Seed Hut, so there is no divider any more).
	var doors := {}
	for d: Array in StageBuilding.DOORS:
		doors[d[0]] = int(doors.get(d[0], 0)) + 1
	t.check(walls.call() == StageBuilding.wall_segments().size() and doors.size() == 4, "the Farm Stall is walled in, with a door in each wall (%d wall pieces)" % walls.call())
	G.unlock(&"stand_shop")
	G.unlock(&"stand_store")
	await t._sim(0.4)
	# Play-test 3: a real roof that fades while the farmer is inside (playtest3_layout_tests);
	# play-test 6: glazed, panes in a frame (not the old see-through GlassRoof).
	t.check(look.find_child("Roof", true, false) != null and look.find_child("GlassRoof", true, false) == null, "the Country Store has a roof")
	# Customers come in through the door and buy from the back row too.
	for u in G.unlock_order:
		if u.kind != &"worker":
			G.unlock(u.id)
	await t._sim(0.5)
	var back := [t._node("World/FarmStand/ShelfCarrot") as Shelf, t._node("World/FarmStand/ShelfPumpkin") as Shelf]
	var sold0 := int(G.sold_total.get("carrot", 0)) + int(G.sold_total.get("pumpkin", 0))
	t._teleport(t._node("World/FarmStand/Checkout").call("serve_position"))
	Engine.time_scale = 4.0
	# Which shelf a customer wants is random: wait until five have bought from
	# the back row (usually within 60 s; a fixed 60 s saw only 2 once).
	var took := 0
	for i in 120:
		for s: Shelf in back:
			while s.has_space_for(s.item.id):
				s.push(s.item.id)
		await t._sim(1.0)
		took += 1
		if int(G.sold_total.get("carrot", 0)) + int(G.sold_total.get("pumpkin", 0)) - sold0 >= 5:
			break
	Engine.time_scale = 1.0
	var sold := int(G.sold_total.get("carrot", 0)) + int(G.sold_total.get("pumpkin", 0)) - sold0
	var till := t._node("World/FarmStand/Checkout") as Checkout
	t.check(sold >= 5, "customers walk in through the door and buy from the back row (%d sold in %d s; %d customers, %d in the queue, the till %s)" % [
		sold, took, t.get_tree().get_nodes_in_group("customers").size(), till.queue.size(), "attended" if till.is_attended() else "left alone"])


func _helper_levels() -> void:
	print("\n[play-test 2] helpers level up one by one")
	await t._fresh(1.0)
	var G := GameState
	G.unlock(&"block_2")
	G.unlock(&"helper_hut")
	G.unlock(&"harvester_carrot_1")
	await t._sim(0.8)
	var h := t._node("World/Helpers/HarvesterCarrot1") as Helper
	# (play-test 21: it jogs in from its pad first; play-test 22: as fast as a
	# worker goes, and its own pace is set on the step after it gets there)
	var waited := 0.0
	while h.is_arriving() and waited < 40.0:
		await t._sim(0.25)
		waited += 0.25
	await t._sim(0.2)
	t.check(h.level() == 1 and is_equal_approx(h.level_mult(), 0.55), "a new helper starts at level 1, slow (x%.2f)" % h.level_mult())
	t.check(h.speed < Config.BASE_STATS["player_speed"] * 0.5, "a new helper walks well under half the farmer's speed (%.2f m/s)" % h.speed)
	t.check(G.upgrade_order.all(func(u: UpgradeData) -> bool: return u.id != &"helper_boots" and u.id != &"helper_bags"), "no farm-wide Helper Boots or Helper Bags")
	var cost := G.helper_level_cost("HarvesterCarrot1")
	t.check(cost >= Config.HELPER_LEVEL_MIN_COST and cost < G.unlocks[&"harvester_carrot_1"].money_cost, "level 2 costs less than hiring ($%d)" % cost)
	G.money = 0
	var card: Dictionary = h._info()
	var row: Dictionary = card["rows"][0]
	t.check(row.has("button") and String(row["button"]["text"]).begins_with("Train") and bool(row["button"]["disabled"]), "the helper's card has a Train button, greyed out without the money")
	G.money = cost - 1
	t.check(not h.train() and h.level() == 1 and G.money == cost - 1, "training needs the money")
	G.money = cost
	var carry := h._carry_capacity()
	t.check(h.train() and h.level() == 2 and G.money == 0, "training a helper takes its price and raises its level")
	t.check(h._carry_capacity() == carry + Config.HELPER_LEVEL_CARRY, "each level carries %d more" % Config.HELPER_LEVEL_CARRY)
	await t._sim(0.2)
	t.check(is_equal_approx(h.speed, G.get_stat("helper_speed") * G.get_stat("helper_speed_mult") * 0.75), "level 2 walks faster (%.2f m/s)" % h.speed)
	t.check(G.helper_level_cost("HarvesterCarrot1") > cost, "the next level costs more")
	# Only this helper got better.
	G.unlock(&"seeds_wheat")
	G.unlock(&"wheat_shelf")
	G.unlock(&"cashier")
	await t._sim(0.5)
	t.check(G.helper_level("Cashier") == 1, "other helpers keep their own level")
	var checkout := t.get_tree().get_first_node_in_group("checkout") as Checkout
	if checkout == null:
		checkout = t._main.find_children("*", "Checkout", true, false)[0] if not t._main.find_children("*", "Checkout", true, false).is_empty() else null
	await t._sim(12.0)
	t.check(checkout != null and is_equal_approx(checkout.cashier_mult, 0.55), "a level 1 cashier serves slower when the farmer is away")
	G.money = 1 << 40
	for i in 10:
		h.train()
	t.check(h.level() == Config.HELPER_LEVEL_MAX and G.helper_level_cost("HarvesterCarrot1") == 0 and not (h._info()["rows"][0] as Dictionary).has("button"),
		"a helper stops at level %d and the button goes away" % Config.HELPER_LEVEL_MAX)
	# Levels are saved.
	var data := SaveManager.build_save()
	t.check(int((data["helper_levels"] as Dictionary).get("HarvesterCarrot1", 0)) == Config.HELPER_LEVEL_MAX, "helper levels are saved")
	G.reset_state()
	SaveManager.apply_save(JSON.parse_string(JSON.stringify(data)), false)
	t.check(G.helper_level("HarvesterCarrot1") == Config.HELPER_LEVEL_MAX and G.helper_level("Cashier") == 1, "and loaded")


func _migration() -> void:
	print("\n[play-test 2] v5 -> v6 save migration")
	var v5 := {"version": 5, "money": 100, "hearts": 0, "farm_name": "Test", "busy_level": 2,
		"unlocked": ["start", "gate_golden_acres", "helper_hut", "harvester_carrot_1", "cashier", "wheat_field_1", "wheat_shelf"],
		"upgrades": {"helper_boots": 3, "helper_bags": 1, "bigger_basket": 2}, "settings": {},
		"saved_at_unix": int(Time.get_unix_time_from_system())}
	var data := SaveManager.migrate(v5.duplicate(true))
	t.check(int(data["version"]) == Config.SAVE_VERSION and Config.SAVE_VERSION >= 6, "saves are version 6 or later")
	t.check(int(data["money"]) == 100 + 90 + 70, "Helper Boots (3 levels, $90) and Helper Bags (1 level, $70) are paid back ($%d)" % (int(data["money"]) - 100))
	var ups: Dictionary = data["upgrades"]
	t.check(not ups.has("helper_boots") and not ups.has("helper_bags") and int(ups.get("bigger_basket", 0)) == 2, "the old helper upgrades are gone, others kept")
	var lv: Dictionary = data["helper_levels"]
	t.check(int(lv.get("HarvesterCarrot1", 0)) == Config.HELPER_LEVEL_MIGRATED and int(lv.get("Cashier", 0)) == Config.HELPER_LEVEL_MIGRATED and lv.size() == 2,
		"helpers already hired keep their pace (level %d); nobody else gets a level" % Config.HELPER_LEVEL_MIGRATED)
	t.check(int((data["flags"] as Dictionary).get("v6_refund", -1)) == 160, "the farm is told what came back")
