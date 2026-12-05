class_name SinkContainer
extends ItemContainer
## A container that swallows what it is given (a restoration site, a vehicle
## slot). It reports how much it still needs instead of a fixed capacity, so
## drop zones and helpers can treat it like any other container.

var need_fn: Callable       # func(item_id) -> int still needed
var receive_fn: Callable    # func(item_id) -> void
var fly_offset: Vector3 = Vector3(0, 0.6, 0)


func _init() -> void:
	persistent = false
	show_items = false


func get_capacity() -> int:
	return 1 << 30


func accepts(id: StringName) -> bool:
	return space_for(id) > 0


func has_space_for(id: StringName) -> bool:
	return space_for(id) > 0


func space_for(id: StringName) -> int:
	return int(need_fn.call(id)) if need_fn.is_valid() else 0


func entry_position() -> Vector3:
	return to_global(fly_offset)


func push(id: StringName, from: Variant = null, _meta: Variant = null) -> void:
	if from != null and is_inside_tree() and can_process():
		Fx.fly_item(id, from, entry_position())
	if receive_fn.is_valid():
		receive_fn.call(id)
	changed.emit()
