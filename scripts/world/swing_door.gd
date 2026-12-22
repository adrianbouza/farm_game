class_name SwingDoor
extends Node3D
## Play-test 21: a small two-leaf door in a gap of a wooden fence (the Barn's
## yard had two bare gaps). It hangs between the fence's own end posts, is
## never locked and blocks nobody: whoever walks into it pushes the leaves
## away, the way they are going, and they swing back shut on their spring,
## like the zone gates (ZoneGate) do once their zone is bought.

## The gap between the fence's two end posts, centre to centre, along local X.
@export var width: float = 2.4

const POST := 0.1                       # half a fence post
const PUSH_FROM := 0.5
const PUSH_TO := 0.15
const SQUARE := PI * 0.5
const PUSH_SPEED := 16.0
const SPRING := 60.0
const DAMPING := 5.0

var _pivots: Array[Node3D] = []
var _sensor: Area3D
## How far the leaves stand open, in radians: above 0 towards local +Z.
var _angle: float = 0.0
var _speed: float = 0.0
## The way the leaves are being pushed (1, -1; 0 = nobody is at them).
var _pushed: float = 0.0


## Length of one leaf: half the clear gap, less a finger between the two.
func leaf() -> float:
	return width * 0.5 - POST - 0.04


func _ready() -> void:
	add_to_group("swing_doors")
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position.x = side * (width * 0.5 - POST)
		pivot.rotation.y = 0.0 if side < 0.0 else PI
		add_child(pivot)
		_pivots.append(pivot)
	_draw_leaves()
	Fence.follow(_draw_leaves)
	_sensor = Area3D.new()
	_sensor.name = "Sensor"
	_sensor.collision_layer = 0
	_sensor.collision_mask = 2 | 4          # the farmer and everyone else on foot
	_sensor.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# (deep enough for the bed frame, which is twice a wooden leaf)
	box.size = Vector3(width, 2.0, (somier_length() + 0.6) * 2.0)
	shape.shape = box
	shape.position.y = 1.0
	_sensor.add_child(shape)
	add_child(_sensor)


## Play-test 22: the door is one old bed frame hung on the first post, as
## long as the gap ("the mattress door should be one sheet"), until the Wooden
## Fences upgrade is bought: then the two wooden leaves it had.
func somier_length() -> float:
	return leaf() * 2.0 + 0.06


## True while the door is one bed frame.
func single() -> bool:
	return _leaves_wood == 0


func leaf_parts(wood: bool) -> Array:
	var K := MeshKit
	var l := leaf()
	if not wood:
		return ModelsV2.somier(somier_length())
	return [
		K.box(Vector3(l, 0.12, 0.09), Vector3(l * 0.5 + 0.02, 0.78, 0), Config.COL_WOOD),
		K.box(Vector3(l, 0.12, 0.09), Vector3(l * 0.5 + 0.02, 0.36, 0), Config.COL_WOOD),
		K.box(Vector3(l * 1.04, 0.1, 0.07), Vector3(l * 0.5 + 0.02, 0.57, 0), Config.COL_WOOD.lightened(0.18), Vector3(0, 0, rad_to_deg(atan2(0.42, l)))),
		K.box(Vector3(0.1, 0.62, 0.1), Vector3(0.07, 0.57, 0), Config.COL_WOOD),
		K.box(Vector3(0.1, 0.62, 0.1), Vector3(l - 0.03, 0.57, 0), Config.COL_WOOD),
	]


var _leaves_wood: int = -1

func _draw_leaves() -> void:
	var wood := Fence.wooden()
	if _leaves_wood == int(wood):
		return
	_leaves_wood = int(wood)
	for i in _pivots.size():
		var pivot := _pivots[i]
		for c in pivot.get_children():
			pivot.remove_child(c)
			c.queue_free()
		if wood or i == 0:
			pivot.add_child(Fence.wired(leaf_parts(wood), "swing_door_%s_%d" % ["wood" if wood else "somier", int(round(leaf() * 100.0))]))


## How far past the line a walker holds the leaves open (clear of their tips).
func hold() -> float:
	return (somier_length() if single() else leaf()) + 0.3


func _physics_process(delta: float) -> void:
	var push := _push()
	if push > 0.0:
		_angle = move_toward(_angle, _pushed * push * SQUARE, PUSH_SPEED * delta)
		_speed = 0.0
	elif _angle != 0.0 or _speed != 0.0:
		_speed += (-SPRING * _angle - DAMPING * _speed) * delta
		_angle += _speed * delta
		if absf(_angle) > SQUARE:
			_angle = signf(_angle) * SQUARE
			_speed = 0.0
		if absf(_angle) < 0.01 and absf(_speed) < 0.06:
			_angle = 0.0
			_speed = 0.0
	else:
		return
	_pivots[0].rotation.y = -_angle
	_pivots[1].rotation.y = PI + _angle


## How far the leaves are pushed open now (0 to 1) by whoever is furthest into
## them; the first one to reach the shut leaves sets the way they swing.
func _push() -> float:
	if not _sensor.has_overlapping_bodies():
		_pushed = 0.0
		return 0.0
	var spots: Array[Vector3] = []
	for body: Node3D in _sensor.get_overlapping_bodies():
		var at := to_local(body.global_position)
		if absf(at.x) < width * 0.5:
			spots.append(at)
	if _pushed == 0.0:
		for at in spots:
			if absf(at.z) < PUSH_FROM:
				_pushed = -1.0 if at.z > 0.0 else 1.0
				if GameState.player() != null and GameState.player().global_position.distance_to(global_position) < 9.0:
					AudioManager.play("pop", 0.55, -14.0)
				break
		if _pushed == 0.0:
			return 0.0
	var most := 0.0
	var held := false
	for at in spots:
		var along := at.z * _pushed
		if along > -PUSH_FROM and along < hold():
			held = true
			most = maxf(most, smoothstep(-PUSH_FROM, PUSH_TO, along))
	if not held:
		_pushed = 0.0
		return 0.0
	return maxf(most, 0.02)


## The leaves' angle: 0 shut, above 0 pushed to local +Z, below to local -Z.
func leaf_angle() -> float:
	return _angle
