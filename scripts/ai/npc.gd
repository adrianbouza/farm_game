class_name Npc
extends CharacterBody3D
## Shared body for helpers and customers: the modular character rig + navigation.
## Paths come from the baked navigation map and are walked as a polyline, which
## stays exact at any time scale (no overshoot, no physics pushing, no getting
## stuck on corners).

var model: CharacterRig
var agent: NavigationAgent3D
var speed: float = 3.0
var loops_done: int = 0

var _path: PackedVector3Array = PackedVector3Array()
var _path_index: int = 0
var _dest: Vector3 = Vector3.ZERO
var _has_dest: bool = false
var _retry: float = 0.0


func build_body(p_look: AppearanceData, p_outfit: OutfitData = null) -> void:
	collision_layer = 4
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)
	model = CharacterRig.new()
	add_child(model)
	model.apply(p_look, p_outfit)
	agent = NavigationAgent3D.new()
	agent.radius = 0.4
	agent.avoidance_enabled = false
	add_child(agent)
	if not EventBus.nav_rebaked.is_connected(_on_nav_rebaked):
		EventBus.nav_rebaked.connect(_on_nav_rebaked)


func go_to(p: Vector3) -> void:
	_dest = Vector3(p.x, 0.0, p.z)
	_has_dest = true
	agent.target_position = _dest
	_compute_path()


func has_destination() -> bool:
	return _has_dest


func _on_nav_rebaked() -> void:
	if _has_dest and is_inside_tree():
		_path = PackedVector3Array()
		_retry = 0.0


func _compute_path() -> void:
	_path = PackedVector3Array()
	_path_index = 0
	if not is_inside_tree():
		return
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return
	_path = NavigationServer3D.map_get_path(map, global_position, _dest, true)


## Advances along the path. Returns true once the destination is reached.
func walk(delta: float) -> bool:
	if not _has_dest:
		velocity = Vector3.ZERO
		return true
	if _path.is_empty():
		velocity = Vector3.ZERO
		_retry -= delta
		if _retry <= 0.0:
			_retry = 0.25
			_compute_path()
		if _path.is_empty():
			return false
	var remaining := speed * delta
	var pos := global_position
	while remaining > 0.0 and _path_index < _path.size():
		var wp := _path[_path_index]
		wp.y = 0.0
		var to := wp - pos
		to.y = 0.0
		var d := to.length()
		if d <= remaining:
			pos = wp
			remaining -= d
			_path_index += 1
		else:
			pos += to / d * remaining
			remaining = 0.0
	var moved := pos - global_position
	moved.y = 0.0
	velocity = moved / maxf(delta, 0.0001)
	pos.y = 0.0
	global_position = pos
	if moved.length() > 0.0005:
		rotation.y = lerp_angle(rotation.y, atan2(moved.x, moved.z), minf(1.0, delta * 12.0))
	if _path_index >= _path.size():
		_has_dest = false
		velocity = Vector3.ZERO
		return true
	return false


func face(point: Vector3) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() > 0.01:
		rotation.y = atan2(to.x, to.z)
