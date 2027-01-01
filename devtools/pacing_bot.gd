extends Node
## Pacing bot (v4, Section 4.4). Plays a new farm with a simple greedy rule
## and logs when every purchase happens:
##
##   godot --headless --path . res://devtools/pacing_bot.tscn -- --test [--minutes=32] [--speed=20] [--out=res://docs/pacing]
##
## Rule: if anything can be paid for right now, buy the cheapest such thing;
## otherwise work (stock shelves, feed buildings, serve, harvest). It only
## steers the farmer and presses "buy" in the upgrade panels: every rule of the
## game applies. Play-test 5: upgrades are bought from the Upgrades menu of the
## building that sells them and workers are hired at the Workers Hut, so the
## bot walks there first (training a helper is still a tap on it). Exit code 1 when a pacing target is missed by more than 25%
## or the gap rule is broken. The log is written to docs/pacing/pacing_log.csv.

const TARGETS := [
	# label, seconds, what counts (v5, Section 3.1)
	["Farm Block 2", 75.0, "unlock:block_2"],
	["Corn seeds", 150.0, "unlock:seeds_corn"],
	["First helper", 300.0, "helper"],
	["Stone Mill", 390.0, "unlock:stone_mill"],
	["Tomato seeds", 640.0, "unlock:seeds_tomato"],
	["Woodlot", 900.0, "unlock:gate_woodlot"],
	["First restoration", 900.0, "restore"],
	["Potato seeds", 1530.0, "unlock:seeds_potato"],
	["Kale seeds", 3040.0, "unlock:seeds_kale"],
]
## v5 (3.3): two profiles. Focused is always busy and buys the cheapest thing
## at once; it must hit the targets within 20%. Casual pauses 20% of the time
## and buys what the Farm Journal points at (anything else only when the
## wallet holds twice its price); it may be up to 40% slower.
## early / late: how far ahead of or behind a target is still a pass.
const PROFILES := {
	"focused": {"early": 0.2, "late": 0.2, "gaps": [[300.0, 45.0], [1800.0, 90.0], [INF, 300.0]]},
	"casual": {"early": 0.2, "late": 0.4, "gaps": [[1800.0, 180.0], [INF, 300.0]]},
}
## Shortest gap the spec asks for (3.2); shorter ones are counted, not failed
## (two cheap upgrade levels bought one after the other are fine).
## Customers are random, so a gap may run this much over its limit.
const GAP_MARGIN := 1.3
const SHORT_GAP := [[300.0, 20.0], [1800.0, 35.0]]
## Shelf fill (2.5): no shelf full more than 30% of the time or empty more than 50%.
const SHELF_FULL_MAX := 0.30
const SHELF_EMPTY_MAX := 0.50
const CASUAL_CYCLE_S := 30.0
const CASUAL_PAUSE_S := 6.0

var _profile: String = "focused"
var _unhappy: int = 0
var _shelf_log: Dictionary = {}      # shelf name -> [seconds seen, seconds full, seconds empty]
var _shelf_t: float = 0.0
var _shelf_buckets: Dictionary = {}   # "Shelf@5-minute index" -> [seconds seen, seconds empty]
var _levels: Array = []              # Busy level at the end of every minute
var _level_time: Array = [0.0, 0.0, 0.0, 0.0, 0.0]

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
var _trace_changes: bool = false
var _on_mat_since: float = 0.0
var _off_mat_until: float = 0.0
var _last_doing: String = ""
var _did: Dictionary = {}          # what the farmer is doing -> seconds, this minute
var _did_log: Array = []           # one line per minute, for the summary
var _why: String = ""


func _ready() -> void:
	set_physics_process(false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			_minutes = float(a.trim_prefix("--minutes="))
		if a.begins_with("--speed="):
			_speed = float(a.trim_prefix("--speed="))
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--profile="):
			_profile = a.trim_prefix("--profile=")
			if not PROFILES.has(_profile):
				_profile = "focused"
		if a == "--quiet":
			_quiet = true
		if a == "--trace":
			_trace = true
		if a == "--changes":
			_trace_changes = true
		if a == "--deep":
			_trace = true
			_trace_deep = true
	if _out == "res://docs/pacing":
		_out = "res://docs/pacing/" + _profile
	seed(20260)
	# Both profiles run with adaptive difficulty on (3.3).
	Adaptive.neutral = false
	Adaptive.enabled = true
	Config.adaptive_log = not _quiet
	Config.unlock_camera_pan = false
	GameState.load_world()
	SaveManager.current_slot = 1
	SaveManager.delete_slot(1)
	# Play-test 23: "--whole-map" plays a farm that owns every parcel from the
	# start (the game as it was), to compare a run with one that buys its land.
	GameState.land_all = OS.get_cmdline_user_args().has("--whole-map")
	GameState.reset_state()
	Adaptive.reset()
	main = (load("res://worlds/green_valley/map.tscn") as PackedScene).instantiate()
	add_child(main)
	player = main.get_node("Player")
	for i in 8:
		await get_tree().physics_frame
	stand = get_tree().get_first_node_in_group("farm_stand")
	EventBus.unlocked.connect(_on_unlocked)
	EventBus.customer_left.connect(func(happy: bool) -> void:
		if not happy:
			_unhappy += 1)
	_last_money = GameState.money
	EventBus.money_changed.connect(func(m: int) -> void:
		if m > _last_money:
			earned += m - _last_money
		_last_money = m)
	EventBus.tile_bought.connect(func(f: Node, owned: int) -> void: _bought("tile", String(f.name), owned))
	EventBus.upgrade_bought.connect(func(id: StringName, level: int) -> void: _bought("upgrade", String(id), level))
	EventBus.helper_upgraded.connect(func(hname: String, level: int) -> void: _bought("train", hname, level))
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
	if id == _fetch_id:
		_fetch_id = ""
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
		# A bigger Workers Hut only when a worker is waiting for room.
		if u.id == &"bigger_hut" and (GameState.hut_has_room() or GameState.open_jobs().is_empty()):
			continue
		# (play-test 25: a building's own stage is paid on its pad only, never from a panel)
		if level < u.max_level and not u.building and _upgrade_open(u):
			out.append({"kind": "upgrade", "node": u, "left": GameState.upgrade_remaining_cost(u), "mats": {}, "pos": null, "id": String(u.id)})
		elif level < u.max_level and GameState.upgrade_open(u) and (u.building or _journal_upgrade() == u.id):
			# Play-test 20: a building's own stage (and the level the Farm
			# Journal asks for) is worth a trip for its logs and stone: they
			# are carried to its pad, which keeps what it is given.
			var mats := {}
			var missing := GameState.upgrade_missing(u)
			for key in missing:
				var id := StringName(key)
				var stored := GameState.count_materials(id) - player.stack.count(id)
				var need := mini(int(missing[key]) - stored, player.stack.get_capacity())
				if need > 0:
					mats[id] = need
			var at: Variant = null
			for pad: UpgradePad in get_tree().get_nodes_in_group(UpgradePad.GROUP):
				if pad.upgrade_id == u.id and pad.is_shown():
					at = pad.global_position
			out.append({"kind": "stage", "node": u, "left": GameState.upgrade_remaining_cost(u), "mats": mats, "pos": at, "id": String(u.id)})
	# (play-test 21: workers are hired on their pads, listed with the others)
	# Play-test 2: training a helper is a tap on it (no walking), like the shop.
	for h: Helper in get_tree().get_nodes_in_group("helpers"):
		if h.is_visible_in_tree() and h.level() < Config.HELPER_LEVEL_MAX:
			out.append({"kind": "upgrade", "node": h, "left": GameState.helper_level_cost(String(h.name)), "mats": {}, "pos": null, "id": "train_" + String(h.name)})
	# Play-test 25: a shelf's next size is a tap on its card, like training
	# (Wide Shelves, which the bot bought for every shelf at once, is gone).
	# One size at a time: the shelf that has sold the most among the smallest.
	var grow: Shelf = null
	for sh: Shelf in get_tree().get_nodes_in_group("shelves"):
		if not sh.is_visible_in_tree() or sh.size_level() >= Shelf.SIZE_MAX:
			continue
		if grow == null or sh.size_level() < grow.size_level() or (sh.size_level() == grow.size_level()
				and int(GameState.sold_total.get(String(sh.item.id), 0)) > int(GameState.sold_total.get(String(grow.item.id), 0))):
			grow = sh
	if grow != null:
		out.append({"kind": "upgrade", "node": grow, "left": grow.size_cost(), "mats": {}, "pos": null, "id": "shelf_" + String(grow.item.id)})
	if not affordable_only:
		return out
	return out.filter(func(c: Dictionary) -> bool:
		if int(c["left"]) > GameState.money:
			return false
		if c["kind"] == "upgrade" and c["node"] is Shelf:
			return (c["node"] as Shelf).can_enlarge()
		if c["kind"] == "upgrade":
			return GameState.can_upgrade_helper(String((c["node"] as Helper).name)) if c["node"] is Helper else GameState.can_buy_upgrade(c["node"])
		if c["kind"] == "hire":
			return GameState.can_hire(c["node"])
		for item in c["mats"]:
			if not _can_get(item):
				return false
		return true)


## The upgrade the Farm Journal asks for now (&"" when it asks for something else).
func _journal_upgrade() -> StringName:
	var g := GoalTracker.current()
	return g.target if g != null and g.kind == &"upgrade" else &""


## An upgrade counts as on offer when only money stands between it and the player.
func _upgrade_open(u: UpgradeData) -> bool:
	var level := GameState.get_upgrade_level(u.id)
	var had := GameState.money
	GameState.money = maxi(had, GameState.upgrade_remaining_cost(u))
	var ok := level < u.max_level and GameState.can_buy_upgrade(u)
	GameState.money = had
	return ok


# ---------------------------------------------------------------- where things come from
func _shelf(id: StringName) -> Shelf:
	for s: Shelf in get_tree().get_nodes_in_group("shelves"):
		if s.item.id == id and s.is_visible_in_tree():
			return s
	return null


func _buildings() -> Array:
	return get_tree().get_nodes_in_group("buildings").filter(func(b: Node3D) -> bool: return b is ProcessingBuilding and b.is_visible_in_tree())


## Play-test 4: any block grows any crop whose seeds are on sale. A block
## with `id` ripe, else any owned block (null when the crop cannot be grown).
func _field(id: StringName) -> Field:
	if not GameState.crops.has(id) or not SeedStall.crop_open(id):
		return null
	var ripe := Field.nearest_with_ripe(get_tree(), id, player.global_position)
	if ripe != null:
		return ripe
	var owned := Field.owned(get_tree())
	return owned[0] if not owned.is_empty() else null


## The nearest cell of an owned block in `state`: [Field, index] or [].
## With `id`, only cells where the bot would plant something (see _plants).
func _cell(state: int, id: StringName = &"") -> Array:
	var best: Array = []
	var best_d := INF
	for f in Field.owned(get_tree()):
		if id != &"" and _plants(f, id) == &"":
			continue
		for i in f.cell_count():
			if f.cell_state(i) != state:
				continue
			var d := player.global_position.distance_to(f.to_global(f.cell_position(i)))
			if d < best_d:
				best_d = d
				best = [f, i]
	return best


## The composted cell to sow next: the nearest one whose seed the farmer has
## or can get now (money for a bag, or a free one when broke); the nearest of
## all when there is none. (Taking simply the nearest sent a broke farmer to
## and fro between two blocks: by the carrot block the plan was "buy carrot
## seeds", free when broke; a few steps on, the nearest composted cell was a
## corn one with no money for its seed, the plan became "take scraps", and
## the way there led back past the carrot block.)
func _fed_cell(id: StringName) -> Array:
	var best: Array = []
	var best_d := INF
	for f in Field.owned(get_tree()):
		var crop := _plants(f, id)
		if crop == &"":
			continue
		var seed := Field.seed_of(crop)
		var stall := _stall(crop)
		var can := player.stack.count(seed) > 0 or f.seed_left() > 0 \
			or (stall != null and (GameState.money >= SeedStall.seed_price(crop) or SeedStall.free_when_broke(crop)))
		if not can:
			continue
		for i in f.cell_count():
			if f.cell_state(i) != Field.FED:
				continue
			var d := player.global_position.distance_to(f.to_global(f.cell_position(i)))
			if d < best_d:
				best_d = d
				best = [f, i]
	return best if not best.is_empty() else _cell(Field.FED, id)


## Play-test 5: one crop per block. What the bot plants in block `f`: the
## block's own crop; in an empty block the crop on sale that has the fewest
## blocks (the newest one when two have as few), so the farm grows a bit of
## everything, as a player would. A block that is being left to run out for
## a new crop gets nothing.
var _convert: Field = null
var _convert_to: StringName = &""

func _plants(f: Field, _id: StringName) -> StringName:
	if f == _convert:
		if f.block_crop() == &"":
			return _convert_to
		if f.block_crop() == _convert_to:
			_convert = null
			return _convert_to
		return &""
	if f.block_crop() != &"":
		return f.block_crop()
	var per := {}
	for g in Field.owned(get_tree()):
		if g != f and g.block_crop() != &"":
			per[g.block_crop()] = int(per.get(g.block_crop(), 0)) + 1
	var best: StringName = &""
	for crop: StringName in GameState.crops:
		if SeedStall.crop_open(crop) and (best == &"" or int(per.get(crop, 0)) <= int(per.get(best, 0))):
			best = crop
	return best


## A crop with no block: the bot stops replanting one block of the crop that
## has the most, and plants the new crop there once it is empty.
func _make_room(id: StringName) -> void:
	var owned := Field.owned(get_tree())
	# Play-test 8: blocks have their own crop; a new crop waits for its block.
	if owned.any(func(f: Field) -> bool: return f.crop != &""):
		return
	var per := {}
	for f in owned:
		if f.accepts(id) or f == _convert:
			return
		per[f.block_crop()] = int(per.get(f.block_crop(), 0)) + 1
	var most: StringName = &""
	for c: StringName in per:
		if int(per[c]) >= 2 and (most == &"" or int(per[c]) > int(per[most])):
			most = c
	if most == &"":
		return
	for f in owned:
		if f.block_crop() == most:
			_convert = f
			_convert_to = id
			return


func _on_stall(stall: SeedStall) -> bool:
	return stall != null and Vector2(player.global_position.x - stall.global_position.x, player.global_position.z - stall.global_position.z).length() < 1.0


func _stall(crop: StringName) -> SeedStall:
	for s: SeedStall in get_tree().get_nodes_in_group("seed_stalls"):
		if s.crop_id == crop and s.is_open():
			return s
	return null


## Farming one crop: harvest it if ripe, else plant a composted cell (buying
## seeds at the Seed Shed first), compost a dug one (scraps from a bin),
## dig a wild one, or wait by a growing one.
func _farm(id: StringName) -> bool:
	var ripe := Field.nearest_with_ripe(get_tree(), id, player.global_position)
	if ripe != null and player.stack.has_space_for(id):
		return _walk(ripe.nearest_ripe(player.global_position, id), "harvest " + id)
	var seed := Field.seed_of(id)
	# Scraps in hand go into the ground first (they fill the stack otherwise).
	if player.stack.count(&"scraps") > 0:
		var dug0 := _cell(Field.DUG)
		if not dug0.is_empty():
			return _walk((dug0[0] as Field).to_global((dug0[0] as Field).cell_position(dug0[1])), "compost")
		var wild0 := _cell(Field.WILD)
		if not wild0.is_empty():
			return _walk((wild0[0] as Field).to_global((wild0[0] as Field).cell_position(wild0[1])), "dig")
	_make_room(id)
	var fed := _fed_cell(id)
	if not fed.is_empty():
		# Buy a bag for every block of that crop with composted cells and no
		# seed left (play-test 19: a bag sows a block), then sow them.
		var crop := _plants(fed[0], id)
		seed = Field.seed_of(crop)
		# Play-test 6: the Seed Hut is a walk away, so the dug cells (composted
		# next) count too, up to half the stack.
		var want := 0
		var soon := 0
		for f in Field.owned(get_tree()):
			if _plants(f, id) == crop and f.seed_left() == 0:
				if f.count_state(Field.FED) > 0:
					want += 1
				elif f.count_state(Field.DUG) > 0:
					soon += 1
		want = maxi(want, mini(want + soon, player.stack.get_capacity() / 2))
		var have := player.stack.count(seed)
		var stall := _stall(crop)
		var can_buy := stall != null and player.stack.has_space_for(seed) and (GameState.money >= SeedStall.seed_price(crop) or SeedStall.free_when_broke(crop))
		if have > 0 and (have >= want or not can_buy or not _on_stall(stall)):
			return _walk((fed[0] as Field).to_global((fed[0] as Field).cell_position(fed[1])), "plant " + crop)
		if can_buy and have < want:
			# A counter gives one bag a visit: a farmer left standing on its
			# mat with none to show for it steps off and comes back, as a
			# player would (the bot waited there for half an hour once).
			if time_s < _off_mat_until:
				return _walk((fed[0] as Field).to_global((fed[0] as Field).cell_position(fed[1])), "step off the seed mat")
			if not _on_stall(stall):
				_on_mat_since = time_s
			elif time_s - _on_mat_since > 6.0:
				_on_mat_since = time_s
				_off_mat_until = time_s + 2.0
			return _walk(stall.global_position, "buy %s seeds" % crop)
	var dug := _cell(Field.DUG)
	if not dug.is_empty():
		if player.stack.count(&"scraps") > 0:
			return _walk((dug[0] as Field).to_global((dug[0] as Field).cell_position(dug[1])), "compost")
		var src := GameState.find_source(&"scraps", player.global_position)
		if src != null and player.stack.has_space_for(&"scraps"):
			return _walk(_zone_pos(src), "take scraps")
		# Play-test 5: no scraps anywhere: cut tall grass (see _grass_trip).
		var grass := _gather(&"cut_grass")
		if grass != null and grass.has_ready() and player.stack.has_space_for(&"cut_grass"):
			return _walk(grass.nearest_ready(player.global_position), "cut grass")
	var wild := _cell(Field.WILD)
	if not wild.is_empty():
		return _walk((wild[0] as Field).to_global((wild[0] as Field).cell_position(wild[1])), "dig")
	var growing := _cell(Field.GROWING)
	if not growing.is_empty():
		return _walk((growing[0] as Field).to_global((growing[0] as Field).cell_position(growing[1])), "wait for " + id)
	return false


## Where to stand to dump the stack in `bin`: its pad (play-test 7: a bin
## takes everything, so there is no stepping off between grass and the rest).
func _bin_spot(bin: Node3D) -> Vector3:
	# (a bin's pad is at its side: DisposalBin.SIDE_PAD)
	var off: Variant = bin.get("access_offset")
	return bin.to_global(off if off is Vector3 else Vector3(0, 0, 1.45))


## The nearest bin with room for the scraps (any bin when none has: cut grass
## is no use in the stack).
func _grass_bin() -> DisposalBin:
	var best: DisposalBin = null
	var best_d := INF
	for b: DisposalBin in get_tree().get_nodes_in_group("bins"):
		var d := b.global_position.distance_to(player.global_position) + (0.0 if b.wants_grass() else 1000.0)
		if b.is_visible_in_tree() and d < best_d:
			best_d = d
			best = b
	return best


## Cut grass in the stack: cut a little more while the fields can use it,
## then carry it all to a bin. One trip, finished before anything else.
func _grass_trip() -> bool:
	var cut := player.stack.count(&"cut_grass")
	if cut == 0:
		return false
	var need := mini(Field.scraps_needed(get_tree()) - player.stack.count(&"scraps"), 8)
	# (play-test 19: a bin takes one item at a time, so the scraps already
	# lying by the bins count too; without them the bot dumped one cut grass,
	# found itself one short and went back to cut it, for ever)
	for b: DisposalBin in get_tree().get_nodes_in_group("bins"):
		if b.is_visible_in_tree() and b.scraps != null:
			need -= b.scraps.total()
	var grass := _gather(&"cut_grass")
	if cut < need and grass != null and grass.has_ready() and player.stack.has_space_for(&"cut_grass") and GatherArea.grass_wanted(get_tree()) > 0:
		return _walk(grass.nearest_ready(player.global_position), "cut grass")
	var bin := _grass_bin()
	return bin != null and (_deliver_held() or _walk(bin.to_global(bin.access_offset), "compost the grass"))


func _gather(id: StringName) -> GatherArea:
	# (play-test 20: of the open ones, the nearest with something ready: the
	# copse by the farm, or the Woodlot)
	var best: GatherArea = null
	var best_d := INF
	for g: GatherArea in get_tree().get_nodes_in_group("gather_areas"):
		if g.item_id() == id and g.is_visible_in_tree() and (g.gate_id == &"" or GameState.is_unlocked(g.gate_id)) \
				and _reachable(g.to_global(Vector3(g.points[0].x, 0, g.points[0].y))):
			var d := g.centre().distance_to(player.global_position) + (0.0 if g.has_ready() else 1000.0)
			if d < best_d:
				best_d = d
				best = g
	return best


## Can the farmer walk there (is it behind a closed gate)? Asked of the
## navigation mesh, remembered until the next purchase.
var _reach: Dictionary = {}
var _grass_going: bool = false
var _commit_id: String = ""
## The purchase whose materials are being fetched, and until when it comes first.
var _fetch_id: String = ""
var _fetch_until: float = 0.0
var _commit_until: float = 0.0

func _reachable(to: Vector3) -> bool:
	# Play-test 23: on the neighbour's land? (The field stones lie in Souto
	# Vello: a bot that had not bought it set out for them round the valley
	# and stood at the end of the road for 53 minutes.)
	if not Land.is_owned_at(to.x, to.z):
		return false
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


## Where to stand to work g's nearest ready tree or rock. Play-test 22: the
## side nearest the farmer may be the wrong side of a fence. The Woodlot's
## south row stands 1.3 m from its fence, and a farmer coming from the Old
## Barn's pad was sent to the strip between them, where nobody can stand: the
## bot waited at the fence for half an hour. A spot the paths do not reach is
## swapped for the nearest one round the same tree that they do.
func _gather_spot(g: GatherArea) -> Vector3:
	var here := player.global_position
	var spot := g.nearest_ready(here)
	if not g.node_data.solid:
		return spot
	var map := player.get_world_3d().navigation_map
	if _on_paths(map, here, spot):
		return spot
	var tree := Vector3.INF
	for node: Dictionary in g._nodes:
		var p: Vector3 = g.to_global(node["pos"])
		if int(node["left"]) > 0 and (tree == Vector3.INF or p.distance_to(here) < tree.distance_to(here)):
			tree = p
	if tree == Vector3.INF:
		return spot
	var best := spot
	var best_d := INF
	for i in 8:
		var at := tree + Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)) * 1.2      # (within reach: Config.GATHER_RADIUS)
		at.y = 0.0
		if _on_paths(map, here, at) and at.distance_to(here) < best_d:
			best_d = at.distance_to(here)
			best = at
	return best


## True if the farmer can walk to `to`: it lies on the navigation mesh and the
## way from `from` ends there.
func _on_paths(map: RID, from: Vector3, to: Vector3) -> bool:
	var near := NavigationServer3D.map_get_closest_point(map, to)
	if Vector2(near.x - to.x, near.z - to.z).length() > 0.45:
		return false
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	return path.size() > 0 and Vector2(path[path.size() - 1].x - to.x, path[path.size() - 1].z - to.z).length() < 0.55


## Steers towards getting one more load of `id` on the stack. False if impossible.
func _obtain(id: StringName, depth: int = 0) -> bool:
	if _field(id) != null:
		return _farm(id)
	var g := _gather(id)
	if g != null:
		return _walk(_gather_spot(g), "gather " + id)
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
	if _profile == "casual" and fmod(time_s, CASUAL_CYCLE_S) < CASUAL_PAUSE_S:
		_doing = "pause"       # looking around, 20% of the time
		return
	var can := _candidates(true)
	var every := can
	can = can.filter(_within_budget)
	if _profile == "casual":
		can = can.filter(_casual_wants)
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
	# A worker the Farm Journal asks for is saved up for (play-test 21: on its
	# pad, which keeps what it is given).
	var hire := _journal_hire()
	if hire != null:
		for c: Dictionary in every:
			if c["kind"] == "pad" and c["id"] == String(hire.id) and int(c["left"]) <= GameState.money and _go_buy(c):
				return
		# A shelf for something the farm already grows or makes is still bought
		# (no player lets tomatoes pile up while saving for a worker).
		for c: Dictionary in every:
			var u: UnlockData = GameState.unlocks.get(StringName(String(c["id"]))) if c["kind"] == "pad" else null
			if u != null and u.kind == &"shelf" and _go_buy(c):
				return
		_work()
		return
	# Play-test 22: what the Farm Journal asks for and the wallet covers is
	# bought at once, as a player does who reads "Set up the tomato shelf" with
	# the money in hand. The bot went on fetching logs and stone for five other
	# things instead, for a quarter of an hour: the journal stood still, the
	# extras' budget with it (see _within_budget), nobody was hired and the
	# fields lay wild.
	var asked := GoalTracker.current()
	if asked != null and asked.kind == &"unlock":
		for c: Dictionary in every:
			if c["kind"] == "pad" and c["id"] == String(asked.target) and (c["mats"] as Dictionary).is_empty() and _go_buy(c):
				_why = "journal " + str(c["id"])
				return
	# Play-test 23: "Move a marco": the farmer stands by the nearest one while
	# the neighbour is out of sight (and works on while he watches, or during
	# the wait after a push).
	if asked != null and asked.kind == &"counter" and asked.target == &"marcos_moved":
		# (hide and seek: a marco he neither looks at nor stands near, the
		# nearest such; none while he is alert by the only one there is)
		var marco: MarcoSpot = null
		for m: MarcoSpot in get_tree().get_nodes_in_group("marco_spots"):
			if m.is_queued_for_deletion() or m.land == null or m.wait_left() > 0.0:
				continue
			var nb: Neighbour = m.land.neighbour
			if nb != null and nb.present() and (nb.sees(m.stand_position()) or nb.global_position.distance_to(m.global_position) < Neighbour.ALERT_SIGHT + 4.0):
				continue
			if marco == null or m.global_position.distance_to(player.global_position) < marco.global_position.distance_to(player.global_position):
				marco = m
		if marco != null:
			_why = "journal marco"
			_walk(marco.stand_position(), "push a marco")
			return
	# Review of December 2026: grass in the basket is composted before anything
	# is fetched. The bot kept it for good while it fetched logs for the
	# journal, one at a time in the room the grass left. Play-test 22: and all
	# of it. A bin takes one at a time, the trip ended when two were left, and
	# those two were carried about for the rest of the run.
	var grass_held := player.stack.count(&"cut_grass")
	if grass_held == 0:
		_grass_going = false
	if (grass_held >= 3 or _grass_going) and _grass_trip():
		_grass_going = true
		_why = "grass"
		return
	_grass_going = false
	# Play-test 20: what the Farm Journal asks for next takes logs and stone:
	# they are fetched and carried to its pad while the money is still being
	# earned (the pad keeps them), as a player does who has nothing to buy.
	var wanted := GoalTracker.current()
	if wanted != null and (wanted.kind == &"unlock" or wanted.kind == &"restore" or wanted.kind == &"upgrade"):
		for c: Dictionary in _candidates(false):
			if c["id"] != String(wanted.target) or c["kind"] == "upgrade" or c["kind"] == "hire" or (c["mats"] as Dictionary).is_empty():
				continue
			var can_get := true
			for item: StringName in c["mats"]:
				can_get = can_get and _can_get(item)
			if can_get and _go_buy(c):
				_why = "journal-mats " + str(c["id"])
				return
	# A purchase the farmer went to fetch logs or stone for is
	# finished before anything else is bought (for up to 4 minutes). The
	# small upgrades used to take the money while the stack filled, the
	# purchase was no longer in reach and what had been fetched was put away.
	if _fetch_id != "" and time_s < _fetch_until:
		for c: Dictionary in _candidates(false):
			if c["id"] != _fetch_id or c["kind"] == "upgrade" or c["kind"] == "hire":
				continue
			# (its materials are in and only money is missing: back to the list)
			if (c["mats"] as Dictionary).is_empty() and int(c["left"]) > GameState.money:
				break
			if _go_buy(c):
				_why = "fetch " + str(c["id"])
				return
	_fetch_id = ""
	# Once on the way to a purchase, finish it (for up to 25 s) before
	# looking at the list again; otherwise two far-apart choices can swap
	# places for ever.
	if time_s < _commit_until:
		for c: Dictionary in can:
			if c["pos"] == null and c["kind"] != "stage":
				# Upgrades, hiring and training need no walking: they never wait.
				_buy_now(c)
				return
			if c["id"] == _commit_id and _go_buy(c):
				_why = "commit " + str(c["id"])
				return
	# A player who reads the journal buys the upgrade level it asks for first.
	var goal := GoalTracker.current()
	if goal != null and goal.kind == &"upgrade" and GoalTracker.is_ready(goal):
		for c: Dictionary in every:
			if c["kind"] == "upgrade" and c["id"] == String(goal.target) and _go_buy(c):
				return
	for c: Dictionary in can:
		if c["pos"] == null and c["kind"] != "stage":
			_buy_now(c)
			return
		if _go_buy(c):
			_why = "list " + str(c["id"])
			if c["id"] != _commit_id or time_s >= _commit_until + 5.0:
				_commit_id = c["id"]
				_commit_until = time_s + 25.0
			if not (c["mats"] as Dictionary).is_empty() and _fetch_id != c["id"]:
				_fetch_id = c["id"]
				_fetch_until = time_s + 240.0
			return
	_why = "work; list was " + str(can.map(func(c: Dictionary) -> String: return str(c["id"])).slice(0, 5))
	_work()


## The worker the Farm Journal asks for, when the hut has a place for it now.
func _journal_hire() -> UnlockData:
	var g := GoalTracker.current()
	if g == null or g.kind != &"unlock":
		return null
	var w: UnlockData = GameState.unlocks.get(g.target)
	if w == null or w.kind != &"worker" or not GameState.prerequisites_met(w):
		return null
	return w if GameState.remaining_hearts(w) <= GameState.hearts else null


## Play-test 5: upgrades and training are one tap away, so a wallet would never
## grow past the cheapest of them. Like a player who follows the Farm Journal,
## the bot spends on extras at most half of what the journal's next purchase
## costs, and saves the rest for it.
var _goal_id: String = ""
var _extras_spent: int = 0

func _within_budget(c: Dictionary) -> bool:
	if c["kind"] != "upgrade":
		return true
	var g := GoalTracker.current()
	if g == null or g.kind != &"unlock":
		return true
	var u: UnlockData = GameState.unlocks.get(g.target)
	if u == null or u.kind == &"worker" or GameState.is_unlocked(u.id):
		return true
	if String(g.target) != _goal_id:
		_goal_id = String(g.target)
		_extras_spent = 0
	return _extras_spent + int(c["left"]) <= GameState.remaining_cost(u) / 2


## Helper training and upgrades: bought on the spot.
func _buy_now(c: Dictionary) -> void:
	if c["kind"] == "upgrade":
		_extras_spent += int(c["left"])
	if c["node"] is Helper:
		(c["node"] as Helper).train()
	elif c["node"] is Shelf:
		if (c["node"] as Shelf).enlarge():
			_bought("shelf", String((c["node"] as Shelf).item.id), (c["node"] as Shelf).size_level())
	elif c["node"] is UnlockData:
		GameState.hire_worker((c["node"] as UnlockData).id)
	else:
		# (Only this one: buying everything else there too was tried and kept
		# the bot from saving up for the next zone.)
		GameState.buy_upgrade((c["node"] as UpgradeData).id)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("upgrade_panel"):
		var panel: FitPanel = hud.call("upgrade_panel")
		if panel.is_open():
			panel.close()


## Casual: what the Farm Journal points at, or anything the wallet covers twice.
func _casual_wants(c: Dictionary) -> bool:
	var g := GoalTracker.current()
	if g != null:
		if g.kind == &"unlock" and c["kind"] == "pad" and c["id"] == String(g.target):
			return true
		if g.kind == &"restore" and c["kind"] == "site" and c["id"] == String(g.target):
			return true
	return GameState.money >= 2 * maxi(1, int(c["left"]))


func _worth(c: Dictionary) -> int:
	var v := int(c["left"])
	var mats: Dictionary = c["mats"]
	for item: StringName in mats:
		# (play-test 20: logs and stone from the trees and rocks cost a walk, not money)
		var each := 1 if _gather(item) != null else maxi(1, GameState.price_of(item))
		v += maxi(0, int(mats[item]) - player.stack.count(item)) * each
	return v


## Does this purchase still need materials the farmer does not carry?
func _fetching(c: Dictionary) -> bool:
	var mats: Dictionary = c["mats"]
	for item: StringName in mats:
		if player.stack.count(item) < int(mats[item]):
			return true
	return false


## Walks to a pad / peg / site, fetching its materials first. Upgrades and
## workers: walks to the station's door mat and buys there.
func _go_buy(c: Dictionary) -> bool:
	if c["kind"] == "upgrade" or c["kind"] == "hire":
		# Play-test 5: bought from the Upgrades menu, wherever the farmer stands.
		if int(c["left"]) > GameState.money:
			return false
		_buy_now(c)
		return true
	if c["kind"] == "stage":
		# What is at hand goes in now (the Give button of the building's card).
		var u: UpgradeData = c["node"]
		if c["pos"] == null and GameState.upgrade_materials_at_hand(u) > 0 and not _fetching(c):
			GameState.deposit_upgrade_materials(u)
		if GameState.can_buy_upgrade(u) and c["pos"] == null:
			GameState.buy_upgrade(u.id)
			return true
		if (c["mats"] as Dictionary).is_empty() and GameState.upgrade_remaining_cost(u) > GameState.money and c["pos"] == null:
			return false
	var mats: Dictionary = c["mats"]
	# Play-test 20: a full stack that holds some of what is asked for is
	# carried there now (the pad keeps it); the rest is another trip. (Logs
	# and stone for one building are more than the first basket holds.)
	var carried := 0
	for item: StringName in mats:
		carried += player.stack.count(item)
	if carried == 0 and _trip_id == String(c["id"]):
		_trip_id = ""
	if carried > 0 and player.stack.is_full():
		if c["pos"] == null:
			return GameState.deposit_upgrade_materials(c["node"]) > 0 if c["kind"] == "stage" else false
		_trip_id = String(c["id"])
		return _walk(c["pos"], "bring to %s" % c["id"])
	# Play-test 22: a trip once begun is finished. Another pad on the way took
	# a log (the Farmhouse's works, beside the kitchen's), the stack was no
	# longer full, and the farmer turned round five steps from the pad and
	# went back to the trees for that one log, time after time.
	if carried > 0 and c["pos"] != null and _trip_id == String(c["id"]) and _delivering(c, carried):
		return _walk(c["pos"], "bring to %s" % c["id"])
	# Review of December 2026: on the pad the farmer waits until it has taken
	# what it takes. It used to walk off as soon as the stack was no longer
	# full, with most of the logs still on it.
	if carried > 0 and c["pos"] != null and _beside(c["pos"]) and _delivering(c, carried):
		return _walk(c["pos"], "bring to %s" % c["id"])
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
			# Review of December 2026: what is already held for this purchase
			# goes to its pad before anything is put away. A plank nothing took
			# sent the farmer to a compost bin, which takes the whole stack:
			# the focused bot cut 1,539 logs in a run and delivered none.
			if carried > 0 and c["pos"] != null and _delivering(c, carried):
				return _walk(c["pos"], "bring to %s" % c["id"])
			if _put_away_except(mats):
				return true
		# Made in a building and none is out yet: do something else meanwhile
		# (the next purchase, or the farm work that feeds that building).
		if _field(item) == null and _gather(item) == null and not _source_ready(item):
			return false
		return _obtain(item)
	if c["pos"] == null:
		return GameState.deposit_upgrade_materials(c["node"]) > 0 if c["kind"] == "stage" else false
	return _walk(c["pos"], "buy %s" % c["id"])


var _trip_id: String = ""
var _bring_id: String = ""
var _bring_have: int = 0
var _bring_since: float = 0.0


## (a pad's zone reaches up to 1.7 m from its middle, and takes from there)
func _beside(pos: Vector3) -> bool:
	return Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length() < 2.2


## Review of December 2026: a compost bin takes the whole stack. Before the
## bot walks to one, the logs, stone, planks or bricks it holds for something
## on its list go there, as a player's would. (One stray plank or three scraps
## sent the farmer to a bin with ten logs, time after time.)
func _to_bin(bin: Node3D) -> bool:
	if _deliver_held():
		return true
	return _walk(_bin_spot(bin), "bin")


func _deliver_held() -> bool:
	for c: Dictionary in _candidates(false):
		if c["kind"] == "upgrade" or c["kind"] == "hire":
			continue
		var carried := 0
		if c["kind"] == "stage":
			var missing := GameState.upgrade_missing(c["node"])
			for key in missing:
				carried += mini(int(missing[key]), player.stack.count(StringName(key)))
			if carried > 0 and c["pos"] == null:
				if GameState.deposit_upgrade_materials(c["node"]) > 0:
					_doing = "give to %s" % c["id"]
					return true
				continue
		else:
			for item: StringName in c["mats"]:
				carried += mini(int(c["mats"][item]), player.stack.count(item))
		if carried > 0 and c["pos"] != null and _delivering(c, carried):
			return _walk(c["pos"], "bring to %s" % c["id"])
	return false


## True while carrying `carried` things to c's pad is getting somewhere: 40 s
## to walk there and have one taken, and again after every one taken. After
## that the bot does something else for a while (a pad that takes nothing).
func _delivering(c: Dictionary, carried: int) -> bool:
	if _bring_id != String(c["id"]) or carried < _bring_have or time_s - _bring_since > 100.0:
		_bring_id = String(c["id"])
		_bring_have = carried
		_bring_since = time_s
	return time_s - _bring_since < 40.0


func _source_ready(id: StringName) -> bool:
	if _field(id) != null:
		return Field.any_ripe(get_tree(), id)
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
		var bin := _near_bin()
		if bin != null:
			return _to_bin(bin)
	return false


## Somewhere useful for what is on the stack (except `keep`).
func _put_away(keep: StringName = &"") -> bool:
	for id: StringName in _held():
		if id == keep:
			continue
		var dest := _destination(id)
		if dest != null:
			return _walk(_zone_pos(dest), "stock " + id)
	# Nothing takes it: the compost bin does (seed packets and scraps are kept).
	if _held().filter(func(id: StringName) -> bool: return id != keep).is_empty():
		return false
	var bin := _near_bin()
	if bin != null:
		return _to_bin(bin)
	return false


## Play-test 6: the nearest built bin (by path), as a player would pick.
func _near_bin() -> Node3D:
	var map := player.get_world_3d().navigation_map
	var best: Node3D = null
	var best_d := INF
	for bin: Node3D in get_tree().get_nodes_in_group("bins"):
		if not bin.is_visible_in_tree():
			continue
		var path := NavigationServer3D.map_get_path(map, player.global_position, _bin_spot(bin), true)
		var d := 0.0
		for i in range(1, path.size()):
			d += path[i].distance_to(path[i - 1])
		if path.is_empty():
			d = INF
		if d < best_d:
			best_d = d
			best = bin
	return best


func _held() -> Array:
	var seen := {}
	for id in player.stack.items:
		# Seed packets, scraps and cut grass are kept for the fields.
		if id == &"scraps" or id == &"cut_grass" or Field.crop_of_seed(id) != &"":
			continue
		seen[id] = true
	return seen.keys()


## The container that should get item `id`: the emptier of its shelf and the
## trays that use it.
func _destination(id: StringName) -> ItemContainer:
	var best: ItemContainer = null
	var best_fill := 1.0
	var shelf := _shelf(id)
	# Play-test 6: how full it is, plus how far away (a tray 40 m off counts
	# as 0.4 fuller), so one tomato is not carried to the Farmhouse Kitchen
	# while the shelves by the till stand empty.
	if shelf != null and shelf.has_space_for(id):
		best = shelf
		best_fill = float(shelf.total()) / maxf(shelf.get_capacity(), 1.0) + _far(shelf)
	for b: ProcessingBuilding in _buildings():
		var tray: ItemContainer = b.trays.get(id)
		if tray != null and tray.is_visible_in_tree() and tray.has_space_for(id) and _tray_useful(b, id):
			var fill := float(tray.total()) / maxf(tray.get_capacity(), 1.0) + _far(tray)
			if best == null or fill < best_fill:
				best = tray
				best_fill = fill
	return best


func _far(c: Node3D) -> float:
	return Vector2(c.global_position.x - stand.global_position.x, c.global_position.z - stand.global_position.z).length() * 0.01


func _tray_useful(b: ProcessingBuilding, id: StringName) -> bool:
	for i in b.recipes.size():
		if b.recipe_active(i) and b.recipes[i].inputs.has(String(id)):
			return true
	return false


func _work() -> void:
	if _grass_trip():
		return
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
	# 4. Harvest (or plant, compost, dig: that empties the stack) whatever is
	# most needed.
	if true:
		var best: StringName = &""
		var best_score := -INF
		for crop: StringName in GameState.crops:
			if _field(crop) == null:
				continue
			var dest := _destination(crop)
			if dest == null:
				continue
			var supply := 0
			for f in Field.owned(get_tree()):
				supply += f.ripe_count(crop)
			var fill := float(dest.total()) / maxf(dest.get_capacity(), 1.0)
			if fill >= 1.0:
				continue
			# Nothing ripe: still worth planting it (a little lower).
			var score := (1.0 - fill) * 10.0 + minf(supply, 10.0) * 0.3 - (2.0 if supply == 0 else 0.0)
			if score > best_score:
				best_score = score
				best = crop
		if best != &"" and _obtain(best):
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
		_journal_taps()
		_plan()
		if _trace_changes and _doing != _last_doing:
			# (--changes: every change of mind, with where the farmer is)
			print("    %s  %s -> %s  at (%.1f, %.1f) stack %s" % [_clock(time_s), _last_doing, _doing, player.global_position.x, player.global_position.z, player.stack.get_counts()])
			_last_doing = _doing
		if _trace_deep and time_s > 12.0 and time_s < 14.0:
			print("      plan %.2f: %s -> %s  player (%.2f, %.2f) vel %.1f" % [time_s, _doing, _target, player.global_position.x, player.global_position.z, player.velocity.length()])
	# What the farmer did, minute by minute (kept for the summary: when a run
	# stalls on a machine nobody is watching, this says what it was at).
	_did[_doing] = float(_did.get(_doing, 0.0)) + delta
	if int(time_s / 60.0) != int((time_s - delta) / 60.0):
		var labels: Array = _did.keys()
		labels.sort_custom(func(a: String, b: String) -> bool: return float(_did[a]) > float(_did[b]))
		var parts: Array = []
		for k in mini(labels.size(), 4):
			parts.append("%s %.0f s" % [labels[k], float(_did[labels[k]])])
		_did_log.append("  minute %2d: %s | $%d, carrying %s, at (%.0f, %.0f)" % [int(time_s / 60.0), ", ".join(parts), GameState.money, player.stack.get_counts(),
			player.global_position.x, player.global_position.z])
		_did.clear()
	if _trace and int(time_s / 5.0) != int((time_s - delta) / 5.0):
		print("%s  [%s] <%s> at (%.1f, %.1f) stack %d  $%d  pad $%d  customers %d  %s" % [_clock(time_s), _doing, _why, player.global_position.x, player.global_position.z,
			player.stack.total(), GameState.money, GameState.cash_pad_value, stand.customer_count(), player.stack.get_counts()])
		if _trace:
			var names: Array = []
			for c: Dictionary in _candidates(true):
				names.append("%s $%d %s%s" % [c["id"], int(c["left"]), c["mats"], (" @%s can %s hand %d" % [c["pos"], GameState.can_buy_upgrade(c["node"]), GameState.upgrade_materials_at_hand(c["node"])]) if c["kind"] == "stage" else ""])
			print("        target %s  can buy: %s" % [_target, ", ".join(names)])
		if _trace_deep:
			for c: Customer in stand.get_node("Customers").get_children():
				print("        customer %s at (%.1f, %.1f) wants %s basket %d at_slot %s" % [Customer.State.keys()[c.state], c.global_position.x, c.global_position.z, c.wants, c.basket_size(), c.at_slot])
			print("        queue %d attended %s shelf %d" % [stand.checkout.queue.size(), stand.checkout.is_attended(), _shelf(&"carrot").total()])
			for h: Helper in get_tree().get_nodes_in_group("helpers"):
				if h.is_visible_in_tree():
					print("        worker %s %s for %.0f s at (%.1f, %.1f) stack %s vel %.1f" % [h.name, Helper.State.keys()[h.state], h.state_time, h.global_position.x, h.global_position.z, h.stack.get_counts(), h.velocity.length()])
			for f in Field.owned(get_tree()):
				var st := {}
				for i in f.cell_count():
					st[f.cell_state(i)] = int(st.get(f.cell_state(i), 0)) + 1
				print("        field %s crop %s cells %s seed %d" % [f.name, f.block_crop(), st, f.seed_left()])
	if _target != null:
		_steer(_target)
	else:
		player.auto_move = null
	_watch_stuck(delta)
	_level_time[Adaptive.level() - 1] += delta
	_shelf_t += delta
	if _shelf_t >= 1.0:
		_shelf_t -= 1.0
		for s: Shelf in get_tree().get_nodes_in_group("shelves"):
			if not s.is_visible_in_tree():
				continue
			if not _shelf_log.has(s.name):
				_shelf_log[s.name] = [0.0, 0.0, 0.0]
			var e: Array = _shelf_log[s.name]
			var bucket := "%s@%d" % [s.name, int(time_s / 300.0)]
			if not _shelf_buckets.has(bucket):
				_shelf_buckets[bucket] = [0.0, 0.0]
			_shelf_buckets[bucket][0] += 1.0
			if s.total() == 0:
				_shelf_buckets[bucket][1] += 1.0
			e[0] += 1.0
			if s.total() >= s.get_capacity():
				e[1] += 1.0
			if s.total() == 0:
				e[2] += 1.0
	if time_s >= (per_minute.size() + 1) * 60.0:
		per_minute.append(earned - _minute_mark)
		_minute_mark = earned
		_levels.append(Adaptive.level())
	if time_s >= _minutes * 60.0:
		set_physics_process(false)
		_finish()


## Review of December 2026: what a player does in the journal with a tap.
## "Make a shelf bigger" is a tap on a shelf's card: the bot stood at that goal
## for the rest of a run, and no goal after it was shown. A goal the bot has
## no way to do (filling a vehicle's order) it puts off with "Later", as a
## player would who is busy with something else.
func _journal_taps() -> void:
	var g := GoalTracker.current()
	if g == null:
		return
	if g.kind == &"counter" and g.target == &"shelf_enlarged":
		var best: Shelf = null
		for s: Shelf in get_tree().get_nodes_in_group("shelves"):
			if s.is_visible_in_tree() and s.size_level() < Shelf.SIZE_MAX and (best == null or s.size_cost() < best.size_cost()):
				best = s
		if best != null and best.can_enlarge():
			best.enlarge()
	elif g.kind == &"order" and GoalTracker.can_put_off():
		GoalTracker.later()


## Play-test 6: report a farmer who has not moved for 30 s while going
## somewhere (once a minute): where, doing what, and what is around them.
## Review of December 2026: the longest such wait is kept. Five minutes on one
## spot is a dead-lock, and the summary says so on a line of its own (CI stops
## on it; the milestones only report).
const DEADLOCK_S := 300.0
const STALL_S := 900.0
var _still_longest: float = 0.0
var _still_where: String = ""
var _still_at: Vector3 = Vector3.INF
var _still_t: float = 0.0
var _still_said: float = -INF


func _watch_stuck(delta: float) -> void:
	var here := player.global_position
	if _still_at == Vector3.INF or here.distance_to(_still_at) > 0.6:
		_still_at = here
		_still_t = 0.0
		return
	if _target == null:
		return        # a casual pause stands still on purpose
	_still_t += delta
	if _still_t > _still_longest:
		_still_longest = _still_t
		_still_where = "%s at (%.1f, %.1f) doing [%s]" % [_clock(time_s).strip_edges(), here.x, here.z, _doing]
	if _still_t < 30.0 or time_s - _still_said < 60.0:
		return
	_still_said = time_s
	var near: Array = []
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.0
	q.shape = sph
	q.transform = Transform3D(Basis(), here + Vector3(0, 0.6, 0))
	for hit in player.get_world_3d().direct_space_state.intersect_shape(q, 12):
		var n := hit["collider"] as Node
		if n != player and not str(n.get_path()).contains("Ground"):
			near.append(str(n.get_path()).trim_prefix("/root/PacingBot/"))
	print("%s  STUCK %.0f s at (%.1f, %.1f) doing [%s] -> %s  near %s" % [_clock(time_s), _still_t, here.x, here.z, _doing, _target, near])
	if _trace:
		for hit in player.get_world_3d().direct_space_state.intersect_shape(q, 12):
			var body := hit["collider"] as CollisionObject3D
			if body == null or body == player or str(body.get_path()).contains("Ground"):
				continue
			for sh in body.get_children():
				var cs := sh as CollisionShape3D
				if cs != null and cs.shape is BoxShape3D:
					print("        body %s layer %d box %s at %s" % [body.get_parent().name, body.collision_layer, (cs.shape as BoxShape3D).size, cs.global_position])
		for pad: Node3D in get_tree().get_nodes_in_group("unlock_pads"):
			if pad.is_visible_in_tree() and pad.global_position.distance_to(here) < 4.0:
				print("        pad %s at %s" % [pad.name, pad.global_position])
		for s: RestorationSite in get_tree().get_nodes_in_group("restoration_sites"):
			if s.global_position.distance_to(here) < 8.0:
				print("        site %s at %s pad %s active %s stage %d progress %.2f" % [s.name, s.global_position, s.to_global(s.pad_offset), s.is_active(), s.stage(), s.stage_progress()])
		var map := player.get_world_3d().navigation_map
		var path := NavigationServer3D.map_get_path(map, here, _target, true)
		print("        nav: closest to farmer %s, closest to target %s, path %s  auto_move %s  velocity %s  stack %s of %d" % [NavigationServer3D.map_get_closest_point(map, here),
			NavigationServer3D.map_get_closest_point(map, _target), path, player.auto_move, player.velocity, player.stack.get_counts(), player.stack.get_capacity()])


## Play-test 6: where two ways round are about as long the path can flip
## between them every step and leave the bot rocking on the spot. When it has
## not got anywhere for a few seconds it keeps to one way for a while.
var _held_path: PackedVector3Array = PackedVector3Array()
var _held_t: float = 0.0
var _probe_at: Vector3 = Vector3.INF
var _probe_t: float = 0.0


func _steer(target: Vector3) -> void:
	var map := player.get_world_3d().navigation_map
	var here := player.global_position
	_probe_t += get_physics_process_delta_time()
	if _probe_t >= 3.0:
		var stuck := _probe_at != Vector3.INF and here.distance_to(_probe_at) < 0.6 and here.distance_to(target) > 1.2
		_probe_at = here
		_probe_t = 0.0
		if stuck and _held_t <= 0.0:
			_held_path = NavigationServer3D.map_get_path(map, here, target, true)
			_held_t = 2.5
	if _held_t > 0.0:
		_held_t -= get_physics_process_delta_time()
		while _held_path.size() > 0 and Vector2(_held_path[0].x - here.x, _held_path[0].z - here.z).length() < 0.4:
			_held_path.remove_at(0)
		if _held_path.size() > 0:
			player.auto_move = Vector3(_held_path[0].x, 0, _held_path[0].z)
			return
		_held_t = 0.0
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
	for rule: Array in PROFILES[_profile]["gaps"]:
		if at <= float(rule[0]):
			return float(rule[1])
	return 300.0


func _finish() -> void:
	Engine.time_scale = 1.0
	var failed := 0
	var lines: Array = ["Sementeira pacing bot: %d min at x%d, profile %s, adaptive difficulty on" % [int(_minutes), int(_speed), _profile], ""]
	lines.append("%-22s %8s %8s %7s" % ["Milestone", "target", "bot", "diff"])
	for t: Array in TARGETS:
		var want := float(t[1])
		var early: float = PROFILES[_profile]["early"]
		var late: float = PROFILES[_profile]["late"]
		if want > _minutes * 60.0 * (1.0 + late):
			continue
		var got: float = hit.get(t[2], -1.0)
		var ok := got >= want * (1.0 - early) and got <= want * (1.0 + late)
		if not ok:
			failed += 1
		lines.append("%-22s %8s %8s %6s%%  %s" % [t[0], _clock(want), _clock(got) if got >= 0.0 else "never",
			("%+d" % int(round((got - want) / want * 100.0))) if got >= 0.0 else "  ?", "ok" if ok else "MISSED"])
	lines.append("")
	var gap_fail := 0
	for g: Array in worst_gaps:
		if float(g[0]) > _gap_limit(float(g[1])) * GAP_MARGIN:
			gap_fail += 1
			lines.append("gap too long: %.0f s before %s at %s (limit %.0f s)" % [g[0], g[2], _clock(g[1]), _gap_limit(g[1])])
	var tail := time_s - last_buy
	if tail > _gap_limit(time_s) * GAP_MARGIN and not _everything_bought():
		gap_fail += 1
		lines.append("gap too long: nothing bought in the last %.0f s" % tail)
	lines.append("purchases: %d, gaps over the limit: %d, moments with fewer than 2 things to buy: %d" % [rows.size(), gap_fail, few_options])
	var longest_gap := tail if not _everything_bought() else 0.0
	for g: Array in worst_gaps:
		longest_gap = maxf(longest_gap, float(g[0]))
	failed += gap_fail + few_options
	var short := 0
	for g: Array in worst_gaps:
		for rule: Array in SHORT_GAP:
			if float(g[1]) <= float(rule[0]):
				if float(g[0]) < float(rule[1]):
					short += 1
				break
	lines.append("gaps shorter than the 3.2 minimum (20 s, then 35 s; counted, not failed): %d" % short)
	# Shelf fill (2.5).
	lines.append("")
	lines.append("%-18s %7s %7s %7s" % ["Shelf", "seen", "full", "empty"])
	var shelf_fail := 0
	for key in _shelf_log:
		var e: Array = _shelf_log[key]
		if float(e[0]) < 600.0:       # too new to judge
			continue
		var full := float(e[1]) / float(e[0])
		var empty := float(e[2]) / float(e[0])
		var bad := full > SHELF_FULL_MAX or empty > SHELF_EMPTY_MAX
		if bad:
			shelf_fail += 1
		lines.append("%-18s %6ds %6d%% %6d%%  %s" % [String(key), int(e[0]), int(round(full * 100.0)), int(round(empty * 100.0)), "OUT OF BAND" if bad else "ok"])
	for key in _shelf_log:
		var parts: Array = []
		for i in int(time_s / 300.0) + 1:
			var b: Array = _shelf_buckets.get("%s@%d" % [key, i], [0.0, 0.0])
			parts.append("--" if float(b[0]) < 30.0 else "%2d" % int(round(float(b[1]) / float(b[0]) * 100.0)))
		lines.append("  %-16s empty %% per 5 min: %s" % [String(key), " ".join(parts)])
	lines.append("shelves out of band (full over 30%% or empty over 50%% of the time): %d" % shelf_fail)
	failed += shelf_fail
	var flow: Array = []
	for key in GameState.produced_total:
		flow.append("%s %d/%d" % [key, int(GameState.sold_total.get(key, 0)), int(GameState.produced_total[key])])
	lines.append("sold / produced: " + ", ".join(flow))
	var asked: Array = []
	for s: Shelf in get_tree().get_nodes_in_group("shelves"):
		if s.is_visible_in_tree():
			asked.append("%s %d/%d (%.2f/s)" % [s.item.id, int(stand.asked_total.get(s.item.id, 0)), s.stocked_total, s.stock_rate])
	lines.append("asked / stocked (rate now): " + ", ".join(asked))
	lines.append("demand %.2f/s, governor x%.2f" % [stand.demand_rate, stand.demand_governor()])
	lines.append("customers: %d served, %d left with nothing" % [stand.checkout.served_total, _unhappy])
	# Play-test 3: hearts from the happiness bar (one per Config.HAPPY_BAR_POINTS happy customers).
	lines.append("hearts: %d now, %d from the happiness bar (a heart every %d happy customers)" % [GameState.hearts, int(GameState.counters.get("happy_hearts", 0)), Config.HAPPY_BAR_POINTS])
	# Adaptive level (4.4).
	lines.append("")
	var shares: Array = []
	for i in 5:
		shares.append("L%d %d%%" % [i + 1, int(round(float(_level_time[i]) / maxf(time_s, 1.0) * 100.0))])
	lines.append("Busy level over time: " + ", ".join(shares))
	lines.append("Busy level at the end of each minute: " + "".join(_levels.map(func(l: int) -> String: return str(l))))
	lines.append("RESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d)" % failed))
	lines.append("journal: %d of %d goals done; it shows '%s'" % [GameState.goals_done.size(), GameState.goals.size(), GoalTracker.current().text if GoalTracker.current() != null else "nothing more"])
	lines.append("longest wait on one spot while going somewhere: %.0f s (%s)" % [_still_longest, _still_where if _still_where != "" else "none"])
	lines.append("%s: the farmer stood on one spot for %.0f s (the limit is %.0f s)" % ["DEADLOCK" if _still_longest >= DEADLOCK_S else "no dead-lock", _still_longest, DEADLOCK_S])
	# A farmer who keeps walking and buys nothing for a quarter of an hour is
	# stuck as surely as one who stands still (the focused bot cut logs for 40
	# minutes and threw them in a bin: "no dead-lock").
	lines.append("%s: the longest time without buying anything was %.0f s (the limit is %.0f s)" % ["STALLED" if longest_gap >= STALL_S else "no stall", longest_gap, STALL_S])
	lines.append("")
	lines.append("money per minute (and per second), for tools/pacing_plan.py:")
	var curve: Array = []
	for i in per_minute.size():
		lines.append("  minute %2d: $%d  ($%.2f/s)" % [i + 1, per_minute[i], per_minute[i] / 60.0])
		curve.append("(%d, %.2f)" % [i * 60 + 30, per_minute[i] / 60.0])
	lines.append("INCOME = [" + ", ".join(curve) + "]")
	lines.append("")
	lines.append("what the farmer did, minute by minute (the four longest things, money and load at the end of it):")
	lines.append_array(_did_log)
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
