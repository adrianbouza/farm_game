class_name ConveyorData
extends Resource
## A fixed belt between one output pad and one input tray.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var from_node: NodePath        ## relative to Main
@export var to_node: NodePath          ## relative to Main
@export var item_id: StringName
@export var base_interval_s: float = 1.5
