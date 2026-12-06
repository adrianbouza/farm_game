extends Node
## Scene flow above the game: home, save slots, world select, farmer editor,
## name farm and the farm itself, with a short fade between them.
## Every path into a farm passes through a save slot.

signal screen_changed(screen: String)

const FRONT_END := "res://menus/front_end.tscn"
const SCREENS := ["home", "slots", "world_select", "farmer_editor", "name_farm", "settings", "credits"]
const FADE := 0.22

## Screen shown by the front end ("game" while a farm is running).
var screen: String = "home"
## New game being put together (nothing is written until "Start farming").
var draft: Dictionary = {}

var _fade: ColorRect
var _busy: bool = false
var _pause_reasons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color("3a2616")
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)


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
		screen = p_screen
		await _change_scene(FRONT_END)
	else:
		screen = p_screen
	screen_changed.emit(screen)


func go_home() -> void:
	draft = {}
	await go("home")


## Begins the new game flow for an empty slot.
func begin_new_game(slot: int) -> void:
	draft = {"slot": slot, "world_id": String(WorldRegistry.DEFAULT_WORLD),
		"appearance": AppearanceData.preset(0).to_dict(), "farm_name": ""}
	go("world_select")


# ---------------------------------------------------------------- game
## Loads a filled slot and starts its world.
func play_slot(slot: int) -> bool:
	if _busy:
		return false
	if not SaveManager.load_slot(slot):
		return false
	await _enter_world()
	return true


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
	if not SaveManager.create_slot(int(draft["slot"]), StringName(String(draft["world_id"])), String(draft["farm_name"]), draft["appearance"]):
		return false
	draft = {}
	await _enter_world()
	return true


func _enter_world() -> void:
	var w := GameState.world_data
	screen = "game"
	AudioManager.play_music(w.music)
	await _change_scene(w.map_scene)
	screen_changed.emit(screen)


## Pause menu: saves at once, then goes back to the home screen.
func save_and_return_home() -> void:
	if _busy:
		return
	SaveManager.save_game(true)
	await _fade_to(1.0)
	SaveManager.close_slot()
	clear_pause()
	Engine.time_scale = 1.0
	draft = {}
	screen = "home"
	get_tree().change_scene_to_file(FRONT_END)
	await get_tree().process_frame
	await get_tree().process_frame
	screen_changed.emit(screen)
	await _fade_to(0.0)


func can_quit() -> bool:
	return not OS.has_feature("mobile") and not OS.has_feature("web")


func quit() -> void:
	get_tree().quit()


# ---------------------------------------------------------------- fade
func _change_scene(path: String) -> void:
	_busy = true
	await _fade_to(1.0)
	clear_pause()
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	await _fade_to(0.0)
	_busy = false


func _fade_to(alpha: float) -> void:
	if DisplayServer.get_name() == "headless":
		_fade.modulate.a = alpha
		return
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade, "modulate:a", alpha, FADE)
	await tw.finished
	if alpha <= 0.0:
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
