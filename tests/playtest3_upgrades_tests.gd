extends RefCounted
## Play-test 3: no upgrades menu. Every upgrade category is sold at one
## building (a door mat in front of it), workers are hired at the Workers Hut,
## which has room for a few of them per level.
## Called by tests/v5_tests.gd (also with --v5).

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _no_menu()
	await _stations()
	await _mat_opens()
	await _hiring()
	await _hut_room()
	_migration()


func _hud() -> Node:
	return t.get_tree().get_first_node_in_group("hud")


func _panel() -> FitPanel:
	return _hud().call("upgrade_panel")


func _station(n: String) -> UpgradeStation:
	return t._node("World/Stations/" + n) as UpgradeStation


## Ids of the upgrade rows in the open panel, on every tab.
func _row_ids(panel: FitPanel) -> Array:
	var out: Array = []
	for tab: String in panel.call("tabs"):
		panel.call("_select_tab", tab)
		for row in panel.find_children("*", "", true, false):
			var n := String(row.name)
			for prefix in ["Packet_", "Later_"]:
				if n.begins_with(prefix):
					out.append(StringName(n.trim_prefix(prefix)))
	return out


## The ground rectangle (x, z) a box covers, shrunk 5 cm so touching edges do not count.
func _box_rect(xf: Transform3D, size: Vector3, offset: Vector3) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for sx in [-0.5, 0.5]:
		for sz in [-0.5, 0.5]:
			var p := xf * (offset + Vector3(size.x * sx, 0, size.z * sz))
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	return Rect2(lo, hi - lo).grow(-0.05)


func _no_menu() -> void:
	print("\n[play-test 3] no upgrades menu, no worker pads")
	await t._fresh(1.0)
	var hud := _hud()
	t.check(hud.get("_upgrade_btn") == null, "the HUD has no Upgrades button")
	var toolbar_ok := true
	for b in hud.find_children("*", "Button", true, false):
		if String(b.name).to_lower().contains("upgrade"):
			toolbar_ok = false
	t.check(toolbar_ok, "no HUD button opens a farm-wide upgrade menu")
	var worker_pads := 0
	for pad: UnlockPad in t.get_tree().get_nodes_in_group("unlock_pads"):
		if pad.data != null and pad.data.kind == &"worker":
			worker_pads += 1
	t.check(worker_pads == 0 and t._main.get_node_or_null("World/Pads/Pad_harvester_carrot_1") == null,
		"no worker is hired from a pad on the map (%d worker pads)" % worker_pads)
	# Every upgrade is sold at exactly one building.
	var sold := {}
	for st: UpgradeStation in t.get_tree().get_nodes_in_group("upgrade_stations"):
		for u in st.upgrades():
			sold[u.id] = int(sold.get(u.id, 0)) + 1
	var once := true
	for u in GameState.upgrade_order:
		if int(sold.get(u.id, 0)) != 1:
			once = false
			print("      %s is sold at %d buildings" % [u.id, int(sold.get(u.id, 0))])
	t.check(once, "every upgrade is sold at exactly one building (%d upgrades)" % GameState.upgrade_order.size())
	# A mat is not where the farmer stops to work (a shelf, tray, till or pad):
	# standing there would open the panel all the time.
	var clash: Array = []
	for st: UpgradeStation in t.get_tree().get_nodes_in_group("upgrade_stations"):
		var mat := _box_rect(st.global_transform, Vector3(UpgradeStation.MAT_SIZE.x, 1, UpgradeStation.MAT_SIZE.y), Vector3.ZERO)
		for a in t._main.find_children("*", "Area3D", true, false):
			var area := a as Area3D
			# (The building's own restoration pad is done before its mat opens.)
			if st.is_ancestor_of(area) or (area.collision_mask & 2) == 0 or (st.building() is RestorationSite and st.building().is_ancestor_of(area)):
				continue
			for c in area.get_children():
				if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
					var r := _box_rect(area.global_transform, ((c as CollisionShape3D).shape as BoxShape3D).size, (c as CollisionShape3D).position)
					if r.intersects(mat):
						clash.append("%s/%s" % [st.name, area.get_parent().name])
	t.check(clash.is_empty(), "no door mat lies on a shelf, tray, till or pad zone (%s)" % ", ".join(clash))
	var seed := t._node("World/Buildings/SeedShed") as Node3D
	t.check(seed != null and seed.is_visible_in_tree() and _station("SeedShed").tabs.has("Fields"), "the new Seed Shed stands from the start and sells the field upgrades")


func _stations() -> void:
	print("\n[play-test 3] each building sells its own upgrades")
	await t._fresh(1.0)
	GameState.add_money(100000)
	var home := _station("Farmhouse")
	t.check(home.is_open() and _station("SeedShed").is_open() and _station("Counter").is_open(), "the Farmhouse, the Seed Shed and the Farm Stand counter sell from the start")
	t.check(not _station("WorkersHut").is_open() and not _station("OldBarn").is_open() and not _station("LoadingBay").is_open(),
		"the Workers Hut, Old Barn and Loading Bay sell once they are built")
	var team: UpgradeData = GameState.upgrade_defs[&"bigger_hut"]
	t.check(not GameState.upgrade_available(team), "no Workers Hut upgrade is offered before the hut stands")
	# Build everything, so every station is open and every upgrade on offer.
	for u in GameState.unlock_order:
		if u.kind != &"worker" and u.kind != &"preplaced":
			GameState.unlock(u.id)
	for r in GameState.restoration_order:
		GameState.unlock(StringName("restore_" + String(r.id)))
	await t._sim(1.5)
	await t._sim(0.5)
	# The farmer can walk onto every mat.
	var stuck: Array = []
	var map := (t._main as Node3D).get_world_3d().navigation_map
	for st: UpgradeStation in t.get_tree().get_nodes_in_group("upgrade_stations"):
		var path := NavigationServer3D.map_get_path(map, (t._player as Node3D).global_position, st.global_position, true)
		if path.is_empty() or Vector2(path[path.size() - 1].x - st.global_position.x, path[path.size() - 1].z - st.global_position.z).length() > 0.5:
			stuck.append(String(st.name))
	t.check(stuck.is_empty(), "the farmer can walk onto every door mat (%s)" % ", ".join(stuck))
	var panel := _panel()
	var all_ok := true
	for st: UpgradeStation in t.get_tree().get_nodes_in_group("upgrade_stations"):
		_hud().call("open_station", st)
		await t._sim(0.1)
		var ids := _row_ids(panel)
		var ok: bool = panel.is_open() and (panel.call("station") as UpgradeStation) == st and not ids.is_empty()
		for id: StringName in ids:
			if not st.tabs.has((GameState.upgrade_defs[id] as UpgradeData).tab):
				ok = false
		t.check(ok, "%s: opens with its own upgrades only (%d rows: %s)" % [st.title, ids.size(), ", ".join(ids.slice(0, 4))])
		all_ok = all_ok and ok
		panel.close()
		await t._sim(0.05)
	# A building with its own card gets an Upgrades button on it.
	var info: InfoCard = _hud().call("info_card")
	var site_tap := (t._node("World/Sites/SiteFarmhouse") as Node).find_child("Tappable", false, false) as Tappable
	if site_tap != null:
		info.open(site_tap)
		await t._sim(0.1)
		var has_button := false
		for b in info.find_children("*", "Button", true, false):
			has_button = has_button or (b as Button).text == "Upgrades"
		t.check(has_button, "the Farmhouse card has an Upgrades button")
		info.close()


func _mat_opens() -> void:
	print("\n[play-test 3] stepping on a door mat opens that building's upgrades")
	await t._fresh(1.0)
	await t._sim(0.3)
	var panel := _panel()
	var mat := _station("SeedShed")
	t._teleport(mat.global_position)
	await t._sim(1.0)
	t.check(panel.is_open() and (panel.call("station") as UpgradeStation) == mat and (panel.call("tabs") as Array) == ["Fields"],
		"standing on the Seed Shed's mat opens the Seed Shed's panel (field upgrades only)")
	panel.close()
	await t._sim(0.6)
	t.check(not panel.is_open(), "it opens once per visit: closing it while still on the mat keeps it closed")
	t._teleport(mat.global_position + Vector3(0, 0, 4))
	await t._sim(0.3)
	t._teleport(_station("Farmhouse").global_position)
	await t._sim(1.0)
	t.check(panel.is_open() and (panel.call("tabs") as Array).has("Player"), "the Farmhouse's mat opens the farmer and farm upgrades")
	panel.close()
	t._teleport(_station("WorkersHut").global_position)
	await t._sim(1.0)
	t.check(not panel.is_open(), "the Workers Hut's mat does nothing before the hut is built")


func _hiring() -> void:
	print("\n[play-test 3] workers are hired at the Workers Hut")
	await t._fresh(3.0)
	for id in [&"gate_golden_acres", &"wheat_field_1", &"helper_hut"]:
		GameState.unlock(id)
	await t._sim(0.6)
	GameState.money = 0     # goal rewards
	var hut := _station("WorkersHut")
	t.check(hut.is_open(), "the hut's mat is there once the hut is built")
	var u: UnlockData = GameState.unlocks[&"harvester_carrot_1"]
	t.check(GameState.open_jobs().has(u) and not GameState.can_hire(u), "the carrot harvester's job is listed; it is not free")
	GameState.add_money(GameState.remaining_cost(u))
	_hud().call("open_station", hut)
	await t._sim(0.1)
	var panel := _panel()
	var row := panel.find_child("Hire_harvester_carrot_1", true, false)
	var hire := row.find_child("Buy", true, false) as Button if row != null else null
	t.check(hire != null and not hire.disabled, "the hut's Hire tab lists the carrot harvester with a Hire button")
	if hire != null:
		hire.emit_signal("pressed")
	t.check(GameState.is_unlocked(u.id) and GameState.money == 0, "Hire pays the whole price and hires")
	await t._sim(0.2)
	var h := t._node(String(u.target_node)) as Helper
	t.check(h != null and h.is_visible_in_tree() and h.is_arriving() and h.global_position.distance_to(hut.door_position()) < 1.5,
		"the new worker appears at the hut's door")
	panel.call("_select_tab", "Team")
	t.check(panel.find_child("Team_" + String(h.name), true, false) != null, "the Team tab lists it with a Train button")
	panel.close()
	var waited := 0.0
	while h.is_arriving() and waited < 40.0:
		await t._sim(0.1)
		waited += 0.1
	# (Polled: it may have taken a step or two of work since.)
	t.check(not h.is_arriving() and waited < 40.0 and h.global_position.distance_to(h.job_place()) < 2.0,
		"it walks to its carrot field (%.0f s of game time, %.1f m from its spot)" % [waited, h.global_position.distance_to(h.job_place())])


func _hut_room() -> void:
	print("\n[play-test 3] the hut has room for a few workers; a Bigger Hut makes more")
	await t._fresh(4.0)
	for id in [&"gate_golden_acres", &"wheat_field_1", &"wheat_shelf", &"helper_hut", &"stone_mill", &"flour_shelf"]:
		GameState.unlock(id)
	GameState.add_money(100000)
	for id in [&"harvester_carrot_1", &"cashier", &"harvester_wheat_1"]:
		GameState.hire_worker(id)
	await t._sim(0.3)
	var next: UnlockData = GameState.unlocks[&"carrier_flour_shelf"]
	t.check(GameState.workers_hired() == 3 and GameState.worker_slots() == 3, "three workers fill the first hut (%d/%d)" % [GameState.workers_hired(), GameState.worker_slots()])
	t.check(GameState.open_jobs().has(next) and not GameState.can_hire(next) and not GameState.hire_worker(next.id),
		"a fourth worker cannot be hired while the hut is full")
	_hud().call("open_station", _station("WorkersHut"))
	await t._sim(0.1)
	var panel := _panel()
	var room := panel.find_child("Room", true, false) as Label
	var row := panel.find_child("Hire_carrier_flour_shelf", true, false)
	var hire := row.find_child("Buy", true, false) as Button if row != null else null
	t.check(room != null and room.text == "Workers 3/3" and hire != null and hire.disabled, "the panel says Workers 3/3 and its Hire button waits")
	var hut := t._node("World/Buildings/HelperHut") as Node3D
	t.check(GameState.buy_upgrade(&"bigger_hut"), "the Bigger Hut is sold at the hut")
	await t._sim(0.2)
	t.check(GameState.worker_slots() == 6 and GameState.can_hire(next), "a Bigger Hut makes room for 3 more workers")
	row = panel.find_child("Hire_carrier_flour_shelf", true, false)
	hire = row.find_child("Buy", true, false) as Button if row != null else null
	room = panel.find_child("Room", true, false) as Label
	t.check(hire != null and not hire.disabled and room.text == "Workers 3/6", "the Hire button can be pressed now (%s)" % room.text)
	t.check(hut.get_node_or_null("Level1") != null, "the hut grows with its level")
	panel.close()
	# All the workers fit in the biggest hut.
	var u: UpgradeData = GameState.upgrade_defs[&"bigger_hut"]
	var total := 0
	for w in GameState.unlock_order:
		if w.kind == &"worker":
			total += 1
	t.check(int(Config.BASE_STATS["worker_slots"] + u.effect_per_level * u.max_level) >= total,
		"the biggest hut has room for every worker (%d)" % total)


func _migration() -> void:
	print("\n[play-test 3] v6 -> v7 save migration")
	var v6 := {"version": 6, "money": 100, "hearts": 2, "farm_name": "Test", "busy_level": 2,
		"unlocked": ["start", "gate_golden_acres", "helper_hut", "harvester_carrot_1", "cashier", "wheat_field_1", "wheat_shelf",
			"stone_mill", "flour_shelf", "harvester_wheat_1", "carrier_flour_shelf", "gate_red_rows"],
		"upgrades": {"bigger_basket": 2, "stand_level": 3, "team_spirit": 1},
		"helper_levels": {"HarvesterCarrot1": 3}, "partial_payments": {"harvester_tomato_1": 50},
		"settings": {}, "saved_at_unix": int(Time.get_unix_time_from_system())}
	var data := SaveManager.migrate(v6.duplicate(true))
	t.check(int(data["version"]) == Config.SAVE_VERSION, "a v6 save migrates to the current version")
	var ups: Dictionary = data["upgrades"]
	t.check(int(ups.get("bigger_basket", 0)) == 2 and int(ups.get("stand_level", 0)) == 3 and int(ups.get("team_spirit", 0)) == 1,
		"every upgrade level is kept")
	t.check((data["unlocked"] as Array).size() == 12 and int(data["money"]) == 100 and int((data["helper_levels"] as Dictionary).get("HarvesterCarrot1", 0)) == 3,
		"every worker, unlock, helper level and the money are kept")
	t.check(int(ups.get("bigger_hut", 0)) == 1, "four workers: the hut starts one level bigger, free (%d)" % int(ups.get("bigger_hut", 0)))
	t.check(int((data["partial_payments"] as Dictionary).get("harvester_tomato_1", 0)) == 50, "money paid into a worker's pad still counts")
	var few := SaveManager.migrate({"version": 6, "money": 0, "unlocked": ["start", "helper_hut", "cashier"], "upgrades": {}, "settings": {}})
	t.check(int((few["upgrades"] as Dictionary).get("bigger_hut", 0)) == 0, "a farm with room to spare keeps the first hut")
	var all_workers: Array = ["start"]
	for u in GameState.unlock_order:
		if u.kind == &"worker":
			all_workers.append(String(u.id))
	var full := SaveManager.migrate({"version": 6, "money": 0, "unlocked": all_workers, "upgrades": {"bigger_hut": 0}, "settings": {}})
	var lvl := int((full["upgrades"] as Dictionary).get("bigger_hut", 0))
	GameState.upgrades = full["upgrades"]
	GameState.set("_stat_cache", {})
	t.check(GameState.worker_slots() >= all_workers.size() - 1, "every worker of a finished farm fits (hut level %d, room %d)" % [lvl, GameState.worker_slots()])
	GameState.upgrades = {}
	GameState.set("_stat_cache", {})
