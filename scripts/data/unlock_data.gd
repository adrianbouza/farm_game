class_name UnlockData
extends Resource
## One unlock pad / build site in the guided sequence.

@export var id: StringName
@export var display_name: String = ""
## field, shelf, building, worker, expansion, build_site, recipe_slot, preplaced
@export var kind: StringName = &"field"
@export var order: int = 0              ## position in the guided sequence
@export var money_cost: int = 0
@export var material_costs: Dictionary = {}   ## item_id (String) -> count
@export var prerequisites: Array[StringName] = []
@export var target_node: NodePath       ## relative to the Main node of main.tscn
