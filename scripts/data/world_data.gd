class_name WorldData
extends Resource
## Everything that belongs to one world. The game reads every
## res://worlds/<folder>/world.tres at startup (see WorldRegistry), so a new
## world is a new folder: no list in code has to be edited.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## Position on the world select screen.
@export var order: int = 0
@export var icon: Texture2D
@export var preview_image: Texture2D
## Paths, not PackedScenes, so listing the worlds does not load their maps.
@export_file("*.tscn") var map_scene: String = ""
@export_file("*.tscn") var showcase_scene: String = ""

@export var crops: Array[CropData] = []
@export var animals: Array[AnimalData] = []
@export var recipes: Array[RecipeData] = []
@export var resource_nodes: Array[ResourceNodeData] = []
@export var restorations: Array[RestorationData] = []
@export var vehicles: Array[VehicleData] = []
@export var conveyors: Array[ConveyorData] = []
@export var upgrades: Array[UpgradeData] = []
@export var goals: Array[GoalData] = []
@export var unlock_table: Array[UnlockData] = []
## job id (see Helper.outfit_id) -> OutfitData, for worlds that dress a job
## differently. Jobs that are not listed use res://characters/outfits.
@export var outfits: Dictionary = {}

# ---- v4
## What customers carry their shopping in, smallest first.
@export var carriers: Array[CarrierData] = []
## Unlock ids that no longer exist -> the price a save that owns one gets back.
@export var removed_unlocks: Dictionary = {}
## Old upgrade id -> the upgrade that replaced it (levels carry over).
@export var renamed_upgrades: Dictionary = {}

@export var starting_money: int = 0
@export var music: AudioStream
@export var ambient_sounds: Array[AudioStream] = []
## Colours: ground, ground_2, border, path, road, water, sky.
@export var palette: Dictionary = {}
## "always", or "finish:<world id>" (that world completed in any slot).
@export var unlock_requirement: String = "always"
## Placeholder card: shown on the world select screen but cannot be played.
@export var coming_soon: bool = false


func color(key: String, fallback: Color) -> Color:
	var v: Variant = palette.get(key)
	if v is Color:
		return v
	if v is String:
		return Color(v as String)
	return fallback
