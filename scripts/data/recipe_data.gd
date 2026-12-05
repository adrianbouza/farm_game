class_name RecipeData
extends Resource
## One processing recipe: inputs -> output on a timer.

@export var id: StringName
@export var inputs: Dictionary = {}     ## item_id (String) -> count
@export var output: ItemData
@export var output_count: int = 1
@export var cycle_time_s: float = 3.0
@export var input_cap: int = 8          ## per input type
@export var output_cap: int = 12
@export_multiline var description: String = ""
