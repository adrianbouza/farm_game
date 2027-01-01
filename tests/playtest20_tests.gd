extends RefCounted
## Play-test 20: nothing flickers (no two colours lie in one plane, the camera
## moves in whole pixels); every upgrade keeps what it is given, as a building
## site does; a building goes up as a time-lapse, on the ruin of its plot; a
## restoration has no rubble to clear: its ruin is the foundation; every
## building takes wood and stone, and a copse and a few field stones give the
## first of them from the start.
## Called by tests/v5_tests.gd (also with --v5); `--p20` runs only these.

const FLICKER := preload("res://devtools/flicker_check.gd")
const WOOD := ["log", "plank"]
const STONE := ["stone", "brick"]

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	await _flicker()
	await _deposits()
	await _lapse()
	await _foundation()
	await _wood_and_stone()
	_quick_meshes()
	await _garden_works()


func _pad(pad_name: String) -> UpgradePad:
	return t._node("World/Pads/" + pad_name) as UpgradePad


func _flicker() -> void:
	print("\n[play-test 20] nothing flickers")
	await t._fresh(1.0)
	# (review of December 2026: owning everything at once meets every journal
	# goal, and the rewards bring achievements that turn the camera to them)
	t._no_goal_pay()
	for u in GameState.unlock_order:
		GameState.unlock(u.id)
	for r in GameState.restoration_order:
		GameState.complete_restoration(r.id)
	EventBus.pads_changed.emit()
	# (the time-lapses end first: a building is hidden while its copy goes up)
	var waited := 0.0
	while BuildLapse.running > 0 and waited < 12.0:
		await t._sim(0.5)
		waited += 0.5
	await t._sim(0.5)
	t.check(BuildLapse.running == 0, "every time-lapse ends (%d still going after %.1f s)" % [BuildLapse.running, waited])
	var found: Array = FLICKER.scan(t._main)
	t.check(FLICKER.last_count > 5000, "the flicker check reads the farm's faces (%d)" % FLICKER.last_count)
	t.check(found.is_empty(), "on the built farm no two colours lie in one plane (%d pairs%s)" % [found.size(), (": " + str(found[0])) if not found.is_empty() else ""])
	# Two colours of one model in one plane are drawn a hair apart.
	var mesh := MeshKit.build([MeshKit.box(Vector3(1, 1, 1), Vector3.ZERO, Color.RED), MeshKit.box(Vector3(0.5, 0.5, 1), Vector3.ZERO, Color.BLUE)], "")
	var alphas := {}
	for s in mesh.get_surface_count():
		for c: Color in mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]:
			alphas[snappedf(c.a, 0.001)] = true
	t.check(alphas.size() == 2, "two colours of a model are two depth layers (%d)" % alphas.size())
	t.check(PadTile.DROP_TOP > 0.045, "a drop zone's outline lies above the market's floor tiles (%.3f)" % PadTile.DROP_TOP)
	# The camera stands on whole pixels, and stands still when the farmer does.
	var rig := t.get_tree().get_first_node_in_group("camera_rig") as CameraRig
	var panning := 0.0
	while float(rig.get("_focus_left")) > 0.0 and panning < 10.0:      # a pan to something new ends first
		await t._sim(0.5)
		panning += 0.5
	t._teleport(Vector3(3.37, 0, 9.13))
	await t._sim(1.5)
	var px := rig.pixel_size()
	var cam := rig.camera
	var x := cam.global_position.dot(cam.global_basis.x) / px
	var y := cam.global_position.dot(cam.global_basis.y) / px
	t.check(rig.pixel_snap and absf(x - roundf(x)) < 0.02 and absf(y - roundf(y)) < 0.02, "the camera stands on a whole pixel (%.3f, %.3f)" % [x - roundf(x), y - roundf(y)])
	var at := cam.global_position
	await t._sim(0.4)
	t.check(cam.global_position.is_equal_approx(at), "and does not creep while the farmer stands")
	t.check(cam.near >= 20.0, "the camera's depth range starts near the farm (near plane %.0f m)" % cam.near)


func _deposits() -> void:
	print("\n[play-test 20] every upgrade keeps what it is given")
	await t._fresh(1.0)
	var G := GameState
	for id: StringName in [&"block_1", &"block_2", &"seeds_corn", &"seed_hut", &"helper_hut"]:
		G.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.6)
	var player := t._player as Player
	var hut: UpgradeData = G.upgrade_defs[&"bigger_hut"]
	var mats := G.upgrade_materials(hut)
	var price := G.upgrade_cost(hut, 0)
	t.check(int(mats.get("log", 0)) > 0 and int(mats.get("stone", 0)) > 0, "the Workers Hut's first stage takes logs and stone (%s)" % str(mats))
	# Part of it: the pad takes what there is and keeps it.
	G.money = int(price / 2)
	player.stack.clear()
	for i in 2:
		player.stack.push(&"log")
	var pad := _pad("UpgradePad_HutBuild")
	t._teleport(pad.global_position)
	await t._sim(3.0)
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.5)
	t.check(G.get_upgrade_level(&"bigger_hut") == 0 and G.upgrade_delivered(hut, &"log") == 2 and player.stack.count(&"log") == 0,
		"standing on the pad with 2 logs hands them over (%d in, %d carried)" % [G.upgrade_delivered(hut, &"log"), player.stack.count(&"log")])
	t.check(G.upgrade_paid(hut) == int(price / 2) and G.money == 0, "and the money there is ($%d of $%d paid, $%d left)" % [G.upgrade_paid(hut), price, G.money])
	t.check(G.upgrade_needed(hut, &"log") == int(mats["log"]) - 2 and G.upgrade_remaining_cost(hut) == price - int(price / 2), "the rest is still asked for")
	t.check(pad.tile.caption_text().contains(str(price - int(price / 2))), "the pad shows what is left to pay (%s)" % pad.tile.caption_text())
	# It is kept in the save.
	var data := SaveManager.migrate(SaveManager.build_save().duplicate(true))
	t.check(int(((data.get("upgrade_progress", {}) as Dictionary).get("bigger_hut", {}) as Dictionary).get("money", 0)) == int(price / 2), "what was paid in is in the save")
	G.upgrade_progress = {}
	SaveManager.apply_save(data, false)
	await t._sim(0.3)
	t.check(G.upgrade_paid(hut) == int(price / 2) and G.upgrade_delivered(hut, &"log") == 2, "and comes back from it")
	# The rest, from the card: what is at hand is given, then the level is bought.
	player = t._player as Player
	player.stack.clear()
	for i in int(mats["stone"]):
		player.stack.push(&"stone")
	t.check(not G.can_buy_upgrade(hut) and G.upgrade_materials_at_hand(hut) == int(mats["stone"]), "with only the stone at hand the stage cannot be bought, the stone can be given")
	t.check(G.deposit_upgrade_materials(hut) == int(mats["stone"]) and player.stack.count(&"stone") == 0 and G.upgrade_needed(hut, &"stone") == 0, "Give hands the stone over")
	for i in int(mats["log"]) - 2:
		player.stack.push(&"log")
	G.money = price
	t.check(G.can_buy_upgrade(hut), "with the rest of the logs and the money it can be bought")
	t.check(G.buy_upgrade(&"bigger_hut") and G.get_upgrade_level(&"bigger_hut") == 1, "and is")
	t.check(G.money == int(price / 2) and player.stack.count(&"log") == 0 and not G.upgrade_progress.has("bigger_hut"),
		"only the rest was taken ($%d left), and the next stage starts from nothing" % G.money)
	# An upgrade sold inside a building accumulates the same way.
	var fert: UpgradeData = G.upgrade_defs[&"fertiliser"]
	var need := G.upgrade_materials(fert)
	if not need.is_empty():
		var key: String = need.keys()[0]
		player.stack.clear()
		player.stack.push(StringName(key))
		G.money = 0
		t.check(G.deposit_upgrade_materials(fert) == 1 and G.upgrade_delivered(fert, StringName(key)) == 1, "an upgrade sold inside keeps what it is given too (1 %s)" % key)
		t.check(G.upgrade_fraction(fert) > 0.0 and G.upgrade_fraction(fert) < 1.0, "its bar shows how far it is (%.2f)" % G.upgrade_fraction(fert))
	# Paid for in full on the pad, in two visits.
	await t._sim(3.0)       # (the first stage's time-lapse ends)
	var price2 := G.upgrade_cost(hut, 1)
	var mats2 := G.upgrade_materials(hut)
	player.stack.clear()
	for key in mats2:
		for i in int(mats2[key]):
			if player.stack.has_space_for(StringName(key)):
				player.stack.push(StringName(key))
	G.money = price2
	t._teleport(pad.global_position)
	var waited := 0.0
	while G.get_upgrade_level(&"bigger_hut") < 2 and waited < 12.0:
		await t._sim(0.5)
		waited += 0.5
		# (a stack too small for it all: the rest comes on the next visit)
		for key in G.upgrade_missing(hut):
			if player.stack.count(StringName(key)) == 0 and player.stack.has_space_for(StringName(key)):
				player.stack.push(StringName(key))
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.4)
	t.check(G.get_upgrade_level(&"bigger_hut") == 2 and G.money == 0, "the pad buys the stage once everything is in (level %d, $%d left, %.1f s)" % [G.get_upgrade_level(&"bigger_hut"), G.money, waited])


func _lapse() -> void:
	print("\n[play-test 20] a building goes up as a time-lapse")
	# Courses: the lowest parts first, nothing lost.
	var parts: Array = []
	for i in 30:
		parts.append(MeshKit.box(Vector3(0.4, 0.2, 0.4), Vector3(i % 5, 0.1 + (29 - i) * 0.2, 0), Color.GRAY))
	var courses := BuildLapse.courses(parts, 6)
	var total := 0
	var rising := true
	var last := -INF
	for course: Array in courses:
		total += course.size()
		var low := INF
		for p: Dictionary in course:
			low = minf(low, BuildLapse.bottom(p))
		rising = rising and low >= last - 0.001
		last = low
	t.check(courses.size() == 6 and total == 30 and rising, "a building is cut into courses, the lowest first (%d parts in %d)" % [total, courses.size()])
	t.check(BuildLapse.step_count(4) <= 6 and BuildLapse.step_count(400) == BuildLapse.MAX_STEPS, "a small thing goes up in a few courses, a big one in %d" % BuildLapse.MAX_STEPS)
	await t._fresh(1.0)
	var G := GameState
	for id: StringName in [&"block_1", &"block_2", &"seeds_corn"]:
		G.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.5)
	var hut := t._node("World/Buildings/HelperHut") as InteriorBuilding
	var ruin := hut.get_parent().get_node_or_null("HelperHutRuin")
	t.check(ruin != null and not hut.plot_ruin_parts().is_empty(), "before it is paid for, a ruin stands on the Workers Hut's plot")
	G.unlock(&"helper_hut")
	await t._sim(0.25)
	var shell := hut.get("_shell") as Node3D
	var body := hut.get("_body") as StaticBody3D
	t.check(BuildLapse.playing(hut) and not shell.visible, "paid for, it goes up course by course (its finished walls wait)")
	t.check(hut.get_parent().get_node_or_null("HelperHutRuin") == null, "on the ruin: that is now part of what goes up")
	t.check(body.collision_layer != 0 and hut.scale.is_equal_approx(Vector3.ONE), "its walls block from the first moment")
	var lapse := hut.get_node(BuildLapse.NODE_NAME) as BuildLapse
	var first := int(lapse.get("_step"))
	await t._sim(0.7)
	t.check(is_instance_valid(lapse) and int(lapse.get("_step")) >= first + 3, "course after course drops in (%d, then %d)" % [first, int(lapse.get("_step")) if is_instance_valid(lapse) else -1])
	var waited := 0.0
	while BuildLapse.playing(hut) and waited < 8.0:
		await t._sim(0.25)
		waited += 0.25
	t.check(not BuildLapse.playing(hut) and shell.visible and BuildLapse.running == 0, "in a few seconds it stands (%.1f s)" % (waited + 0.95))
	# A new look goes up on the old one.
	G.upgrades["bigger_hut"] = 1
	G.set("_stat_cache", {})
	EventBus.upgrade_bought.emit(&"bigger_hut", 1)
	await t._sim(0.2)
	t.check(BuildLapse.playing(hut), "its next stage is built the same way")
	BuildLapse.stop(hut)
	t.check(not BuildLapse.playing(hut) and (hut.get("_shell") as Node3D).visible, "a time-lapse that is cut short leaves the building standing")
	# A workshop too.
	var mill := t._node("World/Buildings/StoneMill") as ProcessingBuilding
	G.unlock(&"stone_mill")
	await t._sim(0.2)
	t.check(BuildLapse.playing(mill) and mill.scale.is_equal_approx(Vector3.ONE), "the Stone Mill goes up course by course on its ruin")
	BuildLapse.stop(mill)
	# With the time-lapse off (picture tools) a building simply stands.
	BuildLapse.enabled = false
	G.unlock(&"seed_hut")
	await t._sim(0.2)
	var seed := t._node("World/Buildings/SeedHut") as InteriorBuilding
	t.check(not BuildLapse.playing(seed) and (seed.get("_shell") as Node3D).visible, "switched off, nothing is played")
	BuildLapse.enabled = true


func _foundation() -> void:
	print("\n[play-test 20] a ruin is the foundation, not rubble to clear")
	await t._fresh(1.0)
	var G := GameState
	for id: StringName in [&"block_1", &"block_2", &"gate_woodlot"]:
		G.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.6)
	var site := t._node("World/Sites/SiteSawmill") as RestorationSite
	var ruin := site.get_node("Ruin") as Node3D
	t.check(site.is_active() and site.stage() == 1 and site.total_stages() == site.data.stages.size(), "the Sawmill's site starts at stage 1 of %d: no rubble to clear" % site.total_stages())
	t.check(not site.needed_items().is_empty() and site.ruin_shown(), "it asks for its first materials at once, the ruin standing")
	var info: Dictionary = site.call("_info")
	var texts := str(info)
	t.check(not texts.to_lower().contains("rubble"), "its card says nothing about rubble")
	# Half of the first stage: new parts among the ruin's stones.
	var player := t._player as Player
	player.stack.clear()
	var first: Dictionary = site.data.stages[0]["materials"]
	for key in first:
		for i in int(int(first[key]) / 2):
			if player.stack.has_space_for(StringName(key)):
				player.stack.push(StringName(key))
	t._teleport(site.to_global(site.pad_offset))
	await t._sim(4.0)
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.5)
	var built := site.get("_built") as Node3D
	t.check(site.stage() == 1 and site.stage_progress() > 0.2 and built.get_child_count() > 0, "with half of it brought, the first new parts stand (%d)" % built.get_child_count())
	t.check(site.ruin_shown() and ruin.visible and not (ruin.get_node("Floor") as Node3D).visible, "among the stones of the ruin: it is still there, its trodden floor built over")
	# By the end of the work the ruin has gone into the building.
	site.finish_stage()
	await t._sim(0.5)
	t.check(site.stage() == 2, "the first stage done, the second is next")
	site.finish_stage()
	await t._sim(0.8)
	t.check(G.restoration_done(&"sawmill") and not site.ruin_shown(), "restored, nothing of the ruin is left")
	# A farm saved before: a site still waiting to be cleared starts its first stage.
	var old := {"version": 14, "restoration": {"kiln": {"stage": 0, "money": 0, "hearts": 0, "mats": {}}, "old_barn": {"stage": 2, "money": 0, "hearts": 0, "mats": {"plank": 7}}}}
	var now := SaveManager.migrate(old)
	t.check(int(now["restoration"]["kiln"]["stage"]) == 1 and int(now["restoration"]["old_barn"]["stage"]) == 2 and int(now["restoration"]["old_barn"]["mats"]["plank"]) == 7,
		"an older farm keeps its stages; a site not yet cleared starts its first one")
	t.check(Config.SAVE_VERSION >= 15, "the save version says so (%d)" % Config.SAVE_VERSION)


func _wood_and_stone() -> void:
	print("\n[play-test 20] every building takes wood and stone")
	var G := GameState
	var bad: Array = []
	var counted := 0
	for u: UnlockData in G.unlock_order:
		if u.kind != &"building" and u.kind != &"build_site" and u.kind != &"stage":
			continue
		counted += 1
		var wood := false
		var stone := false
		for key in u.material_costs:
			wood = wood or WOOD.has(String(key))
			stone = stone or STONE.has(String(key))
		if not wood or not stone:
			bad.append(String(u.id))
	t.check(bad.is_empty() and counted >= 30, "%d buildings and stages each take wood and stone (%s)" % [counted, ", ".join(bad)])
	bad = []
	for r: RestorationData in G.restoration_order:
		var wood := false
		var stone := false
		for st: Dictionary in r.stages:
			for key in st.get("materials", {}):
				wood = wood or WOOD.has(String(key))
				stone = stone or STONE.has(String(key))
		if not wood or not stone:
			bad.append(String(r.id))
	t.check(bad.is_empty(), "every restoration takes wood and stone (%s)" % ", ".join(bad))
	bad = []
	for u: UpgradeData in G.upgrade_order:
		# (play-test 26: the Farm Stand's level is paid on its building pad, in
		# turn with its stages; the wood and the stone are in the stages, the
		# Stall, the Shop and the Store, as before)
		if not u.building or u.id == &"stand_level":
			continue
		for lvl in u.max_level:
			var mats := G.upgrade_materials(u, lvl)
			var wood := false
			var stone := false
			for key in mats:
				wood = wood or WOOD.has(String(key))
				stone = stone or STONE.has(String(key))
			if not wood or not stone:
				bad.append("%s %d" % [u.id, lvl + 1])
	t.check(bad.is_empty(), "every stage of a building's own upgrade takes wood and stone (%s)" % ", ".join(bad))
	# The first logs and stones are on the farm from the start.
	await t._fresh(1.0)
	var copse := t._node("World/Gather/Copse") as GatherArea
	var stones := t._node("World/Gather/FieldStones") as GatherArea
	t.check(copse.gate_id == &"" and copse.item_id() == &"log" and copse.is_visible_in_tree() and copse.has_ready(), "a copse stands on the farm from the start (%d trees)" % copse.points.size())
	t.check(stones.gate_id == &"" and stones.item_id() == &"stone" and stones.has_ready(), "and a few field stones (%d)" % stones.points.size())
	var player := t._player as Player
	player.stack.clear()
	t._teleport(copse.nearest_ready(Vector3(14, 0, -6)))
	await t._sim(2.5)
	t.check(player.stack.count(&"log") >= 3, "standing by a tree of the copse chops logs (%d)" % player.stack.count(&"log"))
	t._teleport(stones.nearest_ready(Vector3(14, 0, -6)))
	await t._sim(3.0)
	t.check(player.stack.count(&"stone") >= 3, "standing by a field stone breaks stone (%d)" % player.stack.count(&"stone"))
	# The Seed Hut is paid with them: money and the logs and stones just gathered.
	for id: StringName in [&"block_1", &"block_2", &"seeds_corn"]:
		G.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.5)
	var hut: UnlockData = G.unlocks[&"seed_hut"]
	t.check(int(hut.material_costs.get("log", 0)) <= player.stack.count(&"log") and int(hut.material_costs.get("stone", 0)) <= player.stack.count(&"stone"),
		"one visit to each gives what the Seed Hut asks for (%s)" % str(hut.material_costs))
	var stall: UnlockData = G.unlocks[&"stand_stall"]
	t.check(not stall.prerequisites.has(&"gate_woodlot"), "the Farm Stall no longer waits for the Woodlot")
	var ids: Array = []
	for g in G.goals:
		ids.append(String(g.id))
	var chop := ids.find("produce_log_3")
	var seen := {}
	for id: String in ids:
		seen[id] = true
	t.check(seen.size() == ids.size(), "every goal of the Farm Journal has an id of its own (%d of %d)" % [seen.size(), ids.size()])
	t.check(chop >= 0 and ids.find("produce_stone") > chop and ids.find("unlock_seed_hut") > ids.find("produce_stone"),
		"the Farm Journal sends the farmer for logs and stone before the first hut")
	# The journal points at the copse while the Woodlot is closed.
	var where: Dictionary = GoalTracker.call("_step_gather", {"log": 99}, player.global_position, null)
	var at: Variant = where.get("position", where.get("pos", null))
	t.check(at is Vector3 and (at as Vector3).distance_to(copse.centre()) < 6.0, "and points at the copse for them (%s)" % str(at))


## After play-test 20 (iPhone): a farm took 11 s to build on the main thread,
## the loading bar standing still, as making each part's primitive mesh cost
## most of a millisecond. MeshKit now makes each shape once at unit size and
## scales it: the result must be the shape Godot makes at the part's size.
func _quick_meshes() -> void:
	print("\n[after play-test 20] meshes are built from unit shapes")
	var parts := [
		MeshKit.box(Vector3(0.3, 1.2, 0.05), Vector3.ZERO, Color.RED),
		MeshKit.prism(Vector3(2.0, 0.7, 1.3), Vector3.ZERO, Color.RED),
		MeshKit.sph(0.37, Vector3.ZERO, Color.RED),
		MeshKit.dome(0.6, Vector3.ZERO, Color.RED),
		MeshKit.cyl(0.05, 0.2, 0.9, Vector3.ZERO, Color.RED, Vector3.ZERO, 7),
		MeshKit.cyl(0.3, 0.0, 0.5, Vector3.ZERO, Color.RED),
		MeshKit.cap(0.1, 0.5, Vector3.ZERO, Color.RED),
	]
	var worst_v := 0.0
	var worst_n := 0.0
	var same := true
	for part: Dictionary in parts:
		var direct := MeshKit._primitive(part).get_mesh_arrays()
		var mesh := MeshKit.build([part])
		var built := mesh.surface_get_arrays(0)
		var dv: PackedVector3Array = direct[Mesh.ARRAY_VERTEX]
		var bv: PackedVector3Array = built[Mesh.ARRAY_VERTEX]
		if dv.size() != bv.size() or direct[Mesh.ARRAY_INDEX] != built[Mesh.ARRAY_INDEX]:
			same = false
			continue
		for i in dv.size():
			worst_v = maxf(worst_v, (dv[i] - bv[i]).length())
			worst_n = maxf(worst_n, (direct[Mesh.ARRAY_NORMAL][i] - built[Mesh.ARRAY_NORMAL][i]).length())
	t.check(same and worst_v < 0.00001 and worst_n < 0.01, "every shape matches Godot's own at its size (vertices %.7f m apart, normals %.4f)" % [worst_v, worst_n])
	# A granite building (about 650 parts) is built in well under a second.
	var walls: Array = ModelsV2.granite_walls(8.0, 6.0, 2.6)
	var start := Time.get_ticks_msec()
	MeshKit.build(walls)
	var took := Time.get_ticks_msec() - start
	t.check(walls.size() > 500 and took < 400, "a granite building's %d parts are built in %d ms" % [walls.size(), took])


## After play-test 20: "in the farm house there is an invisible wall next to
## the outside bin". The Farmhouse's works start as a pile of boards in the
## garden, but their body was as big as the finished works from the start.
func _garden_works() -> void:
	print("\n[after play-test 20] the Farmhouse's works are no invisible wall")
	await t._fresh(1.0)
	var site := t._node("World/Sites/SiteFarmhouse") as RestorationSite
	var body := site.get("_body") as StaticBody3D
	var built := site.get("_built") as Node3D
	t.check(site.tidy_start and built.get_child_count() == 0 and body.collision_layer == 0, "with only a pile of boards there, the works have no body")
	# The farmer walks across the ground where the works will stand.
	var player := t._player as Player
	var from := site.to_global(Vector3(-1.9, 0, 0.5))
	var to := site.to_global(Vector3(2.5, 0, 0.5))
	t._teleport(from)
	await t._sim(0.2)
	player.auto_move = to
	await t._sim(3.0)
	player.auto_move = null
	t.check(player.global_position.distance_to(to) < 0.4, "the farmer walks across the garden beside the bin (stopped %.2f m short)" % player.global_position.distance_to(to))
	# The works open with the Workers Hut and the Quarry: until then (a long
	# while) only the pile was there. Half of the first stage: the body wraps
	# what stands, and no more.
	for id: StringName in site.data.prerequisites:
		GameState.unlock(id)
	EventBus.pads_changed.emit()
	await t._sim(0.6)
	t.check(site.is_active() and body.collision_layer == 0, "open for its first materials, there is still nothing to walk into")
	player.stack.clear()
	var first: Dictionary = site.data.stages[0]["materials"]
	for key in first:
		for i in int(int(first[key]) / 2):
			if player.stack.has_space_for(StringName(key)):
				player.stack.push(StringName(key))
	t._teleport(site.to_global(site.pad_offset))
	await t._sim(4.0)
	t._teleport(Vector3(0, 0, 14))
	await t._sim(0.6)
	var standing := AABB()
	var any := false
	for c in built.get_children():
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh != null:
			standing = standing.merge(mi.get_aabb()) if any else mi.get_aabb()
			any = true
	var shape := body.get_child(0) as CollisionShape3D
	var size: Vector3 = (shape.shape as BoxShape3D).size
	var whole := MeshKit.build(Models.parts(site.data.model), "model_" + site.data.model).get_aabb()
	t.check(any and body.collision_layer == 1, "with the first parts up, the works are solid")
	t.check(any and absf(shape.position.x - standing.get_center().x) < 0.01 and absf(shape.position.z - standing.get_center().z) < 0.01
			and size.x <= maxf(standing.size.x, 0.4) + 0.01 and size.z <= maxf(standing.size.z, 0.4) + 0.01 and size.x <= whole.size.x + 0.01 and size.z <= whole.size.z + 0.01,
		"their body is the size of what stands (%.1f x %.1f m of %.1f x %.1f)" % [size.x, size.z, whole.size.x, whole.size.z])
	# Restored: the house's new rooms take the works' place.
	GameState.complete_restoration(site.data.id)
	await t._sim(0.6)
	t.check(GameState.restoration_done(site.data.id) and body.collision_layer == 0, "once the Farmhouse is restored the works are gone, body and all")
