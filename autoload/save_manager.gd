extends Node
## Save slots (slots/slot_1.json ... slot_5.json, one farm each), autosave,
## thumbnails, offline time and the migration of the single v2 save file.
## Global data (settings, last slot) lives in ProfileManager.

## Slot being played (0 = none: menus, or a scene started without a slot).
var current_slot: int = 0
var farm_name: String = "My Farm"
var appearance: Dictionary = {}
var play_time_s: float = 0.0
var created_at: int = 0

var _timer: float = 0.0
var _thumb_timer: float = 0.0
var _js_callback: Variant = null   # keeps the JavaScript callback alive on Web


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	appearance = AppearanceData.preset(0).to_dict()
	migrate_legacy()
	if OS.has_feature("web"):
		_js_callback = JavaScriptBridge.create_callback(_on_web_visibility)
		var doc: Variant = JavaScriptBridge.get_interface("document")
		if doc != null:
			doc.addEventListener("visibilitychange", _js_callback)


func _process(delta: float) -> void:
	if get_tree().paused or GameState.world() == null:
		return
	# Real seconds, so a debug time scale does not spam the disk.
	var real := delta / maxf(Engine.time_scale, 0.001)
	play_time_s += real
	_thumb_timer += real
	_timer += real
	if _timer >= Config.AUTOSAVE_INTERVAL:
		_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST:
			save_game(true)
		NOTIFICATION_APPLICATION_PAUSED:
			save_game(true)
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
## AudioManager owns the master-bus mute: it also clears it on resume, on
## focus-in, on any input and from its watchdog, so a missed "resumed"
## notification cannot leave the game silent (v4, Section 3).
func _set_background(hidden: bool) -> void:
	SceneRouter.set_pause("background", hidden)
	AudioManager.set_background(hidden)


# ---------------------------------------------------------------- paths
func slots_dir() -> String:
	return Config.save_dir + "slots/"


func slot_path(n: int) -> String:
	return "%sslot_%d.json" % [slots_dir(), n]


func thumb_path(n: int) -> String:
	return "%sslot_%d.png" % [slots_dir(), n]


func legacy_path() -> String:
	return Config.save_dir + "save.json"


func slot_exists(n: int) -> bool:
	return n >= 1 and n <= Config.SLOT_COUNT and FileAccess.file_exists(slot_path(n))


func first_free_slot() -> int:
	for n in range(1, Config.SLOT_COUNT + 1):
		if not slot_exists(n) or summary(n).is_empty():
			return n
	return 0


## Writes to a temporary file and renames it over the target, so a crash never
## leaves a half-written file behind.
func write_atomic(path: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write " + tmp)
		return false
	f.store_string(text)
	f.close()
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(path)
		if DirAccess.rename_absolute(tmp, path) != OK:
			push_warning("Could not replace " + path)
			return false
	return true


func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	if typeof(json.data) != TYPE_DICTIONARY or not (json.data as Dictionary).has("version"):
		return null
	return json.data


# ---------------------------------------------------------------- save
func build_save() -> Dictionary:
	var done := 0
	for r in GameState.restoration_order:
		if GameState.restoration_done(r.id):
			done += 1
	return {
		"version": Config.SAVE_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		# ---- v3: the slot
		"world_id": String(GameState.world_data.id) if GameState.world_data != null else "",
		"farm_name": farm_name,
		"player_appearance": appearance,
		"play_time_s": int(play_time_s),
		"created_at": created_at,
		"last_played_at": int(Time.get_unix_time_from_system()),
		"progress": {"restorations": done, "restorations_total": GameState.restoration_order.size()},
		# ---- v1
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
		# ---- v4
		"fields": GameState.fields,
		"sold_total": GameState.sold_total,
	}


## Saves the running farm into its slot. `with_thumbnail` forces a fresh
## picture (otherwise one is taken at most every THUMBNAIL_INTERVAL).
func save_game(with_thumbnail: bool = false) -> void:
	if not Config.save_enabled or current_slot <= 0:
		return
	# Only save while a farm scene is running, so containers can be collected.
	if GameState.world() == null:
		return
	if not write_atomic(slot_path(current_slot), JSON.stringify(build_save())):
		return
	if with_thumbnail or _thumb_timer >= Config.THUMBNAIL_INTERVAL or not FileAccess.file_exists(thumb_path(current_slot)):
		_thumb_timer = 0.0
		save_thumbnail()


## 320 x 180 picture of the farm as it looks right now.
func save_thumbnail() -> void:
	if current_slot <= 0 or DisplayServer.get_name() == "headless":
		return
	var tex := get_viewport().get_texture()
	var img := tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		return
	var want := Config.THUMBNAIL_SIZE
	var ratio := float(want.x) / float(want.y)
	var w := img.get_width()
	var h := img.get_height()
	if float(w) / float(h) > ratio:
		var cw := int(h * ratio)
		@warning_ignore("integer_division")
		img = img.get_region(Rect2i((w - cw) / 2, 0, cw, h))
	else:
		var ch := int(w / ratio)
		@warning_ignore("integer_division")
		img = img.get_region(Rect2i(0, (h - ch) / 2, w, ch))
	img.resize(want.x, want.y, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	var tmp := thumb_path(current_slot) + ".tmp"
	if img.save_png(tmp) == OK:
		if DirAccess.rename_absolute(tmp, thumb_path(current_slot)) != OK:
			DirAccess.remove_absolute(thumb_path(current_slot))
			DirAccess.rename_absolute(tmp, thumb_path(current_slot))


# ---------------------------------------------------------------- slots
## What a slot card shows. Empty dictionary = empty (or unreadable) slot.
func summary(n: int) -> Dictionary:
	var parsed: Variant = _read(slot_path(n))
	if parsed == null:
		return {}
	var d: Dictionary = parsed
	var prog: Variant = d.get("progress", {})
	if typeof(prog) != TYPE_DICTIONARY:
		prog = {}
	return {
		"slot": n,
		"farm_name": String(d.get("farm_name", "My Farm")),
		"world_id": String(d.get("world_id", WorldRegistry.DEFAULT_WORLD)),
		"money": int(d.get("money", 0)),
		"hearts": int(d.get("hearts", 0)),
		"play_time_s": int(d.get("play_time_s", 0)),
		"last_played_at": int(d.get("last_played_at", d.get("saved_at_unix", 0))),
		"restorations": int((prog as Dictionary).get("restorations", _count_restorations(d))),
		"restorations_total": int((prog as Dictionary).get("restorations_total", 9)),
		"appearance": d.get("player_appearance", {}),
		"god_mode": bool((d.get("settings", {}) as Dictionary).get("god_mode", false)) if typeof(d.get("settings", {})) == TYPE_DICTIONARY else false,
	}


func _count_restorations(d: Dictionary) -> int:
	var n := 0
	for id in d.get("unlocked", []):
		if String(id).begins_with("restore_"):
			n += 1
	return n


func thumbnail(n: int) -> Texture2D:
	if not FileAccess.file_exists(thumb_path(n)):
		return null
	var img := Image.load_from_file(thumb_path(n))
	return ImageTexture.create_from_image(img) if img != null and not img.is_empty() else null


## Starts a brand new farm in an empty slot and writes it to disk.
func create_slot(n: int, world_id: StringName, p_name: String, p_appearance: Dictionary) -> bool:
	if n < 1 or n > Config.SLOT_COUNT:
		return false
	if slot_exists(n):
		# An unreadable file shows as an empty card: move it aside, keep it.
		if not summary(n).is_empty():
			return false
		_backup_corrupt(n)
	if not GameState.load_world(world_id):
		return false
	current_slot = n
	farm_name = clean_name(p_name)
	appearance = p_appearance.duplicate(true)
	play_time_s = 0.0
	created_at = int(Time.get_unix_time_from_system())
	_timer = 0.0
	_thumb_timer = Config.THUMBNAIL_INTERVAL
	if Config.save_enabled:
		write_atomic(slot_path(n), JSON.stringify(build_save()))
	ProfileManager.set_last_slot(n)
	return true


## Loads a slot into GameState (the farm scene is started by SceneRouter).
func load_slot(n: int) -> bool:
	var parsed: Variant = _read(slot_path(n))
	if parsed == null:
		if FileAccess.file_exists(slot_path(n)):
			_backup_corrupt(n)
		return false
	var data := migrate(parsed as Dictionary)
	GameState.load_world(StringName(String(data.get("world_id", WorldRegistry.DEFAULT_WORLD))))
	current_slot = n
	apply_save(data, true)
	_timer = 0.0
	_thumb_timer = 0.0
	ProfileManager.set_last_slot(n)
	return true


func close_slot() -> void:
	current_slot = 0


## Removes the slot's file and thumbnail only.
func delete_slot(n: int) -> void:
	for p in [slot_path(n), thumb_path(n), slot_path(n) + ".tmp", thumb_path(n) + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if current_slot == n:
		current_slot = 0
	if ProfileManager.last_slot == n:
		ProfileManager.set_last_slot(0)


func rename_slot(n: int, p_name: String) -> void:
	var parsed: Variant = _read(slot_path(n))
	if parsed == null:
		return
	(parsed as Dictionary)["farm_name"] = clean_name(p_name)
	write_atomic(slot_path(n), JSON.stringify(parsed))
	if current_slot == n:
		farm_name = clean_name(p_name)


func set_appearance(p_appearance: Dictionary) -> void:
	appearance = p_appearance.duplicate(true)
	EventBus.appearance_changed.emit()
	save_game()


static func clean_name(p_name: String) -> String:
	var s := p_name.strip_edges().left(Config.FARM_NAME_MAX)
	return s if s != "" else "My Farm"


## "3 h 12 min"
static func format_play_time(seconds: int) -> String:
	@warning_ignore("integer_division")
	var minutes := seconds / 60
	if minutes < 60:
		return "%d min" % minutes
	@warning_ignore("integer_division")
	return "%d h %02d min" % [minutes / 60, minutes % 60]


# ---------------------------------------------------------------- v2 file
## First launch after updating from v2: the single save file moves into slot 1
## (or the first free slot) and its settings into the profile.
func migrate_legacy() -> void:
	if not Config.save_enabled or not FileAccess.file_exists(legacy_path()):
		return
	var parsed: Variant = _read(legacy_path())
	var backup := Config.save_dir + "save_v2_backup.json"
	if parsed == null:
		DirAccess.rename_absolute(legacy_path(), Config.save_dir + "save_v2_corrupt.json")
		return
	var slot := first_free_slot()
	if slot == 0:
		return   # every slot is taken; the old file stays where it is
	var old: Dictionary = parsed
	var st: Variant = old.get("settings", {})
	if typeof(st) == TYPE_DICTIONARY:
		var sd: Dictionary = st
		if sd.has("music"):
			ProfileManager.settings["music_volume"] = ProfileManager.DEFAULT_SETTINGS["music_volume"] if bool(sd["music"]) else 0
		if sd.has("sfx"):
			ProfileManager.settings["sfx_volume"] = ProfileManager.DEFAULT_SETTINGS["sfx_volume"] if bool(sd["sfx"]) else 0
		if sd.has("vibration"):
			ProfileManager.settings["vibration"] = bool(sd["vibration"])
	var data := migrate(old)
	if not write_atomic(slot_path(slot), JSON.stringify(data)):
		return
	DirAccess.rename_absolute(legacy_path(), backup)
	ProfileManager.last_slot = slot
	ProfileManager.notices["v2_migrated"] = slot
	ProfileManager.save_profile()


# ---------------------------------------------------------------- load
## Reloads the current slot (a missing file starts the world from scratch).
func load_game() -> void:
	if current_slot > 0 and load_slot(current_slot):
		return
	GameState.reset_state()


func _backup_corrupt(n: int) -> void:
	push_warning("Slot %d is corrupted; backing it up" % n)
	var bak := "%sslot_%d.bak.json" % [slots_dir(), n]
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bak))
	DirAccess.rename_absolute(slot_path(n), bak)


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
	if version < 3:
		# v2 -> v3: the farm becomes a slot of World 1 with a default farmer.
		data["world_id"] = String(WorldRegistry.DEFAULT_WORLD)
		data["farm_name"] = "My Farm"
		data["player_appearance"] = AppearanceData.preset(0).to_dict()
		data["play_time_s"] = 0
		data["created_at"] = int(data.get("saved_at_unix", int(Time.get_unix_time_from_system())))
		data["last_played_at"] = int(data.get("saved_at_unix", 0))
		version = 3
	if version < 4:
		_migrate_v4(data)
		version = 4
	# Future versions migrate here. Unknown keys are ignored by apply_save().
	data["version"] = version
	return data


## v3 -> v4 (Section 9.2). Nothing the player owned is lost:
## - a field owned in v3 is a fully bought field (no tiles left to buy);
## - "Field 2" purchases no longer exist: their v3 price is paid back;
## - money already paid into something that is now cheaper completes it and
##   the difference is paid back;
## - Bigger Sign levels become Stand Level, Coffee Machine becomes Team Spirit;
## - the new counters (tiles, product stars) start at zero.
func _migrate_v4(data: Dictionary) -> void:
	var w := WorldRegistry.get_world(StringName(String(data.get("world_id", WorldRegistry.DEFAULT_WORLD))))
	if w == null:
		w = WorldRegistry.default_world()
	var money := int(data.get("money", 0))
	var refund := 0
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	var partial: Dictionary = data.get("partial_payments", {}) if typeof(data.get("partial_payments")) == TYPE_DICTIONARY else {}
	var mats: Dictionary = data.get("material_progress", {}) if typeof(data.get("material_progress")) == TYPE_DICTIONARY else {}
	if w != null:
		# Purchases that no longer exist.
		for old_id in w.removed_unlocks:
			var key := String(old_id)
			if owned.has(key):
				owned.erase(key)
				refund += int(w.removed_unlocks[old_id])
			refund += int(partial.get(key, 0))
			partial.erase(key)
			mats.erase(key)
		# Fields: owned in v3 = fully bought in v4.
		var fields := {}
		var bought_fields := {}
		for u in w.unlock_table:
			var path := String(u.target_node)
			if u.kind == &"field":
				bought_fields[path.get_file()] = true
				if owned.has(String(u.id)):
					fields[path.get_file()] = {"full": true}
		# The field a farm starts with has no purchase: it was always owned.
		for crop in w.crops:
			var start_field := String(crop.id).capitalize().replace(" ", "") + "Field1"
			if not bought_fields.has(start_field):
				fields[start_field] = {"full": true}
		data["fields"] = fields
		# Cheaper prices: what was paid over the new price comes back.
		for u in w.unlock_table:
			var key := String(u.id)
			var paid := int(partial.get(key, 0))
			if paid <= 0 or owned.has(key):
				continue
			if paid >= u.money_cost:
				refund += paid - u.money_cost
				partial[key] = u.money_cost
				if u.material_costs.is_empty() and u.heart_cost <= 0:
					owned[key] = true
					partial.erase(key)
		# Renamed upgrades keep their levels.
		var ups: Dictionary = data.get("upgrades", {}) if typeof(data.get("upgrades")) == TYPE_DICTIONARY else {}
		for old_id in w.renamed_upgrades:
			if ups.has(String(old_id)):
				var new_id := String(w.renamed_upgrades[old_id])
				ups[new_id] = maxi(int(ups.get(new_id, 0)), int(ups[String(old_id)]))
				ups.erase(String(old_id))
		for up in w.upgrades:
			if ups.has(String(up.id)):
				ups[String(up.id)] = mini(int(ups[String(up.id)]), up.max_level)
		data["upgrades"] = ups
	data["unlocked"] = owned.keys()
	data["partial_payments"] = partial
	data["material_progress"] = mats
	data["money"] = money + refund
	data["sold_total"] = {}
	var flags: Dictionary = data.get("flags", {}) if typeof(data.get("flags")) == TYPE_DICTIONARY else {}
	if refund > 0:
		flags["v4_refund"] = refund
	data["flags"] = flags


func apply_save(data: Dictionary, with_offline: bool) -> void:
	GameState.reset_state()
	farm_name = clean_name(String(data.get("farm_name", "My Farm")))
	var look: Variant = data.get("player_appearance", {})
	appearance = AppearanceData.from_dict(look if typeof(look) == TYPE_DICTIONARY else {}).to_dict()
	play_time_s = float(data.get("play_time_s", 0))
	created_at = int(data.get("created_at", 0))
	GameState.money = int(data.get("money", GameState.starting_money()))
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
		# Music, sound and vibration are global since v3 (ProfileManager).
		if not ["music", "sfx", "vibration"].has(String(k)):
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
	var fs: Variant = data.get("fields", {})
	if typeof(fs) == TYPE_DICTIONARY:
		for fname in fs:
			var src: Dictionary = fs[fname]
			var tiles: Array = []
			for t in src.get("tiles", []):
				tiles.append(int(t))
			var field_state := {"tiles": tiles, "paid": int(src.get("paid", 0)), "mats": _int_dict(src.get("mats", {}))}
			for flag in ["full", "rewarded"]:
				if bool(src.get(flag, false)):
					field_state[flag] = true
			GameState.fields[String(fname)] = field_state
	GameState.sold_total = _int_dict(data.get("sold_total", {}))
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


## Deletes the current slot's file (tests and tools).
func delete_save() -> void:
	var n := current_slot
	if n > 0:
		delete_slot(n)
		current_slot = n
