extends Node
## Headless acceptance tests (Section 7.2 of the requirements document).
##
##   godot --headless --path . res://tests/test_runner.tscn -- --test
##
## Exit code 0 = all passed. Uses user://test_save.json, never the real save.

const MAIN := preload("res://scenes/main.tscn")
const DebugOverlay := preload("res://scripts/ui/debug_overlay.gd")

var _main: Node3D
var _player: Player
var _failed: int = 0
var _passed: int = 0


func _ready() -> void:
	Config.save_path = "user://test_save.json"
	Config.save_backup_path = "user://test_save.bak.json"
	Config.unlock_camera_pan = false
	Config.dozing_enabled = false
	SaveManager.delete_save()
	await get_tree().process_frame
	_unit_tests()
	await _test_first_loop()
	await _test_mixed_delivery()
	await _test_checkout_rules()
	await _test_partial_payment()
	await _test_build_site()
	await _test_data_driven()
	await _test_full_sequence_and_helpers()
	await _test_unlimited_money()
	await _test_corrupt_save()
	Engine.time_scale = 1.0
	SaveManager.delete_save()
	print("\n==== %d passed, %d failed ====" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------- helpers
func check(cond: bool, what: String) -> void:
	if cond:
		_passed += 1
		print("  PASS  ", what)
	else:
		_failed += 1
		print("  FAIL  ", what)


func _fresh(scale: float = 1.0) -> void:
	if _main != null:
		_main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	Engine.time_scale = scale
	GameState.reset_state()
	await _load_main()


func _load_main() -> void:
	_main = MAIN.instantiate()
	add_child(_main)
	_player = _main.get_node("Player")
	# Let the navigation mesh bake and sync.
	for i in 6:
		await get_tree().physics_frame


## Waits `seconds` of game time.
func _sim(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _teleport(pos: Vector3) -> void:
	_player.auto_move = null
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(pos.x, 0, pos.z)


func _node(path: String) -> Node:
	return _main.get_node(path)


func _unlock_until(id: StringName) -> void:
	for u in GameState.unlock_order:
		if u.id == id:
			return
		GameState.unlock(u.id)


# ---------------------------------------------------------------- unit tests
func _unit_tests() -> void:
	print("\n[unit] money format, upgrade costs, offline clamp")
	check(GameState.format_money(999) == "$999", "format $999")
	check(GameState.format_money(1200) == "$1.2K", "format $1.2K")
	check(GameState.format_money(34500) == "$34.5K", "format $34.5K")
	check(GameState.format_money(1200000) == "$1.2M", "format $1.2M")
	check(GameState.format_money(3400000000) == "$3.4B", "format $3.4B")
	check(GameState.unlock_order.size() >= 20, "unlock table loaded (%d entries)" % GameState.unlock_order.size())
	check(GameState.upgrade_order.size() == 11, "11 upgrades loaded")

	# Every upgrade: cost follows base x growth^level (2 s.f.) and the stat moves at once.
	var all_ok := true
	for u in GameState.upgrade_order:
		GameState.reset_state()
		GameState.money = 1 << 50
		for lvl in u.max_level:
			var expected := GameState.round_sig(u.base_cost * pow(u.growth, lvl), 2)
			var before_money := GameState.money
			var before_stat := GameState.get_stat(u.stat_key)
			if GameState.upgrade_cost(u, lvl) != expected or not GameState.buy_upgrade(u.id):
				all_ok = false
				print("    cost/buy mismatch: ", u.id, " level ", lvl)
				break
			if before_money - GameState.money != expected:
				all_ok = false
			var after_stat := GameState.get_stat(u.stat_key)
			var limited: bool = Config.STAT_LIMITS.has(u.stat_key) and (
				is_equal_approx(after_stat, Config.STAT_LIMITS[u.stat_key][0]) or is_equal_approx(after_stat, Config.STAT_LIMITS[u.stat_key][1]))
			if not is_equal_approx(after_stat - before_stat, u.effect_per_level) and not limited:
				all_ok = false
				print("    stat mismatch: ", u.id, " level ", lvl, " ", before_stat, " -> ", after_stat)
		if GameState.buy_upgrade(u.id):
			all_ok = false   # must refuse above max level
	check(all_ok, "every upgrade: cost = base x growth^level, stat changes immediately, stops at max")
	GameState.reset_state()
	GameState.money = 1 << 50
	for i in 17:
		GameState.buy_upgrade(&"bigger_basket")
	for i in 10:
		GameState.buy_upgrade(&"running_shoes")
		GameState.buy_upgrade(&"quick_hands")
	check(is_equal_approx(GameState.get_stat("player_capacity"), 40.0), "max capacity is 40")
	check(is_equal_approx(GameState.get_stat("player_speed"), 7.0), "max speed is 7.0 m/s")
	check(is_equal_approx(GameState.get_stat("pickup_interval"), 0.04), "min pick-up interval is 0.04 s")
	GameState.reset_state()

	var cap := GameState.get_stat("offline_cap_hours") * 3600.0
	check(SaveManager.offline_seconds(1000, 900) == 0.0, "offline time ignores clock going backwards")
	check(SaveManager.offline_seconds(1000, 1000 + 86400 * 3) == cap, "offline time capped at %d h" % int(cap / 3600.0))
	check(SaveManager.offline_seconds(1000, 1600) == 600.0, "offline time = now - saved_at")
	var migrated := SaveManager.migrate({"version": 0, "money": 5})
	check(int(migrated["version"]) == Config.SAVE_VERSION, "old save migrates to current version")


# ---------------------------------------------------------------- acceptance
func _test_first_loop() -> void:
	print("\n[accept] fresh save: harvest, stock, serve, collect within 30 s; stack <= capacity; MAX")
	await _fresh(2.0)
	var bot := FarmBot.new()
	bot.main = _main
	bot.player = _player
	add_child(bot)
	var cap := int(GameState.get_stat("player_capacity"))
	var over := false
	var saw_max := false
	var elapsed := 0.0
	var earned_at := -1.0
	var field: Field = _node("World/Fields/CarrotField1")
	var min_ripe := 16
	while elapsed < 30.0:
		await _sim(0.25)
		elapsed += 0.25
		if _player.stack.total() > cap:
			over = true
		if _player.stack.total() == cap and _player.stack._max_label.visible:
			saw_max = true
		min_ripe = mini(min_ripe, field._ripe_count)
		if earned_at < 0.0 and GameState.money > Config.STARTING_MONEY:
			earned_at = elapsed
	bot.queue_free()
	check(earned_at > 0.0, "cash collected from a served customer after %.1f s (limit 30 s)" % earned_at)
	check(not over, "stack never exceeded capacity (%d)" % cap)
	check(saw_max, "MAX label shown on a full stack")
	check(min_ripe < 16, "walking over ripe tiles harvested them")


func _test_mixed_delivery() -> void:
	print("\n[accept] mixed stack: a target only takes what it accepts")
	await _fresh(2.0)
	var shelf: Shelf = _node("World/FarmStand/ShelfCarrot")
	for id: StringName in [&"carrot", &"wheat", &"carrot", &"tomato", &"carrot"]:
		_player.stack.push(id)
	_teleport(shelf.to_global(Vector3(0, 0, -1.3)))
	await _sim(1.5)
	check(shelf.count(&"carrot") == 3 and shelf.total() == 3, "shelf received the 3 carrots only")
	check(_player.stack.count(&"wheat") == 1 and _player.stack.count(&"tomato") == 1 and _player.stack.total() == 2,
		"wheat and tomato stayed on the stack")
	# Target full: transfer pauses and nothing is lost.
	_player.stack.clear()
	for i in 6:
		_player.stack.push(&"carrot")
	await _sim(1.5)
	check(shelf.total() == 8 and _player.stack.total() == 1, "full shelf pauses the transfer (8/8 on shelf, 1 kept)")


func _test_checkout_rules() -> void:
	print("\n[accept] customers: served only when attended; leave after 20 s at an empty shelf")
	await _fresh(4.0)
	var state := {"unhappy": 0, "happy": 0}
	var on_left := func(happy: bool) -> void:
		state["happy" if happy else "unhappy"] += 1
	EventBus.customer_left.connect(on_left)
	_teleport(Vector3(0, 0, 0))
	await _sim(40.0)
	check(state["unhappy"] >= 1, "customer left unhappy after waiting at an empty shelf")
	check(GameState.cash_pad_value == 0 and state["happy"] == 0, "nothing was sold")
	var shelf: Shelf = _node("World/FarmStand/ShelfCarrot")
	var checkout: Checkout = _node("World/FarmStand/Checkout")
	for i in 8:
		shelf.push(&"carrot")
	await _sim(22.0)
	check(not checkout.queue.is_empty() and GameState.cash_pad_value == 0, "customers queue unserved while nobody is at the checkout")
	_teleport(checkout.to_global(Vector3(0, 0, -1.3)))
	await _sim(4.0)
	check(GameState.cash_pad_value > 0 and state["happy"] >= 1, "served as soon as the player stands in the checkout zone")
	EventBus.customer_left.disconnect(on_left)


func _test_partial_payment() -> void:
	print("\n[accept] unlock pads keep partial payments (leaving the pad and save/load)")
	await _fresh(1.0)
	var pad: UnlockPad = _node("World/Pads/Pad_carrot_field_2")
	var u: UnlockData = GameState.unlocks[&"carrot_field_2"]
	GameState.money = 25
	_teleport(pad.global_position)
	await _sim(3.0)
	check(GameState.money == 0 and GameState.remaining_cost(u) == 15, "drained $25 of $40, tag shows $15 left")
	check(not GameState.is_unlocked(&"carrot_field_2"), "not unlocked yet")
	_teleport(Vector3(0, 0, 9.9))
	GameState.add_money(100)
	await _sim(1.0)
	check(GameState.remaining_cost(u) == 15 and GameState.money == 100, "leaving the pad stops the drain and keeps the payment")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.build_save()))
	_main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	SaveManager.apply_save(snapshot, false)
	await _load_main()
	check(GameState.remaining_cost(u) == 15, "partial payment restored from the save")
	pad = _node("World/Pads/Pad_carrot_field_2")
	_teleport(pad.global_position)
	await _sim(3.0)
	check(GameState.is_unlocked(&"carrot_field_2") and GameState.money == 85, "paying the rest unlocks it for exactly $15 more")
	check((_node("World/Fields/CarrotField2") as Node3D).visible, "the new field popped into existence")
	# Walking across a pad must not spend money.
	GameState.money = 1000
	var hut_pad: UnlockPad = _node("World/Pads/Pad_helper_hut")
	_teleport(hut_pad.global_position + Vector3(-3, 0, 0))
	_player.auto_move = hut_pad.global_position + Vector3(4, 0, 0)
	await _sim(2.0)
	_player.auto_move = null
	check(GameState.money == 1000, "walking across a pad spends nothing")


func _test_build_site() -> void:
	print("\n[accept] build sites take only their listed materials and complete when all counts are met")
	await _fresh(1.0)
	_unlock_until(&"wheat_field_2")
	await _sim(0.5)
	var pad: UnlockPad = _node("World/Pads/Pad_wheat_field_2")
	check(pad.is_shown(), "build site pad is visible")
	GameState.money = 5000
	for i in 4:
		GameState.buy_upgrade(&"bigger_basket")
	GameState.money = 400
	for i in 6:
		_player.stack.push(&"carrot")
	for i in 3:
		_player.stack.push(&"wheat")
	_teleport(pad.global_position)
	await _sim(4.0)
	var u: UnlockData = GameState.unlocks[&"wheat_field_2"]
	check(not GameState.is_unlocked(&"wheat_field_2"), "money alone does not complete it")
	check(GameState.material_delivered(u, &"carrot") == 6 and _player.stack.count(&"wheat") == 3, "took 6 carrots, left the wheat")
	for i in 5:
		_player.stack.push(&"carrot")
	await _sim(2.0)
	check(GameState.is_unlocked(&"wheat_field_2"), "completed once 10 carrots + $400 were delivered")
	check(_player.stack.count(&"carrot") == 1 and _player.stack.count(&"wheat") >= 3, "surplus carrot and the wheat were not taken")


func _test_data_driven() -> void:
	print("\n[accept] numbers come from data resources")
	var carrot: ItemData = load("res://data/items/carrot.tres")
	var old_price := carrot.base_price
	carrot.base_price = 7
	check(GameState.price_of(&"carrot") == 7, "changing base_price on carrot.tres changes the sale price")
	carrot.base_price = old_price
	var crop: CropData = load("res://data/crops/carrot.tres")
	check(is_equal_approx(crop.grow_time_s, 5.0) and (_node("World/Fields/CarrotField1") as Field).crop == crop, "fields read grow time from the crop resource")


func _test_full_sequence_and_helpers() -> void:
	print("\n[accept] x20: whole unlock sequence via the debug tools, then helpers run 10 minutes unattended")
	await _fresh(20.0)
	_teleport(Vector3(0, 0, 0))
	var steps := 0
	while DebugOverlay.unlock_next():
		steps += 1
		await _sim(3.0)
	check(GameState.all_unlocked(), "all %d unlocks completed one by one" % steps)
	var helpers := get_tree().get_nodes_in_group("helpers")
	check(helpers.size() == 27, "27 helpers hired (%d)" % helpers.size())
	GameState.add_money(123456)
	for i in 3:
		GameState.buy_upgrade(&"wide_shelves")
		GameState.buy_upgrade(&"bigger_sign")
	var worst_move := 0.0
	var elapsed := 0.0
	while elapsed < 600.0:
		await _sim(5.0)
		elapsed += 5.0
		for h: Helper in helpers:
			if h.state == Helper.State.MOVE_TO_SOURCE or h.state == Helper.State.MOVE_TO_TARGET:
				worst_move = maxf(worst_move, h.state_time)
	var idle: Array = []
	var by_job := {0: 0, 1: 0, 2: 0}
	for h: Helper in helpers:
		if h.loops_done == 0:
			idle.append(h.name)
		by_job[h.job] += h.loops_done
	check(by_job[0] > 0 and by_job[1] > 0 and by_job[2] > 0, "harvesters (%d loops), carriers (%d loops) and the cashier all worked" % [by_job[0], by_job[1]])
	check(idle.is_empty(), "every helper completed its job loop (idle: %s)" % str(idle))
	check(worst_move < 60.0, "no helper stuck while walking (longest walk %.0f s)" % worst_move)
	var stuck_customers := 0
	for c: Customer in get_tree().get_nodes_in_group("customers"):
		if c.global_position.y != 0.0:
			stuck_customers += 1
	check(stuck_customers == 0 and GameState.cash_pad_value > 0, "customers kept buying ($%d waiting on the cash pad)" % GameState.cash_pad_value)
	var sold_out := 0
	for s: Shelf in get_tree().get_nodes_in_group("shelves"):
		if s.total() == 0:
			sold_out += 1
	print("    shelves empty at the end: %d / 10, automated income %.1f $/s" % [sold_out, GameState.automated_income_per_second()])
	check(GameState.automated_income_per_second() > 0.0, "automated income is being tracked")
	for b: ProcessingBuilding in get_tree().get_nodes_in_group("buildings"):
		check(b.cycles_done > 0, "%s processed %d cycles" % [b.name, b.cycles_done])

	print("\n[accept] close and reopen: money, unlocks, upgrades, containers restored; offline earnings capped")
	Engine.time_scale = 1.0
	SaveManager.save_game()
	var money := GameState.money
	var unlocked := GameState.unlocked.size()
	var upgrades := GameState.upgrades.duplicate()
	var cash := GameState.cash_pad_value
	var containers := GameState.collect_containers()
	var rate := GameState.automated_income_per_second()
	_main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	# Pretend the game was closed ten hours ago.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Config.save_path))
	data["saved_at_unix"] = int(Time.get_unix_time_from_system()) - 36000
	var f := FileAccess.open(Config.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	SaveManager.load_game()
	_main = MAIN.instantiate()
	add_child(_main)
	var restored := GameState.collect_containers()   # before anything moves
	_player = _main.get_node("Player")
	for i in 6:
		await get_tree().physics_frame
	check(GameState.money == money and GameState.cash_pad_value == cash, "money ($%d) and cash pad ($%d) restored" % [money, cash])
	check(GameState.unlocked.size() == unlocked and GameState.all_unlocked(), "unlocks restored")
	check(GameState.upgrades == upgrades, "upgrade levels restored")
	check(not containers.is_empty() and JSON.stringify(restored, "", true) == JSON.stringify(containers, "", true), "contents of %d containers restored" % containers.size())
	var cap_seconds := GameState.get_stat("offline_cap_hours") * 3600.0
	# The rate is re-measured from the restored income history.
	rate = GameState.automated_income_per_second()
	var expected := int(Config.OFFLINE_RATE * rate * cap_seconds)
	check(GameState.pending_offline_seconds == cap_seconds, "offline time capped at %.0f h" % (cap_seconds / 3600.0))
	check(GameState.pending_offline_earnings > 0 and absi(GameState.pending_offline_earnings - expected) <= maxi(2, expected / 50),
		"offline earnings = 50%% of automated income x capped time ($%d)" % GameState.pending_offline_earnings)
	check((_node("HUD") as CanvasLayer).get("_welcome").visible, "Welcome back popup is shown")
	check((_node("World/Fields/WheatField1") as Field)._ripe_count == 16, "fields start fully ripe after loading")


func _test_unlimited_money() -> void:
	print("\n[test option] unlimited money")
	GameState.reset_state()
	GameState.money = 250
	GameState.set_unlimited_money(true)
	check(GameState.money == Config.UNLIMITED_MONEY, "wallet is filled")
	var bought := 0
	for u in GameState.upgrade_order:
		while GameState.buy_upgrade(u.id):
			bought += 1
	var total_levels := 0
	for u in GameState.upgrade_order:
		total_levels += u.max_level
	check(bought == total_levels and GameState.money == Config.UNLIMITED_MONEY, "every upgrade bought to max (%d levels), wallet still full" % bought)
	GameState.pay_into(GameState.unlocks[&"carrot_field_2"], 40)
	check(GameState.money == Config.UNLIMITED_MONEY, "paying into a pad does not empty the wallet")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.build_save()))
	SaveManager.apply_save(snapshot, false)
	check(GameState.is_unlimited_money() and GameState.money == Config.UNLIMITED_MONEY, "option survives save/load")
	GameState.set_unlimited_money(false)
	check(GameState.money == 250 and not GameState.is_unlimited_money(), "turning it off restores the real balance ($250)")
	GameState.reset_state()


func _test_corrupt_save() -> void:
	print("\n[accept] corrupted save is backed up and a new game starts")
	_main.queue_free()
	await get_tree().process_frame
	var f := FileAccess.open(Config.save_path, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	SaveManager.load_game()
	check(GameState.money == Config.STARTING_MONEY and GameState.unlocked.size() == 1, "new game started")
	check(FileAccess.file_exists(Config.save_backup_path), "broken file copied to save.bak.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Config.save_backup_path))
	_main = null
