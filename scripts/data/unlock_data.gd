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
## Reputation hearts drained by the pad, like money.
@export var heart_cost: int = 0
## Pads are shown in order, with a cap per track (Config.TRACK_CAPS):
## "main" = the v1 guided sequence, "v2" = the restoration-era sequence,
## "side" = optional extras (helpers, animals) that never block the others.
@export var track: StringName = &"main"
@export_multiline var description: String = ""
## v5 (8.3, 8.4): building stages. Permanent stat changes once owned: stat_key -> amount added.
@export var stat_effects: Dictionary = {}
## Upgrade levels needed before the pad shows: upgrade id (String) -> level.
@export var requires_upgrade: Dictionary = {}
## "stand" or "farmhouse" for a building stage, "" otherwise.
@export var stage_group: StringName = &""
