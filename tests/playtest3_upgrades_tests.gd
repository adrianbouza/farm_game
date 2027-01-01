extends RefCounted
## Play-test 3: every upgrade category is sold at one building, workers are
## hired at the Workers Hut, which has room for a few of them per level.
## Play-test 5: no door mats. A building's card has an Upgrades button, and
## the toolbar's hammer opens a menu of every building.
## Called by tests/v5_tests.gd (also with --v5).

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _no_menu()
	await _stations()
	await _card_opens()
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
	print("\n[play-test 3] one building per upgrade; (play-test 21) a pad for every worker")
	await t._fresh(1.0)
	var worker_pads := 0
	for pad: UnlockPad in t.get_tree().get_nodes_in_group("unlock_pads"):
		if pad.data != null and pad.data.kind == &"worker":
			worker_pads += 1
	var workers := GameState.unlock_order.filter(func(u: UnlockData) -> bool: return u.kind == &"worker").size()
	t.check(worker_pads == workers and t._main.get_node_or_null("World/Pads/Pad_field_hand_1") != null,
		"every worker is hired on a pad on the map (%d pads, %d workers)" % [worker_pads, workers])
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
	var mats := 0
	for st: UpgradeStation in t.get_tree().get_nodes_in_group("upgrade_stations"):
		mats += st.find_children("*", "Area3D", true, false).size()
	t.check(mats == 0, "no station has a mat to stand on (play-test 5)")
	t.check(t._node("World/Buildings/SeedHut").is_visible_in_tree() and _station("SeedHut").tabs.has("Fields"), "the Seed Hut is open from the start and sells the field upgrades")


func _stations() -> void:
	print("\n[play-test 3] each building sells its own upgrades")
	await t._fresh(1.0)
	GameState.add_money(100000)
	var home := _station("Farmhouse")
	t.check(home.is_open() and _station("SeedHut").is_open() and _station("Counter").is_open(), "the Farmhouse, the Seed Hut and the Farm Stand counter sell from the start")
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
	t.check(UpgradeStation.open_stations(t.get_tree()).size() == t.get_tree().get_nodes_in_group("upgrade_stations").size(),
		"on a finished farm every station is in the Upgrades menu")


## Presses the Upgrades button of a building's info card.
func _tap_upgrades(building: Node) -> bool:
	var info: InfoCard = _hud().call("info_card")
	var tap := building.find_child("Tappable", true, false) as Tappable
	if tap == null:
		return false
	info.open(tap)
	await t._sim(0.15)
	for b in info.find_children("*", "Button", true, false):
		if (b as Button).text == "Upgrades" and (b as Button).is_visible_in_tree():
			(b as Button).pressed.emit()
			await t._sim(0.2)
			return true
	info.close()
	return false


func _card_opens() -> void:
	print("\n[play-test 5] a building's card opens that building's upgrades")
	await t._fresh(1.0)
	await t._sim(0.3)
	var panel := _panel()
	var pressed: bool = await _tap_upgrades(t._node("World/Buildings/SeedHut/StallCarrot"))
	t.check(pressed and panel.is_open() and (panel.call("station") as UpgradeStation) == _station("SeedHut") and (panel.call("tabs") as Array) == ["Fields"],
		"a seed counter's card opens the Seed Hut's panel (field upgrades only)")
	panel.close()
	await t._sim(0.3)
	pressed = await _tap_upgrades(t._node("World/Buildings/Farmhouse"))
	t.check(pressed and panel.is_open() and (panel.call("tabs") as Array).has("Player"), "the Farmhouse's card opens the farmer and farm upgrades")
	panel.close()
	await t._sim(0.3)
	t.check(UpgradeStation.for_building(t._node("World/Buildings/HelperHut")) == null and not _station("WorkersHut").is_open(),
		"the Workers Hut sells nothing before it is built")
	# Walking past a building opens nothing.
	t._teleport(_station("Farmhouse").global_position)
	await t._sim(1.0)
	t.check(not panel.is_open(), "walking up to a building opens no panel")


func _hiring() -> void:
	print("\n[play-test 21] workers are hired on a pad beside their work; the hut trains them")
	await t._fresh(3.0)
	for id in [&"block_2", &"seeds_corn", &"helper_hut"]:
		GameState.unlock(id)
	await t._sim(0.6)
	GameState.money = 0     # goal rewards
	var pad := t._node("World/Pads/Pad_field_hand_1") as UnlockPad
	var hut := _station("WorkersHut")
	t.check(hut.is_open() and not hut.panel_tabs().has("Hire") and hut.panel_tabs().has("Team"),
		"the hut's panel has the Team and its own upgrades, no Hire tab (%s)" % str(hut.panel_tabs()))
	var u: UnlockData = GameState.unlocks[&"field_hand_1"]
	var carrots := t._node("World/Fields/Block1") as Node3D
	t.check(pad != null and pad.is_shown() and not pad.is_locked() and pad.global_position.distance_to(carrots.global_position) < 12.0,
		"the carrot harvester's pad stands by the carrot column (%.1f m from block 1)" % (pad.global_position.distance_to(carrots.global_position) if pad != null and carrots != null else -1.0))
	var price := GameState.remaining_cost(u)
	GameState.add_money(price)
	# What leaves the wallet is counted (money also comes in meanwhile: goal
	# rewards, a lucky parcel, a combo).
	var spent := [0, GameState.money]
	var count_spent := func(m: int) -> void:
		spent[0] += maxi(0, spent[1] - m)
		spent[1] = m
	EventBus.money_changed.connect(count_spent)
	var pad_at := pad.global_position      # (the pad is gone once the worker is hired)
	t._teleport(pad_at)
	var waited := 0.0
	while not GameState.is_unlocked(u.id) and waited < 8.0:
		await t._sim(0.25)
		waited += 0.25
	EventBus.money_changed.disconnect(count_spent)
	t.check(GameState.is_unlocked(u.id) and spent[0] == price, "standing on it pays the price ($%d of $%d) and hires (%.1f s)" % [spent[0], price, waited])
	await t._sim(0.2)
	var h := t._node(String(u.target_node)) as Helper
	t.check(h != null and h.is_visible_in_tree() and h.is_arriving() and h.global_position.distance_to(pad_at) < 2.5,
		"the new worker appears on its pad, beside the farmer")
	_hud().call("open_station", hut)
	await t._sim(0.1)
	var panel := _panel()
	t.check(panel.find_child("Team_" + String(h.name), true, false) != null, "the hut's Team tab lists it with a Train button")
	panel.close()
	waited = 0.0
	while h.is_arriving() and waited < 40.0:
		await t._sim(0.1)
		waited += 0.1
	# (Polled: it may have taken a step or two of work since.)
	t.check(not h.is_arriving() and waited < 40.0 and h.global_position.distance_to(h.job_place()) < 2.0,
		"it walks to its carrot field (%.0f s of game time, %.1f m from its spot)" % [waited, h.global_position.distance_to(h.job_place())])


func _hut_room() -> void:
	print("\n[play-test 3] the hut has room for a few workers; a Bigger Hut makes more")
	await t._fresh(4.0)
	for id in [&"block_2", &"seeds_corn", &"corn_shelf", &"helper_hut", &"stone_mill", &"flour_shelf"]:
		GameState.unlock(id)
	GameState.add_money(100000)
	for id in [&"field_hand_1", &"cashier", &"field_hand_2"]:
		GameState.hire_worker(id)
	await t._sim(0.3)
	var next: UnlockData = GameState.unlocks[&"carrier_flour_shelf"]
	t.check(GameState.workers_hired() == 3 and GameState.worker_slots() == 3, "three workers fill the first hut (%d/%d)" % [GameState.workers_hired(), GameState.worker_slots()])
	t.check(GameState.open_jobs().has(next) and not GameState.can_hire(next) and not GameState.hire_worker(next.id),
		"a fourth worker cannot be hired while the hut is full")
	# Play-test 21: its pad stands by the Stone Mill, waiting for a bed.
	var pad := t._node("World/Pads/Pad_carrier_flour_shelf") as UnlockPad
	# (only what leaves the wallet counts: money also comes in meanwhile)
	var spent := [0, GameState.money]
	var count_spent := func(m: int) -> void:
		spent[0] += maxi(0, spent[1] - m)
		spent[1] = m
	EventBus.money_changed.connect(count_spent)
	t._teleport(pad.global_position)
	await t._sim(2.5)
	EventBus.money_changed.disconnect(count_spent)
	t.check(pad.is_shown() and pad.is_locked() and GameState.waiting_for(next).begins_with(tr("Bigger Hut")) and spent[0] == 0
		and GameState.remaining_cost(next) == next.money_cost,
		"its pad waits for a Bigger Hut and takes nothing (%s, $%d spent)" % [GameState.waiting_for(next), spent[0]])
	t._teleport(Vector3(0, 0, 14))
	_hud().call("open_station", _station("WorkersHut"))
	await t._sim(0.1)
	var panel := _panel()
	var room := panel.find_child("Room", true, false) as Label
	t.check(room != null and room.text == "Workers 3/3", "the hut's panel says Workers 3/3")
	var hut := t._node("World/Buildings/HelperHut") as Node3D
	# Play-test 12: its first level also takes a few logs.
	var mats := GameState.upgrade_materials(GameState.upgrade_defs[&"bigger_hut"], 0)
	for item: String in mats:
		for k in int(mats[item]):
			t._player.stack.push(StringName(item))
	t.check(GameState.buy_upgrade(&"bigger_hut"), "the Bigger Hut is sold at the hut")
	await t._sim(0.2)
	t.check(GameState.worker_slots() == 6 and GameState.can_hire(next), "a Bigger Hut makes room for 3 more workers")
	await t._sim(0.3)
	room = panel.find_child("Room", true, false) as Label
	t.check(pad.is_shown() and not pad.is_locked() and room != null and room.text == "Workers 3/6", "the worker's pad takes money now (%s)" % (room.text if room != null else "?"))
	t.check((hut as InteriorBuilding).beds() == 6, "the hut gets three more beds (%d)" % (hut as InteriorBuilding).beds())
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
		"unlocked": ["start", "gate_golden_acres", "helper_hut", "harvester_carrot_1", "cashier", "corn_field_1", "corn_shelf",
			"stone_mill", "flour_shelf", "harvester_corn_1", "carrier_flour_shelf", "gate_red_rows"],
		"upgrades": {"bigger_basket": 2, "stand_level": 3, "team_spirit": 1},
		"helper_levels": {"HarvesterCarrot1": 3}, "partial_payments": {"harvester_tomato_1": 50},
		"settings": {}, "saved_at_unix": int(Time.get_unix_time_from_system())}
	var data := SaveManager.migrate(v6.duplicate(true))
	t.check(int(data["version"]) == Config.SAVE_VERSION, "a v6 save migrates to the current version")
	var ups: Dictionary = data["upgrades"]
	t.check(int(ups.get("bigger_basket", 0)) == 2 and int(ups.get("stand_level", 0)) == 3 and int(ups.get("team_spirit", 0)) == 1,
		"every upgrade level is kept")
	t.check((data["unlocked"] as Array).filter(func(id: Variant) -> bool: return not String(id).begins_with("land_")).size() == 13 and (data["unlocked"] as Array).has("block_1") and (data["unlocked"] as Array).has("field_hand_2") and int(data["money"]) == 150 and int((data["helper_levels"] as Dictionary).get("FieldHand1", 0)) == 3,
		"every worker, unlock, helper level and the money are kept")
	t.check(int(ups.get("bigger_hut", 0)) == 1, "four workers: the hut starts one level bigger, free (%d)" % int(ups.get("bigger_hut", 0)))
	t.check(not (data["partial_payments"] as Dictionary).has("harvester_tomato_1"), "money paid into the pad of a worker that is gone came back (play-test 25: $50)")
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
