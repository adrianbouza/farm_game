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
	# Future: if version < 2: ... (e.g. prestige fields)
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
