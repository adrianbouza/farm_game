class_name WorldData
extends Resource
## The data tables of the farm. v5: the game is one world, Green Valley, read
## from res://worlds/green_valley/world.tres (GameState.WORLD_PATH); nothing
## offers another one.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var preview_image: Texture2D
## Paths, not PackedScenes, so reading the data does not load the map.
@export_file("*.tscn") var map_scene: String = ""
@export_file("*.tscn") var showcase_scene: String = ""

@export var crops: Array[CropData] = []
@export var animals: Array[AnimalData] = []
@export var recipes: Array[RecipeData] = []
@export var resource_nodes: Array[ResourceNodeData] = []
@export var restorations: Array[RestorationData] = []
@export var vehicles: Array[VehicleData] = []
@export var upgrades: Array[UpgradeData] = []
@export var goals: Array[GoalData] = []
@export var unlock_table: Array[UnlockData] = []
## job id (see Helper.outfit_id) -> OutfitData, for worlds that dress a job
## differently. Jobs that are not listed use res://characters/outfits.
@export var outfits: Dictionary = {}

# ---- v4
## What customers carry their shopping in, smallest first.
@export var carriers: Array[CarrierData] = []
## v5 (7.1): production chains, for maturity and the overview screen.
@export var chains: Array[ChainData] = []
## v5 (8.5)
@export var achievements: Array[AchievementData] = []
## Unlock ids that no longer exist -> the price a save that owns one gets back.
@export var removed_unlocks: Dictionary = {}
## v5: restoration ids and vehicle ids that no longer exist (progress is paid back once).
@export var removed_restorations: Array[StringName] = []
@export var removed_vehicles: Array[StringName] = []
## Old upgrade id -> the upgrade that replaced it (levels carry over).
@export var renamed_upgrades: Dictionary = {}
## Upgrade ids that no longer exist -> what a save paid in total, per level owned.
@export var removed_upgrades: Dictionary = {}

@export var starting_money: int = 0
@export var music: AudioStream
@export var ambient_sounds: Array[AudioStream] = []
## Colours: ground, ground_2, border, path, road, water, sky.
@export var palette: Dictionary = {}


func color(key: String, fallback: Color) -> Color:
	var v: Variant = palette.get(key)
	if v is Color:
		return v
	if v is String:
		return Color(v as String)
	return fallback
