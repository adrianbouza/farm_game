class_name RestorationData
extends Resource
## A run-down building rebuilt in stages. Stage 0 is always "clear the rubble";
## `stages` lists what comes after it.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var order: int = 0
## Each entry: {"money": int, "hearts": int, "materials": {item_id: count}, "piece_count": int}
@export var stages: Array[Dictionary] = []
## Unlock ids that must be owned before the site becomes active.
@export var prerequisites: Array[StringName] = []
@export var effect_id: StringName
@export_multiline var effect_text: String = ""
## Extra unlock ids granted on completion (besides "restore_<id>").
@export var unlock_ids: Array[StringName] = []
## Permanent stat changes once finished: stat_key -> amount added.
@export var stat_effects: Dictionary = {}
@export var model: String = ""
## True when a working building takes the site's place once it is finished.
@export var replaced_when_done: bool = false
