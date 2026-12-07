extends Node
## Scene flow above the game: home, save slots, farmer editor, name farm and
## the farm itself. Every path into a farm passes through a save slot.
## v5: there is one world, so a new game goes empty slot -> create your farmer
## -> name your farm -> start farming. Every scene switch happens behind the
## loading screen (scripts/ui/loading_screen.gd), never behind a blank frame.

signal screen_changed(screen: String)

const FRONT_END := "res://menus/front_end.tscn"
const LOADING_SCREEN := "res://scenes/ui/loading_screen.tscn"
const SCREENS := ["home", "slots", "farmer_editor", "name_farm", "settings", "credits"]
## A new game, screen by screen: an empty slot is tapped on the first, the
## last one has the Start farming button. Back goes one step to the left.
const NEW_GAME_STEPS := ["slots", "farmer_editor", "name_farm"]
## Frames the new scene draws under the loading screen before it fades: the
## farm's first frames, which also compile its shaders.
const WARM_FRAMES := 3

## Screen shown by the front end ("game" while a farm is running).
var screen: String = "home"
## New game being put together (nothing is written until "Start farming").
var draft: Dictionary = {}

var _loading: LoadingScreen
var _busy: bool = false
var _pause_reasons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_loading = (load(LOADING_SCREEN) as PackedScene).instantiate()
	add_child(_loading)


## The loading screen (tests, and anything that wants to know it is up).
func loading_screen() -> LoadingScreen:
	return _loading


## Called by the boot scene before the first frame of the game is drawn: the
## loading screen continues the boot splash (same picture) while the home
## screen loads.
func cover_boot() -> void:
	_loading.show_now(false, _last_farmer())


## The farmer of the farm played last (the loading screen shows them).
func _last_farmer() -> Dictionary:
	var look: Variant = SaveManager.summary(ProfileManager.last_slot).get("appearance", {}) if ProfileManager.last_slot > 0 else {}
	return look if typeof(look) == TYPE_DICTIONARY else {}


# ---------------------------------------------------------------- pause
## The tree is paused while any reason is active ("menu", "background").
func set_pause(reason: String, on: bool) -> void:
	if on:
		_pause_reasons[reason] = true
	else:
		_pause_reasons.erase(reason)
	get_tree().paused = not _pause_reasons.is_empty()


func clear_pause() -> void:
	_pause_reasons.clear()
	get_tree().paused = false


# ---------------------------------------------------------------- front end
func in_game() -> bool:
	return screen == "game"


## Switches the front-end screen (loading the front end if a farm is running).
func go(p_screen: String) -> void:
	if not SCREENS.has(p_screen):
		push_warning("Unknown screen: " + p_screen)
		return
	if screen == "game" or get_tree().current_scene == null or get_tree().current_scene.scene_file_path != FRONT_END:
		if _busy:
			return
		screen = p_screen
		_busy = true
		_loading.show_now(false, _last_farmer())
		await _swap_scene(FRONT_END)
		screen_changed.emit(screen)
		await _loading.hide_after_min()
		_busy = false
		return
	screen = p_screen
	screen_changed.emit(screen)


func go_home() -> void:
	draft = {}
	await go("home")


## Begins the new game flow for an empty slot: create your farmer first.
func begin_new_game(slot: int) -> void:
	draft = {"slot": slot, "appearance": AppearanceData.preset(0).to_dict(), "farm_name": ""}
	go(NEW_GAME_STEPS[1])


# ---------------------------------------------------------------- game
## Loads a filled slot and starts the farm. The loading screen is up before
## the save file is even read.
func play_slot(slot: int) -> bool:
	if _busy:
		return false
	if not SaveManager.slot_exists(slot):
		return false
	var look: Variant = SaveManager.summary(slot).get("appearance", {})
	return await _enter_farm(func() -> bool: return SaveManager.load_slot(slot), look if typeof(look) == TYPE_DICTIONARY else {})


## Continue = the most recently played slot.
func continue_game() -> bool:
	var slot := ProfileManager.last_slot
	if not SaveManager.slot_exists(slot):
		return false
	return await play_slot(slot)


## Last step of the new game flow: this is the first write to disk.
func start_farming() -> bool:
	if _busy or draft.is_empty():
		return false
	var d := draft
	var look: Variant = d.get("appearance", {})
	var create := func() -> bool: return SaveManager.create_slot(int(d["slot"]), String(d["farm_name"]), d["appearance"])
	var ok: bool = await _enter_farm(create, look if typeof(look) == TYPE_DICTIONARY else {})
	if ok:
		draft = {}
	return ok


## Loading screen up (this frame), `prepare` (reads or creates the slot),
## the farm loaded in the background, its first frames drawn under the
## screen, then the fade.
func _enter_farm(prepare: Callable, farmer: Dictionary) -> bool:
	_busy = true
	_loading.show_now(true, farmer)
	await _drawn_frame()
	if not prepare.call():
		_loading.hide_now()
		_busy = false
		return false
	var w := GameState.world_data
	screen = "game"
	AudioManager.play_music(w.music)
	await _swap_scene(w.map_scene)
	screen_changed.emit(screen)
	await _loading.hide_after_min()
	_busy = false
	return true


## Pause menu: saves at once, then goes back to the home screen behind the
## loading screen (without tips).
func save_and_return_home() -> void:
	if _busy:
		return
	_busy = true
	# Saved first: the slot's thumbnail is the farm, not the loading screen.
	SaveManager.save_game(true)
	_loading.show_now(false, SaveManager.appearance)
	await _drawn_frame()
	SaveManager.close_slot()
	Engine.time_scale = 1.0
	draft = {}
	screen = "home"
	await _swap_scene(FRONT_END)
	screen_changed.emit(screen)
	await _loading.hide_after_min()
	_busy = false


func can_quit() -> bool:
	return not OS.has_feature("mobile") and not OS.has_feature("web")


func quit() -> void:
	get_tree().quit()


# ---------------------------------------------------------------- scene switch
## Loads `path` in the background (the loading screen's bar follows), makes
## it the current scene and lets it draw its first frames. The loading screen
## is already up and stays up; the caller fades it.
func _swap_scene(path: String) -> void:
	var packed := await _loading.load_scene(path, 0.0, 0.85)
	clear_pause()
	if packed != null:
		get_tree().change_scene_to_packed(packed)
	else:
		get_tree().change_scene_to_file(path)
	_loading.set_progress(0.92)
	# The new scene is in the tree after the next frame.
	await get_tree().process_frame
	await get_tree().process_frame
	for i in WARM_FRAMES:
		await _drawn_frame()
	_loading.set_progress(1.0)


## One frame drawn on screen (a plain frame where nothing is drawn: headless).
func _drawn_frame() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
