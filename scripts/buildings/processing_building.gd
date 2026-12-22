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
@export var display_name: String = ""
@export_multiline var description: String = ""
## Optional stat that divides the cycle time (e.g. "mill_speed_mult").
@export var speed_stat: String = ""
@export var collider_size: Vector3 = Vector3(2.8, 2.0, 2.4)
## Where the input trays and the products stand (play-test 5: closer in for the
## oven and the range in the Farmhouse kitchen).
@export var tray_x: float = -2.9
@export var tray_pitch: float = 2.0
@export var out_x: float = 3.1
## Play-test 22: how far along +z the middle row of trays and tables lies from
## the machine (the Bakery's oven stands back against a wall, its rows in the
## room in front of it).
@export var rows_z: float = 0.0
## Play-test 13: the upgrades whose levels rebuild it (BuildingLook); empty =
## it always looks the same.
@export var look_upgrades: PackedStringArray = PackedStringArray()
## Play-test 22 (the Well): nothing is made ahead. It has a pad in place of a
## rack: a bucket is drawn while someone stands on it, the farmer or a worker,
## one after the other, each taking a cycle. Nobody there, no buckets.
@export var on_demand: bool = false

const DRAW_ZONE := Vector3(1.9, 2.0, 1.9)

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
var _status: StatusIcon
var _slow: float = 0.0
var _look: int = -1
var _draw_zone: TransferZone
var _draw_border: PadBorder


func _ready() -> void:
	add_to_group("buildings")
	add_to_group("item_sources")
	add_to_group("producers")
	_build_model()
	if not look_upgrades.is_empty():
		EventBus.upgrade_bought.connect(func(_id: StringName, _lv: int) -> void: _on_upgrade())
		EventBus.pads_changed.connect(_build_model)
	if Models.has(model_id + "_spinner"):
		_spinner = MeshKit.model(model_id + "_spinner")
		_spinner.position = Models.SPINNER_POS.get(model_id, Vector3.ZERO)
		add_child(_spinner)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = collider_size
	shape.shape = box
	shape.position.y = collider_size.y * 0.5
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
		# Columns of three, so adding recipes never moves the existing trays.
		@warning_ignore("integer_division")
		var col := i / 3
		var in_col := mini(input_ids.size() - col * 3, 3)
		_add_tray(input_ids[i], cap, Vector3(tray_x - col * tray_pitch, 0, rows_z + (i % 3 - (in_col - 1) * 0.5) * 1.75))
	# Play-test 3: columns of three like the trays (the Bakery's three products
	# stand in one row behind it instead of sticking out in a second column).
	for j in recipes.size():
		@warning_ignore("integer_division")
		var col := j / 3
		var in_col := mini(recipes.size() - col * 3, 3)
		_add_output(recipes[j], Vector3(out_x + col * 2.3, 0, rows_z + (j % 3 - (in_col - 1) * 0.5) * 1.9))
	_status = StatusIcon.attach(self, 3.6)
	Tappable.attach(self, Vector3(3.0, 2.6, 2.6), _info)

	if grind_sound and AudioManager.get_stream("grind") != null:
		_audio = AudioStreamPlayer3D.new()
		_audio.stream = AudioManager.looped(AudioManager.get_stream("grind"))
		_audio.bus = "SFX"
		_audio.unit_size = 5.0
		_audio.max_distance = 16.0
		_audio.volume_db = -6.0
		add_child(_audio)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh_slots())
	EventBus.upgrade_bought.connect(func(_id: StringName, _lvl: int) -> void: _refresh_slots())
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
	pad.set_item_type(id)
	pad.position = pos
	pad.access_offset = Vector3(1.35, 0, 0)
	if on_demand:
		# No rack: a tile with the bucket on it, its border filling as one comes up.
		pad.capacity = 1
		pad.on_demand = true
		pad.access_offset = Vector3.ZERO
		add_child(pad)
		var tile := PadTile.make(PadTile.STANDARD, "seed")
		tile.set_icon(UiKit.item_icon(id))
		pad.add_child(tile)
		_draw_border = PadBorder.make(PadTile.STANDARD)
		_draw_border.name = "Border"
		_draw_border.follow_rate = 60.0
		pad.add_child(_draw_border)
		tile.border = _draw_border
		_draw_zone = TransferZone.create(pad, TransferZone.Mode.TAKE, DRAW_ZONE, false)
		pad.add_child(_draw_zone)
		outputs[id] = pad
		return
	add_child(pad)
	# Play-test 3: on furniture that suits the product (a pallet of planks, a table of bread...).
	Furniture.dress_output(pad, id)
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
	if index >= recipe_unlock_ids.size() or recipe_unlock_ids[index] == &"":
		return true
	# Play-test 6: a recipe is an upgrade bought at the building.
	if GameState.upgrade_defs.has(recipe_unlock_ids[index]):
		return GameState.get_upgrade_level(recipe_unlock_ids[index]) > 0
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


func produced_items() -> Array:
	var out: Array = []
	for i in recipes.size():
		if recipe_active(i):
			out.append(recipes[i].output.id)
	return out


func cycle_time(r: RecipeData) -> float:
	return r.cycle_time_s / maxf(GameState.get_stat(speed_stat), 0.1) if speed_stat != "" else r.cycle_time_s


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
	if on_demand:
		return out.total() == 0 and someone_waits(r.output.id)
	return out.total() + r.output_count <= out.get_capacity()


## Play-test 22: someone stands at the pad for `id`: the farmer with room in
## the basket, or a worker who came to load it.
func someone_waits(id: StringName) -> bool:
	var out: PileContainer = outputs.get(id)
	if out == null or not out.is_visible_in_tree():
		return false
	if _draw_zone != null and not _draw_zone.hold:
		for b in _draw_zone.get_overlapping_bodies():
			var st: ItemStack = b.get("stack")
			if st != null and st.has_space_for(id):
				return true
	for h in get_tree().get_nodes_in_group("helpers"):
		if h is Helper and (h as Helper).waiting_at(out):
			return true
	return false


## How far the bucket is up (0 to 1; 0 while nothing is drawn).
func draw_progress() -> float:
	return clampf(1.0 - _timer / maxf(cycle_time(_active), 0.01), 0.0, 1.0) if _active != null else 0.0


func _start_cycle() -> void:
	for k in recipes.size():
		var index := (_round_robin + k) % recipes.size()
		if not _can_run(index):
			continue
		_round_robin = index + 1
		_active = recipes[index]
		_timer = cycle_time(_active)
		for key in _active.inputs:
			var tray: PileContainer = trays[StringName(key)]
			for n in int(_active.inputs[key]):
				tray.pop_id(StringName(key))
				Fx.fly_item(StringName(key), tray.last_pop_position, global_position + Vector3(0, 1.7, 0))
		return


func _process(delta: float) -> void:
	if on_demand and _active != null and not someone_waits(_active.output.id):
		_active = null          # (they walked off: the bucket goes back down)
	if _draw_border != null:
		var on_pad := false
		for b in _draw_zone.get_overlapping_bodies():
			on_pad = on_pad or b is Player
		_draw_border.show_state(on_pad, on_pad and _active != null, draw_progress())
	if _active == null:
		_start_cycle()
	else:
		_timer -= delta
		if _timer <= 0.0:
			var out: PileContainer = outputs[_active.output.id]
			for n in _active.output_count:
				out.push(_active.output.id, global_position + Vector3(1.2, 0.8, 0))
			GameState.record_production(_active.output.id, _active.output_count)
			cycles_done += 1
			_active = null
			_start_cycle()
	var working := _active != null
	if _spinner != null:
		# The water wheel turns with the river all day, faster while it grinds.
		var idle: float = Models.SPINNER_ALWAYS.get(model_id, 0.0)
		var turn := 2.6 if working else idle
		if Models.SPINNER_ALWAYS.has(model_id) and working:
			turn = idle * 2.2
		if turn > 0.0:
			_spinner.rotate_object_local(Models.SPINNER_AXIS.get(model_id, Vector3.UP), delta * turn)
	if working:
		_anim += delta
		var s := sin(_anim * 11.0) * 0.012
		_model.scale = Vector3(1.0 - s, 1.0 + s, 1.0 - s)
	else:
		_model.scale = Vector3.ONE
	_slow += delta
	if _slow >= 0.5:
		_slow = 0.0
		_status.set_kind(_status_kind())
	if _audio != null and _audio.is_inside_tree():
		if working and not _audio.playing and DisplayServer.get_name() != "headless":
			_audio.play()
		elif not working and _audio.playing:
			_audio.stop()


## Why the building is idle, for the status icon and the info card.
func _status_kind() -> StatusIcon.Kind:
	if _active != null or on_demand:
		return StatusIcon.Kind.NONE
	var any_full := false
	for i in recipes.size():
		if not recipe_active(i):
			continue
		var out: PileContainer = outputs[recipes[i].output.id]
		if out.total() + recipes[i].output_count > out.get_capacity():
			any_full = true
	return StatusIcon.Kind.FULL if any_full else StatusIcon.Kind.NEED


func status_text() -> String:
	if _active != null:
		return "Working (%s)" % _active.output.display_name
	for i in recipes.size():
		if not recipe_active(i):
			continue
		var r := recipes[i]
		var out: PileContainer = outputs[r.output.id]
		if out.total() + r.output_count > out.get_capacity():
			return "Output full"
		for key in r.inputs:
			var tray: PileContainer = trays.get(StringName(key))
			if tray == null or tray.count(StringName(key)) < int(r.inputs[key]):
				return "Needs %s" % Tappable.item_name(StringName(key)).to_lower()
	return "Idle"


func _info() -> Dictionary:
	var rows: Array = [Tappable.row("Status", status_text())]
	var text := description
	for i in recipes.size():
		var r := recipes[i]
		if not recipe_active(i):
			rows.append(Tappable.row(r.output.display_name, "recipe locked"))
			continue
		if text == "":
			text = r.description
		rows.append({"recipe": {"inputs": r.inputs, "output": r.output.id, "count": r.output_count}})
		rows.append(Tappable.row("Cycle", Tappable.seconds(cycle_time(r))))
		rows.append(Tappable.row("Sells for", GameState.format_money(GameState.price_of(r.output.id))))
	for id: StringName in trays:
		if (trays[id] as Node3D).visible:
			rows.append(Tappable.bar("In: %s" % Tappable.item_name(id), trays[id].total(), trays[id].get_capacity(), UiKit.item_icon(id)))
	for id: StringName in outputs:
		if (outputs[id] as Node3D).visible and not on_demand:
			rows.append(Tappable.bar("Out: %s" % Tappable.item_name(id), outputs[id].total(), outputs[id].get_capacity(), UiKit.item_icon(id)))
	rows.append(Tappable.row("Helpers", Tappable.helpers_for(self)))
	return {"title": display_name if display_name != "" else name.capitalize(), "description": text, "rows": rows}


# ---------------------------------------------------------------- its look (play-test 13)
## The tier of its look now (BuildingLook.RUIN, PATCHED, BUILT or FINE).
func look_tier() -> int:
	return BuildingLook.tier(look_upgrades)


## Builds its model for the look it has now (again only when that changed).
func _build_model() -> void:
	var t := look_tier()
	if _model != null and t == _look:
		return
	_look = t
	if _model != null:
		remove_child(_model)
		_model.queue_free()
	_model = BuildingLook.model(model_id, t)
	_model.name = "Model"
	add_child(_model)
	move_child(_model, 0)


## Play-test 20: paid for, the workshop goes up course by course on
## `old_parts` (the ruin of its plot, in its own space; Main calls this).
## False when it has no parts to lay (an artist-made scene): it pops in.
func rise(old_parts: Array = []) -> bool:
	var parts := BuildingLook.parts_of(model_id, _look)
	if parts.is_empty() or _model == null:
		return false
	BuildLapse.play(self, parts, old_parts, [_model])
	return true


func _on_upgrade() -> void:
	var was := _look
	_build_model()
	if _look != was and is_inside_tree() and is_visible_in_tree():
		# (play-test 20: the new look goes up on the old one)
		if not rise(BuildingLook.parts_of(model_id, was) if was >= 0 else []):
			BuildingLook.cheer(self, 2.5)
		if _look == BuildingLook.BUILT:
			EventBus.banner.emit(tr("%s rebuilt!") % (display_name if display_name != "" else tr("Building")))
