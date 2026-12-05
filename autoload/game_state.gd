extends Node
## Money, unlocks, upgrade levels, container contents and the data tables.

# ---------------------------------------------------------------- saved state
var money: int = 0
var unlocked: Dictionary = {}            # id (String) -> true
var partial_payments: Dictionary = {}    # id -> dollars already paid
var material_progress: Dictionary = {}   # id -> {item_id: count delivered}
var upgrades: Dictionary = {}            # id -> level
var cash_pad_value: int = 0
var income_history: Array = []           # automated income per INCOME_BUCKET
var settings: Dictionary = {}
var saved_containers: Dictionary = {}    # container id -> {item_id: count}

# ---------------------------------------------------------------- runtime
var joystick_vector: Vector2 = Vector2.ZERO
var pending_offline_earnings: int = 0
var pending_offline_seconds: float = 0.0

# ---------------------------------------------------------------- data tables
var items: Dictionary = {}
var crops: Dictionary = {}
var recipes: Dictionary = {}
var unlocks: Dictionary = {}
var unlock_order: Array[UnlockData] = []
var upgrade_defs: Dictionary = {}
var upgrade_order: Array[UpgradeData] = []

var _containers: Array = []
var _stat_cache: Dictionary = {}
var _bucket_time: float = 0.0
var _bucket_value: float = 0.0


func _ready() -> void:
	_load_data()
	reset_state()


func _load_data() -> void:
	for r in _load_dir("res://data/items"):
		items[r.id] = r
	for r in _load_dir("res://data/crops"):
		crops[r.id] = r
	for r in _load_dir("res://data/recipes"):
		recipes[r.id] = r
	for r in _load_dir("res://data/unlocks"):
		unlocks[r.id] = r
		unlock_order.append(r)
	unlock_order.sort_custom(func(a, b): return a.order < b.order)
	for r in _load_dir("res://data/upgrades"):
		upgrade_defs[r.id] = r
		upgrade_order.append(r)
	upgrade_order.sort_custom(func(a, b): return a.order < b.order)


func _load_dir(path: String) -> Array:
	var out: Array = []
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("Missing data folder: " + path)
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
	money = Config.STARTING_MONEY
	unlocked = {}
	partial_payments = {}
	material_progress = {}
	upgrades = {}
	cash_pad_value = 0
	income_history = []
	saved_containers = {}
	settings = {"music": true, "sfx": true, "vibration": true, "unlimited_money": false}
	pending_offline_earnings = 0
	pending_offline_seconds = 0.0
	_bucket_time = 0.0
	_bucket_value = 0.0
	_stat_cache.clear()
	_containers.clear()
	for u in unlock_order:
		if u.kind == &"preplaced":
			unlocked[String(u.id)] = true


func _process(delta: float) -> void:
	_bucket_time += delta
	if _bucket_time >= Config.INCOME_BUCKET:
		_bucket_time -= Config.INCOME_BUCKET
		income_history.append(_bucket_value)
		_bucket_value = 0.0
		var max_buckets := int(Config.INCOME_WINDOW / Config.INCOME_BUCKET)
		while income_history.size() > max_buckets:
			income_history.pop_front()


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
	return "$" + s + units[i]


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
	if is_unlimited_money() and money < Config.UNLIMITED_MONEY:
		money = Config.UNLIMITED_MONEY
	EventBus.money_changed.emit(money)


# ---------------------------------------------------------------- test option
func is_unlimited_money() -> bool:
	return bool(settings.get("unlimited_money", false))


## Test option: keeps the wallet full so every unlock and upgrade can be bought.
## The real balance is remembered and given back when the option is turned off
## (money earned while it was on is discarded).
func set_unlimited_money(on: bool) -> void:
	if on == is_unlimited_money():
		return
	if on:
		settings["money_before_unlimited"] = money
		settings["unlimited_money"] = true
		money = Config.UNLIMITED_MONEY
	else:
		settings["unlimited_money"] = false
		money = int(settings.get("money_before_unlimited", Config.STARTING_MONEY))
		settings.erase("money_before_unlimited")
	EventBus.money_changed.emit(money)


func spend(amount: int) -> bool:
	if amount > money:
		return false
	add_money(-amount)
	return true


## Records a sale. `automated` is true when a helper stocked the item.
func record_sale(item_id: StringName, price: int, automated: bool) -> void:
	if automated:
		_bucket_value += price
	EventBus.item_sold.emit(item_id, price)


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
	return maxi(0, u.money_cost - int(partial_payments.get(String(u.id), 0)))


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


func is_paid_up(u: UnlockData) -> bool:
	if remaining_cost(u) > 0:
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
	material_progress.erase(String(id))
	EventBus.unlocked.emit(id)
	EventBus.pads_changed.emit()
	SaveManager.save_game()


func prerequisites_met(u: UnlockData) -> bool:
	for p in u.prerequisites:
		if not is_unlocked(p):
			return false
	return true


## Ids of the pads that should currently be shown (guided sequence).
func visible_pad_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for u in unlock_order:
		if out.size() >= Config.MAX_VISIBLE_PADS:
			break
		if is_unlocked(u.id) or not prerequisites_met(u):
			continue
		out.append(u.id)
	return out


func all_unlocked() -> bool:
	for u in unlock_order:
		if not is_unlocked(u.id):
			return false
	return true


# ---------------------------------------------------------------- upgrades
func get_upgrade_level(id: StringName) -> int:
	return int(upgrades.get(String(id), 0))


func upgrade_cost(u: UpgradeData, level: int) -> int:
	return round_sig(u.base_cost * pow(u.growth, level), 2)


func can_buy_upgrade(u: UpgradeData) -> bool:
	var lvl := get_upgrade_level(u.id)
	return lvl < u.max_level and money >= upgrade_cost(u, lvl)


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
	add_money(-upgrade_cost(u, lvl))
	upgrades[String(id)] = lvl + 1
	_stat_cache.clear()
	EventBus.upgrade_bought.emit(id, lvl + 1)
	SaveManager.save_game()
	return true


## Stat lookup: base + level x effect for every upgrade touching the stat.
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
	return int(round(it.base_price * get_stat("price_mult")))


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
