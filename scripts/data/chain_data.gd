class_name ChainData
extends Resource
## v5 (7.1): one production chain as ordered steps. A step is covered when the
## player owns any one of its cover ids: an unlock id (a helper) or
## "upgrade:<id>" for an upgrade with at least one level.
## When every step is covered the chain is mature and never raises a need.

@export var id: StringName
@export var display_name: String = ""
## Products shown as icons on the overview row, in chain order.
@export var items: Array[StringName] = []
## The chain exists for the player once this is unlocked ("" = from the start).
@export var requires: StringName = &""
@export var step_names: PackedStringArray = PackedStringArray()
## One entry per step: cover ids separated by "|".
@export var step_covers: PackedStringArray = PackedStringArray()
## Fields, pens, workshops and shelves of the chain (paths from Main).
@export var nodes: Array[NodePath] = []
## Where the chain is celebrated and where "Go" leads (path from Main).
@export var place: NodePath


func step_count() -> int:
	return step_covers.size()


func covers(step: int) -> PackedStringArray:
	return step_covers[step].split("|", false)
