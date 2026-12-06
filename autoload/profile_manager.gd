extends Node
## Global data shared by every save slot: settings, the last played slot and
## which worlds are unlocked/completed. Stored in profile.json.

signal settings_changed

const VERSION := 1
const LANGUAGES := [["en", "English"]]      # list ready for more
const JOYSTICK_MODES := ["floating", "left", "right"]
const GRAPHICS_LEVELS := ["low", "medium", "high"]
const DEFAULT_SETTINGS := {
	"music_volume": 60, "sfx_volume": 80, "vibration": true, "joystick": "floating",
	"graphics": "auto", "show_fps": false, "language": "en",
}

var settings: Dictionary = {}
var last_slot: int = 0
var unlocked_worlds: Dictionary = {}     # world id -> true
var completed_worlds: Dictionary = {}    # world id -> true
## One-time messages waiting to be shown ("v2_migrated").
var notices: Dictionary = {}


func _ready() -> void:
	load_profile()


func path() -> String:
	return Config.save_dir + "profile.json"


func reset() -> void:
	settings = DEFAULT_SETTINGS.duplicate()
	last_slot = 0
	unlocked_worlds = {}
	completed_worlds = {}
	notices = {}


func load_profile() -> void:
	reset()
	if not Config.save_enabled or not FileAccess.file_exists(path()):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path()))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Profile is unreadable; using defaults")
		return
	var data: Dictionary = parsed
	var st: Variant = data.get("settings", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in DEFAULT_SETTINGS:
			if (st as Dictionary).has(k) and typeof(st[k]) == typeof(DEFAULT_SETTINGS[k]) or (typeof(DEFAULT_SETTINGS[k]) == TYPE_INT and typeof((st as Dictionary).get(k)) == TYPE_FLOAT):
				settings[k] = int(st[k]) if typeof(DEFAULT_SETTINGS[k]) == TYPE_INT else st[k]
	last_slot = clampi(int(data.get("last_slot", 0)), 0, Config.SLOT_COUNT)
	for id in data.get("unlocked_worlds", []):
		unlocked_worlds[String(id)] = true
	for id in data.get("completed_worlds", []):
		completed_worlds[String(id)] = true
	var n: Variant = data.get("notices", {})
	if typeof(n) == TYPE_DICTIONARY:
		notices = (n as Dictionary).duplicate()


func save_profile() -> void:
	if not Config.save_enabled:
		return
	var data := {
		"version": VERSION, "settings": settings, "last_slot": last_slot,
		"unlocked_worlds": unlocked_worlds.keys(), "completed_worlds": completed_worlds.keys(),
		"notices": notices,
	}
	SaveManager.write_atomic(path(), JSON.stringify(data))


func get_setting(key: String) -> Variant:
	return settings.get(key, DEFAULT_SETTINGS.get(key))


func set_setting(key: String, value: Variant) -> void:
	if settings.get(key) == value:
		return
	settings[key] = value
	save_profile()
	settings_changed.emit()


## "low", "medium" or "high" ("auto" picks from the device).
func graphics() -> String:
	var g := String(get_setting("graphics"))
	if GRAPHICS_LEVELS.has(g):
		return g
	if OS.has_feature("web"):
		return "medium" if not (OS.has_feature("web_android") or OS.has_feature("web_ios")) else "low"
	if OS.has_feature("mobile"):
		return "medium"
	return "high"


func set_last_slot(n: int) -> void:
	if last_slot != n:
		last_slot = n
		save_profile()


func mark_completed(world_id: StringName) -> void:
	if completed_worlds.has(String(world_id)):
		return
	completed_worlds[String(world_id)] = true
	for w in WorldRegistry.worlds:
		if WorldRegistry.is_unlocked(w):
			unlocked_worlds[String(w.id)] = true
	save_profile()


func take_notice(key: String) -> bool:
	if not notices.has(key):
		return false
	notices.erase(key)
	save_profile()
	return true
