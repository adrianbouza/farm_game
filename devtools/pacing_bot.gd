extends Node
## Pacing bot (v4, Section 4.4). Plays a new farm with a simple greedy rule
## and logs when every purchase happens:
##
##   godot --headless --path . res://devtools/pacing_bot.tscn -- --test [--minutes=32] [--speed=20] [--out=res://docs/pacing]
##
## Rule: if anything can be paid for right now, buy the cheapest such thing;
## otherwise work (stock shelves, feed buildings, serve, harvest). It only
## steers the farmer and presses "buy" in the upgrade shop: every rule of the
## game applies. Exit code 1 when a pacing target is missed by more than 25%
## or the gap rule is broken. The log is written to docs/pacing/pacing_log.csv.

const TARGETS := [
	# label, seconds, what counts
	["First carrot tile", 20.0, "tile:CarrotField1"],
	["Zone 2 (wheat)", 120.0, "unlock:gate_golden_acres"],
	["First helper", 210.0, "helper"],
	["Stone Mill", 270.0, "unlock:stone_mill"],
	["Zone 3 (tomato)", 420.0, "unlock:gate_red_rows"],
	["Woodlot", 600.0, "unlock:gate_woodlot"],
	["First restoration", 600.0, "restore"],
	["Zone 4 (pumpkin)", 960.0, "unlock:gate_pumpkin_hollow"],
	["Zone 5 (strawberry)", 1800.0, "unlock:gate_berry_hill"],
]
const TOLERANCE := 0.25
## Longest wait between two purchases: [until second, max gap].
const GAP_RULE := [[300.0, 30.0], [1800.0, 60.0], [INF, 240.0]]

var main: Node3D
var player: Player
var stand: FarmStand
var time_s: float = 0.0
var rows: Array = []
var hit: Dictionary = {}          # target key -> seconds
var last_buy: float = 0.0
var worst_gaps: Array = []        # [gap, at, what]
var few_options: int = 0

var earned: int = 0               # every dollar that came in
var per_minute: Array = []        # dollars earned in each minute
var _last_money: int = 0
var _minute_mark: int = 0
var _minutes: float = 32.0
var _speed: float = 20.0
var _out: String = "res://docs/pacing"
var _plan_t: float = 0.0
var _target: Variant = null       # Vector3 to walk to
var _doing: String = ""
var _quiet: bool = false
var _trace: bool = false
var _trace_deep: bool = false


func _ready() -> void:
	set_physics_process(false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			_minutes = float(a.trim_prefix("--minutes="))
		if a.begins_with("--speed="):
			_speed = float(a.trim_prefix("--speed="))
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a == "--quiet":
			_quiet = true
		if a == "--trace":
			_trace = true
		if a == "--deep":
			_trace = true
			_trace_deep = true
	seed(20260)
	Config.unlock_camera_pan = false
	GameState.load_world(WorldRegistry.DEFAULT_WORLD)
	SaveManager.current_slot = 1
	SaveManager.delete_slot(1)
	GameState.reset_state()
	main = (load("res://worlds/green_valley/map.tscn") as PackedScene).instantiate()
	add_child(main)
	player = main.get_node("Player")
	for i in 8:
		await get_tree().physics_frame
	stand = get_tree().get_first_node_in_group("farm_stand")
	EventBus.unlocked.connect(_on_unlocked)
	_last_money = GameState.money
	EventBus.money_changed.connect(func(m: int) -> void:
		if m > _last_money:
			earned += m - _last_money
		_last_money = m)
	EventBus.tile_bought.connect(func(f: Node, owned: int) -> void: _bought("tile", String(f.name), owned))
	EventBus.upgrade_bought.connect(func(id: StringName, level: int) -> void: _bought("upgrade", String(id), level))
	EventBus.nav_rebaked.connect(func() -> void: _reach.clear())
	EventBus.restoration_finished.connect(func(id: StringName) -> void: _bought("restore", String(id), 0))
	# Godot scales the physics step with time_scale; more ticks per second keep
	# every step at 1/60 s of game time, so the bot plays exactly like x1.
	Engine.physics_ticks_per_second = int(60 * _speed)
	Engine.max_physics_steps_per_frame = int(_speed) * 4
	Engine.time_scale = _speed
	set_physics_process(true)


func _on_unlocked(id: StringName) -> void:
	var u: UnlockData = GameState.unlocks.get(id)
	if u == null or u.kind == &"preplaced" or String(id).begins_with("restore_"):
		return
	_bought("helper" if u.kind == &"worker" else "unlock", String(id), u.money_cost)


func _bought(kind: String, id: String, value: int) -> void:
	_reach.clear()
	_commit_until = 0.0
	var gap := time_s - last_buy
	var options := _candidates(false).size()
	rows.append([time_s, kind, id, value, gap, options, GameState.money])
	worst_gaps.append([gap, time_s, "%s:%s" % [kind, id]])
	last_buy = time_s
	if options < 2 and not _everything_bought():
		few_options += 1
	for key: String in ["%s:%s" % [kind, id], kind, "unlock:" + id]:
		if not hit.has(key):
			hit[key] = time_s
	if not _quiet:
		print("%s  %-8s %-28s gap %5.1f s  options %d  $%d" % [_clock(time_s), kind, id, gap, options, GameState.money])


func _clock(s: float) -> String:
	return "%2d:%02d" % [int(s) / 60, int(s) % 60]


func _everything_bought() -> bool:
	return GameState.all_unlocked()


# ---------------------------------------------------------------- what can be bought
## Everything on offer: {kind, node, left ($ still to pay), mats {item: n}, pos}.
## `affordable_only` keeps what the wallet covers now.
func _candidates(affordable_only: bool) -> Array:
	var out: Array = []
	var shown := GameState.visible_pad_ids()
	for pad: UnlockPad in get_tree().get_nodes_in_group("unlock_pads"):
		if pad.data == null or not shown.has(pad.unlock_id) or GameState.is_unlocked(pad.unlock_id):
			continue
		if GameState.remaining_hearts(pad.data) > GameState.hearts:
			continue
		var mats := {}
		for key in pad.data.material_costs:
			var need := GameState.material_needed(pad.data, StringName(key))
			if need > 0:
				mats[StringName(key)] = need
		out.append({"kind": "pad", "node": pad, "left": GameState.remaining_cost(pad.data), "mats": mats, "pos": pad.global_position, "id": String(pad.unlock_id)})
	for f: Field in get_tree().get_nodes_in_group("fields"):
		if not f.is_visible_in_tree() or f.is_full():
			continue
		var mats := {}
		for key in f.next_tile_materials():
			var need := f.tile_material_left(StringName(key))
			if need > 0:
				mats[StringName(key)] = need
		out.append({"kind": "tile", "node": f, "left": f.tile_money_left(), "mats": mats, "pos": f.peg_position(f.peg_tiles()[0]), "id": String(f.name)})
	for s: RestorationSite in get_tree().get_nodes_in_group("restoration_sites"):
		if not s.is_active() or s.hearts_left() > GameState.hearts:
			continue
		var mats := {}
		var needed := s.needed_items()
		for key in needed:
			mats[StringName(key)] = int(needed[key])
		out.append({"kind": "site", "node": s, "left": s.money_left(), "mats": mats, "pos": s.to_global(s.pad_offset), "id": String(s.data.id)})
	for u in GameState.upgrade_order:
		var level := GameState.get_upgrade_level(u.id)
		if level < u.max_level and _upgrade_open(u):
			out.append({"kind": "upgrade", "node": u, "left": GameState.upgrade_cost(u, level), "mats": {}, "pos": null, "id": String(u.id)})
	if not affordable_only:
		return out
	return out.filter(func(c: Dictionary) -> bool:
		if int(c["left"]) > GameState.money:
			return false
		if c["kind"] == "upgrade":
			return GameState.can_buy_upgrade(c["node"])
		for item in c["mats"]:
			if not _can_get(item):
				return false
		return true)


## An upgrade counts as on offer when only money stands between it and the player.
func _upgrade_open(u: UpgradeData) -> bool:
	var level := GameState.get_upgrade_level(u.id)
	var had := GameState.money
	GameState.money = maxi(had, GameState.upgrade_cost(u, level))
	var ok := GameState.can_buy_upgrade(u)
	GameState.money = had
	return ok


# ---------------------------------------------------------------- where things come from
func _shelf(id: StringName) -> Shelf:
	for s: Shelf in get_tree().get_nodes_in_group("shelves"):
		if s.item.id == id and s.is_visible_in_tree():
			return s
	return null


func _buildings() -> Array:
	return get_tree().get_nodes_in_group("buildings").filter(func(b: Node3D) -> bool: return b.is_visible_in_tree())


func _field(id: StringName) -> Field:
	for f: Field in get_tree().get_nodes_in_group("fields"):
		if f.item_id() == id and f.is_visible_in_tree():
			return f
	return null


func _gather(id: StringName) -> GatherArea:
	for g: GatherArea in get_tree().get_nodes_in_group("gather_areas"):
		if g.item_id() == id and g.is_visible_in_tree() and _reachable(g.to_global(Vector3(g.points[0].x, 0, g.points[0].y))):
			return g
	return null


## Can the farmer walk there (is it behind a closed gate)? Asked of the
## navigation mesh, remembered until the next purchase.
var _reach: Dictionary = {}
var _commit_id: String = ""
var _commit_until: float = 0.0

func _reachable(to: Vector3) -> bool:
	# Inside the rectangle of a zone whose gate is still closed?
	for gate: ZoneGate in get_tree().get_nodes_in_group("zone_gates"):
		if not gate.is_open and gate.zone_rect.has_point(Vector2(to.x, to.z)):
			return false
	return true


func _maker(id: StringName) -> ProcessingBuilding:
	for b: ProcessingBuilding in _buildings():
		for i in b.recipes.size():
			if b.recipes[i].output.id == id and b.recipe_active(i):
				return b
	return null


func _recipe(b: ProcessingBuilding, id: StringName) -> RecipeData:
	for r in b.recipes:
		if r.output.id == id:
			return r
	return null


func _can_get(id: StringName, depth: int = 0) -> bool:
	if _field(id) != null or _gather(id) != null:
		return true
	var b := _maker(id)
	if b == null or depth > 3:
		return false
	for key in _recipe(b, id).inputs:
		if not _can_get(StringName(key), depth + 1):
			return false
	return true


func _zone_pos(c: ItemContainer) -> Vector3:
	for ch in c.get_children():
		if ch is TransferZone:
			return (ch as TransferZone).global_position
	return c.to_global(c.access_offset)


## Steers towards getting one more load of `id` on the stack. False if impossible.
func _obtain(id: StringName, depth: int = 0) -> bool:
	var f := _field(id)
	if f != null:
		if f.has_basket() and f.crate.total() > 0:
			return _walk(_zone_pos(f.crate), "basket " + id)
		if f.has_ripe():
			return _walk(f.nearest_ripe(player.global_position), "harvest " + id)
		return _walk(f.nearest_ripe(player.global_position), "wait for " + id)
	var g := _gather(id)
	if g != null:
		if g.has_basket() and g.crate.total() > 0:
			return _walk(_zone_pos(g.crate), "basket " + id)
		return _walk(g.nearest_ready(player.global_position), "gather " + id)
	var b := _maker(id)
	if b == null or depth > 3:
		return false
	var out: ItemContainer = b.outputs.get(id)
	if out != null and out.total() > 0:
		return _walk(_zone_pos(out), "take " + id)
	# Feed the building: whatever input its tray is short of.
	var r := _recipe(b, id)
	for key in r.inputs:
		var input := StringName(key)
		var tray: ItemContainer = b.trays.get(input)
		if tray == null:
			continue
		if tray.total() < int(r.inputs[key]) * 2:
			if player.stack.count(input) > 0:
				return _walk(_zone_pos(tray), "feed %s" % b.name)
			if player.stack.is_full():
				return false
			return _obtain(input, depth + 1)
	return _walk(_zone_pos(out) if out != null else b.global_position, "wait at %s" % b.name)


func _walk(to: Vector3, what: String) -> bool:
	_target = to
	_doing = what
	return true


# ---------------------------------------------------------------- the greedy rule
func _plan() -> void:
	_target = null
	_doing = "idle"
	var can := _candidates(true)
	# Cheapest first. Materials count at what they would sell for, so a
	# "12 logs" stage is a cheap purchase and a "40 planks" one is not.
	can.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _worth(a) < _worth(b))
	# Money left lying on the cash pad buys nothing: when the pile is worth
	# more than the wallet, pick it up first.
	if GameState.cash_pad_value >= 5 and GameState.cash_pad_value >= GameState.money:
		for pad: CashPad in get_tree().get_nodes_in_group("cash_pads"):
			if pad.is_visible_in_tree() and pad.value() >= 5:
				_walk(pad.global_position, "collect")
				return
	# Once on the way to a purchase, finish it (for up to 25 s) before
	# looking at the list again; otherwise two far-apart choices can swap
	# places for ever.
	if time_s < _commit_until:
		for c: Dictionary in can:
			if c["kind"] == "upgrade":
				# Shop upgrades need no walking: they never wait.
				GameState.buy_upgrade((c["node"] as UpgradeData).id)
				return
			if c["id"] == _commit_id and _go_buy(c):
				return
	for c: Dictionary in can:
		if c["kind"] == "upgrade":
			GameState.buy_upgrade((c["node"] as UpgradeData).id)
			return
		if _go_buy(c):
			if c["id"] != _commit_id or time_s >= _commit_until + 5.0:
				_commit_id = c["id"]
				_commit_until = time_s + 25.0
			return
	_work()


func _worth(c: Dictionary) -> int:
	var v := int(c["left"])
	var mats: Dictionary = c["mats"]
	for item: StringName in mats:
		v += maxi(0, int(mats[item]) - player.stack.count(item)) * maxi(1, GameState.price_of(item))
	return v


## Does this purchase still need materials the farmer does not carry?
func _fetching(c: Dictionary) -> bool:
	var mats: Dictionary = c["mats"]
	for item: StringName in mats:
		if player.stack.count(item) < int(mats[item]):
			return true
	return false


## Walks to a pad / peg / site, fetching its materials first.
func _go_buy(c: Dictionary) -> bool:
	var mats: Dictionary = c["mats"]
	for item: StringName in mats:
		var have := player.stack.count(item)
		if have >= int(mats[item]) or (have > 0 and player.stack.is_full()):
			continue
		if have >= 4 and not _source_ready(item):
			continue     # bring what we hold while more grows
		# Room for it? Otherwise put the other things away first.
		var other := 0
		for held: StringName in _held():
			if not mats.has(held):
				other += player.stack.count(held)
		var room := player.stack.get_capacity() - player.stack.total()
		if player.stack.is_full() or not player.stack.has_space_for(item) or (other > 0 and room < int(mats[item]) - have):
			if _put_away_except(mats):
				return true
		# Made in a building and none is out yet: do something else meanwhile
		# (the next purchase, or the farm work that feeds that building).
		if _field(item) == null and _gather(item) == null and not _source_ready(item):
			return false
		return _obtain(item)
	return _walk(c["pos"], "buy %s" % c["id"])


func _source_ready(id: StringName) -> bool:
	var f := _field(id)
	if f != null:
		return f.has_ripe() or (f.has_basket() and f.crate.total() > 0)
	var g := _gather(id)
	if g != null:
		return g.has_ready()
	var b := _maker(id)
	return b != null and (b.outputs.get(id) as ItemContainer).total() > 0


func _put_away_except(keep: Dictionary) -> bool:
	for id: StringName in _held():
		if keep.has(id):
			continue
		var dest := _destination(id)
		if dest != null:
			return _walk(_zone_pos(dest), "stock " + id)
		for bin: Node3D in get_tree().get_nodes_in_group("bins"):
			if bin.is_visible_in_tree():
				return _walk(bin.global_position + Vector3(0, 0, 1.2), "bin")
	return false


## Somewhere useful for what is on the stack (except `keep`).
func _put_away(keep: StringName = &"") -> bool:
	for id: StringName in _held():
		if id == keep:
			continue
		var dest := _destination(id)
		if dest != null:
			return _walk(_zone_pos(dest), "stock " + id)
	# Nothing takes it: the compost bin does.
	for bin: Node3D in get_tree().get_nodes_in_group("bins"):
		if bin.is_visible_in_tree():
			return _walk(bin.global_position + Vector3(0, 0, 1.2), "bin")
	return false


func _held() -> Array:
	var seen := {}
	for id in player.stack.items:
		seen[id] = true
	return seen.keys()


## The container that should get item `id`: the emptier of its shelf and the
## trays that use it.
func _destination(id: StringName) -> ItemContainer:
	var best: ItemContainer = null
	var best_fill := 1.0
	var shelf := _shelf(id)
	if shelf != null and shelf.has_space_for(id):
		best = shelf
		best_fill = float(shelf.total()) / maxf(shelf.get_capacity(), 1.0)
	for b: ProcessingBuilding in _buildings():
		var tray: ItemContainer = b.trays.get(id)
		if tray != null and tray.is_visible_in_tree() and tray.has_space_for(id) and _tray_useful(b, id):
			var fill := float(tray.total()) / maxf(tray.get_capacity(), 1.0)
			if best == null or fill < best_fill:
				best = tray
				best_fill = fill
	return best


func _tray_useful(b: ProcessingBuilding, id: StringName) -> bool:
	for i in b.recipes.size():
		if b.recipe_active(i) and b.recipes[i].inputs.has(String(id)):
			return true
	return false


func _work() -> void:
	# 1. Hands full of something: put it where it sells or is used.
	if player.stack.total() > 0 and (player.stack.is_full() or not _more_worth_picking()):
		if _put_away():
			return
	# 2. Customers waiting and nobody at the till.
	if not stand.checkout.queue.is_empty() and not stand.checkout.cashier_present:
		_walk(stand.checkout.serve_position(), "serve")
		return
	# 3. Finished goods waiting at a building.
	if not player.stack.is_full():
		for b: ProcessingBuilding in _buildings():
			for id: StringName in b.outputs:
				var out: ItemContainer = b.outputs[id]
				if out.is_visible_in_tree() and out.total() >= 2 and _destination(id) != null and player.stack.has_space_for(id):
					_walk(_zone_pos(out), "take " + id)
					return
	# 4. Harvest whatever is most needed.
	if not player.stack.is_full():
		var best: Field = null
		var best_score := -INF
		for f: Field in get_tree().get_nodes_in_group("fields"):
			if not f.is_visible_in_tree() or not player.stack.has_space_for(f.item_id()):
				continue
			var dest := _destination(f.item_id())
			if dest == null:
				continue
			var supply := f.ripe_count() + (f.crate.total() if f.has_basket() else 0)
			if supply <= 0:
				continue
			var fill := float(dest.total()) / maxf(dest.get_capacity(), 1.0)
			var score := (1.0 - fill) * 10.0 + minf(supply, 10.0) * 0.3 - player.global_position.distance_to(f.global_position) * 0.05
			if score > best_score:
				best_score = score
				best = f
		if best != null:
			_obtain(best.item_id())
			return
	if player.stack.total() > 0 and _put_away():
		return
	# 5. Nothing to do: wait at the till (the cash pad is right there).
	_walk(stand.checkout.serve_position(), "wait")


## While harvesting keeps paying, keep at it until the stack is full.
func _more_worth_picking() -> bool:
	if _doing.begins_with("harvest") or _doing.begins_with("basket") or _doing.begins_with("gather"):
		var id := StringName(_doing.get_slice(" ", 1))
		return _source_ready(id) and player.stack.has_space_for(id) and _destination(id) != null
	return false


func _physics_process(delta: float) -> void:
	if player == null:
		return
	time_s += delta
	_plan_t -= delta
	if _plan_t <= 0.0:
		_plan_t = 0.2
		_plan()
		if _trace_deep and time_s > 12.0 and time_s < 14.0:
			print("      plan %.2f: %s -> %s  player (%.2f, %.2f) vel %.1f" % [time_s, _doing, _target, player.global_position.x, player.global_position.z, player.velocity.length()])
	if _trace and int(time_s / 5.0) != int((time_s - delta) / 5.0):
		print("%s  [%s] at (%.1f, %.1f) stack %d  $%d  pad $%d  customers %d" % [_clock(time_s), _doing, player.global_position.x, player.global_position.z,
			player.stack.total(), GameState.money, GameState.cash_pad_value, stand.customer_count()])
		if _trace:
			var names: Array = []
			for c: Dictionary in _candidates(true):
				names.append("%s $%d %s" % [c["id"], int(c["left"]), c["mats"]])
			print("        target %s  can buy: %s" % [_target, ", ".join(names)])
		if _trace_deep:
			for c: Customer in stand.get_node("Customers").get_children():
				print("        customer %s at (%.1f, %.1f) wants %s basket %d at_slot %s" % [Customer.State.keys()[c.state], c.global_position.x, c.global_position.z, c.wants, c.basket_size(), c.at_slot])
			print("        queue %d attended %s shelf %d" % [stand.checkout.queue.size(), stand.checkout.is_attended(), _shelf(&"carrot").total()])
	if _target != null:
		_steer(_target)
	else:
		player.auto_move = null
	if time_s >= (per_minute.size() + 1) * 60.0:
		per_minute.append(earned - _minute_mark)
		_minute_mark = earned
	if time_s >= _minutes * 60.0:
		set_physics_process(false)
		_finish()


func _steer(target: Vector3) -> void:
	var map := player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, player.global_position, target, true)
	var next := target
	for p in path:
		if Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() > 0.35:
			next = p
			break
	next.y = 0.0
	if path.size() > 0 and Vector2(path[path.size() - 1].x - target.x, path[path.size() - 1].z - target.z).length() < 0.5 and next == path[path.size() - 1]:
		next = Vector3(target.x, 0, target.z)
	player.auto_move = next


# ---------------------------------------------------------------- report
func _gap_limit(at: float) -> float:
	for rule: Array in GAP_RULE:
		if at <= float(rule[0]):
			return float(rule[1])
	return 240.0


func _finish() -> void:
	Engine.time_scale = 1.0
	var failed := 0
	var lines: Array = ["Harvest Haul pacing bot: %d min at x%d, greedy" % [int(_minutes), int(_speed)], ""]
	lines.append("%-22s %8s %8s %7s" % ["Milestone", "target", "bot", "diff"])
	for t: Array in TARGETS:
		var want := float(t[1])
		if want > _minutes * 60.0 * (1.0 + TOLERANCE):
			continue
		var got: float = hit.get(t[2], -1.0)
		var ok := got >= 0.0 and absf(got - want) <= want * TOLERANCE
		if not ok:
			failed += 1
		lines.append("%-22s %8s %8s %6s%%  %s" % [t[0], _clock(want), _clock(got) if got >= 0.0 else "never",
			("%+d" % int(round((got - want) / want * 100.0))) if got >= 0.0 else "  ?", "ok" if ok else "MISSED"])
	lines.append("")
	var gap_fail := 0
	for g: Array in worst_gaps:
		if float(g[0]) > _gap_limit(float(g[1])) + 0.5:
			gap_fail += 1
			lines.append("gap too long: %.0f s before %s at %s (limit %.0f s)" % [g[0], g[2], _clock(g[1]), _gap_limit(g[1])])
	var tail := time_s - last_buy
	if tail > _gap_limit(time_s) + 0.5 and not _everything_bought():
		gap_fail += 1
		lines.append("gap too long: nothing bought in the last %.0f s" % tail)
	lines.append("purchases: %d, gaps over the limit: %d, moments with fewer than 2 things to buy: %d" % [rows.size(), gap_fail, few_options])
	failed += gap_fail + few_options
	lines.append("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	lines.append("")
	lines.append("money per minute (and per second), for tools/pacing_plan.py:")
	var curve: Array = []
	for i in per_minute.size():
		lines.append("  minute %2d: $%d  ($%.2f/s)" % [i + 1, per_minute[i], per_minute[i] / 60.0])
		curve.append("(%d, %.2f)" % [i * 60 + 30, per_minute[i] / 60.0])
	lines.append("INCOME = [" + ", ".join(curve) + "]")
	for l: String in lines:
		print(l)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	var csv := FileAccess.open(_out.path_join("pacing_log.csv"), FileAccess.WRITE)
	if csv != null:
		csv.store_line("time_s,clock,kind,id,value,gap_s,things_to_buy,money")
		for r: Array in rows:
			csv.store_line("%.1f,%s,%s,%s,%d,%.1f,%d,%d" % [r[0], _clock(r[0]).strip_edges(), r[1], r[2], r[3], r[4], r[5], r[6]])
		csv.close()
	var txt := FileAccess.open(_out.path_join("pacing_summary.txt"), FileAccess.WRITE)
	if txt != null:
		txt.store_string("\n".join(lines) + "\n")
		txt.close()
	get_tree().quit(1 if failed > 0 else 0)
