class_name ItemContainer
extends Node3D
## Base for everything that holds items: stacks, crates, trays, pads, shelves.
## Logical contents change instantly; pooled visuals fly to catch up.

signal changed

@export var save_id: String = ""
@export var persistent: bool = true

var items: Array[StringName] = []
var metas: Array = []            # parallel to items (e.g. "stocked by a helper")
var visuals: Array = []          # parallel to items: Item or null
var show_items: bool = true
var max_visible: int = 9999
var last_pop_position: Vector3 = Vector3.ZERO
var last_pop_meta: Variant = null
## Where an NPC stands to use this container (local space).
var access_offset: Vector3 = Vector3.ZERO

## v4: set by a TransferZone while the farmer stands in it taking items;
## helpers leave the pile alone meanwhile.
var player_taking: bool = false
## v4: a feeder waiting here for animal feed goes first; carriers that share
## the pile leave it alone until the feeder leaves (or is gone).
var feeder_waiting: Node = null


## Play-test 22 (the Well): nothing is kept here. An item is made while
## someone waits at it, so it is a source of it even when it holds none.
var on_demand: bool = false


func feeder_first(asker: Node) -> bool:
	return is_instance_valid(feeder_waiting) and feeder_waiting != asker


func _ready() -> void:
	if persistent:
		GameState.register_container(self)


# ---------------------------------------------------------------- to override
func get_capacity() -> int:
	return 0


func accepts(_id: StringName) -> bool:
	return true


## Resting place of the item at `index`, in visual_parent() space.
func slot_position(_index: int) -> Vector3:
	return Vector3.ZERO


func visual_parent() -> Node3D:
	return self


## World point items fly to/from when they have no visible slot.
func entry_position() -> Vector3:
	return global_position + Vector3(0, 0.6, 0)


# ---------------------------------------------------------------- queries
func has_space_for(id: StringName) -> bool:
	return accepts(id) and items.size() < get_capacity()


## How many more of `id` fit right now.
func space_for(id: StringName) -> int:
	return maxi(0, get_capacity() - items.size()) if accepts(id) else 0


func count(id: StringName) -> int:
	return items.count(id)


func total() -> int:
	return items.size()


func is_full() -> bool:
	return items.size() >= get_capacity()


func access_position() -> Vector3:
	return to_global(access_offset)


func get_counts() -> Dictionary:
	var out := {}
	for id in items:
		out[String(id)] = int(out.get(String(id), 0)) + 1
	return out


func top_position() -> Vector3:
	if is_inside_tree():
		return visual_parent().to_global(slot_position(items.size()))
	return Vector3.ZERO


# ---------------------------------------------------------------- mutation
## Adds an item. `from` is the world position the visual flies in from
## (null = appear in place). The caller checks has_space_for() first.
func push(id: StringName, from: Variant = null, meta: Variant = null) -> void:
	var index := items.size()
	items.append(id)
	metas.append(meta)
	var vis: Item = null
	var animate: bool = from != null and is_inside_tree() and can_process()
	if show_items and index < max_visible:
		var parent := visual_parent()
		vis = Pool.get_item(id)
		parent.add_child(vis)
		var dst := slot_position(index)
		if animate:
			vis.fly(parent.to_local(from), dst, Config.ITEM_FLY_TIME)
		else:
			vis.position = dst
			vis.dest = dst
	elif animate:
		Fx.fly_item(id, from, entry_position())
	visuals.append(vis)
	_emit_changed()


## Removes and returns the topmost item for which `filter` is true (&"" if none).
func pop_matching(filter: Callable) -> StringName:
	for i in range(items.size() - 1, -1, -1):
		if filter.call(items[i]):
			return _remove_at(i)
	return &""


func pop_id(id: StringName) -> StringName:
	return pop_matching(func(x: StringName) -> bool: return x == id)


func clear() -> void:
	for vis in visuals:
		if vis != null:
			Pool.release(vis)
	items.clear()
	metas.clear()
	visuals.clear()
	_emit_changed()


func _remove_at(i: int) -> StringName:
	var id := items[i]
	var vis: Item = visuals[i]
	if vis != null and is_instance_valid(vis) and vis.is_inside_tree():
		last_pop_position = vis.global_position
	elif is_inside_tree():
		last_pop_position = entry_position()
	last_pop_meta = metas[i]
	if vis != null:
		Pool.release(vis)
	items.remove_at(i)
	metas.remove_at(i)
	visuals.remove_at(i)
	_relayout(i)
	_emit_changed()
	return id


func _relayout(from_index: int) -> void:
	for j in range(from_index, items.size()):
		var vis: Item = visuals[j]
		if vis == null:
			if show_items and j < max_visible:
				vis = Pool.get_item(items[j])
				visual_parent().add_child(vis)
				vis.position = slot_position(j)
				vis.dest = vis.position
				visuals[j] = vis
		else:
			vis.settle(slot_position(j))


func _emit_changed() -> void:
	_on_changed()
	changed.emit()


func _on_changed() -> void:
	pass
