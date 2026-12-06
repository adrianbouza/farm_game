extends Node
## The front end: a live showcase of World 1 in the background and one menu
## screen on top (home, save slots, world select, farmer editor, name farm).
## SceneRouter decides which screen is shown.

const SCREEN_SCENES := {
	"home": "res://menus/home.tscn", "slots": "res://menus/save_slots.tscn", "world_select": "res://menus/world_select.tscn",
	"farmer_editor": "res://menus/farmer_editor.tscn", "name_farm": "res://menus/name_farm.tscn",
}

var _ui: Control
var _safe: SafeAreaContainer
var _device: String = ""
var _screens: Dictionary = {}
var _current: Control
var _shade: ColorRect


func _ready() -> void:
	var w := WorldRegistry.default_world()
	if w != null and w.showcase_scene != "" and ResourceLoader.exists(w.showcase_scene):
		# The showcase uses the palette of its own world.
		if GameState.world_data != w:
			GameState.load_world(w.id)
		add_child((load(w.showcase_scene) as PackedScene).instantiate())
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.theme = UiKit.theme()
	layer.add_child(_ui)
	# Darkens the showcase a little behind the busier screens.
	_shade = ColorRect.new()
	_shade.color = Color(0.18, 0.11, 0.06, 0.0)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_shade)
	# Every screen lives inside the safe area.
	_safe = SafeAreaContainer.new()
	_ui.add_child(_safe)
	_device = UiScale.device
	UiScale.layout_changed.connect(_on_layout_changed)
	SceneRouter.screen_changed.connect(_show)
	_show(SceneRouter.screen)


## Screens are built for a phone or for a tablet/desktop. If the kind of
## device changes (a desktop window dragged across the threshold), they are
## built again; a rotation only re-lays them out.
func _on_layout_changed() -> void:
	if UiScale.device == _device:
		return
	_device = UiScale.device
	for key in _screens:
		(_screens[key] as Node).queue_free()
	_screens.clear()
	_current = null
	_show(SceneRouter.screen)


func current_screen() -> Control:
	return _current


func _show(screen: String) -> void:
	if screen == "game":
		return
	# Settings and credits are cards on top of the home screen.
	var overlay := ""
	if screen == "settings" or screen == "credits":
		overlay = screen
		screen = "home"
	if not SCREEN_SCENES.has(screen):
		return
	if not _screens.has(screen):
		var node: Control = (load(SCREEN_SCENES[screen]) as PackedScene).instantiate()
		node.visible = false
		_safe.add_child(node)
		_screens[screen] = node
	var next: Control = _screens[screen]
	if next != _current:
		if _current != null:
			_current.visible = false
		_current = next
		next.visible = true
		next.modulate.a = 0.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(next, "modulate:a", 1.0, 0.18)
		tw.tween_property(_shade, "color:a", 0.0 if screen == "home" else 0.4, 0.18)
	if next.has_method("refresh"):
		next.call("refresh")
	if overlay != "" and next.has_method("open_overlay"):
		next.call("open_overlay", overlay)
