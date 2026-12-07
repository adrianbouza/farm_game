class_name StorageContainer
extends ItemContainer
## Storage Shed / Warehouse: typed slots with a cap per item type. Walking
## onto the deposit zone stores the whole stack; items come back out with the
## Take buttons on its info card (the one place a button is used).

var zone: TransferZone

var _model: Node3D
var _tier: int = -1
var _icons: Node3D
var _counts: Dictionary = {}
var _dirty: bool = true


func _ready() -> void:
	add_to_group("storage")
	add_to_group("item_sources")
	show_items = false
	if save_id == "":
		save_id = "storage_shed"
	access_offset = Vector3(0, 0, 2.3)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.0, 2.4)
	shape.shape = box
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)
	zone = TransferZone.create(self, TransferZone.Mode.GIVE, Vector3(3.0, 2.0, 1.8))
	zone.pass_through = false          # walking past the shed never empties the farmer's hands
	zone.position = Vector3(0, 0, 2.2)
	add_child(zone)
	_icons = Node3D.new()
	_icons.position.y = 3.3
	add_child(_icons)
	Tappable.attach(self, Vector3(3.2, 2.6, 2.6), _info)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _refresh_model())
	_refresh_model()
	super._ready()
	_on_changed()


func tier() -> int:
	return clampi(int(GameState.get_stat("storage_tier")), 0, Config.STORAGE_TIERS.size() - 1)


func max_types() -> int:
	return int(Config.STORAGE_TIERS[tier()][0])


func per_type() -> int:
	return int(Config.STORAGE_TIERS[tier()][1])


func _refresh_model() -> void:
	if tier() == _tier:
		return
	_tier = tier()
	if _model != null:
		_model.queue_free()
	_model = MeshKit.model("warehouse" if _tier > 0 else "storage_shed")
	add_child(_model)
	_on_changed()


# ---------------------------------------------------------------- container rules
func counts() -> Dictionary:
	if _dirty:
		_counts = get_counts()
		_dirty = false
	return _counts


func get_capacity() -> int:
	return max_types() * per_type()


func space_for(id: StringName) -> int:
	var c := counts()
	var have := int(c.get(String(id), 0))
	if have == 0 and c.size() >= max_types():
		return 0
	return maxi(0, per_type() - have)


func has_space_for(id: StringName) -> bool:
	return space_for(id) > 0


func count(id: StringName) -> int:
	return int(counts().get(String(id), 0))


func _emit_changed() -> void:
	_dirty = true
	super._emit_changed()


func _on_changed() -> void:
	_dirty = true
	if _icons == null:
		return
	for c in _icons.get_children():
		_icons.remove_child(c)
		c.queue_free()
	# One sign for the item stored most, and one "+N" sign when more types are inside.
	var ids: Array = counts().keys()
	if ids.is_empty():
		return
	ids.sort_custom(func(x: Variant, y: Variant) -> bool:
		return int(_counts[x]) > int(_counts[y]) or (int(_counts[x]) == int(_counts[y]) and String(x) < String(y)))
	var more := ids.size() - 1
	var top := Badge.new()
	top.name = "TopItem"
	top.set_icon(UiKit.item_icon(StringName(ids[0])))
	top.set_text(str(int(_counts[ids[0]])))
	top.set_pixel_offset(Vector2(-131.0 if more > 0 else 0.0, 0.0))
	_icons.add_child(top)
	if more > 0:
		var rest := Badge.new()
		rest.name = "MoreItems"
		rest.set_text("+%d" % more)
		rest.set_pixel_offset(Vector2(131.0, 0.0))
		_icons.add_child(rest)


func get_source_container(_id: StringName) -> ItemContainer:
	return self


func get_dest_container(_id: StringName) -> ItemContainer:
	return self


# ---------------------------------------------------------------- take
func player_in_reach() -> bool:
	var p := GameState.player()
	return p != null and p.global_position.distance_to(global_position) <= Config.STORAGE_TAKE_RADIUS


## Fills the player's stack with `id`, up to its capacity. Returns how many moved.
func take(id: StringName) -> int:
	var p := GameState.player()
	if p == null or not player_in_reach():
		return 0
	var stack: ItemStack = p.get("stack")
	var moved := 0
	while count(id) > 0 and stack.has_space_for(id):
		pop_id(id)
		stack.push(id, entry_position())
		moved += 1
	if moved > 0:
		zone.hold = true        # do not suck the items straight back in
		AudioManager.play("pop", 1.1, -4.0)
	return moved


func _info() -> Dictionary:
	var rows: Array = [Tappable.row("Item types", "%d / %d" % [counts().size(), max_types()]), Tappable.row("Per type", "up to %d" % per_type())]
	var buttons: Array = []
	var near := player_in_reach()
	for key in counts():
		var id := StringName(key)
		rows.append({"label": Tappable.item_name(id), "bar": [int(_counts[key]), per_type()], "icon": UiKit.item_icon(id),
			"button": {"text": "Take" if near else "Too far", "disabled": not near, "action": take.bind(id)}})
	if counts().is_empty():
		rows.append(Tappable.row("Contents", "empty"))
	return {
		"title": "Warehouse" if tier() > 0 else "Storage Shed",
		"description": "Walk onto the pad to store everything you carry. Accepts any item. Use Take (standing nearby) to fill your stack again.",
		"rows": rows, "buttons": buttons}
