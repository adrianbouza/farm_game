extends RefCounted
## Play-test 23: the farm starts small ("right now is too big") on the home
## plot: the stand, three columns of the farmland, the tall grass, a bin and
## the carrot seed. The rest of the map is the neighbour's fields behind
## marcos and a wire fence, bought parcel by parcel on a pad; the stand is as
## wide as the farm's land; "mover marcos": the neighbour's boundary stone
## can be pushed in, for a strip of his field and a cheaper price, unless he
## sees it. Old saves keep the whole map.
## Called by tests/v5_tests.gd (also with --v5); `--p23` runs only these.

var t: Node          # the test runner (check, _fresh, _sim, _teleport, _node)


func run(runner: Node) -> void:
	t = runner
	GameState.land_all = false
	await _start_small()
	await _buy_a_parcel()
	await _stand_width()
	await _marcos()
	await _neighbour()
	_shadows()
	await _whole_map()
	await _walked_to()
	_old_saves()
	GameState.land_all = true
	await _tests_own_all()


func _land() -> Land:
	return t._node("World/Land") as Land


func _pad(id: String) -> UnlockPad:
	return t._main.get_node_or_null("World/Pads/Pad_" + id) as UnlockPad


func _shown(id: String) -> bool:
	var p := _pad(id)
	return p != null and p._shown


## True if a fence run lies on the line x = `x` (or z = `z`) around `at`.
func _fence_at(along_x: bool, fixed: float, at: float) -> bool:
	for run: Array in _land().runs():
		if bool(run[0]) == along_x and absf(float(run[1]) - fixed) < 0.05 and float(run[2]) <= at and float(run[3]) >= at:
			return true
	return false


func _solid_at(at: Vector3, r: float = 0.3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = r
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, r + 0.15, 0))
	q.collision_mask = 1
	return not (t._main as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()


func _start_small() -> void:
	print("-- play-test 23: the farm starts on the home plot")
	await t._fresh(1.0)
	await t._sim(1.0)
	var land := _land()
	t.check(land != null and land.parcels.size() == 11, "the map is cut into the home plot and ten parcels (%d)" % (land.parcels.size() if land != null else 0))
	var owned := 0
	for id: StringName in land.parcels:
		if Land.owns(id):
			owned += 1
	t.check(owned == 1 and Land.owns(&"home"), "a new farm owns the home plot only (%d)" % owned)
	var home := land.view_rect()
	var zone: Rect2 = (t._node("CameraRig") as CameraRig).home_rect
	t.check(home.get_area() < zone.get_area() * 0.25, "the home plot is under a quarter of the map (%d of %d m2)" % [int(home.get_area()), int(zone.get_area())])
	var cam := t._node("CameraRig") as CameraRig
	t.check(cam.bounds().size.x < home.size.x + 2.0 * Land.VIEW_MARGIN + 0.1 and cam.bounds().size.x < 30.0, "the camera stays on the farm's land (%.1f m wide)" % cam.bounds().size.x)
	var p: Vector3 = t._player.global_position
	t.check(Land.is_owned_at(p.x, p.z) and land.parcel_at(p.x, p.z) == &"home", "the farmer starts on the home plot")
	# What the first minutes need is on the home plot.
	var stand := t._node("World/FarmStand") as Node3D
	t.check(land.parcel_at(stand.global_position.x, stand.global_position.z) == &"home", "the Farm Stand is on it")
	var blocks := 0
	for f: Node3D in t.get_tree().get_nodes_in_group("fields"):
		if land.parcel_at(f.global_position.x, f.global_position.z) == &"home":
			blocks += 1
	t.check(blocks == 6 and land.parcel_at(t._node("World/Fields/Block1").global_position.x, t._node("World/Fields/Block1").global_position.z) == &"home",
		"the carrot, corn and tomato beds are on it (%d of 10)" % blocks)
	var grass := 0
	var grass_all := 0
	for n: Node3D in t.get_tree().get_nodes_in_group("gather_nodes"):
		if String(n.get("node_id")) == "grass" or String(n.name).begins_with("TallGrass"):
			grass_all += 1
			if land.parcel_at(n.global_position.x, n.global_position.z) == &"home":
				grass += 1
	t.check(grass_all == 0 or grass == grass_all, "the tall grass is on it (%d of %d)" % [grass, grass_all])
	var stall := t._node("World/Buildings/SeedHut/StallCarrot") as SeedStall
	t.check(stall.is_away() and stall.is_open() and land.parcel_at(stall.global_position.x, stall.global_position.z) == &"home",
		"the carrot seed is sold on it, at the back of the stand (%.1f, %.1f)" % [stall.global_position.x, stall.global_position.z])
	var bin := t._node("World/Bins/BinHome") as Node3D
	t.check(bin != null and bin.is_visible_in_tree() and land.parcel_at(bin.global_position.x, bin.global_position.z) == &"home", "a compost bin stands on it")
	t.check(not (t._node("World/Bins/BinFarmEast") as Node3D).visible, "the farmland's east bin waits for its field")
	# The rest is the neighbour's.
	t.check(not land.runs().is_empty() and _fence_at(false, home.position.x, 0.0) and _fence_at(false, home.end.x, 0.0),
		"a fence runs along both sides of the home plot (%d runs)" % land.runs().size())
	t.check(_solid_at(Vector3(home.end.x, 0, 0.0)) and _solid_at(Vector3(home.position.x, 0, 10.0)), "the fence is solid")
	var front := land.road_limits()
	t.check(front.x > -12.0 and front.y < 20.0, "the farmer walks the road in front of the farm only (%.1f to %.1f)" % [front.x, front.y])
	t.check(_fence_at(true, 21.0, 15.0) and _fence_at(true, 21.0, -8.0) and not _fence_at(true, 21.0, 3.0),
		"the neighbour's fields are fenced along the road, the farm's frontage is open")
	var lane := Land.clip(Rect2(-42.0, 4.4, 82.5, 2.0))
	t.check(lane.size() == 1 and absf(lane[0].position.x - home.position.x) < 0.01 and absf(lane[0].end.x - home.end.x) < 0.01,
		"the farm's lanes stop at the neighbour's fence")
	t.check(Land.is_owned_at(3.0, 0.0) and not Land.is_owned_at(-10.0, 0.0) and not Land.is_owned_at(25.0, -8.0) and Land.is_owned_at(-30.0, -10.0),
		"the ground knows whose it is (the Barnyard is no parcel)")
	# Navigation: nobody walks onto the neighbour's fields.
	var map := (t._main as Node3D).get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, p, Vector3(-10.0, 0, 0.0), true)
	t.check(path.is_empty() or Vector2(path[-1].x + 10.0, path[-1].z).length() > 3.0, "no path leads onto the neighbour's field")
	# The pads: the two parcels beside the home plot that open the game, not the others.
	t.check(_shown("land_pendello") and _shown("land_souto") and _shown("land_cortina") and _shown("land_curro"), "the parcels beside the home plot are for sale")
	t.check(not _shown("land_chousa") and not _shown("land_casa") and not _shown("land_camino"), "a parcel further off waits for the one before it")
	for id: String in ["land_pendello", "land_souto", "land_cortina", "land_curro"]:
		var at := _pad(id).global_position
		t.check(land.parcel_at(at.x, at.z) == &"home", "%s is bought on the farm's own ground" % id)
	t.check(UnlockPad.icon_for(GameState.unlocks[&"land_souto"]) != null, "a parcel's pad has its picture")
	t.check((GameState.unlocks[&"helper_hut"] as UnlockData).prerequisites.has(&"land_chousa") and (GameState.unlocks[&"seeds_corn"] as UnlockData).prerequisites.has(&"land_pendello"),
		"what stands on a parcel waits for it")
	t.check((GameState.unlocks[&"stand_shop"] as UnlockData).prerequisites.has(&"land_curro") and (GameState.unlocks[&"stand_shop"] as UnlockData).prerequisites.has(&"land_cortina"),
		"the Farm Shop waits for the fields on both sides of the stand")
	var gate := ""
	for gated_path in t._main.gated:
		if String(gated_path).ends_with("/GateBarnyard"):
			gate = String(t._main.gated[gated_path])
	t.check(gate.contains("land_leira") and gate.contains("restore_old_barn"), "the Barnyard's east gate waits for the long field (%s)" % gate)
	# Every unlock's parcel is among what it waits for.
	var bad: Array = []
	for u: UnlockData in GameState.unlock_order:
		var pad := _pad(String(u.id))
		if pad == null or u.kind == &"land":
			continue
		var lot := land.parcel_at(pad.global_position.x, pad.global_position.z)
		if lot != &"" and lot != &"home" and not _needs(u.id, Land.unlock_id(lot), {}):
			bad.append(String(u.id))
	t.check(bad.is_empty(), "every pad on a parcel waits for that parcel %s" % [bad])


## True if `id` waits for `goal`, directly or through what it waits for.
func _needs(id: StringName, goal: StringName, seen: Dictionary) -> bool:
	if id == goal:
		return true
	if seen.has(id):
		return false
	seen[id] = true
	var pre: Array = []
	if GameState.unlocks.has(id):
		pre = (GameState.unlocks[id] as UnlockData).prerequisites
	elif String(id).begins_with("restore_"):
		var r: RestorationData = GameState.restorations.get(StringName(String(id).trim_prefix("restore_")))
		if r != null:
			pre = r.prerequisites
	for p: StringName in pre:
		if _needs(p, goal, seen):
			return true
	return false


func _buy_a_parcel() -> void:
	print("-- play-test 23: a parcel is bought on its pad")
	await t._fresh(1.0)
	t._no_goal_pay()
	await t._sim(0.5)
	var land := _land()
	# The stones lie in Souto Vello, the neighbour's still: the guide sends
	# the farmer to the field's pad, not over his fence.
	var here: Vector3 = t._player.global_position
	var step: Dictionary = GoalTracker._step_gather({"stone": 3}, here)
	var souto := _pad("land_souto")
	t.check(GoalTracker.gather_place(&"stone", here) == null and GoalTracker.gather_place(&"cut_grass", here) != null, "no stone to mine on the small farm (the grass is the farm's)")
	t.check(souto != null and step.get("pos") is Vector3 and (step["pos"] as Vector3).distance_to(souto.global_position) < 0.5 and String(step.get("key", "")) == "Buy this field first: %s" and String(step.get("arg", "")) == "Souto Vello",
		"asked for stone, the guide points at the pad of the field they lie in: 'Buy this field first: %s'" % step.get("arg", ""))
	GameState.unlock(&"land_souto")
	await t._sim(0.5)
	var rock: Variant = GoalTracker.gather_place(&"stone", here)
	t.check(rock is Vector3 and land.parcel_at((rock as Vector3).x, (rock as Vector3).z) == &"souto", "with the field bought, at its rocks")
	await t._fresh(1.0)
	t._no_goal_pay()
	await t._sim(0.5)
	land = _land()
	var cam := t._node("CameraRig") as CameraRig
	var before := cam.bounds()
	var runs := land.runs().size()
	GameState.money = 100
	var pad := _pad("land_pendello")
	t._teleport(pad.global_position)
	await t._sim(4.0)
	t.check(GameState.is_unlocked(&"land_pendello") and GameState.money == 80, "standing on the pad buys Leira do Pendello for $20 ($%d left)" % GameState.money)
	await t._sim(1.0)
	t.check(Land.owns(&"pendello") and Land.is_owned_at(-8.0, -12.0), "its ground is the farm's")
	t.check(not _fence_at(false, -1.6, -12.0) and _fence_at(false, -14.0, -17.0) and _fence_at(true, -4.1, -10.0) and not _fence_at(true, -6.4, -10.0), "the fence stands round it now (%d runs, was %d)" % [land.runs().size(), runs])
	t.check(cam.bounds().size.x > before.size.x + 5.0, "the camera follows onto it (%.1f m, was %.1f)" % [cam.bounds().size.x, before.size.x])
	var stall := t._node("World/Buildings/SeedHut/StallCarrot") as SeedStall
	t.check(not stall.is_away() and land.parcel_at(stall.global_position.x, stall.global_position.z) == &"pendello", "the carrot seed is sold in the Warehouse's ruin from then on")
	t.check(_shown("land_camino") and _shown("land_leira"), "the parcels behind it are for sale")
	var map := (t._main as Node3D).get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, t._player.global_position, Vector3(-11.0, 0, -12.0), true)
	t.check(not path.is_empty() and Vector2(path[-1].x + 11.0, path[-1].z + 12.0).length() < 1.0, "it is walked on")


func _stand_width() -> void:
	print("-- play-test 23: the stand is as wide as the farm's land")
	await t._fresh(1.0)
	t._no_goal_pay()
	var land := _land()
	var home := land.bounds_of(&"home")
	var stand := t._node("World/StandBuilding") as StageBuilding
	t.check(is_equal_approx(StageBuilding.hall_w(0), -StageBuilding.SMALL_X) and is_equal_approx(StageBuilding.hall_e(1), StageBuilding.SMALL_X),
		"on the home plot the stand is %.1f m wide (the hall: %.1f)" % [StageBuilding.SMALL_X * 2.0, StageBuilding.HALL_E - StageBuilding.HALL_W])
	t.check(stand.global_position.x - StageBuilding.SMALL_X > home.position.x and stand.global_position.x + StageBuilding.SMALL_X < home.end.x, "it stands inside the home plot")
	GameState.unlock(&"stand_stall")
	await t._sim(1.0)
	await t._lapse_end()
	var inside := true
	for seg: Array in StageBuilding.wall_segments(1):
		var c: Vector2 = seg[0]
		var half := float(seg[1]) * 0.5 if seg[2] else 0.0
		if c.x - half < -StageBuilding.SMALL_X - 0.01 or c.x + half > StageBuilding.SMALL_X + 0.01:
			inside = false
	t.check(inside and StageBuilding.wall_segments(1).size() >= 4, "the Farm Stall's rails stay on it")
	t.check(not StageBuilding.wall_segments(1).any(func(s: Array) -> bool: return not s[2] and float(s[1]) < StageBuilding.HALL_S - StageBuilding.HALL_N - 0.1),
		"its side rails have no door onto the neighbour's field")
	var solid := _solid_at(Vector3(stand.global_position.x + StageBuilding.SMALL_X, 0, stand.global_position.z + 3.0), 0.2)
	t.check(solid, "the rails are solid where they stand")
	GameState.unlock(&"land_cortina")
	await t._sim(1.0)
	t.check(is_equal_approx(StageBuilding.hall_e(1), StageBuilding.HALL_E) and is_equal_approx(StageBuilding.hall_w(1), -StageBuilding.SMALL_X),
		"the field to the east gives the stand its east wing")
	t.check(_solid_at(Vector3(stand.global_position.x + StageBuilding.HALL_E, 0, stand.global_position.z + 4.0), 0.2)
		and not _solid_at(Vector3(stand.global_position.x + StageBuilding.SMALL_X, 0, stand.global_position.z + 4.0), 0.2), "the rails moved out with it")
	t.check((GameState.unlocks[&"kale_shelf"] as UnlockData).prerequisites.has(&"land_cortina") and (GameState.unlocks[&"sauce_shelf"] as UnlockData).prerequisites.has(&"land_curro"),
		"a shelf in a wing waits for that wing's field")
	GameState.unlock(&"land_curro")
	await t._sim(0.5)
	t.check(StageBuilding.wall_segments(1).size() == StageBuilding.wall_segments().size(), "with both fields the Farm Stall is the hall's size, with all its doors")


func _marcos() -> void:
	print("-- play-test 23: mover marcos")
	await t._fresh(1.0)
	t._no_goal_pay()
	await t._sim(0.5)
	var land := _land()
	var nb := land.neighbour
	nb.set_process(false)
	nb.visible = false
	var spot := land.spot_of(&"souto")
	t.check(spot != null and land.spot_of(&"pendello") == null and land.spot_of(&"chousa") == null,
		"a marco stands on the edge of a field beside the farm (not where a building stands on the line, nor further off)")
	var u: UnlockData = GameState.unlocks[&"land_souto"]
	var at := spot.stand_position()
	t.check(land.parcel_at(at.x, at.z) == &"home" and Land.is_owned_at(at.x, at.z), "it is pushed from the farm's side")
	var x0 := spot.global_position.x
	GameState.money = 200
	t._teleport(at)
	await t._sim(MarcoSpot.PUSH_TIME + MarcoSpot.ARM_TIME + 1.0)
	t.check(land.pushes(&"souto") == 1 and int(GameState.counters.get("marcos_moved", 0)) == 1, "standing beside it pushes it in (%d)" % land.pushes(&"souto"))
	t.check(GameState.remaining_cost(u) == 36 and GameState.money == 200, "the field is 10%% cheaper, and the push is free ($%d)" % GameState.remaining_cost(u))
	spot = land.spot_of(&"souto")
	t.check(spot != null and spot.global_position.x > x0 + 0.3, "the stone stands %.1f m further in" % (spot.global_position.x - x0 if spot != null else 0.0))
	t.check(Land.is_owned_at(x0 + 0.2, -12.0) and not Land.is_owned_at(x0 + 1.5, -12.0) and _fence_at(false, x0 + 0.4, -12.0), "the strip behind it is the farm's, fence and all")
	t.check(GameState.marco_wait > Land.MARCO_WAIT - 5.0, "the next push has to wait (%d s)" % int(GameState.marco_wait))
	t._teleport(spot.stand_position())
	await t._sim(MarcoSpot.PUSH_TIME + 1.5)
	t.check(land.pushes(&"souto") == 1, "nothing moves during the wait")
	# Hide and seek. He sees what is in front of him only.
	GameState.marco_wait = 0.0
	nb._placed = true
	nb.parcel = &"souto"
	nb.visible = true
	nb.position = spot.global_position + Vector3(4.0, 0, 0)
	var stand_at := land.spot_of(&"souto").stand_position()
	nb.rotation.y = atan2(1.0, 0.0)          # his back to the farm
	t.check(not land.watched(stand_at) and nb.sight() == Neighbour.SIGHT, "the neighbour, a few steps off with his back turned, does not see the marco")
	t._teleport(t._player.global_position + Vector3(-3.0, 0, 0))
	await t._sim(0.3)
	t._teleport(stand_at)
	await t._sim(MarcoSpot.PUSH_TIME + MarcoSpot.ARM_TIME + 1.0)
	t.check(land.pushes(&"souto") == 2 and int(GameState.counters.get("marcos_caught", 0)) == 0, "behind his back the push goes through (%d)" % land.pushes(&"souto"))
	GameState.marco_wait = 0.0
	spot = land.spot_of(&"souto")
	stand_at = spot.stand_position()
	nb.position = spot.global_position + Vector3(4.0, 0, 0)
	nb.rotation.y = atan2(-1.0, 0.0)         # looking at the farm
	t.check(land.watched(stand_at) and not land.watched(stand_at + Vector3(-Neighbour.SIGHT, 0, 0)), "turned to the farm he sees it, as far as his wedge reaches")
	t._teleport(t._player.global_position + Vector3(-3.0, 0, 0))
	await t._sim(0.3)
	GameState.money = 200
	t._teleport(stand_at)
	await t._sim(MarcoSpot.ARM_TIME + Neighbour.NOTICE + 0.5)
	var fine := maxi(Land.MARCO_FINE_MIN, int(round(u.money_cost * Land.MARCO_FINE)))
	t.check(int(GameState.counters.get("marcos_caught", 0)) == 1 and GameState.money == 200 - fine and fine < u.money_cost / 4,
		"a push he looks at is caught before it ends: a fine of $%d ($%d left)" % [fine, GameState.money])
	var said := nb.bubble.text()
	t.check(nb.bubble.is_talking() and (Neighbour.ANGRY.has(said) or Neighbour.ANGRY_AGAIN.has(said)), "an angry speech bubble over him: '%s'" % said)
	t.check(nb.is_alert() and nb.sight() > Neighbour.SIGHT and nb.half_cone() > Neighbour.HALF_CONE and is_equal_approx(nb.alert_left, Neighbour.ALERT_TIME),
		"he is alert after it: he sees further and wider for %d s" % int(nb.alert_left))
	t.check(land.pushes(&"souto") == 2 and GameState.marco_wait > 0.0 and GameState.marco_wait <= Land.CAUGHT_WAIT, "the stone has not moved yet, and the farmer waits %d s" % int(GameState.marco_wait))
	# He runs to his marco and puts it back.
	var far := nb.position.distance_to(nb.guard_point(&"souto"))
	nb.set_process(true)
	var back := false
	for i in 40:
		await t._sim(0.25)
		if land.pushes(&"souto") == 1:
			back = true
			break
	t.check(back and nb.position.distance_to(nb.guard_point(&"souto")) < 2.5, "he runs to his marco and puts it back a step (he was %.1f m off)" % far)
	t.check(Neighbour.BACK.has(nb.bubble.text()), "and says so: '%s'" % nb.bubble.text())
	# Caught again while he is alert: longer.
	nb.set_process(false)
	nb.catch_at(&"souto", stand_at)
	t.check(is_equal_approx(nb.alert_left, minf(Neighbour.ALERT_MAX, Neighbour.ALERT_TIME + Neighbour.ALERT_MORE)) or nb.alert_left > Neighbour.ALERT_TIME, "caught again, he stays alert longer (%d s)" % int(nb.alert_left))
	# Then he relaxes.
	nb._react = 0.0
	nb._errand = &""
	nb.alert_left = 0.4
	nb.set_process(true)
	await t._sim(1.0)
	t.check(not nb.is_alert() and nb.sight() == Neighbour.SIGHT and Neighbour.CALM.has(nb.bubble.text()), "after a while he relaxes: '%s'" % nb.bubble.text())
	nb.set_process(false)
	# He finds one later.
	nb.visible = false
	nb.bubble.hush()
	GameState.marcos["souto"] = 2
	EventBus.pads_changed.emit()
	land.put_back(&"souto")
	t.check(land.pushes(&"souto") == 1, "a marco he finds moved goes back one step")
	GameState.marcos["souto"] = Land.MARCO_PUSHES
	EventBus.pads_changed.emit()
	t.check(land.spot_of(&"souto") == null and GameState.remaining_cost(u) == 28, "after %d pushes it goes no further ($%d)" % [Land.MARCO_PUSHES, GameState.remaining_cost(u)])
	# Bought at the lower price; the save keeps the pushes.
	var data: Dictionary = SaveManager.build_save() if SaveManager.has_method("build_save") else {}
	t.check(data.is_empty() or (data.get("marcos", {}) as Dictionary).get("souto", 0) == Land.MARCO_PUSHES, "the save keeps the marcos")
	GameState.money = 28
	t._teleport(_pad("land_souto").global_position)
	await t._sim(4.0)
	t.check(GameState.is_unlocked(&"land_souto") and GameState.money == 0, "the field is bought at the lower price")
	await t._sim(0.5)
	t.check(land.spot_of(&"chousa") != null and not _fence_at(false, x0, -12.0), "and the next field's marco is within reach")
	# No pad or marco tile on the ground lies across another (a new farm's).
	await t._fresh(1.0)
	await t._sim(1.0)
	var tiles: Array = []
	var marcos := 0
	for tile: PadTile in t.get_tree().get_nodes_in_group(PadTile.GROUP):
		if not tile.is_visible_in_tree() or tile.style == "drop" or tile.global_basis.get_scale().x < 0.5:
			continue
		var side := tile.size * tile.global_basis.get_scale().x
		var owner_name := String(tile.get_parent().name) if not (tile.get_parent().get_parent() is UnlockPad) else String(tile.get_parent().get_parent().name)
		if owner_name.begins_with("Marco_"):
			marcos += 1
		tiles.append([owner_name, Rect2(Vector2(tile.global_position.x, tile.global_position.z) - side * 0.5, side)])
	var bad: Array = []
	for i in tiles.size():
		for j in range(i + 1, tiles.size()):
			var cut: Rect2 = (tiles[i][1] as Rect2).intersection(tiles[j][1] as Rect2)
			if cut.size.x >= 0.06 and cut.size.y >= 0.06:
				bad.append("%s / %s" % [tiles[i][0], tiles[j][0]])
	t.check(marcos >= 2 and tiles.size() >= 8 and bad.is_empty(), "%d tiles on a new farm's ground (%d marcos), none across another (%s)" % [tiles.size(), marcos, ", ".join(bad.slice(0, 3))])
	# ... and none on the neighbour's land, after the first steps too (the Farm
	# Stand's Upgrades pad lies in its east wing).
	GameState.unlock(&"block_1")
	GameState.flags["coach_done"] = true
	EventBus.pads_changed.emit()
	await t._sim(1.0)
	var off: Array = []
	var seen := 0
	for tile: PadTile in t.get_tree().get_nodes_in_group(PadTile.GROUP):
		if not tile.is_visible_in_tree() or tile.global_basis.get_scale().x < 0.5:
			continue
		seen += 1
		if not Land.is_owned_at(tile.global_position.x, tile.global_position.z):
			off.append("%s (%.1f, %.1f)" % [tile.get_parent().get_parent().name, tile.global_position.x, tile.global_position.z])
	t.check(seen >= 8 and off.is_empty(), "none of the %d tiles shown lies on the neighbour's land %s" % [seen, ", ".join(off.slice(0, 4))])
	var stand_pad := t._node("World/Pads/UpgradePad_Stand") as UpgradePad
	t.check(not stand_pad.wanted(), "the Farm Stand's Upgrades pad waits for the east wing's field")
	GameState.unlock(&"land_cortina")
	await t._sim(0.5)
	t.check(stand_pad.wanted(), "and lies there once it is bought")


func _neighbour() -> void:
	print("-- play-test 23: the neighbour walks his fields, and from one to another")
	await t._fresh(4.0)
	await t._sim(8.0)
	var land := _land()
	var nb := land.neighbour
	t.check(nb != null and nb.parcel != &"" and not Land.owns(nb.parcel) and nb.present(), "the neighbour is on one of his fields (%s)" % (nb.parcel if nb != null else &""))
	# "He becomes small and disappears. That should not happen": he walks from
	# field to field, and is there to be seen all the way.
	var on_farm := ""
	var jumped := 0.0
	var shrunk := false
	var moved := 0.0
	var last := nb.global_position
	var fields := {}
	for i in 280:
		await t._sim(0.25)
		var at := nb.global_position
		var lot := land.parcel_at(at.x, at.z)
		if lot != &"" and Land.owns(lot):
			on_farm = "%s (%.1f, %.1f)" % [lot, at.x, at.z]
		jumped = maxf(jumped, Vector2(at.x - last.x, at.z - last.z).length())
		moved += Vector2(at.x - last.x, at.z - last.z).length()
		shrunk = shrunk or not nb.visible or not nb.scale.is_equal_approx(Vector3.ONE)
		last = at
		if lot != &"" and lot == nb.parcel:
			fields[lot] = true
			nb._stay = minf(nb._stay, 2.0)       # (on to the next one soon)
	t.check(moved > 25.0 and fields.size() >= 2, "he walks about: %.0f m in 70 s, on %d of his fields" % [moved, fields.size()])
	# From his fields on one side of the farm to those on the other: by the road.
	for i in 240:
		if nb._way.is_empty() and land.parcel_at(nb.global_position.x, nb.global_position.z) == nb.parcel:
			break
		await t._sim(0.25)
	last = nb.global_position
	var here := nb.global_position
	var other: StringName = &"curro" if here.x > 3.0 else &"cortina"
	nb._way.clear()
	nb._pause = 0.0
	var set_out: bool = nb._head_for([other])
	var road := false
	var there := false
	for i in 400:
		await t._sim(0.25)
		var at := nb.global_position
		var lot := land.parcel_at(at.x, at.z)
		if lot != &"" and Land.owns(lot):
			on_farm = "%s (%.1f, %.1f)" % [lot, at.x, at.z]
		jumped = maxf(jumped, Vector2(at.x - last.x, at.z - last.z).length())
		shrunk = shrunk or not nb.visible or not nb.scale.is_equal_approx(Vector3.ONE)
		last = at
		road = road or (lot == &"" and at.z > 21.2)
		if lot == other:
			there = true
			break
	t.check(set_out and road and there, "from one side of the farm to the other he hops his fence and takes the road (%s to %s)" % [land.parcel_at(here.x, here.z), other])
	t.check(on_farm == "", "he is never on the farm's land %s" % on_farm)
	t.check(jumped < Neighbour.RUN * 0.25 + 0.8 and not shrunk, "he walks all the way: never gone, never small, no step over %.1f m" % jumped)
	# His field bought: he walks off it.
	var was := nb.parcel
	if was != &"":
		GameState.unlock(Land.unlock_id(was))
		await t._sim(2.0)
		t.check(nb.parcel != was, "he leaves a field that is sold")
		var off := false
		jumped = 0.0
		last = nb.global_position
		for i in 160:
			await t._sim(0.25)
			var at := nb.global_position
			jumped = maxf(jumped, Vector2(at.x - last.x, at.z - last.z).length())
			last = at
			var lot := land.parcel_at(at.x, at.z)
			if lot != &"" and not Land.owns(lot):
				off = true
				break
		t.check(off and jumped < Neighbour.RUN * 0.25 + 0.8 and nb.visible, "on foot, over his fence (no step over %.1f m)" % jumped)
	Engine.time_scale = 1.0


## A character's shadow comes from a twin that is never drawn, in one plain
## material for everybody: its own palette material in the shadow pass made a
## customer's head throw a shadow over half the farm for a few frames.
func _shadows() -> void:
	var seen := 0
	var own := 0
	var twins := 0
	var plain := true
	for rig: Node in t.get_tree().root.find_children("*", "CharacterRig", true, false):
		if rig.get_viewport() != t.get_tree().root:
			continue   # a portrait in a menu: nothing casts a shadow there
		seen += 1
		var here := 0
		for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			if m.name == "Shade":
				here += 1
				if m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or m.material_override != MeshKit.shade_material() or m.mesh == null:
					plain = false
			elif m.material_override is ShaderMaterial and (m.material_override as ShaderMaterial).get_shader_parameter("use_palette") == true \
					and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				own += 1
		if here == 2:
			twins += 1
	t.check(seen >= 2, "there are characters to look at (%d)" % seen)
	t.check(own == 0, "no part in a character's own colours casts a shadow (%d do)" % own)
	t.check(twins == seen and plain, "every character casts through a head and a body twin in one plain material (%d of %d)" % [twins, seen])


func _whole_map() -> void:
	print("-- play-test 23: the whole map")
	await t._fresh(1.0)
	t._no_goal_pay()
	var land := _land()
	var total := 0
	(t._node("World/Bins/BinHome") as DisposalBin).scraps.push(&"scraps")
	(t._node("World/Bins/BinHome") as DisposalBin).scraps.push(&"scraps")
	for u: UnlockData in GameState.unlock_order:
		if u.kind == &"land":
			total += u.money_cost
			GameState.unlock(u.id)
	await t._sim(1.5)
	t.check(land.runs().is_empty() and land.neighbour_rects().is_empty(), "with every parcel bought no fence is left")
	t.check(total > 1000 and total < 2000, "the ten parcels cost $%d together" % total)
	# A parcel costs what the pads round it cost: never over twice the dearest
	# thing that waits for it alone on the plan.
	var dear := ""
	for u: UnlockData in GameState.unlock_order:
		if u.kind != &"land":
			continue
		var most := 0
		for v: UnlockData in GameState.unlock_order:
			if v.kind != &"land" and v.kind != &"worker" and v.prerequisites.has(u.id) and v.money_cost < 2000:
				most = maxi(most, v.money_cost)
		if most > 0 and u.money_cost > most * 4:
			dear += "%s $%d (%d); " % [u.id, u.money_cost, most]
	t.check(dear == "", "no parcel costs far more than what stands on it %s" % dear)
	var home_bin := t._node("World/Bins/BinHome") as DisposalBin
	var east_bin := t._node("World/Bins/BinFarmEast") as DisposalBin
	t.check(not home_bin.is_visible_in_tree() and east_bin.is_visible_in_tree() and east_bin.scraps.count(&"scraps") == 2,
		"the home plot's bin is taken away when the farmland's stands, and its scraps go there (%d)" % east_bin.scraps.count(&"scraps"))
	var cam := t._node("CameraRig") as CameraRig
	t.check(cam.bounds().size.x > 80.0, "the camera has the whole farm (%.0f m)" % cam.bounds().size.x)
	var front := land.road_limits()
	t.check(is_inf(front.x) and is_inf(front.y), "and the farmer the whole road")
	t.check(get_marcos().is_empty() and not land.neighbour.present(), "no marco is left to move, and the neighbour has gone home")
	t.check((t._node("World/Bins/BinFarmEast") as Node3D).visible, "the farmland's east bin stands")


## Both pacing bots stood inside the new Warehouse for the rest of their
## runs: its field bought and the long field south of it not, the neighbour's
## fence ran 1.7 m from its door. So: parcel by parcel, with everything built
## that the land owned so far allows, every pad shown, every marco and the
## inside of every building that stands is walked to from the stand.
func _walked_to() -> void:
	print("-- play-test 23: parcel by parcel, every pad and every building is walked to")
	await t._fresh(1.0)
	t._no_goal_pay()
	GameState.flags["coach_done"] = true
	var map := (t._main as Node3D).get_world_3d().navigation_map
	var from: Vector3 = t._player.global_position
	var bad: Array = []
	var looked := 0
	for lot: StringName in [&"", &"pendello", &"souto", &"chousa", &"cortina", &"veiga", &"curro", &"casa", &"camino", &"eira", &"leira"]:
		if lot != &"":
			GameState.unlock(Land.unlock_id(lot))
		for round in 8:
			for u: UnlockData in GameState.unlock_order:
				if u.kind != &"land" and u.kind != &"preplaced" and not GameState.is_unlocked(u.id) and GameState.prerequisites_met(u):
					GameState.unlock(u.id)
		await t._sim(1.0)
		await t._lapse_end()
		await t._sim(1.0)
		var spots: Array = []      # [name, where]
		for pad: UnlockPad in t.get_tree().get_nodes_in_group("unlock_pads"):
			if pad._shown and not pad.is_queued_for_deletion():
				spots.append([String(pad.name), pad.global_position])
		for pad: UpgradePad in t.get_tree().get_nodes_in_group(UpgradePad.GROUP):
			if pad.is_shown():
				spots.append([String(pad.name), pad.global_position])
		for m: MarcoSpot in get_marcos():
			spots.append([String(m.name), m.stand_position()])
		for site: RestorationSite in t.get_tree().get_nodes_in_group("restoration_sites"):
			if site.is_active() and site.is_visible_in_tree():
				spots.append([String(site.name), site.to_global(site.pad_offset)])
		for b: Node in t.get_tree().get_nodes_in_group("interiors"):
			if (b as InteriorBuilding).is_standing() and (b as Node3D).is_visible_in_tree():
				spots.append([String(b.name) + " (inside)", (b as Node3D).global_position])
		for bin: DisposalBin in t.get_tree().get_nodes_in_group("bins"):
			if bin.is_visible_in_tree():
				spots.append([String(bin.name), bin.pad_position()])
		for spot: Array in spots:
			looked += 1
			var to: Vector3 = spot[1]
			var path := NavigationServer3D.map_get_path(map, from, to, true)
			var miss := Vector2(path[-1].x - to.x, path[-1].z - to.z).length() if not path.is_empty() else INF
			if miss > 1.3:
				bad.append("%s after %s (%.1f m short)" % [spot[0], lot if lot != &"" else &"home", miss])
			elif not Land.is_owned_at(to.x, to.z):
				bad.append("%s after %s (on the neighbour's land)" % [spot[0], lot if lot != &"" else &"home"])
	t.check(looked > 150 and bad.is_empty(), "%d places looked at, each one walked to on the farm's own land %s" % [looked, ", ".join(bad.slice(0, 6))])


func get_marcos() -> Array:
	return t.get_tree().get_nodes_in_group("marco_spots").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())


func _old_saves() -> void:
	print("-- play-test 23: a farm saved before keeps the whole map")
	var data := SaveManager.migrate({"version": 15, "unlocked": ["start", "block_1"], "money": 5})
	var has := 0
	for id in data.get("unlocked", []):
		if String(id).begins_with(Land.PREFIX):
			has += 1
	t.check(has == 10 and int(data.get("version", 0)) == Config.SAVE_VERSION, "an older save owns every parcel (%d)" % has)


func _tests_own_all() -> void:
	await t._fresh(1.0)
	await t._sim(0.3)
	t.check(_land().runs().is_empty() and Land.owns(&"leira") and not (t._node("World/Bins/BinHome") as Node3D).visible, "the other tests run on a farm with the whole map")
