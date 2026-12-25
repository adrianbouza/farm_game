extends Node
## Global data shared by every save slot: settings, the last played slot and
## the chosen language. Stored in profile.json.
## v5: the game is one world. "unlocked_worlds" and "completed_worlds" of older
## profiles are read past and not written back.

signal settings_changed

const VERSION := 1
const GRAPHICS_LEVELS := ["low", "medium", "high"]
## Volume settings: shown and stored as whole numbers from 0 to 100.
const VOLUME_KEYS := ["music_volume", "sfx_volume"]
const VOLUME_STEP := 5
## Play-test 24: "a setting to make the camera closer or more far away". How
## much of the farm the camera shows, as a share of the usual view: 70 is
## closer (things are larger), 130 further away. Stored as a whole number.
const CAMERA_KEY := "camera_distance"
const CAMERA_NEAR := 70
const CAMERA_FAR := 130
const CAMERA_STEP := 10
const DEFAULT_SETTINGS := {
	# Play-test 13: no "joystick" side (it always floats) and no "pace" (the
	# farm's busyness always adapts); old profiles' values are read past.
	"music_volume": 60, "sfx_volume": 80, "vibration": true,
	"graphics": "auto", "show_fps": false,
	# Play-test 3: the small info badges over pads, shelves and outputs.
	"pad_labels": true,
	# Play-test 7: the guide's line at the bottom and the tip cards. Each has a
	# button that turns them off; Settings turns them back on.
	"guide": true,
	"camera_distance": 100,
}

var settings: Dictionary = {}
var last_slot: int = 0
## Language code ("en", "es", ...). "" = not chosen yet: the language screen
## of a later milestone sets it from the device language.
var language: String = ""
## One-time messages waiting to be shown ("v2_migrated").
var notices: Dictionary = {}


## Play-test 13: the game was called "Harvest Haul". On a computer Godot keeps
## a game's files in a folder named after it, so the farms stayed behind in
## the old one: copied over once (the old folder is left as it was).
const OLD_FOLDER_NAME := "Harvest Haul"


func _ready() -> void:
	_bring_old_saves()
	load_profile()


func _bring_old_saves() -> void:
	if not Config.save_enabled or Config.save_dir != "user://" or not OS.has_feature("pc"):
		return     # tests use their own folder; phones and the web keep theirs
	var here := OS.get_user_data_dir()
	var old := here.get_base_dir().path_join(OLD_FOLDER_NAME)
	if old == here or FileAccess.file_exists(here.path_join("profile.json")) or not FileAccess.file_exists(old.path_join("profile.json")):
		return
	DirAccess.make_dir_recursive_absolute(here)
	for f in DirAccess.get_files_at(old):
		DirAccess.copy_absolute(old.path_join(f), here.path_join(f))


func path() -> String:
	return Config.save_dir + "profile.json"


func reset() -> void:
	settings = DEFAULT_SETTINGS.duplicate()
	last_slot = 0
	language = ""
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
			if VOLUME_KEYS.has(k):
				if (st as Dictionary).has(k):
					settings[k] = valid_volume(st[k], int(DEFAULT_SETTINGS[k]))
			elif k == CAMERA_KEY:
				if (st as Dictionary).has(k):
					settings[k] = valid_camera(st[k])
			elif (st as Dictionary).has(k) and typeof(st[k]) == typeof(DEFAULT_SETTINGS[k]) or (typeof(DEFAULT_SETTINGS[k]) == TYPE_INT and typeof((st as Dictionary).get(k)) == TYPE_FLOAT):
				settings[k] = int(st[k]) if typeof(DEFAULT_SETTINGS[k]) == TYPE_INT else st[k]
	last_slot = clampi(int(data.get("last_slot", 0)), 0, Config.SLOT_COUNT)
	var lang: Variant = data.get("language", "")
	language = lang if typeof(lang) == TYPE_STRING else ""
	var n: Variant = data.get("notices", {})
	if typeof(n) == TYPE_DICTIONARY:
		notices = (n as Dictionary).duplicate()


func save_profile() -> void:
	if not Config.save_enabled:
		return
	var data := {
		"version": VERSION, "settings": settings, "last_slot": last_slot,
		"language": language, "notices": notices,
	}
	SaveManager.write_atomic(path(), JSON.stringify(data))


## A stored volume is valid if it is a whole number from 0 to 100 that the
## slider can produce (0, or 5 and up). Anything else, such as a 0-to-1 value
## from an older profile (0.6, or 1 for "on"), a true/false flag, text or a
## number out of range, is reset to the default (music 60, effects 80).
static func valid_volume(value: Variant, fallback: int) -> int:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return fallback
	var f := float(value)
	if is_nan(f) or is_inf(f) or f < 0.0 or f > 100.0 or not is_equal_approx(f, roundf(f)):
		return fallback
	var n := int(roundf(f))
	if n > 0 and n < VOLUME_STEP:
		return fallback
	return n


## A stored camera distance is valid if it is one of the slider's steps (70,
## 80 ... 130). Anything else is the usual view, 100.
static func valid_camera(value: Variant) -> int:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return 100
	var f := float(value)
	if is_nan(f) or is_inf(f) or f < CAMERA_NEAR or f > CAMERA_FAR or not is_equal_approx(f, roundf(f)) or int(roundf(f)) % CAMERA_STEP != 0:
		return 100
	return int(roundf(f))


## The camera's view as a multiple of the usual one (0.7 to 1.3).
func camera_distance() -> float:
	return valid_camera(get_setting(CAMERA_KEY)) / 100.0


func get_setting(key: String) -> Variant:
	return settings.get(key, DEFAULT_SETTINGS.get(key))


func set_setting(key: String, value: Variant) -> void:
	if VOLUME_KEYS.has(key):
		value = clampi(int(value), 0, 100)
	if key == CAMERA_KEY:
		value = clampi(int(value), CAMERA_NEAR, CAMERA_FAR)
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


func set_language(code: String) -> void:
	if language != code:
		language = code
		save_profile()
		settings_changed.emit()


func take_notice(key: String) -> bool:
	if not notices.has(key):
		return false
	notices.erase(key)
	save_profile()
	return true
