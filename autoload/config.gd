extends Node
## Global tuning constants and feature flags.
## Every gameplay number that is not in a data/*.tres file lives here.

# ---------------------------------------------------------------- features
var debug_overlay_enabled: bool = OS.is_debug_build()
## Shows test options (e.g. "God mode") in the Settings panel.
var test_options_enabled: bool = OS.is_debug_build()
var rewarded_x2_enabled: bool = false      # "x2" button on Welcome Back (stub)
## v4: helpers no longer doze off (waking them was a chore). The code is kept
## behind this flag; tests can turn it on.
var dozing_enabled: bool = false
## v5: print the Busy level, score and signals once a minute (pacing test).
var adaptive_log: bool = false
## v5 tests: skip the "limit is 2 in the first 10 minutes" rule of the Farm Director.
var director_skip_early: bool = false
## Off in the older tests, which count money to the dollar: no achievement
## gifts, no momentum and nothing to grab on the paths.
var calm_extras: bool = true
var unlock_camera_pan: bool = true
var save_enabled: bool = true
## Folder that holds profile.json, slots/ and (before v3) save.json.
var save_dir: String = "user://"
## Test hooks (tests, screenshot tool): when set, replace the device's
## safe-area margins (Vector4 left, top, right, bottom) and on-screen
## keyboard height, in canvas units. See UiKit.safe_margins().
var fake_safe_margins: Variant = null
var fake_keyboard_height: float = -1.0

# ---------------------------------------------------------------- save
const SAVE_VERSION := 18
const SLOT_COUNT := 5
const THUMBNAIL_SIZE := Vector2i(320, 180)
const THUMBNAIL_INTERVAL := 60.0     # real seconds between autosave thumbnails
const FARM_NAME_MAX := 20
const AUTOSAVE_INTERVAL := 10.0

# ---------------------------------------------------------------- economy
const STARTING_MONEY := 0   # play-test 3: a new farm starts with $0 (the first carrot tile is free)
const GOD_MODE_MONEY := 1_000_000_000_000   # wallet level kept by the "God mode" test option
const MAX_VISIBLE_PADS := 3
## Unlock pads shown at once per UnlockData.track (missing = no cap).
const TRACK_CAPS := {"main": 3, "v2": 3}
const GOD_MODE_HEARTS := 9999
## Play-test 3: every upgrade category is sold at one building (an upgrade
## station). A category whose building is not there yet is not offered:
## UpgradeData.tab -> the unlock id that builds the station ("" = from the start).
const STATION_REQUIRES := {"Helpers": "helper_hut", "Animals": "restore_old_barn", "Orders": "loading_bay"}
## God mode: pads and restoration sites supply their own materials at this rate (s per item).
const GOD_MODE_DROP_INTERVAL := 0.02
const WELCOME_GIFT_MONEY := 500
const WELCOME_GIFT_LOGS := 20
const OFFLINE_RATE := 0.5            # share of automated income paid offline
## Play-test 8: the most a farm keeps while away, by Night Shift level (0-6):
## $4K at the top level.
const OFFLINE_MONEY_CAP := [600, 1000, 1500, 2000, 2600, 3300, 4000]
const INCOME_WINDOW := 300.0         # seconds of play that are averaged
const INCOME_BUCKET := 10.0
const CASH_MAX_BUNDLES := 40
## v4: cash flies to the player from this far away (the Piggy Bank adds more).
const CASH_PICKUP_RADIUS := 2.5
## Fly radius per Piggy Bank level; past the last level it is "anywhere".
const PIGGY_RADIUS := [2.5, 4.0, 8.0, 12.0, 16.0]
## Payment: one bundle per item up to this many, then gold-banded bundles.
const CASH_PLAIN_ITEMS := 10
const CASH_GOLD_ITEMS := 10
const TIP_RATE := 0.10
const CASH_COLLECT_INTERVAL := 0.03

# ---------------------------------------------------------------- stats
## Base value of every stat. Upgrades add `level * effect_per_level`.
const BASE_STATS := {
	"player_speed": 5.0,
	"player_capacity": 10.0,
	"pickup_interval": 0.18,
	"helper_speed": 3.0,
	"helper_carry_bonus": 0.0,
	"doze_chance": 1.0,
	"grow_time_mult": 1.0,
	"shelf_capacity": 6.0,
	"spawn_interval": 4.0,
	"max_customers": 4.0,
	"price_mult": 1.0,
	"offline_cap_hours": 2.0,
	# ---- v2
	"scythe_level": 0.0,         # Wide Scythe: radius = SCYTHE_BASE + SCYTHE_STEP * (level - 1)
	"golden_chance": 0.0,
	"gather_speed_mult": 1.0,
	"trough_capacity": 15.0,
	"water_pump": 0.0,
	"order_reward_mult": 1.0,
	"wheelbarrow": 0.0,
	"bicycle": 0.0,
	"mill_speed_mult": 1.0,
	# Play-test 4: every workshop's own speed (its upgrade adds 25% a level).
	"sauce_kitchen_speed_mult": 1.0, "bakery_speed_mult": 1.0, "caldo_pot_speed_mult": 1.0,
	"sawmill_speed_mult": 1.0, "kiln_speed_mult": 1.0, "well_speed_mult": 1.0, "hay_baler_speed_mult": 1.0,
	"dairy_speed_mult": 1.0, "loom_speed_mult": 1.0,
	# ---- v4
	"stand_level": 0.0,
	"helper_speed_mult": 1.0,
	"piggy_level": 0.0,
	# ---- v5: set by the Farm Stand and Farmhouse stages (8.3, 8.4)
	"shelf_slots": 2.0,
	"queue_max": 4.0,
	"tills": 1.0,
	"carrier_tier_max": 0.0,
	"offline_mult": 1.0,
	"processed_price_mult": 1.0,
	# ---- play-test 3: workers the Workers Hut has room for (Bigger Hut adds more)
	"worker_slots": 3.0,
	# ---- play-test 4: the Seed Shed (Hardy Seeds: harvests per planting; Seed Deals: packet price)
	"hardy_seeds": 0.0,
	"seed_price_mult": 1.0,
	# ---- play-test 19: the level the Seed Hut's upgrades can reach (its stages add 3 each)
	"seed_hut_cap": 3.0,
	# Play-test 26: how far the Farm Stand's level goes before its next
	# building stage (the Stall lifts it to 5, the Shop to 7, the Store to 8).
	"stand_cap": 3.0,
	# ---- play-test 5: items of the one kind a hórreo holds (Bigger Hórreos adds 20 a level)
	"horreo_capacity": 80.0,
}
## [min, max] clamp applied after upgrades.
const STAT_LIMITS := {
	"player_speed": [1.0, 7.5],
	"player_capacity": [1.0, 90.0],
	"pickup_interval": [0.04, 1.0],
	"doze_chance": [0.0, 1.0],
	"grow_time_mult": [0.25, 1.0],
	"seed_price_mult": [0.3, 1.0],
	"shelf_capacity": [1.0, 48.0],
	"spawn_interval": [1.5, 60.0],
	"max_customers": [1.0, 16.0],
}

# ---------------------------------------------------------------- player
## Play-test 14: loading and unloading go at a calmer pace (was 0.08 s an
## item, speeding up to a quarter of that): one item every 0.16 s, speeding
## up to about half. Quick Hands makes both directions faster.
const DROP_INTERVAL := 0.16
## v4: transfers speed up while they run: each item shortens the interval by
## TRANSFER_ACCEL, down to TRANSFER_MIN_SHARE of the starting interval.
const TRANSFER_ACCEL := 0.95
const TRANSFER_MIN_SHARE := 0.55
const PLAYER_ACCEL_TIME := 0.1
const HARVEST_RADIUS := 0.8
## Play-test 4: the farming cycle. Seconds of standing on wild ground to dig a
## cell (it adds up, so walking back and forth digs too), harvests from one
## planting before the cell is worn out, compost scraps a bin makes on its own.
## Play-test 21: a block is worked as one, by standing in it: each of its
## cells takes this long to dig, to take its scraps and to be sown (the farmer
## went from cell to cell before, 0.3 s of digging on each).
const DIG_TIME := 0.6
const SPREAD_TIME := 0.42
const SOW_TIME := 0.32
const CELL_HARVESTS := 4
## Seconds between seed packets bought at a Seed Shed stall.
const SEED_BUY_INTERVAL := 0.2
const ITEM_FLY_TIME := 0.34      # play-test 14: a slower, softer arc (was 0.25)
const PICKUP_PITCH_RESET := 0.5

# ---------------------------------------------------------------- v2: quality of life
const BIN_STAND_DELAY := 0.5
const BIN_DUMP_INTERVAL := 0.04
const BIN_REFUND_RATE := 0.2
const BIN_ITEMS_PER_SCRAP := 2
const BIN_SCRAP_CAP := 30
const HORREO_CAPACITY := 80                      # items of the one kind a hórreo holds
const TAP_MAX_TIME := 0.2
const TAP_MAX_MOVE := 12.0
const GOLDEN_VALUE_MULT := 10
const SCYTHE_BASE := 0.5
const SCYTHE_STEP := 0.25

# ---------------------------------------------------------------- v2: gathering, animals, building
const GATHER_RADIUS := 1.5
const GRASS_RADIUS := 0.95                     # play-test 5: tall grass is cut by walking into it
const GATHER_CRATE_CAPACITY := 24
const PEN_OUTPUT_CAP := 12
## Play-test 4: vehicles from the Farmhouse. Extra stack room while using one,
## and the bicycle's speed (it also hops over wooden fences).
const VEHICLE_CAPACITY := {&"wheelbarrow": 40, &"bicycle": 12}
const BIKE_SPEED_MULT := 1.3    # play-test 8: was 1.6, too fast to steer
const BIKE_HOP_TIME := 0.45
## Play-test 4: every 2nd product an animal also leaves one scraps on the
## nearest compost bin's heap (within this many metres).
const PEN_SCRAPS_EVERY := 2
const PEN_SCRAPS_REACH := 18.0
const HAPPINESS_WINDOW := 300.0
const HAPPINESS_BUCKET := 10.0
const HAPPY_THRESHOLD := 0.8
const HAPPY_SPEED_BONUS := 1.25
const HEART_INTERVAL := 300.0
## Play-test 3: the happiness bar. Each customer who leaves happy adds a
## point, one who leaves sad takes SAD_POINTS away (never below 0); a full bar
## (HAPPY_BAR_POINTS) gives a heart and starts over.
const HAPPY_BAR_POINTS := 80
const SAD_POINTS := 2
const HEART_PENS_MAX := 3

# ---------------------------------------------------------------- v2: orders
const PRODUCTION_WINDOW := 600.0
const PRODUCTION_BUCKET := 60.0
const ORDER_TARGET_FILL := 0.6
const ORDER_WARN_SECONDS := 60.0
const ORDER_RETRY := 10.0
const VEHICLE_DRIVE_TIME := 3.5
const BUILDER_CARRY := 6
const DYNAMIC_HELPER_GIVE_UP := 6.0

# ---------------------------------------------------------------- unlock pads
const UNLOCK_STAND_DELAY := 0.3
const UNLOCK_DRAIN_SECONDS := 2.0
const UNLOCK_MIN_DRAIN_RATE := 10.0

# ---------------------------------------------------------------- farm
const FIELD_CRATE_CAPACITY := 8
const SPROUT_PHASE := 0.3            # share of grow time shown as a sprout
## v4: tile pegs. Standing on one this long pays for it.
const TILE_STAND_DELAY := 0.3
const TILE_PEG_RADIUS := 0.55
const TILE_PEGS_SHOWN := 2
## A full field pays this many harvests of the whole field, once.
const FULL_FIELD_HARVESTS := 10
## Seconds the dotted line from a basket to its carrier's destination is shown.
const ROUTE_LINE_TIME := 5.0

# ---------------------------------------------------------------- helpers
const HARVESTER_CARRY := 4
const CARRIER_CARRY := 5
const HELPER_ACTION_INTERVAL := 0.15
## Play-test 2: every helper has its own level. A new hire is slow; each level
## makes that one helper walk and work faster and carry two more items.
const HELPER_LEVEL_MAX := 6
const HELPER_LEVEL_MULT := [0.55, 0.75, 0.95, 1.15, 1.4, 1.65]   # x helper speed and work rate
const HELPER_LEVEL_CARRY := 2        # extra items carried per level above 1
# Play-test 22: the farmer is the best hand on the farm. However well trained,
# a worker carries at most this share of what the farmer carries (and always
# at least one item fewer) and walks at most at this share of the farmer's pace.
const HELPER_CARRY_SHARE := 0.8
const HELPER_SPEED_SHARE := 0.85
const HELPER_LEVEL_COST := 0.25      # level 2 costs this share of the hiring price...
const HELPER_LEVEL_GROWTH := 1.6     # ...and every level after costs this much more
const HELPER_LEVEL_MIN_COST := 10
const HELPER_LEVEL_MIGRATED := 4     # helpers of an older save keep their old pace
const CARRIER_WAIT_FOR_MORE := 1.0
const DOZE_MIN := 60.0
const DOZE_MAX := 120.0
const DOZE_WAKE_RADIUS := 2.0
const JOB_BADGE_RADIUS := 6.0        # job badge shows when the player is this close
const HIRE_POOF_TIME := 0.5          # plain clothes -> work outfit
const PLAYER_ARROW_TIME := 30.0      # seconds the "this is you" arrow stays each session
const COL_PLAYER_RING := Color("fff6dc")   # warm white, used by no other character

# ---------------------------------------------------------------- customers
const CUSTOMER_SPEED := 2.7       # play-test 5: a stroll (the farmer walks at 5)
const FIRST_CUSTOMER_DELAY := 0.5
const CUSTOMER_PATIENCE := 30.0
## Play-test 22: how long a customer stands at an empty shelf the Farm Director
## holds back before going for the rest of the list (or home, without a word).
const CUSTOMER_HELD_WAIT := 90.0
const CUSTOMER_TAKE_INTERVAL := 0.1
const QUEUE_MAX := 6
## Checkout: SERVE_TIME + SERVE_TIME_PER_ITEM for each item in the basket.
## Play-test 3: slower, because it is visible packing: each item hops into a
## bag or box (per item), then it is closed and handed over (the beat).
const SERVE_TIME := 0.7
const SERVE_TIME_PER_ITEM := 0.08
## Metres kept between a spawn / exit point and anything a camera can show.
const SPAWN_MARGIN := 10.0

# ---------------------------------------------------------------- camera
const CAMERA_YAW_DEG := 45.0
const CAMERA_PITCH_DEG := 50.0
const CAMERA_BASE_SIZE := 15.0       # orthographic height in metres
const CAMERA_ZOOM_PER_ZONE := 1.0
const CAMERA_MAX_ZOOM_STEPS := 5     # v1 had 4 zones; v2 areas add one more step
const CAMERA_MIN_WIDTH := 13.0       # metres kept visible in portrait
const CAMERA_FOLLOW_LAG := 0.15
const CAMERA_PAN_TIME := 1.0
## v4: where the farmer sits on a portrait screen, as a share from the top.
const CAMERA_PORTRAIT_ANCHOR := 0.55
## Level-up moment: the camera pulls back by this share for this long.
const CAMERA_PULLBACK := 0.18
const CAMERA_PULLBACK_TIME := 1.0
## The widest and tallest screens the game is laid out for (width / height).
const ASPECT_WIDEST := 2.4
const ASPECT_TALLEST := 0.44

# ---------------------------------------------------------------- palette
## (Play-test 22: Galicia's deep green grass and damp brown earth.)
const COL_GRASS := Color("6fa848")
const COL_GRASS_2 := Color("5a943a")
const COL_BORDER := Color("467f33")
const COL_PATH := Color("ad8658")
const COL_ROAD := Color("97744c")
const COL_SOIL := Color("7a4a26")
const COL_SOIL_BORDER := Color("98643a")
const COL_WOOD := Color("c98a4b")
const COL_WOOD_DARK := Color("a56a34")
const COL_OUTLINE := Color("3a2616")
const COL_WATER := Color("59b7e8")
const COL_HEART := Color("f0609a")
const COL_SITE := Color("f39a3c")


## v4 engagement systems (combo, rush hour, lucky parcel, stars...): numbers and on/off switches.
var engagement: EngagementConfig = load("res://data/engagement.tres") if ResourceLoader.exists("res://data/engagement.tres") else EngagementConfig.new()


func _ready() -> void:
	if "--test" in OS.get_cmdline_user_args():
		# HH_TEST_DIR=name moves the test saves to user://name/, so two test
		# runs (two checkouts) can go at the same time without sharing files.
		var dir := OS.get_environment("HH_TEST_DIR").strip_edges().validate_filename()
		save_dir = "user://%s/" % (dir if dir != "" else "test")
