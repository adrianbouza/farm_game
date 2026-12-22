class_name Field
extends Node3D
## Play-test 4: one block of the farmland (play-test 14: 2 x 2 big cells, was
## 3 x 3 small ones: nine of everything was tedious). Every cell goes round
## the same small cycle, whatever is planted in it:
##   1. dig it,
##   2. add scraps (one a cell),
##   3. plant seeds (play-test 19: one bag sows the block's four cells, see
##      `sow`).
## Play-test 21: the farmer works a block as one, standing anywhere in it: the
## cells are dug one after another, then take the scraps carried, then the
## seed, a moment each (Config.DIG_TIME, SPREAD_TIME, SOW_TIME); nobody goes
## from cell to cell any more (see Player._tend). Once a bag is opened the
## block is sown whether the farmer stays or not (`_finish_sowing`).
## The crop then grows, is harvested and grows back a few times
## (Config.CELL_HARVESTS plus the Hardy Seeds upgrade) before the cell is
## worn out and goes back to wild ground. Any crop can grow in any cell.
## The farm starts with Block1; the others are bought at their own pad.
## Play-test 8: every block grows one crop, set by the generator (`crop`), shown
## on its sign from the start; the first packet no longer decides it.
## Play-test 11: a block's soil is improved level by level (its card's button):
## every level gives more harvests per planting, and at the top level the
## crops regrow on their own, never wearing the cell out.

enum { WILD, DUG, FED, GROWING, RIPE }

## Play-test 14: cells per side, and their pitch (m). A cell is 1.5 m across
## and gives YIELD items a harvest, so a block still yields about as much (8
## items, was 9).
const GRID := 2
## A big cell grows a small cluster of plants (one plant looked lost in it),
## each a little bigger than before.
const PLANT_SCALE := 1.1
const CLUSTER: Array[Vector3] = [Vector3(-0.3, 0, -0.2), Vector3(0.32, 0, -0.1), Vector3(-0.02, 0, 0.32)]
const PITCH := 1.5
const YIELD := 2
## The block's planted square, in metres (what other code calls its size).
const SIZE := GRID * PITCH
# (Play-test 22: darker, as the grass and the earth round them are.)
const COL_BASE := Color("a98c62")
const COL_WILD := Color("88a857")
const COL_WILD_D := Color("6f9146")
const COL_DUG := Color("8b5c36")
const COL_FED := Color("4e3220")
const COL_EDGE := Color("6b5035")
## Play-test 8: height of the crop's picture on the block's sign (was 0.44 m).
const SIGN_ICON := 0.78
## Play-test 11: soil levels. Extra harvests per planting at each level (the
## last level: the crops regrow for ever), and the price of each level.
const SOIL_BONUS := [0, 2, 5, 10]
const SOIL_MAX := 4
const SOIL_COSTS := [150, 600, 2500, 10000]
## A cell that regrows for ever counts this many harvests left (never lowered).
const FOREVER := 99

## Display number of the block (1-10).
@export var block: int = 1
## The cells of a new farm ([state, crop, harvests left] each); a save's own
## cells replace them.
@export var start_cells: Array = []
## Play-test 8: the one crop this block grows (&"" = any, the first packet sets it).
@export var crop: StringName = &""

var last_harvest_position: Vector3 = Vector3.ZERO

var _state: PackedByteArray = PackedByteArray()
var _crop: Array[StringName] = []          # what grows (or last grew) in the cell
var _left: PackedByteArray = PackedByteArray()   # harvests left before the cell is worn out
var _timers: PackedFloat32Array = PackedFloat32Array()
var _totals: PackedFloat32Array = PackedFloat32Array()
var _golden: PackedByteArray = PackedByteArray()
var _yaws: PackedFloat32Array = PackedFloat32Array()
## Digging progress of each wild cell (seconds stood on it).
var _dig: PackedFloat32Array = PackedFloat32Array()
var _soil: Array[MultiMeshInstance3D] = [] # by state: wild, dug, fed (growing and ripe use fed)
var _plants: Dictionary = {}               # crop id -> [sprout, ripe, golden] MultiMeshInstance3D
## What each cell shows: the crop and 0 sprout, 1 ripe, 2 golden (NO_PLANT: nothing),
## and how its plants stand. A crop's mesh holds only the cells that show it,
## packed at the front, and is hidden when none does (review of December 2026:
## every block used to send all fifteen meshes to the GPU, shrunk to nothing).
const NO_PLANT := 255
var _shown_crop: Array[StringName] = []
var _shown: PackedByteArray = PackedByteArray()
var _bases: Array[Basis] = []
var _ripe_count: int = 0
var _sign: Node3D
var _sign_icon: Sprite3D
var _sign_crop: StringName = &"-"


func _ready() -> void:
	add_to_group("fields")
	add_to_group("item_sources")
	add_to_group("producers")
	var n := cell_count()
	_state.resize(n)
	_left.resize(n)
	_timers.resize(n)
	_totals.resize(n)
	_golden.resize(n)
	_yaws.resize(n)
	_dig.resize(n)
	_crop.resize(n)
	for i in n:
		_crop[i] = &""
		_yaws[i] = randf_range(-0.35, 0.35)
		_totals[i] = 1.0
	_load_state()
	_build_visuals()
	for i in n:
		_update_cell(i)
	_update_sign()
	Tappable.attach(self, Vector3(SIZE + 0.4, 1.0, SIZE + 0.4), _info)


# ---------------------------------------------------------------- cells
func cell_count() -> int:
	return GRID * GRID


func cell_position(i: int) -> Vector3:
	var c := i % GRID
	@warning_ignore("integer_division")
	var r := i / GRID
	return Vector3((c - (GRID - 1) * 0.5) * PITCH, 0.08, (r - (GRID - 1) * 0.5) * PITCH)


## The cell under a world point (-1 if the point is not on this block).
func cell_at(world_pos: Vector3) -> int:
	var p := to_local(world_pos)
	var c := int(floor(p.x / PITCH + GRID * 0.5))
	var r := int(floor(p.z / PITCH + GRID * 0.5))
	if c < 0 or r < 0 or c >= GRID or r >= GRID:
		return -1
	return r * GRID + c


func cell_state(i: int) -> int:
	return _state[i]


## The crop growing in a cell, or the last one that grew there (&"" if none).
func cell_crop(i: int) -> StringName:
	return _crop[i]


func harvests_left(i: int) -> int:
	return _left[i]


func count_state(s: int) -> int:
	var n := 0
	for v in _state:
		n += 1 if v == s else 0
	return n


## Harvests from one planting (on unimproved soil).
static func harvests_per_planting() -> int:
	return Config.CELL_HARVESTS + int(GameState.get_stat("hardy_seeds"))


# ---------------------------------------------------------------- soil (play-test 11)
func soil_level() -> int:
	return clampi(int(state().get("soil", 0)), 0, SOIL_MAX)


## True once the soil is at its top level: crops regrow on their own.
func regrows() -> bool:
	return soil_level() >= SOIL_MAX


## Harvests from one planting on this block.
func harvests_here() -> int:
	if regrows():
		return FOREVER
	return harvests_per_planting() + int(SOIL_BONUS[soil_level()])


## The price of the next soil level (0 at the top). Later blocks cost a little more.
func soil_cost() -> int:
	var lvl := soil_level()
	if lvl >= SOIL_MAX:
		return 0
	return GameState.round_sig(int(SOIL_COSTS[lvl] * (1.0 + 0.15 * (block - 1))), 2)


func can_improve_soil() -> bool:
	return soil_level() < SOIL_MAX and GameState.money >= soil_cost()


## Buys the next soil level. Crops already in the ground get the extra harvests too.
func improve_soil() -> bool:
	if not can_improve_soil():
		return false
	var before := harvests_here()
	GameState.add_money(-soil_cost())
	state()["soil"] = soil_level() + 1
	var after := harvests_here()
	for i in cell_count():
		if _state[i] >= GROWING:
			_left[i] = FOREVER if after == FOREVER else mini(FOREVER - 1, _left[i] + after - before)
	_save_state()
	_update_sign()
	GameState.bump("soil_improved")
	AudioManager.play("kaching", 1.1, -4.0)
	Fx.sparkle(global_position + Vector3(0, 0.4, 0))
	EventBus.level_up.emit(global_position, tr("Crops regrow on their own!") if regrows() else tr("Richer soil: %d harvests per planting") % after)
	SaveManager.save_game()
	return true


## The crop a seed packet item grows (&"" if `id` is not a packet).
static func crop_of_seed(id: StringName) -> StringName:
	var s := String(id)
	return StringName(s.trim_prefix("seed_")) if s.begins_with("seed_") else &""


static func seed_of(crop_id: StringName) -> StringName:
	return StringName("seed_" + String(crop_id))


## Price of the n-th extra tile of a v4/v5 field (used by old save migrations).
static func tile_price(first_cost: int, growth: float, bought: int) -> int:
	var v := first_cost * pow(growth, bought)
	return GameState.round_sig(v, 2) if v >= 100.0 else int(round(v))


# ---------------------------------------------------------------- the cycle
## Digs a little: `seconds` of work on a wild cell. True when it is dug.
func dig(i: int, seconds: float = INF) -> bool:
	if _state[i] != WILD:
		return false
	_dig[i] += seconds
	if _dig[i] < Config.DIG_TIME:
		return false
	_dig[i] = 0.0
	_state[i] = DUG
	GameState.bump("dug")
	Fx.dust(to_global(cell_position(i)))
	_changed(i)
	return true


func compost(i: int) -> bool:
	if _state[i] != DUG:
		return false
	_state[i] = FED
	GameState.bump("composted")
	_changed(i)
	# (play-test 19: the bag opened on this block still has seed for it)
	use_seed(i)
	return true


# ---------------------------------------------------------------- seed bags (play-test 19)
## One bag of seed sows a whole block (its GRID x GRID cells). Opened on a
## block, it plants every composted cell at once; the seed that is left stays
## with the block and plants its other cells as soon as they are composted,
## so a bag is never spent on one cell. The seed left is saved with the block.
const BAG_CELLS := GRID * GRID


## Cells the seed left on this block still plants.
func seed_left() -> int:
	return clampi(int(state().get("seed", 0)), 0, BAG_CELLS)


## The crop of the seed left on this block (&"" if none).
func seed_crop() -> StringName:
	return StringName(String(state().get("seed_crop", ""))) if seed_left() > 0 else &""


## True if a bag of `crop_id` would be of use here now: the block takes that
## crop, has a composted cell and no seed left of its own.
func wants_bag(crop_id: StringName) -> bool:
	return GameState.crops.has(crop_id) and accepts(crop_id) and seed_left() == 0 and count_state(FED) > 0


## Play-test 21: opens a bag of `crop_id` on the block without planting
## anything yet (the farmer then sows the cells one by one, `use_seed`).
## False if the bag is of no use here; it is then not opened.
func open_bag(crop_id: StringName) -> bool:
	if not wants_bag(crop_id):
		return false
	state()["seed"] = BAG_CELLS
	state()["seed_crop"] = String(crop_id)
	_sow_idle = 0.0
	return true


## Opens a bag of `crop_id` on the block. Returns the cells planted at once
## (-1 if the bag is of no use here; it is then not opened).
func sow(crop_id: StringName) -> int:
	if not open_bag(crop_id):
		return -1
	var n := 0
	for i in cell_count():
		if use_seed(i):
			n += 1
	return n


## Plants a composted cell from the seed left on the block. (Seed the block
## no longer takes is thrown away, so it never stands in a new bag's way.)
func use_seed(i: int) -> bool:
	var left := seed_left()
	if left <= 0 or _state[i] != FED:
		return false
	if not plant(i, seed_crop()):
		state()["seed"] = 0
		return false
	state()["seed"] = left - 1
	_sow_idle = 0.0
	return true


## Play-test 5: a block grows one crop. The first packet planted in it sets the
## crop; the block then takes only that seed until none of its cells grows
## anything (&"" = free, any seed goes).
func block_crop() -> StringName:
	if crop != &"":
		return crop
	for i in _state.size():
		if _state[i] >= GROWING:
			return _crop[i]
	return &""


func accepts(crop_id: StringName) -> bool:
	var c := block_crop()
	return c == &"" or c == crop_id


## What a gardener plants in a cell: the block's crop, or what grew there last.
func wanted_crop(i: int) -> StringName:
	var c := block_crop()
	return c if c != &"" else _crop[i]


func plant(i: int, crop_id: StringName) -> bool:
	if _state[i] != FED or not GameState.crops.has(crop_id) or not accepts(crop_id):
		return false
	_state[i] = GROWING
	_crop[i] = crop_id
	_left[i] = harvests_here()
	_start_growing(i)
	GameState.bump("planted")
	GameState.bump("planted_" + String(crop_id))
	_changed(i)
	return true


func _start_growing(i: int) -> void:
	var crop: CropData = GameState.crops[_crop[i]]
	var grow := crop.grow_time_s * GameState.get_stat("grow_time_mult")
	_timers[i] = grow
	_totals[i] = grow
	_golden[i] = 0


## Finishes a growing cell's timer at once (tests and the debug overlay).
func ripen_now(i: int) -> void:
	if _state[i] == GROWING:
		_timers[i] = 0.0001


## Harvests one ripe cell within `radius` of `world_pos` (only `only` if given).
## Returns the item picked (&"" if none); it flies from last_harvest_position.
func harvest_near(world_pos: Vector3, radius: float, only: StringName = &"") -> StringName:
	var i := _nearest_ripe_index(world_pos, radius, only)
	if i == -1:
		return &""
	return _harvest(i)


## One ripe cell of `id` anywhere on the block (farmhands).
func take_ripe(id: StringName = &"") -> StringName:
	return harvest_near(global_position, 9999.0, id)


func _harvest(i: int) -> StringName:
	var crop: CropData = GameState.crops[_crop[i]]
	var id := crop.item.id
	_ripe_count -= 1
	last_harvest_position = to_global(cell_position(i) + Vector3(0, 0.3, 0))
	if _golden[i] == 1:
		# A golden crop is worth 10x: the item plus the difference in cash.
		GameState.bump("golden")
		var bonus := GameState.price_of(id) * (Config.GOLDEN_VALUE_MULT - 1) * YIELD
		GameState.add_money(bonus)
		Fx.float_text("Golden! +%s" % GameState.format_money(bonus), last_harvest_position + Vector3(0, 1.4, 0), Color("ffe066"))
		Fx.sparkle(last_harvest_position)
		AudioManager.play("kaching", 1.4, -8.0)
	if not regrows():
		_left[i] = maxi(0, _left[i] - 1)
	if _left[i] > 0:
		_state[i] = GROWING
		_start_growing(i)
	else:
		# Worn out: back to wild ground. The crop is remembered (gardeners
		# replant it).
		_state[i] = WILD
		_golden[i] = 0
	for k in YIELD:
		GameState.record_production(id)
	_changed(i)
	return id


func _changed(i: int) -> void:
	_update_cell(i)
	_update_sign()
	_save_state()


## The stake at the block's corner shows what the block grows.
func _update_sign() -> void:
	var c := block_crop()
	if c == _sign_crop:
		return
	_sign_crop = c
	if _sign == null:
		return
	_sign.visible = c != &""
	if c != &"":
		var tex := UiKit.item_icon(_item_of_crop(c))
		_sign_icon.texture = tex
		if tex != null:
			_sign_icon.pixel_size = SIGN_ICON / tex.get_height()


func _item_of_crop(c: StringName) -> StringName:
	var crop: CropData = GameState.crops.get(c)
	return crop.item.id if crop != null else &""


# ---------------------------------------------------------------- ripe crops
func has_ripe(id: StringName = &"") -> bool:
	return ripe_count(id) > 0


func ripe_count(id: StringName = &"") -> int:
	if id == &"":
		return _ripe_count
	var n := 0
	for i in _state.size():
		if _state[i] == RIPE and _item_of(i) == id:
			n += 1
	return n


func _item_of(i: int) -> StringName:
	var crop: CropData = GameState.crops.get(_crop[i])
	return crop.item.id if crop != null else &""


func _nearest_ripe_index(world_pos: Vector3, radius: float, only: StringName = &"") -> int:
	if _ripe_count <= 0:
		return -1
	var local := to_local(world_pos)
	var best := -1
	# (play-test 14: radii are in cells, a cell being PITCH metres)
	var best_d := radius * radius * PITCH * PITCH
	for i in _state.size():
		if _state[i] != RIPE or (only != &"" and _item_of(i) != only):
			continue
		var tp := cell_position(i)
		var d := Vector2(tp.x - local.x, tp.z - local.z).length_squared()
		if d <= best_d:
			best_d = d
			best = i
	return best


## World position of the closest ripe cell (of `id`; the block centre if none).
func nearest_ripe(world_pos: Vector3, id: StringName = &"") -> Vector3:
	var i := _nearest_ripe_index(world_pos, 9999.0, id)
	if i == -1:
		return global_position
	var p := to_global(cell_position(i))
	p.y = 0.0
	return p


## Items this block grows right now.
func produced_items() -> Array:
	var out: Array = []
	for i in _state.size():
		if _state[i] >= GROWING:
			var id := _item_of(i)
			if not out.has(id):
				out.append(id)
	return out


## Play-test 4: the item of the block's first crop (cards, older callers).
func item_id() -> StringName:
	var items := produced_items()
	return items[0] if not items.is_empty() else &""


# ---------------------------------------------------------------- every block
## The bought blocks (visible), Block1 first.
static func owned(tree: SceneTree) -> Array[Field]:
	var out: Array[Field] = []
	for f: Field in tree.get_nodes_in_group("fields"):
		if f.is_visible_in_tree():
			out.append(f)
	out.sort_custom(func(a: Field, b: Field) -> bool: return a.block < b.block)
	return out


## Play-test 21: the cell in state `s` nearest to a world point (-1 if the
## block has none): the one the farmer standing in the block works next.
func nearest_in_state(s: int, world_pos: Vector3) -> int:
	var best := -1
	var best_d := INF
	for i in _state.size():
		if _state[i] != s:
			continue
		var d := to_global(cell_position(i)).distance_squared_to(world_pos)
		if d < best_d:
			best_d = d
			best = i
	return best


## The owned block a world point is on (null if none).
static func block_under(tree: SceneTree, world_pos: Vector3) -> Field:
	var hit := cell_under(tree, world_pos)
	return null if hit.is_empty() else hit[0] as Field


## The owned block and cell under a world point ([] if none).
static func cell_under(tree: SceneTree, world_pos: Vector3) -> Array:
	for f in owned(tree):
		var i := f.cell_at(world_pos)
		if i != -1:
			return [f, i]
	return []


## The owned block with the ripe `id` closest to `world_pos` (null if none).
static func nearest_with_ripe(tree: SceneTree, id: StringName, world_pos: Vector3) -> Field:
	var best: Field = null
	var best_d := INF
	for f in owned(tree):
		if not f.has_ripe(id):
			continue
		var d := f.nearest_ripe(world_pos, id).distance_squared_to(world_pos)
		if d < best_d:
			best_d = d
			best = f
	return best


## How many scraps the farmer could still use: one per owned cell that is
## wild or dug (composted, growing and ripe cells need none).
static func scraps_needed(tree: SceneTree) -> int:
	var n := 0
	for f in owned(tree):
		n += f.count_state(WILD) + f.count_state(DUG)
	return n


static func any_ripe(tree: SceneTree, id: StringName) -> bool:
	return nearest_with_ripe(tree, id, Vector3.ZERO) != null


## A cell a gardener can work on: [block, cell] (worn out wild cells that grew
## something, dug or composted cells), nearest first; [] if none.
static func needs_gardener(tree: SceneTree, world_pos: Vector3, taken: Array = []) -> Array:
	var best: Array = []
	var best_d := INF
	for f in owned(tree):
		for i in f.cell_count():
			var s := f.cell_state(i)
			var wanted := (s == WILD and f.cell_crop(i) != &"") or s == DUG or (s == FED and f.cell_crop(i) != &"")
			if not wanted or taken.has([f, i]):
				continue
			var d := f.to_global(f.cell_position(i)).distance_squared_to(world_pos)
			if d < best_d:
				best_d = d
				best = [f, i]
	return best


# ---------------------------------------------------------------- saving
func state() -> Dictionary:
	return GameState.field_state(String(name))


## Saved as {"cells": [[state, crop, harvests left], ...]}. Growth timers are
## not saved: a growing crop is ripe after a load.
func _load_state() -> void:
	var cells: Array = state().get("cells", start_cells)
	if cells.size() == 9 and cell_count() == 4:
		cells = from_nine(cells)
	for i in mini(cells.size(), cell_count()):
		var c: Array = cells[i] if cells[i] is Array else []
		if c.size() < 3:
			continue
		var s := clampi(int(c[0]), WILD, RIPE)
		var crop_id := StringName(String(c[1]))
		if crop_id != &"" and not GameState.crops.has(crop_id):
			crop_id = &""
		if s >= GROWING and crop_id == &"":
			s = FED
		_state[i] = RIPE if s >= GROWING else s
		_crop[i] = crop_id
		_left[i] = clampi(int(c[2]), 0, 99)
		if _state[i] == RIPE:
			_left[i] = maxi(1, _left[i])
			_timers[i] = 0.0
	_ripe_count = count_state(RIPE)


## Play-test 14: a block saved as 3 x 3 small cells becomes 2 x 2 big ones.
## Each big cell takes the most advanced of the small cells in its quarter
## (the middle row and column go with the first quarter).
static func from_nine(cells: Array) -> Array:
	var out: Array = []
	for i in 4:
		out.append([WILD, "", 0])
	for k in 9:
		var c: Array = cells[k] if cells[k] is Array and (cells[k] as Array).size() >= 3 else [WILD, "", 0]
		@warning_ignore("integer_division")
		var q := ((k / 3) * 2 / 3) * 2 + ((k % 3) * 2 / 3)
		if int(c[0]) > int(out[q][0]):
			out[q] = [int(c[0]), String(c[1]), int(c[2])]
	return out


func _save_state() -> void:
	var cells: Array = []
	for i in cell_count():
		cells.append([int(_state[i]), String(_crop[i]), int(_left[i])])
	state()["cells"] = cells


## Play-test 21: seconds since a cell of this block was last sown. An opened
## bag is cast: if the farmer walks off before every composted cell is sown,
## the block sows the rest by itself, a little slower (SELF_SOW x SOW_TIME a
## cell), so no block is ever left half sown with nothing to show for it.
const SELF_SOW := 1.6
var _sow_idle: float = 0.0


func _finish_sowing(delta: float) -> void:
	if seed_left() <= 0:
		return
	var i := _state.find(FED)
	if i == -1:
		return
	_sow_idle += delta
	if _sow_idle >= Config.SOW_TIME * SELF_SOW and use_seed(i):
		Fx.dust(to_global(cell_position(i)))


# ---------------------------------------------------------------- growing
func _process(delta: float) -> void:
	_finish_sowing(delta)
	for i in _state.size():
		if _state[i] != GROWING:
			continue
		_timers[i] -= delta
		if _timers[i] <= 0.0:
			_timers[i] = 0.0
			_state[i] = RIPE
			_golden[i] = 1 if randf() < GameState.get_stat("golden_chance") else 0
			_ripe_count += 1
			_update_cell(i)
			_sparkle(i)
		elif _plant_growing(i):
			_update_cell(i)


## True while the crop is past its sprout phase (it then grows visibly).
func _plant_growing(i: int) -> bool:
	return 1.0 - _timers[i] / maxf(_totals[i], 0.01) >= Config.SPROUT_PHASE


func _sparkle(i: int) -> void:
	var p := GameState.player()
	var pos := to_global(cell_position(i) + Vector3(0, 0.5, 0))
	if p != null and p.global_position.distance_to(pos) < 14.0:
		Fx.sparkle(pos)


# ---------------------------------------------------------------- looks
func _build_visuals() -> void:
	var K := MeshKit
	var w := SIZE + 0.4
	add_child(K.instance([K.box(Vector3(w, 0.05, w), Vector3(0, 0.025, 0), COL_BASE),
		K.box(Vector3(w, 0.1, 0.1), Vector3(0, 0.05, -w * 0.5), COL_EDGE), K.box(Vector3(w, 0.1, 0.1), Vector3(0, 0.05, w * 0.5), COL_EDGE),
		K.box(Vector3(0.1, 0.1, w), Vector3(-w * 0.5, 0.05, 0), COL_EDGE), K.box(Vector3(0.1, 0.1, w), Vector3(w * 0.5, 0.05, 0), COL_EDGE)],
		"farm_block_base"))
	# The crop stake, at the corner nearest the camera.
	# Play-test 8: a bigger board (the crop was hard to make out).
	_sign = K.instance([K.box(Vector3(0.09, 1.0, 0.09), Vector3(0, 0.5, 0), Color("8a6238")),
		K.box(Vector3(1.0, 0.86, 0.07), Vector3(0, 1.22, 0), Color("f3e6c4")),
		K.box(Vector3(1.1, 0.08, 0.09), Vector3(0, 1.69, 0), Color("8a6238"))], "farm_block_stake_v8")
	_sign.position = Vector3(w * 0.5 - 0.1, 0, w * 0.5 + 0.12)
	_sign.rotation.y = deg_to_rad(45.0)       # towards the camera
	_sign_icon = UiKit.sprite3d(null, SIGN_ICON)
	_sign_icon.no_depth_test = false
	# Play-test 9: painted flat on the board. Turned towards the camera, its top
	# leaned back into the board and was cut off.
	_sign_icon.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_sign_icon.double_sided = false
	_sign_icon.position = Vector3(0, 1.22, 0.045)
	_sign.add_child(_sign_icon)
	_sign.visible = false
	add_child(_sign)
	# Wild ground: grass with a few tufts. Dug: light soil in furrows.
	# Composted: dark soil with specks of scraps.
	var wild: Array = [K.box(Vector3(0.9, 0.06, 0.9), Vector3(0, 0.03, 0), COL_WILD)]
	for t: Vector3 in [Vector3(-0.22, 0, -0.18), Vector3(0.2, 0, 0.12), Vector3(-0.05, 0, 0.26)]:
		wild.append(K.box(Vector3(0.08, 0.14, 0.04), t + Vector3(0, 0.1, 0), COL_WILD_D, Vector3(0, 0, 12)))
		wild.append(K.box(Vector3(0.08, 0.12, 0.04), t + Vector3(0.05, 0.09, 0), COL_WILD_D, Vector3(0, 0, -14)))
	var dug: Array = [K.box(Vector3(0.9, 0.07, 0.9), Vector3(0, 0.035, 0), COL_DUG)]
	for z: float in [-0.28, 0.0, 0.28]:
		dug.append(K.box(Vector3(0.84, 0.05, 0.12), Vector3(0, 0.08, z), COL_DUG.lightened(0.12)))
	var fed: Array = [K.box(Vector3(0.9, 0.08, 0.9), Vector3(0, 0.04, 0), COL_FED)]
	for s: Vector3 in [Vector3(-0.25, 0, -0.2), Vector3(0.18, 0, -0.26), Vector3(0.26, 0, 0.15), Vector3(-0.12, 0, 0.24), Vector3(0.02, 0, 0.0)]:
		fed.append(K.box(Vector3(0.09, 0.03, 0.07), s + Vector3(0, 0.09, 0), Color("a3b55a") if int(s.x * 100) % 2 == 0 else Color("c98a4a")))
	var looks := [[wild, "farm_cell_wild"], [dug, "farm_cell_dug"], [fed, "farm_cell_fed"]]
	for look: Array in looks:
		_soil.append(_multimesh(K.build(look[0], look[1]), "toon", false))
	_shown.resize(cell_count())
	_shown.fill(NO_PLANT)
	_shown_crop.resize(cell_count())
	_bases.resize(cell_count())
	for crop: CropData in GameState.crops.values():
		var ripe := _scene_mesh(crop.ripe_scene)
		var n := CLUSTER.size()
		_plants[crop.id] = [_multimesh(_scene_mesh(crop.sprout_scene), "toon", true, n),
			_multimesh(ripe, "sway", true, n), _multimesh(ripe, "gold", true, n)]


func _multimesh(mesh: Mesh, material: String, shadow: bool, per_cell: int = 1) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = cell_count() * per_cell
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = MeshKit.material(material)
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false          # until a cell shows it
	add_child(mmi)
	return mmi


func _update_cell(i: int) -> void:
	var pos := cell_position(i)
	var ground := Vector3(pos.x, 0.0, pos.z)
	var hidden := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), ground + Vector3(0, -1, 0))
	var s := _state[i]
	var soil := mini(s, FED)
	for k in _soil.size():
		_soil[k].multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(PITCH, 1.0, PITCH)), ground) if k == soil else hidden)
		var used := false
		for c in _state.size():
			used = used or mini(_state[c], FED) == k
		_soil[k].visible = used
	var show := NO_PLANT     # 0 sprout, 1 ripe, 2 golden
	var basis := Basis(Vector3.UP, _yaws[i]).scaled(Vector3.ONE * PLANT_SCALE)
	if s == RIPE:
		show = 2 if _golden[i] == 1 else 1
	elif s == GROWING:
		if _plant_growing(i):
			show = 1
			var t := 1.0 - _timers[i] / maxf(_totals[i], 0.01)
			var k := clampf((t - Config.SPROUT_PHASE) / (1.0 - Config.SPROUT_PHASE), 0.0, 1.0)
			basis = basis.scaled(Vector3.ONE * lerpf(0.3, 1.0, k))
		else:
			show = 0
	if show != NO_PLANT and not _plants.has(_crop[i]):
		show = NO_PLANT
	var was := _shown[i]
	var was_crop := _shown_crop[i]
	_shown[i] = show
	_shown_crop[i] = _crop[i]
	_bases[i] = basis
	if was != NO_PLANT and (was != show or was_crop != _crop[i]):
		_pack_plants(was_crop, was)
	if show != NO_PLANT:
		_pack_plants(_crop[i], show)


## Lays out one crop's mesh (sprout, ripe or golden): the cells that show it,
## at the front of the MultiMesh; the rest is not drawn.
func _pack_plants(crop_id: StringName, look: int) -> void:
	var mmi: MultiMeshInstance3D = (_plants[crop_id] as Array)[look]
	var mm := mmi.multimesh
	var n := CLUSTER.size()
	var slot := 0
	for i in _shown.size():
		if _shown[i] != look or _shown_crop[i] != crop_id:
			continue
		var pos := cell_position(i)
		for j in n:
			mm.set_instance_transform(slot * n + j, Transform3D(_bases[i].rotated(Vector3.UP, j * 2.1), pos + CLUSTER[j]))
		slot += 1
	mm.visible_instance_count = slot * n
	mmi.visible = slot > 0


## Plants drawn for a crop's look (0 sprout, 1 ripe, 2 golden): tests and tools.
func plants_drawn(crop_id: StringName, look: int) -> int:
	if not _plants.has(crop_id):
		return 0
	var mmi: MultiMeshInstance3D = (_plants[crop_id] as Array)[look]
	return mmi.multimesh.visible_instance_count if mmi.visible else 0


static func _scene_mesh(scene: PackedScene) -> Mesh:
	if scene == null:
		return null
	var inst := scene.instantiate()
	if inst.has_method("build"):
		inst.call("build")
	var mesh: Mesh = null
	if inst is MeshInstance3D:
		mesh = (inst as MeshInstance3D).mesh
	else:
		var found := inst.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			mesh = (found[0] as MeshInstance3D).mesh
	inst.free()
	return mesh


# ---------------------------------------------------------------- card
func _info() -> Dictionary:
	var rows_out: Array = []
	var by_crop := {}
	for i in cell_count():
		if _state[i] >= GROWING:
			by_crop[_item_of(i)] = int(by_crop.get(_item_of(i), 0)) + 1
	for id: StringName in by_crop:
		rows_out.append(Tappable.row(Tappable.item_name(id), "%d cells" % by_crop[id]))
	rows_out.append(Tappable.row("Ripe now", "%d / %d" % [_ripe_count, cell_count()]))
	var wild := count_state(WILD)
	var dug := count_state(DUG)
	var fed := count_state(FED)
	if wild > 0:
		rows_out.append(Tappable.row("To dig", "%d" % wild))
	if dug > 0:
		rows_out.append(Tappable.row("Need scraps", "%d" % dug))
	if fed > 0:
		rows_out.append(Tappable.row("Ready to plant", "%d" % fed))
	if seed_left() > 0:
		rows_out.append(Tappable.row("Seed left", "for %d cells" % seed_left()))
	var lvl := soil_level()
	rows_out.append(Tappable.row("Soil level", "%d/%d" % [lvl, SOIL_MAX]))
	rows_out.append(Tappable.row("Harvests per planting", tr("For ever") if regrows() else "%d" % harvests_here()))
	var buttons: Array = []
	if lvl < SOIL_MAX:
		var next := harvests_per_planting() + int(SOIL_BONUS[lvl + 1]) if lvl + 1 < SOIL_MAX else FOREVER
		rows_out.append(Tappable.row("Next level", tr("Crops regrow on their own") if next == FOREVER else tr("%d harvests per planting") % next))
		buttons.append({"text": tr("Improve soil: %s") % GameState.format_money(soil_cost()), "action": improve_soil, "disabled": not can_improve_soil()})
	rows_out.append(Tappable.row("Helpers", Tappable.helpers_for(self)))
	var how := "Crops here regrow on their own: a planted cell never needs digging again." if regrows() else \
		"Crops grow back %d times before the cell needs digging again. Improve the soil for more harvests, and at the top level the crops regrow on their own." % harvests_here()
	return {"title": "Farm Block %d" % block, "icon": UiKit.item_icon(&"seed_carrot"),
		"description": tr("Stand in the block to dig it, come back with four scraps, then with a seed bag: one bag sows the whole block. A block grows the crop on its sign.") + " " + tr(how),
		"rows": rows_out, "buttons": buttons}


## A block has no basket: helpers carry the harvest straight to where it is used.
func get_source_container(_id: StringName) -> ItemContainer:
	return null


func get_dest_container(_id: StringName) -> ItemContainer:
	return null
