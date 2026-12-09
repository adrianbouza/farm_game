class_name ResourceNodeData
extends Resource
## A gatherable node (tree, rock): yields items while someone stands next to it.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var item: ItemData
@export var yield_count: int = 4
@export var interval_s: float = 0.35
@export var regrow_s: float = 30.0
@export var model: String = "wood_tree"
@export var depleted_model: String = "wood_stump"
@export var sound: String = "chop"
## False for nodes the farmer walks through (tall grass).
@export var solid: bool = true
