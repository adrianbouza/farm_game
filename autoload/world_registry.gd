extends Node
## Finds every world: each folder in res://worlds/ that holds a world.tres.

const ROOT := "res://worlds"
const DEFAULT_WORLD := &"green_valley"

var worlds: Array[WorldData] = []
var _by_id: Dictionary = {}


func _ready() -> void:
	scan()


func scan() -> void:
	worlds = []
	_by_id = {}
	var dir := DirAccess.open(ROOT)
	if dir == null:
		push_error("No worlds folder")
		return
	var folders: Array = Array(dir.get_directories())
	folders.sort()
	for folder: String in folders:
		var path := "%s/%s/world.tres" % [ROOT, folder]
		if not ResourceLoader.exists(path):
			continue
		var w := load(path) as WorldData
		if w == null or w.id == &"" or _by_id.has(w.id):
			push_warning("Skipped world file: " + path)
			continue
		worlds.append(w)
		_by_id[w.id] = w
	worlds.sort_custom(func(a: WorldData, b: WorldData) -> bool: return a.order < b.order)


func get_world(id: StringName) -> WorldData:
	return _by_id.get(id)


func default_world() -> WorldData:
	var w := get_world(DEFAULT_WORLD)
	if w != null:
		return w
	for other in worlds:
		if not other.coming_soon:
			return other
	return null


func playable(w: WorldData) -> bool:
	return w != null and not w.coming_soon and w.map_scene != "" and is_unlocked(w)


func is_unlocked(w: WorldData) -> bool:
	if w.unlock_requirement == "" or w.unlock_requirement == "always":
		return true
	if w.unlock_requirement.begins_with("finish:"):
		return ProfileManager.completed_worlds.has(w.unlock_requirement.trim_prefix("finish:"))
	return false


## One line for a locked card ("Finish Green Valley in any slot").
func requirement_text(w: WorldData) -> String:
	if w.coming_soon:
		return "Coming soon"
	if w.unlock_requirement.begins_with("finish:"):
		var other := get_world(StringName(w.unlock_requirement.trim_prefix("finish:")))
		return "Finish %s in any slot" % (other.display_name if other != null else "another world")
	return ""
