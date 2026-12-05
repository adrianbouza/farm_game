class_name VehicleData
extends Resource
## A vehicle that arrives with a bulk order.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var slots_min: int = 1
@export var slots_max: int = 2
## Total items of the order, or items per slot when `per_slot` is true.
@export var items_min: int = 10
@export var items_max: int = 30
@export var per_slot: bool = false
@export var allowed_categories: Array[StringName] = []
## If not empty, only these items are ever ordered.
@export var allowed_items: Array[StringName] = []
@export var time_limit_s: float = 240.0
@export var cooldown_s: float = 30.0
@export var reward_multiplier: float = 1.5
@export var hearts: int = 1
@export var model: String = "veh_pickup"
