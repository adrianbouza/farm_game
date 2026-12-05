class_name PileContainer
extends ItemContainer
## Items piled in a neat grid of layers: crates, trays, output pads, shelves.

var capacity: int = 8
var capacity_stat: String = ""          # if set, capacity comes from a stat
var accept_ids: Array[StringName] = []  # empty = anything
var grid: Vector2i = Vector2i(2, 2)
var spacing: Vector2 = Vector2(0.42, 0.42)
var layer_height: float = 0.22
var base_height: float = 0.1


func get_capacity() -> int:
	if capacity_stat != "":
		return int(GameState.get_stat(capacity_stat))
	return capacity


func accepts(id: StringName) -> bool:
	return accept_ids.is_empty() or accept_ids.has(id)


func slot_position(index: int) -> Vector3:
	var per_layer := grid.x * grid.y
	@warning_ignore("integer_division")
	var layer := index / per_layer
	var r := index % per_layer
	var cx := r % grid.x
	@warning_ignore("integer_division")
	var cz := r / grid.x
	return Vector3(
		(cx - (grid.x - 1) * 0.5) * spacing.x,
		base_height + layer * layer_height,
		(cz - (grid.y - 1) * 0.5) * spacing.y)


## Sizes the layers from the height of the item this pile holds.
func set_item_type(id: StringName) -> void:
	accept_ids = [id]
	var data: ItemData = GameState.items.get(id)
	if data != null:
		layer_height = data.stack_height
