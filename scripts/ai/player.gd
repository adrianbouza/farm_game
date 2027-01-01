class_name Player
extends CharacterBody3D
## The farmer. Everything is done by walking: harvesting is automatic on ripe
## tiles, and zones/pads react to the player standing in them.

var _pack: Node3D          # play-test 8: the carrying frame on the back
var stack: ItemStack
var model: CharacterRig
## Set by tests / demo bots: world position to walk towards (null = use input).
var auto_move: Variant = null

var _pickup_timer: float = 0.0
var _pitch_steps: int = 0
var _pitch_idle: float = 0.0
var _step_timer: float = 0.0
var _barrow: Node3D
var _bike: Node3D
var _hop: float = 0.0
var _fence_free: Array = []          # wooden fence bodies the bicycle passes through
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
	# Play-test 14: tap the farmer for their card (name, look, what they carry).
	Tappable.attach(self, Vector3(1.0, 1.9, 1.0), _info)
	EventBus.appearance_changed.connect(_on_look_changed)
	EventBus.unlocked.connect(func(_id: StringName) -> void: model.play(&"celebrate"))
	EventBus.item_sold.connect(func(_id: StringName, _price: int) -> void: model.express(&"happy", 1.0))
	_build_marker()
	stack = ItemStack.new()
	stack.name = "Stack"
	stack.capacity_getter = func() -> int: return int(GameState.get_stat("player_capacity")) + int(Config.VEHICLE_CAPACITY.get(GameState.vehicle(), 0))
	stack.show_labels = true
	stack.body = self
	stack.position = Vector3(0, 0.62, -0.44)
	add_child(stack)
	# Play-test 8: what the farmer carries sits on a frame on their back.
	_pack = MeshKit.model("backpack")
	_pack.name = "Backpack"
	add_child(_pack)
	# The camera is far away (orthographic), so 3D sounds are heard from here.
	var listener := AudioListener3D.new()
	listener.position.y = 1.0
	add_child(listener)
	listener.make_current()
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_barrow())
	EventBus.vehicle_changed.connect(func(_id: StringName) -> void: _refresh_barrow())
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
	# Tall grass is cut with a swing (the same sweep as digging).
	# Play-test 21: with the tool in hand: a sickle, an axe, a pickaxe.
	if id == &"cut_grass":
		model.play(&"swipe", false, "prop_sickle")
	elif id == &"log":
		model.play(&"chop", false, "prop_axe")
	else:
		model.play(&"mine", false, "prop_pickaxe")
	if velocity.length() < 0.5:
		var to := at - global_position
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.2)


## Pushing the wheelbarrow (play-test 4: taken from and parked at the Farmhouse).
func has_wheelbarrow() -> bool:
	return GameState.vehicle() == &"wheelbarrow" and GameState.owns_vehicle(&"wheelbarrow")


func riding_bike() -> bool:
	return GameState.vehicle() == &"bicycle" and GameState.owns_vehicle(&"bicycle")


## The stack moves into the barrow pushed in front, or the bicycle's basket.
func _refresh_barrow() -> void:
	var on := has_wheelbarrow()
	if on and _barrow == null:
		_barrow = MeshKit.model("wheelbarrow")
		_barrow.position = Vector3(0, 0, 0.95)
		add_child(_barrow)
	if _barrow != null:
		_barrow.visible = on
	var bike := riding_bike()
	if bike and _bike == null:
		_bike = MeshKit.model("bicycle")
		add_child(_bike)
	if _bike != null:
		_bike.visible = bike
	stack.pile = on or bike
	if on:
		stack.position = Vector3(0, 0.55, 1.1)
	elif bike:
		stack.position = Vector3(0, 0.95, 0.78)
	else:
		stack.position = Vector3(0, 0.62, -0.44)
	if _pack != null:
		_pack.visible = not on and not bike
	model.position.y = 0.32 if bike else 0.0
	_set_fence_hopping(bike)


## While riding, wooden fences do not stop the farmer (they are hopped over).
func _set_fence_hopping(on: bool) -> void:
	for b in _fence_free:
		if is_instance_valid(b):
			remove_collision_exception_with(b)
	_fence_free.clear()
	if not on or not is_inside_tree():
		return
	for b in get_tree().get_nodes_in_group("wood_fences"):
		add_collision_exception_with(b)
		_fence_free.append(b)


## True when a wooden fence is right under the farmer (the bicycle is hopping it).
func _over_fence() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.45
	q.shape = sph
	q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.6, 0))
	q.collision_mask = 1
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 6):
		var c: Object = hit["collider"]
		if c is Node and (c as Node).is_in_group("wood_fences"):
			return true
	return false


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


## Play-test 12: the farmer walks on the ground, or on a raised floor where a
## building has one (the Train Station's ramp and platform).
func _floor_y() -> float:
	var y := 0.0
	for f: Node in get_tree().get_nodes_in_group("raised_floors"):
		y = maxf(y, float(f.call("floor_height", global_position)))
	return y


func is_moving() -> bool:
	return velocity.length() > 0.3


## Play-test 26 (the user: "you should not interact with something while
## running. you have to stop."): the farmer picks, tends, gathers, hands over
## and takes only while standing (the rule the pads always had). Running past
## a shelf or through a block does nothing.
func is_still() -> bool:
	return PadLoader.is_still(self)


func _physics_process(delta: float) -> void:
	var input := _input_vector()
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, deg_to_rad(Config.CAMERA_YAW_DEG))
	var speed: float = GameState.get_stat("player_speed") * GameState.boost("speed")
	if riding_bike():
		speed *= Config.BIKE_SPEED_MULT
		# A hop over a wooden fence: up and down again.
		if _hop <= 0.0 and _over_fence():
			_hop = Config.BIKE_HOP_TIME
			AudioManager.play("pop", 0.6, -8.0)
		if _hop > 0.0:
			_hop -= delta
			var k := clampf(1.0 - _hop / Config.BIKE_HOP_TIME, 0.0, 1.0)
			var lift := sin(k * PI) * 0.7
			model.position.y = 0.32 + lift
			if _bike != null:
				_bike.position.y = lift
			stack.position.y = 0.95 + lift
	# v5 (9.3): paths are faster (play-test 3: no combo or momentum boost any
	# more, a steady cruise speed instead).
	var travel := Travel.instance()
	if travel != null:
		speed *= travel.speed_mult()
	velocity = velocity.move_toward(dir * speed, speed / Config.PLAYER_ACCEL_TIME * delta)
	velocity.y = 0.0
	move_and_slide()
	position.y = _floor_y()
	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-delta * 14.0))
	var carry := CharacterRig.Carry.NONE
	if has_wheelbarrow() or riding_bike():
		carry = CharacterRig.Carry.FRONT
	elif stack.total() > 0 and not model.is_playing(&"swipe") and not model.is_playing(&"chop") and not model.is_playing(&"mine"):
		carry = CharacterRig.Carry.STACK
	model.set_base_expression(&"strained" if stack.is_full() and stack.total() > 0 else &"neutral")
	model.animate(delta, velocity.length() / speed, carry)
	_tick_marker(delta)

	# Automatic harvesting at the pick-up interval (play-test 26: standing).
	var interval: float = GameState.get_stat("pickup_interval")
	var still := is_still()
	_pickup_timer += delta
	var guard := 0
	while still and _pickup_timer >= interval and guard < 16:
		guard += 1
		if not _try_harvest():
			break
		_pickup_timer -= interval
	_pickup_timer = minf(_pickup_timer, interval)
	_tend(delta, still)

	_pitch_idle += delta
	if _pitch_idle > Config.PICKUP_PITCH_RESET:
		_pitch_steps = 0
	if is_moving():
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.27
			AudioManager.play("step", randf_range(0.9, 1.15), -17.0)


func _try_harvest() -> bool:
	if stack.is_full():
		return false
	for f in Field.owned(get_tree()):
		var id := f.harvest_near(global_position, Config.HARVEST_RADIUS)
		if id == &"":
			continue
		_take_harvest(id, f.last_harvest_position)
		# (play-test 16: a quick reach down, not a sweep with both arms)
		model.play(&"pick")
		on_item_picked()
		var fun := Engagement.instance()
		if fun != null:
			fun.harvested(id, f.last_harvest_position)
		# Wide Scythe: also takes every other ripe cell within its radius.
		var level := int(GameState.get_stat("scythe_level"))
		if level > 0:
			var radius := Config.SCYTHE_BASE + Config.SCYTHE_STEP * (level - 1)
			var guard := 0
			while guard < 24 and not stack.is_full():
				guard += 1
				var more := f.harvest_near(global_position, radius)
				if more == &"":
					break
				_take_harvest(more, f.last_harvest_position)
				if fun != null:
					fun.harvested(more, f.last_harvest_position)
		return true
	return false


## Play-test 14: a big cell gives Field.YIELD items (as many as there is room for).
func _take_harvest(id: StringName, from: Vector3) -> void:
	for k in Field.YIELD:
		if k > 0 and not stack.has_space_for(id):
			return
		stack.push(id, from)


# ---------------------------------------------------------------- play-test 4: tending the farmland
var _tend_cool: float = 0.0
var _wrong_seed_cool: float = 0.0


## What the farmer is doing to the block they stand in (&"" = nothing):
## &"hoe" digging, &"toss" spreading scraps, &"sow" sowing.
var _tending: StringName = &""


## Play-test 21: the block under the farmer is worked as one, wherever in it
## they stand: its wild cells are dug one after another (the hoe), then the
## dug ones take the Scraps carried, one each, then the composted ones are
## sown from a seed bag (play-test 19: one bag sows the block's four cells).
## Each cell takes a moment (Config.DIG_TIME, SPREAD_TIME, SOW_TIME). The
## farmer went from cell to cell before, standing on each.
func _tend(delta: float, still: bool = true) -> void:
	_tend_cool -= delta
	_wrong_seed_cool -= delta
	var f := Field.block_under(get_tree(), global_position)
	var doing: StringName = &""
	if f != null and still:
		doing = _tend_block(f, delta)
	if doing == &"" and _tending != &"":
		model.stop_action()
	_tending = doing


## One frame of work on block `f`; returns what was done (see `_tending`).
func _tend_block(f: Field, delta: float) -> StringName:
	var i := f.nearest_in_state(Field.WILD, global_position)
	if i != -1:
		_work_on(f, i, &"hoe", "prop_hoe")
		if f.dig(i, delta):
			AudioManager.play("pop", 0.7, -8.0)
		return &"hoe"
	i = f.nearest_in_state(Field.DUG, global_position)
	if i != -1 and stack.count(&"scraps") > 0:
		_work_on(f, i, &"toss")
		if _tend_cool <= 0.0:
			_tend_cool = Config.SPREAD_TIME
			stack.pop_id(&"scraps")
			Fx.fly_item(&"scraps", stack.last_pop_position, _cell_top(f, i))
			f.compost(i)
			AudioManager.play("pop", 0.8, -6.0)
		return &"toss"
	i = f.nearest_in_state(Field.FED, global_position)
	if i == -1:
		return &""
	if f.seed_left() == 0:
		var seed := seed_for(f)
		if seed == &"" and top_seed() != &"" and _wrong_seed_cool <= 0.0:
			# The block already grows something else.
			_wrong_seed_cool = 2.5
			Fx.float_text(tr("This block grows %s") % tr(Tappable.item_name(f._item_of_crop(f.block_crop()))), _cell_top(f, i) + Vector3(0, 1.2, 0), Color("ffe9a8"))
		if seed == &"" or _tend_cool > 0.0 or not f.wants_bag(Field.crop_of_seed(seed)):
			return &""
		# Play-test 19: one bag sows the whole block: it is opened here.
		stack.pop_id(seed)
		_sow_from = stack.last_pop_position
		_sow_item = seed
		f.open_bag(Field.crop_of_seed(seed))
	_work_on(f, i, &"sow")
	if _tend_cool <= 0.0:
		_tend_cool = Config.SOW_TIME
		var item := _sow_item if _sow_item != &"" else Field.seed_of(f.seed_crop())
		if f.use_seed(i):
			Fx.fly_item(item, model.hand_position(), _cell_top(f, i), Callable(), 0.28)
			Fx.dust(_cell_top(f, i))
			AudioManager.play("pop", 1.1 + 0.06 * f.seed_left(), -6.0)
	return &"sow"


var _sow_from: Vector3 = Vector3.ZERO
var _sow_item: StringName = &""


func _cell_top(f: Field, i: int) -> Vector3:
	return f.to_global(f.cell_position(i)) + Vector3(0, 0.2, 0)


## Plays the work `action` (with `tool` in hand) and, standing still, turns
## the farmer to the cell being worked.
func _work_on(f: Field, i: int, action: StringName, tool: String = "") -> void:
	model.play(action, true, tool)
	if velocity.length() < 0.5:
		var to := f.to_global(f.cell_position(i)) - global_position
		if to.length() > 0.25:
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.2)


## The packet to plant in a block: its own crop's when it grows one, else the
## topmost packet (&"" if the stack has none that fits).
func seed_for(f: Field) -> StringName:
	var c := f.block_crop()
	if c == &"":
		return top_seed()
	var s := Field.seed_of(c)
	return s if stack.count(s) > 0 else &""


## The seed packet nearest the top of the stack (&"" if none).
func top_seed() -> StringName:
	for k in range(stack.items.size() - 1, -1, -1):
		if Field.crop_of_seed(stack.items[k]) != &"":
			return stack.items[k]
	return &""


## Pop sound whose pitch climbs while items keep arriving.
func on_item_picked() -> void:
	_pitch_idle = 0.0
	_pitch_steps += 1
	AudioManager.play("pop", 0.9 + minf(_pitch_steps, 30) * 0.035, -5.0)
	AudioManager.haptic()



# ---------------------------------------------------------------- the farmer's card (play-test 14)
## Name, a portrait, and what the farmer is carrying.
func _info() -> Dictionary:
	var look: Dictionary = SaveManager.appearance
	# Play-test 16: compact, beside the portrait (a phone held sideways left
	# room for nothing but the button): what the farmer carries, as icons.
	var counts := {}
	var order: Array = []
	for id: StringName in stack.items:
		if not counts.has(id):
			counts[id] = 0
			order.append(id)
		counts[id] += 1
	var items: Array = []
	for id: StringName in order:
		items.append([UiKit.item_icon(id), counts[id]])
	var side: Array = [
		{"label": tr("Carrying"), "bar": [stack.items.size(), stack.get_capacity()]},
		{"items": items, "empty": tr("Nothing yet")},
	]
	var hud := get_tree().get_first_node_in_group("hud")
	return {"title": AppearanceData.farmer_name(look), "portrait": look,
		"description": tr("Farmer of %s.") % SaveManager.farm_name,
		"side": side, "rows": [],
		"buttons": [{"text": "Change look", "action": func() -> void:
			if hud != null and hud.has_method("open_wardrobe"):
				hud.call("open_wardrobe")}]}
