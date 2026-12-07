class_name AchievementData
extends Resource
## v5 (8.5): one achievement. Never secret, missable or time-limited.

@export var id: StringName
@export var group: String = ""
@export var display_name: String = ""
## Shown under the name ("Collect 100 truffles").
@export var condition: String = ""
## How it is measured (see Achievements.progress): unlock, produced, sold_any,
## counter, helpers, fields_full, star_any, star_all, pens_full, restorations,
## chains, orders, crops, busy_top.
@export var kind: StringName = &"counter"
## What is counted: an unlock id, an item id or a counter name.
@export var param: StringName = &""
@export var target: int = 1
## "cash" (60 s of current income), "hearts" or "cosmetic".
@export var reward_kind: StringName = &"cash"
@export var reward_amount: int = 0
## Cosmetic id (GameState.flags["cosmetic_<id>"]) and its name.
@export var reward_id: StringName = &""
@export var reward_text: String = ""
@export var icon: String = "star"
