extends Node
## Farm Journal: walks the data-driven goal list (data/goals), pays the small
## reward when the current goal is met and tells the HUD what to show.

var _slow: float = 0.0
var _armed: StringName = &""      # goal that has been shown while still unmet


## Called when the game state is replaced (new game, load).
func reset() -> void:
	_armed = &""
	_slow = 0.0


func current() -> GoalData:
	for g in GameState.goals:
		if not GameState.goals_done.has(String(g.id)):
			return g
	return null


## [done, needed] for a goal.
func progress(g: GoalData) -> Array:
	match g.kind:
		&"unlock":
			return [1 if GameState.is_unlocked(g.target) else 0, 1]
		&"restore":
			var r: RestorationData = GameState.restorations.get(g.target)
			var total := r.stages.size() + 1 if r != null else 1
			if GameState.restoration_done(g.target):
				return [total, total]
			return [int(GameState.restoration_state(g.target)["stage"]) if GameState.restoration.has(String(g.target)) else 0, total]
		&"produce":
			return [mini(int(GameState.produced_total.get(String(g.target), 0)), g.count), g.count]
		&"order":
			return [mini(int(GameState.counters.get("orders_" + String(g.target), 0)), g.count), g.count]
		&"tiles":
			return [mini(_tiles(g.target), g.count), g.count]
		&"upgrade":
			return [mini(GameState.get_upgrade_level(g.target), g.count), g.count]
	return [0, 1]


func is_met(g: GoalData) -> bool:
	var p := progress(g)
	return int(p[0]) >= int(p[1])


func text(g: GoalData) -> String:
	var p := progress(g)
	match g.kind:
		&"restore":
			return "%s: stage %d/%d" % [g.text, mini(int(p[0]) + 1, int(p[1])), int(p[1])]
		&"produce", &"order", &"tiles", &"upgrade":
			return "%s: %d/%d" % [g.text, int(p[0]), int(p[1])] if int(p[1]) > 1 else g.text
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
		&"tiles":
			var f := _field(g.target)
			return f != null and f.is_visible_in_tree() and f.can_afford_tile() and f.next_tile_materials().is_empty()
		&"upgrade":
			var up: UpgradeData = GameState.upgrade_defs.get(g.target)
			return up != null and GameState.can_buy_upgrade(up)
	return false


func _field(field_name: StringName) -> Field:
	for f: Field in get_tree().get_nodes_in_group("fields"):
		if f.name == field_name:
			return f
	return null


## Tiles owned in a field (works without the scene, from the saved state).
func _tiles(field_name: StringName) -> int:
	var f := _field(field_name)
	if f != null:
		return f.tiles_owned()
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
			# Play-test 3: workers are hired at the Workers Hut (its pad until it stands).
			if u != null and u.kind == &"worker":
				var hut := UpgradeStation.hut(tree)
				if hut != null and hut.is_open():
					return hut.global_position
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
		&"tiles":
			var f := _field(g.target)
			if f != null and not f.peg_tiles().is_empty():
				return f.peg_position(f.peg_tiles()[0])
			return f.global_position if f != null else null
		&"produce":
			for n in tree.get_nodes_in_group("producers"):
				if (n as Node3D).is_visible_in_tree() and (n.call("produced_items") as Array).has(g.target):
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
	var changed := false
	var guard := 0
	while guard < 64:
		guard += 1
		var g := current()
		if g == null:
			break
		if not is_met(g):
			_armed = g.id
			break
		GameState.goals_done[String(g.id)] = true
		changed = true
		# Goals that were already met when they came up are skipped silently.
		if _armed == g.id and g.reward_money > 0:
			GameState.add_money(g.reward_money)
			EventBus.banner.emit("Goal done! +%s" % GameState.format_money(g.reward_money))
			AudioManager.play("kaching", 1.1, -5.0)
	EventBus.goal_changed.emit()
	if changed:
		SaveManager.save_game()
