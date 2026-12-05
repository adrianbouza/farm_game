extends Node
## JSON save/load at user://save.json, autosave, offline time.

var _timer: float = 0.0
var _js_callback: Variant = null   # keeps the JavaScript callback alive on Web


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_game()
	if OS.has_feature("web"):
		_js_callback = JavaScriptBridge.create_callback(_on_web_visibility)
		var doc: Variant = JavaScriptBridge.get_interface("document")
		if doc != null:
			doc.addEventListener("visibilitychange", _js_callback)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	# Real seconds, so a debug time scale does not spam the disk.
	_timer += delta / maxf(Engine.time_scale, 0.001)
	if _timer >= Config.AUTOSAVE_INTERVAL:
		_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST:
			save_game()
		NOTIFICATION_APPLICATION_PAUSED:
			save_game()
			_set_background(true)
		NOTIFICATION_APPLICATION_RESUMED:
			_set_background(false)


func _on_web_visibility(_args: Array) -> void:
	var doc: Variant = JavaScriptBridge.get_interface("document")
	var hidden: bool = doc != null and bool(doc.hidden)
	if hidden:
		save_game()
	_set_background(hidden)


## Pause the simulation and mute audio while the app/tab is in the background.
func _set_background(hidden: bool) -> void:
	get_tree().paused = hidden
	AudioServer.set_bus_mute(0, hidden)


# ---------------------------------------------------------------- save
func build_save() -> Dictionary:
	return {
		"version": Config.SAVE_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"money": GameState.money,
		"unlocked": GameState.unlocked.keys(),
		"partial_payments": GameState.partial_payments,
		"material_progress": GameState.material_progress,
		"upgrades": GameState.upgrades,
		"containers": GameState.collect_containers(),
		"cash_pad_value": GameState.cash_pad_value,
		"income_history": GameState.income_history,
		"settings": GameState.settings,
		# ---- v2
		"hearts": GameState.hearts,
		"partial_hearts": GameState.partial_hearts,
		"restoration": GameState.restoration,
		"pens": GameState.pens,
		"orders": GameState.orders,
		"goals_done": GameState.goals_done.keys(),
		"production": GameState.production,
		"produced_total": GameState.produced_total,
		"counters": GameState.counters,
		"bay_cash": GameState.bay_cash,
		"flags": GameState.flags,
	}


func save_game() -> void:
	if not Config.save_enabled:
		return
	# Only save while a farm scene is running, so containers can be collected.
	if GameState.world() == null:
		return
	var f := FileAccess.open(Config.save_path, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write save file")
		return
	f.store_string(JSON.stringify(build_save()))
	f.close()


# ---------------------------------------------------------------- load
func load_game() -> void:
	GameState.reset_state()
	if not Config.save_enabled or not FileAccess.file_exists(Config.save_path):
		return
	var text := FileAccess.get_file_as_string(Config.save_path)
	var json := JSON.new()
	var parsed: Variant = json.data if json.parse(text) == OK else null
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed as Dictionary).has("version"):
		_backup_corrupt(text)
		return
	apply_save(migrate(parsed as Dictionary), true)


func _backup_corrupt(text: String) -> void:
	push_warning("Save file is corrupted; backing it up and starting a new game")
	var f := FileAccess.open(Config.save_backup_path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Config.save_path))


## Upgrades an old save dictionary to the current format, one version at a time.
func migrate(data: Dictionary) -> Dictionary:
	var version := int(data.get("version", 0))
	if version < 1:
		# v0 (pre-release) had no settings or income history.
		data["settings"] = data.get("settings", {})
		data["income_history"] = data.get("income_history", [])
		version = 1
	if version < 2:
		# v1 -> v2: money, unlocks, upgrades and containers are kept as they are.
		# Hearts start at 0, every restoration site starts at its first stage,
		# and the farm gets a one-time welcome gift for the first project.
		data["hearts"] = 0
		data["restoration"] = {}
		data["money"] = int(data.get("money", 0)) + Config.WELCOME_GIFT_MONEY
		var conts: Dictionary = data.get("containers", {})
		conts["gift_crate"] = {"log": Config.WELCOME_GIFT_LOGS}
		data["containers"] = conts
		data["flags"] = {"welcome_gift": true, "show_v2_welcome": true}
		version = 2
	# Future versions migrate here. Unknown keys are ignored by apply_save().
	data["version"] = version
	return data


func apply_save(data: Dictionary, with_offline: bool) -> void:
	GameState.reset_state()
	GameState.money = int(data.get("money", Config.STARTING_MONEY))
	for id in data.get("unlocked", []):
		GameState.unlocked[String(id)] = true
	GameState.partial_payments = _int_dict(data.get("partial_payments", {}))
	var mats: Dictionary = data.get("material_progress", {})
	for id in mats:
		GameState.material_progress[String(id)] = _int_dict(mats[id])
	GameState.upgrades = _int_dict(data.get("upgrades", {}))
	var conts: Dictionary = data.get("containers", {})
	for id in conts:
		GameState.saved_containers[String(id)] = _int_dict(conts[id])
	GameState.cash_pad_value = int(data.get("cash_pad_value", 0))
	GameState.income_history = []
	for v in data.get("income_history", []):
		GameState.income_history.append(float(v))
	var st: Dictionary = data.get("settings", {})
	for k in st:
		GameState.settings[String(k)] = st[k]
	# Older builds called the test option "Unlimited money".
	if GameState.settings.has("unlimited_money"):
		var was_on := bool(GameState.settings["unlimited_money"])
		GameState.settings["god_mode"] = was_on or bool(GameState.settings.get("god_mode", false))
		for old in ["money", "hearts"]:
			if GameState.settings.has(old + "_before_unlimited"):
				GameState.settings[old + "_before_god_mode"] = GameState.settings[old + "_before_unlimited"]
				GameState.settings.erase(old + "_before_unlimited")
		GameState.settings.erase("unlimited_money")
	# ---- v2 (all optional so older and newer saves both load)
	GameState.hearts = int(data.get("hearts", 0))
	GameState.partial_hearts = _int_dict(data.get("partial_hearts", {}))
	var rest: Variant = data.get("restoration", {})
	if typeof(rest) == TYPE_DICTIONARY:
		for id in rest:
			var src: Dictionary = rest[id]
			GameState.restoration[String(id)] = {
				"stage": int(src.get("stage", 0)), "money": int(src.get("money", 0)),
				"hearts": int(src.get("hearts", 0)), "mats": _int_dict(src.get("mats", {}))}
	for key in ["pens", "orders", "production"]:
		var d: Variant = data.get(key, {})
		if typeof(d) == TYPE_DICTIONARY:
			GameState.set(key, (d as Dictionary).duplicate(true))
	for id in data.get("goals_done", []):
		GameState.goals_done[String(id)] = true
	GameState.produced_total = _int_dict(data.get("produced_total", {}))
	GameState.counters = _int_dict(data.get("counters", {}))
	GameState.bay_cash = _int_dict(data.get("bay_cash", {}))
	var fl: Variant = data.get("flags", {})
	if typeof(fl) == TYPE_DICTIONARY:
		GameState.flags = (fl as Dictionary).duplicate()
	var saved_at := int(data.get("saved_at_unix", 0))
	if with_offline and saved_at > 0:
		GameState.offline_elapsed = maxf(0.0, float(int(Time.get_unix_time_from_system()) - saved_at))
	GameState.invalidate_stats()
	if with_offline:
		_compute_offline(int(data.get("saved_at_unix", 0)))


func _int_dict(src: Variant) -> Dictionary:
	var out := {}
	if typeof(src) == TYPE_DICTIONARY:
		for k in src:
			out[String(k)] = int(src[k])
	return out


func offline_seconds(saved_at: int, now: int) -> float:
	if saved_at <= 0:
		return 0.0
	var cap := GameState.get_stat("offline_cap_hours") * 3600.0
	# Negative values (clock changes) are ignored.
	return clampf(float(now - saved_at), 0.0, cap)


func _compute_offline(saved_at: int) -> void:
	var secs := offline_seconds(saved_at, int(Time.get_unix_time_from_system()))
	var earned := int(Config.OFFLINE_RATE * GameState.automated_income_per_second() * secs)
	GameState.pending_offline_seconds = secs
	GameState.pending_offline_earnings = earned if secs >= 60.0 else 0


func delete_save() -> void:
	if FileAccess.file_exists(Config.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Config.save_path))


## Wipes progress and restarts the farm scene.
func reset_game() -> void:
	delete_save()
	GameState.reset_state()
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()
