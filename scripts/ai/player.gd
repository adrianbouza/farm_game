class_name Player
extends CharacterBody3D
## The farmer. Everything is done by walking: harvesting is automatic on ripe
## tiles, and zones/pads react to the player standing in them.

var stack: ItemStack
var model: CharacterRig
## Set by tests / demo bots: world position to walk towards (null = use input).
var auto_move: Variant = null

var _pickup_timer: float = 0.0
var _pitch_steps: int = 0
var _pitch_idle: float = 0.0
var _step_timer: float = 0.0
var _barrow: Node3D
var _ring: MeshInstance3D
var _arrow: Node3D
var _session_time: float = 0.0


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
	model = CharacterRig.new()
	add_child(model)
	_apply_look()
	_refresh_rosette()
	EventBus.appearance_changed.connect(_on_look_changed)
	EventBus.unlocked.connect(func(_id: StringName) -> void: model.play(&"celebrate"))
	EventBus.item_sold.connect(func(_id: StringName, _price: int) -> void: model.express(&"happy", 1.0))
	_build_marker()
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


func _apply_look() -> void:
	model.apply(AppearanceData.from_dict(SaveManager.appearance))


func _on_look_changed() -> void:
	_apply_look()
	_refresh_rosette()
	model.play(&"celebrate")


## A short celebration (building stages, v5).
func cheer() -> void:
	model.play(&"celebrate")


## v5 (8.5): the blue-ribbon rosette of Prize Produce, pinned to the farmer's chest.
func _refresh_rosette() -> void:
	var have := model.body.get_node_or_null("Rosette")
	var want := GameState.flags.has("cosmetic_rosette")
	if want == (have != null):
		return
	if have != null:
		have.queue_free()
		return
	var blue := Color("2f6fd0")
	var r := MeshKit.instance([
		MeshKit.cyl(0.07, 0.07, 0.02, Vector3(0, 0, 0), blue, Vector3(90, 0, 0), 10),
		MeshKit.cyl(0.035, 0.035, 0.03, Vector3(0, 0, 0.005), Color("f2c94c"), Vector3(90, 0, 0), 8),
		MeshKit.box(Vector3(0.035, 0.11, 0.012), Vector3(-0.025, -0.1, 0), blue, Vector3(0, 0, -12)),
		MeshKit.box(Vector3(0.035, 0.11, 0.012), Vector3(0.025, -0.1, 0), blue, Vector3(0, 0, 12))])
	r.name = "Rosette"
	r.position = Vector3(0.15, 0.93, 0.25)
	model.body.add_child(r)


## The player is no longer "the blue one": a soft warm-white ring under the
## feet (no other character has one) and, for the first seconds of each
## session, an arrow above the head.
func _build_marker() -> void:
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5
	torus.outer_radius = 0.62
	torus.rings = 24
	torus.ring_segments = 4
	_ring.mesh = torus
	_ring.scale = Vector3(1, 0.05, 1)
	_ring.position.y = 0.03
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(Config.COL_PLAYER_RING, 0.85)
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	var glow := MeshKit.ground_quad(Vector2(1.7, 1.7), Color.WHITE, 0.025)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(Config.COL_PLAYER_RING, 0.4)
	gm.albedo_texture = UiKit.glow_texture()
	glow.material_override = gm
	add_child(glow)
	_arrow = Node3D.new()
	_arrow.position.y = 2.45
	_arrow.add_child(UiKit.sprite3d(UiKit.arrow_texture(), 0.55, 6))
	add_child(_arrow)


func _tick_marker(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_session_time += real
	var pulse := 1.0 + sin(_session_time * 3.0) * 0.05
	_ring.scale = Vector3(pulse, 0.05, pulse)
	if _arrow.visible:
		_arrow.position.y = 2.45 + absf(sin(_session_time * 4.0)) * 0.18
		if _session_time >= Config.PLAYER_ARROW_TIME:
			_arrow.visible = false


## Called by a Woodlot/Quarry node while the player works it.
func on_gathering(id: StringName, at: Vector3) -> void:
	model.play(&"chop" if id == &"log" else &"mine")
	if velocity.length() < 0.5:
		var to := at - global_position
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.2)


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
	var speed: float = GameState.get_stat("player_speed") * GameState.boost("speed")
	# v5 (9.3): paths are faster (play-test 3: no combo or momentum boost any
	# more, a steady cruise speed instead).
	var travel := Travel.instance()
	if travel != null:
		speed *= travel.speed_mult()
	velocity = velocity.move_toward(dir * speed, speed / Config.PLAYER_ACCEL_TIME * delta)
	velocity.y = 0.0
	move_and_slide()
	position.y = 0.0
	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-delta * 14.0))
	var carry := CharacterRig.Carry.NONE
	if has_wheelbarrow():
		carry = CharacterRig.Carry.FRONT
	elif stack.total() > 0 and not model.is_playing(&"swipe") and not model.is_playing(&"chop") and not model.is_playing(&"mine"):
		carry = CharacterRig.Carry.STACK
	model.set_base_expression(&"strained" if stack.is_full() and stack.total() > 0 else &"neutral")
	model.animate(delta, velocity.length() / speed, carry)
	_tick_marker(delta)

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
			model.play(&"swipe")
			on_item_picked()
			var fun := Engagement.instance()
			if fun != null:
				fun.harvested(id, f.last_harvest_position)
			# Wide Scythe: also takes every other ripe tile within its radius.
			var level := int(GameState.get_stat("scythe_level"))
			if level > 0:
				var radius := Config.SCYTHE_BASE + Config.SCYTHE_STEP * (level - 1)
				var guard := 0
				while guard < 24 and stack.has_space_for(id) and f.harvest_near(global_position, radius):
					guard += 1
					stack.push(id, f.last_harvest_position)
					if fun != null:
						fun.harvested(id, f.last_harvest_position)
			return true
	return false


## Pop sound whose pitch climbs while items keep arriving.
func on_item_picked() -> void:
	_pitch_idle = 0.0
	_pitch_steps += 1
	AudioManager.play("pop", 0.9 + minf(_pitch_steps, 30) * 0.035, -5.0)
	AudioManager.haptic()
