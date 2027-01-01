extends Node
## Save slots (slots/slot_1.json ... slot_5.json, one farm each), autosave,
## thumbnails, offline time and the migration of the single v2 save file.
## Global data (settings, last slot) lives in ProfileManager.

## Slot being played (0 = none: menus, or a scene started without a slot).
var current_slot: int = 0
var farm_name: String = "A Miña Leira"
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
		"farm_name": farm_name,
		"player_appearance": appearance,
		"play_time_s": int(play_time_s),
		"created_at": created_at,
		"last_played_at": int(Time.get_unix_time_from_system()),
		"progress": {"restorations": done, "restorations_total": GameState.restoration_order.size(),
			"percent": Achievements.percent(), "complete": Achievements.is_complete()},
		# ---- v1
		"money": GameState.money,
		"unlocked": GameState.unlocked.keys(),
		"partial_payments": GameState.partial_payments,
		"material_progress": GameState.material_progress,
		"upgrades": GameState.upgrades,
		"helper_levels": GameState.helper_levels,
		"shelf_levels": GameState.shelf_levels,
		"upgrade_progress": GameState.upgrade_progress,
		"containers": GameState.collect_containers(),
		"cash_pad_value": GameState.cash_pad_value,
		"income_history": GameState.income_history,
		"settings": GameState.settings,
		# ---- v2
		"hearts": GameState.hearts,
		"busy_level": GameState.busy_level,
		"partial_hearts": GameState.partial_hearts,
		"marcos": GameState.marcos,
		"marco_wait": GameState.marco_wait,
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
		# ---- play-test 3 (optional: older saves load with an empty bar)
		"happiness": GameState.happiness,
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
		"farm_name": clean_name(String(d.get("farm_name", ""))),
		"money": int(d.get("money", 0)),
		"hearts": int(d.get("hearts", 0)),
		"play_time_s": int(d.get("play_time_s", 0)),
		"last_played_at": int(d.get("last_played_at", d.get("saved_at_unix", 0))),
		"restorations": int((prog as Dictionary).get("restorations", _count_restorations(d))),
		"restorations_total": int((prog as Dictionary).get("restorations_total", 9)),
		# v5 (8.5): the completion percentage (-1 on a save made before it existed).
		"percent": int((prog as Dictionary).get("percent", -1)),
		"complete": bool((prog as Dictionary).get("complete", false)),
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
func create_slot(n: int, p_name: String, p_appearance: Dictionary) -> bool:
	if n < 1 or n > Config.SLOT_COUNT:
		return false
	if slot_exists(n):
		# An unreadable file shows as an empty card: move it aside, keep it.
		if not summary(n).is_empty():
			return false
		_backup_corrupt(n)
	if not GameState.load_world():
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
	if int((parsed as Dictionary).get("version", 0)) < 17:
		# (play-test 24) Before the products are renamed all through it, the
		# farm as it was is kept beside the slot, once.
		var before := "%sslot_%d.before_v17.json" % [slots_dir(), n]
		if not FileAccess.file_exists(before):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(slot_path(n)), ProjectSettings.globalize_path(before))
	var data := migrate(parsed as Dictionary)
	# v5: a slot's "world_id" is ignored; every farm is Valverde.
	GameState.load_world()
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
	for p in [slot_path(n), thumb_path(n), slot_path(n) + ".tmp", thumb_path(n) + ".tmp", "%sslot_%d.before_v17.json" % [slots_dir(), n]]:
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


## Play-test 26 (the user: "the default names of the characters and places
## should follow galician namestyle, like Maruxa"): a farm nobody named is
## "A Miña Leira"; one still called by the old default, "My Farm", as well.
static func clean_name(p_name: String) -> String:
	var s := p_name.strip_edges().left(Config.FARM_NAME_MAX)
	return s if s != "" and s != "My Farm" else "A Miña Leira"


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
	if version < 17:
		# First of all, so every step below can speak today's names.
		_migrate_v17(data)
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
		# v2 -> v3: the farm becomes a save slot with a default farmer.
		data["farm_name"] = "A Miña Leira"
		data["player_appearance"] = AppearanceData.preset(0).to_dict()
		data["play_time_s"] = 0
		data["created_at"] = int(data.get("saved_at_unix", int(Time.get_unix_time_from_system())))
		data["last_played_at"] = int(data.get("saved_at_unix", 0))
		version = 3
	if version < 4:
		_migrate_v4(data)
		version = 4
	if version < 5:
		_migrate_v5(data)
		version = 5
	if version < 6:
		_migrate_v6(data)
		version = 6
	if version < 7:
		_migrate_v7(data)
		version = 7
	if version < 8:
		_migrate_v8(data)
		version = 8
	if version < 9:
		_migrate_v9(data)
		version = 9
	if version < 10:
		_migrate_v10(data)
		version = 10
	if version < 11:
		_migrate_v11(data)
		version = 11
	if version < 12:
		_migrate_v12(data)
		version = 12
	if version < 13:
		_migrate_v13(data)
		version = 13
	if version < 14:
		_migrate_v14(data)
		version = 14
	if version < 15:
		_migrate_v15(data)
		version = 15
	if version < 16:
		_migrate_v16(data)
		version = 16
	if version < 17:
		version = 17      # (its renaming ran first, above)
	if version < 18:
		_migrate_v18(data)
		version = 18
	# Future versions migrate here. Unknown keys are ignored by apply_save().
	data["version"] = version
	return data


## v17 -> v18 (play-test 25). Wide Shelves is gone: its levels become sizes of
## every shelf (a shelf has six; what does not fit is paid back at the price
## of the levels that brought it).
## The harvesters and gardeners became field hands (four at most) and the
## lumberjack, the builder and the quarry worker labourers (two): the dearest
## of the old workers become the new ones, each with its own training; the
## others are paid back, hire and training.
const V18_SHELVES := ["bread", "empanada", "cake", "egg", "milk", "cheese", "potato", "corn", "flour", "carrot", "tomato", "kale",
	"sauce", "caldo", "truffle", "wool", "cloth"]
const V18_WIDE_COSTS := [35, 50, 70, 130, 230, 410]
## Version 17's workers, cheapest first: [unlock, node, hiring price].
const V18_FIELD := [["harvester_carrot_1", "HarvesterCarrot1", 30], ["harvester_corn_1", "HarvesterCorn1", 40], ["harvester_tomato_1", "HarvesterTomato1", 130],
	["gardener_1", "Gardener1", 300], ["harvester_potato_1", "HarvesterPotato1", 600], ["harvester_kale_1", "HarvesterKale1", 1200], ["gardener_2", "Gardener2", 2500]]
const V18_YARD := [["lumberjack", "Lumberjack", 180], ["builder", "Builder", 180], ["quarry_worker", "QuarryWorker", 4000]]


## Merges the workers of `old` that the farm has into at most `most` new ones
## ("field_hand_1", "FieldHand1" ...). Returns the money to pay back.
static func _merge_workers(data: Dictionary, old: Array, id_prefix: String, node_prefix: String, most: int) -> int:
	var unlocked: Array = data.get("unlocked", []) if data.get("unlocked") is Array else []
	var levels: Dictionary = data.get("helper_levels", {}) if data.get("helper_levels") is Dictionary else {}
	var partial: Dictionary = data.get("partial_payments", {}) if data.get("partial_payments") is Dictionary else {}
	var back := 0
	var had: Array = []
	for w: Array in old:
		# (money paid in on the pad of a worker not hired yet)
		if partial.has(w[0]):
			back += int(partial[w[0]]) if not partial[w[0]] is Dictionary else int((partial[w[0]] as Dictionary).get("money", 0))
			partial.erase(w[0])
		if unlocked.has(w[0]):
			had.append([w[0], w[1], w[2], clampi(int(levels.get(w[1], 1)), 1, Config.HELPER_LEVEL_MAX)])
		unlocked.erase(w[0])
		levels.erase(w[1])
	var kept := mini(had.size(), most)
	for k in had.size():
		var w: Array = had[k]
		if k >= had.size() - kept:
			var n := k - (had.size() - kept) + 1
			unlocked.append("%s%d" % [id_prefix, n])
			if int(w[3]) > 1:
				levels["%s%d" % [node_prefix, n]] = int(w[3])
			continue
		back += int(w[2])
		var first := maxf(float(Config.HELPER_LEVEL_MIN_COST), float(w[2]) * Config.HELPER_LEVEL_COST)
		for l in range(1, int(w[3])):
			back += GameState.round_sig(first * pow(Config.HELPER_LEVEL_GROWTH, l - 1), 2)
	data["unlocked"] = unlocked
	data["helper_levels"] = levels
	data["partial_payments"] = partial
	return back


func _migrate_v18(data: Dictionary) -> void:
	var paid := _merge_workers(data, V18_FIELD, "field_hand_", "FieldHand", 4) + _merge_workers(data, V18_YARD, "labourer_", "Labourer", 2)
	if paid > 0:
		data["money"] = int(data.get("money", 0)) + paid
	var ups: Dictionary = data.get("upgrades", {}) if data.get("upgrades") is Dictionary else {}
	var wide := clampi(int(ups.get("wide_shelves", 0)), 0, 6)
	ups.erase("wide_shelves")
	if data.get("upgrade_progress") is Dictionary:
		(data["upgrade_progress"] as Dictionary).erase("wide_shelves")
	if wide <= 0:
		return
	var levels: Dictionary = data.get("shelf_levels", {}) if data.get("shelf_levels") is Dictionary else {}
	var lost := 0
	for id: String in V18_SHELVES:
		var own := maxi(int(levels.get(id, 0)), 0)
		lost = maxi(lost, own + wide - Shelf.SIZE_MAX)
		levels[id] = mini(own + wide, Shelf.SIZE_MAX)
	data["shelf_levels"] = levels
	# Sizes that did not fit on some shelf: the last Wide Shelves levels are paid back.
	var back := 0
	for k in clampi(lost, 0, wide):
		back += int(V18_WIDE_COSTS[wide - 1 - k])
	if back > 0:
		data["money"] = int(data.get("money", 0)) + back


## v16 -> v17 (play-test 24: "more Galician products"). Wheat became corn,
## pumpkins potatoes and strawberries kale ("berzas"); the pie is an empanada,
## the jam is caldo and the Jam Cottage the Caldo Pot. Every id, and every
## node name a container is saved under, is renamed: in keys and in values,
## all through the save. What the player typed (the farm's name, the farmer's
## looks, the settings) is left alone.
const V17_KEPT := ["farm_name", "player_appearance", "settings"]
var _v17_rules: Array = []


func _migrate_v17(data: Dictionary) -> void:
	if _v17_rules.is_empty():
		# (an id may follow a capital or a digit, never a small letter)
		_v17_rules.append([RegEx.create_from_string("JamCottage"), "CaldoPot"])
		_v17_rules.append([RegEx.create_from_string("(?<![a-z])jam_cottage(?![a-z])"), "caldo_pot"])
		_v17_rules.append([RegEx.create_from_string("Strawberry"), "Kale"])
		_v17_rules.append([RegEx.create_from_string("(?<![a-z])strawberry(?![a-z])"), "kale"])
		_v17_rules.append([RegEx.create_from_string("Pumpkin"), "Potato"])
		_v17_rules.append([RegEx.create_from_string("(?<![a-z])pumpkin(?![a-z])"), "potato"])
		_v17_rules.append([RegEx.create_from_string("Wheat"), "Corn"])
		_v17_rules.append([RegEx.create_from_string("(?<![a-z])wheat(?![a-z])"), "corn"])
		_v17_rules.append([RegEx.create_from_string("Jam(?![a-z])"), "Caldo"])
		_v17_rules.append([RegEx.create_from_string("(?<![a-z])jam(?![a-z])"), "caldo"])
		_v17_rules.append([RegEx.create_from_string("Pie(?![a-z])"), "Empanada"])
		_v17_rules.append([RegEx.create_from_string("(?<![a-z])pie(?![a-z])"), "empanada"])
	var kept := {}
	for key: String in V17_KEPT:
		if data.has(key):
			kept[key] = data[key]
			data.erase(key)
	var renamed: Dictionary = _v17_value(data)
	data.clear()
	data.merge(renamed)
	data.merge(kept)


func _v17_value(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[_v17_value(key) if key is String or key is StringName else key] = _v17_value(value[key])
		return out
	if value is Array:
		var list: Array = []
		for item: Variant in value:
			list.append(_v17_value(item))
		return list
	if value is String or value is StringName:
		var text := String(value)
		for rule: Array in _v17_rules:
			text = (rule[0] as RegEx).sub(text, rule[1], true)
		return text
	return value


## What a v4 farm paid for things that v5 no longer has (v5 spec, 11.2).
## crop -> [first tile price, tiles a field started with]
const V4_TILES := {"carrot": [5, 4], "corn": [15, 4], "tomato": [60, 4], "potato": [250, 3], "kale": [800, 4]}
const V4_TILE_GROWTH := 1.22
const V4_VEHICLE_REWARD := {"lumber": [1.5, 1], "train": [2.5, 6], "ship": [3.0, 12]}     # multiplier, hearts
const V4_RESTORATION_STAGES := {
	"harbour_dock": [{"mats": {"plank": 150}}, {"mats": {"stone": 100, "brick": 80}}, {"hearts": 20}],
}
const V4_STORAGE := [[6, 30], [12, 100]]        # item types, of each (shed, warehouse)


## v4 -> v5 (Section 11.2). Nothing the player owned is lost:
## - tiles above a field's new maximum are paid back at their v4 price;
## - harvest baskets and gather crates are gone: what was in them moves to the
##   Storage Shed, or is paid at shelf price when it does not fit;
## - helpers that no longer exist (field carriers, second harvesters) are paid
##   back; workshop carriers keep their id and become Runners;
## - the train, cargo ship and lumber truck no longer take orders: an order in
##   progress pays its full reward, and Harbour Dock progress is paid back;
## - the barn stall's shelves moved into the Farm Stand;
## - every farm starts at Busy level 2.
func _migrate_v5(data: Dictionary) -> void:
	var w := GameState.world_data
	data["busy_level"] = 2
	if w == null:
		return
	var price := {}
	for item_id in GameState.items:
		price[String(item_id)] = int(GameState.items[item_id].base_price)
	var refund := 0
	var hearts := 0
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	var partial: Dictionary = data.get("partial_payments", {}) if typeof(data.get("partial_payments")) == TYPE_DICTIONARY else {}
	var mats: Dictionary = data.get("material_progress", {}) if typeof(data.get("material_progress")) == TYPE_DICTIONARY else {}
	var p_hearts: Dictionary = data.get("partial_hearts", {}) if typeof(data.get("partial_hearts")) == TYPE_DICTIONARY else {}
	# Helpers and belts that no longer exist.
	for old_id in w.removed_unlocks:
		var key := String(old_id)
		if owned.has(key):
			owned.erase(key)
			refund += int(w.removed_unlocks[old_id])
		refund += int(partial.get(key, 0))
		partial.erase(key)
		if typeof(mats.get(key)) == TYPE_DICTIONARY:
			for m in mats[key]:
				refund += int(mats[key][m]) * int(price.get(String(m), 0))
		mats.erase(key)
		hearts += int(p_hearts.get(key, 0))
		p_hearts.erase(key)
	# Upgrades that no longer exist (Faster Belts): what was paid comes back.
	refund += _refund_removed_upgrades(data)
	# Fields: the layout changed, so a field remembers how many tiles it owns.
	var fields: Dictionary = data.get("fields", {}) if typeof(data.get("fields")) == TYPE_DICTIONARY else {}
	for crop in w.crops:
		var cid := String(crop.id)
		var fname := cid.capitalize().replace(" ", "") + "Field1"
		if not fields.has(fname) or typeof(fields[fname]) != TYPE_DICTIONARY or not V4_TILES.has(cid):
			continue
		var st: Dictionary = fields[fname]
		var v4_start := int(V4_TILES[cid][1])
		var count := 9999 if bool(st.get("full", false)) else maxi(v4_start, (st.get("tiles", []) as Array).size())
		var paid_from := maxi(0, crop.max_tiles - v4_start)      # bought tiles that still fit
		if not bool(st.get("full", false)):
			# A v3 field ("full") was never paid for tile by tile.
			for k in range(paid_from, count - v4_start):
				refund += Field.tile_price(int(V4_TILES[cid][0]), V4_TILE_GROWTH, k)
		var out := {"count": clampi(count, crop.start_tiles, crop.max_tiles)}
		if count >= crop.max_tiles:
			out["rewarded"] = true
			refund += int(st.get("paid", 0))
			if typeof(st.get("mats")) == TYPE_DICTIONARY:
				for m in st["mats"]:
					refund += int(st["mats"][m]) * int(price.get(String(m), 0))
		else:
			out["paid"] = int(st.get("paid", 0))
			out["mats"] = st.get("mats", {})
			if bool(st.get("rewarded", false)):
				out["rewarded"] = true
		fields[fname] = out
	data["fields"] = fields
	# Containers: baskets and crates empty into storage; stall shelves move.
	var conts: Dictionary = data.get("containers", {}) if typeof(data.get("containers")) == TYPE_DICTIONARY else {}
	var loose := {}
	for key in conts.keys():
		var k := String(key)
		if k.ends_with("/Crate") and (k.begins_with("World/Fields/") or k.begins_with("World/Gather/")):
			if typeof(conts[key]) == TYPE_DICTIONARY:
				for item in conts[key]:
					loose[String(item)] = int(loose.get(String(item), 0)) + int(conts[key][item])
			conts.erase(key)
		elif k.begins_with("World/BarnStall/"):
			conts["World/FarmStand/" + k.trim_prefix("World/BarnStall/")] = conts[key]
			conts.erase(key)
	if owned.has("storage_shed") and not loose.is_empty():
		var tier: Array = V4_STORAGE[1 if owned.has("restore_warehouse") else 0]
		var store: Dictionary = conts.get("storage_shed", {}) if typeof(conts.get("storage_shed")) == TYPE_DICTIONARY else {}
		for item in loose.keys():
			if not store.has(item) and store.size() >= int(tier[0]):
				continue
			var fits := clampi(int(tier[1]) - int(store.get(item, 0)), 0, int(loose[item]))
			if fits > 0:
				store[item] = int(store.get(item, 0)) + fits
				loose[item] = int(loose[item]) - fits
		conts["storage_shed"] = store
	for item in loose:
		refund += int(loose[item]) * int(price.get(String(item), 0))
	data["containers"] = conts
	# Vehicles that no longer call.
	var orders: Dictionary = data.get("orders", {}) if typeof(data.get("orders")) == TYPE_DICTIONARY else {}
	for vid in w.removed_vehicles:
		var key := String(vid)
		if typeof(orders.get(key)) == TYPE_DICTIONARY and String(orders[key].get("state", "")) in ["loading", "arriving"]:
			var value := 0
			var want: Dictionary = orders[key].get("items", {}) if typeof(orders[key].get("items")) == TYPE_DICTIONARY else {}
			for item in want:
				value += int(want[item]) * int(price.get(String(item), 0))
			var pay: Array = V4_VEHICLE_REWARD.get(key, [1.0, 0])
			if String(orders[key].get("state", "")) == "loading":
				refund += int(round(value * float(pay[0])))
				hearts += int(pay[1])
		orders.erase(key)
	data["orders"] = orders
	var bay_cash: Dictionary = data.get("bay_cash", {}) if typeof(data.get("bay_cash")) == TYPE_DICTIONARY else {}
	for key in bay_cash.keys():
		if String(key) != "loading_bay":
			refund += int(bay_cash[key])
			bay_cash.erase(key)
	data["bay_cash"] = bay_cash
	# Restorations that no longer exist.
	var rest: Dictionary = data.get("restoration", {}) if typeof(data.get("restoration")) == TYPE_DICTIONARY else {}
	for rid in w.removed_restorations:
		var key := String(rid)
		var stages: Array = V4_RESTORATION_STAGES.get(key, [])
		var done := stages.size() if owned.has("restore_" + key) else 0
		if typeof(rest.get(key)) == TYPE_DICTIONARY:
			var cur: Dictionary = rest[key]
			done = maxi(done, mini(int(cur.get("stage", 0)), stages.size()))
			if not owned.has("restore_" + key):
				refund += int(cur.get("money", 0))
				hearts += int(cur.get("hearts", 0))
				if typeof(cur.get("mats")) == TYPE_DICTIONARY:
					for m in cur["mats"]:
						refund += int(cur["mats"][m]) * int(price.get(String(m), 0))
		for i in done:
			var stage: Dictionary = stages[i]
			refund += int(stage.get("money", 0))
			hearts += int(stage.get("hearts", 0))
			for m in stage.get("mats", {}):
				refund += int(stage["mats"][m]) * int(price.get(String(m), 0))
		rest.erase(key)
		owned.erase("restore_" + key)
	data["restoration"] = rest
	# v5 (8.3): a v4 farm already has its shelves, so it gets the stand stages
	# that have room for them (nothing a player owns is hidden or lost).
	var shelves := 1
	for u in w.unlock_table:
		if u.kind == &"shelf" and owned.has(String(u.id)):
			shelves += 1
	var slots := 2
	for u in w.unlock_table:
		if u.stage_group == &"stand" and shelves > slots:
			owned[String(u.id)] = true
			slots += int(u.stat_effects.get("shelf_slots", 0))
	data["unlocked"] = owned.keys()
	data["partial_payments"] = partial
	data["material_progress"] = mats
	data["partial_hearts"] = p_hearts
	data["money"] = int(data.get("money", 0)) + refund
	data["hearts"] = int(data.get("hearts", 0)) + hearts
	var flags: Dictionary = data.get("flags", {}) if typeof(data.get("flags")) == TYPE_DICTIONARY else {}
	flags["v5_refund"] = refund
	data["flags"] = flags


## Pays back upgrades that no longer exist and removes them from the save.
static func _refund_removed_upgrades(data: Dictionary) -> int:
	var w := GameState.world_data
	var refund := 0
	var ups: Dictionary = data.get("upgrades", {}) if typeof(data.get("upgrades")) == TYPE_DICTIONARY else {}
	for old_id in w.removed_upgrades:
		var level := int(ups.get(String(old_id), 0))
		var paid: Array = w.removed_upgrades[old_id]
		if level > 0 and not paid.is_empty():
			refund += int(paid[mini(level, paid.size()) - 1])
		ups.erase(String(old_id))
	data["upgrades"] = ups
	return refund


## The workers a save has hired, by node name: today's, and the harvesters,
## gardeners and yard workers of version 17 and before (v18 merges those
## afterwards; the steps before it still have to count them).
static func _hired_workers(owned: Dictionary) -> Array:
	var out: Array = []
	for u in GameState.world_data.unlock_table:
		if u.kind == &"worker" and owned.has(String(u.id)):
			out.append(String(u.target_node).get_file())
	for old: Array in V18_FIELD + V18_YARD:
		if owned.has(old[0]):
			out.append(old[1])
	return out


## v5 -> v6 (play-test 2): helpers level up one by one. The farm-wide Helper
## Boots and Helper Bags are paid back, and every helper already hired starts
## at the level that matches the old pace, so nobody slows down.
func _migrate_v6(data: Dictionary) -> void:
	var w := GameState.world_data
	if w == null:
		return
	var refund := _refund_removed_upgrades(data)
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	var levels: Dictionary = data.get("helper_levels", {}) if typeof(data.get("helper_levels")) == TYPE_DICTIONARY else {}
	for hname: String in _hired_workers(owned):
		levels[hname] = maxi(int(levels.get(hname, 1)), Config.HELPER_LEVEL_MIGRATED)
	data["helper_levels"] = levels
	data["money"] = int(data.get("money", 0)) + refund
	var flags: Dictionary = data.get("flags", {}) if typeof(data.get("flags")) == TYPE_DICTIONARY else {}
	flags["v6_refund"] = refund
	data["flags"] = flags


## v6 -> v7 (play-test 3): upgrades are bought at buildings and workers are
## hired at the Workers Hut, which has room for a few workers per level. Every
## upgrade and worker is kept; the hut gets the Bigger Hut levels it needs for
## the workers already hired, free. Money paid into a worker's pad still counts
## (the hut asks only for the rest).
func _migrate_v7(data: Dictionary) -> void:
	var w := GameState.world_data
	if w == null:
		return
	var hired := 0
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	hired = _hired_workers(owned).size()
	var ups: Dictionary = data.get("upgrades", {}) if typeof(data.get("upgrades")) == TYPE_DICTIONARY else {}
	var base := float(Config.BASE_STATS.get("worker_slots", 3.0))
	var per := 3.0
	var max_level := 0
	for u in w.upgrades:
		if u.id == &"bigger_hut":
			per = u.effect_per_level
			max_level = u.max_level
	var need := 0
	while base + per * need < hired and need < max_level:
		need += 1
	ups["bigger_hut"] = maxi(int(ups.get("bigger_hut", 0)), need)
	data["upgrades"] = ups


## v7 -> v8 (play-test 3): hórreos replace the Storage Shed and the Warehouse.
## Nothing is lost:
## - a farm with the Storage Shed gets one hórreo for every kind of item it
##   held (at least one); a farm with the Warehouse gets every hórreo;
## - the stored items move into those hórreos, one kind each; what does not
##   fit is paid at its base price;
## - money, hearts and materials paid into an unfinished Warehouse come back,
##   and money paid into the Storage Shed's pad goes to the first hórreo's.
## v8 -> v9 (play-test 4): the farmland is ten farm blocks and crops come
## from seed packets. Nothing the player owned is lost:
## - the carrot field becomes Block1; every other crop field (or its zone gate)
##   becomes the next block and that crop's seeds at the Seed Shed;
## - each block keeps as many planted, ripe cells as its field had tiles (up to
##   9, with a full set of harvests); the rest is wild ground to dig;
## - money paid into a crop gate, a field or a field's next tile comes back;
## - journal goals: the zone goals become the seed goals, and a farm that was
##   past the first goals skips the new digging lessons.
const V8_CROP_ZONES := {"corn": "gate_golden_acres", "tomato": "gate_red_rows", "potato": "gate_potato_hollow", "kale": "gate_berry_hill"}


func _migrate_v9(data: Dictionary) -> void:
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	var old_fields: Dictionary = data.get("fields", {}) if data.get("fields") is Dictionary else {}
	var partial: Dictionary = data.get("partial_payments", {}) if data.get("partial_payments") is Dictionary else {}
	var refund := 0
	var starts := {"carrot": 4, "corn": 4, "tomato": 4, "potato": 3, "kale": 4}
	var tiles_of := func(crop: String) -> int:
		var st: Variant = old_fields.get(crop.capitalize() + "Field1")
		if not (st is Dictionary):
			return int(starts.get(crop, 4))
		if int((st as Dictionary).get("count", 0)) > 0:
			return int((st as Dictionary)["count"])
		return ((st as Dictionary).get("tiles", []) as Array).size() + int(starts.get(crop, 4))
	# Money paid towards the next tile of a field comes back.
	for fname in old_fields:
		if old_fields[fname] is Dictionary:
			refund += int((old_fields[fname] as Dictionary).get("paid", 0))
	var block_crops: Array = ["carrot"]
	for crop: String in ["corn", "tomato", "potato", "kale"]:
		var gate: String = V8_CROP_ZONES[crop]
		var field := crop + "_field_1"
		for id: String in [gate, field]:
			refund += int(partial.get(id, 0))
			partial.erase(id)
		if owned.has(gate) or owned.has(field):
			owned["seeds_" + crop] = true
			if owned.has(field):
				block_crops.append(crop)
		owned.erase(gate)
		owned.erase(field)
	var fields := {}
	for k in block_crops.size():
		var crop: String = block_crops[k]
		# (play-test 14: four big cells, each two of the old tiles)
		var n := Field.GRID * Field.GRID
		var planted := mini(n, ceili(int(tiles_of.call(crop)) / float(Field.YIELD)))
		var cells: Array = []
		for i in n:
			# The planted cells are the southern ones (nearest the path).
			cells.append([4, crop, Config.CELL_HARVESTS] if i >= n - planted else [0, "", 0])
		fields["Block%d" % (k + 1)] = {"tiles": [], "paid": 0, "mats": {}, "cells": cells}
		if k > 0:
			owned["block_%d" % (k + 1)] = true
	data["fields"] = fields
	data["partial_payments"] = partial
	data["unlocked"] = owned.keys()
	data["money"] = int(data.get("money", 0)) + refund
	var goals: Array = data.get("goals_done", []) if data.get("goals_done") is Array else []
	var renamed := {"unlock_gate_golden_acres": "unlock_seeds_corn", "unlock_gate_red_rows": "unlock_seeds_tomato",
		"unlock_gate_potato_hollow": "unlock_seeds_potato", "unlock_gate_berry_hill": "unlock_seeds_kale"}
	var out: Array = []
	for g in goals:
		var gs := String(g)
		if gs.begins_with("tiles_"):
			continue
		out.append(renamed.get(gs, gs))
	if not goals.is_empty():
		for g: String in ["counter_dug_3", "counter_composted_3", "counter_planted_3"]:
			if not out.has(g):
				out.append(g)
		if owned.has("block_2") and not out.has("unlock_block_2"):
			out.append("unlock_block_2")
	data["goals_done"] = out
	var flags: Dictionary = data.get("flags", {}) if data.get("flags") is Dictionary else {}
	if refund > 0:
		flags["v9_refund"] = refund
	# The wheelbarrow is now taken and parked at the Farmhouse: an owner starts with it.
	var ups: Dictionary = data.get("upgrades", {}) if data.get("upgrades") is Dictionary else {}
	if int(ups.get("wheelbarrow", 0)) > 0 and not flags.has("vehicle"):
		flags["vehicle"] = "wheelbarrow"
	data["flags"] = flags


## v9 -> v10 (play-test 5). Nothing the player owned is lost:
## - the Egg Packer, its shelf, its runner and its speed upgrade are gone
##   (eggs go straight to their shelf): what was paid for them comes back;
## - egg cartons anywhere on the farm (shelves, hórreos, the packer, an order
##   being loaded) are paid at their old price; an order that asked for
##   cartons is cancelled, and what was already loaded on it is paid;
## - the map changed (the Farmhouse and the market grew, the mill moved to
##   the river, the Workers Hut moved): buildings keep what they held;
## - a farm that was past its first steps skips the new tall-grass lessons.
const V9_CARTON_PRICE := 54


func _migrate_v10(data: Dictionary) -> void:
	var w := GameState.world_data
	var price := {"carton": V9_CARTON_PRICE}
	for item_id in GameState.items:
		price[String(item_id)] = int(GameState.items[item_id].base_price)
	var refund := 0
	var hearts := 0
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	var partial: Dictionary = data.get("partial_payments", {}) if data.get("partial_payments") is Dictionary else {}
	var mats: Dictionary = data.get("material_progress", {}) if data.get("material_progress") is Dictionary else {}
	var p_hearts: Dictionary = data.get("partial_hearts", {}) if data.get("partial_hearts") is Dictionary else {}
	if w != null:
		for old_id in w.removed_unlocks:
			var key := String(old_id)
			if owned.has(key):
				owned.erase(key)
				refund += int(w.removed_unlocks[old_id])
			refund += int(partial.get(key, 0))
			partial.erase(key)
			if mats.get(key) is Dictionary:
				for m in mats[key]:
					refund += int(mats[key][m]) * int(price.get(String(m), 0))
			mats.erase(key)
			hearts += int(p_hearts.get(key, 0))
			p_hearts.erase(key)
		refund += _refund_removed_upgrades(data)
	# Cartons, wherever they lie.
	var conts: Dictionary = data.get("containers", {}) if data.get("containers") is Dictionary else {}
	for cid in conts.keys():
		var counts: Variant = conts[cid]
		if counts is Dictionary and (counts as Dictionary).has("carton"):
			refund += int((counts as Dictionary)["carton"]) * V9_CARTON_PRICE
			(counts as Dictionary).erase("carton")
			if (counts as Dictionary).is_empty():
				conts.erase(cid)
	var orders: Dictionary = data.get("orders", {}) if data.get("orders") is Dictionary else {}
	for key in orders.keys():
		var o: Variant = orders[key]
		if not (o is Dictionary):
			continue
		var items: Dictionary = (o as Dictionary).get("items", {}) if (o as Dictionary).get("items") is Dictionary else {}
		var loaded: Dictionary = (o as Dictionary).get("loaded", {}) if (o as Dictionary).get("loaded") is Dictionary else {}
		if not items.has("carton") and not loaded.has("carton"):
			continue
		for item in loaded:
			refund += int(loaded[item]) * int(price.get(String(item), 0))
		orders[key] = {"state": "cooldown", "t": 2.0, "items": {}, "loaded": {}}
	for book: String in ["sold_total", "production", "produced_total"]:
		if data.get(book) is Dictionary:
			(data[book] as Dictionary).erase("carton")
	data["containers"] = conts
	data["orders"] = orders
	data["partial_payments"] = partial
	data["material_progress"] = mats
	data["partial_hearts"] = p_hearts
	data["unlocked"] = owned.keys()
	data["money"] = int(data.get("money", 0)) + refund
	data["hearts"] = int(data.get("hearts", 0)) + hearts
	var goals: Array = data.get("goals_done", []) if data.get("goals_done") is Array else []
	# A farm that already runs skips the tall-grass lessons and the first-steps guide.
	var built := owned.keys().filter(func(id: Variant) -> bool: return String(id) != "start").size()
	var running := built > 0 or not goals.is_empty()
	if running:
		for g: String in ["produce_cut_grass", "produce_scraps"]:
			if not goals.has(g):
				goals.append(g)
		data["goals_done"] = goals
	var flags: Dictionary = data.get("flags", {}) if data.get("flags") is Dictionary else {}
	if refund > 0:
		flags["v10_refund"] = refund
	if running:
		flags["coach_done"] = true
	data["flags"] = flags


## Play-test 6: the Bakery's recipe pads -> its one-level upgrades.
const V10_RECIPES := {"bakery_empanada": "empanada_recipe", "bakery_cake": "cake_recipe"}
## ... and the Farmhouse wings each workshop now stands in.
const V10_WINGS := {"sauce_kitchen": "house_kitchen", "bakery": "house_bakehouse"}


## v10 -> v11 (play-test 6). A farm that had learnt a recipe on its pad knows
## it as a Bakery upgrade (what was paid on an unfinished recipe pad is paid
## back); a farm that had the Sauce Kitchen or the Bakery gets the Farmhouse
## wing it now stands in, free. The Workers Hut's size follows its Bigger Hut
## level, so it needs nothing.
func _migrate_v11(data: Dictionary) -> void:
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	var ups: Dictionary = data.get("upgrades", {}) if data.get("upgrades") is Dictionary else {}
	var partial: Dictionary = data.get("partial_payments", {}) if data.get("partial_payments") is Dictionary else {}
	var refund := 0
	for old_id: String in V10_RECIPES:
		if owned.has(old_id):
			owned.erase(old_id)
			ups[V10_RECIPES[old_id]] = maxi(1, int(ups.get(V10_RECIPES[old_id], 0)))
		refund += int(partial.get(old_id, 0))
		partial.erase(old_id)
	for workshop: String in V10_WINGS:
		if owned.has(workshop):
			owned[V10_WINGS[workshop]] = true
	var goals: Array = data.get("goals_done", []) if data.get("goals_done") is Array else []
	if goals.has("unlock_bakery_cake"):
		goals.erase("unlock_bakery_cake")
		goals.append("upgrade_cake_recipe")
		data["goals_done"] = goals
	data["unlocked"] = owned.keys()
	data["upgrades"] = ups
	data["partial_payments"] = partial
	data["money"] = int(data.get("money", 0)) + refund


## v11 -> v12 (play-test 7). The Caldo Pot moved into the Farmhouse's new
## Caldo Room: a farm that had it (or had started paying for it) gets the room
## free. The Loom moved into the old cottage, which needs nothing.
func _migrate_v12(data: Dictionary) -> void:
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	var partial: Dictionary = data.get("partial_payments", {}) if data.get("partial_payments") is Dictionary else {}
	if owned.has("caldo_pot") or int(partial.get("caldo_pot", 0)) > 0:
		owned["house_caldo_room"] = true
	data["unlocked"] = owned.keys()


## v13 -> v14 (play-test 19). The Seed Hut has stages of its own; until now
## its look followed the levels of what it sells (one level mended it, two
## built it in stone, four made it fine). A farm keeps the look it had: the
## stages that look took are given to it. (They also set how far its upgrades
## go: levels already bought above that are kept.)
## Play-test 20: a restoration has no rubble to clear any more (its stage 0):
## the ruin is what the building goes up on. A site that had not been cleared
## starts at its first real stage.
## v16 (play-test 23): the farm's land is bought parcel by parcel. A farm
## saved before that had the whole map: it keeps every parcel.
func _migrate_v16(data: Dictionary) -> void:
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	for u: UnlockData in GameState.unlock_order:
		if u.kind == &"land":
			owned[String(u.id)] = true
	data["unlocked"] = owned.keys()


func _migrate_v15(data: Dictionary) -> void:
	var rest: Dictionary = data.get("restoration", {}) if data.get("restoration") is Dictionary else {}
	for id in rest:
		if rest[id] is Dictionary and int((rest[id] as Dictionary).get("stage", 0)) < 1:
			(rest[id] as Dictionary)["stage"] = 1
	data["restoration"] = rest


func _migrate_v14(data: Dictionary) -> void:
	var ups: Dictionary = data.get("upgrades", {}) if data.get("upgrades") is Dictionary else {}
	var n := 0
	for id: String in ["fertiliser", "hardy_seeds", "seed_deals", "golden_crops"]:
		n += int(ups.get(id, 0))
	var stage := 0 if n == 0 else (1 if n < 2 else (2 if n < 4 else 3))
	if stage > int(ups.get("seed_hut_build", 0)):
		ups["seed_hut_build"] = stage
		data["upgrades"] = ups


## Play-test 8: a farm used to start with Block 1; now it is bought on a pad,
## and customers wait for the tutorial. A farm from before has both.
func _migrate_v13(data: Dictionary) -> void:
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	owned["block_1"] = true
	data["unlocked"] = owned.keys()
	var flags: Dictionary = data.get("flags", {}) if data.get("flags") is Dictionary else {}
	flags["coach_done"] = true
	data["flags"] = flags
	var goals: Array = data.get("goals_done", []) if data.get("goals_done") is Array else []
	for g: String in ["unlock_block_1", "counter_planted_3", "counter_stocked_3", "counter_served_1"]:
		if not goals.has(g):
			goals.append(g)
	data["goals_done"] = goals


func _migrate_v8(data: Dictionary) -> void:
	var w := GameState.world_data
	if w == null:
		return
	var price := {}
	for item_id in GameState.items:
		price[String(item_id)] = int(GameState.items[item_id].base_price)
	var horreos: Array[String] = []
	for u in w.unlock_table:
		if String(u.id).begins_with("horreo_"):
			horreos.append(String(u.id))
	horreos.sort()
	var owned := {}
	for id in data.get("unlocked", []):
		owned[String(id)] = true
	var had_shed := owned.has("storage_shed")
	var had_warehouse := owned.has("restore_warehouse")
	owned.erase("storage_shed")
	owned.erase("restore_warehouse")
	var refund := 0
	var hearts := 0
	# The Warehouse project: what was paid into an unfinished one comes back.
	var rest: Dictionary = data.get("restoration", {}) if typeof(data.get("restoration")) == TYPE_DICTIONARY else {}
	if typeof(rest.get("warehouse")) == TYPE_DICTIONARY and not had_warehouse:
		var cur: Dictionary = rest["warehouse"]
		refund += int(cur.get("money", 0))
		hearts += int(cur.get("hearts", 0))
		if typeof(cur.get("mats")) == TYPE_DICTIONARY:
			for m in cur["mats"]:
				refund += int(cur["mats"][m]) * int(price.get(String(m), 0))
	rest.erase("warehouse")
	data["restoration"] = rest
	# The shed's contents, most plentiful first, one kind per hórreo.
	var conts: Dictionary = data.get("containers", {}) if typeof(data.get("containers")) == TYPE_DICTIONARY else {}
	var stored: Dictionary = conts.get("storage_shed", {}) if typeof(conts.get("storage_shed")) == TYPE_DICTIONARY else {}
	conts.erase("storage_shed")
	var kinds: Array = []
	for item in stored:
		if int(stored[item]) > 0:
			kinds.append(String(item))
	kinds.sort_custom(func(a: String, b: String) -> bool:
		return int(stored[a]) > int(stored[b]) or (int(stored[a]) == int(stored[b]) and a < b))
	var grant := 0
	if had_warehouse:
		grant = horreos.size()
	elif had_shed:
		grant = clampi(kinds.size(), 1, horreos.size())
	for i in grant:
		owned[horreos[i]] = true
	var cap := Config.HORREO_CAPACITY
	var slot := 0
	for item: String in kinds:
		var left := int(stored[item])
		while left > 0 and slot < grant:
			var n := mini(left, cap)
			conts[horreos[slot]] = {item: n}
			left -= n
			slot += 1
		refund += left * int(price.get(item, 0))
	data["containers"] = conts
	# Money paid into the Storage Shed's pad counts for the first hórreo.
	var partial: Dictionary = data.get("partial_payments", {}) if typeof(data.get("partial_payments")) == TYPE_DICTIONARY else {}
	if partial.has("storage_shed"):
		if not owned.has(horreos[0]):
			partial[horreos[0]] = int(partial.get(horreos[0], 0)) + int(partial["storage_shed"])
		else:
			refund += int(partial["storage_shed"])
		partial.erase("storage_shed")
	data["partial_payments"] = partial
	# The journal goal changed its target.
	var goals: Array = data.get("goals_done", []) if typeof(data.get("goals_done")) == TYPE_ARRAY else []
	if goals.has("unlock_storage_shed"):
		goals.erase("unlock_storage_shed")
		goals.append("unlock_horreo_1")
	data["goals_done"] = goals
	data["unlocked"] = owned.keys()
	data["money"] = int(data.get("money", 0)) + refund
	data["hearts"] = int(data.get("hearts", 0)) + hearts
	var flags: Dictionary = data.get("flags", {}) if typeof(data.get("flags")) == TYPE_DICTIONARY else {}
	flags["v8_refund"] = refund
	data["flags"] = flags


## v3 -> v4 (Section 9.2). Nothing the player owned is lost:
## - a field owned in v3 is a fully bought field (no tiles left to buy);
## - "Field 2" purchases no longer exist: their v3 price is paid back;
## - money already paid into something that is now cheaper completes it and
##   the difference is paid back;
## - Bigger Sign levels become Stand Level, Coffee Machine becomes Team Spirit;
## - the new counters (tiles, product stars) start at zero.
func _migrate_v4(data: Dictionary) -> void:
	var w := GameState.world_data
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
	farm_name = clean_name(String(data.get("farm_name", "A Miña Leira")))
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
	GameState.helper_levels = _int_dict(data.get("helper_levels", {}))
	GameState.shelf_levels = _int_dict(data.get("shelf_levels", {}))
	# Play-test 20: what was paid towards the next level of each upgrade.
	var paid: Variant = data.get("upgrade_progress", {})
	if typeof(paid) == TYPE_DICTIONARY:
		for id in paid:
			if typeof(paid[id]) == TYPE_DICTIONARY:
				GameState.upgrade_progress[String(id)] = {"money": int((paid[id] as Dictionary).get("money", 0)),
					"mats": _int_dict((paid[id] as Dictionary).get("mats", {}))}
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
	GameState.happiness = clampi(int(data.get("happiness", 0)), 0, Config.HAPPY_BAR_POINTS - 1)
	GameState.busy_level = clampi(int(data.get("busy_level", 2)), 1, 5)
	Adaptive.reset()
	GameState.partial_hearts = _int_dict(data.get("partial_hearts", {}))
	GameState.marcos = _int_dict(data.get("marcos", {}))
	GameState.marco_wait = maxf(0.0, float(data.get("marco_wait", 0.0)))
	var rest: Variant = data.get("restoration", {})
	if typeof(rest) == TYPE_DICTIONARY:
		for id in rest:
			var src: Dictionary = rest[id]
			GameState.restoration[String(id)] = {
				"stage": maxi(1, int(src.get("stage", 1))), "money": int(src.get("money", 0)),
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
			if int(src.get("count", 0)) > 0:
				field_state["count"] = int(src.get("count", 0))
			# Play-test 4: a farm block's cells [state, crop, harvests left].
			if src.get("cells") is Array:
				var cells: Array = []
				for c in src["cells"]:
					if c is Array and (c as Array).size() >= 3:
						cells.append([int(c[0]), String(c[1]), int(c[2])])
				field_state["cells"] = cells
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


## Play-test 8: the most a farm keeps while away (the Night Shift upgrade raises it).
static func offline_money_cap() -> int:
	var caps: Array = Config.OFFLINE_MONEY_CAP
	return int(caps[clampi(int(GameState.upgrades.get(&"night_shift", 0)), 0, caps.size() - 1)])


func offline_seconds(saved_at: int, now: int) -> float:
	if saved_at <= 0:
		return 0.0
	var cap := GameState.get_stat("offline_cap_hours") * 3600.0
	# Negative values (clock changes) are ignored.
	return clampf(float(now - saved_at), 0.0, cap)


func _compute_offline(saved_at: int) -> void:
	var secs := offline_seconds(saved_at, int(Time.get_unix_time_from_system()))
	var earned := int(Config.OFFLINE_RATE * GameState.automated_income_per_second() * secs * GameState.get_stat("offline_mult"))
	GameState.pending_offline_capped = earned > offline_money_cap()
	earned = mini(earned, offline_money_cap())
	GameState.pending_offline_seconds = secs
	GameState.pending_offline_earnings = earned if secs >= 60.0 else 0


## Deletes the current slot's file (tests and tools).
func delete_save() -> void:
	var n := current_slot
	if n > 0:
		delete_slot(n)
		current_slot = n
