class_name LoadingScreen
extends CanvasLayer
## The loading screen (v5, Section 10.3). SceneRouter owns one and puts it up
## whenever a farm is loaded or the home screen comes back, so no blank frame
## is ever shown:
##   - the farm illustration that is also the engine's boot splash
##     (ui/theme/loading_bg.png, painted by devtools/build_loading_bg.gd);
##   - the game logo, the farmer running on the spot with a small stack of
##     carrots, a wooden progress bar and, when asked for, a tip that changes
##     every 4 s;
##   - the bar shows real progress: load_scene() loads on a background thread
##     and reads ResourceLoader's own progress. Where threads do not exist
##     (a single-threaded Web export) it loads the scene's files one by one
##     between frames instead, so the bar still moves with what is loaded;
##   - it is shown at once (show_now), stays for at least 0.8 s and fades out
##     over 0.3 s (hide_after_min).

const BACKGROUND := "res://ui/theme/loading_bg.png"
const MIN_VISIBLE := 0.8
const FADE_OUT := 0.3
const TIP_INTERVAL := 4.0
## Every loading tip, in one place. (Plain English for now; the language
## milestone turns each of these into a translation key.)
const TIPS: Array[String] = [
	"Carry a tall stack: one long trip beats three short ones.",
	"Helpers keep selling while you are away.",
	"Tap anything on the farm to see what it does.",
	"Every building sells its own upgrades: stand on the mat at its door.",
	"Workers are hired on a pad beside their work. A Bigger Hut makes room for more.",
	"The note under your money always shows a good next step.",
	"The farm saves by itself every few seconds.",
	"You can change your outfit any time from the pause menu.",
	"Restore the old buildings to bring the farm back to life.",
]
const BAR_SIZE := Vector2(420, 34)
const CARROTS := 3

## Tests turn this on to take the path used where threads do not exist.
static var force_no_threads: bool = false

var _root: Control
var _box: VBoxContainer
var _logo: TextureRect
var _farmer: CharacterPortrait
var _tip_panel: PanelContainer
var _tip_label: Label
var _bar: Control
var _showing: bool = false
var _hiding: bool = false
var _with_tips: bool = false
var _shown_ms: int = 0
var _target: float = 0.0
var _display: float = 0.0
var _tip_index: int = -1
var _tip_time: float = 0.0
var _fade: Tween
## Files loaded one by one on the no-thread path, held until the scene exists.
var _held: Array = []


## The picture, read from its PNG and not from an imported texture: the
## engine's boot splash already carries that file in the game's data, so the
## exported game holds the picture once (the imported copy is left out of the
## export: export_presets.cfg).
static func background() -> Texture2D:
	if not FileAccess.file_exists(BACKGROUND):
		return null
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(BACKGROUND)) != OK:
		return null
	return ImageTexture.create_from_image(img)


func _init() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP      # nothing under it can be tapped
	_root.theme = UiKit.theme()
	_root.visible = false
	add_child(_root)
	# The boot splash colour, in case the picture is missing.
	var back := ColorRect.new()
	back.color = Color(0.435, 0.69, 0.263)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(back)
	var picture := TextureRect.new()
	picture.name = "Illustration"
	picture.texture = background()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED      # as the boot splash: cover
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(picture)
	var safe := SafeAreaContainer.new()
	safe.extra = Vector4(16, 16, 16, 16)
	_root.add_child(safe)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 10)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(_box)
	_logo = TextureRect.new()
	_logo.name = "Logo"
	_logo.texture = UiKit.tex("logo_sign")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_logo)
	_farmer = CharacterPortrait.new(true, 384)
	_farmer.name = "Farmer"
	_farmer.set_framing("full")
	_farmer.set_yaw(0.95)
	_farmer.run_ratio = 1.0
	_farmer.carry = CharacterRig.Carry.STACK
	_farmer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(_farmer)
	_add_carrots()
	_tip_panel = UiKit.panel("NotePanel")
	_tip_panel.name = "Tip"
	_tip_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_label = UiKit.wrapped("", 17, "", true)
	_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.add_child(_tip_label)
	_box.add_child(_tip_panel)
	_bar = Control.new()
	_bar.name = "Bar"
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	_box.add_child(_bar)
	UiScale.layout_changed.connect(_layout)
	_layout()
	_farmer.set_live(false)
	set_process(false)


## A small stack of carrots on the farmer's back, as in the farm.
func _add_carrots() -> void:
	var scene_path := "res://scenes/items/item_carrot.tscn"
	if not ResourceLoader.exists(scene_path):
		return
	var packed := load(scene_path) as PackedScene
	var holder := Node3D.new()
	holder.name = "Carrots"
	holder.position = Vector3(0, 0.62, -0.44)      # where Player keeps its stack
	_farmer.rig.add_child(holder)
	var data: ItemData = GameState.items.get(&"carrot")
	var step := data.stack_height if data != null else 0.2
	for i in CARROTS:
		var item := packed.instantiate() as Node3D
		item.position = Vector3(0, step * i, 0)
		holder.add_child(item)


func _layout() -> void:
	if _box == null or not is_inside_tree():
		return
	var view := _root.get_viewport_rect().size
	var m := UiKit.safe_margins(_root.get_viewport())
	var free := Vector2(view.x - m.x - m.z - 32.0, view.y - m.y - m.w - 32.0)
	var low := free.y < 460.0      # a phone on its side
	var logo_w := minf(free.x * 0.8, 260.0 if low else 420.0)
	_logo.custom_minimum_size = Vector2(logo_w, logo_w * 300.0 / 720.0)
	_logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bar_w := minf(free.x * 0.86, BAR_SIZE.x)
	_bar.custom_minimum_size = Vector2(bar_w, BAR_SIZE.y)
	_tip_label.custom_minimum_size.x = minf(free.x - 60.0, 440.0)
	# The farmer takes the room the logo, a two-line tip and the bar leave.
	var side := clampf(free.y - logo_w * 300.0 / 720.0 - BAR_SIZE.y - 84.0 - 40.0, 90.0, 280.0)
	_farmer.custom_minimum_size = Vector2(side, side)
	_bar.queue_redraw()


func _draw_bar() -> void:
	var r := Rect2(Vector2.ZERO, _bar.size)
	var frame := StyleBoxFlat.new()
	frame.bg_color = UiKit.WOOD_DARK.darkened(0.25)
	frame.border_color = UiKit.INK
	frame.set_border_width_all(4)
	frame.set_corner_radius_all(int(r.size.y * 0.5))
	frame.anti_aliasing = true
	_bar.draw_style_box(frame, r)
	var inner := r.grow(-7.0)
	var w := inner.size.x * clampf(_display, 0.0, 1.0)
	if w >= inner.size.y:
		var fill := StyleBoxFlat.new()
		fill.bg_color = UiKit.LEAF
		fill.border_color = UiKit.LEAF_DARK
		fill.border_width_bottom = 4
		fill.set_corner_radius_all(int(inner.size.y * 0.5))
		fill.anti_aliasing = true
		_bar.draw_style_box(fill, Rect2(inner.position, Vector2(w, inner.size.y)))
		# A light stripe along the top, like the planks of the HUD.
		_bar.draw_line(inner.position + Vector2(inner.size.y * 0.5, 5.0), inner.position + Vector2(w - inner.size.y * 0.5, 5.0), Color(1, 1, 1, 0.35), 3.0, true)


# ---------------------------------------------------------------- showing
## Puts the screen up at once (no fade in: the next frame drawn is this
## screen). `with_tips`: the rotating tips (farm loading; not for the switch
## back to the home screen). `appearance`: the farmer to show.
func show_now(with_tips: bool = true, appearance: Dictionary = {}) -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
	_hiding = false
	_with_tips = with_tips
	_tip_panel.visible = with_tips
	if with_tips:
		_tip_index = randi() % TIPS.size()
		_tip_label.text = TIPS[_tip_index]
		_tip_time = 0.0
	_farmer.set_look(AppearanceData.from_dict(appearance) if not appearance.is_empty() else AppearanceData.preset(0))
	if not _showing:
		_shown_ms = Time.get_ticks_msec()
		_target = 0.0
		_display = 0.0
	_showing = true
	_root.modulate.a = 1.0
	_root.visible = true
	_farmer.set_live(true)
	_layout()
	_bar.queue_redraw()
	set_process(true)


func is_showing() -> bool:
	return _showing


## True during the 0.3 s fade out.
func is_fading() -> bool:
	return _hiding


## Seconds since show_now().
func visible_time() -> float:
	return (Time.get_ticks_msec() - _shown_ms) / 1000.0 if _showing else 0.0


func tip_text() -> String:
	return _tip_label.text if _showing and _with_tips else ""


## 0 to 1. The bar never goes backwards.
func set_progress(p: float) -> void:
	_target = maxf(_target, clampf(p, 0.0, 1.0))


func progress() -> float:
	return _target


func _process(delta: float) -> void:
	if not _showing:
		return
	if not is_equal_approx(_display, _target):
		_display = move_toward(_display, _target, delta * maxf(1.2, (_target - _display) * 8.0))
		_bar.queue_redraw()
	if _with_tips:
		_tip_time += delta
		if _tip_time >= TIP_INTERVAL:
			_tip_time = 0.0
			_tip_index = (_tip_index + 1) % TIPS.size()
			_tip_label.text = TIPS[_tip_index]


## Waits until the screen has been up for MIN_VISIBLE seconds, then fades it
## out over FADE_OUT seconds.
func hide_after_min() -> void:
	if not _showing or _hiding:
		return
	while _showing and visible_time() < MIN_VISIBLE:
		await get_tree().process_frame
	if not _showing:
		return
	_hiding = true
	_fade = create_tween()
	_fade.set_ignore_time_scale(true)
	_fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade.tween_property(_root, "modulate:a", 0.0, FADE_OUT)
	await _fade.finished
	if _hiding:
		hide_now()


## Takes the screen down at once (a load that failed).
func hide_now() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
	_showing = false
	_hiding = false
	_root.visible = false
	_farmer.set_live(false)
	_held.clear()
	set_process(false)


# ---------------------------------------------------------------- loading
static func threads_available() -> bool:
	return OS.has_feature("threads") and not force_no_threads


## Loads a scene without freezing the screen and moves the bar from `from` to
## `to` with the loader's own progress. Returns null if the file cannot be
## loaded.
func load_scene(path: String, from: float = 0.0, to: float = 0.85) -> PackedScene:
	set_progress(from)
	if ResourceLoader.has_cached(path):
		set_progress(to)
		return load(path) as PackedScene
	if threads_available():
		# One background thread. Sub-threads are left off: they gain little
		# for one scene and are the less travelled path on phones.
		if ResourceLoader.load_threaded_request(path, "PackedScene", false) == OK:
			var got: Array = []
			while true:
				var status := ResourceLoader.load_threaded_get_status(path, got)
				if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					if not got.is_empty():
						set_progress(lerpf(from, to, float(got[0])))
					await get_tree().process_frame
					continue
				if status == ResourceLoader.THREAD_LOAD_LOADED:
					set_progress(to)
					return ResourceLoader.load_threaded_get(path) as PackedScene
				break      # failed: try the plain way below
	return await _load_in_steps(path, from, to)


## No threads: the files the scene needs are loaded one after the other, with
## a frame drawn whenever 12 ms have gone by, then the scene itself (by then a
## quick job). The bar shows how many of the files are in.
func _load_in_steps(path: String, from: float, to: float) -> PackedScene:
	var files: Array = []
	for dep: String in ResourceLoader.get_dependencies(path):
		# "uid::type::path" or a plain path, depending on the file.
		var file := dep.get_slice("::", 2) if dep.contains("::") else dep
		if file.begins_with("uid://"):
			var id := ResourceUID.text_to_id(file)
			file = ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
		if file != "" and ResourceLoader.exists(file):
			files.append(file)
	var last := Time.get_ticks_msec()
	for i in files.size():
		_held.append(load(files[i]))
		set_progress(lerpf(from, to, float(i + 1) / float(files.size() + 1)))
		if Time.get_ticks_msec() - last >= 12:
			await get_tree().process_frame
			last = Time.get_ticks_msec()
	await get_tree().process_frame
	var packed := load(path) as PackedScene
	set_progress(to)
	return packed
