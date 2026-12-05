extends Node
## Object pool for item visuals and cash bills (no allocations while playing).

const CASH := &"cash"
const PREWARM_ITEMS := 200
const PREWARM_BILLS := 100
const CASH_SCENE_PATH := "res://scenes/items/item_cash.tscn"

var _free: Dictionary = {}       # id -> Array[Item]
var _cash_scene: PackedScene


func _ready() -> void:
	if ResourceLoader.exists(CASH_SCENE_PATH):
		_cash_scene = load(CASH_SCENE_PATH)
	_prewarm.call_deferred()


func _prewarm() -> void:
	var ids: Array = GameState.items.keys()
	if not ids.is_empty():
		@warning_ignore("integer_division")
		var each: int = maxi(1, PREWARM_ITEMS / ids.size())
		for id in ids:
			for i in each:
				_store(_make(id))
	for i in PREWARM_BILLS:
		_store(_make(CASH))


func _make(id: StringName) -> Item:
	var it := Item.new()
	it.item_id = id
	var scene: PackedScene = _cash_scene
	if id != CASH:
		var data: ItemData = GameState.items.get(id)
		scene = data.scene if data != null else null
	if scene != null:
		var visual := scene.instantiate()
		# Small carried items do not cast shadows (halves their draw calls).
		if visual is GeometryInstance3D:
			(visual as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.add_child(visual)
	return it


func _store(it: Item) -> void:
	if not _free.has(it.item_id):
		_free[it.item_id] = []
	(_free[it.item_id] as Array).append(it)


func get_item(id: StringName) -> Item:
	var arr: Array = _free.get(id, [])
	while not arr.is_empty():
		var it: Item = arr.pop_back()
		if is_instance_valid(it):
			it.reset()
			return it
	return _make(id)


func release(it: Item) -> void:
	if not is_instance_valid(it) or it.is_queued_for_deletion():
		return
	it.reset()
	if it.get_parent() != null:
		it.get_parent().remove_child(it)
	_store(it)


func _exit_tree() -> void:
	for arr: Array in _free.values():
		for it in arr:
			if is_instance_valid(it):
				it.free()
	_free.clear()
	# Drop the static caches so nothing is reported as leaked at exit.
	MeshKit.clear_caches()
	UiKit.clear_caches()
