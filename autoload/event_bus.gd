extends Node
## Global signals. Components talk through here instead of holding references.

signal money_changed(amount: int)
signal unlocked(id: StringName)
signal upgrade_bought(id: StringName, level: int)
## Play-test 20: money or materials were paid towards the next level of an upgrade.
signal upgrade_progress(id: StringName)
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

# ---- v2
signal hearts_changed(amount: int)
signal restoration_changed(id: StringName)
signal restoration_finished(id: StringName)
signal order_changed(vehicle_id: StringName)
signal order_finished(vehicle_id: StringName, completed: bool)
signal goal_changed
## Play-test 17: a goal was met and paid `reward` (the HUD's coins fly to the purse).
signal goal_done(reward: int)
## Ask the HUD to open the info card of a Tappable.
signal show_info(tappable: Node)
signal production_recorded(item_id: StringName, count: int)
# ---- v3
signal appearance_changed                       # the player's look was edited
signal helper_hired(helper: Node)
signal helper_upgraded(helper_name: String, level: int)
# ---- v4
signal tile_bought(field: Node, owned: int)
signal field_completed(field: Node)
## A "level-up moment": last tile of a field, last level of an upgrade, a zone gate.
signal level_up(world_pos: Vector3, text: String)
signal combo_changed(count: int)
signal boost_changed
signal rush_changed(active: bool)
signal star_earned(item_id: StringName, level: int)
# ---- v5
signal achievement_earned(id: StringName, reward: String)
# ---- play-test 3
## The customer happiness bar moved (points towards the next heart).
signal happiness_changed(points: int)
## The happiness bar filled up and gave a heart.
signal happy_heart
## Play-test 4: the farmer took or parked a vehicle (&"" = on foot).
signal vehicle_changed(id: StringName)
