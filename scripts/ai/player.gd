class_name Player
extends CharacterBody3D
## The farmer. Everything is done by walking: harvesting is automatic on ripe
## tiles, and zones/pads react to the player standing in them.

var stack: ItemStack
var model: CharacterModel
## Set by tests / demo bots: world position to walk towards (null = use input).
var auto_move: Variant = null

var _pickup_timer: float = 0.0
var _pitch_steps: int = 0
var _pitch_idle: float = 0.0
var _step_timer: float = 0.0
var _barrow: Node3D


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 8
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)
	model = CharacterModel.new()
	add_child(model)
	model.setup(Config.COL_PLAYER, true)
	stack = ItemStack.new()
	stack.name = "Stack"
	stack.capacity_getter = func() -> int: return int(GameState.get_stat("player_capacity"))
	stack.show_labels = true
	stack.body = self
	stack.position = Vector3(0, 0.62, -0.44)
	add_child(stack)
	# The camera is far away (orthographic), so 3D sounds are heard from here.
	var listener := AudioListener3D.new()
	listener.position.y = 1.0
	add_child(listener)
	listener.make_current()
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_barrow())
	_refresh_barrow()


func has_wheelbarrow() -> bool:
	return GameState.get_stat("wheelbarrow") > 0.0


## Wheelbarrow upgrade: the stack moves into a barrow pushed in front.
func _refresh_barrow() -> void:
	var on := has_wheelbarrow()
	if on and _barrow == null:
		_barrow = MeshKit.model("wheelbarrow")
		_barrow.position = Vector3(0, 0, 0.95)
		add_child(_barrow)
	if _barrow != null:
		_barrow.visible = on
	stack.pile = on
	stack.position = Vector3(0, 0.55, 1.1) if on else Vector3(0, 0.62, -0.44)


func _input_vector() -> Vector2:
	if auto_move != null:
		var to: Vector3 = (auto_move as Vector3) - global_position
		to.y = 0.0
		if to.length() < 0.15:
			return Vector2.ZERO
		# Convert the world direction back into screen space.
		var local := to.normalized().rotated(Vector3.UP, -deg_to_rad(Config.CAMERA_YAW_DEG))
		return Vector2(local.x, local.z)
	var k := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		k.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		k.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		k.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		k.y += 1.0
	if k != Vector2.ZERO:
		return k.normalized()
	return GameState.joystick_vector.limit_length(1.0)


func is_moving() -> bool:
	return velocity.length() > 0.3


func _physics_process(delta: float) -> void:
	var input := _input_vector()
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, deg_to_rad(Config.CAMERA_YAW_DEG))
	var speed: float = GameState.get_stat("player_speed")
	velocity = velocity.move_toward(dir * speed, speed / Config.PLAYER_ACCEL_TIME * delta)
	velocity.y = 0.0
	move_and_slide()
	position.y = 0.0
	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-delta * 14.0))
	model.animate(delta, velocity.length() / speed, has_wheelbarrow())

	# Automatic harvesting at the pick-up interval.
	var interval: float = GameState.get_stat("pickup_interval")
	_pickup_timer += delta
	var guard := 0
	while _pickup_timer >= interval and guard < 16:
		guard += 1
		if not _try_harvest():
			break
		_pickup_timer -= interval
	_pickup_timer = minf(_pickup_timer, interval)

	_pitch_idle += delta
	if _pitch_idle > Config.PICKUP_PITCH_RESET:
		_pitch_steps = 0
	if is_moving():
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.27
			AudioManager.play("step", randf_range(0.9, 1.15), -17.0)


func _try_harvest() -> bool:
	for f: Field in get_tree().get_nodes_in_group("fields"):
		if not f.is_visible_in_tree():
			continue
		var id: StringName = f.item_id()
		if stack.has_space_for(id) and f.harvest_near(global_position, Config.HARVEST_RADIUS):
			stack.push(id, f.last_harvest_position)
			on_item_picked()
			# Wide Scythe: also takes every other ripe tile within its radius.
			var level := int(GameState.get_stat("scythe_level"))
			if level > 0:
				var radius := Config.SCYTHE_BASE + Config.SCYTHE_STEP * (level - 1)
				var guard := 0
				while guard < 24 and stack.has_space_for(id) and f.harvest_near(global_position, radius):
					guard += 1
					stack.push(id, f.last_harvest_position)
			return true
	return false


## Pop sound whose pitch climbs while items keep arriving.
func on_item_picked() -> void:
	_pitch_idle = 0.0
	_pitch_steps += 1
	AudioManager.play("pop", 0.9 + minf(_pitch_steps, 30) * 0.035, -5.0)
	AudioManager.haptic()
