class_name ZoneGate
extends Node3D
## Gate closing the fence gap of a locked zone, plus the grey veil over the
## zone. Target node of an "expansion" unlock: opens instead of appearing.

@export var zone_name: String = "Zone"
## The zone's rectangle in world X/Z (used for the veil and camera bounds).
@export var zone_rect: Rect2 = Rect2(0, 0, 10, 10)
## v5: what the camera may show once the zone is open, when that is more than
## the veiled plot (lanes that open with it). Empty = the zone rectangle.
@export var camera_rect: Rect2 = Rect2()


func view_rect() -> Rect2:
	return camera_rect if camera_rect.has_area() else zone_rect


## v4: fences of the locked plot (a Node3D of Fence scenes). They are taken
## away together with the gate when the zone opens, so the field is open ground.
@export var plot_fences: NodePath
## Play-test 3: the side the two leaves open to (1 = local +Z, -1 = local -Z).
## The generator picks the side where open leaves cross no fence.
@export var swing: float = 1.0
## Play-test 18: the side (1 = local +Z, -1 = local -Z, 0 = neither) where a
## fence runs so near that a leaf pushed that way stops short of square.
@export var tight: float = 0.0

## Play-test 22: until the Wooden Fences upgrade the gate is one old bed frame
## ("the mattress door should be one sheet"), hung on one post (-1 = local -X,
## 1 = local +X) and as long as the gap. The generator picks the post and how
## far the frame opens to local +Z and to local -Z, in degrees (square, unless
## a fence stands there: the footbridge's rail at the Sheep Meadow's gate).
@export var somier_hinge: float = -1.0
@export var somier_limits: Vector2 = Vector2(90, 90)

## Inner faces of the posts, where the leaves hang (the posts stand at +-1.75 m).
const HINGE := 1.62
const LEAF := 1.56
const SOMIER := 2.0 * HINGE - 0.06
## Play-test 18: a gate is pushed. Whoever walks into the shut leaves swings
## them away, the way they are going, as far as they have walked into them: it
## starts PUSH_FROM metres before the gate's line and the leaves stand square
## PUSH_TO past it. They are held until the walker is HOLD past the line (clear
## of the leaves' tips), then they swing back on their spring, through shut and
## back, like a tavern's doors. (Play-test 8's gate opened by itself, always to
## the same side, for anyone within two metres.)
const PUSH_FROM := 0.6
const PUSH_TO := 0.15
const HOLD := 1.85
const SENSE := Vector2(3.5, 3.8)      # (across x along): whom the gate looks at
const SQUARE := PI * 0.5
const TIGHT := deg_to_rad(60.0)
const PUSH_SPEED := 16.0               # rad/s: a runner's push
const SPRING := 60.0
const DAMPING := 5.0

var is_open: bool = false

var _pivots: Array[Node3D] = []
var _body: StaticBody3D
## Play-test 8: an opened gate falls shut behind whoever went through (it
## stood open for good before). It never blocks anyone.
var _sensor: Area3D
## How far the leaves stand open, in radians: above 0 towards local +Z.
var _angle: float = 0.0
var _speed: float = 0.0
## The way the leaves are being pushed (1, -1; 0 = nobody is at them).
var _pushed: float = 0.0
var _veil: MeshInstance3D
var _label: Label3D


## Play-test 22: two stout stakes and one old bed frame between them, until
## the Wooden Fences upgrade is bought: then the wooden gate it was.
var _posts: Node3D
var _gate_wood: int = -1


## True while the gate is one bed frame.
func single() -> bool:
	return _gate_wood == 0


## The pivot the bed frame hangs on.
func _somier_pivot() -> int:
	return 0 if somier_hinge < 0.0 else 1


## How far a leaf reaches from its hinge.
func reach() -> float:
	return SOMIER if single() else LEAF


## How far past the line a walker holds the gate open (clear of the leaves' tips).
func hold() -> float:
	return reach() + HOLD - LEAF

func _draw_gate() -> void:
	var wood := Fence.wooden()
	if _gate_wood == int(wood):
		return
	_gate_wood = int(wood)
	if _posts != null:
		remove_child(_posts)
		_posts.queue_free()
	_posts = MeshKit.model("gate_posts" if wood else "gate_posts_stake")
	add_child(_posts)
	for i in _pivots.size():
		var pivot := _pivots[i]
		for c in pivot.get_children():
			pivot.remove_child(c)
			c.queue_free()
		if wood:
			pivot.add_child(MeshKit.model("gate_leaf_half"))
		elif i == _somier_pivot():
			pivot.add_child(Fence.wired(ModelsV2.somier(SOMIER), "gate_somier"))


func _ready() -> void:
	add_to_group("zone_gates")
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position.x = side * HINGE
		pivot.rotation.y = 0.0 if side < 0.0 else PI
		add_child(pivot)
		_pivots.append(pivot)
	_draw_gate()
	Fence.follow(_draw_gate)
	_body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 1.6, 0.3)
	shape.shape = box
	shape.position.y = 0.8
	_body.add_child(shape)
	add_child(_body)
	_veil = MeshKit.ground_quad(zone_rect.size, Color(0.36, 0.42, 0.36, 0.42), 0.045)
	_veil.material_override = (_veil.material_override as StandardMaterial3D).duplicate()
	_veil.top_level = true
	add_child(_veil)
	_veil.global_transform = Transform3D(Basis(), Vector3(zone_rect.get_center().x, 0.045, zone_rect.get_center().y))
	_label = UiKit.label3d(zone_name, 56)
	_label.position.y = 2.1
	add_child(_label)
	_sensor = Area3D.new()
	_sensor.name = "Sensor"
	_sensor.collision_layer = 0
	_sensor.collision_mask = 2 | 4          # the farmer and everyone else on foot
	_sensor.monitorable = false
	_sensor.monitoring = false
	var sshape := CollisionShape3D.new()
	var sbox := BoxShape3D.new()
	# (deep enough for the bed frame, which reaches twice as far as a wooden leaf)
	sbox.size = Vector3(SENSE.x, 2.0, maxf(SENSE.y, (SOMIER + HOLD - LEAF + 0.1) * 2.0))
	sshape.shape = sbox
	sshape.position.y = 1.0
	_sensor.add_child(sshape)
	add_child(_sensor)


## Called by Main for the unlock state (instead of the default show/hide).
func set_unlocked(on: bool, animate: bool) -> void:
	is_open = on
	_body.collision_layer = 0 if on else 1
	_label.visible = not on
	var plot := get_node_or_null(plot_fences) as Node3D
	_sensor.monitoring = on and plot == null
	_pushed = 0.0
	_angle = 0.0
	_speed = 0.0
	if plot != null:
		_set_plot(plot, not on, animate)
		# With the plot open the gate itself goes too.
		if on and animate and is_inside_tree():
			var gone := create_tween()
			gone.tween_interval(0.9)
			gone.tween_property(self, "scale", Vector3.ONE * 0.01, 0.25)
			gone.tween_callback(func() -> void: _hide_gate())
		elif on:
			_hide_gate()
	if animate and is_inside_tree():
		# Unlatched: the leaves are flung open and swing themselves shut.
		if on:
			_speed = swing * 11.0
		var mat := _veil.material_override as StandardMaterial3D
		var tw := create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.0 if on else 0.42, 0.8)
		tw.tween_callback(func() -> void: _veil.visible = not on)
		Fx.dust(global_position + Vector3(0, 0.3, 0))
		Fx.confetti(global_position + Vector3(0, 0.5, 0))
	else:
		_veil.visible = not on
	_pose()


## Play-test 18: pushed by whoever walks into it, then back on its spring (only
## once the zone is bought; a plot's gate goes away instead).
func _physics_process(delta: float) -> void:
	if not is_open:
		return
	var push := _push()
	if push > 0.0:
		_angle = move_toward(_angle, _pushed * push * limit(_pushed), PUSH_SPEED * delta)
		_speed = 0.0
	elif _angle != 0.0 or _speed != 0.0:
		_speed += (-SPRING * _angle - DAMPING * _speed) * delta
		_angle += _speed * delta
		# (The posts stop a leaf that swings back too far.)
		if absf(_angle) > limit(signf(_angle)):
			_angle = signf(_angle) * limit(signf(_angle))
			_speed = 0.0
		if absf(_angle) < 0.01 and absf(_speed) < 0.06:
			_angle = 0.0
			_speed = 0.0
	else:
		return
	_pose()


## How far the leaves are pushed open now (0 to 1), by whoever is furthest into
## them. The first one to reach the shut leaves sets the way they swing: away
## from the side that walker came from.
func _push() -> float:
	if not _sensor.monitoring or not _sensor.has_overlapping_bodies():
		_pushed = 0.0
		return 0.0
	var spots: Array[Vector3] = []
	for body: Node3D in _sensor.get_overlapping_bodies():
		var at := to_local(body.global_position)
		if absf(at.x) < SENSE.x * 0.5:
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
		var along := at.z * _pushed          # behind the line below 0, through it above
		if along > -PUSH_FROM and along < hold():
			held = true
			most = maxf(most, smoothstep(-PUSH_FROM, PUSH_TO, along))
	if not held:
		_pushed = 0.0
		return 0.0
	return maxf(most, 0.02)


## How far the leaves can swing to `side` (1 = local +Z, -1 = local -Z).
func limit(side: float) -> float:
	if single():
		return deg_to_rad(somier_limits.x if side > 0.0 else somier_limits.y)
	return TIGHT if tight != 0.0 and signf(side) == signf(tight) else SQUARE


func _pose() -> void:
	if _pivots.size() == 2:
		_pivots[0].rotation.y = -_angle
		_pivots[1].rotation.y = PI + _angle


## True while the leaves stand open (someone is in the gate).
func swung_open() -> bool:
	return absf(_angle) > 0.6


## The leaves' angle: 0 shut, above 0 pushed to local +Z, below to local -Z.
func leaf_angle() -> float:
	return _angle


## Hinge and tip of each leaf in world space (for the layout tests); `side`
## gives where they stand pushed open to that side (1, -1), wherever they are now.
func leaf_segments(side: float = 0.0) -> Array:
	var out: Array = []
	var angle := _angle if side == 0.0 else signf(side) * limit(side)
	for i in _pivots.size():
		if single() and i != _somier_pivot():
			continue
		var p := _pivots[i]
		var dir := Vector3(reach(), 0, 0).rotated(Vector3.UP, -angle if i == 0 else PI + angle)
		out.append([p.global_position, global_transform * (p.position + dir)])
	return out


func _hide_gate() -> void:
	for c in get_children():
		if c != _veil and c is Node3D:
			(c as Node3D).visible = false


func _set_plot(plot: Node3D, on: bool, animate: bool) -> void:
	for body in plot.find_children("*", "StaticBody3D", true, false):
		(body as StaticBody3D).collision_layer = 1 if on else 0
	if on or not (animate and is_inside_tree()):
		plot.visible = on
		return
	var tw := plot.create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(func() -> void:
		plot.visible = false
		Fx.dust(global_position + Vector3(0, 0.3, 0)))
