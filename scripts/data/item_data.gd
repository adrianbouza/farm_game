class_name ItemData
extends Resource
## One carryable thing: a raw crop or a processed product.

@export var id: StringName
@export var display_name: String = ""
@export var icon: Texture2D
@export var scene: PackedScene          ## visual mesh scene (scenes/items/item_<id>.tscn)
@export var stack_height: float = 0.2   ## metres one item adds to a stack
@export var base_price: int = 1
@export_multiline var description: String = ""
## False for utility items (water, scraps): never on shelves or in orders.
@export var sellable: bool = true
## crop, animal, processed, material, utility
@export var category: StringName = &"crop"
