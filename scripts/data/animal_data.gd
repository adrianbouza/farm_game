class_name AnimalData
extends Resource
## One kind of farm animal. Pens read everything from here.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var feed_items: Array[StringName] = []
@export var product: ItemData
@export var cycle_s: float = 8.0
@export var start_count: int = 1
@export var max_count: int = 4
@export var extra_cost: int = 300       ## informational; the pads read data/unlocks
@export var pen_cost: int = 2000        ## informational; the pads read data/unlocks
@export var model: String = "animal_chicken"
@export var sound: String = "cluck"
