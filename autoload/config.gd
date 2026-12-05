extends Node
## Global tuning constants and feature flags.
## Every gameplay number that is not in a data/*.tres file lives here.

# ---------------------------------------------------------------- features
var debug_overlay_enabled: bool = OS.is_debug_build()
## Shows test options (e.g. "Unlimited money") in the Settings panel.
var test_options_enabled: bool = OS.is_debug_build()
var rewarded_x2_enabled: bool = false      # "x2" button on Welcome Back (stub)
var dozing_enabled: bool = true            # helpers fall asleep now and then
var unlock_camera_pan: bool = true
var save_enabled: bool = true
var save_path: String = "user://save.json"
var save_backup_path: String = "user://save.bak.json"

# ---------------------------------------------------------------- save
const SAVE_VERSION := 1
const AUTOSAVE_INTERVAL := 10.0

# ---------------------------------------------------------------- economy
const STARTING_MONEY := 100
const UNLIMITED_MONEY := 1_000_000_000_000   # wallet level kept by the "Unlimited money" test option
const MAX_VISIBLE_PADS := 3
const OFFLINE_RATE := 0.5            # share of automated income paid offline
const INCOME_WINDOW := 300.0         # seconds of play that are averaged
const INCOME_BUCKET := 10.0
const CASH_BUNDLE_VALUE := 5         # dollars represented by one visible bundle
const CASH_MAX_BUNDLES := 40
const CASH_PICKUP_RADIUS := 1.2
const CASH_COLLECT_INTERVAL := 0.03

# ---------------------------------------------------------------- stats
## Base value of every stat. Upgrades add `level * effect_per_level`.
const BASE_STATS := {
	"player_speed": 4.5,
	"player_capacity": 6.0,
	"pickup_interval": 0.10,
	"helper_speed": 3.0,
	"helper_carry_bonus": 0.0,
	"doze_chance": 1.0,
	"grow_time_mult": 1.0,
	"shelf_capacity": 8.0,
	"spawn_interval": 5.0,
	"max_customers": 4.0,
	"price_mult": 1.0,
	"offline_cap_hours": 2.0,
}
## [min, max] clamp applied after upgrades.
const STAT_LIMITS := {
	"player_speed": [1.0, 7.0],
	"player_capacity": [1.0, 40.0],
	"pickup_interval": [0.04, 1.0],
	"doze_chance": [0.0, 1.0],
	"grow_time_mult": [0.25, 1.0],
	"shelf_capacity": [1.0, 24.0],
	"spawn_interval": [1.5, 60.0],
	"max_customers": [1.0, 12.0],
}

# ---------------------------------------------------------------- player
const DROP_INTERVAL := 0.08
const PLAYER_ACCEL_TIME := 0.1
const HARVEST_RADIUS := 0.8
const ITEM_FLY_TIME := 0.25
const PICKUP_PITCH_RESET := 0.5

# ---------------------------------------------------------------- unlock pads
const UNLOCK_STAND_DELAY := 0.3
const UNLOCK_DRAIN_SECONDS := 2.0
const UNLOCK_MIN_DRAIN_RATE := 10.0

# ---------------------------------------------------------------- farm
const FIELD_CRATE_CAPACITY := 8
const SPROUT_PHASE := 0.3            # share of grow time shown as a sprout

# ---------------------------------------------------------------- helpers
const HARVESTER_CARRY := 4
const CARRIER_CARRY := 5
const HELPER_ACTION_INTERVAL := 0.15
const CARRIER_WAIT_FOR_MORE := 1.0
const DOZE_MIN := 60.0
const DOZE_MAX := 120.0
const DOZE_WAKE_RADIUS := 2.0

# ---------------------------------------------------------------- customers
const CUSTOMER_SPEED := 3.5
const FIRST_CUSTOMER_DELAY := 0.5
const CUSTOMER_PATIENCE := 20.0
const CUSTOMER_MIN_ITEMS := 1
const CUSTOMER_MAX_ITEMS := 4
const CUSTOMER_TAKE_INTERVAL := 0.2
const QUEUE_MAX := 5
const SERVE_TIME := 0.6

# ---------------------------------------------------------------- camera
const CAMERA_YAW_DEG := 45.0
const CAMERA_PITCH_DEG := 50.0
const CAMERA_BASE_SIZE := 15.0       # orthographic height in metres
const CAMERA_ZOOM_PER_ZONE := 1.0
const CAMERA_MIN_WIDTH := 13.0       # metres kept visible in portrait
const CAMERA_FOLLOW_LAG := 0.15
const CAMERA_PAN_TIME := 1.0

# ---------------------------------------------------------------- palette
const COL_GRASS := Color("a8dc6a")
const COL_GRASS_2 := Color("8ccb55")
const COL_BORDER := Color("6fb043")
const COL_PATH := Color("f6c77e")
const COL_ROAD := Color("e9b566")
const COL_SOIL := Color("9a5b2b")
const COL_SOIL_BORDER := Color("c07a3a")
const COL_WOOD := Color("c98a4b")
const COL_WOOD_DARK := Color("a56a34")
const COL_OUTLINE := Color("3a2616")
const COL_PLAYER := Color("3fa9e8")
const HELPER_COLORS := {
	"harvester": [Color("f5cf3d"), Color("ea5348")],
	"carrier": [Color("f06fb4"), Color("f39a3c")],
	"cashier": [Color("9a62e0")],
}
const CUSTOMER_COLORS := [
	Color("f7b7c5"), Color("b9e3f7"), Color("fbe7a1"), Color("c9f0c0"),
	Color("d9c2f5"), Color("ffd1a8"), Color("a8ead9"),
]


func _ready() -> void:
	if "--test" in OS.get_cmdline_user_args():
		save_path = "user://test_save.json"
		save_backup_path = "user://test_save.bak.json"
