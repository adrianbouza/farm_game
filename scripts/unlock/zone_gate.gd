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

## Inner faces of the posts, where the leaves hang (the posts stand at +-1.75 m).
const HINGE := 1.62
const LEAF := 1.56
## Play-test 8: how near (across x along) someone must be for the gate to open.
const SENSE := Vector2(3.4, 3.6)

var is_open: bool = false

var _pivots: Array[Node3D] = []
var _body: StaticBody3D
## Play-test 8: an opened gate swings open as someone walks up to it and falls
## shut behind them (it stood open for good before). It never blocks anyone.
var _sensor: Area3D
var _swung: bool = false
var _swing_tween: Tween
var _veil: MeshInstance3D
var _label: Label3D


func _ready() -> void:
	add_to_group("zone_gates")
	add_child(MeshKit.model("gate_posts"))
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position.x = side * HINGE
		pivot.rotation.y = 0.0 if side < 0.0 else PI
		pivot.add_child(MeshKit.model("gate_leaf_half"))
		add_child(pivot)
		_pivots.append(pivot)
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
	sbox.size = Vector3(SENSE.x, 2.0, SENSE.y)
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
	_swung = on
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
		var tw := create_tween()
		for i in _pivots.size():
			tw.parallel().tween_property(_pivots[i], "rotation:y", _leaf_angle(i, on), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var mat := _veil.material_override as StandardMaterial3D
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0 if on else 0.42, 0.8)
		tw.tween_callback(func() -> void: _veil.visible = not on)
		Fx.dust(global_position + Vector3(0, 0.3, 0))
		Fx.confetti(global_position + Vector3(0, 0.5, 0))
	else:
		for i in _pivots.size():
			_pivots[i].rotation.y = _leaf_angle(i, on)
		_veil.visible = not on


## Play-test 8: open while anyone stands near, shut otherwise (only once the
## zone is bought; a plot's gate goes away instead).
func _physics_process(_delta: float) -> void:
	if not is_open or not _sensor.monitoring:
		return
	var want := _sensor.has_overlapping_bodies()
	if want == _swung:
		return
	_swung = want
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()
	_swing_tween = create_tween()
	for i in _pivots.size():
		var tw := _swing_tween.parallel().tween_property(_pivots[i], "rotation:y", _leaf_angle(i, want), 0.35 if want else 0.6)
		tw.set_trans(Tween.TRANS_CUBIC if want else Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if is_inside_tree() and GameState.player() != null and GameState.player().global_position.distance_to(global_position) < 9.0:
		AudioManager.play("pop", 0.55 if want else 0.45, -14.0)


## True while the leaves stand open (someone is at the gate).
func swung_open() -> bool:
	return _swung


## Leaf 0 hangs on the -X post and points +X when shut, leaf 1 the other way.
## Open, both stand at right angles to the fence on the `swing` side (TRANS_BACK
## overshoots a little while swinging, then settles square).
func _leaf_angle(i: int, on: bool) -> float:
	var shut := 0.0 if i == 0 else PI
	if not on:
		return shut
	return shut - PI * 0.5 * swing if i == 0 else shut + PI * 0.5 * swing


## Hinge and tip of each leaf in world space (for the layout tests); `swung`
## gives where they stand when open, wherever they are now.
func leaf_segments(swung: bool = false) -> Array:
	var out: Array = []
	for i in _pivots.size():
		var p := _pivots[i]
		var dir := Vector3(LEAF, 0, 0).rotated(Vector3.UP, _leaf_angle(i, true) if swung else p.rotation.y)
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
