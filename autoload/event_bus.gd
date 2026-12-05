extends Node
## Global signals. Components talk through here instead of holding references.

signal money_changed(amount: int)
signal unlocked(id: StringName)
signal upgrade_bought(id: StringName, level: int)
signal item_sold(item_id: StringName, price: int)
signal customer_left(happy: bool)

## Emitted whenever the set of visible unlock pads may have changed.
signal pads_changed
## Short banner at the top of the screen ("Golden Acres unlocked!").
signal banner(text: String)
## Ask the camera to briefly look at a world position.
signal camera_focus(world_pos: Vector3, big: bool)
## The navigation mesh was rebuilt (a gate opened or a building appeared).
signal nav_rebaked
