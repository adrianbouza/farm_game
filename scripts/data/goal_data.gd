class_name GoalData
extends Resource
## One entry of the Farm Journal.
## kind: "upgrade" (target = upgrade id, count = level), "unlock" (target = unlock id), "restore" (target = restoration id),
## "produce" (target = item id, count), "order" (target = vehicle id, count),
## "tiles" (target = Field node name, count = tiles owned).

@export var id: StringName
@export var order: int = 0
@export var text: String = ""
@export var kind: StringName = &"unlock"
@export var target: StringName
@export var count: int = 1
@export var reward_money: int = 0
