class_name VehicleDock
extends Node3D
## Play-test 4: where the farm's vehicles park, beside the Farmhouse. One spot
## per vehicle (the wheelbarrow and the bicycle, both bought at the
## Farmhouse). Step on a spot to take the vehicle parked there; step on its
## spot again to leave it. The farmer uses one vehicle at a time, and parks it
## only when the stack fits in their arms again.

const SPOT_SIZE := Vector2(1.7, 2.0)
const SPOTS := {&"wheelbarrow": Vector3(-1.0, 0, 0), &"bicycle": Vector3(1.0, 0, 0)}
const NAMES := {&"wheelbarrow": "Wheelbarrow", &"bicycle": "Bicycle"}

var _parked: Dictionary = {}     # id -> Node3D (the parked model)
var _mats: Dictionary = {}       # id -> Node3D
var _areas: Dictionary = {}      # id -> Area3D
var _inside: Dictionary = {}     # id -> bool (the farmer was on the spot last tick)
var _shelter: Node3D


func _ready() -> void:
	add_to_group("vehicle_docks")
	_shelter = MeshKit.instance(_shelter_parts(), "vehicle_shelter")
	add_child(_shelter)
	for id: StringName in SPOTS:
		var at: Vector3 = SPOTS[id]
		var mat := MeshKit.instance([MeshKit.box(Vector3(SPOT_SIZE.x, 0.03, SPOT_SIZE.y), Vector3(0, 0.015, 0), Color("b8a58a")),
			MeshKit.box(Vector3(SPOT_SIZE.x - 0.2, 0.035, SPOT_SIZE.y - 0.2), Vector3(0, 0.02, 0), Color("d9c9a8"))], "vehicle_spot")
		mat.position = at
		add_child(mat)
		_mats[id] = mat
		var model := MeshKit.model(String(id))
		model.position = at + Vector3(0, 0, -0.1)
		add_child(model)
		_parked[id] = model
		var label := UiKit.label3d(NAMES[id], 34)
		mat.add_child(label)
		label.position = Vector3(0, 1.5, -0.6)
		var area := Area3D.new()
		area.collision_layer = 0
		area.collision_mask = 2
		area.monitorable = false
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(SPOT_SIZE.x - 0.3, 2.0, SPOT_SIZE.y - 0.3)
		shape.shape = box
		shape.position.y = 1.0
		area.add_child(shape)
		area.position = at
		add_child(area)
		_areas[id] = area
		_inside[id] = false
	Tappable.attach(self, Vector3(4.2, 2.2, 2.6), _info).position.y = 1.0
	EventBus.upgrade_bought.connect(_on_upgrade)
	EventBus.vehicle_changed.connect(func(_id: StringName) -> void: _refresh())
	_refresh()


## A vehicle just bought is ready to use at once (when the farmer is on foot).
func _on_upgrade(id: StringName, _level: int) -> void:
	if SPOTS.has(id) and GameState.vehicle() == &"" and GameState.owns_vehicle(id):
		GameState.set_vehicle(id)
	_refresh()


func _refresh() -> void:
	var any := false
	for id: StringName in SPOTS:
		var owned := GameState.owns_vehicle(id)
		any = any or owned
		(_mats[id] as Node3D).visible = owned
		(_parked[id] as Node3D).visible = owned and GameState.vehicle() != id
		(_areas[id] as Area3D).monitoring = owned
	_shelter.visible = any


func _physics_process(_delta: float) -> void:
	for id: StringName in SPOTS:
		var area: Area3D = _areas[id]
		if not area.monitoring:
			continue
		var player: Player = null
		for b in area.get_overlapping_bodies():
			if b is Player:
				player = b
		var on := player != null
		# Act once per visit: stepping on the spot, not standing on it.
		if on and not _inside[id]:
			_use(id, player)
		_inside[id] = on


func _use(id: StringName, player: Player) -> void:
	var using := GameState.vehicle()
	if using == &"":
		GameState.set_vehicle(id)
		AudioManager.play("pop", 1.2, -4.0)
		Fx.float_text(NAMES[id], player.global_position + Vector3(0, 2.4, 0), Color.WHITE)
		return
	if using != id:
		var text := "Park the wheelbarrow on its own spot first" if using == &"wheelbarrow" else "Park the bicycle on its own spot first"
		Fx.float_text(text, player.global_position + Vector3(0, 2.4, 0), Color.WHITE)
		return
	# Parking: the stack has to fit in the farmer's arms again.
	if player.stack.total() > int(GameState.get_stat("player_capacity")):
		Fx.float_text("Unload some items first", player.global_position + Vector3(0, 2.4, 0), Color.WHITE)
		return
	GameState.set_vehicle(&"")
	AudioManager.play("pop", 0.9, -4.0)


func _shelter_parts() -> Array:
	# A small lean-to with a tiled roof over the two spots.
	var K := MeshKit
	var p: Array = []
	for x: float in [-2.0, 0.0, 2.0]:
		p.append(K.box(Vector3(0.14, 2.0, 0.14), Vector3(x, 1.0, -1.05), Models.WOOD_D))
	p.append(K.box(Vector3(4.3, 0.12, 0.16), Vector3(0, 2.0, -1.05), Models.WOOD_D))
	p.append(K.box(Vector3(4.4, 0.1, 1.0), Vector3(0, 2.05, -0.7), ModelsV2.HORREO_TILE, Vector3(-14, 0, 0)))
	p.append(K.box(Vector3(4.4, 0.06, 0.12), Vector3(0, 1.94, -0.2), ModelsV2.HORREO_TILE_D))
	return p


func _info() -> Dictionary:
	var rows: Array = []
	for id: StringName in SPOTS:
		if GameState.owns_vehicle(id):
			rows.append(Tappable.row(NAMES[id], "in use" if GameState.vehicle() == id else "parked here"))
	return {"title": "Vehicles", "description": "Step on a spot to take its vehicle; step on it again to leave it. The wheelbarrow carries 40 more items; the bicycle is fast, hops wooden fences and has a basket for 12.",
		"rows": rows}
