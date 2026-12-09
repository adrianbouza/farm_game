extends RefCounted
## Play-test 3: hórreos (Galician granaries) replace the Storage Shed and the
## Warehouse. Each holds one kind of item; items go in at the east pad and
## come out at the west pad; an empty one takes anything.
## Called by tests/v5_tests.gd (also with --v5). The pad behaviour itself is in
## test_runner.gd (_test_v2_*: "the push pad stores ...").

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _layout()
	await _routing()
	await _overview()
	_migration()


func _horreo(k: int) -> Horreo:
	return t._node("World/Storage/Horreo%d" % k) as Horreo


func _layout() -> void:
	print("\n[play-test 3] hórreos: the block east of the market")
	await t._fresh(1.0)
	var G := GameState
	var ids: Array = []
	for u in G.unlock_order:
		if String(u.id).begins_with("horreo_"):
			ids.append(String(u.id))
	# Play-test 5: a third row where the Workers Hut stood, nine in all.
	t.check(ids.size() == 9 and not G.unlocks.has(&"storage_shed") and not G.restorations.has(&"warehouse"),
		"nine hórreos to build; no Storage Shed and no Warehouse project (%d hórreos)" % ids.size())
	var chained := true
	for k in range(2, 10):
		var u: UnlockData = G.unlocks[StringName("horreo_%d" % k)]
		chained = chained and u.prerequisites.has(StringName("horreo_%d" % (k - 1)))
	t.check(chained, "each hórreo needs the one before it")
	var harbour: RestorationData = G.restorations[&"harbour"]
	t.check(harbour.prerequisites.has(&"horreo_3"), "the Harbour comes after the third hórreo")
	# Play-test 4: the hórreos stand like the other buildings (long side north
	# to south) and are used from their long sides: push on the east side, pull
	# on the west side.
	var pads: Array[Vector3] = []
	var sides_ok := true
	for k in range(1, 10):
		var h := _horreo(k)
		var push := h.push_zone.global_position - h.global_position
		var pull := h.pull_zone.global_position - h.global_position
		sides_ok = sides_ok and not h.is_visible_in_tree() and is_zero_approx(h.global_rotation.y) \
			and push.x > 1.5 and absf(push.z) < 0.1 and pull.x < -1.5 and absf(pull.z) < 0.1
		pads.append(h.push_zone.global_position)
		pads.append(h.pull_zone.global_position)
	t.check(sides_ok, "nine hidden hórreos, square to the map; each pushes in on its east side and pulls out on its west side")
	var gap := INF
	for i in pads.size():
		for j in range(i + 1, pads.size()):
			if i / 2 != j / 2:
				gap = minf(gap, pads[i].distance_to(pads[j]))
	t.check(gap >= Horreo.PAD_SIZE.x + 1.5, "pads of different hórreos are far enough apart to stand on only one (%.2f m)" % gap)
	var inside := true
	for p in pads:
		inside = inside and p.x > 18.5 and p.x < 39.5 and p.z > 2.0 and p.z < 18.0
	# Play-test 5: three columns of three, the third where the Workers Hut stood.
	var columns := {}
	for k in range(1, 10):
		columns[snappedf(_horreo(k).global_position.x, 0.1)] = true
	t.check(inside and columns.size() == 3, "the hórreos stand in three columns between the market's lane, the river fence and the footbridge path")


func _routing() -> void:
	print("\n[play-test 3] hórreos: where stored items go")
	await t._fresh(1.0)
	for k in range(1, 4):
		GameState.unlock(StringName("horreo_%d" % k))
	await t._sim(0.3)
	var h1 := _horreo(1)
	var h2 := _horreo(2)
	var h3 := _horreo(3)
	t.check(h1.is_visible_in_tree() and h3.is_visible_in_tree() and not _horreo(4).is_visible_in_tree(), "three hórreos built")
	for i in 5:
		h2.push(&"plank")
	t.check(Horreo.best_for(t.get_tree(), &"plank", h3.global_position) == h2, "planks go to the hórreo that already holds planks")
	t.check(Horreo.best_for(t.get_tree(), &"log", h3.global_position) == h3, "a new kind goes to the nearest empty hórreo")
	t.check(not h2.has_space_for(&"log") and h2.space_for(&"log") == 0, "a hórreo with planks has no room for logs")
	for i in Config.HORREO_CAPACITY - 5:
		h2.push(&"plank")
	t.check(Horreo.best_for(t.get_tree(), &"plank") == h1 or Horreo.best_for(t.get_tree(), &"plank") == h3, "a full hórreo overflows into an empty one")
	t.check(GameState.count_materials(&"plank") == Config.HORREO_CAPACITY, "materials in hórreos count for upgrades")
	GameState.take_materials(&"plank", Config.HORREO_CAPACITY)
	t.check(h2.total() == 0 and h2.item_id() == &"", "paying with materials empties the hórreo, which then takes anything")
	h1.push(&"stone")
	t.check(GameState.find_source(&"stone", Vector3.ZERO) == h1, "helpers fetch stone from the hórreo that holds it")


func _overview() -> void:
	print("\n[play-test 3] hórreos: the Storage badge")
	await t._fresh(1.0)
	var hud: Node = t.get_tree().get_first_node_in_group("hud")
	hud.call("open_storage")
	var card: InfoCard = hud.get("_card")
	t.check(card.target() == null, "before any hórreo is built the Storage badge opens nothing")
	GameState.unlock(&"horreo_1")
	GameState.unlock(&"horreo_2")
	await t._sim(0.3)
	for i in 7:
		_horreo(2).push(&"egg")
	hud.call("open_storage")
	await t._sim(0.3)
	var d := card.target().info() if card.target() != null else {}
	var rows: Array = d.get("rows", [])
	t.check(rows.size() == 2 and str(rows[0].get("value", "")) == "empty" and (rows[1].get("bar", []) as Array) == [7, Config.HORREO_CAPACITY],
		"the Storage badge lists every hórreo: the first empty, the second with 7 eggs (%s)" % str(rows))
	card.close()


func _migration() -> void:
	print("\n[play-test 3] v7 -> v8 save migration (Storage Shed and Warehouse to hórreos)")
	var price := func(id: String) -> int: return int(GameState.items[StringName(id)].base_price)
	var base := {"version": 7, "money": 100, "hearts": 1, "farm_name": "Test", "upgrades": {}, "settings": {},
		"saved_at_unix": int(Time.get_unix_time_from_system())}
	# A Storage Shed with three kinds.
	var shed := base.duplicate(true)
	shed["unlocked"] = ["start", "gate_woodlot", "storage_shed"]
	shed["containers"] = {"storage_shed": {"log": 30, "carrot": 4, "plank": 12}}
	shed["goals_done"] = ["unlock_gate_woodlot", "unlock_storage_shed"]
	var a := SaveManager.migrate(shed)
	var owned: Array = a["unlocked"]
	var conts: Dictionary = a["containers"]
	t.check(int(a["version"]) == Config.SAVE_VERSION and Config.SAVE_VERSION >= 8, "saves are version 8 or later")
	t.check(owned.has("horreo_1") and owned.has("horreo_2") and owned.has("horreo_3") and not owned.has("horreo_4") and not owned.has("storage_shed"),
		"a Storage Shed with 3 kinds becomes 3 hórreos")
	t.check(conts.get("horreo_1") == {"log": 30} and conts.get("horreo_2") == {"plank": 12} and conts.get("horreo_3") == {"carrot": 4} and not conts.has("storage_shed"),
		"one kind per hórreo, the most plentiful first")
	t.check(int(a["money"]) == 100, "nothing to pay back when everything fits")
	t.check((a["goals_done"] as Array).has("unlock_horreo_1") and not (a["goals_done"] as Array).has("unlock_storage_shed"), "the journal goal is still done")
	# An empty Storage Shed is still one hórreo; money paid into its pad moves over.
	var empty := base.duplicate(true)
	empty["unlocked"] = ["start", "storage_shed"]
	var b := SaveManager.migrate(empty)
	t.check((b["unlocked"] as Array).has("horreo_1") and not (b["unlocked"] as Array).has("horreo_2"), "an empty Storage Shed becomes one hórreo")
	var pad := base.duplicate(true)
	pad["unlocked"] = ["start", "gate_woodlot"]
	pad["partial_payments"] = {"storage_shed": 90}
	var c := SaveManager.migrate(pad)
	t.check(int((c["partial_payments"] as Dictionary).get("horreo_1", 0)) == 90 and not (c["partial_payments"] as Dictionary).has("storage_shed"),
		"money paid into the Storage Shed's pad counts for the first hórreo")
	# The Warehouse: every hórreo; a kind with more than fits spills into the next; the rest is paid.
	var wh := base.duplicate(true)
	wh["unlocked"] = ["start", "storage_shed", "restore_old_barn", "restore_warehouse"]
	wh["containers"] = {"storage_shed": {"log": 100, "plank": 90, "stone": 70, "brick": 50, "carrot": 40, "egg": 30, "milk": 20, "wool": 10}}
	var e := SaveManager.migrate(wh)
	var eo: Array = e["unlocked"]
	var ec: Dictionary = e["containers"]
	t.check(eo.has("horreo_9") and not eo.has("restore_warehouse"), "a restored Warehouse becomes all nine hórreos")
	t.check(ec.get("horreo_1") == {"log": 80} and ec.get("horreo_2") == {"log": 20} and ec.get("horreo_3") == {"plank": 80}
		and ec.get("horreo_4") == {"plank": 10} and ec.get("horreo_5") == {"stone": 70} and ec.get("horreo_6") == {"brick": 50},
		"logs and planks spill into a second hórreo (%s)" % str(ec))
	var kept := 0
	for k in range(7, 10):
		kept += (ec.get("horreo_%d" % k, {}) as Dictionary).size()
	t.check(kept == 3, "three more kinds get a hórreo each (%s)" % str(ec))
	var all := {"carrot": 40, "egg": 30, "milk": 20, "wool": 10}
	var paid := 0
	for item: String in all:
		var stored := false
		for k in range(7, 10):
			stored = stored or (ec.get("horreo_%d" % k, {}) as Dictionary).has(item)
		if not stored:
			paid += int(all[item]) * int(price.call(item))
	t.check(int(e["money"]) == 100 + paid, "what does not fit is paid at base price ($%d of $%d)" % [int(e["money"]) - 100, paid])
	# An unfinished Warehouse is paid back.
	var half := base.duplicate(true)
	half["unlocked"] = ["start", "storage_shed", "restore_old_barn"]
	half["restoration"] = {"warehouse": {"stage": 1, "money": 2500, "hearts": 0, "mats": {"brick": 10}}}
	var f := SaveManager.migrate(half)
	t.check(int(f["money"]) == 100 + 2500 + 10 * price.call("brick") and not (f["restoration"] as Dictionary).has("warehouse"),
		"money and materials paid into an unfinished Warehouse come back")
