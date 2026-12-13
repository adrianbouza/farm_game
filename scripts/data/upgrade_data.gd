class_name UpgradeData
extends Resource
## One row of the Upgrade panel.
## v4 cost: the first levels are `early_costs`; after them the cost grows from
## the last early cost by `growth` per level. With no early costs it is the v1
## formula, base_cost * growth^n (2 s.f.).

@export var id: StringName
@export var tab: String = "Player"
@export var display_name: String = ""
@export var icon: Texture2D
@export var order: int = 0
@export var max_level: int = 10
@export var base_cost: int = 100
@export var growth: float = 1.6
## Cheap first levels (v4), one cost per level.
@export var early_costs: PackedInt32Array = PackedInt32Array()
## v4: the upgrade is offered in the shop once this unlock is owned ("" = always).
@export var requires: StringName = &""
## Play-test 6: more unlocks it waits for (the cake recipe needs hens and cows).
@export var also_requires: Array[StringName] = []
## Play-test 19: the building's own stage (Bigger Hut, the Seed Hut's
## rebuilding): paid on the pad outside the building, shown first in its panel.
@export var building: bool = false
## Play-test 19: a stat that caps this upgrade's level ("" = none): what is
## sold inside a building goes no further than the building's stage allows.
@export var cap_stat: String = ""
@export var stat_key: String = ""
@export var effect_per_level: float = 0.0
## Optional additional stats changed per level: stat_key -> effect per level.
@export var extra_effects: Dictionary = {}
## Text template for the row. {from} and {to} are replaced with stat values.
@export var effect_text: String = "{from} to {to}"
## Materials taken from the hórreos or the player's stack: item_id -> count.
@export var material_costs: Dictionary = {}
## Play-test 12: materials by level (a building rebuilt bit by bit): entry n is
## what level n + 1 takes; past the end the last entry repeats. Empty: every
## level takes `material_costs`.
@export var material_levels: Array = []
@export_multiline var description: String = ""
