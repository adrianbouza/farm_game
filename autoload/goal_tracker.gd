extends Node
## Farm Journal: the data-driven goal list (data/goals). It pays a goal's small
## reward when the goal is met and tells the HUD which one to show.
##
## Review of December 2026: every goal is watched from the start and paid when
## it is met, in whatever order. The journal used to pay only the one goal it
## showed: a player who left "Fill a pickup order" for later lost the reward
## of every goal after it ($63,700 of the $66,865 came after goal 35), and a
## goal met ahead of its turn paid nothing. The goal the journal shows is
## still the first one open, but it can be put off with "Later" (later()).

## Saved with the farm (GameState.flags): ids of the goals put off, oldest first.
const LATER := "goals_later"

var _slow: float = 0.0
## Goals seen while still unmet since the farm was loaded: only those pay.
## (A goal that is already met when a farm is loaded was met before the
## journal knew it: a goal added by an update, on a farm that is past it.)
var _seen: Dictionary = {}


## Called when the game state is replaced (new game, load).
func reset() -> void:
	_seen = {}
	_slow = 0.0


## The goal the journal shows: the first one not done, in the journal's order;
## those put off with "Later" come after all the others.
func current() -> GoalData:
	var later := later_ids()
	var parked: GoalData = null
	for g in GameState.goals:
		if GameState.goals_done.has(String(g.id)):
			continue
		if not later.has(String(g.id)):
			return g
		if parked == null or later.find(String(g.id)) < later.find(String(parked.id)):
			parked = g
	return parked


func later_ids() -> Array:
	var v: Variant = GameState.flags.get(LATER, [])
	return v if v is Array else []


## True when the goal shown can be put off: the first steps are over and
## another goal is waiting.
func can_put_off() -> bool:
	if not GameState.flags.has("coach_done"):
		return false
	var open := 0
	for g in GameState.goals:
		if not GameState.goals_done.has(String(g.id)):
			open += 1
	return open > 1


## "Later": the goal shown goes behind the others. It is still paid when met.
func later() -> void:
	var g := current()
	if g == null or not can_put_off():
		return
	var ids := later_ids().duplicate()
	ids.erase(String(g.id))
	ids.append(String(g.id))
	GameState.flags[LATER] = ids
	EventBus.goal_changed.emit()
	SaveManager.save_game()


## [done, needed] for a goal.
func progress(g: GoalData) -> Array:
	match g.kind:
		&"unlock":
			return [1 if GameState.is_unlocked(g.target) else 0, 1]
		&"restore":
			var r: RestorationData = GameState.restorations.get(g.target)
			# (play-test 20: stages done; there is no rubble to clear first)
			var total := r.stages.size() if r != null else 1
			if GameState.restoration_done(g.target):
				return [total, total]
			return [clampi(int(GameState.restoration_state(g.target)["stage"]) - 1, 0, total) if GameState.restoration.has(String(g.target)) else 0, total]
		&"produce":
			return [mini(int(GameState.produced_total.get(String(g.target), 0)), g.count), g.count]
		&"order":
			return [mini(int(GameState.counters.get("orders_" + String(g.target), 0)), g.count), g.count]
		&"tiles":
			return [mini(_tiles(g.target), g.count), g.count]
		&"counter":
			# Play-test 4: a lifetime counter ("dug", "composted", "planted").
			# (Play-test 23: a farm that owns every field has no marco left to
			# move: an older save, or one that bought them all first.)
			if g.target == &"marcos_moved" and _all_land_owned():
				return [g.count, g.count]
			return [mini(int(GameState.counters.get(String(g.target), 0)), g.count), g.count]
		&"upgrade":
			return [mini(GameState.get_upgrade_level(g.target), g.count), g.count]
	return [0, 1]


func _all_land_owned() -> bool:
	for u: UnlockData in GameState.unlock_order:
		if u.kind == &"land" and not GameState.is_unlocked(u.id):
			return false
	return true


func is_met(g: GoalData) -> bool:
	var p := progress(g)
	return int(p[0]) >= int(p[1])


func text(g: GoalData) -> String:
	var p := progress(g)
	match g.kind:
		&"restore":
			return tr("%s: stage %d/%d" % [g.text, mini(int(p[0]) + 1, int(p[1])), int(p[1])])
		&"produce", &"order", &"tiles", &"upgrade", &"counter":
			# (Translated here: the note cannot look up a sentence with numbers in it.)
			return "%s: %d/%d" % [tr(g.text), int(p[0]), int(p[1])] if int(p[1]) > 1 else g.text
	return g.text


## v4: true when the player can pay for the current goal right now (the goal
## note then reads "Ready!").
func is_ready(g: GoalData) -> bool:
	if g == null or is_met(g):
		return false
	match g.kind:
		&"unlock":
			var u: UnlockData = GameState.unlocks.get(g.target)
			return u != null and GameState.prerequisites_met(u) and u.material_costs.is_empty() and u.heart_cost <= 0 \
				and GameState.money >= GameState.remaining_cost(u)
		&"upgrade":
			var up: UpgradeData = GameState.upgrade_defs.get(g.target)
			return up != null and GameState.can_buy_upgrade(up)
	return false


func _field(field_name: StringName) -> Field:
	for f: Field in get_tree().get_nodes_in_group("fields"):
		if f.name == field_name:
			return f
	return null


## Tiles owned in a v4 field (from the saved state; play-test 4 has no tiles).
func _tiles(field_name: StringName) -> int:
	var st: Dictionary = GameState.fields.get(String(field_name), {})
	return (st.get("tiles", []) as Array).size()


func icon(g: GoalData) -> Texture2D:
	if g.kind == &"produce":
		return UiKit.item_icon(g.target)
	return null


## World position of whatever the goal is about (null if it cannot be found).
func target_position(g: GoalData) -> Variant:
	var tree := get_tree()
	match g.kind:
		&"unlock":
			var u: UnlockData = GameState.unlocks.get(g.target)
			# Play-test 21: a worker is hired on its pad beside its job; until
			# the hut stands, the hut's pad is where to go.
			if u != null and u.kind == &"worker" and not GameState.is_unlocked(&"helper_hut"):
				return target_position(_goal_for(&"helper_hut"))
			for pad: UnlockPad in tree.get_nodes_in_group("unlock_pads"):
				if pad.unlock_id == g.target:
					return pad.global_position
			# Not purchasable yet: point at the restoration that leads to it.
			if u != null:
				for p in u.prerequisites:
					if String(p).begins_with("restore_") and not GameState.is_unlocked(p):
						return _site_position(StringName(String(p).trim_prefix("restore_")))
		&"restore":
			return _site_position(g.target)
		&"counter":
			return _counter_place(String(g.target))
		&"produce":
			# (play-test 22: scraps come from the green bin: its drop pad)
			if g.target == &"scraps":
				var farmer := GameState.player()
				return _bin_pad(farmer.global_position if farmer != null else Vector3.ZERO)
			# Play-test 22: trees and rocks: the nearest one that is ready. (A
			# gather area's own node may stand anywhere: the Field Stones' is at
			# the middle of the farm, and "here" was a ring among the crops.)
			var farmer2 := GameState.player()
			var rock: Variant = gather_place(g.target, farmer2.global_position if farmer2 != null else Vector3.ZERO)
			if rock != null:
				return rock
			for n in tree.get_nodes_in_group("producers"):
				if (n as Node3D).is_visible_in_tree() and (n.call("produced_items") as Array).has(g.target):
					# (an animal's product lies on its pen's own pile)
					if n is AnimalPen and (n as AnimalPen).product != null:
						return (n as AnimalPen).product.global_position
					return (n as Node3D).global_position
		&"order":
			for b: VehicleBay in tree.get_nodes_in_group("vehicle_bays"):
				if b.data.id == g.target:
					return b.global_position
		&"upgrade":
			# Play-test 3: the building that sells it.
			var up: UpgradeData = GameState.upgrade_defs.get(g.target)
			var st := UpgradeStation.for_tab(tree, up.tab) if up != null else null
			if st != null and st.is_open():
				return st.global_position
	return null


## Play-test 4: where the next step of the farming cycle happens: a wild
## cell to dig, a compost bin with scraps, the Seed Shed (or a composted cell
## once the farmer carries packets).
func _counter_place(counter: String) -> Variant:
	var tree := get_tree()
	var p := GameState.player()
	var from: Vector3 = p.global_position if p != null else Vector3.ZERO
	var carrying := func(test: Callable) -> bool:
		var st: Variant = p.get("stack") if p != null else null
		if st is ItemContainer:
			for id: StringName in (st as ItemContainer).items:
				if test.call(id):
					return true
		return false
	var want := Field.WILD
	if counter == "marcos_moved":
		var spot := _nearest_marco(from)
		return spot.stand_position() if spot != null else null
	match counter:
		"composted":
			if not carrying.call(func(id: StringName) -> bool: return id == &"scraps"):
				var src := GameState.find_source(&"scraps", from)
				return src.global_position if src != null else null
			want = Field.DUG
		"planted":
			if not carrying.call(func(id: StringName) -> bool: return Field.crop_of_seed(id) != &""):
				var shed := tree.get_first_node_in_group("seed_stalls") as Node3D
				return shed.global_position if shed != null else null
			want = Field.FED
	for f in Field.owned(tree):
		for i in f.cell_count():
			if f.cell_state(i) == want:
				return f.to_global(f.cell_position(i))
	return null


# ---------------------------------------------------------------- the coach (play-test 5)
## One short instruction for what to do right now, and where: "go here, do
## this". {"key": English sentence (may hold one %s), "arg": its value or "",
## "pos": Vector3 or null, "icon": item id or &""}. Empty when there is
## nothing to say.
func coach_step() -> Dictionary:
	var g := current()
	var p := GameState.player()
	if g == null or p == null or not p.is_inside_tree():
		return {}
	var from: Vector3 = p.global_position
	match g.kind:
		&"produce":
			if g.target == &"cut_grass":
				return _step_cut(from)
			if g.target == &"scraps":
				return _step_scraps(from)
			var where: Variant = target_position(g)
			var it: ItemData = GameState.items.get(g.target)
			# Play-test 22: a workshop's product, one step at a time.
			var maker := _maker_of(g.target)
			if maker != null:
				return _step_make(maker, g.target, from, g.count - int(progress(g)[0]), false)
			# Play-test 22: "Make Stone here", with the ring among the crops,
			# was the guide for "Break 3 stones from the Field Stones".
			if gather_place(g.target, from) != null:
				return _step(GATHER_TEXT.get(g.target, "Collect %s here"), it.display_name if it != null else String(g.target), gather_place(g.target, from), g.target)
			var made := false
			for n in get_tree().get_nodes_in_group("producers"):
				made = made or (n is ProcessingBuilding and (n.call("produced_items") as Array).has(g.target))
			return _step("Make %s here" if made else "Collect %s here", it.display_name if it != null else String(g.target), where, g.target)
		&"counter":
			# Play-test 8: the tutorial's market steps.
			if g.target == &"stocked":
				return _step_earn(from)
			if g.target == &"served":
				return _step_serve(from)
			if g.target == &"shelf_enlarged":
				return _step_shelf(from)
			if g.target == &"marcos_moved":
				return _step_marco(from)
			return _step_farm(from, String(g.target))
		&"unlock":
			var u: UnlockData = GameState.unlocks.get(g.target)
			if u == null:
				return {}
			if u.kind == &"worker":
				if not GameState.is_unlocked(&"helper_hut"):
					return _step("First build the Workers Hut: stand on its pad", "", target_position(_goal_for(&"helper_hut")))
				# Play-test 21: every bed taken: the hut grows first.
				if GameState.job_open(u) and not GameState.hut_has_room():
					var bigger: UpgradeData = GameState.upgrade_defs.get(&"bigger_hut")
					var pads := get_tree().get_nodes_in_group("upgrade_pads").filter(func(p: Node) -> bool: return p.get("upgrade_id") == &"bigger_hut")
					var at: Variant = (pads[0] as Node3D).global_position if not pads.is_empty() else target_position(_goal_for(&"helper_hut"))
					if bigger != null and not GameState.has_upgrade_materials(bigger):
						var step := _step_gather(GameState.upgrade_missing(bigger), from, at)
						if not step.is_empty():
							return step
					return _step("The Workers Hut is full: build a Bigger Hut", "", at)
			var pad: Variant = target_position(g)
			if not GameState.prerequisites_met(u):
				# (review of December 2026: the arrow goes to what is missing, when
				# that is a pad or a building site of its own)
				var first := _missing_goal(u)
				return _step("First: %s", _missing_name(u), target_position(first) if first != null else pad)
			if u.material_costs.is_empty() and u.heart_cost <= 0 and GameState.money < GameState.remaining_cost(u):
				return _step_earn(from)
			# Play-test 12: a building's materials are fetched first (chopped,
			# mined or made), then carried to its pad.
			if not u.material_costs.is_empty() and GameState.remaining_cost(u) <= GameState.money:
				var missing := {}
				for key in u.material_costs:
					var need := GameState.material_needed(u, StringName(key))
					if need > 0:
						missing[key] = need
				var step := _step_gather(missing, from, pad)
				if not step.is_empty():
					return step
			return _step("Stand on the marked pad to pay for: %s", u.display_name, pad)
		&"restore":
			var r: RestorationData = GameState.restorations.get(g.target)
			return _step("Bring what the sign asks for to the building site: %s", r.display_name if r != null else "", _site_position(g.target))
		&"order":
			return _step("Carry what the order asks for to the vehicle's crates", "", target_position(g))
		&"upgrade":
			var up: UpgradeData = GameState.upgrade_defs.get(g.target)
			if up == null:
				return {}
			if not GameState.has_upgrade_materials(up):
				return _step_gather(GameState.upgrade_missing(up), from, null)
			if not GameState.can_buy_upgrade(up):
				return _step_earn(from)
			var st := UpgradeStation.for_tab(get_tree(), up.tab)
			# Play-test 19: a building's own stage is paid on the pad by its door.
			if up.building:
				for pad: UpgradePad in get_tree().get_nodes_in_group(UpgradePad.GROUP):
					if pad.upgrade_id == up.id and pad.is_shown():
						return _step("Stand on the pad by the door to pay for: %s", up.display_name, pad.global_position)
			return _step("Tap this building and buy: %s", up.display_name, st.global_position if st != null and st.is_open() else null)
	return {}


## Play-test 23: the nearest marco that can be pushed.
func _nearest_marco(from: Vector3) -> MarcoSpot:
	var best: MarcoSpot = null
	for s: MarcoSpot in get_tree().get_nodes_in_group("marco_spots"):
		if s.is_inside_tree() and not s.is_queued_for_deletion() and (best == null or s.global_position.distance_to(from) < best.global_position.distance_to(from)):
			best = s
	return best


func _step_marco(from: Vector3) -> Dictionary:
	var spot := _nearest_marco(from)
	if spot == null:
		return {}
	if spot.wait_left() > 0.0:
		return _step("The marco can be pushed again in a moment", "", spot.stand_position())
	if spot.land != null and spot.land.watched(spot.global_position):
		return _step("Wait until the neighbour looks away, then push his marco", "", spot.stand_position())
	return _step("Stand by the marco to push it into the neighbour's field", "", spot.stand_position())


## Play-test 19: the cheapest shelf that can still be made bigger.
func _step_shelf(from: Vector3) -> Dictionary:
	var best: Shelf = null
	for s: Shelf in get_tree().get_nodes_in_group("shelves"):
		if s.is_visible_in_tree() and s.size_level() < Shelf.SIZE_MAX and (best == null or s.size_cost() < best.size_cost()):
			best = s
	if best == null:
		return {}
	if GameState.money < best.size_cost():
		return _step_earn(from)
	return _step("Tap this shelf, then Bigger shelf", "", best.global_position, best.item.id)


const GATHER_TEXT := {&"log": "Stand next to a tree to chop logs", &"stone": "Stand next to a rock to mine stone"}

## Where `id` is chopped, broken or cut: beside the nearest ready tree or rock
## of an open gather area (play-test 20: the copse by the farm, or the
## Woodlot), the middle of the nearest area when none is ready. Null when
## nothing on the farm grows it.
func gather_place(id: StringName, from: Vector3) -> Variant:
	var best: Variant = null
	var best_d := INF
	for a: GatherArea in get_tree().get_nodes_in_group("gather_areas"):
		# (play-test 23: not the rocks and trees behind the neighbour's fence)
		if a.item_id() == id and a.is_visible_in_tree() and (a.gate_id == &"" or GameState.is_unlocked(a.gate_id)) \
				and Land.is_owned_at(a.centre().x, a.centre().z):
			var at: Vector3 = a.nearest_ready(from) if a.has_ready() else a.centre()
			var d := at.distance_squared_to(from) + (0.0 if a.has_ready() else 400.0)
			if d < best_d:
				best_d = d
				best = at
	return best


## Play-test 12: where to get the first material in `mats` (item id -> count)
## the farmer does not carry enough of: a tree, a rock or the workshop that
## makes it. {} when everything is carried or stored (the pad is next).
func _step_gather(mats: Dictionary, from: Vector3, _pad: Variant = null, depth: int = 0) -> Dictionary:
	for key in mats:
		var id := StringName(key)
		if GameState.count_materials(id) >= int(mats[key]):
			continue
		var it: ItemData = GameState.items.get(id)
		var name := it.display_name if it != null else String(id)
		var best: Variant = gather_place(id, from)
		if best != null:
			return _step(GATHER_TEXT.get(id, "Collect %s here"), name, best, id)
		var field := _field_with(id)
		if field != &"":
			var lot: UnlockData = GameState.unlocks.get(Land.unlock_id(field))
			return _step("Buy this field first: %s", lot.display_name if lot != null else String(field), target_position(_goal_for(Land.unlock_id(field))), id)
		var maker := _maker_of(id)
		if maker != null:
			var waiting := (maker.outputs[id] as PileContainer).count(id) if maker.outputs.has(id) else 0
			return _step_make(maker, id, from, int(mats[key]) - GameState.count_materials(id) - waiting, true, depth)
		return _step("First: %s", name, null, id)
	return {}


## Play-test 23: the neighbour's field where `id` is gathered (the stones lie
## in Souto Vello, and a farmer who bought the track to the Woodlot first was
## sent to them over his fence). &"" when there is none.
func _field_with(id: StringName) -> StringName:
	if Land.current == null:
		return &""
	for a: GatherArea in get_tree().get_nodes_in_group("gather_areas"):
		var c := a.centre()
		if a.item_id() == id and a.is_visible_in_tree() and (a.gate_id == &"" or GameState.is_unlocked(a.gate_id)) and not Land.is_owned_at(c.x, c.z):
			return Land.current.parcel_at(c.x, c.z)
	return &""


## The workshop on the farm that makes `id` (null when there is none yet).
func _maker_of(id: StringName) -> ProcessingBuilding:
	for b: ProcessingBuilding in get_tree().get_nodes_in_group("buildings"):
		if b.is_visible_in_tree() and b.produced_items().has(id):
			return b
	return null


## Play-test 22: what to do next at the workshop `b` so that `left` more of
## `id` get made ("Make plank here" was all the guide said, whatever the
## Sawmill was waiting for; with its pile full at 16 planks and 20 asked for,
## the goal never moved). In order: take the product when its pile is full
## (or, `take`, when what lies there is enough), bring what the workshop
## lacks (from the farmer's back, a store, or where it is gathered or made),
## else wait while it works.
func _step_make(b: ProcessingBuilding, id: StringName, from: Vector3, left: int, take: bool, depth: int = 0) -> Dictionary:
	var it: ItemData = GameState.items.get(id)
	var name := it.display_name if it != null else String(id)
	var out: PileContainer = b.outputs.get(id)
	var recipe: RecipeData = null
	for i in b.recipes.size():
		if b.recipes[i].output != null and b.recipes[i].output.id == id and b.recipe_active(i):
			recipe = b.recipes[i]
	if recipe == null or out == null:
		return _step("Make %s here", name, b.global_position, id)
	if take and left <= 0 and out.count(id) > 0:
		return _step("Pick up the %s here", name, out.global_position, id)
	if out.total() + recipe.output_count > out.get_capacity():
		return _step("The pile is full: pick up the %s", name, out.global_position, id)
	# What is on the trays (and in the works) will make `coming` more.
	var cycles := 9999
	for key in recipe.inputs:
		var tray: PileContainer = b.trays.get(StringName(key))
		@warning_ignore("integer_division")
		cycles = mini(cycles, (tray.count(StringName(key)) if tray != null else 0) / maxi(int(recipe.inputs[key]), 1))
	var coming := (cycles + (1 if b.is_working() else 0)) * recipe.output_count
	if coming < left:
		for key in recipe.inputs:
			var in_id := StringName(key)
			var tray: PileContainer = b.trays.get(in_id)
			if tray == null or not tray.has_space_for(in_id) or tray.count(in_id) >= (cycles + 1) * int(recipe.inputs[key]):
				continue
			var in_it: ItemData = GameState.items.get(in_id)
			var in_name := in_it.display_name if in_it != null else String(in_id)
			if _carrying(func(c: StringName) -> bool: return c == in_id) != &"":
				return _step("Put the %s on the tray here", in_name, tray.global_position, in_id)
			var src := GameState.find_source(in_id, from, b)
			if src != null:
				return _step("Pick up the %s here", in_name, src.global_position, in_id)
			if depth < 2:
				var need := {}
				need[key] = GameState.count_materials(in_id) + 1
				var step := _step_gather(need, from, null, depth + 1)
				if not step.is_empty() and step["pos"] != null:
					return step
	if b.is_working() or cycles > 0:
		return _step("Wait here while the %s is made", name, out.global_position, id)
	if take and out.count(id) > 0:
		return _step("Pick up the %s here", name, out.global_position, id)
	return _step("Make %s here", name, b.global_position, id)


func _step(key: String, arg: String = "", pos: Variant = null, icon: StringName = &"") -> Dictionary:
	return {"key": key, "arg": arg, "pos": pos, "icon": icon}


## What stands in the way of buying `u`: the first thing it needs.
func _missing_name(u: UnlockData) -> String:
	for pre: StringName in u.prerequisites:
		if GameState.is_unlocked(pre):
			continue
		if GameState.unlocks.has(pre):
			return (GameState.unlocks[pre] as UnlockData).display_name
		var r: RestorationData = GameState.restorations.get(StringName(String(pre).trim_prefix("restore_")))
		if r != null:
			return r.display_name
	# Review of December 2026: an upgrade level ("Stand Level 5") or, for a
	# shelf with no place left in the stand, the stand's next stage. (It named
	# the thing itself: "First: Bread Shelf".)
	var wait := GameState.waiting_for(u)
	return wait if wait != "" else u.display_name


## A stand-in goal for what stands in the way of buying `u`, to point at it
## (null: an upgrade level, which is bought in a menu).
func _missing_goal(u: UnlockData) -> GoalData:
	for pre: StringName in u.prerequisites:
		if GameState.is_unlocked(pre):
			continue
		if GameState.unlocks.has(pre):
			return _goal_for(pre)
		var id := StringName(String(pre).trim_prefix("restore_"))
		if GameState.restorations.has(id):
			var g := GoalData.new()
			g.kind = &"restore"
			g.target = id
			return g
	if u.kind == &"shelf" and GameState.shelves_owned() >= int(GameState.get_stat("shelf_slots")):
		var next := GameState.next_stage(&"stand")
		if next != null:
			return _goal_for(next.id)
	return null


func _carrying(test: Callable) -> StringName:
	var p := GameState.player()
	var st: Variant = p.get("stack") if p != null else null
	if st is ItemContainer:
		for id: StringName in (st as ItemContainer).items:
			if test.call(id):
				return id
	return &""


## The crop of the block a cell (a world point from _cell) lies in.
func _crop_at(pos: Variant) -> StringName:
	if pos is Vector3:
		var hit := Field.cell_under(get_tree(), pos)
		if not hit.is_empty():
			var c := (hit[0] as Field).block_crop()
			if c != &"":
				return c
	return &"carrot"


## Play-test 8: the tutorial's last step, the first customer at the till.
func _step_serve(from: Vector3) -> Dictionary:
	var stand := get_tree().get_first_node_in_group("farm_stand") as FarmStand
	if stand != null and stand.customer_count() > 0:
		return _step("Your first customer! Stand behind the till to serve them", "", stand.checkout.serve_position())
	return _step_earn(from)


func _cell(state: int) -> Variant:
	for f in Field.owned(get_tree()):
		for i in f.cell_count():
			if f.cell_state(i) == state:
				return f.to_global(f.cell_position(i))
	return null


func _grass(from: Vector3) -> Variant:
	for a: GatherArea in get_tree().get_nodes_in_group("gather_areas"):
		if a.item_id() == &"cut_grass" and a.is_visible_in_tree() and a.has_ready():
			return a.nearest_ready(from)
	return null


## The drop pad of the nearest Compost Bin.
func _bin_pad(from: Vector3) -> Variant:
	var best: DisposalBin = null
	for bin: DisposalBin in get_tree().get_nodes_in_group("bins"):
		if bin.is_visible_in_tree() and (best == null or bin.global_position.distance_squared_to(from) < best.global_position.distance_squared_to(from)):
			best = bin
	# (play-test 22: its drop pad, wherever that bin has it: the farmland's
	# is at its side, and the guide pointed at the ground in front of it)
	return best.pad_position() if best != null else null


func _step_cut(from: Vector3) -> Dictionary:
	var grass: Variant = _grass(from)
	if grass == null:
		return _step("The tall grass is growing back. It will not take long", "", null, &"cut_grass")
	return _step("Walk into the tall grass to cut it", "", grass, &"cut_grass")


func _step_scraps(from: Vector3) -> Dictionary:
	if _carrying(func(id: StringName) -> bool: return id == &"cut_grass") != &"":
		return _step("Carry the cut grass to the green bin and stand on its pad", "", _bin_pad(from), &"cut_grass")
	return _step_cut(from)


## The farming cycle: dig, spread scraps, plant.
func _step_farm(from: Vector3, counter: String) -> Dictionary:
	var dug: Variant = _cell(Field.DUG)
	var fed: Variant = _cell(Field.FED)
	var wild: Variant = _cell(Field.WILD)
	if counter == "dug" or (dug == null and fed == null):
		if wild != null:
			return _step("Stand in your farm block to dig its wild ground", "", wild)
	if counter == "planted" and fed != null or (fed != null and dug == null):
		# Play-test 8: every block grows its own crop, the one on its sign.
		var crop := _crop_at(fed)
		var seed_id := _carrying(func(id: StringName) -> bool: return Field.crop_of_seed(id) == crop)
		if seed_id != &"":
			return _step("Stand in the composted block: one bag sows its four cells", "", fed, seed_id)
		if GameState.money < SeedStall.seed_price(crop) and not SeedStall.free_when_broke(crop):
			return _step_earn(from, false)
		for stall: SeedStall in get_tree().get_nodes_in_group("seed_stalls"):
			if stall.crop_id == crop and stall.is_open():
				if crop == &"carrot":
					return _step("Buy carrot seeds: stand on their mat in the Warehouse", "", stall.global_position, &"seed_carrot")
				var c: CropData = GameState.crops.get(crop)
				return _step("Buy %s seeds: stand on their mat in the Warehouse", c.item.display_name if c != null else String(crop), stall.global_position, Field.seed_of(crop))
	if dug != null:
		if _carrying(func(id: StringName) -> bool: return id == &"scraps") != &"":
			return _step("Stand in the farm block to spread the scraps", "", dug, &"scraps")
		var src := GameState.find_source(&"scraps", from)
		if src != null:
			return _step("Pick up the scraps beside the green bin", "", src.global_position, &"scraps")
		return _step_scraps(from)
	if wild != null:
		return _step("Stand in your farm block to dig its wild ground", "", wild)
	return {}


## Not enough money for the next thing: harvest, stock the market, take the
## money; and keep the farm block working meanwhile.
func _step_earn(from: Vector3, farm_too: bool = true) -> Dictionary:
	var tree := get_tree()
	var stand := tree.get_first_node_in_group("farm_stand") as FarmStand
	if GameState.cash_pad_value > 0 and stand != null and stand.cash_pad != null:
		return _step("Collect your money at the till", "", stand.cash_pad.global_position)
	for s: Shelf in tree.get_nodes_in_group("shelves"):
		if s.item != null and s.is_visible_in_tree() and s.has_space_for(s.item.id) \
				and _carrying(func(id: StringName) -> bool: return id == s.item.id) != &"":
			return _step("Put the %s on its table in the market", s.item.display_name, s.global_position, s.item.id)
	var ripe: Variant = _cell(Field.RIPE)
	if ripe != null:
		return _step("Walk over the ripe crops to harvest them", "", ripe)
	if farm_too:
		var more := _step_farm(from, "planted")
		if not more.is_empty():
			return more
	if _cell(Field.GROWING) != null:
		return _step("Your crops are growing. Customers pay at the till once the market is stocked", "", null)
	return {}


## A stand-in unlock goal (to point at the pad of `id`).
func _goal_for(id: StringName) -> GoalData:
	var g := GoalData.new()
	g.kind = &"unlock"
	g.target = id
	return g


func _site_position(id: StringName) -> Variant:
	for s: RestorationSite in get_tree().get_nodes_in_group("restoration_sites"):
		if s.data.id == id:
			return s.global_position
	return null


func _process(delta: float) -> void:
	_slow += delta
	if _slow < 0.4:
		return
	_slow = 0.0
	if GameState.world() == null:
		return
	var paid := 0
	var changed := false
	for g in GameState.goals:
		if GameState.goals_done.has(String(g.id)):
			continue
		if not is_met(g):
			_seen[g.id] = true
			continue
		GameState.goals_done[String(g.id)] = true
		changed = true
		# Goals that were already met when the farm was loaded are closed silently.
		if _seen.has(g.id) and g.reward_money > 0:
			GameState.add_money(g.reward_money)
			paid += g.reward_money
			EventBus.goal_done.emit(g.reward_money)
	if paid > 0:
		EventBus.banner.emit("Goal done! +%s" % GameState.format_money(paid))
		AudioManager.play("kaching", 1.1, -5.0)
	if changed:
		var later := later_ids().filter(func(id: Variant) -> bool: return not GameState.goals_done.has(String(id)))
		if later.is_empty():
			GameState.flags.erase(LATER)
		else:
			GameState.flags[LATER] = later
	EventBus.goal_changed.emit()
	if changed:
		SaveManager.save_game()
