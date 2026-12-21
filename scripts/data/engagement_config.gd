class_name EngagementConfig
extends Resource
## v4 "reasons to keep playing" (Section 7.1). Every system reads its numbers
## from here and can be turned off on its own (data/engagement.tres).

@export_group("Harvest combo")
@export var combo_enabled: bool = true
## A harvest within this many seconds of the last one keeps the combo going.
@export var combo_window_s: float = 1.5
## Counter values that pay out, and the bonus coins at each (x crop price).
## Review of December 2026: 5, 12 and 20 cells. They were 10, 25 and 50, from
## fields of sixteen tiles; a farm has forty cells in all (ten blocks of
## four), so the top step and its achievement could not be reached.
@export var combo_steps: PackedInt32Array = PackedInt32Array([5, 12, 20])
@export var combo_coin_mult: PackedInt32Array = PackedInt32Array([1, 3, 8])

@export_group("Rush hour")
@export var rush_enabled: bool = true
@export var rush_every_min_s: float = 240.0
@export var rush_every_max_s: float = 360.0
@export var rush_length_s: float = 40.0
## Customers arrive this many times as fast, and pay this much more.
@export var rush_customer_mult: float = 2.0
@export var rush_pay_bonus: float = 0.5

@export_group("Lucky parcel")
@export var parcel_enabled: bool = true
@export var parcel_every_min_s: float = 180.0
@export var parcel_every_max_s: float = 300.0
## Cash prize = this many seconds of the current income.
@export var parcel_cash_seconds: float = 30.0
@export var parcel_items: int = 10
@export var parcel_boost_time_s: float = 45.0

@export_group("Product stars")
@export var stars_enabled: bool = true
## Units sold for bronze, silver, gold.
@export var star_steps: PackedInt32Array = PackedInt32Array([100, 1000, 10000])
@export var star_price_bonus: float = 0.05

@export_group("Small rewards")
## Transfers (drop zones, pick-up zones, pads) speed up while they run.
@export var accelerating_transfers: bool = true
## Progress rings on unlock pads and tile pegs.
@export var progress_rings: bool = true
## Confetti, jingle and a camera pull-back on the last tile / level / a zone gate.
@export var level_up_moments: bool = true
## 10% tip for a fully filled order.
@export var tips_enabled: bool = true
