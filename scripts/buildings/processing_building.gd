class_name ProcessingBuilding
extends Node3D
## Turns inputs into a higher-value product on a timer.
## Input tray(s) on the left, output pad(s) on the right; runs only while every
## input is present and the output pad has room.

@export var model_id: String = "mill"
@export var recipes: Array[RecipeData] = []
## Unlock id gating each recipe (same index). Empty = available with the building.
@export var recipe_unlock_ids: Array[StringName] = []
@export var grind_sound: bool = false

var trays: Dictionary = {}     # item_id -> PileContainer
var outputs: Dictionary = {}   # item_id -> PileContainer
var cycles_done: int = 0

var _model: Node3D
var _spinner: Node3D
var _active: RecipeData = null
var _timer: float = 0.0
var _round_robin: int = 0
var _badges: Dictionary = {}
var _audio: AudioStreamPlayer3D
var _anim: float = 0.0


func _ready() -> void:
	add_to_group("buildings")
	_model = MeshKit.model(model_id)
	add_child(_model)
	if Models.has(model_id + "_spinner"):
		_spinner = MeshKit.model(model_id + "_spinner")
		_spinner.position = Models.SPINNER_POS.get(model_id, Vector3.ZERO)
		add_child(_spinner)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 2.0, 2.4)
	shape.shape = box
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)

	var input_ids: Array[StringName] = []
	for r in recipes:
		for key in r.inputs:
			if not input_ids.has(StringName(key)):
				input_ids.append(StringName(key))
	for i in input_ids.size():
		var cap := 8
		for r in recipes:
			if r.inputs.has(String(input_ids[i])):
				cap = r.input_cap
		_add_tray(input_ids[i], cap, Vector3(-2.9, 0, (i - (input_ids.size() - 1) * 0.5) * 1.75))
	for j in recipes.size():
		_add_output(recipes[j], Vector3(3.1, 0, (j - (recipes.size() - 1) * 0.5) * 1.9))

	if grind_sound and AudioManager.get_stream("grind") != null:
		_audio = AudioStreamPlayer3D.new()
		_audio.stream = AudioManager.looped(AudioManager.get_stream("grind"))
		_audio.bus = "SFX"
		_audio.unit_size = 5.0
		_audio.max_distance = 16.0
		_audio.volume_db = -6.0
		add_child(_audio)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh_slots())
	_refresh_slots()


func _add_tray(id: StringName, cap: int, pos: Vector3) -> void:
	var tray := PileContainer.new()
	tray.name = "Tray_" + String(id)
	tray.capacity = cap
	tray.grid = Vector2i(3, 3)
	tray.spacing = Vector2(0.38, 0.38)
	tray.base_height = 0.1
	tray.set_item_type(id)
	tray.position = pos
	tray.access_offset = Vector3(-1.2, 0, 0)
	add_child(tray)
	tray.add_child(MeshKit.model("tray"))
	tray.add_child(TransferZone.create(tray, TransferZone.Mode.GIVE, Vector3(1.9, 2.0, 1.7)))
	_attach_badge(tray, id, 1.35)
	trays[id] = tray


func _add_output(recipe: RecipeData, pos: Vector3) -> void:
	var id: StringName = recipe.output.id
	var pad := PileContainer.new()
	pad.name = "Out_" + String(id)
	pad.capacity = recipe.output_cap
	pad.grid = Vector2i(3, 2)
	pad.spacing = Vector2(0.52, 0.5)
	pad.base_height = 0.06
	pad.set_item_type(id)
	pad.position = pos
	pad.access_offset = Vector3(1.35, 0, 0)
	add_child(pad)
	pad.add_child(MeshKit.model("output_pad"))
	pad.add_child(TransferZone.create(pad, TransferZone.Mode.TAKE, Vector3(2.1, 2.0, 1.8)))
	_attach_badge(pad, id, 1.5)
	outputs[id] = pad


func _attach_badge(c: PileContainer, id: StringName, y: float) -> void:
	var badge := Badge.new()
	badge.set_icon(UiKit.item_icon(id))
	badge.position.y = y
	c.add_child(badge)
	_badges[c] = badge
	c.changed.connect(func() -> void: badge.set_count(c.total(), c.get_capacity()))
	badge.set_count(c.total(), c.get_capacity())


func recipe_active(index: int) -> bool:
	if index >= recipe_unlock_ids.size():
		return true
	return GameState.is_unlocked(recipe_unlock_ids[index])


## Shows only the trays/pads that belong to an unlocked recipe slot.
func _refresh_slots() -> void:
	var used := {}
	for i in recipes.size():
		if recipe_active(i):
			used[recipes[i].output.id] = true
			for key in recipes[i].inputs:
				used[StringName(key)] = true
	for id in trays:
		_set_slot(trays[id], used.has(id))
	for id in outputs:
		_set_slot(outputs[id], used.has(id))


func _set_slot(c: PileContainer, on: bool) -> void:
	c.visible = on
	c.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func get_dest_container(id: StringName) -> ItemContainer:
	return trays.get(id)


func get_source_container(id: StringName) -> ItemContainer:
	return outputs.get(id)


func is_working() -> bool:
	return _active != null


func _can_run(index: int) -> bool:
	if not recipe_active(index):
		return false
	var r := recipes[index]
	for key in r.inputs:
		var tray: PileContainer = trays.get(StringName(key))
		if tray == null or tray.count(StringName(key)) < int(r.inputs[key]):
			return false
	var out: PileContainer = outputs[r.output.id]
	return out.total() + r.output_count <= out.get_capacity()


func _start_cycle() -> void:
	for k in recipes.size():
		var index := (_round_robin + k) % recipes.size()
		if not _can_run(index):
			continue
		_round_robin = index + 1
		_active = recipes[index]
		_timer = _active.cycle_time_s
		for key in _active.inputs:
			var tray: PileContainer = trays[StringName(key)]
			for n in int(_active.inputs[key]):
				tray.pop_id(StringName(key))
				Fx.fly_item(StringName(key), tray.last_pop_position, global_position + Vector3(0, 1.7, 0))
		return


func _process(delta: float) -> void:
	if _active == null:
		_start_cycle()
	else:
		_timer -= delta
		if _timer <= 0.0:
			var out: PileContainer = outputs[_active.output.id]
			for n in _active.output_count:
				out.push(_active.output.id, global_position + Vector3(1.2, 0.8, 0))
			cycles_done += 1
			_active = null
			_start_cycle()
	var working := _active != null
	if working:
		_anim += delta
		if _spinner != null:
			_spinner.rotate_y(delta * 2.6)
		var s := sin(_anim * 11.0) * 0.012
		_model.scale = Vector3(1.0 - s, 1.0 + s, 1.0 - s)
	else:
		_model.scale = Vector3.ONE
	if _audio != null and _audio.is_inside_tree():
		if working and not _audio.playing and DisplayServer.get_name() != "headless":
			_audio.play()
		elif not working and _audio.playing:
			_audio.stop()
