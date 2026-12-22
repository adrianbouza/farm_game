extends Node
## Money, unlocks, upgrade levels, container contents and the data tables.

# ---------------------------------------------------------------- saved state
## v5: the whole game is this one world.
const WORLD_PATH := "res://worlds/green_valley/world.tres"

var money: int = 0
var unlocked: Dictionary = {}            # id (String) -> true
var partial_payments: Dictionary = {}    # id -> dollars already paid
var material_progress: Dictionary = {}   # id -> {item_id: count delivered}
var upgrades: Dictionary = {}            # id -> level
var helper_levels: Dictionary = {}       # helper node name -> level (1 when missing)
var shelf_levels: Dictionary = {}        # play-test 19: product id -> how much bigger its shelf is (0 when missing)
## Play-test 20: what has been paid towards the next level of an upgrade:
## id -> {"money": dollars, "mats": {item id: count}} (gone when the level is bought).
var upgrade_progress: Dictionary = {}
var cash_pad_value: int = 0
var income_history: Array = []           # automated income per INCOME_BUCKET
var settings: Dictionary = {}
var saved_containers: Dictionary = {}    # container id -> {item_id: count}
# ---- v2
var hearts: int = 0
## v5 (Section 4): the hidden Busy level of this farm, 1 (gentle) to 5 (hectic).
var busy_level: int = 2
var partial_hearts: Dictionary = {}      # unlock id -> hearts already paid
## Play-test 23 ("mover marcos"): parcel id -> how many times its boundary
## stone was pushed into it, and the seconds until the next push (Land).
var marcos: Dictionary = {}
var marco_wait: float = 0.0
## Tests: a new farm owns every parcel (what they were written for); the
## tests of the land itself turn it off.
var land_all: bool = false
var restoration: Dictionary = {}         # id -> {"stage", "money", "hearts", "mats": {item: n}}
var pens: Dictionary = {}                # pen id -> {"buckets": [...], "heart_t": seconds}
var orders: Dictionary = {}              # vehicle id -> {"state", "t", "items", "loaded"}
var goals_done: Dictionary = {}          # goal id -> true
var production: Dictionary = {}          # item id -> counts per PRODUCTION_BUCKET (rolling)
var produced_total: Dictionary = {}      # item id -> lifetime count
var counters: Dictionary = {}            # misc lifetime counters ("orders_pickup", ...)
var bay_cash: Dictionary = {}            # cash pad key -> dollars waiting
var flags: Dictionary = {}               # one-time events ("welcome_gift", ...)
# ---- v4
var fields: Dictionary = {}              # Field node name -> {"tiles": [tile index], "paid": dollars, "mats": {item: n}}
var sold_total: Dictionary = {}          # item id -> lifetime units sold (product stars)
# ---- play-test 3
var happiness: int = 0                   # points on the happiness bar (0 .. Config.HAPPY_BAR_POINTS - 1)

# ---------------------------------------------------------------- runtime
var joystick_vector: Vector2 = Vector2.ZERO
var pending_offline_earnings: int = 0
var pending_offline_capped: bool = false      # play-test 8: the Night Shift cap was reached
var pending_offline_seconds: float = 0.0
## Seconds since the save was written (uncapped); consumed by vehicle cooldowns.
var offline_elapsed: float = 0.0
## Temporary boosts (lucky parcel, harvest combo): multiplier and seconds left.
var boosts: Dictionary = {}              # "price" | "speed" -> {"mult": float, "left": float}
## Seconds of rush hour left (0 = none). Set by RushHour.
var rush_left: float = 0.0

# ---------------------------------------------------------------- data tables
var items: Dictionary = {}
var crops: Dictionary = {}
var recipes: Dictionary = {}
var unlocks: Dictionary = {}
var unlock_order: Array[UnlockData] = []
var stage_order: Array[UnlockData] = []   # v5: unlocks that are building stages
var upgrade_defs: Dictionary = {}
var upgrade_order: Array[UpgradeData] = []
var animals: Dictionary = {}
var resource_nodes: Dictionary = {}
var restorations: Dictionary = {}
var restoration_order: Array[RestorationData] = []
var vehicles: Dictionary = {}
var goals: Array[GoalData] = []
## The world whose tables are loaded (see load_world).
var world_data: WorldData

var _containers: Array = []
var _stat_cache: Dictionary = {}
var _bucket_time: float = 0.0
var _bucket_value: float = 0.0
var _prod_time: float = 0.0
var _recent_value: float = 0.0
var _recent_time: float = 0.0
var _recent_rate: float = 0.0


func _ready() -> void:
	for r in _load_dir("res://data/items"):
		items[r.id] = r
	load_world()
	EventBus.customer_left.connect(customer_mood)


## Loads the data tables of the game's one world, Green Valley (crops,
## recipes, unlock sequence...), and resets the saved state. v5: there is no
## other world to choose; the content just lives in its own folder.
func load_world() -> bool:
	var w := world_data
	if w == null:
		w = load(WORLD_PATH) as WorldData
	if w == null:
		push_error("The world data is missing: " + WORLD_PATH)
		return false
	if w != world_data:
		world_data = w
		var ach := get_node_or_null("/root/Achievements")
		if ach != null:
			ach.call("load_from", w)
		crops = {}
		recipes = {}
		unlocks = {}
		upgrade_defs = {}
		animals = {}
		resource_nodes = {}
		restorations = {}
		vehicles = {}
		for r in w.crops:
			crops[r.id] = r
		for r in w.recipes:
			recipes[r.id] = r
		unlock_order.assign(w.unlock_table)
		unlock_order.sort_custom(func(a, b): return a.order < b.order)
		stage_order.clear()
		for r in unlock_order:
			unlocks[r.id] = r
			if r.stage_group != &"":
				stage_order.append(r)
		upgrade_order.assign(w.upgrades)
		upgrade_order.sort_custom(func(a, b): return a.order < b.order)
		for r in upgrade_order:
			upgrade_defs[r.id] = r
		for r in w.animals:
			animals[r.id] = r
		for r in w.resource_nodes:
			resource_nodes[r.id] = r
		restoration_order.assign(w.restorations)
		restoration_order.sort_custom(func(a, b): return a.order < b.order)
		for r in restoration_order:
			restorations[r.id] = r
		for r in w.vehicles:
			vehicles[r.id] = r
		goals.assign(w.goals)
		goals.sort_custom(func(a, b): return a.order < b.order)
	reset_state()
	return true


## Colour of the current world's palette ("ground", "path", "water"...).
func palette(key: String, fallback: Color) -> Color:
	return world_data.color(key, fallback) if world_data != null else fallback


func starting_money() -> int:
	return world_data.starting_money if world_data != null else Config.STARTING_MONEY


func _load_dir(path: String) -> Array:
	var out: Array = []
	var dir := DirAccess.open(path)
	if dir == null:
		return out
	var names: Array = Array(dir.get_files())
	names.sort()
	var seen := {}
	for f in names:
		var n: String = String(f).trim_suffix(".remap")
		if not n.ends_with(".tres") or seen.has(n):
			continue
		seen[n] = true
		var r: Resource = load(path + "/" + n)
		if r != null:
			out.append(r)
	return out


## Fresh game. Pre-placed unlocks are owned from the start.
func reset_state() -> void:
	var tracker := get_node_or_null("/root/GoalTracker")
	if tracker != null:
		tracker.call("reset")
	money = starting_money()
	busy_level = 2
	unlocked = {}
	partial_payments = {}
	material_progress = {}
	upgrades = {}
	helper_levels = {}
	shelf_levels = {}
	upgrade_progress = {}
	cash_pad_value = 0
	income_history = []
	saved_containers = {}
	hearts = 0
	happiness = 0
	partial_hearts = {}
	marcos = {}
	marco_wait = 0.0
	restoration = {}
	pens = {}
	orders = {}
	goals_done = {}
	production = {}
	produced_total = {}
	counters = {}
	bay_cash = {}
	flags = {}
	fields = {}
	sold_total = {}
	boosts = {}
	rush_left = 0.0
	offline_elapsed = 0.0
	_prod_time = 0.0
	# Per-farm test options only; the real settings live in ProfileManager.
	settings = {"god_mode": false}
	pending_offline_earnings = 0
	pending_offline_seconds = 0.0
	_bucket_time = 0.0
	_bucket_value = 0.0
	_stat_cache.clear()
	_containers.clear()
	for u in unlock_order:
		if u.kind == &"preplaced" or (u.kind == &"land" and land_all):
			unlocked[String(u.id)] = true


func _process(delta: float) -> void:
	for key in boosts.keys():
		var b: Dictionary = boosts[key]
		b["left"] = float(b["left"]) - delta
		if float(b["left"]) <= 0.0:
			boosts.erase(key)
			_stat_cache.clear()
			EventBus.boost_changed.emit()
	_bucket_time += delta
	if _bucket_time >= Config.INCOME_BUCKET:
		_bucket_time -= Config.INCOME_BUCKET
		income_history.append(_bucket_value)
		_bucket_value = 0.0
		var max_buckets := int(Config.INCOME_WINDOW / Config.INCOME_BUCKET)
		while income_history.size() > max_buckets:
			income_history.pop_front()
	_tick_recent(delta)
	_prod_time += delta
	if _prod_time >= Config.PRODUCTION_BUCKET:
		_prod_time -= Config.PRODUCTION_BUCKET
		var keep := int(Config.PRODUCTION_WINDOW / Config.PRODUCTION_BUCKET)
		for key in production:
			var arr: Array = production[key]
			arr.append(0)
			while arr.size() > keep:
				arr.pop_front()


# ---------------------------------------------------------------- helpers
## The Main node of the running farm scene (or null in menus/tests).
func world() -> Node3D:
	return get_tree().get_first_node_in_group("main") as Node3D


func player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


static func format_money(v: int) -> String:
	if v < 1000:
		return "$%d" % v
	var units := ["K", "M", "B", "T"]
	var f := float(v)
	var i := -1
	while f >= 1000.0 and i < units.size() - 1:
		f /= 1000.0
		i += 1
	var s := "%.1f" % (floor(f * 10.0) / 10.0)
	if s.ends_with(".0"):
		s = s.left(-2)
	# v5 (10.2): "$1.2K" in English, "$1,2K" in the other five languages.
	return "$" + s.replace(".", LocaleFormat.FORMS[LocaleFormat.language()][1]) + units[i]


static func round_sig(v: float, figures: int = 2) -> int:
	if v <= 0.0:
		return 0
	var digits := int(floor(log(v) / log(10.0))) + 1
	var factor := pow(10.0, digits - figures)
	return int(round(v / factor) * factor)


# ---------------------------------------------------------------- money
func add_money(amount: int) -> void:
	if amount == 0:
		return
	money += amount
	if is_god_mode() and money < Config.GOD_MODE_MONEY:
		money = Config.GOD_MODE_MONEY
	EventBus.money_changed.emit(money)


func add_hearts(amount: int) -> void:
	if amount == 0:
		return
	hearts = maxi(0, hearts + amount)
	if is_god_mode() and hearts < Config.GOD_MODE_HEARTS:
		hearts = Config.GOD_MODE_HEARTS
	EventBus.hearts_changed.emit(hearts)


## Play-test 3: a customer left the market; happy ones fill the happiness
## bar, sad ones take a little away. A full bar is a heart.
func customer_mood(happy: bool) -> void:
	if happy:
		happiness += 1
		if happiness >= Config.HAPPY_BAR_POINTS:
			happiness = 0
			bump("happy_hearts")
			add_hearts(1)
			EventBus.happy_heart.emit()
	else:
		happiness = maxi(0, happiness - Config.SAD_POINTS)
	EventBus.happiness_changed.emit(happiness)


## 0 to 1: how full the happiness bar is.
func happiness_fill() -> float:
	return clampf(float(happiness) / Config.HAPPY_BAR_POINTS, 0.0, 1.0)


# ---------------------------------------------------------------- test option
func is_god_mode() -> bool:
	return bool(settings.get("god_mode", false))


## Test option: everything needed to unlock everything. Money and hearts stay
## full, unlock pads and restoration sites supply their own materials while
## you stand on them, and upgrades need no materials. The real money and
## hearts are remembered and given back when the option is turned off
## (anything earned while it was on is discarded; unlocks are kept).
func set_god_mode(on: bool) -> void:
	if on == is_god_mode():
		return
	if on:
		settings["money_before_god_mode"] = money
		settings["hearts_before_god_mode"] = hearts
		settings["god_mode"] = true
		money = Config.GOD_MODE_MONEY
		hearts = Config.GOD_MODE_HEARTS
	else:
		settings["god_mode"] = false
		money = int(settings.get("money_before_god_mode", starting_money()))
		hearts = int(settings.get("hearts_before_god_mode", 0))
		settings.erase("money_before_god_mode")
		settings.erase("hearts_before_god_mode")
	EventBus.money_changed.emit(money)
	EventBus.hearts_changed.emit(hearts)
	EventBus.pads_changed.emit()


func spend(amount: int) -> bool:
	if amount > money:
		return false
	add_money(-amount)
	return true


## Records a sale. `automated` is true when a helper stocked the item.
func record_sale(item_id: StringName, price: int, automated: bool) -> void:
	if automated:
		_bucket_value += price
	_recent_value += price
	var key := String(item_id)
	var before := star_level(item_id)
	sold_total[key] = int(sold_total.get(key, 0)) + 1
	EventBus.item_sold.emit(item_id, price)
	if star_level(item_id) > before:
		_stat_cache.clear()
		EventBus.star_earned.emit(item_id, star_level(item_id))


# ---------------------------------------------------------------- v4: boosts, stars, income
func set_boost(key: String, mult: float, seconds: float) -> void:
	boosts[key] = {"mult": mult, "left": seconds}
	_stat_cache.clear()
	EventBus.boost_changed.emit()


func boost(key: String) -> float:
	return float(boosts[key]["mult"]) if boosts.has(key) else 1.0


func boost_left(key: String) -> float:
	return float(boosts[key]["left"]) if boosts.has(key) else 0.0


## 0 = none, 1 bronze, 2 silver, 3 gold.
func star_level(item_id: StringName) -> int:
	var cfg := Config.engagement
	if not cfg.stars_enabled:
		return 0
	var sold := int(sold_total.get(String(item_id), 0))
	var level := 0
	for step in cfg.star_steps:
		if sold >= step:
			level += 1
	return level


## Dollars per second from every sale over the last minute or so (used for the
## lucky parcel's cash prize and by the pacing bot).
func recent_income_per_second() -> float:
	return _recent_rate


func _tick_recent(delta: float) -> void:
	_recent_time += delta
	if _recent_time >= 5.0:
		var rate := _recent_value / _recent_time
		_recent_rate = rate if _recent_rate <= 0.0 else lerpf(_recent_rate, rate, 0.25)
		_recent_time = 0.0
		_recent_value = 0.0


# ---------------------------------------------------------------- v4: field tiles
## Saved state of a Field (by node name).
func field_state(field_name: String) -> Dictionary:
	if not fields.has(field_name):
		fields[field_name] = {"tiles": [], "paid": 0, "mats": {}}
	return fields[field_name]


func automated_income_per_second() -> float:
	var total := _bucket_value
	for v in income_history:
		total += float(v)
	var seconds := income_history.size() * Config.INCOME_BUCKET + _bucket_time
	if seconds < Config.INCOME_BUCKET:
		return 0.0
	return total / seconds


# ---------------------------------------------------------------- unlocks
func is_unlocked(id: StringName) -> bool:
	return id == &"" or unlocked.has(String(id))


func remaining_cost(u: UnlockData) -> int:
	return maxi(0, money_price(u) - int(partial_payments.get(String(u.id), 0)))


## What an unlock costs in money: a parcel is cheaper by every strip of it
## already taken by moving its marco (play-test 23).
func money_price(u: UnlockData) -> int:
	if u.kind == &"land":
		return Land.price(u)
	return u.money_cost


## Moves up to `amount` dollars from the wallet into an unlock pad.
func pay_into(u: UnlockData, amount: int) -> int:
	amount = mini(amount, mini(money, remaining_cost(u)))
	if amount <= 0:
		return 0
	var key := String(u.id)
	partial_payments[key] = int(partial_payments.get(key, 0)) + amount
	add_money(-amount)
	return amount


func material_delivered(u: UnlockData, item_id: StringName) -> int:
	var d: Dictionary = material_progress.get(String(u.id), {})
	return int(d.get(String(item_id), 0))


func material_needed(u: UnlockData, item_id: StringName) -> int:
	return maxi(0, int(u.material_costs.get(String(item_id), 0)) - material_delivered(u, item_id))


func deliver_material(u: UnlockData, item_id: StringName) -> void:
	var key := String(u.id)
	if not material_progress.has(key):
		material_progress[key] = {}
	var d: Dictionary = material_progress[key]
	d[String(item_id)] = int(d.get(String(item_id), 0)) + 1


func remaining_hearts(u: UnlockData) -> int:
	return maxi(0, u.heart_cost - int(partial_hearts.get(String(u.id), 0)))


func pay_hearts_into(u: UnlockData, amount: int) -> int:
	amount = mini(amount, mini(hearts, remaining_hearts(u)))
	if amount <= 0:
		return 0
	var key := String(u.id)
	partial_hearts[key] = int(partial_hearts.get(key, 0)) + amount
	add_hearts(-amount)
	return amount


func is_paid_up(u: UnlockData) -> bool:
	if remaining_cost(u) > 0 or remaining_hearts(u) > 0:
		return false
	for item_id in u.material_costs:
		if material_needed(u, StringName(item_id)) > 0:
			return false
	return true


func unlock(id: StringName) -> void:
	if is_unlocked(id):
		return
	unlocked[String(id)] = true
	partial_payments.erase(String(id))
	partial_hearts.erase(String(id))
	material_progress.erase(String(id))
	_stat_cache.clear()
	EventBus.unlocked.emit(id)
	EventBus.pads_changed.emit()
	SaveManager.save_game()


func prerequisites_met(u: UnlockData) -> bool:
	if not job_open(u):
		return false
	# v5 (8.3): the Farm Stand's stage sets how many shelves it has room for.
	if u.kind == &"shelf" and shelves_owned() >= int(get_stat("shelf_slots")):
		return false
	# Play-test 3: the Workers Hut's size sets how many workers can be hired.
	if u.kind == &"worker" and not hut_has_room():
		return false
	return true


## Everything an unlock asks for is owned (shelf and hut room aside).
func job_open(u: UnlockData) -> bool:
	for p in u.prerequisites:
		if not is_unlocked(p):
			return false
	for up in u.requires_upgrade:
		if get_upgrade_level(StringName(up)) < int(u.requires_upgrade[up]):
			return false
	return true


## Shelves the farm has (the carrot shelf is there from the start).
func shelves_owned() -> int:
	var n := 1
	for u in unlock_order:
		if u.kind == &"shelf" and is_unlocked(u.id):
			n += 1
	return n


## Review of December 2026: the workshop that makes `item_id`, when the farm
## does not have it yet ("Sawmill Shack" for planks before it is restored; ""
## when the item can be made or gathered now). Upgrade levels and pads ask
## for planks and bricks before the farm can make them: they say so.
func maker_to_build(item_id: StringName) -> String:
	var hidden := ""
	for b in get_tree().get_nodes_in_group("buildings"):
		var pb := b as ProcessingBuilding
		if pb == null or not pb.recipes.any(func(r: RecipeData) -> bool: return r != null and r.output != null and r.output.id == item_id):
			continue
		if pb.is_visible_in_tree():
			return ""
		hidden = pb.display_name
	return hidden


## The next stage a building group ("stand", "farmhouse") can grow into (null: it has them all).
func next_stage(group: StringName) -> UnlockData:
	for st: UnlockData in stages_of(group):
		if not is_unlocked(st.id):
			return st
	return null


## Building stages of a group ("stand", "farmhouse"), in order.
func stages_of(group: StringName) -> Array:
	return stage_order.filter(func(u: UnlockData) -> bool: return u.stage_group == group)


## How many stages of the group are built.
func stage_level(group: StringName) -> int:
	var n := 0
	for u: UnlockData in stages_of(group):
		if is_unlocked(u.id):
			n += 1
	return n


## What a pad still waits for when everything else about it is ready, e.g.
## "Stand Level 3" ("" when it waits for nothing, or for more than an upgrade).
## Such a pad is shown locked, so the player can see what comes next.
func waiting_for(u: UnlockData) -> String:
	# Play-test 21: a worker's pad stands by its job; with every bed in the
	# Workers Hut taken it waits for a Bigger Hut.
	if u != null and u.kind == &"worker" and not is_unlocked(u.id) and job_open(u) and not hut_has_room():
		var hut: UpgradeData = upgrade_defs.get(&"bigger_hut")
		if hut != null and get_upgrade_level(&"bigger_hut") < hut.max_level:
			return "%s %d" % [tr(hut.display_name), get_upgrade_level(&"bigger_hut") + 1]
		return tr("A free bed")
	# Review of December 2026: a shelf whose product the farm makes, with every
	# place in the stand taken, waits for the stand's next stage (its pad was
	# simply hidden, and nothing said why the bread could not be sold).
	if u != null and u.kind == &"shelf" and not is_unlocked(u.id) and job_open(u) and shelves_owned() >= int(get_stat("shelf_slots")):
		var next := next_stage(&"stand")
		return tr(next.display_name) if next != null else ""
	if u == null or is_unlocked(u.id) or u.requires_upgrade.is_empty():
		return ""
	# A stand stage shows once the stand is out of shelf room, when it is what holds the farm back.
	if u.stage_group == &"stand" and shelves_owned() < int(get_stat("shelf_slots")):
		return ""
	for p in u.prerequisites:
		if not is_unlocked(p):
			return ""
	for up in u.requires_upgrade:
		var need := int(u.requires_upgrade[up])
		if get_upgrade_level(StringName(up)) < need:
			var def: UpgradeData = upgrade_defs.get(StringName(up))
			# Play-test 9: the name is translated before the level is added
			# ("Stand Level 3" is no text of its own to translate).
			if def != null and def.max_level == 1:
				return tr(def.display_name)      # a one-off upgrade (a recipe): just its name
			return "%s %d" % [tr(def.display_name) if def != null else String(up), need]
	return ""


## Ids of the pads that should currently be shown (guided sequence).
func visible_pad_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	var shown := {}
	for u in unlock_order:
		if is_unlocked(u.id) or not prerequisites_met(u):
			continue
		# Play-test 21: a worker's pad stands by its job as soon as the job is
		# there (and a bed is free); it takes no place from the farm's pads.
		if u.kind == &"worker":
			out.append(u.id)
			continue
		var n := int(shown.get(u.track, 0))
		if n >= int(Config.TRACK_CAPS.get(String(u.track), 9999)):
			continue
		shown[u.track] = n + 1
		out.append(u.id)
	return out


func all_unlocked() -> bool:
	for u in unlock_order:
		if not is_unlocked(u.id):
			return false
	return true


# ---------------------------------------------------------------- workers (play-test 3)
## The worker being hired at the Workers Hut right now (while its unlock runs).
var hiring_at_hut: StringName = &""

## Workers hired so far.
func workers_hired() -> int:
	var n := 0
	for u in unlock_order:
		if u.kind == &"worker" and is_unlocked(u.id):
			n += 1
	return n


## How many workers the Workers Hut has room for (each Bigger Hut level adds more).
func worker_slots() -> int:
	return int(get_stat("worker_slots"))


func hut_has_room() -> bool:
	return workers_hired() < worker_slots()


## Workers whose job is there (their field, workshop or pen is built) and who
## are not hired yet, in the guided order. The hut's room is not checked here.
func open_jobs() -> Array[UnlockData]:
	var out: Array[UnlockData] = []
	for u in unlock_order:
		if u.kind == &"worker" and not is_unlocked(u.id) and job_open(u):
			out.append(u)
	return out


## Workers already hired, in the guided order.
func hired_workers() -> Array[UnlockData]:
	var out: Array[UnlockData] = []
	for u in unlock_order:
		if u.kind == &"worker" and is_unlocked(u.id):
			out.append(u)
	return out


func can_hire(u: UnlockData) -> bool:
	return u != null and u.kind == &"worker" and not is_unlocked(u.id) and prerequisites_met(u) \
		and money >= remaining_cost(u) and hearts >= remaining_hearts(u)


## Hires a worker at once, the whole price (and hearts) (play-test 21: the
## farmer hires on the worker's pad; this is for tests and the debug overlay).
func hire_worker(id: StringName) -> bool:
	var u: UnlockData = unlocks.get(id)
	if not can_hire(u):
		return false
	pay_into(u, remaining_cost(u))
	pay_hearts_into(u, remaining_hearts(u))
	# The world sees this flag: the new hire walks out of the hut to its job.
	hiring_at_hut = id
	unlock(id)
	hiring_at_hut = &""
	return true


# ---------------------------------------------------------------- upgrades
func get_upgrade_level(id: StringName) -> int:
	return int(upgrades.get(String(id), 0))


func upgrade_cost(u: UpgradeData, level: int) -> int:
	var early := u.early_costs.size()
	if early == 0:
		return round_sig(u.base_cost * pow(u.growth, level), 2)
	if level < early:
		return u.early_costs[level]
	return round_sig(u.early_costs[early - 1] * pow(u.growth, level - early + 1), 2)


## v4: upgrades join the shop as the farm grows. Play-test 3: what an
## upgrade waits for always needs the building that sells it first (checked
## by tools/gen_project.py), so it is never offered before its building.
func upgrade_available(u: UpgradeData) -> bool:
	if is_god_mode():
		return true
	for need in u.also_requires:
		if not is_unlocked(need):
			return false
	return u.requires == &"" or is_unlocked(u.requires)


## The materials the next level of `u` takes (or level `lvl` + 1).
func upgrade_materials(u: UpgradeData, lvl: int = -1) -> Dictionary:
	if lvl < 0:
		lvl = get_upgrade_level(u.id)
	if u.material_levels.is_empty():
		return u.material_costs
	return u.material_levels[mini(lvl, u.material_levels.size() - 1)]


# ---- play-test 20: an upgrade is paid bit by bit, like a building site
# Some upgrades took their goods one stack at a time (a building site, a
# restoration) and the others only all at once, out of the basket and the
# hórreos. Now every upgrade keeps what it is given towards its next level.

## Dollars already paid towards the next level of `u`.
func upgrade_paid(u: UpgradeData) -> int:
	return int((upgrade_progress.get(String(u.id), {}) as Dictionary).get("money", 0))


## Dollars the next level of `u` still costs.
func upgrade_remaining_cost(u: UpgradeData) -> int:
	return maxi(0, upgrade_cost(u, get_upgrade_level(u.id)) - upgrade_paid(u))


## How many of `item_id` the next level of `u` has been given.
func upgrade_delivered(u: UpgradeData, item_id: StringName) -> int:
	var mats: Dictionary = (upgrade_progress.get(String(u.id), {}) as Dictionary).get("mats", {})
	return int(mats.get(String(item_id), 0))


## How many of `item_id` the next level of `u` still wants.
func upgrade_needed(u: UpgradeData, item_id: StringName) -> int:
	if get_upgrade_level(u.id) >= u.max_level:
		return 0
	return maxi(0, int(upgrade_materials(u).get(String(item_id), 0)) - upgrade_delivered(u, item_id))


## What the next level of `u` still wants: item id (String) -> count.
func upgrade_missing(u: UpgradeData) -> Dictionary:
	var out := {}
	if get_upgrade_level(u.id) >= u.max_level:
		return out
	var mats := upgrade_materials(u)
	for key in mats:
		var n := upgrade_needed(u, StringName(key))
		if n > 0:
			out[String(key)] = n
	return out


func _upgrade_entry(u: UpgradeData) -> Dictionary:
	var key := String(u.id)
	if not upgrade_progress.has(key):
		upgrade_progress[key] = {"money": 0, "mats": {}}
	return upgrade_progress[key]


## True while the next level of `u` is on offer and takes payments.
func upgrade_open(u: UpgradeData) -> bool:
	return get_upgrade_level(u.id) < u.max_level and upgrade_available(u) and not upgrade_capped(u)


## Moves up to `amount` dollars from the wallet into the next level of `u`.
func pay_into_upgrade(u: UpgradeData, amount: int) -> int:
	if not upgrade_open(u):
		return 0
	amount = mini(amount, mini(money, upgrade_remaining_cost(u)))
	if amount <= 0:
		return 0
	var e := _upgrade_entry(u)
	e["money"] = int(e["money"]) + amount
	add_money(-amount)
	return amount


## One `item_id` handed to the next level of `u` (the caller took it from a
## stack). False when the level does not want it.
func deliver_upgrade_material(u: UpgradeData, item_id: StringName) -> bool:
	if not upgrade_open(u) or upgrade_needed(u, item_id) <= 0:
		return false
	var mats: Dictionary = _upgrade_entry(u)["mats"]
	mats[String(item_id)] = int(mats.get(String(item_id), 0)) + 1
	return true


## Hands over everything the next level of `u` still wants that is carried or
## kept in the hórreos. Returns how many items went in.
func deposit_upgrade_materials(u: UpgradeData) -> int:
	if not upgrade_open(u) or is_god_mode():
		return 0
	var given := 0
	var missing := upgrade_missing(u)
	for key in missing:
		var id := StringName(key)
		var n := mini(int(missing[key]), count_materials(id))
		if n <= 0:
			continue
		take_materials(id, n)
		var mats: Dictionary = _upgrade_entry(u)["mats"]
		mats[key] = int(mats.get(key, 0)) + n
		given += n
	if given > 0:
		EventBus.upgrade_progress.emit(u.id)
		SaveManager.save_game()
	return given


## How many of the things the next level of `u` still wants are at hand.
func upgrade_materials_at_hand(u: UpgradeData) -> int:
	if not upgrade_open(u) or is_god_mode():
		return 0
	var n := 0
	var missing := upgrade_missing(u)
	for key in missing:
		n += mini(int(missing[key]), count_materials(StringName(key)))
	return n


## 0..1: how much of the next level of `u` is paid (money and each material
## count the same, as on a building site).
func upgrade_fraction(u: UpgradeData) -> float:
	var lvl := get_upgrade_level(u.id)
	if lvl >= u.max_level:
		return 1.0
	var parts := 0.0
	var paid := 0.0
	var price := upgrade_cost(u, lvl)
	if price > 0:
		parts += 1.0
		paid += clampf(float(upgrade_paid(u)) / price, 0.0, 1.0)
	var mats := upgrade_materials(u, lvl)
	for key in mats:
		if int(mats[key]) > 0:
			parts += 1.0
			paid += clampf(float(upgrade_delivered(u, StringName(key))) / int(mats[key]), 0.0, 1.0)
	return paid / parts if parts > 0.0 else 0.0


## True once nothing is left to pay for the next level of `u`.
func upgrade_paid_up(u: UpgradeData) -> bool:
	if upgrade_remaining_cost(u) > 0:
		return false
	return is_god_mode() or upgrade_missing(u).is_empty()


## True if what the next level of `u` still wants is carried or stored.
func has_upgrade_materials(u: UpgradeData) -> bool:
	if is_god_mode():
		return true     # god mode: materials are waived
	var missing := upgrade_missing(u)
	for item_id in missing:
		if count_materials(StringName(item_id)) < int(missing[item_id]):
			return false
	return true


func can_buy_upgrade(u: UpgradeData) -> bool:
	var lvl := get_upgrade_level(u.id)
	if lvl >= u.max_level or money < upgrade_remaining_cost(u) or not upgrade_available(u) or upgrade_capped(u):
		return false
	return has_upgrade_materials(u)


## Play-test 19: true while the next level of `u` waits for its building's
## next stage (UpgradeData.cap_stat).
func upgrade_capped(u: UpgradeData) -> bool:
	if u.cap_stat == "" or is_god_mode():
		return false
	var lvl := get_upgrade_level(u.id)
	return lvl < u.max_level and lvl >= int(round(get_stat(u.cap_stat)))


## The building stage that lifts the cap on `u` (null if it has none).
func cap_upgrade(u: UpgradeData) -> UpgradeData:
	if u.cap_stat == "":
		return null
	for b in upgrade_order:
		if b.building and b.stat_key == u.cap_stat:
			return b
	return null


## Items of one type the player can pay with: carried + in the hórreos.
func count_materials(item_id: StringName) -> int:
	var n := 0
	var p := player()
	if p != null:
		n += (p.get("stack") as ItemContainer).count(item_id)
	for s: ItemContainer in get_tree().get_nodes_in_group("storage"):
		if s.is_visible_in_tree():
			n += s.count(item_id)
	return n


func take_materials(item_id: StringName, amount: int) -> void:
	var p := player()
	var sources: Array = []
	for s: ItemContainer in get_tree().get_nodes_in_group("storage"):
		if s.is_visible_in_tree():
			sources.append(s)
	if p != null:
		sources.append(p.get("stack"))
	for c: ItemContainer in sources:
		while amount > 0 and c.count(item_id) > 0:
			c.pop_id(item_id)
			amount -= 1


func any_upgrade_affordable() -> bool:
	for u in upgrade_order:
		if can_buy_upgrade(u):
			return true
	return false


func buy_upgrade(id: StringName) -> bool:
	var u: UpgradeData = upgrade_defs.get(id)
	if u == null or not can_buy_upgrade(u):
		return false
	var lvl := get_upgrade_level(id)
	# (what was paid in before counts: only the rest is taken now)
	var missing := upgrade_missing(u)
	add_money(-upgrade_remaining_cost(u))
	if not is_god_mode():
		for item_id in missing:
			take_materials(StringName(item_id), int(missing[item_id]))
	upgrade_progress.erase(String(id))
	upgrades[String(id)] = lvl + 1
	_stat_cache.clear()
	EventBus.upgrade_bought.emit(id, lvl + 1)
	# v5: a building stage may have been waiting for this level.
	EventBus.pads_changed.emit()
	if lvl + 1 >= u.max_level and player() != null:
		EventBus.level_up.emit(player().global_position, "%s: full grown!" % u.display_name)
	SaveManager.save_game()
	return true


# ---------------------------------------------------------------- helper levels (play-test 2)
## Every helper levels up on its own, from its info card.
func helper_level(helper_name: String) -> int:
	return clampi(int(helper_levels.get(helper_name, 1)), 1, Config.HELPER_LEVEL_MAX)


## Speed and work-rate multiplier of a helper at its current level.
func helper_mult(helper_name: String) -> float:
	return float(Config.HELPER_LEVEL_MULT[helper_level(helper_name) - 1])


## The price of the next level (0 at the top): a share of what hiring that
## helper cost, growing with every level.
func helper_level_cost(helper_name: String) -> int:
	var lvl := helper_level(helper_name)
	if lvl >= Config.HELPER_LEVEL_MAX:
		return 0
	var hire := 0
	for u in unlock_order:
		if u.kind == &"worker" and String(u.target_node).get_file() == helper_name:
			hire = u.money_cost
			break
	# The floor applies to the first level only, so every level still costs more than the last.
	var first := maxf(float(Config.HELPER_LEVEL_MIN_COST), float(maxi(hire, 1)) * Config.HELPER_LEVEL_COST)
	return round_sig(first * pow(Config.HELPER_LEVEL_GROWTH, lvl - 1), 2)


func can_upgrade_helper(helper_name: String) -> bool:
	return helper_level(helper_name) < Config.HELPER_LEVEL_MAX and money >= helper_level_cost(helper_name)


func upgrade_helper(helper_name: String) -> bool:
	if not can_upgrade_helper(helper_name):
		return false
	add_money(-helper_level_cost(helper_name))
	var lvl := helper_level(helper_name) + 1
	helper_levels[helper_name] = lvl
	EventBus.helper_upgraded.emit(helper_name, lvl)
	SaveManager.save_game()
	return true


## Stat lookup: base + level x effect for every upgrade touching the stat.
## Play-test 4: the vehicle the farmer is using (&"wheelbarrow", &"bicycle"
## or &"" on foot). Vehicles are taken and parked at the Farmhouse.
func vehicle() -> StringName:
	return StringName(String(flags.get("vehicle", "")))


func owns_vehicle(id: StringName) -> bool:
	return id != &"" and get_stat(String(id)) > 0.0


func set_vehicle(id: StringName) -> void:
	if id == vehicle():
		return
	flags["vehicle"] = String(id)
	_stat_cache.clear()
	EventBus.vehicle_changed.emit(id)


func get_stat(key: String) -> float:
	if _stat_cache.has(key):
		return _stat_cache[key]
	var v := stat_at(key, {})
	_stat_cache[key] = v
	return v


## Stat value with some upgrade levels overridden (used for "10 to 12" previews).
func stat_at(key: String, level_overrides: Dictionary) -> float:
	var v: float = float(Config.BASE_STATS.get(key, 0.0))
	for u in upgrade_order:
		var lvl: int = level_overrides.get(u.id, get_upgrade_level(u.id))
		if lvl == 0:
			continue
		if u.stat_key == key:
			v += lvl * u.effect_per_level
		if u.extra_effects.has(key):
			v += lvl * float(u.extra_effects[key])
	for r in restoration_order:
		if r.stat_effects.has(key) and restoration_done(r.id):
			v += float(r.stat_effects[key])
	for u in stage_order:
		if u.stat_effects.has(key) and is_unlocked(u.id):
			v += float(u.stat_effects[key])
	if Config.STAT_LIMITS.has(key):
		var lim: Array = Config.STAT_LIMITS[key]
		v = clampf(v, lim[0], lim[1])
	return v


func invalidate_stats() -> void:
	_stat_cache.clear()


func price_of(item_id: StringName) -> int:
	var it: ItemData = items.get(item_id)
	if it == null:
		return 0
	var mult := get_stat("price_mult") * (get_stat("processed_price_mult") if it.category == &"processed" else 1.0) * (1.0 + Config.engagement.star_price_bonus * star_level(item_id)) * boost("price")
	# v5 (4.3): a busier farm pays more on every sale and order.
	var busy := get_node_or_null("/root/Adaptive")
	if busy != null:
		mult *= float(busy.call("lever", "reward"))
	return int(round(it.base_price * mult))


# ---------------------------------------------------------------- restoration
func restoration_state(id: StringName) -> Dictionary:
	var key := String(id)
	if not restoration.has(key):
		# (play-test 20: stage 1 is the first; stage 0 was "clear the rubble")
		restoration[key] = {"stage": 1, "money": 0, "hearts": 0, "mats": {}}
	return restoration[key]


func restoration_done(id: StringName) -> bool:
	return unlocked.has("restore_" + String(id))


func restoration_available(r: RestorationData) -> bool:
	for p in r.prerequisites:
		if not is_unlocked(p):
			return false
	return true


func complete_restoration(id: StringName) -> void:
	if restoration_done(id):
		return
	var r: RestorationData = restorations.get(id)
	restoration.erase(String(id))
	if r != null:
		for extra in r.unlock_ids:
			unlocked[String(extra)] = true
	EventBus.restoration_finished.emit(id)
	unlock(StringName("restore_" + String(id)))


## The first restoration project that can be worked on right now (or null).
func active_restoration() -> RestorationData:
	for r in restoration_order:
		if not restoration_done(r.id) and restoration_available(r):
			return r
	return null


# ---------------------------------------------------------------- production stats
func record_production(item_id: StringName, n: int = 1) -> void:
	var key := String(item_id)
	if not production.has(key):
		production[key] = [0]
	var arr: Array = production[key]
	arr[arr.size() - 1] = int(arr[arr.size() - 1]) + n
	produced_total[key] = int(produced_total.get(key, 0)) + n
	EventBus.production_recorded.emit(item_id, n)


## Items per second made over the last PRODUCTION_WINDOW.
func production_rate(item_id: StringName) -> float:
	var arr: Array = production.get(String(item_id), [])
	if arr.is_empty():
		return 0.0
	var total := 0
	for v in arr:
		total += int(v)
	var seconds := maxf((arr.size() - 1) * Config.PRODUCTION_BUCKET + _prod_time, Config.PRODUCTION_BUCKET)
	return total / seconds


func bump(counter: String, n: int = 1) -> void:
	counters[counter] = int(counters.get(counter, 0)) + n


# ---------------------------------------------------------------- containers
func container_id(c: Node) -> String:
	if c.get("save_id") != null and String(c.get("save_id")) != "":
		return String(c.get("save_id"))
	var root := world()
	if root != null and (root == c or root.is_ancestor_of(c)):
		return String(root.get_path_to(c))
	return String(c.get_path())


## Called by every persistent ItemContainer in _ready: restores saved contents.
func register_container(c: Node) -> void:
	_containers.append(c)
	var key := container_id(c)
	if saved_containers.has(key):
		var counts: Dictionary = saved_containers[key]
		for item_id in counts:
			if not items.has(StringName(item_id)):
				continue
			for i in int(counts[item_id]):
				c.push(StringName(item_id))


func collect_containers() -> Dictionary:
	var out := {}
	for c in _containers:
		if not is_instance_valid(c) or not c.is_inside_tree():
			continue
		var counts: Dictionary = c.get_counts()
		if not counts.is_empty():
			out[container_id(c)] = counts
	return out


func forget_containers() -> void:
	_containers.clear()


# ---------------------------------------------------------------- item lookup (v2)
## A visible container that currently holds `item_id` (hórreos first,
## then the nearest crate / output pad). Shelves are never used as a source.
func find_source(item_id: StringName, near: Vector3, exclude: Node = null) -> ItemContainer:
	var best: ItemContainer = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("item_sources"):
		if n == exclude or not (n as Node3D).is_visible_in_tree():
			continue
		var c: ItemContainer = n.call("get_source_container", item_id)
		# (play-test 22: the Well holds no water: it is drawn while one waits there)
		if c == null or c == exclude or not c.is_visible_in_tree() or (c.count(item_id) <= 0 and not c.on_demand):
			continue
		var d := c.global_position.distance_to(near)
		if n.is_in_group("storage"):
			d -= 10000.0
		if d < best_d:
			best_d = d
			best = c
	return best


## Sellable items the farm can currently produce (used by the order generator).
func makeable_items() -> Array[StringName]:
	var out: Array[StringName] = []
	for n in get_tree().get_nodes_in_group("producers"):
		if not (n as Node3D).is_visible_in_tree():
			continue
		if n is GatherArea and not (n as GatherArea).feeds_orders:
			continue
		for id: StringName in n.call("produced_items"):
			var data: ItemData = items.get(id)
			if data != null and data.sellable and not out.has(id):
				out.append(id)
	return out
