class_name CropData
extends Resource
## A plantable crop. Fields read their grow time and visuals from here.

@export var id: StringName
@export var item: ItemData
@export var grow_time_s: float = 5.0
@export var ripe_scene: PackedScene
@export var sprout_scene: PackedScene
@export_multiline var description: String = ""
# ---- v4: the field is bought tile by tile
## Tiles a new field starts with.
@export var start_tiles: int = 4
## Tiles of the full field.
@export var max_tiles: int = 16
## Price of the first extra tile; each one after costs `tile_growth` times more.
@export var first_tile_cost: int = 5
@export var tile_growth: float = 1.22
## Play-test 3: a farm starts with $0, so the first extra tiles of the first
## crop cost nothing; the price ladder starts after them.
@export var free_tiles: int = 0
## Milestone tiles also need materials: tile number (int) -> {item_id: count}.
@export var milestone_costs: Dictionary = {}
