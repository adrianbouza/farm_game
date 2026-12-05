class_name CropData
extends Resource
## A plantable crop. Fields read their grow time and visuals from here.

@export var id: StringName
@export var item: ItemData
@export var grow_time_s: float = 5.0
@export var ripe_scene: PackedScene
@export var sprout_scene: PackedScene
@export_multiline var description: String = ""
