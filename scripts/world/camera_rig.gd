class_name CameraRig
extends Node3D
## Fixed-angle orthographic camera with an isometric feel. Follows the player
## with a little lag, stays inside the unlocked farm, steps the zoom out as
## zones unlock and can pan briefly to show a new unlock.

@export var home_rect: Rect2 = Rect2(-14, -4, 28, 22)
## Areas that are always in bounds (the commons south of the road).
@export var extra_rects: Array[Rect2] = []
## The parcel each extra area is reached from (play-test 23).
@export var extra_land: Array[StringName] = []

const DISTANCE := 70.0
const NEAR := 30.0

var camera: Camera3D
## Play-test 20: the camera moves in whole screen pixels. Gliding by
## fractions of a pixel, every thin line of the farm (outlines, furrows, floor
## tiles) fell on other pixels each frame and the whole picture shimmered.
var pixel_snap: bool = true

var _focus_pos: Vector3
var _focus_left: float = 0.0
var _focus_grace: float = 0.0
var _shake_left: float = 0.0
var _bounds: Rect2
var _pullback: float = 0.0


func _ready() -> void:
	add_to_group("camera_rig")
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	# Play-test 20: the camera stands 70 m off and nothing it shows is nearer
	# than 40 m; with the near plane at 0.5 the sun's shadow map also covered
	# that empty stretch, with coarser texels (blocky, crawling shadow edges).
	camera.near = NEAR
	camera.far = 220.0
	camera.basis = Basis(Vector3.UP, deg_to_rad(Config.CAMERA_YAW_DEG)) * Basis(Vector3.RIGHT, -deg_to_rad(Config.CAMERA_PITCH_DEG))
	camera.position = camera.basis.z * DISTANCE
	add_child(camera)
	camera.make_current()
	EventBus.camera_focus.connect(_on_focus)
	EventBus.level_up.connect(func(_pos: Vector3, _text: String) -> void:
		if Config.engagement.level_up_moments:
			_pullback = Config.CAMERA_PULLBACK_TIME)
	EventBus.unlocked.connect(func(_id: StringName) -> void: _update_bounds.call_deferred())
	_update_bounds()
	_update_bounds.call_deferred()   # again once Main has applied the unlock states
	camera.size = _desired_size()
	var p := GameState.player()
	if p != null:
		global_position = _clamp(p.global_position)


func _update_bounds() -> void:
	# Play-test 23: the camera stays on the farm's own land, and looks a
	# little way past its boundary ("the camera stops a little past your own
	# boundary"); an extra area counts once its parcel is bought.
	var land := Land.current
	_bounds = home_rect if land == null else land.view_rect().grow(Land.VIEW_MARGIN + 1.0)
	for i in extra_rects.size():
		if land == null or i >= extra_land.size() or Land.owns(extra_land[i]):
			_bounds = _bounds.merge(extra_rects[i])
	for g: ZoneGate in get_tree().get_nodes_in_group("zone_gates"):
		if g.is_open:
			_bounds = _bounds.merge(g.view_rect())


func unlocked_zone_count() -> int:
	var n := 0
	for g: ZoneGate in get_tree().get_nodes_in_group("zone_gates"):
		if g.is_open:
			n += 1
	return n


func aspect() -> float:
	var vp := get_viewport().get_visible_rect().size
	return vp.x / maxf(vp.y, 1.0)


func _desired_size() -> float:
	# Portrait keeps a minimum width in view by zooming out (see SpawnPlanner).
	var size := SpawnPlanner.camera_size(aspect(), unlocked_zone_count())
	# Play-test 24: the player's own setting, closer or further away.
	size *= ProfileManager.camera_distance()
	if _pullback > 0.0:
		size *= 1.0 + Config.CAMERA_PULLBACK
	return size


## The rectangle the camera's focus point stays in.
func bounds() -> Rect2:
	return _bounds.grow(-1.0)


## v4: on a portrait screen the farmer sits at 55% from the top, so the thumb
## and the toolbar do not cover what lies ahead. Returns the camera's vertical
## offset in metres (0 in landscape).
func portrait_offset() -> float:
	return (Config.CAMERA_PORTRAIT_ANCHOR - 0.5) * camera.size if aspect() < 1.0 else 0.0


func _clamp(p: Vector3) -> Vector3:
	var r := _bounds.grow(-1.0)
	return Vector3(clampf(p.x, r.position.x, r.end.x), 0.0, clampf(p.z, r.position.y, r.end.y))


func _on_focus(world_pos: Vector3, big: bool) -> void:
	if big:
		_shake_left = 0.1
	if not Config.unlock_camera_pan:
		return
	_focus_pos = Vector3(world_pos.x, 0, world_pos.z)
	_focus_left = Config.CAMERA_PAN_TIME
	_focus_grace = 0.25


## Puts the camera on the nearest whole pixel of the screen (across and up).
func _snap_to_pixels() -> void:
	var home := global_position + global_basis * (camera.basis.z * DISTANCE)
	if not pixel_snap:
		return
	var px := pixel_size()
	var right := camera.global_basis.x
	var up := camera.global_basis.y
	var x := home.dot(right)
	var y := home.dot(up)
	camera.global_position = home + right * (snappedf(x, px) - x) + up * (snappedf(y, px) - y)


## Metres of the world one pixel of the screen shows (the window's own
## pixels: the 3D picture is drawn at that size, whatever the UI's scale).
func pixel_size() -> float:
	return camera.size / maxf(float(get_window().size.y), 1.0)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	var player := GameState.player() as Player
	var target := global_position
	if player != null:
		target = _clamp(player.global_position)
	if _focus_left > 0.0:
		_focus_left -= real
		_focus_grace -= real
		# Moving skips the pan.
		if _focus_grace <= 0.0 and player != null and player.is_moving():
			_focus_left = 0.0
		else:
			target = _focus_pos
	_pullback = maxf(0.0, _pullback - real)
	global_position = global_position.lerp(target, 1.0 - exp(-real / Config.CAMERA_FOLLOW_LAG))
	# (and it comes to rest: the tail of the glide never ended, so the picture
	# kept creeping for seconds after the farmer had stopped)
	if global_position.distance_squared_to(target) < 0.000004:
		global_position = target
	var want := _desired_size()
	camera.size = lerpf(camera.size, want, 1.0 - exp(-real * (5.0 if _pullback > 0.0 else 2.5)))
	if absf(camera.size - want) < 0.002:
		camera.size = want
	_snap_to_pixels()
	var lift := portrait_offset()
	if _shake_left > 0.0:
		_shake_left -= real
		var px := camera.size / maxf(get_viewport().get_visible_rect().size.y, 1.0)
		camera.h_offset = randf_range(-2.0, 2.0) * px
		camera.v_offset = lift + randf_range(-2.0, 2.0) * px
	else:
		camera.h_offset = 0.0
		camera.v_offset = lift
